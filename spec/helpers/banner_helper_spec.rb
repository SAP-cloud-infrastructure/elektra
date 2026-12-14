require "spec_helper"

RSpec.describe BannerHelper, type: :helper do
  describe "#render_banners" do
    it "returns empty string when @domain_config is nil" do
      assign(:domain_config, nil)
      expect(helper.render_banners("identity:domain")).to eq("")
    end

    it "renders nothing for an unknown variant" do
      dc = instance_double(DomainConfig,
        banners: [{ "id" => "x", "location" => "identity:domain", "variant" => "bogus", "text" => "hi" }])
      assign(:domain_config, dc)
      expect(helper.render_banners("identity:domain").strip).to eq("")
    end

    it "substitutes %REGION%, %PROJECT_ID% and %DOMAIN_NAME% in link_url" do
      assign(:scoped_project_id, "p1")
      assign(:scoped_domain_name, "d1")
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      banner = { "link_url" => "https://x.%REGION%/%PROJECT_ID%/%DOMAIN_NAME%" }
      result = helper.send(:substitute_banner_urls, banner)
      expect(result["link_url"]).to eq("https://x.eu-de-1/p1/d1")
    end

    it "yields empty string for %PROJECT_ID% when not in project scope" do
      assign(:scoped_project_id, nil)
      assign(:scoped_domain_name, "d1")
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      banner = { "link_url" => "https://x/%PROJECT_ID%/end" }
      expect(helper.send(:substitute_banner_urls, banner)["link_url"]).to eq("https://x//end")
    end

    it "URL-encodes substituted segments" do
      assign(:scoped_project_id, "a/b c")
      assign(:scoped_domain_name, "d1")
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      banner = { "link_url" => "https://x/%PROJECT_ID%" }
      expect(helper.send(:substitute_banner_urls, banner)["link_url"]).to eq("https://x/a%2Fb+c")
    end

    it "drops a link_url with a non-http(s) scheme" do
      assign(:scoped_project_id, "p1")
      assign(:scoped_domain_name, "d1")
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      banner = { "link_url" => "javascript:alert(1)" }
      expect(helper.send(:substitute_banner_urls, banner)["link_url"]).to be_nil
    end

    it "keeps an http(s) link_url" do
      assign(:scoped_project_id, "p1")
      assign(:scoped_domain_name, "d1")
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      banner = { "link_url" => "http://plain.example" }
      expect(helper.send(:substitute_banner_urls, banner)["link_url"]).to eq("http://plain.example")
    end

    it "skips a banner that has no text" do
      dc = instance_double(DomainConfig, banners: [
        { "id" => "s", "location" => "identity:domain", "variant" => "callout", "link_url" => "https://x" },
      ])
      assign(:domain_config, dc)
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      expect(helper.render_banners("identity:domain").strip).to eq("")
    end

    it "renders a callout banner with text and optional link" do
      dc = instance_double(DomainConfig, banners: [
        { "id" => "s", "location" => "identity:domain", "variant" => "callout",
          "text" => "Survey time", "link_url" => "https://survey", "link_label" => "Go" },
      ])
      assign(:domain_config, dc)
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      allow(helper).to receive(:track_outbound_navigation_js).and_return("")
      html = helper.render_banners("identity:domain")
      expect(html).to include("Survey time")
      expect(html).to include("https://survey")
      expect(html).to include("Go")
      expect(html).to include("bs-callout")
    end

    it "renders a callout banner without a link when link_url is absent" do
      dc = instance_double(DomainConfig, banners: [
        { "id" => "s", "location" => "identity:domain", "variant" => "callout", "text" => "No link here" },
      ])
      assign(:domain_config, dc)
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      html = helper.render_banners("identity:domain")
      expect(html).to include("No link here")
      expect(html).not_to include("<a")
    end
  end
end
