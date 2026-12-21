# Forecast (fork feature): plain dated amounts inside a Forecast sandbox —
# "Paris trip, June 2027, -2400". Standalone from the real ledger: nothing
# here references an Account.
class ForecastEntriesController < ApplicationController
  include StreamExtensions

  before_action :set_forecast, only: %i[new create]
  before_action :set_entry, only: %i[edit update destroy]
  rescue_from ActiveRecord::RecordNotFound, with: :not_found

  def new
    @entry = @forecast.entries.new(currency: @forecast.currency, date: Date.current)
  end

  def create
    @entry = @forecast.entries.new(entry_params)

    if @entry.save
      frame_redirect_to forecast_path(@forecast), notice: t(".success")
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @entry.update(entry_params)
      frame_redirect_to forecast_path(@forecast), notice: t(".success")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @entry.destroy!
    frame_redirect_to forecast_path(@forecast), notice: t(".success")
  end

  private
    def set_forecast
      @forecast = Current.family.forecasts.find(params[:forecast_id])
    end

    def set_entry
      @entry = ForecastEntry.joins(:forecast).where(forecasts: { family_id: Current.family.id }).find(params[:id])
      @forecast = @entry.forecast
    end

    def not_found
      redirect_to forecasts_path, alert: t(".not_found")
    end

    def entry_params
      params.require(:forecast_entry).permit(:name, :amount, :currency, :date, :note)
    end
end
