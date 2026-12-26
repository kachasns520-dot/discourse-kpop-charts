# frozen_string_literal: true

class KpopChartSource < ActiveRecord::Base
  has_many :snapshots,
           class_name: "KpopChartSnapshot",
           foreign_key: :source_id,
           dependent: :delete_all

  validates :key, presence: true, uniqueness: true
  validates :label, presence: true
end

# == Schema Information
#
# Table name: kpop_chart_sources
#
#  id               :bigint           not null, primary key
#  cadence          :string           default("daily"), not null
#  enabled          :boolean          default(TRUE), not null
#  key              :string           not null
#  kind             :string           default("track"), not null
#  label            :string           not null
#  last_captured_at :datetime
#  last_error       :text
#  last_success_at  :datetime
#  row_count        :integer          default(0), not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#
# Indexes
#
#  index_kpop_chart_sources_on_key  (key) UNIQUE
#
