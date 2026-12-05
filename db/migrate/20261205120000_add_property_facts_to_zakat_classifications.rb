class AddPropertyFactsToZakatClassifications < ActiveRecord::Migration[8.1]
  # The facts a property's Zakat treatment is decided from (Shafi'i). The user
  # states facts; Zakat::PropertyClassifier decides. The original purpose is kept
  # as entered, and a change of purpose is recorded beside it, never over it.
  def change
    change_table :zakat_classifications, bulk: true do |t|
      t.string :acquisition_method
      t.date :acquired_on
      t.string :original_purpose
      t.decimal :purchase_price, precision: 19, scale: 4
      t.string :current_use
      t.decimal :monthly_rental_income, precision: 19, scale: 4
      t.decimal :annual_expenses, precision: 19, scale: 4
      t.boolean :mixed_use, null: false, default: false
      t.boolean :purpose_changed, null: false, default: false
      t.string :previous_purpose
      t.string :new_purpose
      t.date :purpose_changed_on
    end
  end
end
