class CreateZakatAccountSettings < ActiveRecord::Migration[8.1]
  def change
    create_table :zakat_account_settings, id: :uuid do |t|
      t.references :account, null: false, foreign_key: { on_delete: :cascade }, type: :uuid, index: { unique: true }
      t.string :category
      t.string :company_pays_zakat
      t.decimal :zakatable_percent, precision: 7, scale: 4
      t.timestamps
    end
  end
end
