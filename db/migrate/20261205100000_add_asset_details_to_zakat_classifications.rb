class AddAssetDetailsToZakatClassifications < ActiveRecord::Migration[8.1]
  def change
    change_table :zakat_classifications, bulk: true do |t|
      t.string :metal_type
      t.decimal :weight_grams, precision: 12, scale: 3
      t.boolean :personal_jewelry, null: false, default: false
      t.decimal :zakatable_percentage, precision: 5, scale: 2
      t.boolean :include_in_zakat, null: false, default: true
      t.boolean :already_paid, null: false, default: false
    end

    add_check_constraint :zakat_classifications, "weight_grams IS NULL OR weight_grams > 0", name: "chk_zakat_classifications_weight"
    add_check_constraint :zakat_classifications,
      "zakatable_percentage IS NULL OR (zakatable_percentage >= 0 AND zakatable_percentage <= 100)",
      name: "chk_zakat_classifications_zakatable_percentage"
  end
end
