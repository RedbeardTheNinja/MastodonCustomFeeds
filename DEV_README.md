# Development Guide

This guide covers setting up the gem for local development, running the test suite,
and regenerating the README screenshots.

## Prerequisites

- The [Mastodon fork](https://github.com/RedbeardTheNinja/mastodon) checked out alongside this
  repo (both under the same parent directory)
- Ruby 3.4.x — install via `rvm` or `rbenv`
- Node 24.x — install via `nvm` or `fnm`
- Yarn v4 (`corepack enable && corepack prepare yarn@stable --activate`)
- Docker Desktop (for the dev container) **or** a native PostgreSQL + Redis setup

## Dev container setup (recommended)

The Mastodon fork ships a Dev Container configuration. This is the easiest way to get
a working environment:

1. Open the `mastodon` fork in VS Code
2. **Ctrl+Shift+P** → "Dev Containers: Reopen in Container"
3. Wait for the container to build and `bin/setup` to run

The container mounts this gem at `/workspaces/MastodonCustomFeeds` via a volume in
`.devcontainer/compose.yaml`. The fork's Gemfile points at GitHub, so production installs
the pushed revision:

```ruby
gem 'mastodon-custom-feeds', github: 'RedbeardTheNinja/MastodonCustomFeeds', branch: 'main',
                             require: 'mastodon_custom_feeds'
```

In the dev container, a Bundler local override loads this checkout instead (run once; it's
stored in the fork's gitignored `.bundle/config`):

```bash
cd /workspaces/mastodon
git config --global --add safe.directory /workspaces/MastodonCustomFeeds
bundle config set --local local.mastodon-custom-feeds /workspaces/MastodonCustomFeeds
bundle install
```

`bundle install` records this checkout's HEAD in `Gemfile.lock`, so push gem commits before
deploying a fork commit that depends on them.

## Running the dev server

From inside the dev container (or native mastodon directory):

```bash
cd /workspaces/mastodon
bin/dev
```

This starts four processes:
- **web** (port 3000) — Rails/Puma
- **sidekiq** — Background jobs
- **stream** (port 4000) — Node.js streaming server
- **vite** — Frontend dev server with HMR

Default credentials: `admin@localhost` / `mastodonadmin`

## Seeding test data

The gem provides a seed task that creates three example custom feeds for the admin account:

```bash
cd /workspaces/mastodon
bin/rake dev:seed_custom_feeds
```

This creates:
1. **New To Me** — followed posts filtered by interaction history, with on-interaction removal
2. **Remote: #mastodon** — pull source fetching the `#mastodon` tag from fosstodon.org every 15 min
3. **Remote: fosstodon.org** — pull source fetching fosstodon.org's local timeline every 30 min
4. **Algorithm Test** — algorithmic feed seeded with test signals (fork-only)

The task is idempotent — safe to run multiple times.

To seed only the gem's three standard feeds (without the fork's algo feed):

```bash
bin/rake mastodon_custom_feeds:dev:seed
```

## Taking screenshots

Screenshots are used in the README. They require the dev server to be running and test
data to be seeded first.

### Install JS dependencies (one-time)

```bash
cd /workspaces/MastodonCustomFeeds
yarn install
yarn playwright install chromium
npx playwright install-deps chromium
```

### Generate screenshots

```bash
cd /workspaces/MastodonCustomFeeds
yarn screenshots
```

Screenshots are saved to `docs/screenshots/`. The script captures:

| File | What it shows |
|---|---|
| `custom_feeds_list.png` | The Custom Feeds management page |
| `new_to_me_settings.png` | New To Me feed settings form |
| `remote_tag_settings.png` | Remote tag timeline settings form |
| `remote_public_settings.png` | Remote public timeline settings form |
| `new_to_me_feed.png` | New To Me feed timeline with seeded posts |

### Environment variables

| Variable | Default | Description |
|---|---|---|
| `MASTODON_URL` | `http://localhost:3000` | Base URL of the dev server |
| `MASTODON_EMAIL` | `admin@localhost` | Login email |
| `MASTODON_PASSWORD` | `mastodonadmin` | Login password |
| `SCREENSHOTS_DIR` | `docs/screenshots/` | Output directory |

## Running tests

Specs live in this repo's `spec/` and run against the Mastodon checkout's `rails_helper`:

```bash
cd /workspaces/mastodon
bin/rspec /workspaces/MastodonCustomFeeds/spec
```

## Gem structure

```
app/
  controllers/api/v1/custom_feeds_controller.rb
  lib/custom_feeds/         — Business logic (autoloaded)
    feed_manager.rb         — Redis feed management
    pipeline.rb             — Source → filter → overflow pipeline runner
    sources/                — FollowedPosts, RemoteTagTimeline, RemotePublicTimeline
    filters/                — InteractedPosts, BlockedTags, FriendsLiked, etc.
    removal_strategies/     — OnInteraction, TimeBased
    overflow_strategies/    — OldestFirst
    *_concern.rb            — Hooks into host app classes
  models/                   — CustomFeedConfig, CustomFeedStep, CustomFeedPullCursor
  policies/                 — Pundit: CustomFeedConfigPolicy
  serializers/              — REST::CustomFeedConfigSerializer
  workers/custom_feeds/     — Sidekiq workers

db/migrate/                 — Database migrations

lib/
  mastodon_custom_feeds.rb              — Gem entry point
  mastodon_custom_feeds/engine.rb       — Rails::Engine
  custom_feeds/registerable.rb          — Step registry mixin
  tasks/mastodon_custom_feeds/
    dev.rake                            — Development seed task
    install.rake                        — Frontend asset installer

scripts/
  take_screenshots.mjs                  — Playwright screenshot script
```

## Installing frontend files

The gem ships React/TypeScript components that must be copied into the host app:

```bash
cd /workspaces/mastodon
bin/rails mastodon_custom_feeds:install:javascript
yarn build:production
```

Re-run `install:javascript` after upgrading the gem version.
