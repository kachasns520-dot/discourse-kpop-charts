# frozen_string_literal: true

class KpopAlbumTrack < ActiveRecord::Base
  belongs_to :album, class_name: "KpopAlbum"

  validates :title, presence: true
  validates :normalized_title, presence: true
end

# == Schema Information
#
# Table name: kpop_album_tracks
#
#  id               :bigint           not null, primary key
#  normalized_title :string           not null
#  title            :string           not null
#  title_track      :boolean          default(FALSE), not null
#  track_number     :integer
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  album_id         :integer          not null
#
# Indexes
#
#  index_kpop_album_tracks_on_album_id_and_normalized_title  (album_id,normalized_title)
#  index_kpop_album_tracks_on_normalized_title               (normalized_title)
#
