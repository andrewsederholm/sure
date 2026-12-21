# A plain dated amount inside a Forecast: "Paris trip, June 2027, -2400".
# The sign of the amount decides direction: positive adds, negative spends.
# Nothing about a ForecastEntry touches the real ledger.
class ForecastEntry < ApplicationRecord
  include Monetizable

  belongs_to :forecast

  monetize :amount

  before_validation :default_currency

  validates :name, presence: true, length: { maximum: 255 }
  validates :amount, numericality: true
  validates :currency, presence: true
  validates :date, presence: true

  scope :ordered, -> { order(date: :asc) }

  # The amount column is a plain decimal. A Money object assigned to it is
  # zeroed by the decimal type cast (Money is not Numeric/BigDecimal/String),
  # so unwrap it to BigDecimal at assignment time.
  def amount=(value)
    super(value.is_a?(Money) ? value.amount : value)
  end

  def income?
    amount.positive?
  end

  private
    def default_currency
      self.currency = forecast&.currency.presence || Current.family&.primary_currency_code || "USD"
    end
end
