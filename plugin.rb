# frozen_string_literal: true

# name: discourse-kpop-charts
# about: K-pop 榜单展示与专辑/艺人自动关联
# version: 1.0.0
# authors: kpann
# required_version: 2026.11.0-latest.1

enabled_site_setting :kpop_charts_enabled
register_asset "stylesheets/kpop-charts.scss"
register_asset "stylesheets/kpop-charts-inline.scss"

module ::DiscourseKpopCharts
  PLUGIN_NAME = "discourse-kpop-charts"
end

require_relative "lib/discourse_kpop_charts/engine"
require_relative "lib/discourse_kpop_charts/http_client"
require_relative "lib/discourse_kpop_charts/source_label"
require_relative "lib/discourse_kpop_charts/normalizer"
require_relative "lib/discourse_kpop_charts/seed"
require_relative "lib/discourse_kpop_charts/alias_matcher"
require_relative "lib/discourse_kpop_charts/album_matcher"
require_relative "lib/discourse_kpop_charts/dataset_cache"
require_relative "lib/discourse_kpop_charts/topic_matcher"
require_relative "lib/discourse_kpop_charts/topic_associator"
require_relative "lib/discourse_kpop_charts/fan_payload_builder"
require_relative "lib/discourse_kpop_charts/importer"
require_relative "lib/discourse_kpop_charts/payload_builder"
require_relative "lib/discourse_kpop_charts/hanteo_sync"
require_relative "lib/discourse_kpop_charts/hanteo_detail_sync"
require_relative "lib/discourse_kpop_charts/stage_sync"
require_relative "lib/discourse_kpop_charts/circle_sync"
require_relative "lib/discourse_kpop_charts/ichart_importer"
require_relative "lib/discourse_kpop_charts/match_candidate_builder"
require_relative "lib/discourse_kpop_charts/match_decision_applier"
require_relative "lib/discourse_kpop_charts/sync_coordinator"

after_initialize do
  if defined?(DiscourseWorkflows)
    require_relative "lib/discourse_kpop_charts/workflows/resolve_matches/v1"
    if respond_to?(:register_discourse_workflows_node)
      register_discourse_workflows_node { DiscourseKpopCharts::Workflows::ResolveMatches::V1 }
    end
  end

  require_relative "app/jobs/scheduled/kpop_charts_scheduled_sync"
  require_relative "app/jobs/scheduled/kpop_charts_sync_ichart"
  require_relative "app/jobs/scheduled/kpop_charts_retention"
  require_relative "app/jobs/regular/kpop_charts_sync_all"
  register_topic_custom_field_type("kpop_artist_keys", :json)
  register_topic_custom_field_type("kpop_album_key", :string)
  register_topic_custom_field_type("kpop_match_source", :string)
  register_topic_custom_field_type("kpop_match_confidence", :string)

  Discourse::Application.routes.append do
    get "/kpop-charts/topic/:topic_id" => "discourse_kpop_charts/charts#show",
        constraints: { topic_id: /\d+/ }
    post "/kpop-charts/preview" => "discourse_kpop_charts/preview#match"
    get "/kpop-charts/search" => "discourse_kpop_charts/preview#search"
    get "/kpop-charts/embed" => "discourse_kpop_charts/embeds#show"
    get "/kpop-charts/ichart-detail" => "discourse_kpop_charts/ichart_details#show"
    get "/kpop-charts/matching/pending" => "discourse_kpop_charts/matching#pending"
    post "/kpop-charts/matching/decisions" => "discourse_kpop_charts/matching#decisions"
    post "/kpop-charts/sync" => "discourse_kpop_charts/sync#create"
  end

  on(:post_created) do |post, _opts, _user|
    next if !SiteSetting.kpop_charts_enabled || post.post_number != 1
    ::DiscourseKpopCharts::TopicAssociator.new(post.topic).associate!
  end

  on(:post_edited) do |post, topic, _user|
    next if !SiteSetting.kpop_charts_enabled || post.post_number != 1
    ::DiscourseKpopCharts::TopicAssociator.new(topic).associate!
  end
end
