class AddUniqueIndexToPartnerServices < ActiveRecord::Migration[8.1]
  # A partner offers each service category once (they can switch it on / off with is_active).
  def change
    add_index :partner_services, [ :partner_id, :service_category_id ], unique: true, name: "index_partner_services_on_partner_and_category"
  end
end
