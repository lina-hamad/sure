class CreateZakatTables < ActiveRecord::Migration[8.1]
  def change
    create_table :zakat_profiles, id: :uuid do |t|
      t.references :user, type: :uuid, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.date :last_paid_on
      t.date :nisab_reached_on
      t.decimal :manual_gold_price, precision: 19, scale: 4
      t.string :manual_gold_price_currency
      t.timestamps
    end

    create_table :zakat_classifications, id: :uuid do |t|
      t.references :user, type: :uuid, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :account, type: :uuid, null: false, foreign_key: { on_delete: :cascade }
      t.string :category, null: false
      t.decimal :zakatable_percentage, precision: 5, scale: 2
      t.decimal :due_amount, precision: 19, scale: 4
      t.timestamps
    end

    add_index :zakat_classifications, [ :user_id, :account_id ], unique: true
    add_check_constraint :zakat_classifications,
      "zakatable_percentage IS NULL OR (zakatable_percentage >= 0 AND zakatable_percentage <= 100)",
      name: "chk_zakat_classifications_percentage"
    add_check_constraint :zakat_classifications,
      "due_amount IS NULL OR due_amount >= 0",
      name: "chk_zakat_classifications_due_amount"
  end
end
