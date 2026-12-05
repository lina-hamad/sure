class AddAssetTypeToZakatClassifications < ActiveRecord::Migration[8.1]
  def change
    change_table :zakat_classifications, bulk: true do |t|
      # What the asset is for Zakat (e.g. retirement_pretax, business_inventory,
      # primary_residence); sets the default zakatable percentage.
      t.string :asset_type
      # The share of the asset that is the user's, for property and businesses held with others.
      t.decimal :ownership_percentage, precision: 5, scale: 2
    end

    add_check_constraint :zakat_classifications,
      "ownership_percentage IS NULL OR (ownership_percentage > 0 AND ownership_percentage <= 100)",
      name: "chk_zakat_classifications_ownership"
  end
end
