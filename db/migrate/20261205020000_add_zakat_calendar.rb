class AddZakatCalendar < ActiveRecord::Migration[8.1]
  def change
    add_column :zakat_profiles, :calendar, :string, null: false, default: "hijri"
    add_check_constraint :zakat_profiles, "calendar IN ('hijri', 'gregorian')", name: "chk_zakat_profiles_calendar"
  end
end
