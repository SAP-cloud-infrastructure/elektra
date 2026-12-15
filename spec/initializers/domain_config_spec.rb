require 'time'
require_relative '../../config/initializers/domain_config'

test_config = {
  'domains' => [
    {
      'name' => 'any domain',
      'regex' => '.*',
      'floating_ip_networks' => [
        'FloatingIP-external-%DOMAIN_NAME%-07',
        'FloatingIP-external-%DOMAIN_NAME%-06',
        'FloatingIP-external-%DOMAIN_NAME%-05',
        'FloatingIP-external-%DOMAIN_NAME%-04',
        'FloatingIP-external-%DOMAIN_NAME%-03',
        'FloatingIP-external-%DOMAIN_NAME%-02',
        'FloatingIP-external-%DOMAIN_NAME%-01',
        'FloatingIP-external-%DOMAIN_NAME%',
        'Converged Cloud External'
      ],
      'dns_c_subdomain' => true,
      'check_cidr_range' => true,
      'oidc_provider' => true,
      'terms_of_use_name' => 'actual_terms',
      'banners' => [
        { 'id' => 'survey', 'location' => 'identity:domain', 'variant' => 'callout', 'text' => 'Survey' },
        { 'id' => 'aurora', 'location' => 'identity:project', 'variant' => 'switcher-notice', 'text' => 'Aurora' },
        { 'id' => 'past', 'location' => 'identity:domain', 'variant' => 'callout', 'text' => 'Old',
          'end_date' => '2000-01-01 00:00:00' },
        { 'id' => 'future', 'location' => 'identity:domain', 'variant' => 'callout', 'text' => 'Soon',
          'start_date' => '2999-01-01 00:00:00' },
        { 'id' => 'bad', 'location' => 'identity:domain', 'variant' => 'callout', 'text' => 'Bad',
          'end_date' => 'not-a-date' }
      ]
    },
    {
      'name' => 'marioworld',
      'regex' => '^marioworld-.*$',
      'disabled_plugins' => [
        'reports',
        'masterdata_cockpit',
        'webconsole',
        'dns_service',
        'email_service'
      ],
      'disabled_features' => [
        'documentation',
        'support',
        'domain_switcher',
        'internal_help_links',
        'terms_of_use',
        'networking_backup'
      ],
      'enabled_features' => [
        'support'  # re-enable support despite being in disabled_features
      ],
      'terms_of_use_name' => 'marioworld_terms',
      'floating_ip_networks' => ['FloatingIP-external-marioworld-01'],
      'dns_c_subdomain' => false,
      'check_cidr_range' => false,
      'federation' => true,
      'oidc_provider' => false,
      'idp' => 'https://mario.world.corp',
      'banners' => []
    },
    {
      'name' => 'marioworld-and-luigi',
      'regex' => '^marioworld-and-luigi.*$',
      'idp' => 'https://marioworld-and-luigi.world.corp',
      'idp_name' => 'luigi-ias',
      'federation_protocol' => 'saml2'
    }
  ]
}

