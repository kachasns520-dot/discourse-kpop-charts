# frozen_string_literal: true

class KpopAlbumAlias < ActiveRecord::Base
  belongs_to :album, class_name: "KpopAlbum"

  validates :alias_text, presence: true
  validates :normalized, presence: true
end

# == Schema Information
#
# Table name: kpop_album_aliases
#
#  id         :bigint           not null, primary key
#  alias_text :string           not null
#  normalized :string           not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  album_id   :integer          not null
#
# Indexes
#
#  index_kpop_album_aliases_on_album_id_and_normalized  (album_id,normalized) UNIQUE
#  index_kpop_album_aliases_on_normalized               (normalized)
#

