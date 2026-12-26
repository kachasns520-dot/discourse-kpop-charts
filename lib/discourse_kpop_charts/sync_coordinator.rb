# frozen_string_literal: true

require "securerandom"

module DiscourseKpopCharts
  class SyncCoordinator
    SOURCE_RUNNERS = {
      "ichart.live" => :sync_ichart,
      "hanteo.real.album" => :sync_hanteo_real,
      "hanteo.daily.album" => :sync_hanteo_daily,
      "hanteo.weekly.album" => :sync_hanteo_weekly,
      "hanteo.monthly.album" => :sync_hanteo_monthly,
      "hanteo.detail.album" => :sync_hanteo_detail,
      "youtube.stage" => :sync_stage,
      "circle.album.album_cnt" => :sync_circle,
    }.freeze

    def self.run_due!(only: nil, force: false)
      new.run_due!(only: only, force: force)
    end

    def run_due!(only: nil, force: false)
      results = {}
      selected = only.present? ? Array(only).map(&:to_s) : nil

      SOURCE_RUNNERS.each do |source_key, runner|
        next if selected && !selected.include?(source_key)
        next unless source_due?(source_key, force: force)

        lock_token = acquire_lock(source_key)
        next if lock_token.nil?

        begin
          result = send(runner)
          results[source_key] = result
          if failed?(result)
            record_failure(source_key, errors_for(result))
          else
            record_success(source_key)
          end
        rescue => e
          results[source_key] = { sources: 0, rows: 0, skipped: 0, errors: [e.message] }
          record_failure(source_key, [e.message])
          Rails.logger.warn("[kpop-charts] #{source_key} sync failed: #{e.message}")
        ensure
          release_lock(source_key, lock_token)
        end
      end

      results
    end

    private

    def sync_ichart
      IchartImporter.sync!
    end

    def sync_hanteo_real
      HanteoSync.sync!(terms: ["real"])
    end

    def sync_hanteo_daily
      HanteoSync.sync!(terms: ["daily"])
    end

    def sync_hanteo_weekly
      HanteoSync.sync!(terms: ["weekly"])
    end

    def sync_hanteo_monthly
      HanteoSync.sync!(terms: ["monthly"])
    end

    def sync_hanteo_detail
      HanteoDetailSync.sync!(limit: 25)
    end

    def sync_stage
      StageSync.sync!(limit: 25)
    end

    def sync_circle
      CircleSync.sync!
    end

    def source_due?(source_key, force: false)
      source = KpopChartSource.find_by(key: source_key)
      return false if source && source.enabled == false
      return false if !force && backoff_active?(source_key)
      return true if force || source&.last_success_at.blank?

      source.last_success_at <= interval_for(source_key).ago
    end

    def interval_for(source_key)
      case source_key
      when "ichart.live", "hanteo.real.album"
        minutes = SiteSetting.kpop_charts_realtime_sync_minutes.to_i
        [minutes, 5].max.minutes
      when "hanteo.daily.album"
        hours = SiteSetting.kpop_charts_daily_sync_hours.to_i
        [hours, 6].max.hours
      when "hanteo.weekly.album"
        hours = SiteSetting.kpop_charts_weekly_sync_hours.to_i
        [hours, 24].max.hours
      when "hanteo.monthly.album"
        hours = SiteSetting.kpop_charts_monthly_sync_hours.to_i
        [hours, 168].max.hours
      when "hanteo.detail.album"
        hours = SiteSetting.kpop_charts_daily_sync_hours.to_i
        [hours, 6].max.hours
      when "youtube.stage"
        hours = SiteSetting.kpop_charts_daily_sync_hours.to_i
        [hours, 6].max.hours
      when "circle.album.album_cnt"
        hours = SiteSetting.kpop_charts_circle_sync_hours.to_i
        [hours, 24].max.hours
      else
        1.hour
      end
    end

    def failed?(result)
      result.blank? || result[:errors].present? || result[:rows].to_i.zero?
    end

    def errors_for(result)
      result[:errors].presence || ["sync returned no rows"]
    end

    def acquire_lock(source_key)
      token = SecureRandom.hex(12)
      key = lock_key(source_key)
      acquired = Discourse.redis.set(key, token, nx: true, ex: 30.minutes.to_i)
      acquired ? token : nil
    end

    def release_lock(source_key, token)
      key = lock_key(source_key)
      Discourse.redis.del(key) if Discourse.redis.get(key) == token
    end

    def backoff_active?(source_key)
      next_attempt_at = Discourse.redis.get(next_attempt_key(source_key))
      next_attempt_at.present? && Time.zone.at(next_attempt_at.to_f) > Time.zone.now
    end

    def record_success(source_key)
      Discourse.redis.del(next_attempt_key(source_key))
      Discourse.redis.del(failure_key(source_key))
      KpopChartSource.where(key: source_key).update_all(last_error: nil, updated_at: Time.zone.now)
    end

    def record_failure(source_key, errors)
      message = Array(errors).join("; ").presence || "sync failed"
      failures = Discourse.redis.incr(failure_key(source_key))
      Discourse.redis.expire(failure_key(source_key), 7.days.to_i)
      delay = backoff_delay(source_key, failures)
      Discourse.redis.set(next_attempt_key(source_key), (Time.zone.now + delay).to_f, ex: delay.to_i)
      KpopChartSource.where(key: source_key).update_all(
        last_error: message.to_s[0, 1000],
        updated_at: Time.zone.now,
      )
      SyncAlert.notify!("#{source_key}: #{message}")
    rescue => e
      Rails.logger.warn("[kpop-charts] failed to record sync failure for #{source_key}: #{e.message}")
    end

    def backoff_delay(source_key, failures)
      base = interval_for(source_key)
      [base * (2**[failures.to_i - 1, 0].max), 24.hours].min
    end

    def lock_key(source_key)
      "kpop-charts:sync:lock:#{source_key}"
    end

    def failure_key(source_key)
      "kpop-charts:sync:failures:#{source_key}"
    end

    def next_attempt_key(source_key)
      "kpop-charts:sync:next:#{source_key}"
    end
  end
end
