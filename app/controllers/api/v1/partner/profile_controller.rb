# The logged-in partner's own profile, location and availability.
#   GET   /api/v1/partner/profile
#   PATCH /api/v1/partner/location       { current_lat, current_long }   (call it when the app opens and every few minutes while online)
#   PATCH /api/v1/partner/availability   { status: "active" | "inactive" }
class Api::V1::Partner::ProfileController < ApplicationController
  before_action :authenticate_partner!

  def show
    render_success(data: serialized_partner, message: "Profile fetched successfully")
  end

  def update_location
    current_partner.update!(
      current_lat: params.require(:current_lat),
      current_long: params.require(:current_long),
      location_updated_at: Time.current # offers use the live location only while it is fresh (3 hours)
    )
    render_success(data: serialized_partner, message: "Location updated successfully")
  end

  def update_availability
    status = params.require(:status).to_s
    unless Partner.statuses.key?(status)
      raise AppError.new("status must be one of: #{Partner.statuses.keys.join(', ')}", status: :unprocessable_entity)
    end

    current_partner.update!(status: status)
    render_success(data: serialized_partner, message: "Availability updated successfully")
  end

  private

  def serialized_partner
    partner = Partner.includes(:user, partner_services: :service_category).find(current_partner.id)
    PartnerSerializer.new(partner).as_json
  end
end
