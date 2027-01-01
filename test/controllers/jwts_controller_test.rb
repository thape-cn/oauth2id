require 'test_helper'
require 'stringio'

class JwtsControllerTest < ActionDispatch::IntegrationTest
  test 'should go to sign in page' do
    get jwts_url
    assert_response :redirect
  end

  test 'should show index if sign in' do
    sign_in users(:user_eric)
    get jwts_url
    assert_response :success
  end

  test 'creates a JWT without logging the bearer token' do
    user = users(:user_eric)
    token = 'header.payload.signature'
    token_encoder = Object.new
    token_encoder.define_singleton_method(:call) { |_payload| token }
    log_output = StringIO.new
    logger = ActiveSupport::Logger.new(log_output)

    sign_in user
    Warden::JWTAuth::TokenEncoder.stub(:new, token_encoder) do
      Rails.stub(:logger, logger) do
        assert_difference -> { user.allowlisted_jwts.count }, 1 do
          post jwts_url, params: { aud: 'oauth2id_test', exp_hours: 1 }
        end
      end
    end

    assert_redirected_to jwts_path
    assert_equal token, flash[:jwt]
    refute_includes log_output.string, token
  end
end
