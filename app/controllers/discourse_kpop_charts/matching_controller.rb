# frozen_string_literal: true

module DiscourseKpopCharts
  class MatchingController < ::ApplicationController
    requires_plugin DiscourseKpopCharts::PLUGIN_NAME

    skip_before_action :check_xhr, only: :decisions
    before_action :ensure_admin
    before_action :ensure_enabled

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
      return { ok: false, error: "invalid status", item: item } if %w[accepted rejected review].exclude?(status)

      decision = decision_for(snapshot) || KpopMatchDecision.new(
        snapshot_id: snapshot.id,
        source_key: snapshot.source&.key,
        identity_key: MatchCandidateBuilder.identity_key(snapshot),
      )
      decision.confidence = item[:confidence].presence&.to_f
      decision.model = item[:model].presence
      decision.reason = item[:reason].presence
      decision.candidates = MatchCandidateBuilder.new(snapshot, category_id: SiteSetting.kpop_charts_match_category_id).candidates
      decision.status = status

      if status == "accepted"
        album = KpopAlbum.find_by(key: item[:album_key])
        return { ok: false, error: "album not found", item: item } if album.nil?

        decision.album_key = album.key
        snapshot.update!(
          album_key: album.key,
          match_status: "ai",
          match_confidence: decision.confidence,
        )
        update_matching_snapshots(snapshot, album.key, decision.confidence)
        write_alias(snapshot, album)
      elsif status == "review"
        snapshot.update!(match_status: "review", match_confidence: decision.confidence)
      else
        decision.album_key = nil
        snapshot.update!(match_status: "rejected", match_confidence: decision.confidence)
      end

      decision.snapshot_id = snapshot.id
      decision.save!
      { ok: true, snapshot_id: snapshot.id, status: status, album_key: decision.album_key }
    rescue ActiveRecord::RecordInvalid => e
      { ok: false, error: e.message, item: item }
    end

    def update_matching_snapshots(snapshot, album_key, confidence)
      scope = KpopChartSnapshot.where(
        source_id: snapshot.source_id,
        artist_key: snapshot.artist_key,
        title: snapshot.title,
        album_raw: snapshot.album_raw,
      )
      scope.update_all(
        album_key: album_key,
        match_status: "ai",
        match_confidence: confidence,
        updated_at: Time.zone.now,
      )
    end

    def write_alias(snapshot, album)
      raw = snapshot.album_raw.presence || snapshot.title
      normalized = Normalizer.album_title(raw)
      return if normalized.blank?

      KpopAlbumAlias.find_or_create_by!(album: album, normalized: normalized) do |record|
        record.alias_text = raw
      end
    end
  end
end
