require 'test_helper'

class ProfileTest < ActiveSupport::TestCase
  test 'User eric profile valid' do
    eric = users(:user_eric)
    assert eric.profile.valid?
  end

  test 'display attributes use an explicit non-secret allowlist' do
    profile = profiles(:eric_profile)
    expected_attributes = %w[title gender phone clerk_code chinese_name]

    assert_equal expected_attributes, Profile::DISPLAY_ATTRIBUTES
    assert_equal expected_attributes, profile.display_attributes.keys
    assert_equal profile.attributes.slice(*Profile::DISPLAY_ATTRIBUTES), profile.display_attributes
    refute_includes profile.display_attributes, 'id'
    refute_includes profile.display_attributes, 'user_id'
  end
end
