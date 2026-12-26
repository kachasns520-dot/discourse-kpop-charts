# frozen_string_literal: true

module DiscourseKpopCharts
  class MatchingController < ::ApplicationController
    requires_plugin DiscourseKpopCharts::PLUGIN_NAME

    skip_before_action :check_xhr, only: :decisions
    before_action :ensure_enabled
    before_action :ensure_admin

    def pending
      limit = params[:limit].to_i.clamp(1, 50)
      items =
        KpopChartSnapshot
          .latest
          .where(album_key: nil)
          .where.not(artist_key: nil)
          .order(:id)
          .limit(limit * 3)
          .filter_map do |snapshot|
            candidates = MatchCandidateBuilder.new(snapshot, category_id: SiteSetting.kpop_charts_match_category_id).candidates
            next if candidates.empty?

            decision = decision_for(snapshot)
            next if decision&.status.in?(%w[rejected review])

            pending_payload(snapshot, candidates)
          end
          .first(limit)

      render json: { items: items }
    end

    def decisions
      results = Array(params[:items]).map { |item| apply_decision(item) }
      render json: { results: results }
    end

    private

    def ensure_admin
      raise Discourse::InvalidAccess unless current_user&.admin?
    end

    def ensure_enabled
      raise Discourse::NotFound unless SiteSetting.kpop_charts_enabled
    end

    def pending_payload(snapshot, candidates)
      {
        snapshot_id: snapshot.id,
        source_key: snapshot.source&.key,
        identity_key: MatchCandidateBuilder.identity_key(snapshot),
        title: snapshot.title,
        artist: snapshot.artist_raw,
        album: snapshot.album_raw,
        captured_at: snapshot.captured_at&.iso8601,
        candidates: candidates,
      }
    end

    def decision_for(snapshot)
      KpopMatchDecision.find_by(
        source_key: snapshot.source&.key,
        identity_key: MatchCandidateBuilder.identity_key(snapshot),
      )
    end

    def apply_decision(item)
      snapshot = KpopChartSnapshot.find_by(id: item[:snapshot_id])
      return { ok: false, error: "snapshot not found", item: item } if snapshot.nil?

      status = item[:status].presence || "accepted"
      return { ok: false, error: "invalid status", item: item } if MatchDecisionApplier::STATUSES.exclude?(status)

      result =
        MatchDecisionApplier.new.apply(
          snapshot,
          status: status,
          album_key: item[:album_key].presence,
          confidence: item[:confidence].presence&.to_f,
          reason: item[:reason].presence,
          model: item[:model].presence,
          reviewed_by_id: current_user&.id,
        )
      result[:ok] ? result : result.merge(item: item)
    rescue ActiveRecord::RecordInvalid => e
      { ok: false, error: e.message, item: item }
    end
  end
end
