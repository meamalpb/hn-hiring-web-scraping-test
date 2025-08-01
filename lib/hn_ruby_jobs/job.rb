# frozen_string_literal: true

module HnRubyJobs
  # Value object representing a single job listing.
  # All fields are optional except +raw_id+ which drives deduplication.
  Job = Struct.new(
    :raw_id,       # String  – unique fingerprint (SHA1 of company+title+month)
    :month,        # String  – "YYYY-MM" – which hiring post this came from
    :title,        # String  – job title / role
    :company,      # String  – hiring company name
    :location,     # String  – location or "Remote" when stated
    :description,  # String  – snippet of the job post
    :apply_link,   # String  – URL to apply / HN comment thread
    keyword_init: true
  ) do
    # Returns a plain Hash suitable for JSON serialisation.
    def to_h
      super.transform_values { |v| v&.strip }
    end

    def to_s
      lines = []
      lines << "  Month       : #{month}" if month
      lines << "  Company     : #{company}"
      lines << "  Title       : #{title}"
      lines << "  Location    : #{location}" if location
      lines << "  Description : #{truncate(description, 120)}" if description
      lines << "  Apply       : #{apply_link}" if apply_link
      lines.join("\n")
    end

    private

    def truncate(text, max)
      return text if text.length <= max

      "#{text[0, max]}…"
    end
  end
end
