class BookingSerializer
  def initialize(booking)
    @booking = booking
  end

  def as_json
    {
      id: @booking.id,
      status: @booking.status,
      service: @booking.service_category.category_name,
      service_category_id: @booking.service_category_id,
      address_id: @booking.address_id,
      customer_name: @booking.customer.user.name,
      address: {
        address_line: @booking.address.address_line,
        door_no: @booking.address.door_no,
        street: @booking.address.street,
        city: @booking.address.city,
        state: @booking.address.state,
        country: @booking.address.country
      },
      partner: serialize_partner,
      preferred_partner: serialize_preferred_partner,
      scheduled_at: @booking.scheduled_at,
      duration_mins: @booking.duration_mins,
      description: @booking.description,
      # While the booking waits for the customer's answer: the moment the time to answer runs out (else null)
      decision_deadline_at: waiting_for_customer? ? @booking.customer_search_deadline_at : nil,
      # While the customer's one-time extended (50 km) search runs: when it ends (else null)
      extended_search_deadline_at: @booking.searching_partner? ? @booking.extended_search_deadline_at : nil
    }
  end

  private

  def waiting_for_customer?
    @booking.awaiting_customer_decision? || @booking.preferred_partner_unavailable?
  end

  # The professional the customer asked for ("book again"); nil for a normal booking
  def serialize_preferred_partner
    return nil unless @booking.preferred_partner
    { id: @booking.preferred_partner.id, partner_name: @booking.preferred_partner.user.name }
  end

  def serialize_partner
    return nil unless @booking.partner
    {
      id: @booking.partner.id,
      partner_name: @booking.partner.user.name,
      partner_current_lat: @booking.partner.current_lat,
      partner_current_long: @booking.partner.current_long
    }
  end
end
