# Lets the admin pick partners for manual assignment.
#   GET /api/v1/admin/partners
#   GET /api/v1/admin/partners?service_category_id=4&available=true&status=active
class Api::V1::Admin::PartnersController < ApplicationController
  before_action :authenticate_admin!

  def index
    partners = Partner.includes(:user, partner_services: :service_category).order(:id)

    if params[:service_category_id].present?
      partners = partners.where(id: PartnerService.where(service_category_id: params[:service_category_id], is_active: true).select(:partner_id))
    end

    if params[:status].present?
      unless Partner.statuses.key?(params[:status].to_s)
        raise AppError.new("status must be one of: #{Partner.statuses.keys.join(', ')}", status: :unprocessable_entity)
      end
      partners = partners.where(status: params[:status].to_s)
    end

    # available=true: active and not busy with another booking (exactly who a manual assignment accepts)
    partners = partners.where(status: "active", is_currently_working: false) if ActiveModel::Type::Boolean.new.cast(params[:available])

    render_success(data: partners.map { |partner| PartnerSerializer.new(partner).as_json }, message: "Partners fetched successfully")
  end

  def show
    partner = Partner.includes(:user, partner_services: :service_category).find(params[:id])
    render_success(data: PartnerSerializer.new(partner).as_json, message: "Partner fetched successfully")
  end
end
