# Forecast (fork feature): a sandbox for planning future money, fully
# standalone from the real ledger. Nothing under /forecasts touches an
# Account or an Entry, so nothing here can move a real balance.
#
# A Forecast owns three kinds of planned money, each managed through its
# own nested controller:
#
#   ForecastIncomeSource      recurring or one-time income
#   ForecastRecurringPayment  recurring or one-time spending
#   ForecastEntry             a plain dated amount (income or spending,
#                             by sign) added however the user likes
#
# Forecast::Projection turns all of it into a month-by-month balance curve
# over the Forecast's horizon, which is what answers questions like "how
# much might I have in June 2027?".
class ForecastsController < ApplicationController
  before_action :set_forecast, only: %i[show edit update destroy]
  rescue_from ActiveRecord::RecordNotFound, with: :forecast_not_found

  def index
    @forecasts = Current.family.forecasts.recent
  end

  def show
    @projection = @forecast.projection
    @points = @projection.points
    @totals = @projection.totals
    @income_sources = @forecast.income_sources.ordered
    @recurring_payments = @forecast.recurring_payments.ordered
    @entries = @forecast.entries.ordered
  end

  def new
    @forecast = Current.family.forecasts.new(currency: Current.family.primary_currency_code)
  end

  def create
    @forecast = Current.family.forecasts.new(forecast_params)
    @forecast.currency = Current.family.primary_currency_code if @forecast.currency.blank?

    if @forecast.save
      redirect_to forecast_path(@forecast), notice: t(".success")
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @forecast.update(forecast_params)
      redirect_to forecast_path(@forecast), notice: t(".success")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @forecast.destroy!
    redirect_to forecasts_path, notice: t(".success")
  end

  private
    def set_forecast
      @forecast = Current.family.forecasts.find(params[:id])
    end

    def forecast_not_found
      redirect_to forecasts_path, alert: t(".not_found")
    end

    def forecast_params
      params.require(:forecast).permit(:name, :description, :start_date, :end_date, :currency)
    end
end
