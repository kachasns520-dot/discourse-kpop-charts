# frozen_string_literal: true

class KpopTopicEntity < ActiveRecord::Base
  belongs_to :topic

  validates :entity_type, presence: true
  validates :entity_key, presence: true
end
