# frozen_string_literal: true

module DiscourseKpopCharts
  class AliasMatcher
    COLLAB_SPLIT = /\s*(?:,|&|＆|\bfeat\.?\b|\bwith\b|\s+x\s+|\/)\s*/i

    def initialize
      @index = Hash.new { |hash, key| hash[key] = [] }
      KpopArtistAlias.includes(:artist).find_each do |record|
        @index[record.normalized] << record
      end
    end

    def match_all(raw)
      candidates(raw)
        .flat_map { |candidate| matching_records(candidate) }
        .map(&:artist)
        .uniq
    end

    def match_one(raw)
      artists = match_all(raw)
      artists.one? ? artists.first : nil
    end

    def candidates(raw)
      value = raw.to_s
      out = []
      out << Normalizer.key(value)
      out << Normalizer.compact_key(value)
      out << Normalizer.key(value.gsub(/\([^)]*\)/, " "))
      value.scan(/\(([^)]*)\)/).flatten.each { |inner| out << Normalizer.key(inner) }
      value.split(COLLAB_SPLIT).each { |part| out << Normalizer.key(part) }
      out.reject(&:blank?).uniq
    end

    private

    def matching_records(candidate)
      records = @index[candidate] || []
      records.select do |record|
        record.match_policy == "exact_field" ||
          candidate.length >= record.min_length.to_i
      end
    end
  end
end
