class CreateZakatProfiles < ActiveRecord::Migration[8.1]
  def change
    create_table :zakat_profiles, id: :uuid do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, type: :uuid, index: { unique: true }
      t.string :nisab_basis, null: false, default: "average"
      t.string :debt_deduction, null: false, default: "none"
      t.boolean :jewelry_wear_zakatable, null: false, default: false
      t.string :calendar, null: false, default: "hijri"
      t.date :zakat_date
      t.decimal :gold_price_per_gram, precision: 19, scale: 4
      t.decimal :silver_price_per_gram, precision: 19, scale: 4
      t.timestamps
    end
  end
end
