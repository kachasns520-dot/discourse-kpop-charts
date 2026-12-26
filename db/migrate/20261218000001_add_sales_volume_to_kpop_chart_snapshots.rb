# frozen_string_literal: true

class AddSalesVolumeToKpopChartSnapshots < ActiveRecord::Migration[7.0]
  def change
    unless column_exists?(:kpop_chart_snapshots, :sales_volume)
      add_column :kpop_chart_snapshots, :sales_volume, :integer, null: false, default: 0
    end
  end
end
