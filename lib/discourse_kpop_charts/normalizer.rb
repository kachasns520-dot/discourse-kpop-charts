# frozen_string_literal: true

module DiscourseKpopCharts
  module Normalizer
    module_function

    def key(value)
      s = value.to_s.unicode_normalize(:nfkc).downcase
      s = s.gsub(/[\u200B-\u200D\uFEFF]/, "")
      s = s.tr("＆", "&").tr("＋", "+")
      s = s.gsub(/[^\p{L}\p{N}&+\s]+/u, " ")
      s.gsub(/\s+/, " ").strip
    end

    def compact_key(value)
      key(value).delete(" ")
    end

    def song_title(value)
      s = value.to_s.unicode_normalize(:nfkc).downcase
      s = s.gsub(/\([^)]*\)|\[[^\]]*\]/, " ")
      s = s.gsub(/[^\p{L}\p{N}&+\s]+/u, " ")
      s.gsub(/\s+/, " ").strip
    end

    def album_title(value)
      s = song_title(value)
      s = s.gsub(/\s+\p{L}+\s+ver(?:sion)?\z/i, " ")
      s = s.gsub(
        /\b(?:ep|single|mini album|repackage|repackaged|deluxe|standard edition|the \d+(?:st|nd|rd|th) album|vol\.?\s*\d+)\b/i,
        " ",
      )
      s = s.gsub(
        /(?:정규|미니|싱글|리패키지|스페셜|특별|한정판)\s*(?:앨범|음반)?\s*\d*\s*(?:집|앨범)?/,
        " ",
      )
      s = s.gsub(/(?:正规|迷你|单曲|改版|特别|豪华|限定)\s*\d*\s*(?:辑|专辑)?/, " ")
      s.gsub(/\s+/, " ").strip
    end

    def display_artist(value)
      text_value = value.to_s.strip
      tokens = text_value.split(/\s+/)
      if tokens.length.even? && tokens.length >= 2
        half = tokens.length / 2
        return tokens[0...half].join(" ") if tokens[0...half] == tokens[half..]
      end
      text_value
    end

    def slug(value)
      album_title(value).gsub(/[^\p{L}\p{N}]+/u, "-").gsub(/-+/, "-").strip("-")
    end
  end
end
