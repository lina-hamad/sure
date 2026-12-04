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

  test "counts earlier years that are not assessed" do
    hawl = Zakat::Hawl.for(TODAY - 800, today: TODAY)

    assert_equal TODAY - 800 + 708, hawl.assess_on
    assert_equal 1, hawl.missed_years
  end
end
