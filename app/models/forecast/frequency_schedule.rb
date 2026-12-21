# Shared frequency options for forecast income sources and recurring payments.
#
# The forecast UI offers named cadences plus an interval-based escape hatch.
# A frequency can be expressed either as a named cadence (monthly, yearly,
# weekly, biweekly, one_time) or as an interval in days (frequency == "days"
# + interval_days). The two encodings are exclusive: applying one clears the
# other.
class Forecast::FrequencySchedule
  NAMED_FREQUENCIES = %w[monthly yearly weekly biweekly one_time].freeze
  INTERVAL_FREQUENCIES = %w[days].freeze
  ALL_FREQUENCIES = (NAMED_FREQUENCIES + INTERVAL_FREQUENCIES).freeze

  def self.apply(record, frequency:, interval_days: nil)
    apply_named(record, frequency)
    apply_interval(record, frequency, interval_days)
    record
  end

  def self.named?(frequency)
    NAMED_FREQUENCIES.include?(frequency.to_s)
  end

  def self.interval?(frequency)
    INTERVAL_FREQUENCIES.include?(frequency.to_s)
  end

  def self.days_per_interval(interval_days)
    case interval_days.to_i
    when 7 then "week"
    when 14 then "2 weeks"
    else nil
    end
  end

  private_class_method def self.apply_named(record, frequency)
    return unless frequency.present? && named?(frequency)

    record.frequency = frequency
    record.interval_days = nil
  end

  private_class_method def self.apply_interval(record, frequency, interval_days)
    return unless interval?(frequency)

    days = interval_days.to_i
    record.frequency = "days"
    record.interval_days = days > 0 ? days : 1
  end
end
