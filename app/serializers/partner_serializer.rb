# A partner as the partner themself and the admin see it (never exposes the password digest).
class PartnerSerializer
  def initialize(partner)
    @partner = partner
  end

  def as_json
    {
      id: @partner.id,
      partner_name: @partner.user.name,
      email: @partner.user.email,
      status: @partner.status,
      is_currently_working: @partner.is_currently_working,
      available_now: @partner.active? && !@partner.is_currently_working,
      current_lat: @partner.current_lat,
      current_long: @partner.current_long,
      location_updated_at: @partner.location_updated_at,
      services: @partner.partner_services.map { |ps| PartnerServiceSerializer.new(ps).as_json }
    }
  end
end
