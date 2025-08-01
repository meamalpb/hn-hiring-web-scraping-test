# frozen_string_literal: true

require 'nokogiri'
require 'digest'

module HnRubyJobs
  # Parses raw HTML from hnhiring.com and returns an Array of Job objects.
  #
  # Actual DOM structure (verified against live site):
  #
  #   <li class="job">
  #     <div class="container">
  #       <div class="user green">
  #         <a href="https://news.ycombinator.com/user?id=...">HN_username</a>
  #         <span class="gray right type-info">2026-04-02</span>
  #       </div>
  #       <div class="body">
  #         COMPANY | Location | Type | ...Roles: [Title1, Title2]   ← plain text node
  #         <p>Description paragraph...</p>
  #         <p>More detail...</p>
  #         <p>Apply here: email or link</p>
  #       </div>
  #     </div>
  #   </li>
  #
  # The header line inside div.body is a raw text node (not wrapped in a tag),
  # pipe-delimited: "COMPANY | Remote (EU) | Full-Time | Roles: [Title, Title]"
  class Parser
    BASE_URL = 'https://hnhiring.com'

    def initialize(html)
      @doc = Nokogiri::HTML(html)
    end

    # Returns an Array<Job> parsed from the document.
    def parse
      job_nodes.map { |node| build_job(node) }.compact
    end

    private

    # ------------------------------------------------------------------ #
    # DOM traversal                                                        #
    # ------------------------------------------------------------------ #

    def job_nodes
      # Primary selector – matches the live site
      nodes = @doc.css('li.job')
      # Fallback: any li with "job" anywhere in its class string
      nodes = @doc.css("li[class*='job']") if nodes.empty?
      # Fallback: div cards
      nodes = @doc.css("div[class*='job']") if nodes.empty?
      nodes
    end

    def build_job(node)
      # The first plain-text child of div.body is the structured header line:
      # "COMPANY | Remote | Full-Time | Equity | Roles: [...]"
      header    = extract_header_line(node)
      segments  = header ? header.split('|').map(&:strip) : []

      company     = extract_company(segments, node)
      title       = extract_title(segments, node)
      location    = extract_location(segments, node)
      description = extract_description(node)
      apply_link  = extract_apply_link(node)

      return nil if company.nil? && title.nil?

      Job.new(
        raw_id: fingerprint(company, title),
        company: company,
        title: title,
        location: location,
        description: description,
        apply_link: apply_link
      )
    end

    # ------------------------------------------------------------------ #
    # Header-line extraction                                               #
    # ------------------------------------------------------------------ #

    # Returns the raw text node at the top of div.body, e.g.:
    # "AREO | Remote (EU) | Full-Time | Equity | Roles: [Eng Manager, Lead Eng]"
    def extract_header_line(node)
      body = node.at_css('div.body') || node.at_css('.body')
      return nil unless body

      # The header is the first direct text node (not inside a <p> or <a>)
      body.children.each do |child|
        next unless child.text?

        text = child.text.strip
        return text unless text.empty?
      end

      # Fallback: first <p> if no bare text node found
      first_p = body.at_css('p')
      first_p&.text&.strip
    end

    # ------------------------------------------------------------------ #
    # Field extractors                                                     #
    # ------------------------------------------------------------------ #

    def extract_company(segments, _node)
      # First pipe segment is always the company name
      val = segments.first
      val&.empty? ? nil : val
    end

    def extract_title(segments, _node)
      # Look for a segment containing "Roles:" first
      roles_segment = segments.find { |s| s.match?(/roles?:/i) }
      if roles_segment
        # "Roles: [Engineering Manager (Ruby), Lead Product Engineer]"
        # Strip the "Roles: [" prefix and "]" suffix, return cleaned string
        roles = roles_segment
                .sub(/\ARoles?:\s*/i, '')
                .gsub(/[\[\]]/, '')
                .strip
        return roles unless roles.empty?
      end

      # Fallback: second segment is often a role or employment type
      segments[1]
    end

    def extract_location(segments, node)
      # Check each pipe segment for location-like content
      location_segment = segments.find do |s|
        s.match?(/remote|onsite|hybrid/i) ||
          s.match?(/\b[A-Z][a-z]+,\s+[A-Z]{2}\b/) || # "Austin, TX"
          s.match?(/\b[A-Z][a-z]+,\s+[A-Z][a-z]+\b/) # "Berlin, Germany"
      end
      return location_segment if location_segment

      # Last resort: scan raw node text
      text = node.text
      match = text.match(/\b(Remote(?:\s*\([^)]+\))?|Onsite|Hybrid|[A-Z][a-z]+,\s*[A-Z][a-z]+)\b/)
      match&.captures&.first
    end

    def extract_description(node)
      body = node.at_css('div.body') || node.at_css('.body')
      return nil unless body

      # Collect all <p> tags – skip the header text node which is bare text
      paras = body.css('p').map { |p| p.text.strip }.reject(&:empty?)
      return nil if paras.empty?

      # Return first two paragraphs joined – enough for a useful snippet
      normalise_whitespace(paras.first(2).join(' '))
    end

    def extract_apply_link(node)
      # Prefer any link that isn't a HN user profile
      body = node.at_css('div.body') || node.at_css('.body')
      body&.css('a[href]')&.each do |a|
        href = a['href'].to_s.strip
        next if href.empty?
        next if href.include?('ycombinator.com/user')
        next if href.start_with?('#')

        return href
      end

      # Fallback: HN item link anywhere in the node
      hn = node.at_css("a[href*='news.ycombinator.com/item']")
      return hn['href'] if hn

      nil
    end

    # ------------------------------------------------------------------ #
    # Helpers                                                              #
    # ------------------------------------------------------------------ #

    def safe_text(node, selector)
      el = node.at_css(selector)
      return nil if el.nil?

      text = el.text.strip
      text.empty? ? nil : text
    end

    def normalise_whitespace(text)
      return nil if text.nil?

      text.gsub(/[[:space:]]+/, ' ').strip
    end

    def fingerprint(*parts)
      Digest::SHA1.hexdigest(parts.map { |p| p.to_s.downcase.strip }.join('|'))
    end
  end
end
