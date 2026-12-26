# frozen_string_literal: true

class AddKillCountsToKpopChartSnapshots < ActiveRecord::Migration[7.0]
  def change
    add_column :kpop_chart_snapshots, :pak_count, :integer, null: false, default: 0
    add_column :kpop_chart_snapshots, :ak_count, :integer, null: false, default: 0
  end
end
