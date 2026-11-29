module Bookings
  # The customer's answer to "your professional is not available":
  #   decision "other_partner" -> normal flow: booking goes back to pending_admin_review
  #                               (the admin assigns / broadcasts; the partner who already
  #                               rejected or ignored it is never offered it again by a broadcast)
  #   decision "cancel"        -> booking is cancelled
  class HandlePreferredPartnerDecisionService
    def initialize(booking:, decision:)
      @booking = booking
      @decision = decision.to_s
    end

    def call
      unless %w[other_partner cancel].include?(@decision)
        raise AppError.new("decision must be 'other_partner' or 'cancel'", status: :unprocessable_entity)
      end

      ApplicationRecord.transaction do
        @booking.lock! # reloads the booking, so the checks below see fresh data

        unless @booking.preferred_partner_unavailable? && @booking.decision_pending?
          raise AppError.new("Booking is not waiting for this decision (status: #{@booking.status})", status: :unprocessable_entity)
        end

        deadline = @booking.customer_search_deadline_at
        if deadline.nil? || deadline <= Time.current
          raise AppError.new("The time to decide is over", status: :unprocessable_entity)
        end

        if @decision == "cancel"
          @booking.update!(status: "cancelled", customer_search_decision: "cancel", customer_decided_at: Time.current)
        else
          @booking.update!(
            status: "pending_admin_review",
            assignment_mode: nil,
            customer_search_decision: "other_partner",
            customer_decided_at: Time.current
          )
        end
      end

      @booking
    end
  end
end
