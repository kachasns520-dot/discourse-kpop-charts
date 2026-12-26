# frozen_string_literal: true

module DiscourseKpopCharts
  class Retention
    def self.prune!
      days = SiteSetting.kpop_charts_retention_days.to_i
      return 0 if days <= 0

      KpopChartSnapshot
        .where(latest: false)
        .where("captured_at < ?", days.days.ago)
        .delete_all
    end
  end
end
