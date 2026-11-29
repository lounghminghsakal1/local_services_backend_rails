class PartnerService < ApplicationRecord
  belongs_to :partner
  belongs_to :service_category

  validates :service_category_id, uniqueness: { scope: :partner_id, message: "is already in your services" }
  validates :experience, length: { maximum: 100 }, allow_nil: true
end
