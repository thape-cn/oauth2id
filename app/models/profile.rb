class Profile < ApplicationRecord
  belongs_to :user
  DISPLAY_ATTRIBUTES = %w[title gender phone clerk_code chinese_name].freeze

  def display_attributes
    attributes.slice(*DISPLAY_ATTRIBUTES)
  end
end
