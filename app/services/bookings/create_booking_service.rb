module Bookings
  # Creates a booking.
  #
  # Normal booking:                      status pending_admin_review (the admin takes it from there).
  # "Book again" (preferred_partner_id): the customer names a professional who already completed a
  #   booking for them. The booking skips the admin and goes straight to that ONE partner as an offer
  #   that expires after Booking::PREFERRED_PARTNER_RESPONSE_WINDOW (30 min).
  #   Accepted -> confirmed. Rejected / ignored -> Bookings::PreferredPartnerUnavailableService.
  class CreateBookingService
    def initialize(customer:, booking_params:)
      @customer = customer
      @booking_params = booking_params
    end

    def call
      service_category = ServiceCategory.find(@booking_params[:service_category_id]) # raises RecordNotFound -> 404 (rescued in ApplicationController)
      address = Address.find_by!(id: @booking_params[:address_id], user_id: @customer.user_id)

      preferred_partner = find_preferred_partner(service_category)
      return create_booking(service_category, address) unless preferred_partner

      create_booking_for_preferred_partner(service_category, address, preferred_partner)
    end

    private

    def create_booking(service_category, address)
      Booking.create!(
        customer: @customer,
        service_category: service_category,
        address: address,
        scheduled_at: @booking_params[:scheduled_at],
        duration_mins: @booking_params[:duration_mins],
        description: @booking_params[:description],
        status: :pending_admin_review
      )
    end

    def create_booking_for_preferred_partner(service_category, address, partner)
      now = Time.current
      expires_at = now + Booking::PREFERRED_PARTNER_RESPONSE_WINDOW
      offer = nil

      booking = ApplicationRecord.transaction do
        new_booking = Booking.create!(
          customer: @customer,
          service_category: service_category,
          address: address,
          scheduled_at: @booking_params[:scheduled_at],
          duration_mins: @booking_params[:duration_mins],
          description: @booking_params[:description],
          status: :awaiting_partner_response,
          assignment_mode: :preferred,
          preferred_partner: partner
        )

        offer = new_booking.booking_offers.create!(
          partner: partner,
          source: "preferred",
          offered_at: now,
          expires_at: expires_at
        )
        new_booking
      end

      # After the commit, so the job can never fire for an offer that was rolled back.
      BookingOfferExpirationJob.set(wait_until: expires_at).perform_later(offer.id)
      booking
    end

    # Returns nil for a normal booking, or the partner the customer asked for (after validating it).
    def find_preferred_partner(service_category)
      partner_id = @booking_params[:preferred_partner_id]
      return nil if partner_id.blank?

      # Only a professional who already finished a job for THIS customer can be booked again.
      # (Checked first, so the error does not reveal whether some other partner id exists.)
      unless @customer.bookings.completed.where(partner_id: partner_id).exists?
        raise AppError.new("You can only book again a professional who has completed a booking for you", status: :unprocessable_entity)
      end

      partner = Partner.includes(:user, :partner_services).find(partner_id)

      unless partner.active?
        raise AppError.new("#{partner.user.name} is not active right now", status: :unprocessable_entity)
      end

      unless partner.partner_services.any? { |ps| ps.service_category_id == service_category.id && ps.is_active }
        raise AppError.new("#{partner.user.name} does not provide #{service_category.category_name} service", status: :unprocessable_entity)
      end

      if partner.is_currently_working
        raise AppError.new("#{partner.user.name} is busy with another booking right now", status: :unprocessable_entity)
      end

      partner
    end
  end
end
