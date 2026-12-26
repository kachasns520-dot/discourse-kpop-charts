# frozen_string_literal: true

module DiscourseKpopCharts
  class SyncAlert
    ALERT_TYPE = "kpop_charts_sync_failed"

    def self.notify!(error)
      GroupMessage.create(
        Group[:admins].name,
        ALERT_TYPE,
        limit_once_per: 6.hours,
        message_params: { error: error.to_s[0, 800] },
      )
    rescue => e
      Rails.logger.warn("[kpop-charts] failed to send sync alert: #{e.message}")
    end
  end
end
