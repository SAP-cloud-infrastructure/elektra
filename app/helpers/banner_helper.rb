module BannerHelper
  # Supported banner variants (structure) and the styles (theme) each one offers.
  # Each combination maps to a flat partial app/views/application/banners/<variant>/_<style>.html.haml.
  BANNER_VARIANTS = {
    "callout" => %w[default],
    "notice" => %w[default aurora],
    "banner" => %w[default aurora],
  }.freeze

  DEFAULT_STYLE = "default".freeze

  ALLOWED_LINK_SCHEMES = %w[http https].freeze

  def render_banners(location)
    return "".html_safe unless @domain_config

    rendered = @domain_config.banners(location).map do |banner|
      next if banner["text"].to_s.strip.empty?
      partial = banner_partial(banner)
      next unless partial
      render partial: partial, locals: { banner: substitute_banner_urls(banner) }
    end.compact

    safe_join(rendered)
  end

  private

  # Resolves a banner to its "application/banners/<variant>/<style>" partial,
  # or nil when the variant is unknown or the style is not offered by the variant.
  def banner_partial(banner)
    variant = banner["variant"].to_s
    styles = BANNER_VARIANTS[variant]
    return nil unless styles

    style = banner["style"].to_s.presence || DEFAULT_STYLE
    style = DEFAULT_STYLE unless styles.include?(style)

    "application/banners/#{variant}/#{style}"
  end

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
