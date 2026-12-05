require "test_helper"

class Zakat::HawlTest < ActiveSupport::TestCase
  TODAY = Date.new(2026, 12, 4)

  test "assesses today when no start date is known" do
    hawl = Zakat::Hawl.for(nil, today: TODAY)

    assert_equal :not_set, hawl.status
    assert_equal TODAY, hawl.assess_on
    assert_nil hawl.next_due_on
  end

  test "is upcoming during the first lunar year" do
    hawl = Zakat::Hawl.for(TODAY - 100, today: TODAY)

    assert_equal :upcoming, hawl.status
    assert_equal TODAY, hawl.assess_on
    assert_equal TODAY + 254, hawl.next_due_on
  end

  test "assesses on the latest anniversary once a year has passed" do
    anchor = TODAY - 354

    hawl = Zakat::Hawl.for(anchor, today: TODAY)

    assert hawl.complete?
    assert_equal TODAY, hawl.assess_on
    assert_equal 0, hawl.missed_years
  end

  test "knows when the assessed year began" do
    assert_nil Zakat::Hawl.for(nil, today: TODAY).start_on
    assert_equal TODAY - 100, Zakat::Hawl.for(TODAY - 100, today: TODAY).start_on
    assert_equal TODAY - 800 + 354, Zakat::Hawl.for(TODAY - 800, today: TODAY).start_on
  end

  test "follows a Gregorian year when asked to" do
    profile = Zakat::Profile.new(calendar: "gregorian", last_paid_on: TODAY - 365)

    assert_equal TODAY, profile.hawl(TODAY).assess_on
    assert_equal BigDecimal("0.02577"), profile.rate
  end

  test "counts from the later of the two dates" do
    profile = Zakat::Profile.new(last_paid_on: TODAY - 500, nisab_reached_on: TODAY - 40)

    assert_equal TODAY - 40, profile.anchor_date
  end

  test "counts earlier years that are not assessed" do
    hawl = Zakat::Hawl.for(TODAY - 800, today: TODAY)

    assert_equal TODAY - 800 + 708, hawl.assess_on
    assert_equal 1, hawl.missed_years
  end
end
