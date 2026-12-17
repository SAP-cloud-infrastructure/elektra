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

    it "renders a notice banner with title, two paragraphs and a button" do
      dc = instance_double(DomainConfig, banners: [
        { "id" => "n", "location" => "identity:project", "variant" => "notice", "style" => "aurora",
          "title" => "New Dashboard", "text" => "First paragraph.", "text2" => "Second paragraph.",
          "link_url" => "https://aurora.example", "link_label" => "Have a Look" },
      ])
      assign(:domain_config, dc)
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      allow(helper).to receive(:track_outbound_navigation_js).and_return("")
      html = helper.render_banners("identity:project")
      expect(html).to include("banner-notice")
      expect(html).to include("banner-notice--aurora")
      expect(html).to include("switcher-notice")
      expect(html).to include("New Dashboard")
      expect(html).to include("First paragraph.")
      expect(html).to include("Second paragraph.")
      expect(html).to include("https://aurora.example")
      expect(html).to include("Have a Look")
    end

    it "shows the rocket icon only for the aurora style" do
      aurora = instance_double(DomainConfig, banners: [
        { "id" => "a", "location" => "identity:project", "variant" => "notice", "style" => "aurora", "text" => "x" },
      ])
      assign(:domain_config, aurora)
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      allow(helper).to receive(:track_outbound_navigation_js).and_return("")
      expect(helper.render_banners("identity:project")).to include("rocket-icon")
    end

    it "uses the neutral default theme and no rocket when style is absent" do
      dc = instance_double(DomainConfig, banners: [
        { "id" => "n", "location" => "identity:project", "variant" => "notice", "text" => "Neutral notice." },
      ])
      assign(:domain_config, dc)
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      allow(helper).to receive(:track_outbound_navigation_js).and_return("")
      html = helper.render_banners("identity:project")
      expect(html).to include("banner-notice")
      expect(html).to include("banner-notice--default")
      expect(html).not_to include("switcher-notice")
      expect(html).not_to include("rocket-icon")
      expect(html).to include("Neutral notice.")
    end

    it "falls back to the default style when an unknown style is configured" do
      dc = instance_double(DomainConfig, banners: [
        { "id" => "n", "location" => "identity:project", "variant" => "notice",
          "style" => "does-not-exist", "text" => "Fallback notice." },
      ])
      assign(:domain_config, dc)
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      allow(helper).to receive(:track_outbound_navigation_js).and_return("")
      html = helper.render_banners("identity:project")
      expect(html).to include("banner-notice--default")
      expect(html).to include("Fallback notice.")
    end

    it "ignores style for the callout variant (callout has only a default)" do
      dc = instance_double(DomainConfig, banners: [
        { "id" => "c", "location" => "identity:domain", "variant" => "callout",
          "style" => "aurora", "text" => "Callout stays callout." },
      ])
      assign(:domain_config, dc)
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      allow(helper).to receive(:track_outbound_navigation_js).and_return("")
      html = helper.render_banners("identity:domain")
      expect(html).to include("bs-callout")
      expect(html).to include("Callout stays callout.")
    end

    it "renders a notice banner without the second paragraph when text2 is absent" do
      dc = instance_double(DomainConfig, banners: [
        { "id" => "n", "location" => "identity:project", "variant" => "notice", "style" => "aurora",
          "title" => "T", "text" => "Only one paragraph." },
      ])
      assign(:domain_config, dc)
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      allow(helper).to receive(:track_outbound_navigation_js).and_return("")
      html = helper.render_banners("identity:project")
      expect(html).to include("Only one paragraph.")
    end

    it "renders a banner variant with icon, title, body and button" do
      dc = instance_double(DomainConfig, banners: [
        { "id" => "b", "location" => "object_storage:ceph", "variant" => "banner", "style" => "aurora",
          "title" => "Want S3?", "text" => "Preview it in Aurora.",
          "link_url" => "https://aurora.example/ceph", "link_label" => "Have a Peek" },
      ])
      assign(:domain_config, dc)
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      allow(helper).to receive(:track_outbound_navigation_js).and_return("")
      html = helper.render_banners("object_storage:ceph")
      expect(html).to include("banner-compact")
      expect(html).to include("banner-compact--aurora")
      expect(html).to include("switcher-banner")
      expect(html).to include("Want S3?")
      expect(html).to include("Preview it in Aurora.")
      expect(html).to include("https://aurora.example/ceph")
      expect(html).to include("Have a Peek")
    end

    it "renders a banner variant with the neutral default theme and no rocket" do
      dc = instance_double(DomainConfig, banners: [
        { "id" => "b", "location" => "object_storage:ceph", "variant" => "banner", "text" => "Neutral body." },
      ])
      assign(:domain_config, dc)
      allow(helper).to receive(:current_region).and_return("eu-de-1")
      allow(helper).to receive(:track_outbound_navigation_js).and_return("")
      html = helper.render_banners("object_storage:ceph")
      expect(html).to include("banner-compact--default")
      expect(html).not_to include("switcher-banner")
      expect(html).not_to include("rocketGradient")
      expect(html).to include("Neutral body.")
    end
  end
end
