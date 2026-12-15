module BannerHelper
  VARIANT_PARTIALS = {
    "callout" => "application/banners/callout",
  }.freeze

  ALLOWED_LINK_SCHEMES = %w[http https].freeze

  def render_banners(location)
    return "".html_safe unless @domain_config

    rendered = @domain_config.banners(location).map do |banner|
      partial = VARIANT_PARTIALS[banner["variant"].to_s]
      next unless partial
      next if banner["text"].to_s.strip.empty?
      render partial: partial, locals: { banner: substitute_banner_urls(banner) }
    end.compact

    safe_join(rendered)
  end

  private

  def substitute_banner_urls(banner)
    return banner unless banner["link_url"]
    url = banner["link_url"].to_s
      .gsub("%REGION%", CGI.escape(current_region.to_s))
      .gsub("%PROJECT_ID%", CGI.escape(@scoped_project_id.to_s))
      .gsub("%DOMAIN_NAME%", CGI.escape(@scoped_domain_name.to_s))
    banner.merge("link_url" => safe_link_url(url))
  end

  # Returns the URL only if it uses an allowed (http/https) scheme; otherwise nil,
  # so the partial renders no link. Guards against javascript:/data: URLs from config.
  def safe_link_url(url)
    scheme = URI.parse(url).scheme
    ALLOWED_LINK_SCHEMES.include?(scheme&.downcase) ? url : nil
  rescue URI::InvalidURIError
    nil
  end
end
