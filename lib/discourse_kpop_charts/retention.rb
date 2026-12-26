# frozen_string_literal: true

module DiscourseKpopCharts
  class Retention
    BATCH_SIZE = 1000

    def self.prune!
      days = SiteSetting.kpop_charts_retention_days.to_i
      return 0 if days <= 0

      cutoff = days.days.ago
      protected_ids = KpopMatchDecision.where.not(snapshot_id: nil).select(:snapshot_id)
      base_scope =
        KpopChartSnapshot
          .where(latest: false)
          .where("captured_at < ?", cutoff)
          .where.not(id: protected_ids)

      deleted = 0
      base_scope.in_batches(of: BATCH_SIZE) do |batch|
        deleted +=
          batch
            .where(latest: false)
            .where.not(id: protected_ids)
            .delete_all
      end
      deleted
    end
  end
end
