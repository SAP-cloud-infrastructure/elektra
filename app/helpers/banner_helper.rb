module BannerHelper
  VARIANT_PARTIALS = {
    "callout" => "application/banners/callout",
    "switcher-notice" => "application/banners/switcher_notice",
    "switcher-banner" => "application/banners/switcher_banner",
  }.freeze

  def render_banners(location)
    return "".html_safe unless @domain_config

    rendered = @domain_config.banners(location).map do |banner|
      partial = VARIANT_PARTIALS[banner["variant"].to_s]
      next unless partial
      render partial: partial, locals: { banner: substitute_banner_urls(banner) }
    end.compact

    safe_join(rendered)
  end

  private

  def substitute_banner_urls(banner)
    return banner unless banner["link_url"]
    url = banner["link_url"].to_s
      .gsub("%REGION%", current_region.to_s)
      .gsub("%PROJECT_ID%", @scoped_project_id.to_s)
      .gsub("%DOMAIN_NAME%", @scoped_domain_name.to_s)
    banner.merge("link_url" => url)
  end
end
