# frozen_string_literal: true

require "rails_helper"

RSpec.describe PrettyText do
  it "renders a standalone shortcode as an embed shell" do
    html = PrettyText.cook("[kpop-chart]")

    expect(html).to include('<div class="kpop-chart-embed"></div>')
  end

  it "keeps allowlisted attributes" do
    html = PrettyText.cook(
      '[kpop-chart artist="illit" album="illit--break-even--2026" style="list" sections="ichart,sales"]',
    )

    expect(html).to include('data-artist="illit"')
    expect(html).to include('data-album="illit--break-even--2026"')
    expect(html).to include('data-style="list"')
    expect(html).to include('data-sections="ichart,sales"')
  end

  it "drops unknown attributes" do
    html = PrettyText.cook('[kpop-chart onclick="alert(1)" data-extra="x" artist="illit"]')

    expect(html).not_to include("onclick")
    expect(html).not_to include("data-extra")
    expect(html).to include('data-artist="illit"')
  end

  it "strips angle brackets and quotes from values" do
    html = PrettyText.cook('[kpop-chart artist="<script>alert(1)</script>"]')

    expect(html).not_to include("<script>")
    expect(html).to include('data-artist="scriptalert(1)/script"')
  end

  it "ignores event handler attributes inside malformed values" do
    html = PrettyText.cook("[kpop-chart id=\"1' onerror='alert(1)'\"]")

    expect(html).not_to include("onerror")
    expect(html).to include('<div class="kpop-chart-embed"></div>')
  end

  it "does not match an inline occurrence" do
    html = PrettyText.cook("前 [kpop-chart] 后")

    expect(html).not_to include("kpop-chart-embed")
    expect(html).to include("[kpop-chart]")
  end
end

