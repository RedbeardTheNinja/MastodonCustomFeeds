# Changelog

## [Unreleased]

### Added
- Initial extraction from personal Mastodon fork
- Sources: `followed_posts`, `remote_tag_timeline`, `remote_public_timeline`
- Filters: `interacted_posts`, `blocked_tags`, `friends_liked`, `followed_accounts`, `home_filters`
- Removal strategies: `on_interaction`, `time_based`
- Overflow strategy: `oldest_first`
- Pull-source ingest worker with configurable cadence
- Settings UI for creating, editing, and deleting custom feeds
- New To Me migration (safe no-op on clean installs)
- StatsD metrics for feed inserts and pull-source activity
