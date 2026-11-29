class Api::V1::Admin::BookingsController < ApplicationController
  before_action :authenticate_admin! # admin endpoints: only a logged-in admin gets in; current_admin comes from the token

  def manual_assign
    booking = Booking.find(params[:id]) # present in url iteself so its :id
    manual_assigned_booking = Bookings::HandleBookingManualAssignService.new(admin: current_admin, booking: booking, manual_assign_params: params).call
    render_success(data: BookingSerializer.new(manual_assigned_booking).as_json, message: "Booking assigned successfully", status: :ok)
  end

  def broadcast
    booking = Booking.find(params[:id])
    broadcasted_booking = Bookings::HandleBookingBroadcastService.new(admin: current_admin, booking: booking).call
    render_success(data: BookingSerializer.new(broadcasted_booking).as_json, message: "Booking broad casted successfully", status: :ok)
  end

  # GET /api/v1/admin/bookings                      -> bookings waiting for an admin (pending_admin_review)
  # GET /api/v1/admin/bookings?status=confirmed     -> any one status
  # GET /api/v1/admin/bookings?status=all           -> everything
  def index
    status = params[:status].presence || Booking::BOOKING_ASSIGNABLE_STATUS
    if status != "all" && !Booking.statuses.key?(status.to_s)
      raise AppError.new("status must be 'all' or one of: #{Booking.statuses.keys.join(', ')}", status: :unprocessable_entity)
    end

    # includes(...) loads every association the serializer touches in a handful of queries
    # instead of several extra queries per booking; order makes the list order stable.
    all_bookings = Booking.includes({ customer: :user }, { partner: :user }, { preferred_partner: :user }, :address, :service_category)
                          .order(:scheduled_at, :id)
    all_bookings = all_bookings.where(status: status.to_s) unless status == "all"
    all_bookings_serialized_array = all_bookings.map do |booking|
      BookingSerializer.new(booking).as_json
    end
    render_success(data: all_bookings_serialized_array)
  end

  def show
    booking = Booking.find(params[:id])
    render_success(data: BookingSerializer.new(booking).as_json)
  end
end


# For manual assign -> admin can assign 1 or more partners so for a particular booking
# admin can send multiple partner_id s in body
# {
#   "partner_ids": [1, 2, 4]
# }
#
#
#
