# frozen_string_literal: true

module Jobs
  class KpopChartsRetention < ::Jobs::Scheduled
    every 24.hours

    def execute(_args)
      return unless SiteSetting.kpop_charts_enabled

      deleted = DiscourseKpopCharts::Retention.prune!
      Rails.logger.info("[kpop-charts] pruned #{deleted} old snapshots")
    end
  end
end
