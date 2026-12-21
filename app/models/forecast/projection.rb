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
  # One month of the projection: the month, its income, spending, net and
  # the running balance at month end, plus the individual events that land
  # in it (issue #7: the show page expands a month into its events).
  MonthPoint = Data.define(:month, :income, :spending, :net, :balance, :events)

  # One planned amount landing on one date, in date order within a month.
  # kind is :income_source, :recurring_payment or :entry; amount is always
  # signed the way the projection treats it (income positive, spending
  # negative), and balance_after is the running balance once that event
  # has been absorbed.
  Event = Data.define(:date, :kind, :name, :amount, :balance_after)

  KIND_LABELS = {
    income_source: "income_source",
    recurring_payment: "recurring_payment",
    entry: "entry"
  }.freeze

  attr_reader :forecast

  def initialize(forecast)
    @forecast = forecast
  end

  # Month-by-month points from the Forecast's horizon start through its
  # horizon end. Each point carries that month's income, spending, net,
  # the running balance at month end, and the events landing in it.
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

      # Every event that lands inside the horizon, as a signed BigDecimal.
      events = []
      forecast.income_sources.each { |source| collect_source_events(events, source, kind: :income_source) }
      forecast.recurring_payments.each { |payment| collect_source_events(events, payment, kind: :recurring_payment) }
      forecast.entries.each { |entry| collect_entry_event(events, entry) }
      events.sort_by! { |e| [ e[:date], event_order(e[:kind]) ] }

      # Bucket by month once; the monthly table and the per-month drilldown
      # read the same bucketed data.
      by_month = events.group_by { |e| e[:date].beginning_of_month }

      balance = Money.new(0, forecast.currency)
      months.map do |month|
        month_events = by_month[month] || []

        income = BigDecimal("0")
        spending = BigDecimal("0")
        month_events.each do |event|
          if event[:amount].positive?
            income += event[:amount]
          else
            spending += -event[:amount]
          end
        end

        # Running balance after each event, in date order.
        running = balance
        events_with_balance = month_events.map do |event|
          running += Money.new(event[:amount], forecast.currency)
          Event.new(date: event[:date], kind: event[:kind], name: event[:name],
                    amount: Money.new(event[:amount], forecast.currency),
                    balance_after: running)
        end

        balance = running
        MonthPoint.new(month:, income: Money.new(income, forecast.currency),
                       spending: Money.new(spending, forecast.currency),
                       net: income - spending, balance:, events: events_with_balance)
      end
    end

    def horizon_months
      start_month = forecast.horizon_start.beginning_of_month
      end_month = forecast.horizon_end.beginning_of_month
      return [] if end_month < start_month

      (start_month..end_month).map { |d| d.beginning_of_month }.uniq
    end

    # Events from a recurring/one-time source within the horizon. Income
    # sources contribute (+), payments contribute (-).
    def collect_source_events(events, source, kind:)
      occurrence_dates(source).each do |date|
        next unless horizon_covers?(date.beginning_of_month)

        amount = kind == :income_source ? source.amount.to_d : -source.amount.to_d
        events << { date:, kind:, name: source.name, amount: }
      end
    end

    def collect_entry_event(events, entry)
      return if entry.date.blank?

      month = entry.date.beginning_of_month
      return unless horizon_covers?(month)

      events << { date: entry.date, kind: :entry, name: entry.name, amount: entry.amount.to_d }
    end

    # Tie-break order when events share a date: income first, then spending.
    def event_order(kind)
      case kind
      when :income_source then 0
      when :entry then 1
      when :recurring_payment then 2
      else 3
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
