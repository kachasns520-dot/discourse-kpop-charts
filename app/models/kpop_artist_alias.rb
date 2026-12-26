# frozen_string_literal: true

class KpopArtistAlias < ActiveRecord::Base
  belongs_to :artist, class_name: "KpopArtist"

  validates :alias_text, presence: true
  validates :normalized, presence: true
end

# == Schema Information
#
# Table name: kpop_artist_aliases
#
#  id           :bigint           not null, primary key
#  alias_text   :string           not null
#  match_policy :string           default("token"), not null
#  min_length   :integer          default(3), not null
#  normalized   :string           not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  artist_id    :integer          not null
#
# Indexes
#
#  index_kpop_artist_aliases_on_artist_id_and_normalized  (artist_id,normalized) UNIQUE
#  index_kpop_artist_aliases_on_normalized                (normalized)
#

