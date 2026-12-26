# frozen_string_literal: true

module DiscourseKpopCharts
  class Seed
    def self.artists!(path = nil)
      path ||= File.expand_path("../../db/fixtures/kpop_artists.json", __dir__)
      data = JSON.parse(File.read(path))
      data.each do |row|
        artist = KpopArtist.find_or_initialize_by(key: row["key"])
        artist.display_name = row["display_name"]
        artist.tag_name = row["tag_name"]
        artist.kind = row["kind"].presence || "group"
        artist.names = row["names"] || {}
        artist.save!

        ko_names = Array(row.dig("names", "ko"))
        aliases = [row["display_name"], *ko_names, *Array(row.dig("names", "aliases"))].compact
        ko_names.each do |ko|
          aliases << "#{ko}(#{row["display_name"]})"
          aliases << "#{ko} (#{row["display_name"]})"
          aliases << "#{row["display_name"]}(#{ko})"
          aliases << "#{row["display_name"]} (#{ko})"
        end

        aliases.map(&:strip).reject(&:blank?).uniq.each do |value|
          normalized = Normalizer.key(value)
          next if normalized.blank?

          record = KpopArtistAlias.find_or_initialize_by(artist: artist, normalized: normalized)
          record.alias_text = value
          record.match_policy = value.length < 3 ? "exact_field" : "token"
          record.min_length = 3
          record.save!
        end
      end
      KpopArtist.count
    end

    def self.stages!(path = nil)
      path ||= File.expand_path("../../db/fixtures/kpop_stages.json", __dir__)
      return 0 unless File.exist?(path)

      data = JSON.parse(File.read(path))
      data.each do |row|
        record = KpopStageRecord.find_or_initialize_by(
          artist_key: row["artist_key"],
          album_key: row["album_key"],
          show_name: row["show_name"],
          performed_on: row["performed_on"],
        )
        record.result = row["result"].presence || "appearance"
        record.note = row["note"]
        record.source_url = row["source_url"]
        record.save!
      end
      KpopStageRecord.count
    end
  end
end
