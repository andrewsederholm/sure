# A Forecast: a sandbox for planning future money, fully separate from the
# real ledger. Nothing in a Forecast references real accounts or entries, so
# adding, editing or removing anything here can never move real balances.
#
# Three kinds of planned money live under a Forecast:
#
#   ForecastIncomeSource      recurring or one-time income
#   ForecastRecurringPayment  recurring or one-time spending
#   ForecastEntry             a plain dated amount (income or spending,
#                             by sign) added however the user likes
#
# Forecast::Projection turns all of it into a month-by-month balance curve
# over a horizon, which is what answers questions like "how much might I
# have in June 2027?".
class Forecast < ApplicationRecord
  belongs_to :family

  has_many :income_sources,
           class_name: "ForecastIncomeSource",
           dependent: :destroy
  has_many :recurring_payments,
           class_name: "ForecastRecurringPayment",
           dependent: :destroy
  has_many :entries,
           class_name: "ForecastEntry",
           dependent: :destroy

  validates :name, presence: true, length: { maximum: 255 }
  validates :currency, presence: true

  scope :recent, -> { order(updated_at: :desc) }

  def to_param
    id
  end

  # The date range the projection runs over. Defaults: the day the Forecast
  # was created through two years out.
  def horizon_start
    start_date || created_at.to_date
  end

  def horizon_end
    end_date || horizon_start + 2.years
  end

  # The month-by-month projection. See Forecast::Projection.
  def projection
    Forecast::Projection.new(self)
  end
end
