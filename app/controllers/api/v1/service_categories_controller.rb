# Public (no token): the service list is needed on screens before login too.
# GET /api/v1/service_categories
class Api::V1::ServiceCategoriesController < ApplicationController
  def index
    categories = ServiceCategory.order(:id).map do |category|
      { id: category.id, name: category.category_name, description: category.description, min_price: category.min_price }
    end
    render_success(data: categories, message: "Service categories fetched successfully")
  end
end
