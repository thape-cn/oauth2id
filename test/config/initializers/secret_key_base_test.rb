require 'securerandom'
require 'test_helper'

class SecretKeyBaseTest < ActiveSupport::TestCase
  test 'rejects the formerly published sample value' do
    error = assert_raises(ArgumentError) do
      Oauth2id::SecretKeyBase.validate!(Oauth2id::SecretKeyBase::PUBLIC_SAMPLE_VALUE)
    end

    assert_includes error.message, 'bin/rails secret'
    assert_includes error.message, 'invalidates all existing sessions'
  end

  test 'accepts an installation-specific value' do
    assert_nil Oauth2id::SecretKeyBase.validate!(SecureRandom.hex(64))
  end
end
