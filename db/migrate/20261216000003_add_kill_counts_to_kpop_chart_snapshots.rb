# frozen_string_literal: true

class AddKillCountsToKpopChartSnapshots < ActiveRecord::Migration[7.0]
  def change
    unless column_exists?(:kpop_chart_snapshots, :pak_count)
      add_column :kpop_chart_snapshots, :pak_count, :integer, null: false, default: 0
    end
    unless column_exists?(:kpop_chart_snapshots, :ak_count)
      add_column :kpop_chart_snapshots, :ak_count, :integer, null: false, default: 0
    end
  end
end
