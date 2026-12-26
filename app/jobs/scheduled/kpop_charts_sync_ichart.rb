# frozen_string_literal: true

module Jobs
  class KpopChartsSyncIchart < ::Jobs::Scheduled
    every 1.hour

    def execute(_args)
      return unless SiteSetting.kpop_charts_enabled
      return unless SiteSetting.kpop_charts_auto_sync_enabled

      summary = DiscourseKpopCharts::SyncCoordinator.run_due!(only: ["ichart.live"])
      Rails.logger.info("[kpop-charts] iChart sync: #{summary.inspect}") if summary.present?
    rescue => e
      DiscourseKpopCharts::SyncAlert.notify!(e.message)
      Rails.logger.warn("[kpop-charts] iChart sync failed: #{e.message}")
    end
  end
end
