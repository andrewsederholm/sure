# Turns a Forecast's planned money into a month-by-month balance curve.
#
# The question a Forecast exists to answer is "how much money might I have
# in <month> <year>?". The answer is a running balance that starts at zero
# and absorbs, month by month:
#
#   - ForecastIncomeSource occurrences (signed +)
#   - ForecastRecurringPayment occurrences (signed -)
#   - ForecastEntry amounts (signed by the amount itself)
#
# Everything is standalone: no Account, no Entry, no real balance feeds in.
# Currency handling is deliberately simple for v1: every row is assumed to
# be in the Forecast's currency, and amounts are summed as plain decimals.
class Forecast::Projection
  MonthPoint = Data.define(:month, :income, :spending, :net, :balance)

  attr_reader :forecast

  def initialize(forecast)
    @forecast = forecast
  end

  # Month-by-month points from the Forecast's horizon start through its
  # horizon end. Each point carries that month's income, spending, net and
  # the running balance at month end.
  def points
    @points ||= build_points
  end

  # The running balance at the end of a given month, or nil when the month
  # falls outside the horizon.
  def balance_at(month)
    point = points.find { |p| p.month == month.beginning_of_month }
    point&.balance
  end

  # Totals across the whole horizon.
  def totals
    zero = Money.new(0, forecast.currency)
    income = points.sum(zero) { |p| p.income }
    spending = points.sum(zero) { |p| p.spending }
    { income:, spending:, net: income - spending }
  end

  private
    def build_points
      months = horizon_months
      return [] if months.empty?

      flows = Hash.new { |h, k| h[k] = { income: BigDecimal("0"), spending: BigDecimal("0") } }

      forecast.income_sources.each { |source| add_source_occurrences(flows, source) }
      forecast.recurring_payments.each { |payment| add_source_occurrences(flows, payment, sign: -1) }
      forecast.entries.each { |entry| add_entry(flows, entry) }

      balance = Money.new(0, forecast.currency)
      months.map do |month|
        month_flows = flows[month]
        income = Money.new(month_flows[:income], forecast.currency)
        spending = Money.new(month_flows[:spending], forecast.currency)
        balance += income - spending
        MonthPoint.new(month:, income:, spending:, net: income - spending, balance:)
      end
    end

    def horizon_months
      start_month = forecast.horizon_start.beginning_of_month
      end_month = forecast.horizon_end.beginning_of_month
      return [] if end_month < start_month

      (start_month..end_month).map { |d| d.beginning_of_month }.uniq
    end

    # Occurrences of a recurring/one-time source within the horizon.
    # Income sources add (+), payments subtract (-).
    def add_source_occurrences(flows, source, sign: 1)
      occurrence_dates(source).each do |date|
        month = date.beginning_of_month
        next unless horizon_covers?(month)

        if sign.positive?
          flows[month][:income] += source.amount.to_d
        else
          flows[month][:spending] += source.amount.to_d
        end
      end
    end

    def add_entry(flows, entry)
      month = entry.date&.beginning_of_month
      return unless month && horizon_covers?(month)

      amount = entry.amount.to_d
      if amount.positive?
        flows[month][:income] += amount
      else
        flows[month][:spending] += -amount
      end
    end

    def horizon_covers?(month)
      month >= forecast.horizon_start.beginning_of_month &&
        month <= forecast.horizon_end.beginning_of_month
    end

    # The dates a source actually pays out inside the horizon.
    def occurrence_dates(source)
      return [] if source.amount.to_d.zero?

      case source.frequency
      when "monthly" then monthly_dates(source)
      when "yearly" then yearly_dates(source)
      when "weekly" then interval_dates(source, 7)
      when "biweekly" then interval_dates(source, 14)
      when "days" then interval_dates(source, source.interval_days || 7)
      when "one_time" then one_time_dates(source)
      else []
      end
    end

    def monthly_dates(source)
      start = source.start_date || forecast.horizon_start
      return [] if start.blank?

      last = source.end_date || forecast.horizon_end
      return [] if last.blank? || last < start

      first_month = [ start.beginning_of_month, forecast.horizon_start.beginning_of_month ].max
      last_month = [ last.beginning_of_month, forecast.horizon_end.beginning_of_month ].min
      return [] if last_month < first_month

      months = []
      cursor = first_month
      while cursor <= last_month
        months << safe_day(cursor, start)
        cursor = (cursor.end_of_month + 1.day).beginning_of_month
      end
      months
    end

    def yearly_dates(source)
      start = source.start_date || forecast.horizon_start
      return [] if start.blank?

      last = source.end_date || forecast.horizon_end
      return [] if last.blank? || last < start

      horizon_first = forecast.horizon_start.beginning_of_month
      horizon_last = forecast.horizon_end.beginning_of_month

      dates = []
      year = start.year
      while Date.new(year, start.month, 1) <= last
        candidate = safe_day(Date.new(year, start.month, 1), start)
        month = candidate.beginning_of_month
        dates << candidate if month >= horizon_first && month <= horizon_last
        year += 1
      end
      dates
    end

    def one_time_dates(source)
      date = source.start_date
      return [] if date.blank? || !horizon_covers?(date.beginning_of_month)

      [ date ]
    end

    # Generates dates at a fixed interval (in days) from start_date through end_date.
    def interval_dates(source, interval_days)
      start = source.start_date || forecast.horizon_start
      return [] if start.blank? || interval_days <= 0

      last = source.end_date || forecast.horizon_end
      return [] if last.blank? || last < start

      horizon_first = forecast.horizon_start.beginning_of_month
      horizon_last = forecast.horizon_end.beginning_of_month

      dates = []
      current = start
      while current <= last
        month = current.beginning_of_month
        dates << current if month >= horizon_first && month <= horizon_last
        current += interval_days
      end
      dates
    end

    # Clamps a day-of-month into a month (Jan 31 -> Feb 28/29 style).
    def safe_day(month, reference)
      day = reference.day
      days_in_month = Date.new(month.year, month.month, -1).day
      Date.new(month.year, month.month, [ day, days_in_month ].min)
    end
end
