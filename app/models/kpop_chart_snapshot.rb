# frozen_string_literal: true

class KpopChartSnapshot < ActiveRecord::Base
  belongs_to :source, class_name: "KpopChartSource"

  scope :latest, -> { where(latest: true) }
  scope :for_artist, ->(key) { where(artist_key: key) }
  scope :for_album, ->(key) { where(album_key: key) }
end

# == Schema Information
#
# Table name: kpop_chart_snapshots
#
#  id               :bigint           not null, primary key
#  ak_count         :integer          default(0), not null
#  album_key        :string
#  album_raw        :string
#  artist_key       :string
#  artist_raw       :string           not null
#  captured_at      :datetime         not null
#  change           :integer          default(0), not null
#  is_new           :boolean          default(FALSE), not null
#  latest           :boolean          default(FALSE), not null
#  match_confidence :float
#  match_status     :string           default("auto"), not null
#  pak_count        :integer          default(0), not null
#  peak             :integer
#  rank             :integer          not null
#  sales_volume     :integer          default(0), not null
#  score            :integer
#  song_key         :string
#  source_url       :string
#  title            :string           not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  source_id        :integer          not null
#
# Indexes
#
#  idx_kpop_chart_snapshots_unique                     (source_id,captured_at,rank) UNIQUE
#  idx_kpop_snapshots_song                             (song_key,captured_at)
#  idx_kpop_snapshots_source_album                     (source_id,album_key,captured_at)
#  idx_kpop_snapshots_source_artist                    (source_id,artist_key,captured_at)
#  index_kpop_chart_snapshots_on_source_id_and_latest  (source_id,latest)
#
