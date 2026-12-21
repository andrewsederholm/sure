# One planned spending stream inside a Forecast: rent, a subscription, a
# car payment. Same shape as ForecastIncomeSource, opposite sign of money:
# the projection subtracts these.
class ForecastRecurringPayment < ApplicationRecord
  FREQUENCIES = %w[monthly yearly weekly biweekly one_time days].freeze

  include Monetizable

  belongs_to :forecast

  monetize :amount

  before_validation :default_currency
  before_validation :apply_frequency_schedule

  validates :name, presence: true, length: { maximum: 255 }
  validates :amount, numericality: { greater_than_or_equal_to: 0 }
  validates :currency, presence: true
  validates :frequency, inclusion: { in: FREQUENCIES }
  validates :interval_days, numericality: { greater_than: 0 }, allow_nil: true
  validate :end_not_before_start

  scope :ordered, -> { order(:name) }

  # The amount column is a plain decimal. A Money object assigned to it is
  # zeroed by the decimal type cast (Money is not Numeric/BigDecimal/String),
  # so unwrap it to BigDecimal at assignment time.
  def amount=(value)
    super(value.is_a?(Money) ? value.amount : value)
  end

  private
    def default_currency
      self.currency = forecast&.currency.presence || Current.family&.primary_currency_code || "USD"
    end

    def apply_frequency_schedule
      Forecast::FrequencySchedule.apply(self, frequency:, interval_days:)
    end

    def end_not_before_start
      return if start_date.blank? || end_date.blank? || end_date >= start_date

      errors.add(:end_date, "must be on or after the start date")
    end
end
