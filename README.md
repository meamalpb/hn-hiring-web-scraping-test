# HN Ruby Jobs Scraper

A small, well-structured Ruby scraper that pulls Ruby job listings from [hnhiring.com](https://hnhiring.com/technologies/ruby) — a clean interface over Hacker News' monthly "Who is Hiring?" threads.

By default it fetches the **current month and the previous month**, deduplicates across both, and outputs either formatted console text or JSON.

---

## Features

- Scrapes Ruby job listings from hnhiring.com
- Multi-month support — fetch any combination of months in one run
- Automatic deduplication via SHA1 fingerprinting
- HTTP retry with exponential backoff (1s → 2s → 4s)
- Transparent redirect following
- Graceful degradation — network or parse failures never crash the process
- Two output modes: pretty console or JSON

---

## Requirements

- Ruby >= 3.0
- [Nokogiri](https://nokogiri.org/) gem

```bash
gem install nokogiri
```

---

## Project Structure

```
hn_ruby_jobs/
├── Gemfile
├── README.md
├── bin/
│   └── scrape                  # CLI entry point
├── lib/
│   ├── hn_ruby_jobs.rb         # Top-level require
│   └── hn_ruby_jobs/
│       ├── job.rb              # Job value object (Struct)
│       ├── fetcher.rb          # HTTP GET with retry + redirect following
│       ├── parser.rb           # Nokogiri HTML → Array<Job>
│       ├── deduplicator.rb     # SHA1-fingerprint deduplication
│       └── scraper.rb          # Orchestrator — the only public interface
└── test/
    └── test_all.rb             # Minitest suite (stdlib only, no extra gems)
```

---

## Usage

### Console output (default)

Fetches current month + previous month and prints a readable summary:

```bash
ruby bin/scrape
```

```
============================================================
 HN Ruby Jobs – 23 listing(s)
============================================================

── 2026-04 ────────────────────────────────────────────────

[1]
  Month       : 2026-04
  Company     : Basecamp
  Title       : Ruby on Rails Engineer
  Location    : Remote
  Description : We are looking for an experienced Rails engineer to join our…
  Apply       : https://news.ycombinator.com/item?id=12345

── 2026-03 ────────────────────────────────────────────────

[14]
  Month       : 2026-03
  Company     : Shopify
  Title       : Staff Engineer – Ruby
  Location    : Ottawa, ON / Remote
  Description : Work on the core platform powering millions of merchants…
  Apply       : https://news.ycombinator.com/item?id=67890
...
============================================================
```

### JSON output

```bash
ruby bin/scrape --json
```

```json
[
  {
    "raw_id": "3b4c1f...",
    "month": "2026-04",
    "company": "Basecamp",
    "title": "Ruby on Rails Engineer",
    "location": "Remote",
    "description": "We are looking for an experienced Rails engineer…",
    "apply_link": "https://news.ycombinator.com/item?id=12345"
  }
]
```

### Specify months explicitly

Pass a comma-separated list of `YYYY-MM` values:

```bash
# Single month
ruby bin/scrape --months 2026-03

# Multiple months
ruby bin/scrape --months 2026-04,2026-03,2026-02

# Combine with JSON output
ruby bin/scrape --months 2026-03 --json > march_jobs.json
```

---

## Running Tests

The test suite uses Ruby's built-in Minitest — no extra gems needed:

```bash
ruby test/test_all.rb
```

Tests cover the `Job` value object, `Deduplicator`, `Parser` (with synthetic HTML), and `Fetcher` response handling.

---

## Architecture

Each class has a single responsibility:

| Class | Responsibility |
|---|---|
| `Fetcher` | Makes HTTP GET requests. Retries on failure, follows redirects. |
| `Parser` | Takes raw HTML, returns `Array<Job>`. Knows nothing about HTTP. |
| `Deduplicator` | Filters duplicate jobs by `raw_id`. Stateless. |
| `Scraper` | Orchestrates the above. The only class callers interact with. |
| `Job` | Immutable value object. Holds all fields for one listing. |

Dependencies only flow inward — `Scraper` depends on `Fetcher`, `Parser`, and `Deduplicator`, but none of those know about each other. All dependencies are injected via the constructor, making them easy to stub in tests.

---

## Data Fields

Each job exposes the following fields:

| Field | Description |
|---|---|
| `month` | Source month in `YYYY-MM` format |
| `company` | Hiring company name |
| `title` | Job title / roles listed |
| `location` | Location string, e.g. `Remote`, `Remote (EU)`, `NYC` |
| `description` | First 1–2 paragraphs of the job post |
| `apply_link` | Direct application URL or company website |
| `raw_id` | SHA1 fingerprint — used internally for deduplication |