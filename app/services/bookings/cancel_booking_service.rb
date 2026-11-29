module Bookings
  # The customer cancels their own booking BEFORE a professional is confirmed.
  # Open offers are closed and running search rounds are stopped, so nobody can accept it afterwards.
  # (Accept / expiry jobs re-check the booking status under lock, so late jobs do nothing.)
  # Once a professional accepted (confirmed / in_progress) the booking can no longer be cancelled here.
  class CancelBookingService
    CANCELLABLE_STATUSES = %w[
      pending_admin_review searching_partner awaiting_partner_response
      awaiting_customer_decision preferred_partner_unavailable
    ].freeze

    def initialize(booking:)
      @booking = booking
    end

    def call
      ApplicationRecord.transaction do
        @booking.lock! # fresh status; same lock the accept / reject services take first

        unless CANCELLABLE_STATUSES.include?(@booking.status)
          raise AppError.new("A booking cannot be cancelled when it is #{@booking.status}", status: :unprocessable_entity)
        end

        now = Time.current
        @booking.booking_offers.pending.update_all(response: "closed", responded_at: now, updated_at: now)
        @booking.booking_search_rounds.searching.update_all(status: "stopped", completed_at: now, updated_at: now)

        attributes = { status: "cancelled" }
        if @booking.awaiting_customer_decision? || @booking.preferred_partner_unavailable?
          attributes.merge!(customer_search_decision: "cancel", customer_decided_at: now)
        end
        @booking.update!(attributes)
      end

      @booking
    end
  end
end
