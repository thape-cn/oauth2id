# frozen_string_literal: true

module Oauth2id
  module SecretKeyBase
    PUBLIC_SAMPLE_VALUE =
      '70cd257b978b05a77f66d68948e02f756d83a86567e376bb7c362357a9523d6ca' \
      '1968756f3058fb1b8a90facc0742cd0fb5e07d61b41e8ec637e801c8ef06d23'

    def self.validate!(value)
      return unless value == PUBLIC_SAMPLE_VALUE

      raise ArgumentError,
            'The configured secret_key_base is the public value formerly shipped in ' \
            'config/credentials.yml.sample. ' \
            'Generate a unique replacement with bin/rails secret, update the encrypted credentials, and restart ' \
            'every application instance. This rotation invalidates all existing sessions.'
    end
  end
end

Oauth2id::SecretKeyBase.validate!(Rails.application.secret_key_base)
