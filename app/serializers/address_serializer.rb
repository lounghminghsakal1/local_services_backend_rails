class AddressSerializer
  def initialize(address)
    @address = address
  end

  def as_json
    {
      id: @address.id,
      address_line: @address.address_line,
      door_no: @address.door_no,
      street: @address.street,
      city: @address.city,
      state: @address.state,
      country: @address.country,
      latitude: @address.latitude,
      longitude: @address.longitude,
      is_default: @address.is_default == true
    }
  end
end
