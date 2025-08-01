# frozen_string_literal: true

require 'minitest/autorun'
require_relative '../lib/hn_ruby_jobs'

module HnRubyJobs
  # ------------------------------------------------------------------ #
  # Job                                                                  #
  # ------------------------------------------------------------------ #
  class JobTest < Minitest::Test
    def setup
      @job = Job.new(
        raw_id: 'abc123',
        company: 'Acme Corp',
        title: 'Senior Ruby Engineer',
        location: 'Remote',
        description: 'Build cool things with Ruby.',
        apply_link: 'https://example.com/apply'
      )
    end

    def test_to_h_returns_hash
      h = @job.to_h
      assert_equal 'Acme Corp', h[:company]
      assert_equal 'Senior Ruby Engineer', h[:title]
    end

    def test_to_s_includes_company_and_title
      s = @job.to_s
      assert_includes s, 'Acme Corp'
      assert_includes s, 'Senior Ruby Engineer'
    end

    def test_to_s_omits_nil_location
      job = Job.new(raw_id: 'x', company: 'Co', title: 'Dev', location: nil)
      refute_includes job.to_s, 'Location'
    end
  end

  # ------------------------------------------------------------------ #
  # Deduplicator                                                         #
  # ------------------------------------------------------------------ #
  class DeduplicatorTest < Minitest::Test
    def make_job(id, company)
      Job.new(raw_id: id, company: company, title: 'Dev')
    end

    def test_removes_duplicates
      jobs = [
        make_job('id1', 'A'),
        make_job('id1', 'A'), # duplicate
        make_job('id2', 'B')
      ]
      result = Deduplicator.new.deduplicate(jobs)
      assert_equal 2, result.size
    end

    def test_preserves_order
      jobs = [make_job('z', 'Z'), make_job('a', 'A')]
      result = Deduplicator.new.deduplicate(jobs)
      assert_equal 'Z', result.first.company
    end

    def test_empty_input
      assert_equal [], Deduplicator.new.deduplicate([])
    end
  end

  # ------------------------------------------------------------------ #
  # Parser                                                               #
  # ------------------------------------------------------------------ #
  class ParserTest < Minitest::Test
    # Minimal synthetic HTML that approximates hnhiring.com structure.
    SAMPLE_HTML = <<~HTML
      <html><body>
        <div class="job">
          <h2>Basecamp</h2>
          <div class="job-title">Ruby on Rails Engineer</div>
          <div class="job-location">Remote</div>
          <p>We are looking for a seasoned Rails developer to join our small team.</p>
          <a href="https://news.ycombinator.com/item?id=12345">Apply on HN</a>
        </div>
        <div class="job">
          <h2>Shopify</h2>
          <div class="job-title">Staff Engineer – Ruby</div>
          <div class="job-location">Ottawa, ON / Remote</div>
          <p>Work on the core platform powering millions of merchants worldwide.</p>
          <a href="https://news.ycombinator.com/item?id=67890">Apply on HN</a>
        </div>
      </body></html>
    HTML

    def setup
      @jobs = Parser.new(SAMPLE_HTML).parse
    end

    def test_parses_two_jobs
      assert_equal 2, @jobs.size
    end

    def test_extracts_company
      assert_equal 'Basecamp', @jobs[0].company
      assert_equal 'Shopify', @jobs[1].company
    end

    def test_extracts_title
      assert_equal 'Ruby on Rails Engineer', @jobs[0].title
    end

    def test_extracts_location
      assert_equal 'Remote', @jobs[0].location
    end

    def test_extracts_apply_link
      assert_includes @jobs[0].apply_link, 'news.ycombinator.com'
    end

    def test_assigns_raw_id
      refute_nil @jobs[0].raw_id
      refute_empty @jobs[0].raw_id
    end

    def test_different_jobs_get_different_ids
      refute_equal @jobs[0].raw_id, @jobs[1].raw_id
    end

    def test_empty_html_returns_empty_array
      jobs = Parser.new('<html><body></body></html>').parse
      assert_equal [], jobs
    end
  end

  # ------------------------------------------------------------------ #
  # Fetcher (network-stubbed)                                            #
  # ------------------------------------------------------------------ #
  class FetcherTest < Minitest::Test
    # A minimal Net::HTTP response stub.
    class StubResponse
      attr_reader :code, :message, :body

      def initialize(code:, body: '', location: nil)
        @code     = code.to_s
        @message  = 'OK'
        @body     = body
        @location = location
      end

      def [](header)
        header == 'Location' ? @location : nil
      end

      def is_a?(klass)
        return true if klass == Net::HTTPSuccess && @code.start_with?('2')
        return true if klass == Net::HTTPRedirection && @code.start_with?('3')

        super
      end
    end

    def make_fetcher(&block)
      fetcher = Fetcher.new(max_retries: 2)
      fetcher.define_singleton_method(:perform_request) { |_uri| block.call }
      fetcher
    end

    def test_returns_body_on_success
      fetcher = Fetcher.new(max_retries: 1)
      fetcher.define_singleton_method(:perform_request) do |_uri|
        StubResponse.new(code: 200, body: '<html>jobs</html>')
      end
      # Patch handle_response to call the block result
      body = fetcher.send(:handle_response, StubResponse.new(code: 200, body: '<html>jobs</html>'), nil)
      assert_equal '<html>jobs</html>', body
    end

    def test_raises_fetch_error_on_server_error
      response = StubResponse.new(code: 500)
      fetcher  = Fetcher.new(max_retries: 1)
      assert_raises(Fetcher::FetchError) do
        fetcher.send(:handle_response, response, nil)
      end
    end
  end
end
