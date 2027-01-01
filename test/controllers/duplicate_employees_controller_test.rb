require 'test_helper'

class DuplicateEmployeesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:user_eric)
    @ordinary_user = users(:user_4)
    @merge_user = users(:user_shin)
    @clerk_code = 'duplicate-001'

    @ordinary_user.profile.update!(clerk_code: @clerk_code, chinese_name: 'Duplicate Employee')
    @merge_user.profile.update!(clerk_code: @clerk_code, chinese_name: 'Duplicate Employee')
  end

  test 'requires authentication' do
    get duplicate_employees_url

    assert_response :redirect
  end

  test 'ordinary users cannot list duplicate employees' do
    sign_in @ordinary_user

    assert_raises(Pundit::NotAuthorizedError) { get duplicate_employees_url }
  end

  test 'ordinary users cannot export duplicate employees' do
    sign_in @ordinary_user

    assert_raises(Pundit::NotAuthorizedError) { get report_duplicate_employees_url(format: :csv) }
  end

  test 'ordinary users cannot view duplicate employees' do
    sign_in @ordinary_user

    assert_raises(Pundit::NotAuthorizedError) { get duplicate_employee_url(id: @clerk_code) }
  end

  test 'ordinary users cannot merge duplicate employees' do
    sign_in @ordinary_user

    assert_raises(Pundit::NotAuthorizedError) do
      put duplicate_employee_url(id: @clerk_code), params: { main_user_id: @ordinary_user.id }
    end
    assert User.exists?(@merge_user.id)
  end

  test 'admin can inspect duplicate employees' do
    sign_in @admin

    get duplicate_employees_url
    assert_response :success

    get report_duplicate_employees_url(format: :csv)
    assert_response :success

    get duplicate_employee_url(id: @clerk_code)
    assert_response :success
    assert_select "input[name='main_user_id'][value='#{@ordinary_user.id}']"
    assert_select "input[name='main_user_id'][value='#{@merge_user.id}']"
  end

  test 'admin report groups different names sharing a clerk code' do
    @merge_user.profile.update!(chinese_name: 'Another Name')
    sign_in @admin

    get report_duplicate_employees_url(format: :csv)
    assert_response :success

    rows = CSV.parse(response.body, headers: true).select { |row| row['clerk_code'] == @clerk_code }
    assert_equal 1, rows.size
    assert_equal ['Another Name', 'Duplicate Employee'], rows.first[0].split(';').sort
  end

  test 'admin merge preserves disabled application grants' do
    sign_in @admin
    disabled_application = oauth_applications(:oauth_app_yxt_oauth2)

    put duplicate_employee_url(id: @clerk_code), params: { main_user_id: @ordinary_user.id }

    assert_redirected_to duplicate_employee_path(id: @clerk_code)
    refute User.exists?(@merge_user.id)
    transferred_grant = @ordinary_user.user_allowed_applications.find_by!(
      oauth_application_id: disabled_application.id
    )
    assert_equal false, transferred_grant.enable
    assert UserSignInHistory.exists?(user_id: @ordinary_user.id, sign_in_ip: '8.8.8.8')
  end

  test 'a disabled grant wins when both accounts have the same application' do
    application = oauth_applications(:oauth_app_yxt_oauth2)
    @ordinary_user.user_allowed_applications.create!(oauth_application: application, enable: true)
    sign_in @admin

    put duplicate_employee_url(id: @clerk_code), params: { main_user_id: @ordinary_user.id }

    assert_redirected_to duplicate_employee_path(id: @clerk_code)
    refute User.exists?(@merge_user.id)
    grants = @ordinary_user.user_allowed_applications.where(oauth_application: application)
    assert_equal 1, grants.count
    assert_equal false, grants.first.enable
  end

  test 'merge rejects blank clerk codes' do
    sign_in @admin
    @ordinary_user.profile.update!(clerk_code: nil)
    @merge_user.profile.update!(clerk_code: nil)

    put duplicate_employee_url(id: ' '), params: { main_user_id: @ordinary_user.id }
    assert_response :not_found
    assert User.exists?(@merge_user.id)
  end

  test 'merge rejects a main user outside the route clerk code' do
    sign_in @admin

    put duplicate_employee_url(id: @clerk_code), params: { main_user_id: users(:user_demo).id }
    assert_response :not_found
    assert User.exists?(@merge_user.id)
  end
end
