class AddZakatSetupToProfiles < ActiveRecord::Migration[8.1]
  def change
    change_table :zakat_profiles, bulk: true do |t|
      t.string :madhab, null: false, default: "shafii"
      t.datetime :setup_completed_at
    end

    add_check_constraint :zakat_profiles, "madhab IN ('shafii', 'hanafi', 'maliki', 'hanbali')", name: "chk_zakat_profiles_madhab"

    # Profiles saved before the setup existed already hold the user's choices.
    reversible do |direction|
      direction.up { execute "UPDATE zakat_profiles SET setup_completed_at = updated_at" }
    end
  end
end
