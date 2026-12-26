# frozen_string_literal: true

class KpopMatchDecision < ActiveRecord::Base
  belongs_to :snapshot, class_name: "KpopChartSnapshot", optional: true
  belongs_to :album, class_name: "KpopAlbum", foreign_key: :album_key, primary_key: :key, optional: true

  scope :pending, -> { where(status: "pending") }
  scope :accepted, -> { where(status: "accepted") }
  scope :rejected, -> { where(status: "rejected") }
  scope :needs_review, -> { where(status: "review") }
end
