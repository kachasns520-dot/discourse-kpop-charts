# frozen_string_literal: true

class UpgradeKpopChartsTo100 < ActiveRecord::Migration[8.1]
  BIGINT_COLUMNS = {
    kpop_artist_aliases: :artist_id,
    kpop_album_aliases: :album_id,
    kpop_album_tracks: :album_id,
    kpop_chart_snapshots: :source_id,
    kpop_topic_entities: :topic_id,
    kpop_match_decisions: :snapshot_id,
  }.freeze

  def up
    BIGINT_COLUMNS.each { |table, column| ensure_bigint(table, column) }

    unless index_exists?(:kpop_albums, [:artist_key, :normalized_title], unique: true)
      add_index :kpop_albums,
                [:artist_key, :normalized_title],
                unique: true,
                name: "index_kpop_albums_on_artist_key_and_normalized_title_unique"
    end

    unless index_exists?(:kpop_chart_snapshots, :updated_at)
      add_index :kpop_chart_snapshots, :updated_at
    end
    unless index_exists?(:kpop_chart_snapshots, [:latest, :album_key])
      add_index :kpop_chart_snapshots, [:latest, :album_key]
    end
    unless index_exists?(:kpop_topic_entities, [:topic_id, :locked])
      add_index :kpop_topic_entities, [:topic_id, :locked]
    end

    execute <<~SQL.squish
      CREATE UNIQUE INDEX IF NOT EXISTS idx_kpop_stage_records_unique_nullsafe
      ON kpop_stage_records (artist_key, COALESCE(album_key, ''), show_name, performed_on)
    SQL

    add_foreign_key :kpop_artist_aliases, :kpop_artists, column: :artist_id, on_delete: :cascade unless foreign_key_exists?(:kpop_artist_aliases, :kpop_artists)
    add_foreign_key :kpop_album_aliases, :kpop_albums, column: :album_id, on_delete: :cascade unless foreign_key_exists?(:kpop_album_aliases, :kpop_albums)
    add_foreign_key :kpop_album_tracks, :kpop_albums, column: :album_id, on_delete: :cascade unless foreign_key_exists?(:kpop_album_tracks, :kpop_albums)
    add_foreign_key :kpop_chart_snapshots, :kpop_chart_sources, column: :source_id, on_delete: :cascade unless foreign_key_exists?(:kpop_chart_snapshots, :kpop_chart_sources)
    add_foreign_key :kpop_topic_entities, :topics, column: :topic_id, on_delete: :cascade unless foreign_key_exists?(:kpop_topic_entities, :topics)
    add_foreign_key :kpop_match_decisions, :kpop_chart_snapshots, column: :snapshot_id, on_delete: :nullify unless foreign_key_exists?(:kpop_match_decisions, :kpop_chart_snapshots)
  end

  def down
    remove_foreign_key :kpop_match_decisions, :kpop_chart_snapshots if foreign_key_exists?(:kpop_match_decisions, :kpop_chart_snapshots)
    remove_foreign_key :kpop_topic_entities, :topics if foreign_key_exists?(:kpop_topic_entities, :topics)
    remove_foreign_key :kpop_chart_snapshots, :kpop_chart_sources if foreign_key_exists?(:kpop_chart_snapshots, :kpop_chart_sources)
    remove_foreign_key :kpop_album_tracks, :kpop_albums if foreign_key_exists?(:kpop_album_tracks, :kpop_albums)
    remove_foreign_key :kpop_album_aliases, :kpop_albums if foreign_key_exists?(:kpop_album_aliases, :kpop_albums)
    remove_foreign_key :kpop_artist_aliases, :kpop_artists if foreign_key_exists?(:kpop_artist_aliases, :kpop_artists)

    execute "DROP INDEX IF EXISTS idx_kpop_stage_records_unique_nullsafe"
    if index_exists?(:kpop_albums, name: "index_kpop_albums_on_artist_key_and_normalized_title_unique")
      remove_index :kpop_albums, name: "index_kpop_albums_on_artist_key_and_normalized_title_unique"
    end
    remove_index :kpop_chart_snapshots, column: :updated_at if index_exists?(:kpop_chart_snapshots, :updated_at)
    remove_index :kpop_chart_snapshots, column: [:latest, :album_key] if index_exists?(:kpop_chart_snapshots, [:latest, :album_key])
    remove_index :kpop_topic_entities, column: [:topic_id, :locked] if index_exists?(:kpop_topic_entities, [:topic_id, :locked])
  end

  private

  def ensure_bigint(table, column)
    current = connection.columns(table).find { |c| c.name == column.to_s }
    return if current.nil? || current.type != :integer

    change_column(table, column, :bigint)
  end
end
