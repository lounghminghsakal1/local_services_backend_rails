class PartnerServiceSerializer
  def initialize(partner_service)
    @partner_service = partner_service
  end

  def as_json
    {
      id: @partner_service.id,
      service_category_id: @partner_service.service_category_id,
      service: @partner_service.service_category.category_name,
      experience: @partner_service.experience,
      is_active: @partner_service.is_active == true
    }
  end
end
