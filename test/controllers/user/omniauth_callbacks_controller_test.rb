require 'test_helper'

class OmniauthCallbacksControllerTest < ActionDispatch::IntegrationTest
  test 'HR departed user cannot sign in through a valid WeCom callback' do
    user = users(:user_eric)
    profile = profiles(:eric_profile)
    profile.update!(wecom_id: 'departed-wecom', leave_company_date: 2.days.ago.to_date)
    user.update_columns(locked_at: 2.days.ago)

    OmniAuth.config.test_mode = true
    OmniAuth.config.mock_auth[:qiye_web] = OmniAuth::AuthHash.new(provider: 'qiye_web', uid: profile.wecom_id)

    assert_no_difference ['UserSignInHistory.count', 'AllowlistedJwt.count'] do
      get user_qiye_web_omniauth_callback_path
    end

    assert_redirected_to new_user_session_path
    assert_nil request.env['warden'].user
    get jwts_path
    assert_redirected_to new_user_session_path
  ensure
    OmniAuth.config.mock_auth.delete(:qiye_web)
    OmniAuth.config.test_mode = false
  end

  %i[get post].each do |method|
    test "forged #{method} WeCom callback cannot create an authenticated session" do
      assert_no_difference ['UserSignInHistory.count', 'AllowlistedJwt.count'] do
        public_send(method, user_qiye_web_omniauth_callback_path,
                    params: { code: 'forged-code', state: 'forged-state' })
      end

      assert_response :redirect
      assert_equal :csrf_detected, request.env['omniauth.error.type']
      assert_nil request.env['omniauth.auth']
      assert_nil request.env['warden'].user

      get root_path
      assert_redirected_to new_user_session_path
      get jwts_path
      assert_redirected_to new_user_session_path
    end
  end
end
