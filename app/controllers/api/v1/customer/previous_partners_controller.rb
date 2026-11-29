# Professionals this customer can "book again": everyone who completed a booking for them.
#   GET /api/v1/customer/previous_partners
#   GET /api/v1/customer/previous_partners?service_category_id=4   (only those who offer that service)
class Api::V1::Customer::PreviousPartnersController < ApplicationController
  before_action :authenticate_customer!

  def index
    partners = Partner.where(id: current_customer.bookings.completed.select(:partner_id))
                      .includes(:user, partner_services: :service_category)

    if params[:service_category_id].present?
      partners = partners.where(id: PartnerService.where(service_category_id: params[:service_category_id], is_active: true).select(:partner_id))
    end

    completed_counts = current_customer.bookings.completed.group(:partner_id).count

    data = partners.order(:id).map do |partner|
      {
        id: partner.id,
        partner_name: partner.user.name,
        available_now: partner.active? && !partner.is_currently_working,
        completed_bookings: completed_counts.fetch(partner.id, 0),
        services: partner.partner_services.select(&:is_active).map { |ps| { service_category_id: ps.service_category_id, service: ps.service_category.category_name } }
      }
    end

    render_success(data: data, message: "Previously booked partners fetched successfully")
  end
end
