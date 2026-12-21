# Chrome 158 rejects the wildcard origin "*" passed to Storage.clearDataForOrigin,
# which causes Capybara's ChromeDriver#reset! to raise:
#   Selenium::WebDriver::Error::InvalidArgumentError: invalid argument: * is not a valid URL
#
# This is a known Capybara bug (teamcapybara/capybara#2865, fixed in PR #2867).
# The fix is to patch ChromeDriver#reset! to not pass "*" as the origin.
#
# See: https://github.com/teamcapybara/capybara/pull/2867

module CapybaraChrome158Reset
  def reset!
    # Use instance variable directly so we avoid starting the browser just to reset the session
    return unless @browser

    switch_to_window(window_handles.first)
    window_handles.slice(1..).each { |win| close_window(win) }
    return super if chromedriver_version < 73

    # Chrome 158 rejects the wildcard origin "*" passed to Storage.clearDataForOrigin.
    # Instead of passing "*", clear cookies via CDP and clear storage via JS on the current page.
    # This follows the approach in teamcapybara/capybara#2867.

    # Capture the current URL before navigating away
    url = current_url

    # Clear cookies via CDP
    execute_cdp("Network.clearBrowserCookies")

    # Clear storage on the current page if it's not about:blank
    unless url.nil? || url.start_with?("about:")
      begin
        @browser.execute_script("window.localStorage.clear(); window.sessionStorage.clear();")
      rescue StandardError
        # Storage may not be available on some pages
      end
    end

    timer = Capybara::Helpers.timer(expire_in: 10)
    begin
      @browser.navigate.to("about:blank")
      wait_for_empty_page(timer)
    rescue *unhandled_alert_errors
      accept_unhandled_reset_alert
      retry
    end
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(CapybaraChrome158Reset)
