class DuplicateEmployeesController < ApplicationController
  before_action :authenticate_user!
  before_action :authorize_profile
  before_action :set_profiles, only: %i[index report]
  after_action :verify_authorized
  after_action :verify_policy_scoped

  def index
  end

  def report
    respond_to do |format|
      format.csv do
        render_csv_header :duplicate_employees_report.to_s
        csv_res = CSV.generate do |csv|
          csv << ['chinese_name', 'clerk_code', 'account_counts', 'locked_at']
          @profiles.each_with_index do |p, index|
            duplicate_profiles = @duplicate_profiles_by_identity.fetch([p.chinese_name, p.clerk_code], [])

            values = []
            values << p.chinese_name
            values << p.clerk_code
            values << duplicate_profiles.collect { |profile| profile.user.username }.join(';')
            values << duplicate_profiles.collect { |profile| profile.user.locked_at&.to_date }.join(';')
            csv << values
          end
        end
        send_data "\xEF\xBB\xBF#{csv_res}"
      end
    end
  end

  def show
    @clerk_code = required_clerk_code
    @duplicate_users = policy_scope(User).includes(:profile).joins(:profile)
      .where(profiles: { clerk_code: @clerk_code })
  end

  def update
    @clerk_code = required_clerk_code
    scoped_users = policy_scope(User)
    merged_user_ids = []

    User.transaction do
      duplicate_users = scoped_users.joins(:profile)
        .where(profiles: { clerk_code: @clerk_code })
        .lock
      main_user = duplicate_users.find(params[:main_user_id])
      to_remove_users = duplicate_users.where.not(id: main_user.id).to_a
      raise ActiveRecord::RecordNotFound if to_remove_users.empty?

      to_remove_users.each do |merge_user|
        merge_user_into(main_user, merge_user)
        merged_user_ids << merge_user.id
      end
    end

    Rails.logger.info(
      "duplicate_employee_merge actor_user_id=#{current_user.id} main_user_id=#{main_user.id} " \
      "merged_user_ids=#{merged_user_ids.join(',')} clerk_code=#{@clerk_code}"
    )
    redirect_to duplicate_employee_path(id: @clerk_code), notice: I18n.t('ui.merge_success')
  end

  private

    def authorize_profile
      authorize Profile
    end

    def required_clerk_code
      params[:id].presence || raise(ActiveRecord::RecordNotFound)
    end

    def set_profiles
      profiles = policy_scope(Profile)
      @profiles = profiles
        .select('chinese_name, clerk_code, COUNT(user_id) account_counts')
        .group(:chinese_name, :clerk_code)
        .having('count(user_id) > 1')
        .where.not(clerk_code: [nil, ''])
        .order('account_counts DESC, clerk_code DESC')

      @duplicate_profiles_by_identity = profiles.includes(:user)
        .where(clerk_code: @profiles.map(&:clerk_code))
        .group_by { |profile| [profile.chinese_name, profile.clerk_code] }
    end

    def merge_user_into(main_user, merge_user)
      merge_user.department_users.pluck(:department_id).each do |department_id|
        main_user.department_users.find_or_create_by!(department_id: department_id)
      end
      merge_user.position_users.pluck(:position_id).each do |position_id|
        main_user.position_users.find_or_create_by!(position_id: position_id)
      end
      UserSignInHistory.where(user_id: merge_user.id).update_all(user_id: main_user.id)
      merge_user.user_allowed_applications.find_each do |allowed_application|
        retained_grant = main_user.user_allowed_applications.find_or_initialize_by(
          oauth_application_id: allowed_application.oauth_application_id
        )
        retained_grant.enable = retained_grant.enable == true && allowed_application.enable == true
        retained_grant.save! if retained_grant.new_record? || retained_grant.changed?
      end
      merge_user.destroy!
    end
end
