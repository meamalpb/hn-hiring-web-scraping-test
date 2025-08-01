# frozen_string_literal: true

module HnRubyJobs
  # Removes duplicate Job objects based on their +raw_id+ fingerprint.
  # Stateless – instantiate once and call #deduplicate on any array of jobs.
  class Deduplicator
    def deduplicate(jobs)
      seen = {}
      jobs.each_with_object([]) do |job, unique|
        next if seen.key?(job.raw_id)

        seen[job.raw_id] = true
        unique << job
      end
    end
  end
end
