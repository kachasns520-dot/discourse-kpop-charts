# frozen_string_literal: true

module Jobs
  class KpopChartsSyncAll < ::Jobs::Base
    def execute(_args)
      DiscourseKpopCharts::SyncCoordinator.run_due!(force: true)
    end
  end
end
