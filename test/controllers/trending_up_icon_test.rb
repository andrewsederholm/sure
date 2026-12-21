require "test_helper"

class TrendingUpIconTest < ActionDispatch::IntegrationTest
  test "trending-up icon renders on forecast index" do
    user = users(:family_admin)
    sign_in user
    get "/forecasts"
    assert_response :success
    # lucide-rails renders SVGs inline; the trending-up icon has this path
    assert_match(/M16 7h6v6/, response.body, "trending-up icon SVG path should be in the page")
  end

  test "trending-up icon renders on forecast show" do
    user = users(:family_admin)
    sign_in user
    f = Forecast.create!(family: user.family, name: "Test", currency: "USD")
    get "/forecasts/#{f.id}"
    assert_response :success
    assert_match(/M16 7h6v6/, response.body, "trending-up icon should render on show page")
  end

  test "forecast new form renders" do
    user = users(:family_admin)
    sign_in user
    get "/forecasts/new"
    assert_response :success
  end

  test "child new forms render" do
    user = users(:family_admin)
    sign_in user
    f = Forecast.create!(family: user.family, name: "Test", currency: "USD")
    get "/forecasts/#{f.id}/forecast_income_sources/new"
    assert_response :success
    get "/forecasts/#{f.id}/forecast_recurring_payments/new"
    assert_response :success
    get "/forecasts/#{f.id}/forecast_entries/new"
    assert_response :success
  end

  test "child edit forms render" do
    user = users(:family_admin)
    sign_in user
    f = Forecast.create!(family: user.family, name: "Test", currency: "USD")
    src = ForecastIncomeSource.create!(forecast: f, name: "Salary", amount: 5000, currency: "USD")
    pay = ForecastRecurringPayment.create!(forecast: f, name: "Rent", amount: 2000, currency: "USD")
    entry = ForecastEntry.create!(forecast: f, name: "Bonus", amount: 1000, currency: "USD", date: Date.today)
    get "/forecast_income_sources/#{src.id}/edit"
    assert_response :success
    get "/forecast_recurring_payments/#{pay.id}/edit"
    assert_response :success
    get "/forecast_entries/#{entry.id}/edit"
    assert_response :success
  end
end
