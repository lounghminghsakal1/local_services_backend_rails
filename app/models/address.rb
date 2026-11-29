class Address < ApplicationRecord
  belongs_to :user

  has_many :bookings

  validates :address_line, presence: true
  validates :door_no, presence: true
  validates :street, presence: true
  validates :city, presence: true
  validates :state, presence: true
  validates :country, presence: true
  validates :latitude, presence: true, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }
  validates :longitude, presence: true, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }
  attribute :country, :string, default: "India"
end
