# frozen_string_literal: true

namespace :kpop_charts do
  desc "Seed K-pop artists and aliases from the ontology fixture"
  task seed_artists: :environment do
    count = DiscourseKpopCharts::Seed.artists!
    puts "kpop_charts: seeded #{count} artists"
  end

  desc "Import a normalized chart JSON file (FILE=/path/to/file.json)"
  task import: :environment do
    path = ENV["FILE"].to_s
    abort "FILE is required" if path.blank?
    summary = DiscourseKpopCharts::Importer.import_file(path)
    puts "kpop_charts: #{summary.inspect}"
  end

  desc "Sync the live iChart ranking from ichart.kr"
  task sync_ichart: :environment do
    summary = DiscourseKpopCharts::IchartImporter.sync!
    puts "kpop_charts: #{summary.inspect}"
  end

  desc "Sync Hanteo weekly album sales"
  task sync_hanteo: :environment do
    summary = DiscourseKpopCharts::HanteoSync.sync!
    puts "kpop_charts: #{summary.inspect}"
  end

  desc "Prune non-latest snapshots older than the retention setting"
  task prune: :environment do
    count = DiscourseKpopCharts::Retention.prune!
    puts "kpop_charts: pruned #{count} snapshots"
  end

  desc "Backfill album topics in category 15"
  task backfill: :environment do
    count = DiscourseKpopCharts::TopicAssociator.backfill_album_topics!
    puts "kpop_charts: backfilled #{count} topics"
  end
end
