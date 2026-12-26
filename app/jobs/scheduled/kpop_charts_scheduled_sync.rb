# frozen_string_literal: true

module Jobs
  class KpopChartsScheduledSync < ::Jobs::Scheduled
    every 5.minutes

    def execute(_args)
      return unless SiteSetting.kpop_charts_enabled
      return unless SiteSetting.kpop_charts_auto_sync_enabled

      summary = DiscourseKpopCharts::SyncCoordinator.run_due!
      Rails.logger.info("[kpop-charts] scheduled sync: #{summary.inspect}") if summary.present?
    rescue => e
      Rails.logger.warn("[kpop-charts] scheduled sync failed: #{e.message}")
    end
  end
end
