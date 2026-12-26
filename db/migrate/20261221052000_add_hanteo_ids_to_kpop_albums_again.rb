# frozen_string_literal: true

class AddHanteoIdsToKpopAlbumsAgain < ActiveRecord::Migration[8.1]
  def change
    unless column_exists?(:kpop_albums, :hanteo_artist_id)
      add_column :kpop_albums, :hanteo_artist_id, :string
    end
    unless column_exists?(:kpop_albums, :hanteo_album_id)
      add_column :kpop_albums, :hanteo_album_id, :string
    end
    unless index_exists?(:kpop_albums, :hanteo_album_id)
      add_index :kpop_albums, :hanteo_album_id
    end
  end
end
