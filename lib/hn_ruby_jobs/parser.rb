# frozen_string_literal: true

require "nokogiri"
require "digest"

module HnRubyJobs
  # Parses raw HTML from hnhiring.com and returns an Array of Job objects.
  #
  # hnhiring.com renders job listings as <div> cards. The selectors below
  # target the markup at the time of writing; if the site changes its DOM
  # the safe_text / safe_attr helpers return nil rather than raising.
  class Parser
    BASE_URL = "https://hnhiring.com"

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

    # Try multiple selector strategies so the scraper degrades gracefully
    # if the site tweaks its markup.
    def job_nodes
      # Primary: article or section cards with a data-* job attribute
      nodes = @doc.css("div[class*='job']")
      nodes = @doc.css("li[class*='job']")  if nodes.empty?
      nodes = @doc.css("article")           if nodes.empty?
      # Last-resort: every <div> that contains an <a> with "item?" (HN link)
      if nodes.empty?
        nodes = @doc.css("div").select do |div|
          div.at_css("a[href*='news.ycombinator.com/item']")
        end
      end

      nodes
    end

    def build_job(node)
      company     = extract_company(node)
      title       = extract_title(node)
      location    = extract_location(node)
      description = extract_description(node)
      apply_link  = extract_apply_link(node)

      # Skip nodes that yielded nothing useful
      return nil if company.nil? && title.nil?

      Job.new(
        raw_id:      fingerprint(company, title),
        company:     company,
        title:       title,
        location:    location,
        description: description,
        apply_link:  apply_link
      )
    end

    # ------------------------------------------------------------------ #
    # Field extractors – each returns nil when the data is absent          #
    # ------------------------------------------------------------------ #

    def extract_company(node)
      # hnhiring typically wraps the company name in a heading or strong tag
      safe_text(node, "h2") ||
        safe_text(node, "h3") ||
        safe_text(node, "strong") ||
        safe_text(node, "[class*='company']") ||
        safe_text(node, "[class*='name']")
    end

    def extract_title(node)
      safe_text(node, "[class*='title']") ||
        safe_text(node, "[class*='role']") ||
        safe_text(node, "[class*='position']") ||
        safe_text(node, "h4") ||
        safe_text(node, "em")
    end

    def extract_location(node)
      candidate = safe_text(node, "[class*='location']") ||
                  safe_text(node, "[class*='remote']") ||
                  safe_text(node, "[class*='geo']")

      return candidate if candidate

      # Fall back: look for "Remote" / city patterns inside the description text
      text = node.text
      match = text.match(/\b(Remote|Onsite|Hybrid|[A-Z][a-z]+,\s+[A-Z]{2})\b/)
      match&.captures&.first
    end

    def extract_description(node)
      # Prefer a dedicated description/snippet element; fall back to full text.
      raw = safe_text(node, "[class*='description']") ||
            safe_text(node, "[class*='snippet']") ||
            safe_text(node, "p")

      raw ||= node.text.strip.squeeze(" ")
      normalise_whitespace(raw)
    end

    def extract_apply_link(node)
      # HN item links are canonical – prefer them
      hn_link = node.at_css("a[href*='news.ycombinator.com/item']")
      return hn_link["href"] if hn_link

      # Otherwise grab the first non-empty <a href>
      node.css("a[href]").each do |a|
        href = a["href"].to_s.strip
        next if href.empty? || href.start_with?("#")

        return href.start_with?("http") ? href : "#{BASE_URL}#{href}"
      end

      nil
    end

    # ------------------------------------------------------------------ #
    # Helpers                                                              #
    # ------------------------------------------------------------------ #

    # Returns trimmed text for the first matching CSS selector, or nil.
    def safe_text(node, selector)
      el = node.at_css(selector)
      return nil if el.nil?

      text = el.text.strip
      text.empty? ? nil : text
    end

    # Returns an attribute value safely, or nil.
    def safe_attr(node, selector, attr)
      el = node.at_css(selector)
      return nil if el.nil?

      val = el[attr].to_s.strip
      val.empty? ? nil : val
    end

    def normalise_whitespace(text)
      return nil if text.nil?

      text.gsub(/[[:space:]]+/, " ").strip
    end

    # SHA1-based fingerprint used for deduplication.
    def fingerprint(*parts)
      Digest::SHA1.hexdigest(parts.map { |p| p.to_s.downcase.strip }.join("|"))
    end
  end
end
