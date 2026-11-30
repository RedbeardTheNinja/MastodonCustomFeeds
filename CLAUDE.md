# CLAUDE.md

This file provides guidance to Claude Code when working with this repository.

## Overview

`mastodon-custom-feeds` is a Rails Engine gem that adds configurable feed pipelines
to a Mastodon instance. It is developed alongside a Mastodon fork — the two repos
live side-by-side:

```
IdeaProjects/
  mastodon/           ← Mastodon fork (host application)
  MastodonCustomFeeds/ ← this gem
```

The gem is mounted in the fork via:

```ruby
# Gemfile (in mastodon fork)
gem 'mastodon-custom-feeds', path: '../MastodonCustomFeeds', require: 'mastodon_custom_feeds'
```

## Architecture

### Rails Engine (no namespace isolation)

The engine is defined in `lib/mastodon_custom_feeds/engine.rb`. It does **not** call
`isolate_namespace`, so all constants (`CustomFeeds::*`, `Api::V1::CustomFeedsController`,
etc.) load directly into the host application's namespace. There is no `MastodonCustomFeeds::`
prefix on any of the gem's business logic classes.

### Directory structure

```
app/
  controllers/api/v1/    — REST API controller (CustomFeedsController)
  lib/custom_feeds/      — Core business logic (autoloaded by Zeitwerk via app/)
    feed_manager.rb      — Manages Redis feed sorted sets; push/remove/enqueue
    pipeline.rb          — Runs a config's source → filter → overflow steps
    sources/             — Source step implementations
    filters/             — Filter step implementations
    removal_strategies/  — Removal strategy implementations
    overflow_strategies/ — Overflow strategy implementations
    *_concern.rb         — Prepended/included into host app classes by the engine
  models/                — ActiveRecord models (CustomFeedConfig, CustomFeedStep, etc.)
  policies/              — Pundit policy (CustomFeedConfigPolicy)
  serializers/           — ActiveModelSerializers (REST::CustomFeedConfigSerializer)
  workers/custom_feeds/  — Sidekiq workers

db/migrate/              — Gem-managed migrations (loaded into host app by engine initializer)

lib/
  mastodon_custom_feeds.rb          — Gem entry point; required by Bundler
  mastodon_custom_feeds/engine.rb   — Rails::Engine definition
  custom_feeds/registerable.rb      — Registry mixin for step classes (in lib/, not app/lib/,
                                       so it is required eagerly before Zeitwerk starts)
  tasks/mastodon_custom_feeds/
    dev.rake      — Seed task for development screenshots
    install.rake  — Copies frontend JS files into the host app
```

### app/lib/ vs lib/

- `app/lib/` — Zeitwerk autoloaded. Use for classes that should be reloaded in development.
- `lib/` — Required eagerly at boot. Use for code that must be available before autoloading
  starts (e.g., `Registerable`, the engine class itself).

### Step registry pattern

Source, filter, removal, and overflow classes inherit from a `Base` class that includes
`CustomFeeds::Registerable` (in `lib/`). Each concrete class calls `register!` at the
bottom of its file. The engine's `config.to_prepare` block calls `register!` on every
step class, so registrations survive Rails reloads in development.

### Engine hooks

`config.to_prepare` in `engine.rb` prepends/includes concerns into host app classes:
- `FeedInsertWorker.prepend(CustomFeeds::FeedInsertConcern)` — intercepts home/list feed
  inserts and routes posts to custom feed pipelines
- `Favourite.include(CustomFeeds::FavouriteConcern)` — triggers removal strategies on
  favourite
- `Status.include(CustomFeeds::StatusConcern)` — triggers removal strategies on reblog/reply
- `Api::V1::Timelines::ListController.prepend(CustomFeeds::ListControllerConcern)` —
  serves the custom feed timeline when a list has a custom feed config

## Testing

Tests live in the **host application** (`mastodon/spec/`), not in this gem. Run them from
the mastodon fork:

```bash
bin/rspec spec/models/custom_feed_config_spec.rb   # example
bin/flatware rspec spec/                            # full suite
```

There is no standalone test suite in this repo.

## Key conventions

- Ruby 3.4.x (follows the host application's `.ruby-version`)
- No namespace isolation — use `CustomFeeds::` prefix for all gem classes
- Use `::ClassName` when referencing host-app constants from inside `CustomFeeds::*` modules
  to avoid accidental resolution to a `CustomFeeds::ClassName` that doesn't exist
- Migrations use `if_not_exists: true` on `create_table` and `add_index` to be idempotent
  for installs where the tables already exist from a previous manual setup
- The gem's Sidekiq workers are in `app/workers/custom_feeds/` and load via Zeitwerk; they
  must be registered with the correct class name in `sidekiq.yml` of the host app
