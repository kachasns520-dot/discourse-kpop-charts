# frozen_string_literal: true

class AllowTiedChartRanks < ActiveRecord::Migration[7.0]
  def up
    if index_exists?(:kpop_chart_snapshots, name: "idx_kpop_chart_snapshots_unique")
      remove_index :kpop_chart_snapshots, name: "idx_kpop_chart_snapshots_unique"
    end

    add_index :kpop_chart_snapshots,
              [:source_id, :captured_at, :rank, :song_key],
              unique: true,
              name: "idx_kpop_chart_snapshots_unique_song"
  end

  def down
    remove_index :kpop_chart_snapshots, name: "idx_kpop_chart_snapshots_unique_song"

    add_index :kpop_chart_snapshots,
              [:source_id, :captured_at, :rank],
              unique: true,
              name: "idx_kpop_chart_snapshots_unique"
  end
end
