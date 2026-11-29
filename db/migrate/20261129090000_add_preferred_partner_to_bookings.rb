class AddPreferredPartnerToBookings < ActiveRecord::Migration[8.1]
  # "Book the same professional again": the customer names the partner they want.
  # preferred_partner_id stays on the booking even after the partner is replaced by someone else,
  # so we always know what the customer originally asked for (partner_id = who actually does the job).
  def change
    add_reference :bookings, :preferred_partner, null: true, foreign_key: { to_table: :partners }
  end
end