describe DomainConfig do
  # Mock Rails.logger to avoid dependency issues during testing
  before(:each) do
    unless defined?(Rails)
      stub_const('Rails', double('Rails'))
    end
    allow(Rails).to receive(:logger).and_return(double('Logger', debug: nil, info: nil, warn: nil))
  end

  it 'contains a class variable domain_config_file' do
    expect(DomainConfig.class_variable_get(:@@domain_config_file)).to be_a(Hash)
  end

  describe 'test config with marioworld' do
    before :each do
      DomainConfig.class_variable_set(:@@domain_config_file, test_config)
    end

    describe '#initialize' do
      it 'merges configs for regular domain (only matches "any domain")' do
        config = DomainConfig.new('regular-domain')
        domain_config = config.instance_variable_get(:@domain_config)
        
        expect(domain_config['dns_c_subdomain']).to be true # from any domain config
        expect(domain_config['check_cidr_range']).to be true #
        expect(domain_config['terms_of_use_name']).to eq('actual_terms') # from any domain config
        expect(domain_config['federation']).to be_nil # not set in any domain config
      end

      it 'merges configs for marioworld domain (matches "any domain" and "marioworld")' do
        config = DomainConfig.new('marioworld-domain')
        domain_config = config.instance_variable_get(:@domain_config)
        
        # Should have properties from both configs, with marioworld overriding any domain config
        expect(domain_config['dns_c_subdomain']).to be false # overridden by marioworld domain config
        expect(domain_config['check_cidr_range']).to be false # overridden by marioworld domain config
        expect(domain_config['terms_of_use_name']).to eq('marioworld_terms') # overridden by marioworld domain config
        expect(domain_config['federation']).to be true # from marioworld domain config
        expect(domain_config['idp']).to eq('https://mario.world.corp') # from marioworld domain config
      end

      it 'merges configs for specific marioworld domain (matches all three)' do
        config = DomainConfig.new('marioworld-and-luigi-test')
        domain_config = config.instance_variable_get(:@domain_config)
        
        # Should have properties from all configs, with most specific overriding
        expect(domain_config['dns_c_subdomain']).to be false # from marioworld domain config
        expect(domain_config['federation']).to be true # from marioworld domain config
        expect(domain_config['idp']).to eq('https://marioworld-and-luigi.world.corp') # overridden by specific child config
        expect(domain_config['terms_of_use_name']).to eq('marioworld_terms') # from marioworld domain config
      end
    end

    describe '#plugin_hidden?' do
      it 'returns false for regular domain (no disabled plugins)' do
        config = DomainConfig.new('regular-domain')
        expect(config.plugin_hidden?('reports')).to be false # not set in any domain config
      end

      it 'returns true if the plugin is disabled in marioworld domain' do
        config = DomainConfig.new('marioworld-domain')
        expect(config.plugin_hidden?('reports')).to be true # from marioworld domain config
        expect(config.plugin_hidden?('masterdata_cockpit')).to be true # from marioworld domain config
      end

      it 'returns false if the plugin is not disabled in marioworld domain' do
        config = DomainConfig.new('marioworld-domain')
        expect(config.plugin_hidden?('some_other_plugin')).to be false # not set in marioworld domain config
      end

      it 'works with specific marioworld domain (inherits disabled plugins)' do
        config = DomainConfig.new('marioworld-and-luigi-test')
        expect(config.plugin_hidden?('reports')).to be true # from marioworld domain config
      end
    end

    describe '#floating_ip_networks' do
      it 'returns networks with domain substitution for regular domain' do
        config = DomainConfig.new('regular-domain')
        networks = config.floating_ip_networks
        
        expect(networks).to include('FloatingIP-external-regular-domain-07') # from any domain config
        expect(networks).to include('FloatingIP-external-regular-domain') # from any domain config
        expect(networks).to include('Converged Cloud External') # from any domain config
        expect(networks.length).to eq(9)
      end

      it 'returns marioworld-specific networks for marioworld domain' do
        config = DomainConfig.new('marioworld-domain')
        networks = config.floating_ip_networks
        
        # Should use marioworld config networks, not the general ones
        expect(networks).to eq(['FloatingIP-external-marioworld-01']) # from marioworld domain config
      end

      it 'replaces %DOMAIN_NAME% with the scoped domain name' do
        config = DomainConfig.new('test-domain')
        networks = config.floating_ip_networks
        
        expect(networks.first).to eq('FloatingIP-external-test-domain-07') # from any domain config
      end

      it 'inherits marioworld networks for specific marioworld domain' do
        config = DomainConfig.new('marioworld-and-luigi-test')
        networks = config.floating_ip_networks
        
        # Should inherit from marioworld config since specific config doesn't override
        expect(networks).to eq(['FloatingIP-external-marioworld-01'])# from marioworld domain config
      end
    end

    describe '#dns_c_subdomain?' do
      it 'returns true for regular domain (from any domain config)' do
        config = DomainConfig.new('regular-domain')
        expect(config.dns_c_subdomain?).to be true # from any domain config
      end

      it 'returns false for marioworld domain (overridden by marioworld config)' do
        config = DomainConfig.new('marioworld-domain')
        expect(config.dns_c_subdomain?).to be false # from marioworld domain config
      end

      it 'returns false for specific marioworld domain (inherited from marioworld config)' do
        config = DomainConfig.new('marioworld-and-luigi-test')
        expect(config.dns_c_subdomain?).to be false # from marioworld domain config
      end
    end

    describe '#check_cidr_range?' do
      it 'returns true for regular domain (from any domain config)' do
        config = DomainConfig.new('regular-domain')
        expect(config.check_cidr_range?).to be true # from any domain config
      end

      it 'returns false for marioworld domain (overridden by marioworld config)' do
        config = DomainConfig.new('marioworld-domain')
        expect(config.check_cidr_range?).to be false # from marioworld domain config
      end

      it 'returns false for specific marioworld domain (inherited from marioworld config)' do
        config = DomainConfig.new('marioworld-and-luigi-test')
        expect(config.check_cidr_range?).to be false # from marioworld domain config
      end
    end

    describe '#feature_hidden?' do
      it 'returns false for regular domain (no disabled features)' do
        config = DomainConfig.new('regular-domain')
        expect(config.feature_hidden?('documentation')).to be false # not set in any domain config
      end

      it 'returns true if the feature is disabled in marioworld domain' do
        config = DomainConfig.new('marioworld-domain')
        expect(config.feature_hidden?('documentation')).to be true # from marioworld domain config
        expect(config.feature_hidden?('domain_switcher')).to be true # from marioworld domain config
      end

      it 'returns false if the feature is not disabled' do
        config = DomainConfig.new('marioworld-domain')
        expect(config.feature_hidden?('some_other_feature')).to be false # not set in marioworld domain config
      end

      it 'returns false if feature is in both disabled_features and enabled_features (enabled takes precedence)' do
        config = DomainConfig.new('marioworld-domain')
        # 'support' is in both disabled_features and enabled_features
        expect(config.feature_hidden?('support')).to be false # enabled_features takes precedence
      end

      it 'inherits disabled features for specific marioworld domain' do
        config = DomainConfig.new('marioworld-and-luigi-test')
        expect(config.feature_hidden?('documentation')).to be true # from marioworld domain config
        expect(config.feature_hidden?('support')).to be false # re-enabled via enabled_features
      end
    end

    describe '#banners' do
      it 'returns banners matching the location' do
        config = DomainConfig.new('regular-domain')
        ids = config.banners('identity:domain').map { |b| b['id'] }
        expect(ids).to include('survey')
        expect(ids).not_to include('aurora') # different location
      end

      it 'excludes banners whose end_date has passed' do
        config = DomainConfig.new('regular-domain')
        expect(config.banners('identity:domain').map { |b| b['id'] }).not_to include('past')
      end

      it 'excludes banners whose start_date is in the future' do
        config = DomainConfig.new('regular-domain')
        expect(config.banners('identity:domain').map { |b| b['id'] }).not_to include('future')
      end

      it 'includes a banner at the exact end_date boundary (inclusive)' do
        config = DomainConfig.new('regular-domain')
        now = Time.parse('2500-06-01 12:00:00')
        allow(Time).to receive(:current).and_return(now)
        config.instance_variable_set(:@domain_config,
          { 'banners' => [{ 'id' => 'edge', 'location' => 'x', 'end_date' => '2500-06-01 12:00:00' }] })
        expect(config.banners('x').map { |b| b['id'] }).to include('edge')
      end

      it 'includes (fails open on) a banner with an unparseable date and warns' do
        expect(Rails.logger).to receive(:warn)
        config = DomainConfig.new('regular-domain')
        expect(config.banners('identity:domain').map { |b| b['id'] }).to include('bad')
      end

      it 'replaces the inherited list for a more specific domain' do
        config = DomainConfig.new('marioworld-domain')
        expect(config.banners('identity:domain')).to eq([])
      end

      it 'returns [] when no banners key is present' do
        config = DomainConfig.new('regular-domain')
        config.instance_variable_set(:@domain_config, {})
        expect(config.banners('identity:domain')).to eq([])
      end
    end

    describe '#federation?' do
      it 'returns false for regular domain' do
        config = DomainConfig.new('regular-domain')
        expect(config.federation?).to be false # not set in any domain config
      end

      it 'returns true for marioworld domain' do
        config = DomainConfig.new('marioworld-domain')
        expect(config.federation?).to be true # from marioworld domain config
      end

      it 'inherits federation setting for specific marioworld domain' do
        config = DomainConfig.new('marioworld-and-luigi-test')
        expect(config.federation?).to be true # from marioworld domain config
      end
    end

    describe '#terms_of_use_name' do
      it 'returns actual_terms for regular domain' do
        config = DomainConfig.new('regular-domain')
        expect(config.terms_of_use_name).to eq('actual_terms') # from any domain config
      end

      it 'returns marioworld_terms for marioworld domain' do
        config = DomainConfig.new('marioworld-domain')
        expect(config.terms_of_use_name).to eq('marioworld_terms') # from marioworld domain config
      end

      it 'inherits marioworld terms for specific marioworld domain' do
        config = DomainConfig.new('marioworld-and-luigi-test')
        expect(config.terms_of_use_name).to eq('marioworld_terms') # from marioworld domain config
      end
    end

    describe '#idp?' do
      it 'returns false for regular domain' do
        config = DomainConfig.new('regular-domain')
        expect(config.idp?).to be false
      end

      it 'returns marioworld idp object for general marioworld domain' do
        config = DomainConfig.new('marioworld-domain')
        expect(config.idp?.url).to eq(URI.encode_www_form_component('https://mario.world.corp')) # from marioworld domain config
        expect(config.idp?.name).to eq('sap-ias') # default idp_name
      end

      it 'returns overridden idp object for specific marioworld domain' do
        config = DomainConfig.new('marioworld-and-luigi-test')
        expect(config.idp?.url).to eq(URI.encode_www_form_component('https://marioworld-and-luigi.world.corp')) # from marioworld child config
        expect(config.idp?.name).to eq('luigi-ias') # overridden idp_name
      end
    end

    describe '#idp_name' do
      it 'returns default sap-ias for regular domain' do
        config = DomainConfig.new('regular-domain')
        expect(config.idp_name).to eq('sap-ias') # default
      end

      it 'returns default sap-ias for marioworld domain (not overridden)' do
        config = DomainConfig.new('marioworld-domain')
        expect(config.idp_name).to eq('sap-ias') # default, not set in marioworld config
      end

      it 'returns overridden idp_name for specific marioworld domain' do
        config = DomainConfig.new('marioworld-and-luigi-test')
        expect(config.idp_name).to eq('luigi-ias') # from marioworld child config
      end
    end

    describe '#federation_protocol' do
      it 'returns default openid for regular domain' do
        config = DomainConfig.new('regular-domain')
        expect(config.federation_protocol).to eq('openid') # default
      end

      it 'returns default openid for marioworld domain (not overridden)' do
        config = DomainConfig.new('marioworld-domain')
        expect(config.federation_protocol).to eq('openid') # default, not set in marioworld config
      end

      it 'returns overridden federation_protocol for specific marioworld domain' do
        config = DomainConfig.new('marioworld-and-luigi-test')
        expect(config.federation_protocol).to eq('saml2') # from marioworld child config
      end
    end

    describe '#federation_custom_auth_url' do
      it 'returns nil when not configured' do
        config = DomainConfig.new('regular-domain')
        expect(config.federation_custom_auth_url).to be_nil
      end
    end

    describe '#oidc_provider?' do
      it 'returns true for regular domain (from any domain config)' do
        config = DomainConfig.new('regular-domain')
        expect(config.oidc_provider?).to be true # from any domain config
      end

      it 'returns false for marioworld domain (overridden by marioworld config)' do
        config = DomainConfig.new('marioworld-domain')
        expect(config.oidc_provider?).to be false # from marioworld domain config
      end

      it 'returns false for specific marioworld domain (inherited from marioworld config)' do
        config = DomainConfig.new('marioworld-and-luigi-test')
        expect(config.oidc_provider?).to be false # from marioworld domain config
      end
    end

    describe 'marioworld behavior' do
      it 'demonstrates complete marioworld chain' do
        config = DomainConfig.new('marioworld-and-luigi-test')
        
        # From "any domain" (base layer)
        expect(config.floating_ip_networks).not_to include('Converged Cloud External')
        
        # From "marioworld" (middle layer) - overrides base
        expect(config.federation?).to be true
        expect(config.dns_c_subdomain?).to be false
        expect(config.plugin_hidden?('reports')).to be true
        expect(config.oidc_provider?).to be false 
        
        # From "marioworld-and-luigi" (top layer) - overrides middle
        expect(config.idp?.url).to eq(URI.encode_www_form_component('https://marioworld-and-luigi.world.corp'))
      end

      it 'shows different marioworld for different domains' do
        regular_config = DomainConfig.new('some-regular-domain')
        marioworld_config = DomainConfig.new('marioworld-something')
        specific_config = DomainConfig.new('marioworld-and-luigi-something')
        
        # Regular domain - only inherits from "any domain"
        expect(regular_config.dns_c_subdomain?).to be true
        expect(regular_config.federation?).to be false
        expect(regular_config.oidc_provider?).to be true
        
        # General marioworld domain - inherits from "any domain" + "marioworld"
        expect(marioworld_config.dns_c_subdomain?).to be false
        expect(marioworld_config.federation?).to be true
        expect(marioworld_config.oidc_provider?).to be false
        expect(marioworld_config.idp?.url).to eq(URI.encode_www_form_component('https://mario.world.corp'))
        
        # Specific marioworld (marioworld-and-luigi) domain - inherits from all three
        expect(specific_config.dns_c_subdomain?).to be false
        expect(specific_config.federation?).to be true
        expect(specific_config.oidc_provider?).to be false
        expect(specific_config.idp?.url).to eq(URI.encode_www_form_component('https://marioworld-and-luigi.world.corp'))
      end
    end
  end
end