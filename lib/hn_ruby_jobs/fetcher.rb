# frozen_string_literal: true

require 'net/http'
require 'uri'

module HnRubyJobs
  # Responsible solely for making HTTP GET requests.
  # Implements a simple exponential-backoff retry strategy.
  class Fetcher
    DEFAULT_MAX_RETRIES  = 3
    DEFAULT_OPEN_TIMEOUT = 10  # seconds
    DEFAULT_READ_TIMEOUT = 20  # seconds

    # Raised when all retry attempts are exhausted.
    class FetchError < StandardError; end

    def initialize(max_retries: DEFAULT_MAX_RETRIES,
                   open_timeout: DEFAULT_OPEN_TIMEOUT,
                   read_timeout: DEFAULT_READ_TIMEOUT)
      @max_retries  = max_retries
      @open_timeout = open_timeout
      @read_timeout = read_timeout
    end

    # Fetches +url+ and returns the response body as a String.
    # Follows up to one redirect automatically.
    # Raises FetchError after all retries are exhausted.
    def get(url)
      uri      = URI.parse(url)
      attempts = 0

      begin
        attempts += 1
        response = perform_request(uri)
        handle_response(response, uri)
      rescue FetchError
        raise
      rescue StandardError => e
        raise FetchError, "Failed after #{attempts} attempt(s): #{e.message}" if attempts >= @max_retries

        wait = 2**(attempts - 1) # 1s, 2s, 4s …
        warn "[Fetcher] Error on attempt #{attempts}: #{e.message}. Retrying in #{wait}s…"
        sleep(wait)
        retry
      end
    end

    private

    def perform_request(uri)
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == 'https',
                                          open_timeout: @open_timeout,
                                          read_timeout: @read_timeout) do |http|
        request = Net::HTTP::Get.new(uri)
        request['User-Agent'] = 'HnRubyJobsScraper/1.0 (+https://github.com/example)'
        request['Accept']     = 'text/html,application/xhtml+xml'
        http.request(request)
      end
    end

    # Handles redirect (301/302) transparently; raises on HTTP errors.
    def handle_response(response, _original_uri)
      case response
      when Net::HTTPSuccess
        response.body
      when Net::HTTPRedirection
        new_url = response['Location']
        raise FetchError, 'Redirect loop or missing Location header' unless new_url

        warn "[Fetcher] Redirected to #{new_url}"
        get(new_url) # follow once
      else
        raise FetchError, "HTTP #{response.code} #{response.message}"
      end
    end
  end
end
