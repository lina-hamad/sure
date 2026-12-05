require "test_helper"

# Changes to records, including backdated ones, reach the Zakat figures once Sure
# has recalculated the account balances.
class Zakat::RecordsUpdateTest < ActiveSupport::TestCase
  include EntriesTestHelper, ZakatTestHelper

  setup do
    @user = users(:family_admin)
    @account = create_zakat_account(Depository.new, balance: 10_000)
    create_valuation(account: @account, kind: "opening_anchor", amount: 10_000, date: days_ago(100))
  end

  test "adding, editing and deleting a backdated transaction updates earlier months" do
    assert_zakatable 10_000, on: days_ago(40)

    entry = create_transaction(account: @account, amount: 1_000, date: days_ago(60))

    assert_zakatable 9_000, on: days_ago(40)
    assert_zakatable 10_000, on: days_ago(80)

    entry.update!(amount: 3_000)

    assert_zakatable 7_000, on: days_ago(40)

    entry.update!(date: days_ago(20))

    assert_zakatable 10_000, on: days_ago(40)
    assert_zakatable 7_000, on: days_ago(10)

    entry.destroy!

    assert_zakatable 10_000, on: days_ago(10)
  end

  test "importing a backdated record updates earlier months" do
    import = @user.family.imports.create!(
      type: "TransactionImport", account: @account,
      raw_file_str: "date,amount,name\n#{days_ago(60).iso8601},500,Imported income\n",
      date_col_label: "date", amount_col_label: "amount", name_col_label: "name",
      date_format: "%Y-%m-%d", number_format: "1,234.56", signage_convention: "inflows_positive"
    )
    import.generate_rows_from_csv

    import.reload.import!

    assert_zakatable 10_500, on: days_ago(40)
    assert_zakatable 10_000, on: days_ago(80)
  end

  private
    def days_ago(count)
      Date.current - count
    end

    def assert_zakatable(amount, on:)
      Balance::Materializer.new(Account.find(@account.id), strategy: :forward).materialize_balances

      total = Zakat::Assessment.new(user: @user, date: on, accounts: [ Account.find(@account.id) ]).zakatable_total

      assert_equal Money.new(amount, "USD"), total
    end
end
