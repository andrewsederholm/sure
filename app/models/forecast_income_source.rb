# One planned income stream inside a Forecast: a paycheck, a side gig, a
# refund. Deliberately independent of the real ledger: the amount lives here,
# never on an Account.
#
# frequency drives the projection:
#   monthly   every month from start_date through end_date (nil end = open)
#   yearly    every year on the same month/day
#   weekly    every week from start_date through end_date
#   biweekly  every two weeks from start_date through end_date
#   one_time  a single payment on start_date
#   days      every N days (interval_days controls the N)
class ForecastIncomeSource < ApplicationRecord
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
