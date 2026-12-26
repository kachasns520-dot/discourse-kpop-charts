# frozen_string_literal: true

module DiscourseKpopCharts
  class TopicMatcher
    attr_reader :title, :raw, :tags

    def initialize(title:, raw:, tags: [])
      @title = title.to_s
      @raw = raw.to_s
      @tags =
        Array(tags)
          .map { |tag| tag.respond_to?(:name) ? tag.name : tag }
          .map { |tag| tag.to_s.downcase }
          .reject(&:blank?)
          .uniq
    end

    def artist_match
      matcher = AliasMatcher.new
      tagged = KpopArtist.where(tag_name: tags).pluck(:key)
      return [tagged, 0.95, "tag"] if tagged.any?

      structured = structured_artist_text
      if structured.present?
        keys = matcher.match_all(structured).map(&:key).uniq
        return [keys, 0.90, "structured"] if keys.any?
      end

      title_artist = parsed_title[:artist]
      if title_artist.present?
        keys = matcher.match_all(title_artist).map(&:key).uniq
        return [keys, 0.85, "title"] if keys.any?
      end

      [[], 0.0, "none"]
    end

    def album_data
      album_title = raw[/\*\*(?:专辑|Album)\*\*\s*[：:]\s*(.+)/i, 1]&.strip
      album_title = parsed_title[:album] if album_title.blank?
      return [nil, nil, nil] if album_title.blank?

      date_text = raw[/\*\*(?:发行|Release)\*\*\s*[：:]\s*([0-9]{4}[.\-][0-9]{1,2}[.\-][0-9]{1,2})/i, 1]
      date_text ||= parsed_title[:date]
      release_date = parse_date(date_text)

      type_text = [
        parsed_title[:type],
        raw[/\*\*(?:专辑类型|Type)\*\*\s*[：:]\s*(.+)/i, 1],
      ].compact.join(" ")

      [album_title, release_date, normalize_album_type(type_text)]
    end

    def parsed_title
      @parsed_title ||=
        if (match = title.match(/\A(.+?)\s*《([^》]+)》\s*(\d{4}\.\d{2}\.\d{2})?\s*(.*)\z/))
          { artist: match[1].strip, album: match[2].strip, date: match[3], type: match[4].strip }
        elsif (match = title.match(/\A(.+?)\s*[—–-]\s*(.+?)\s*[（(]([^）)]+)[）)]\s*\z/))
          { artist: match[1].strip, album: match[2].strip, date: nil, type: match[3].strip }
        else
          {}
        end
    end

    def tracks
      marker = raw.index(/###\s*曲目列表/)
      return [] if marker.nil?

      section = raw[marker..].to_s.split(/^###\s*/, 2).last.to_s
      section.lines.filter_map do |line|
        match = line.match(/^\s*(\d+)[.)]\s*(.+?)\s*$/)
        next if match.nil?

        { number: match[1].to_i, title: match[2].strip }
      end
    end

    def lead_title
      raw[/\*\*(?:主打|Lead)\*\*\s*[：:]\s*(.+)/i, 1]&.strip
    end

    def lead_normalized
      lead = lead_title
      lead.present? ? Normalizer.song_title(lead) : nil
    end

    private

    def structured_artist_text
      raw[/\*\*(?:艺人|Artist)\*\*\s*[：:]\s*(.+)/i, 1]&.strip
    end

    def parse_date(value)
      return nil if value.blank?

      Date.strptime(value.tr("./-", "-"), "%Y-%m-%d")
    rescue ArgumentError
      nil
    end

    def normalize_album_type(value)
      text = value.to_s
      return "repackage" if text.match?(/改版|repackage/i)
      return "studio" if text.match?(/正规|studio|full/i)
      return "mini" if text.match?(/迷你|mini|ep/i)
      return "single" if text.match?(/单曲|single/i)
      return "special" if text.match?(/特别|special/i)

      "unknown"
    end
  end
end

