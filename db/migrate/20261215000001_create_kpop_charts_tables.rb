# frozen_string_literal: true

class CreateKpopChartsTables < ActiveRecord::Migration[7.0]
  def change
    create_table :kpop_chart_sources do |t|
      t.string :key, null: false
      t.string :kind, null: false, default: "track"
      t.string :label, null: false
      t.string :cadence, null: false, default: "daily"
      t.boolean :enabled, null: false, default: true
      t.datetime :last_captured_at
      t.datetime :last_success_at
      t.text :last_error
      t.integer :row_count, null: false, default: 0
      t.timestamps
    end
    add_index :kpop_chart_sources, :key, unique: true

    create_table :kpop_artists do |t|
      t.string :key, null: false
      t.string :display_name, null: false
      t.string :tag_name
      t.string :kind, null: false, default: "group"
      t.jsonb :names, null: false, default: {}
      t.timestamps
    end
    add_index :kpop_artists, :key, unique: true
    add_index :kpop_artists, :tag_name, unique: true, where: "tag_name IS NOT NULL"

    create_table :kpop_artist_aliases do |t|
      t.integer :artist_id, null: false
      t.string :alias_text, null: false
      t.string :normalized, null: false
      t.string :match_policy, null: false, default: "token"
      t.integer :min_length, null: false, default: 3
      t.timestamps
    end
    add_index :kpop_artist_aliases, [:artist_id, :normalized], unique: true
    add_index :kpop_artist_aliases, :normalized

    create_table :kpop_albums do |t|
      t.string :key, null: false
      t.string :artist_key, null: false
      t.string :title, null: false
      t.string :normalized_title, null: false
      t.date :release_date
      t.string :album_type, null: false, default: "unknown"
      t.string :parent_album_key
      t.jsonb :external_ids, null: false, default: {}
      t.timestamps
    end
    add_index :kpop_albums, :key, unique: true
    add_index :kpop_albums, [:artist_key, :normalized_title]

    create_table :kpop_album_aliases do |t|
      t.integer :album_id, null: false
      t.string :alias_text, null: false
      t.string :normalized, null: false
      t.timestamps
    end
    add_index :kpop_album_aliases, [:album_id, :normalized], unique: true
    add_index :kpop_album_aliases, :normalized

    create_table :kpop_album_tracks do |t|
      t.integer :album_id, null: false
      t.string :title, null: false
      t.string :normalized_title, null: false
      t.integer :track_number
      t.boolean :title_track, null: false, default: false
      t.timestamps
    end
    add_index :kpop_album_tracks, [:album_id, :normalized_title]
    add_index :kpop_album_tracks, :normalized_title

    create_table :kpop_chart_snapshots do |t|
      t.integer :source_id, null: false
      t.datetime :captured_at, null: false
      t.integer :rank, null: false
      t.string :title, null: false
      t.string :artist_raw, null: false
      t.string :album_raw
      t.string :artist_key
      t.string :album_key
      t.string :song_key
      t.integer :change, null: false, default: 0
      t.boolean :is_new, null: false, default: false
      t.integer :peak
      t.integer :score
      t.string :source_url
      t.boolean :latest, null: false, default: false
      t.timestamps
    end
    add_index :kpop_chart_snapshots,
              [:source_id, :captured_at, :rank],
              unique: true,
              name: "idx_kpop_chart_snapshots_unique"
    add_index :kpop_chart_snapshots, [:source_id, :latest]
    add_index :kpop_chart_snapshots,
              [:source_id, :artist_key, :captured_at],
              name: "idx_kpop_snapshots_source_artist"
    add_index :kpop_chart_snapshots,
              [:source_id, :album_key, :captured_at],
              name: "idx_kpop_snapshots_source_album"
    add_index :kpop_chart_snapshots, [:song_key, :captured_at], name: "idx_kpop_snapshots_song"

    create_table :kpop_topic_entities do |t|
      t.integer :topic_id, null: false
      t.string :entity_type, null: false
      t.string :entity_key, null: false
      t.float :confidence, null: false, default: 0.0
      t.string :source, null: false, default: "auto"
      t.boolean :locked, null: false, default: false
      t.timestamps
    end
    add_index :kpop_topic_entities,
              [:topic_id, :entity_type, :entity_key],
              unique: true,
              name: "idx_kpop_topic_entities_unique"
    add_index :kpop_topic_entities, [:entity_type, :entity_key]
  end
end


