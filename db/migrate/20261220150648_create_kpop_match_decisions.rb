# frozen_string_literal: true

class CreateKpopMatchDecisions < ActiveRecord::Migration[8.1]
  def change
    create_table :kpop_match_decisions do |t|
      t.integer :snapshot_id
      t.string :source_key, null: false
      t.string :identity_key, null: false
      t.string :album_key
      t.float :confidence
      t.string :status, null: false, default: "pending"
      t.string :model
      t.text :reason
      t.jsonb :candidates, null: false, default: []
      t.integer :reviewed_by_id
      t.datetime :reviewed_at
      t.timestamps
    end

    add_index :kpop_match_decisions, %i[source_key identity_key], unique: true
    add_index :kpop_match_decisions, :status
    add_index :kpop_match_decisions, :snapshot_id
    add_column :kpop_chart_snapshots, :match_status, :string, null: false, default: "auto"
    add_column :kpop_chart_snapshots, :match_confidence, :float
  end
end
