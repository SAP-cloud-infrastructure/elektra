require 'yaml'
require 'uri'

# there are unit tests for this file. Have a look at elektra/spec/initializers/domain_config_spec.rb

class DomainConfig
  # the order of the domains is important, the last matching domain will be used
  # we use a class variable to load the config only once
  # and make it possible to override the config in the tests

  # load the domain config from a yaml file and initialize the class
  # use support/domain_config_dev.yaml as fallback for local development

  # check if file exists
  if File.exist?("#{File.dirname(__FILE__)}/../support/domain_config.local.yaml")
    @@domain_config_file = YAML.load_file("#{File.dirname(__FILE__)}/../support/domain_config.local.yaml") || {}
  elsif File.exist?("#{File.dirname(__FILE__)}/../support/domain_config.yaml")
    @@domain_config_file = YAML.load_file("#{File.dirname(__FILE__)}/../support/domain_config.yaml") || {}
  else
    raise 'DomainConfig: No domain config file found'
  end

  def initialize(scoped_domain_name)
    update_domain(scoped_domain_name)
  end

  def update_domain(scoped_domain_name)
    @scoped_domain_name = scoped_domain_name
    # initialize the domain config using the find_config method
    @domain_config = find_config(@@domain_config_file, scoped_domain_name)
  end

  # returns true or false if plugin with name is hidden
  # this method allows to hide plugins for specific domains
  # it is used for building the services menu (config/navigation/*)
  def plugin_hidden?(name)
    @domain_config.fetch('disabled_plugins', []).include?(name.to_s)
  end

  # Returns true if a feature is disabled for the current domain.
  # A feature can be re-enabled for a specific domain using `enabled_features`,
  # which takes precedence over `disabled_features`.
  def feature_hidden?(name)
    disabled = @domain_config.fetch('disabled_features', []).include?(name.to_s)
    enabled = @domain_config.fetch('enabled_features', []).include?(name.to_s)
    disabled && !enabled  # enabled_features takes precedence
  end

  def federation?
    @domain_config.fetch('federation', false)
  end

  def terms_of_use_name
    @domain_config.fetch("terms_of_use_name", "actual_terms")
  end

  def floating_ip_networks
    # fetch floating_ip_networks from config
    # and replace #{domain_name} in each network name with the scoped domain name
    @domain_config.fetch('floating_ip_networks', []).map do |network_name|
      network_name.gsub('%DOMAIN_NAME%', @scoped_domain_name)
    end
  end

  def disabled_dns_providers?
    @domain_config.fetch('disabled_dns_providers', false)
  end

  def dns_c_subdomain?
    @domain_config.fetch('dns_c_subdomain', false)
  end

  def check_cidr_range?
    @domain_config.fetch('check_cidr_range', true)
  end

  def oidc_provider?
    @domain_config.fetch('oidc_provider', false)
  end

  # IdP object bundling the identity provider infos for the federation login.
  # Note: the config is kept flat and backward compatible on purpose (the
  # production domain_config is often maintained externally via secret/helm), so
  # the two fields are read from two separate top-level config keys:
  #   - url:  from the flat `idp` key - the redirect hint passed as the &idp=
  #           query param (URL-encoded). This is NOT the Keystone registration.
  #   - name: from the `idp_name` key - the IdP entity registered in Keystone
  #           (identity_providers/<name>).
  # Guard against re-definition, since this file is loaded both as a Rails
  # initializer and via require_relative in the spec.
  Idp = Struct.new(:url, :name) unless const_defined?(:Idp)

  # Returns an Idp object if an idp is configured for the domain, false otherwise.
  # The guard on false is used by the federation view to decide whether to append
  # the &idp= query param.
  def idp?
    idp_value = @domain_config.fetch('idp', false)
    return false unless idp_value

    Idp.new(URI.encode_www_form_component(idp_value.to_s), idp_name)
  end

  # The identity provider entity name in Keystone (identity_providers/<idp_name>).
  def idp_name
    @domain_config.fetch('idp_name', 'sap-ias')
  end

  # The federation protocol used by the identity provider (protocols/<protocol>).
  def federation_protocol
    @domain_config.fetch('federation_protocol', 'openid')
  end

  # Optional custom WebSSO auth URL for the domain's federated login flow.
  # When set, it replaces the auto-constructed Keystone WebSSO URL entirely
  # (the &idp= param is still appended if idp? is configured).
  def federation_custom_auth_url
    @domain_config.fetch('federation_custom_auth_url', nil)
  end

  def group_management?
    @domain_config.fetch('group_management', false)
  end

  # Returns banner config hashes for the given location whose optional
  # [start_date, end_date] window currently includes the current time.
  # Placeholder substitution and rendering are the view layer's job.
  def banners(location)
    @domain_config.fetch('banners', [])
      .select { |b| b['location'].to_s == location.to_s }
      .select { |b| banner_in_time_window?(b) }
  end

  private

  def banner_in_time_window?(banner)
    now = current_time
    start_ok = within_bound?(banner['start_date']) { |t| now >= t }
    end_ok   = within_bound?(banner['end_date'])   { |t| now <= t }
    start_ok && end_ok
  end

  # Time.current (ActiveSupport, zone-aware) in the full Rails app;
  # falls back to Time.now in the bare unit-test context.
  def current_time
    Time.respond_to?(:current) ? Time.current : Time.now
  end

  # Parses the bound and yields it to the comparison block.
  # Missing bound => true. Unparseable bound => true (fail open) + warn.
  # Uses Time.zone when available (full Rails), falls back to Time.parse.
  def within_bound?(value)
    return true if value.nil? || value.to_s.strip.empty?
    parsed = parse_time(value.to_s)
    return yield(parsed) if parsed
    Rails.logger.warn("DomainConfig: unparseable banner date #{value.inspect}, ignoring bound")
    true
  rescue ArgumentError
    Rails.logger.warn("DomainConfig: unparseable banner date #{value.inspect}, ignoring bound")
    true
  end

  def parse_time(value)
    if Time.respond_to?(:zone) && Time.zone
      Time.zone.parse(value)
    else
      Time.parse(value)
    end
  end

  def find_config(domains_config, scoped_domain_name)
    # Find all domain configs that match the scoped_domain_name using regex
    # This allows for more flexible matching, e.g., subdomains or specific patterns
    # Find ALL domain configurations that match a given domain name (not just the first one).
    matching_configs = domains_config.fetch('domains', []).select do |domain_config|
      regex_pattern = Regexp.new(domain_config.fetch('regex', ''))
      scoped_domain_name =~ regex_pattern
    end
    
    # Merge all matching configs, with more specific ones overriding general ones
    merged_config = {}
    matching_configs.each do |config|
      merged_config = merged_config.merge(config)
    end 
    
    Rails.logger.debug { "DomainConfig: Merging configs for #{scoped_domain_name} with #{matching_configs.size} matching domains" }
    Rails.logger.debug { "DomainConfig: Merged config:\n#{merged_config.inspect}" }

    return merged_config if merged_config.is_a?(Hash)
    raise "DomainConfig: Invalid domain config for #{scoped_domain_name}, expected a Hash, got #{merged_config.class}"
  end
end
