# Forecast (fork feature): planned spending streams inside a Forecast
# sandbox. Standalone from the real ledger: nothing here references an
# Account.
class ForecastRecurringPaymentsController < ApplicationController
  include StreamExtensions

  before_action :set_forecast, only: %i[new create]
  before_action :set_recurring_payment, only: %i[edit update destroy]
  rescue_from ActiveRecord::RecordNotFound, with: :not_found

  def new
    @recurring_payment = @forecast.recurring_payments.new(
      currency: @forecast.currency,
      frequency: "monthly",
      start_date: Date.current.beginning_of_month
    )
  end

  def create
    @recurring_payment = @forecast.recurring_payments.new(recurring_payment_params)

    if @recurring_payment.save
      frame_redirect_to forecast_path(@forecast), notice: t(".success")
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @recurring_payment.update(recurring_payment_params)
      frame_redirect_to forecast_path(@forecast), notice: t(".success")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @recurring_payment.destroy!
    frame_redirect_to forecast_path(@forecast), notice: t(".success")
  end

  private
    def set_forecast
      @forecast = Current.family.forecasts.find(params[:forecast_id])
    end

    def set_recurring_payment
      @recurring_payment = ForecastRecurringPayment.joins(:forecast).where(forecasts: { family_id: Current.family.id }).find(params[:id])
      @forecast = @recurring_payment.forecast
    end

    def not_found
      redirect_to forecasts_path, alert: t(".not_found")
    end

    def recurring_payment_params
      params.require(:forecast_recurring_payment).permit(:name, :amount, :currency, :frequency, :interval_days, :start_date, :end_date)
    end
end
