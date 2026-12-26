# frozen_string_literal: true

module Jobs
  class KpopChartsSyncIchart < ::Jobs::Scheduled
    every 1.hour

    def execute(_args)
      return unless SiteSetting.kpop_charts_enabled

      summary = DiscourseKpopCharts::IchartImporter.sync!
      if summary[:errors].present? || summary[:rows].to_i.zero?
        DiscourseKpopCharts::SyncAlert.notify!(summary[:errors].presence || "iChart returned no rows")
      end
      Rails.logger.info("[kpop-charts] iChart sync: #{summary.inspect}")
    rescue => e
      DiscourseKpopCharts::SyncAlert.notify!(e.message)
      Rails.logger.warn("[kpop-charts] iChart sync failed: #{e.message}")
    end
  end
end
