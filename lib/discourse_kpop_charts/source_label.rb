# frozen_string_literal: true

module DiscourseKpopCharts
  module SourceLabel
    module_function

    def key(source_key)
      source_key.to_s.tr(".", "_")
    end

    def for(source_key, fallback: nil)
      return fallback if source_key.blank?

      I18n.t(
        "kpop_charts.sources.#{key(source_key)}",
        default: fallback.presence || source_key.to_s,
      )
    end

    def safe_href(value)
      return nil if value.blank?

      uri = URI.parse(value.to_s)
      return value.to_s if %w[http https].include?(uri.scheme) && uri.host.present?

      nil
    rescue URI::InvalidURIError
      nil
    end
  end
end
