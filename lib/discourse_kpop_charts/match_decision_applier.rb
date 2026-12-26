# frozen_string_literal: true

module DiscourseKpopCharts
  class MatchDecisionApplier
    STATUSES = %w[accepted review rejected].freeze

    def apply(
      snapshot,
      status:,
      album_key: nil,
      confidence: nil,
      reason: nil,
      model: nil,
      reviewed_by_id: nil
    )
      status = status.to_s
      if STATUSES.exclude?(status)
        return { ok: false, error: "invalid status", snapshot_id: snapshot.id }
      end

      decision = decision_for(snapshot)
      decision.confidence = confidence
      decision.model = model
      decision.reason = reason
      decision.candidates = MatchCandidateBuilder.new(snapshot).candidates
      decision.status = status
      if reviewed_by_id.present?
        decision.reviewed_by_id = reviewed_by_id
        decision.reviewed_at = Time.zone.now
      end

      previous_album_key = snapshot.album_key

      if status == "accepted"
        album = KpopAlbum.find_by(key: album_key)
        return { ok: false, error: "album not found", snapshot_id: snapshot.id } if album.nil?

        if snapshot.artist_key.present? && album.artist_key != snapshot.artist_key
          return { ok: false, error: "album artist mismatch", snapshot_id: snapshot.id }
        end

        decision.album_key = album.key
        snapshot.update!(
          album_key: album.key,
          match_status: "ai",
          match_confidence: confidence,
        )
        update_matching_snapshots(
          snapshot,
          album_key: album.key,
          status: "ai",
          confidence: confidence,
        )
        write_alias(snapshot, album)
        sync_topic_entities(previous_album_key, album.key)
      elsif status == "review"
        decision.album_key = album_key.presence || decision.album_key
        snapshot.update!(match_status: "review", match_confidence: confidence)
      else
        decision.album_key = nil
        snapshot.update!(
          album_key: nil,
          match_status: "rejected",
          match_confidence: confidence,
        )
        update_matching_snapshots(
          snapshot,
          album_key: nil,
          status: "rejected",
          confidence: confidence,
        )
        sync_topic_entities(previous_album_key, nil)
      end

      decision.snapshot_id = snapshot.id
      decision.save!
      DatasetCache.bump!
      { ok: true, snapshot_id: snapshot.id, status: status, album_key: decision.album_key }
    end

    private

    def decision_for(snapshot)
      KpopMatchDecision.find_or_initialize_by(
        source_key: snapshot.source&.key,
        identity_key: MatchCandidateBuilder.identity_key(snapshot),
      )
    end

    def update_matching_snapshots(snapshot, album_key:, status:, confidence:)
      KpopChartSnapshot
        .where(
          source_id: snapshot.source_id,
          artist_key: snapshot.artist_key,
          title: snapshot.title,
          album_raw: snapshot.album_raw,
        )
        .update_all(
          album_key: album_key,
          match_status: status,
          match_confidence: confidence,
          updated_at: Time.zone.now,
        )
    end

    def write_alias(snapshot, album)
      raw = snapshot.album_raw.presence || snapshot.title
      normalized = Normalizer.album_title(raw)
      return if normalized.blank?

      collision =
        KpopAlbumAlias
          .joins(:album)
          .where(normalized: normalized)
          .where(kpop_albums: { artist_key: album.artist_key })
          .where.not(album_id: album.id)
          .exists?
      return if collision

      KpopAlbumAlias.find_or_create_by!(album: album, normalized: normalized) do |record|
        record.alias_text = raw
      end
    end

    def sync_topic_entities(old_album_key, new_album_key)
      return if old_album_key.blank? || old_album_key == new_album_key

      KpopTopicEntity
        .where(entity_type: "album", entity_key: old_album_key, locked: false)
        .find_each do |entity|
          topic_id = entity.topic_id
          if new_album_key.present?
            entity.update!(entity_key: new_album_key)
          else
            entity.destroy!
          end
          topic = Topic.find_by(id: topic_id)
          next if topic.nil?

          if new_album_key.present?
            topic.custom_fields["kpop_album_key"] = new_album_key
          else
            topic.custom_fields.delete("kpop_album_key")
          end
          topic.save_custom_fields(true)
        end
    end
  end
end
