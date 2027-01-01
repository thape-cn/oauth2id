class NcUap < ApplicationRecord
  DEPARTMENT_PARENT_RULES = [
    {
      parent_name: '天华建筑',
      names: [
        '上海天华建筑设计有限公司',
        '天津天华北方建筑设计有限公司',
        '沈阳天华建筑设计有限公司',
        '北京天华北方建筑设计有限公司',
        '深圳市天华建筑设计有限公司',
        '武汉天华华中建筑设计有限公司',
        '成都天华西南建筑设计有限公司',
        '西安天华建筑设计有限公司',
        '重庆天华建筑设计有限公司',
        '厦门天华建筑设计有限公司',
        '青岛天华易境建筑设计有限公司',
        '南京天华江南建筑设计有限公司',
        '郑州天华建筑设计有限公司',
        '杭州天华建筑设计有限公司',
        '广州天华建筑设计有限公司',
        '合肥天华嘉易建筑设计有限公司',
        '长沙天华建筑设计有限公司',
        '上海天华医养建筑设计有限公司',
        '上海天华嘉易建筑设计有限公司',
        '上海天华室内设计有限公司',
        '上海天华城市规划设计有限公司',
        '上海天华领筑低碳科技有限公司',
        '上海天华智建科技有限公司',
        '上海天华室内设计有限公司（嘉易工程）',
        '深圳天华易筑室内设计有限公司',
        '武汉天华易筑室内设计有限公司',
        '上海天华园林景观有限公司',
        '北京规划',
        '武汉天华嘉易建筑设计有限公司',
        '上海易术家互娱科技有限公司',
        '济南天华建筑设计有限公司',
        '昆明天华建筑设计有限公司',
        '贵阳天华建筑设计有限公司',
        '福州天华建筑设计有限公司',
        '深圳天华城市规划设计有限公司',
        '易爱迪（上海）建筑设计有限公司',
        'EID GROUP LIMITED'
      ],
      prefixes: [
        '上海天华结构（',
        '上海天华机电'
      ]
    },
    {
      parent_name: 'AICO',
      names: [
        '爱坤（上海）建筑设计有限公司',
        '爱坤（上海）室内设计咨询有限公司',
        '爱坤（深圳）建筑设计有限公司'
      ]
    },
    {
      parent_name: '新业务',
      names: [
        '上海易湃富得环保科技有限公司',
        '上海天华易衡光伏科技有限公司',
        '上海虹核工程审图有限公司',
        '上海环境研究中心有限公司',
        '上海环境',
        '上海易湃',
        '上海易湃环境工程',
        '上海易湃环境工程技术有限公司',
        '山东易衡节能科技有限公司',
        '上海天华易衡节能科技有限公司',
        '上海天华迈卓管理咨询有限公司',
        '天华迈卓（上海）资产管理有限公司',
        '舟山易衡光伏科技有限公司',
        '广德易衡生物能源有限公司'
      ]
    },
    {
      parent_name: '其他',
      names: [
        '天华测试组织'
      ],
      scoped_names: {
        '天华总部' => [
          '总经理办公室',
          '战略管理部',
          '财务中心',
          '人力资源部',
          '天华教育学院',
          '流程与信息化部',
          '综合管理中心',
          '品牌与公关部',
          '市场运营中心',
          '审计委员会',
          '创新委员会',
          '科技委员会',
          '建筑委员会',
          '结构委员会',
          '机电委员会',
          '校企合作委员会',
          '技术专项中心',
          '卓越设计中心',
          '低碳城市发展研究中心',
          '设计工作室',
          '住宅产品研究中心',
          '其他-虚拟（财务成本归结）'
        ]
      }
    }
  ].freeze

  # No corresponding table in the DB.
  self.abstract_class = true
  establish_connection :nc_uap unless Rails.env.test?
  def readonly?
    true
  end

  def self.nc_leaved_users
    NcUap.connection.select_rows("
select a.clerkcode, a.begindate
from nc6337.o2_docquit a
")
  end

  def self.enable_all_users
    User.where("email like '%@thape.com.cn'").or(User.where("email like '%@eid-arch.com.hk'")).where.not(locked_at: nil).update_all(locked_at: nil)
    Profile.where.not(leave_company_date: nil).update_all(leave_company_date: nil)
  end

  def self.lock_leaved_users
    users = NcUap.nc_leaved_users
    users.each do |u|
      clerk_code = u[0]
      leaved_company_date = u[1]
      puts "Locking user: #{clerk_code}, #{leaved_company_date}"

      profile = Profile.find_by(clerk_code: clerk_code)
      leave_company_date = Date.parse(leaved_company_date)
      profile.update(leave_company_date: leave_company_date) if profile.present?
      user = profile&.user
      if user.present? && leave_company_date <= Date.today
        user.locked_at = leaved_company_date
        user.save!(validate: false)
        user.allowlisted_jwts.delete_all
        user.access_tokens.where(revoked_at: nil).update_all(revoked_at: Time.current)
        user.access_grants.where(revoked_at: nil).update_all(revoked_at: Time.current)
      end
    end
  end

  def self.nc_users
    NcUap.connection.select_rows("
SELECT bd_psndoc.name, bd_psndoc.SEX, hi_psnjob.clerkcode, bd_psndoc.code, bd_psndoc.email, bd_psndoc.mobile,
       hi_psnjob.pk_dept, bd_psndoc.birthdate
  FROM NC6337.bd_psndoc bd_psndoc
INNER JOIN NC6337.hi_psnjob hi_psnjob on bd_psndoc.pk_psndoc = hi_psnjob.pk_psndoc
WHERE hi_psnjob.ismainjob = 'Y'
  AND hi_psnjob.lastflag = 'Y'
  AND hi_psnjob.endflag = 'N'
  AND bd_psndoc.name not in ('AA')
")
  end

  def self.upserts_users
    users = NcUap.nc_users
    users.each do |u|
      chinese_name = u[0]
      sex = u[1]
      clerk_code = u[2]&.strip
      th_code = u[3]&.strip
      email = u[4]&.strip
      mobile = u[5]&.strip
      pk_dept = u[6]
      birthdate = u[7]
      puts "Import user: #{chinese_name}"

      email = if email.present? && email.include?('@') && email != '@'
                email
              else
                "#{clerk_code}@thape.com"
              end

      profile = Profile.find_by(clerk_code: clerk_code, chinese_name: chinese_name)
      user = if profile.present?
               user = profile.user
               existing_user = User.find_by email: email.downcase
               if existing_user.blank? || existing_user.email != email.downcase
                 user.update_columns(email: email.downcase, username: email.split('@').first)
                 user
               else
                 existing_user.update_columns(email: email.downcase, username: email.split('@').first)
                 p = existing_user.profile || existing_user.build_profile
                 p.clerk_code = clerk_code
                 p.th_code = th_code
                 p.chinese_name = chinese_name
                 p.save
                 existing_user
               end
             else
               User.find_or_create_by!(email: email.downcase) do |usr|
                 usr.username ||= email.split('@').first == '#' ? clerk_code : email.split('@').first
                 usr.skip_password_validation = true
               end
             end
      user.username ||= email.split('@').first == '#' ? clerk_code : email.split('@').first
      user.skip_password_validation = true
      unless user.email.end_with?('@thape.com.cn') || user.email.end_with?('@eid-arch.com.hk')
        user.locked_at ||= Time.zone.now
      end
      user.save

      profile = user.profile || user.build_profile
      profile.chinese_name = chinese_name
      profile.gender = (sex == 2 ? 0 : sex) # Femail is 0 in oauth2id
      profile.clerk_code = clerk_code
      profile.th_code = th_code
      profile.phone = mobile
      profile.birthdate = birthdate
      profile.save

      user_department = Department.find_by!(nc_pk_dept: pk_dept)
      DepartmentUser.find_or_create_by!(user_id: user.id, department_id: user_department.id)
    end
  end

  def self.nc_position_users
    NcUap.connection.select_rows("
SELECT pncode, ismainjob, post_id
FROM NC6337.V_PSNDOC_POST
WHERE post_id != '~'
")
  end

  def self.upserts_position_users
    position_users = NcUap.nc_position_users
    position_users.each do |pu|
      clerk_code = pu[0]&.strip
      user = Profile.find_by(clerk_code: clerk_code)&.user
      next if user.nil?

      is_main_job = (pu[1]&.strip == 'Y')

      post_id = pu[2]&.strip
      position = Position.find_by(nc_pk_post: post_id)
      next if position.nil?

      position_user = PositionUser.find_or_create_by!(user_id: user.id, position_id: position.id) do |p|
        p.main_position = is_main_job
      end
      position_user.main_position = is_main_job
      position_user.save
    end
  end

  def self.nc_user_entry_company_date
    NcUap.connection.select_rows("
SELECT a.begindate, b.clerkcode
FROM (SELECT MAX(begindate) begindate, pk_psndoc
  FROM NC6337.hi_psnorg a GROUP BY pk_psndoc) a
  LEFT JOIN (SELECT DISTINCT clerkcode, pk_psndoc FROM nc6337.hi_psnjob
  WHERE begindate is not null
  ) b on a.pk_psndoc = b.pk_psndoc
")
  end

  def self.upserts_user_entry_company_date
    NcUap.nc_user_entry_company_date.each do |pu|
      entry_company_date = pu[0]&.strip
      clerk_code = pu[1]&.strip
      profile = Profile.find_by(clerk_code: clerk_code)
      next if profile.nil?

      profile.update(entry_company_date: entry_company_date)
    end
  end

  def self.nc_user_majors
    NcUap.connection.select_rows("
SELECT PNCODE clerkcode, MAJORCODE major_code, MAJORNAME major_name
FROM NC6337.V_PSNDOC
WHERE ISMAINJOB = 'Y' and WORK_ENDDATE is null
")
  end

  def self.upserts_user_majors
    user_majors = NcUap.nc_user_majors
    user_majors.each do |pu|
      clerk_code = pu[0]&.strip
      major_code = pu[1]&.strip
      major_name = pu[2]&.strip
      profile = Profile.find_by(clerk_code: clerk_code)
      next if profile.nil?

      profile.update(major_code: major_code, major_name: major_name)
    end
  end

  def self.set_profile_job_level
    User.all.each do |user|
      next if user.profile.nil?

      job_levels = user.positions.collect { |p| p.post_level.to_i }
      user.profile.update(job_level: job_levels.max)
    end
  end

  def self.nc_positions
    NcUap.connection.select_rows("
select om_post.postname,
       om_post.pk_post,
       om_postseries.postseriesname,
       om_postseries.pk_postseries,
       om_post.pk_DEPT,
       om_post.pk_poststd,
       om_post1.postcode            AS b_postcode,
       om_post1.postname            AS b_postname,
       NC6337.bd_defdoc.code        AS classify_post,
       NC6337.om_joblevel.name      AS joblevelname,
       om_post1.enablestate
  FROM NC6337.om_post om_post
  INNER JOIN NC6337.om_post om_post1
    ON om_post.pk_poststd = om_post1.pk_post
 INNER JOIN NC6337.om_postseries om_postseries
    ON om_post1.pk_postseries = om_postseries.pk_postseries
  LEFT JOIN NC6337.bd_defdoc
    ON om_post1.worktype = bd_defdoc.pk_defdoc
  LEFT JOIN NC6337.om_joblevel
    ON NC6337.om_joblevel.pk_joblevel = om_post.glbdef3
 WHERE om_post.postname <> '发薪人员'
") # 跳过导入发薪人员
  end

  def self.upserts_positions
    positions = NcUap.nc_positions
    positions.each do |p|
      post_name = p[0]
      pk_post = p[1]
      postseriesname = p[2]
      postseries_id = p[3]
      pk_dept = p[4]
      pk_poststd = p[5]
      b_postcode = p[6]
      b_postname = p[7]
      classify_post = p[8]
      job_level_name = p[9]

      position = Position.find_or_create_by!(nc_pk_post: pk_post) do |pos|
        pos.name = post_name
        pos.functional_category = postseriesname
        pos.functional_category_id = postseries_id
        pos.nc_pk_post = pk_post
        pos.department_id = Department.find_by(nc_pk_dept: pk_dept)&.id
        pos.pk_poststd = pk_poststd
        pos.b_postcode = b_postcode
        pos.b_postname = b_postname
        pos.job_type_code = classify_post
        pos.post_level = job_level_name
      end
      position.name = post_name
      position.functional_category = postseriesname
      position.functional_category_id = postseries_id
      position.nc_pk_post = pk_post
      position.department_id = Department.find_by(nc_pk_dept: pk_dept)&.id
      position.pk_poststd = pk_poststd
      position.b_postcode = b_postcode
      position.b_postname = b_postname
      position.job_type_code = classify_post
      position.post_level = job_level_name
      position.save
    end
  end

  def self.nc_departments
    NcUap.connection.select_rows("
SELECT distinct org_dept.NAME, org_dept.code,
       org_dept.pk_dept, org_orgs.pk_org, org_dept.pk_fatherorg, org_orgs.name, org_orgs.code,
       org_dept.enablestate, org_dept.hrcanceled,
       decode(org_dept.glbdef1, '1001A710000000001PQE', '职能', '1001A710000000001PQF', '生产') dept_category
FROM NC6337.org_dept org_dept
INNER JOIN NC6337.org_orgs org_orgs on org_dept.pk_org = org_orgs.pk_org
INNER JOIN NC6337.bd_psndoc on bd_psndoc.pk_ORG = org_orgs.pk_org
INNER JOIN NC6337.hi_psnjob hi_psnjob on bd_psndoc.pk_psndoc = hi_psnjob.pk_psndoc
WHERE org_dept.enablestate = '2'
  AND org_dept.hrcanceled = 'N'
  AND hi_psnjob.ismainjob = 'Y'
  AND hi_psnjob.lastflag = 'Y'
  AND hi_psnjob.endflag = 'N'
")
  end

  def self.upserts_departments
    departments = NcUap.nc_departments
    departments.each do |d|
      dept_name = d[0]
      dept_code = d[1]
      pk_dept = d[2]
      pk_org = d[3]
      pk_fatherorg = d[4]
      company_name = d[5]
      company_code = d[6]
      enablestate = d[7]
      hrcanceled = d[8]
      dept_category = d[9]
      department = Department.find_or_create_by!(nc_pk_dept: pk_dept) do |department|
        department.name = dept_name
        department.dept_code = dept_code
        department.nc_pk_fatherorg = pk_fatherorg
        department.company_name = company_name
        department.company_code = company_code
        department.enablestate = enablestate
        department.hrcanceled = hrcanceled
        department.dept_category = dept_category
      end
      department.name = dept_name
      department.dept_code = dept_code
      department.nc_pk_fatherorg = pk_fatherorg
      department.company_name = company_name
      department.company_code = company_code
      department.enablestate = enablestate
      department.hrcanceled = hrcanceled
      department.dept_category = dept_category
      department.save
    end
  end

  def self.sync_managed_by_department_with_fatherorg
    ensure_classification_parent_departments!
    Department.all.each do |department|
      parent_department = managed_by_parent_department_for(department)
      if department.managed_by_department_id != parent_department&.id
        department.update(managed_by_department_id: parent_department&.id)
      end
    end
  end

  def self.upserts_orgs_as_departments_all
    org_depts = NcUap.nc_orgs_all
    org_depts.each do |d|
      org_name = d[0]
      org_code = d[1]
      pk_org = d[2]
      pk_fatherorg = d[3] == '0001A110000000007I8I' ? nil : d[3]
      company_name = d[4]
      department = Department.find_or_create_by!(nc_pk_dept: pk_org) do |department|
        department.name = org_name
        department.dept_code = org_code
        department.nc_pk_fatherorg = pk_fatherorg
        department.company_name = company_name
        department.company_code = org_code
        department.enablestate = '2'
      end
      department.name = org_name
      department.dept_code = org_code
      department.nc_pk_fatherorg = pk_fatherorg
      department.company_name = company_name
      department.company_code = org_code
      department.enablestate = '2'
      department.save
    end
  end

  def self.nc_orgs_all
    NcUap.connection.select_rows("
SELECT V_ORGS_ALL.name, V_ORGS_ALL.code, V_ORGS_ALL.pk_ORG, V_ORGS_ALL.pk_FATHERORG, V_ORGS_ALL.DEF1
FROM NC6337.V_ORGS_ALL V_ORGS_ALL
where V_ORGS_ALL.pk_org != '0001A110000000007I8I'
")
  end

  def self.upserts_missing_orgs_as_departments
    org_depts = NcUap.nc_orgs_missing
    org_depts.each do |d|
      org_name = d[0]
      org_code = d[1]
      pk_org = d[2]
      pk_fatherorg = d[3] == '0001A110000000007I8I' ? nil : d[3]
      enablestate = d[4]
      department = Department.find_or_create_by!(nc_pk_dept: pk_org) do |department|
        department.name = org_name
        department.dept_code = org_code
        department.nc_pk_fatherorg = pk_fatherorg
        department.company_name = org_name
        department.company_code = org_code
        department.enablestate = enablestate
      end
      department.name = org_name
      department.dept_code = org_code
      department.nc_pk_fatherorg = pk_fatherorg
      department.company_name = org_name
      department.company_code = org_code
      department.enablestate = enablestate
      department.save
    end
  end

  def self.nc_orgs_missing
    NcUap.connection.select_rows("
select org_orgs.name, org_orgs.code, org_orgs.pk_org, org_orgs.pk_fatherorg, org_orgs.enablestate
from NC6337.org_orgs org_orgs
where org_orgs.pk_org != '0001A110000000007I8I'
  and org_orgs.enablestate = '2'
  and org_orgs.name in ('#{self.get_need_import_company_name.join("','")}')
")
  end

  private

  def self.get_need_import_company_name
    Department.where(nc_pk_fatherorg: '~', managed_by_department_id: nil).pluck(:company_name) - ['天华集团']
  end

  def self.ensure_classification_parent_departments!
    DEPARTMENT_PARENT_RULES.map { |rule| rule[:parent_name] }.uniq.each do |parent_name|
      Department.find_or_create_by!(name: parent_name, managed_by_department_id: nil) do |department|
        department.company_name = "#{parent_name}-二级分类"
      end
    end
  end

  def self.managed_by_parent_department_for(department)
    classified_parent_department_for(department) ||
      father_org_parent_department_for(department) ||
      company_parent_department_for(department)
  end

  def self.father_org_parent_department_for(department)
    return if department.nc_pk_fatherorg.blank?

    Department.find_by(nc_pk_dept: department.nc_pk_fatherorg)
  end

  def self.classified_parent_department_for(department)
    rule = DEPARTMENT_PARENT_RULES.find do |department_parent_rule|
      department_matches_parent_rule?(department, department_parent_rule)
    end
    return if rule.blank?

    Department.find_by(name: rule[:parent_name], managed_by_department_id: nil)
  end

  def self.department_matches_parent_rule?(department, rule)
    rule.fetch(:names, []).include?(department.name) ||
      rule.fetch(:prefixes, []).any? { |prefix| department.name.start_with?(prefix) } ||
      rule.fetch(:scoped_names, {}).any? do |company_name, names|
        department.company_name == company_name && names.include?(department.name)
      end
  end

  def self.company_parent_department_for(department)
    return if department.company_name == '天华集团' # pk_org: '0001A110000000007I8I'

    parent_department = Department.find_by(name: department.company_name)
    parent_department if parent_department&.id != department.id
  end
end
