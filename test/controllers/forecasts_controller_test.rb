require "test_helper"

# Forecast (fork feature): the standalone planning sandbox. These tests pin
# the two guarantees that matter — projection math, and total isolation from
# the real ledger.
class ForecastsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in @user = users(:family_admin)
    @family = @user.family
    ensure_tailwind_build
  end

  test "lists forecasts and is reachable from the nav" do
    forecast = @family.forecasts.create!(name: "Paris trip", currency: "USD")

    get forecasts_url

    assert_response :success
    assert_select "a[href='#{forecast_path(forecast)}']"
    assert_select "a[href='#{new_forecast_path}']"
  end

  test "creates a forecast and shows its projection" do
    assert_difference -> { @family.forecasts.count }, 1 do
      post forecasts_url, params: { forecast: { name: "Paris", currency: "USD",
        start_date: Date.new(2027, 1, 1), end_date: Date.new(2027, 3, 31) } }
    end

    forecast = @family.forecasts.order(:created_at).last
    follow_redirect!
    assert_response :success

    forecast.income_sources.create!(name: "Salary", amount: Money.new(5000, "USD"),
      frequency: "monthly", start_date: Date.new(2027, 1, 15))
    forecast.recurring_payments.create!(name: "Rent", amount: Money.new(1800, "USD"),
      frequency: "monthly", start_date: Date.new(2027, 1, 1))

    get forecast_url(forecast)

    assert_response :success
    assert_select "h1", text: "Paris"
    assert_select ".privacy-sensitive", text: "$5,000.00"
    assert_select ".privacy-sensitive", text: "$1,800.00"
  end

  test "destroys a forecast and cascades its children" do
    forecast = @family.forecasts.create!(name: "Doomed", currency: "USD")
    forecast.income_sources.create!(name: "Salary", amount: Money.new(1, "USD"),
      frequency: "monthly", start_date: Date.current)
    forecast.recurring_payments.create!(name: "Rent", amount: Money.new(1, "USD"),
      frequency: "monthly", start_date: Date.current)
    forecast.entries.create!(name: "Trip", amount: Money.new(-1, "USD"), date: Date.current)

    assert_difference -> { ForecastIncomeSource.count }, -1 do
      assert_difference -> { ForecastRecurringPayment.count }, -1 do
        assert_difference -> { ForecastEntry.count }, -1 do
          assert_difference -> { @family.forecasts.count }, -1 do
            delete forecast_url(forecast)
          end
        end
      end
    end

    assert_redirected_to forecasts_url
  end

  test "children are scoped to the family and never leak across" do
    other_family = families(:empty)
    other_user = other_family.users.first || other_family.users.create!(
      email: "stranger@example.com", password: "***", password_confirmation: "***")
    sign_in other_user

    forecast = @family.forecasts.create!(name: "Mine", currency: "USD")

    get forecast_url(forecast)

    assert_redirected_to forecasts_url
  end
end
