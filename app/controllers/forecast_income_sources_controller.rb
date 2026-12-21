# Forecast (fork feature): planned income streams inside a Forecast sandbox.
# Standalone from the real ledger: nothing here references an Account.
class ForecastIncomeSourcesController < ApplicationController
  include StreamExtensions

  before_action :set_forecast, only: %i[new create]
  before_action :set_income_source, only: %i[edit update destroy]
  rescue_from ActiveRecord::RecordNotFound, with: :not_found

  def new
    @income_source = @forecast.income_sources.new(
      currency: @forecast.currency,
      frequency: "monthly",
      start_date: Date.current.beginning_of_month
    )
  end

  def create
    @income_source = @forecast.income_sources.new(income_source_params)

    if @income_source.save
      frame_redirect_to forecast_path(@forecast), notice: t(".success")
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @income_source.update(income_source_params)
      frame_redirect_to forecast_path(@forecast), notice: t(".success")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @income_source.destroy!
    frame_redirect_to forecast_path(@forecast), notice: t(".success")
  end

  private
    def set_forecast
      @forecast = Current.family.forecasts.find(params[:forecast_id])
    end

    def set_income_source
      @income_source = ForecastIncomeSource.joins(:forecast).where(forecasts: { family_id: Current.family.id }).find(params[:id])
      @forecast = @income_source.forecast
    end

    def not_found
      redirect_to forecasts_path, alert: t(".not_found")
    end

    def income_source_params
      params.require(:forecast_income_source).permit(:name, :amount, :currency, :frequency, :interval_days, :start_date, :end_date)
    end
end
