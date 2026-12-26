# frozen_string_literal: true

class KpopStageRecord < ActiveRecord::Base
  RESULTS = %w[win candidate appearance].freeze

  validates :artist_key, presence: true
  validates :show_name, presence: true
  validates :performed_on, presence: true
  validates :result, inclusion: { in: RESULTS }

  scope :for_artist, ->(keys) { where(artist_key: Array(keys)) }
  scope :for_album, ->(key) { where(album_key: key) }
end
