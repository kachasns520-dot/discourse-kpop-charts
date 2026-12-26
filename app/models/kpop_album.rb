# frozen_string_literal: true

class KpopAlbum < ActiveRecord::Base
  has_many :aliases,
           class_name: "KpopAlbumAlias",
           foreign_key: :album_id,
           dependent: :delete_all
  has_many :tracks,
           class_name: "KpopAlbumTrack",
           foreign_key: :album_id,
           dependent: :delete_all

  validates :key, presence: true, uniqueness: true
  validates :artist_key, presence: true
  validates :title, presence: true
end

# == Schema Information
#
# Table name: kpop_albums
#
#  id               :bigint           not null, primary key
#  album_type       :string           default("unknown"), not null
#  artist_key       :string           not null
#  external_ids     :jsonb            not null
#  key              :string           not null
#  normalized_title :string           not null
#  parent_album_key :string
#  release_date     :date
#  title            :string           not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  hanteo_album_id  :string
#  hanteo_artist_id :string
#
# Indexes
#
#  index_kpop_albums_on_artist_key_and_normalized_title  (artist_key,normalized_title)
#  index_kpop_albums_on_hanteo_album_id                  (hanteo_album_id)
#  index_kpop_albums_on_key                              (key) UNIQUE
#
