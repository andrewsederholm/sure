module ForecastsHelper
  def forecast_nav_item
    {
      name: t("forecasts.nav"),
      path: forecasts_path,
      icon: "trending-up",
      icon_custom: false,
      active: page_active?(forecasts_path)
    }
  end
end
