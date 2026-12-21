require "test_helper"

# Forecast (fork feature): the projection engine sums plain decimals per
# month; these tests pin the arithmetic.
class ForecastProjectionTest < ActiveSupport::TestCase
  setup do
    @user = users(:family_admin)
    @family = @user.family
    @forecast = @family.forecasts.create!(name: "Test", currency: "USD",
      start_date: Date.new(2027, 1, 1), end_date: Date.new(2027, 3, 31))
  end

  teardown { @forecast.destroy }

  test "monthly income and payments accumulate month over month" do
    @forecast.income_sources.create!(name: "Salary", amount: Money.new(5000, "USD"),
      frequency: "monthly", start_date: Date.new(2027, 1, 1))
    @forecast.recurring_payments.create!(name: "Rent", amount: Money.new(1800, "USD"),
      frequency: "monthly", start_date: Date.new(2027, 1, 1))

    points = @forecast.projection.points

    assert_equal 3, points.size
    assert_equal [ 3200.0, 6400.0, 9600.0 ], points.map { |p| p.balance.to_f }
  end

  test "one-time income lands only in its month" do
    @forecast.entries.create!(name: "Bonus", amount: Money.new(1000, "USD"), date: Date.new(2027, 2, 10))
    @forecast.recurring_payments.create!(name: "Rent", amount: Money.new(500, "USD"),
      frequency: "monthly", start_date: Date.new(2027, 1, 1))

    points = @forecast.projection.points

    assert_equal [ -500.0, 500.0, -500.0 ], points.map { |p| p.net.to_f }
    assert_equal [ -500.0, 0.0, -500.0 ], points.map { |p| p.balance.to_f }
  end

  test "payments scheduled after end_date are excluded" do
    @forecast.recurring_payments.create!(name: "Late rent", amount: Money.new(900, "USD"),
      frequency: "monthly", start_date: Date.new(2027, 4, 1))

    # The horizon still spans Jan-Mar, but no spending lands in those months.
    balances = @forecast.projection.points.map { |p| p.balance.to_f }
    assert_equal [ 0.0, 0.0, 0.0 ], balances
  end

  test "an empty forecast still produces one point per month in the horizon" do
    points = @forecast.projection.points

    assert_equal 3, points.size
    assert_equal [ 0.0, 0.0, 0.0 ], points.map { |p| p.balance.to_f }
  end

  test "negative entries subtract from the balance" do
    @forecast.entries.create!(name: "Paris", amount: Money.new(-2400, "USD"), date: Date.new(2027, 6, 15))
    @forecast.recurring_payments.create!(name: "Rent", amount: Money.new(1000, "USD"),
      frequency: "monthly", start_date: Date.new(2027, 1, 1))

    @forecast.update!(end_date: Date.new(2027, 7, 31))
    points = @forecast.projection.points

    # Jan-May: -1000/mo; June: -1000 - 2400; July: -1000
    assert_equal [ -1000.0, -2000.0, -3000.0, -4000.0, -5000.0, -8400.0, -9400.0 ],
      points.map { |p| p.balance.to_f }
  end
end
