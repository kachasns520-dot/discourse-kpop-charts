# frozen_string_literal: true

class KpopArtist < ActiveRecord::Base
  has_many :aliases,
           class_name: "KpopArtistAlias",
           foreign_key: :artist_id,
           dependent: :delete_all

  validates :key, presence: true, uniqueness: true
  validates :display_name, presence: true
end

# == Schema Information
#
# Table name: kpop_artists
#
#  id           :bigint           not null, primary key
#  display_name :string           not null
#  key          :string           not null
#  kind         :string           default("group"), not null
#  names        :jsonb            not null
#  tag_name     :string
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#
# Indexes
#
#  index_kpop_artists_on_key       (key) UNIQUE
#  index_kpop_artists_on_tag_name  (tag_name) UNIQUE WHERE (tag_name IS NOT NULL)
#
