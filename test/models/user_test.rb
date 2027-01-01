require 'test_helper'
require 'minitest/mock'

class UserTest < ActiveSupport::TestCase
  test 'HR departure remains inactive after the Devise lock expiry' do
    user = users(:user_eric)
    profiles(:eric_profile).update!(leave_company_date: 2.days.ago.to_date)
    user.update_columns(locked_at: 2.days.ago)

    refute user.reload.active_for_authentication?
    assert_equal :locked, user.inactive_message
  end

  test 'HR departure revokes issued JWTs and OAuth credentials' do
    user = users(:user_eric)
    profile = profiles(:eric_profile)
    user.allowlisted_jwts.create!(jti: SecureRandom.uuid, aud: 'test', exp: 1.day.from_now)
    token = user.access_tokens.create!(application_id: oauth_applications(:oauth_app_test).id,
                                       token: SecureRandom.hex(32), expires_in: 1.hour.to_i)
    grant = user.access_grants.create!(application_id: oauth_applications(:oauth_app_test).id,
                                       token: SecureRandom.hex(32), expires_in: 1.hour.to_i,
                                       redirect_uri: 'https://oauth2id-test.test/callback')

    NcUap.stub(:nc_leaved_users, [[profile.clerk_code, 2.days.ago.to_date.iso8601]]) do
      NcUap.lock_leaved_users
    end

    assert profile.reload.leave_company_date.present?
    refute user.reload.active_for_authentication?
    assert_empty user.allowlisted_jwts
    assert token.reload.revoked_at.present?
    assert grant.reload.revoked_at.present?
  end

  test 'User valid' do
    user_eric = users(:user_eric)
    assert user_eric.valid?
    assert_equal user_eric.departments.count, 3
    assert_equal user_eric.positions.count, 2
    assert_equal user_eric.user_sign_in_histories.count, 2
  end

  test 'omniauth never resolves a blank or malformed identity to an employee' do
    assert_nil profiles(:eric_profile).wecom_id

    [nil, '', '  ', false, [], {}, 1].each do |uid|
      auth = OmniAuth::AuthHash.new(provider: 'qiye_web', uid: uid)
      assert_nil User.from_omniauth(auth), "accepted invalid uid #{uid.inspect}"
    end
    assert_nil User.from_omniauth(nil)
  end

  test 'omniauth resolves a verified identity by wecom id' do
    profiles(:eric_profile).update!(wecom_id: 'verified-employee')
    auth = OmniAuth::AuthHash.new(provider: 'qiye_web', uid: 'verified-employee')

    assert_equal users(:user_eric), User.from_omniauth(auth)
  end

  test 'omniauth retains the username fallback for a verified identity' do
    auth = OmniAuth::AuthHash.new(provider: 'qiye_web', uid: users(:user_eric).username)

    assert_equal users(:user_eric), User.from_omniauth(auth)
  end

  test 'omniauth rejects an unknown identity' do
    auth = OmniAuth::AuthHash.new(provider: 'qiye_web', uid: 'unknown-employee')

    assert_nil User.from_omniauth(auth)
  end
end
