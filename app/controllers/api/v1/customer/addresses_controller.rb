# The logged-in customer's own addresses (a booking is made for one of them).
#   GET    /api/v1/customer/addresses
#   POST   /api/v1/customer/addresses        { address: { address_line, door_no, street, city, state, country?, latitude, longitude, is_default? } }
#   PATCH  /api/v1/customer/addresses/:id    { address: { ...any of the fields above } }
#   DELETE /api/v1/customer/addresses/:id
# Rules: the first address is the default automatically; making one default un-defaults the others;
# an address used by a booking cannot be deleted.
class Api::V1::Customer::AddressesController < ApplicationController
  before_action :authenticate_customer!

  def index
    addresses = current_user.addresses.order(is_default: :desc, id: :asc)
    render_success(data: addresses.map { |a| AddressSerializer.new(a).as_json }, message: "Addresses fetched successfully")
  end

  def create
    address = nil
    current_user.with_lock do # serializes this customer's address changes, so "only one default" always holds
      address = current_user.addresses.new(address_params)
      address.is_default = true if current_user.addresses.where(is_default: true).none?
      address.save!
      unset_other_defaults(address) if address.is_default
    end
    render_success(data: AddressSerializer.new(address).as_json, message: "Address created successfully", status: :created)
  end

  def update
    address = current_user.addresses.find(params[:id])
    current_user.with_lock do
      address.assign_attributes(address_params)
      if address.is_default_changed? && address.is_default == false && address.is_default_was
        raise AppError.new("Choose another address as the default instead of un-setting this one", status: :unprocessable_entity)
      end
      address.save!
      unset_other_defaults(address) if address.is_default
    end
    render_success(data: AddressSerializer.new(address).as_json, message: "Address updated successfully")
  end

  def destroy
    address = current_user.addresses.find(params[:id])
    current_user.with_lock do
      if address.bookings.exists?
        raise AppError.new("This address is used by a booking and cannot be deleted", status: :unprocessable_entity)
      end

      was_default = address.is_default
      address.destroy!
      # Keep exactly one default while any address is left
      current_user.addresses.order(id: :desc).first&.update!(is_default: true) if was_default
    end
    render_success(data: nil, message: "Address deleted successfully")
  end

  private

  def address_params
    params.require(:address).permit(:address_line, :door_no, :street, :city, :state, :country, :latitude, :longitude, :is_default)
  end

  def unset_other_defaults(address)
    current_user.addresses.where(is_default: true).where.not(id: address.id).update_all(is_default: false, updated_at: Time.current)
  end
end
