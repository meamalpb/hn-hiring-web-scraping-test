# HN Ruby Jobs Scraper

Scrapes Ruby job listings from [hnhiring.com/technologies/ruby](https://hnhiring.com/technologies/ruby).

## Project structure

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
│       ├── fetcher.rb          # HTTP GET with retry + redirect
│       ├── parser.rb           # Nokogiri HTML → Array<Job>
│       ├── deduplicator.rb     # SHA1-fingerprint dedup
│       └── scraper.rb          # Orchestrator
└── test/
    └── test_all.rb             # Minitest suite (no external deps)
```

## Setup

```bash
gem install nokogiri
```

## Usage

```bash
# Pretty console output
ruby bin/scrape

# JSON to stdout
ruby bin/scrape --json

# Pipe JSON to a file
ruby bin/scrape --json > jobs.json
```

## Run tests

```bash
ruby test/test_all.rb
```

## Example output (console)

```
============================================================
 HN Ruby Jobs – 12 listing(s) found
============================================================

[1]
  Company     : Basecamp
  Title       : Ruby on Rails Engineer
  Location    : Remote
  Description : We are looking for an experienced Rails engineer to help us…
  Apply       : https://news.ycombinator.com/item?id=12345

[2]
  Company     : Shopify
  Title       : Staff Engineer – Ruby
  Location    : Ottawa, ON / Remote
  Description : Work on the core platform powering millions of merchants…
  Apply       : https://news.ycombinator.com/item?id=67890
...
============================================================
```

## Example output (JSON)

```json
[
  {
    "raw_id": "3b4c1f...",
    "title": "Ruby on Rails Engineer",
    "company": "Basecamp",
    "location": "Remote",
    "description": "We are looking for an experienced Rails engineer…",
    "apply_link": "https://news.ycombinator.com/item?id=12345"
  }
]
```
