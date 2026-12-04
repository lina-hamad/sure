class AddZakatRuleChoices < ActiveRecord::Migration[8.1]
  def change
    change_table :zakat_profiles, bulk: true do |t|
      t.string :nisab_metal, null: false, default: "gold"
      t.decimal :manual_silver_price, precision: 19, scale: 4
      t.string :manual_silver_price_currency
      t.boolean :deduct_debts, null: false, default: false
      t.boolean :include_worn_jewelry, null: false, default: false
    end

    add_check_constraint :zakat_profiles, "nisab_metal IN ('gold', 'silver')", name: "chk_zakat_profiles_nisab_metal"

    # Long-term shares are no longer counted by a share of their value.
    remove_check_constraint :zakat_classifications,
      "zakatable_percentage IS NULL OR (zakatable_percentage >= 0 AND zakatable_percentage <= 100)",
      name: "chk_zakat_classifications_percentage"
    remove_column :zakat_classifications, :zakatable_percentage, :decimal, precision: 5, scale: 2
  end
end
