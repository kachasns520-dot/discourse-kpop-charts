# frozen_string_literal: true

require "rails_helper"
require "yaml"

RSpec.describe DiscourseKpopCharts do
  let(:plugin_root) { File.expand_path("..", __dir__) }

  def flatten(hash, prefix = "")
    hash.each_with_object({}) do |(key, value), result|
      full_key = prefix.empty? ? key.to_s : "#{prefix}.#{key}"
      if value.is_a?(Hash)
        result.merge!(flatten(value, full_key))
      else
        result[full_key] = value
      end
    end
  end

  def keys_for(locale, file)
    data = YAML.safe_load(File.read(File.join(plugin_root, "config/locales", file)))
    flatten(data.fetch(locale))
  end

  it "has all plugin site settings translated in en and zh_CN" do
    settings = YAML.safe_load(File.read(File.join(plugin_root, "config/settings.yml")))
    setting_keys = settings.fetch("plugins").keys

    en = keys_for("en", "server.en.yml")
    zh = keys_for("zh_CN", "server.zh_CN.yml")

    setting_keys.each do |key|
      expect(en).to include("site_settings.#{key}")
      expect(zh).to include("site_settings.#{key}")
    end
  end

  it "keeps client locale keys in parity" do
    en = keys_for("en", "client.en.yml")
    zh = keys_for("zh_CN", "client.zh_CN.yml")

    expect(en.keys.sort).to eq(zh.keys.sort)
    expect(en).to include("js.discourse_workflows.nodes.action:kpop_resolve_matches")
    expect(zh).to include("js.discourse_workflows.nodes.action:kpop_resolve_matches")
    expect(en).to include(
      "js.discourse_workflows.node_descriptions.action:kpop_resolve_matches",
    )
    expect(zh).to include(
      "js.discourse_workflows.node_descriptions.action:kpop_resolve_matches",
    )
  end

  it "has no hardcoded CJK strings left in frontend components" do
    files =
      Dir.glob(File.join(plugin_root, "assets/javascripts/**/*.{js,gjs}"))

    files.each do |file|
      content = File.read(file)
      expect(content).not_to match(/\p{Han}/), "hardcoded CJK found in #{file}"
    end
  end
end
