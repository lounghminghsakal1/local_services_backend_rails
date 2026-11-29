module Bookings
  # The partner the customer asked for rejected the offer or did not answer in time.
  # The booking waits for the customer: "other_partner" (normal flow) or "cancel".
  # If the customer does not answer within Booking::CUSTOMER_DECISION_WINDOW the booking expires
  # (CustomerDecisionExpirationJob).
  #
  # Called from: RejectBookingOfferService and BookingOfferExpirationJob.
  # PRECONDITION: the caller is inside a transaction and holds the booking row lock.
  class PreferredPartnerUnavailableService
    def initialize(booking:)
      @booking = booking
    end

    def call
      # Nothing to do if it already moved on (accepted, cancelled ...): keeps duplicate calls harmless.
      return @booking unless @booking.awaiting_partner_response? && @booking.preferred?

      deadline = Booking::CUSTOMER_DECISION_WINDOW.from_now

      @booking.update!(
        status: "preferred_partner_unavailable",
        customer_search_decision: "pending",
        customer_search_deadline_at: deadline
      )

      CustomerDecisionExpirationJob.set(wait_until: deadline).perform_later(@booking.id)
      # TODO: notify the customer ("your professional is not available") once notifications exist
      @booking
    end
  end
end
