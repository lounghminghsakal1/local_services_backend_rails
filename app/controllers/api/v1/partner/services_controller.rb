# The services (categories) the logged-in partner offers. A partner only gets offers for services listed here.
#   GET    /api/v1/partner/services
#   POST   /api/v1/partner/services       { service: { service_category_id, experience?, is_active? } }
#   PATCH  /api/v1/partner/services/:id   { service: { experience?, is_active? } }
#   DELETE /api/v1/partner/services/:id
class Api::V1::Partner::ServicesController < ApplicationController
  before_action :authenticate_partner!

  def index
    services = current_partner.partner_services.includes(:service_category).order(:id)
    render_success(data: services.map { |ps| PartnerServiceSerializer.new(ps).as_json }, message: "Services fetched successfully")
  end

  def create
    category = ServiceCategory.find(service_params[:service_category_id])
    partner_service = current_partner.partner_services.create!(
      service_category: category,
      experience: service_params[:experience],
      is_active: service_params.fetch(:is_active, true)
    )
    render_success(data: PartnerServiceSerializer.new(partner_service).as_json, message: "Service added successfully", status: :created)
  end

  def update
    partner_service = current_partner.partner_services.includes(:service_category).find(params[:id])
    partner_service.update!(service_params.slice(:experience, :is_active))
    render_success(data: PartnerServiceSerializer.new(partner_service).as_json, message: "Service updated successfully")
  end

  def destroy
    current_partner.partner_services.find(params[:id]).destroy!
    render_success(data: nil, message: "Service removed successfully")
  end

  private

  def service_params
    params.require(:service).permit(:service_category_id, :experience, :is_active)
  end
end
