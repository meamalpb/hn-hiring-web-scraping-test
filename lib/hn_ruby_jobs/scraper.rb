# frozen_string_literal: true

require_relative "fetcher"
require_relative "parser"
require_relative "deduplicator"

module HnRubyJobs
  # Top-level orchestrator: fetches, parses, deduplicates.
  # This is the only class callers need to interact with directly.
  #
  #   jobs = HnRubyJobs::Scraper.new.scrape
  #
  class Scraper
    TARGET_URL = "https://hnhiring.com/technologies/ruby"

    def initialize(url: TARGET_URL, fetcher: Fetcher.new, deduplicator: Deduplicator.new)
      @url           = url
      @fetcher       = fetcher
      @deduplicator  = deduplicator
    end

    # Returns a deduplicated Array<Job>.
    # Returns an empty array and prints a warning on unrecoverable errors.
    def scrape
      html  = @fetcher.get(@url)
      jobs  = Parser.new(html).parse
      unique = @deduplicator.deduplicate(jobs)
      warn "[Scraper] Fetched #{jobs.size} listings, #{unique.size} unique."
      unique
    rescue Fetcher::FetchError => e
      warn "[Scraper] Network error: #{e.message}"
      []
    rescue StandardError => e
      warn "[Scraper] Unexpected error: #{e.message}"
      []
    end
  end
end
