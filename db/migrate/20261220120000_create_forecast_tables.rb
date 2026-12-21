# Forecast (fork feature): a sandbox for planning future money.
#
# Everything here is deliberately standalone: forecast rows never reference
# real accounts or the entries table, so nothing in Forecast can move the
# real ledger. A Forecast belongs to a family; income sources and recurring
# payments generate dated flows over a horizon; one-off entries are plain
# dated amounts.
class CreateForecastTables < ActiveRecord::Migration[8.1]
  def change
    create_table :forecasts, id: :uuid do |t|
      t.references :family, null: false, foreign_key: { on_delete: :cascade }, type: :uuid
      t.string :name, null: false
      t.text :description
      t.date :start_date
      t.date :end_date
      t.string :currency, null: false
      t.timestamps
    end

    create_table :forecast_income_sources, id: :uuid do |t|
      t.references :forecast, null: false, foreign_key: { on_delete: :cascade }, type: :uuid
      t.string :name, null: false
      t.decimal :amount, precision: 30, scale: 6, null: false, default: 0
      t.string :currency, null: false
      # "monthly" | "yearly" | "one_time"
      t.string :frequency, null: false, default: "monthly"
      t.date :start_date
      t.date :end_date
      t.timestamps
    end

    create_table :forecast_recurring_payments, id: :uuid do |t|
      t.references :forecast, null: false, foreign_key: { on_delete: :cascade }, type: :uuid
      t.string :name, null: false
      t.decimal :amount, precision: 30, scale: 6, null: false, default: 0
      t.string :currency, null: false
      # "monthly" | "yearly" | "one_time"
      t.string :frequency, null: false, default: "monthly"
      t.date :start_date
      t.date :end_date
      t.timestamps
    end

    create_table :forecast_entries, id: :uuid do |t|
      t.references :forecast, null: false, foreign_key: { on_delete: :cascade }, type: :uuid
      t.string :name, null: false
      t.decimal :amount, precision: 30, scale: 6, null: false, default: 0
      t.string :currency, null: false
      t.date :date, null: false
      t.text :note
      t.timestamps
    end

    add_index :forecast_entries, :date
    add_index :forecast_income_sources, :frequency
    add_index :forecast_recurring_payments, :frequency
  end
end
