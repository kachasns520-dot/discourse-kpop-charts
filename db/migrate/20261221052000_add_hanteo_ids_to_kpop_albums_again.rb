# frozen_string_literal: true

class AddHanteoIdsToKpopAlbumsAgain < ActiveRecord::Migration[8.1]
  def change
    add_column :kpop_albums, :hanteo_artist_id, :string
    add_column :kpop_albums, :hanteo_album_id, :string
    add_index :kpop_albums, :hanteo_album_id
  end
end
