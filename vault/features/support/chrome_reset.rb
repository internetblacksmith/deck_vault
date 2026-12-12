# frozen_string_literal: true

# Capybara 3.40.0 resets a Chrome session with the CDP call
# Storage.clearDataForOrigin(origin: "*"). Chrome 158 rejects the wildcard
# ("* is not a valid URL"), which fails every @javascript scenario after its
# last step. Fall back to clearing cookies browser-wide and local storage for
# the origin the scenario was on.
module ChromeResetWithoutWildcardOrigin
  def reset!
    origin = current_origin
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError => e
    raise unless e.message.include?("is not a valid URL")

    execute_cdp("Network.clearBrowserCookies")
    execute_cdp("Storage.clearDataForOrigin", origin: origin, storageTypes: "local_storage") if origin
  end

  private

  def current_origin
    return unless @browser

    uri = URI.parse(@browser.current_url)
    "#{uri.scheme}://#{uri.host}:#{uri.port}" if uri.is_a?(URI::HTTP)
  rescue URI::InvalidURIError
    nil
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetWithoutWildcardOrigin)
