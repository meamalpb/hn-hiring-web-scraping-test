# frozen_string_literal: true

require_relative 'hn_ruby_jobs/job'
require_relative 'hn_ruby_jobs/fetcher'
require_relative 'hn_ruby_jobs/parser'
require_relative 'hn_ruby_jobs/deduplicator'
require_relative 'hn_ruby_jobs/scraper'

module HnRubyJobs
  VERSION = '1.0.0'
end
