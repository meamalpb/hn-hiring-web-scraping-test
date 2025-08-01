# frozen_string_literal: true

require 'date'
require 'digest'
require_relative 'fetcher'
require_relative 'parser'
require_relative 'deduplicator'

module HnRubyJobs
  # Top-level orchestrator: fetches one or more monthly pages, parses,
  # stamps each job with its source month, then deduplicates globally.
  #
  # Default behaviour (no args): scrapes the current month AND the
  # previous month — e.g. in April 2026 it fetches April + March.
  #
  #   jobs = HnRubyJobs::Scraper.new.scrape
  #
  # Custom months:
  #   jobs = HnRubyJobs::Scraper.new(months: ["2026-04", "2026-03"]).scrape
  #
  class Scraper
    BASE_URL = 'https://hnhiring.com/technologies/ruby'

    def initialize(months: default_months, fetcher: Fetcher.new, deduplicator: Deduplicator.new)
      @months       = Array(months)
      @fetcher      = fetcher
      @deduplicator = deduplicator
    end

    # Returns a deduplicated Array<Job> sorted by month descending.
    def scrape
      all_jobs = @months.flat_map { |month| scrape_month(month) }
      unique   = @deduplicator.deduplicate(all_jobs)
      warn "[Scraper] Total: #{all_jobs.size} listings across #{@months.size} month(s), #{unique.size} unique."
      unique.sort_by { |j| j.month.to_s }.reverse
    end

    private

    # Returns [current_month_string, previous_month_string], e.g. ["2026-04", "2026-03"]
    def default_months
      today = Date.today
      current  = today.strftime('%Y-%m')
      previous = (today << 1).strftime('%Y-%m') # << 1 subtracts one month
      [current, previous]
    end

    # Builds the correct URL for a given "YYYY-MM" string.
    # The current month lives at the bare URL; past months use ?month=YYYY-MM.
    def url_for_month(month)
      current_month = Date.today.strftime('%Y-%m')
      if month == current_month
        BASE_URL
      else
        "#{BASE_URL}?month=#{month}"
      end
    end

    # Fetches and parses a single month page; stamps every job with the month.
    def scrape_month(month)
      url  = url_for_month(month)
      warn "[Scraper] Fetching #{month} → #{url}"
      html = @fetcher.get(url)
      jobs = Parser.new(html).parse

      # Stamp each job with its source month and re-fingerprint so the same
      # company posting in two different months is kept as two separate records.
      jobs.each do |job|
        job.month  = month
        job.raw_id = Digest::SHA1.hexdigest("#{job.raw_id}|#{month}")
      end

      warn "[Scraper] #{month}: #{jobs.size} listing(s) found."
      jobs
    rescue Fetcher::FetchError => e
      warn "[Scraper] Network error for #{month}: #{e.message}"
      []
    rescue StandardError => e
      warn "[Scraper] Unexpected error for #{month}: #{e.message}"
      []
    end
  end
end
