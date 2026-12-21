class AddIntervalFrequencyToForecastSources < ActiveRecord::Migration[8.1]
  def change
    add_column :forecast_income_sources, :interval_frequency, :string
    add_column :forecast_income_sources, :interval_days, :integer
    add_column :forecast_recurring_payments, :interval_frequency, :string
    add_column :forecast_recurring_payments, :interval_days, :integer
  end
end
