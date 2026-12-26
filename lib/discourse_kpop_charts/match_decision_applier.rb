# frozen_string_literal: true

module DiscourseKpopCharts
  class MatchDecisionApplier
    def apply(snapshot, status:, album_key: nil, confidence: nil, reason: nil, model: nil)
      decision = decision_for(snapshot)
      decision.confidence = confidence
      decision.model = model
      decision.reason = reason
      decision.candidates = MatchCandidateBuilder.new(snapshot).candidates
      decision.status = status

      if status == "accepted"
        album = KpopAlbum.find_by(key: album_key)
        return { ok: false, error: "album not found", snapshot_id: snapshot.id } if album.nil?

        decision.album_key = album.key
        snapshot.update!(
          album_key: album.key,
          match_status: "ai",
          match_confidence: confidence,
        )
        update_matching_snapshots(snapshot, album.key, confidence)
        write_alias(snapshot, album)
      elsif status == "review"
        decision.album_key = album_key
        snapshot.update!(match_status: "review", match_confidence: confidence)
      else
        decision.album_key = nil
        snapshot.update!(match_status: "rejected", match_confidence: confidence)
      end

      decision.snapshot_id = snapshot.id
      decision.save!
      { ok: true, snapshot_id: snapshot.id, status: status, album_key: decision.album_key }
    end

    private

    def decision_for(snapshot)
      KpopMatchDecision.find_or_initialize_by(
        source_key: snapshot.source&.key,
        identity_key: MatchCandidateBuilder.identity_key(snapshot),
      )
    end

    def update_matching_snapshots(snapshot, album_key, confidence)
      KpopChartSnapshot
        .where(
          source_id: snapshot.source_id,
          artist_key: snapshot.artist_key,
          title: snapshot.title,
          album_raw: snapshot.album_raw,
        )
        .update_all(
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
