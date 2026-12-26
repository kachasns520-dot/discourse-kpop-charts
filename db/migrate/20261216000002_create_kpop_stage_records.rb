# frozen_string_literal: true

class CreateKpopStageRecords < ActiveRecord::Migration[7.0]
  def change
    create_table :kpop_stage_records do |t|
      t.string :artist_key, null: false
      t.string :album_key
      t.string :show_name, null: false
      t.date :performed_on, null: false
      t.string :result, null: false, default: "appearance"
      t.string :note
      t.string :source_url
      t.timestamps
    end

    add_index :kpop_stage_records,
              [:artist_key, :album_key, :show_name, :performed_on],
              unique: true,
              name: "idx_kpop_stage_records_unique"
    add_index :kpop_stage_records, [:artist_key, :performed_on]
    add_index :kpop_stage_records, [:album_key, :performed_on]
  end
end
