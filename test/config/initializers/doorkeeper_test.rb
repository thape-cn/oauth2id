require 'test_helper'

class DoorkeeperConfigurationTest < ActiveSupport::TestCase
  test 'password grant is disabled while supported grants remain enabled' do
    grant_flows = Doorkeeper.configuration.grant_flows

    refute_includes grant_flows, 'password'
    assert_includes grant_flows, 'authorization_code'
    assert_includes grant_flows, 'client_credentials'
    assert_includes grant_flows, 'implicit_oidc'
  end
end
