class Booking < ApplicationRecord
  belongs_to :customer
  belongs_to :partner, optional: true
  belongs_to :preferred_partner, class_name: "Partner", optional: true # the professional the customer asked for (book again)
  belongs_to :service_category
  belongs_to :address

  has_many :booking_offers
  has_many :booking_assignments
  has_many :booking_search_rounds

  validates :scheduled_at, presence: true
  validates :duration_mins, presence: true, numericality: { greater_than: 0 }

  enum :status, {
    pending_admin_review: "pending_admin_review",
    searching_partner: "searching_partner", # happens when searching for partner in broadcast
    awaiting_customer_decision: "awaiting_customer_decision", # comes when 20mins time is done, so asked user to make a decision (wait or cancel)
    awaiting_partner_response: "awaiting_partner_response", # happens when admin manually assigns a partner, so partner has to make a decision
    confirmed: "confirmed",
    in_progress: "in_progress",
    completed: "completed",
    expired: "expired",
    cancelled: "cancelled",
    preferred_partner_unavailable: "preferred_partner_unavailable", # the partner the customer asked for rejected / ignored the offer: customer picks "other_partner" or "cancel"
    partner_not_available: "partner_not_available" # happens when cusotmer opts for wait more but still couldn't get no one within next 2 hrs of customer opted to wait
  }

  enum :assignment_mode, {
    manual: "manual",
    broadcast: "broadcast",
    preferred: "preferred" # customer asked for one specific partner
  }

  enum :customer_search_decision, {
    pending: "pending",
    wait: "wait",
    cancel: "cancel",
    other_partner: "other_partner", # preferred partner was unavailable: customer agreed to the normal flow
    expired: "expired"
  }, prefix: :decision

  PREFERRED_PARTNER_RESPONSE_WINDOW = ENV.fetch("PREFERRED_OFFER_MINUTES", 30).to_i.minutes
  BOOKING_ASSIGNABLE_STATUS = "pending_admin_review"
  SEARCH_ROUND_DURATION = ENV.fetch("SEARCH_ROUND_MINUTES", 10).to_i.minutes
  CUSTOMER_DECISION_WINDOW = 30.minutes
  MIN_EXTRA_WAIT_MINS = 10
  MAX_EXTRA_WAIT_MINS = 120
end
