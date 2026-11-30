# Changelog

## [0.1.0] - 2026-11-30

Requires Mastodon 4.7. Tested on v4.7.6 with Ruby 4.0.

### Added
- Initial extraction from personal Mastodon fork
- Sources: `followed_posts`, `remote_tag_timeline`, `remote_public_timeline`
- Filters: `interacted_posts`, `blocked_tags`, `friends_liked`, `followed_accounts`, `home_filters`
- Removal strategies: `on_interaction`, `time_based`
- Overflow strategy: `oldest_first`
- Pull-source ingest worker with configurable cadence
- Settings UI for creating, editing, and deleting custom feeds
- New To Me migration (safe no-op on clean installs)
- Prometheus metrics for feed inserts, pull-source activity, Redis and table sizes, with a
  collector the engine registers on Mastodon's embedded exporter
- Engine-managed API and web routes and Sidekiq schedule (no host route or `sidekiq.yml` edits)
- Settings UI stylesheet shipped with the frontend files
- Extension points: `CustomFeeds::FeedTypes` (with `feed_type` column),
  `CustomFeeds::Interactions` subscribers, extra Prometheus collectors, and a frontend
  registry loaded from the host-owned `extensions.local.ts`
- Specs for the gem's models, workers, pipeline and extension points
