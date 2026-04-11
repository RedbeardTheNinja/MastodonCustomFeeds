# mastodon-custom-feeds

A Rails Engine gem that adds configurable feed pipelines to any Mastodon instance.
Build a "New To Me" inbox, subscribe to hashtags from remote servers, pull from
the local timeline of a trusted community, or layer filters to cut the noise —
all without touching relay servers or writing code.

---

## What you can build

### New To Me feed

Create a feed that shows posts from people you follow that you haven't interacted
with yet. Posts automatically disappear when you favourite, reblog, or reply — keeping
your inbox fresh without any manual curation.

![New To Me feed in the Mastodon web UI](docs/screenshots/new_to_me_feed.png)
![Custom feed settings form — New To Me configuration](docs/screenshots/new_to_me_settings.png)

**Pipeline:** `followed_posts` source → `interacted_posts` filter → `on_interaction` removal

---

### Follow a tag from a remote server

Subscribe to `#rust`, `#photography`, or any hashtag on any Mastodon server without
federating with that entire instance. Posts matching your tags are fetched on a schedule
and inserted into a private feed only you can see.

![Settings form with remote_tag_timeline source configured](docs/screenshots/remote_tag_settings.png)

**Why this beats a relay server:** Relay servers broadcast *everything* from subscribed
instances to your server's public timeline, adding federation overhead and filling your
database with content most users will never see. Custom feeds pull only the posts matching
your rules, on your schedule, into a private Redis feed for a single user. No relay
subscription, no extra federated content in your database.

---

### Pull from a remote public timeline

Follow the local timeline of a smaller, niche server you trust. Great for discovering
communities focused on specific topics without fully federating with them.

![Settings form with remote_public_timeline source configured](docs/screenshots/remote_public_settings.png)

---

### Filter the noise

Layer filters on top of any source:

| Filter | What it does |
|---|---|
| Hide blocked/muted accounts | Mirrors your home feed's block and mute lists |
| Hide already-interacted posts | Skip posts you've already favourited, boosted, or replied to |
| Only posts liked by follows | Surface posts your network has already endorsed |
| Block by tag | Drop posts containing specific hashtags |
| Hide posts from followed accounts | Avoid duplicating content you already see in your home feed |

---

## Requirements

- Mastodon >= 4.3 (tested against 4.3.x and 4.4.x)
- Ruby >= 3.2
- Sidekiq >= 7

---

## Installation

### 1. Add the gem

```ruby
# Gemfile
gem 'mastodon-custom-feeds', github: 'antyppdet/mastodon-custom-feeds', tag: 'v0.1.0'
```

```bash
bundle install
```

### 2. Run migrations

```bash
bin/rails db:migrate
```

This creates the `custom_feed_configs`, `custom_feed_steps`, and `custom_feed_pull_cursors`
tables. It also runs a safe migration that converts any existing list titled "New To Me" into
a custom feed (no-op on clean installs).

### 3. Copy frontend files

```bash
bin/rails mastodon_custom_feeds:install:javascript
```

This copies the React/TypeScript source files into your app's `app/javascript/mastodon/`
directory. Commit the copied files. Re-run this task when upgrading the gem.

### 4. Apply Mastodon source patches

See [MASTODON_PATCHES.md](MASTODON_PATCHES.md) for the exact diffs — five small changes
across two Ruby files and four JavaScript files. These are one-time and survive gem version
upgrades unless Mastodon restructures its navigation system.

### 5. Rebuild the frontend

```bash
yarn build:production
```

---

## Usage

Once installed, a **Custom Feeds** entry appears in the navigation panel. From there you can:

1. **Create a feed** — pick an existing list or create a new one, then configure your pipeline
2. **Add sources** — choose where posts come from (your follows, a remote tag, a remote server)
3. **Add filters** — decide which posts to exclude
4. **Set a removal strategy** — optionally remove posts when you interact with them or after a time limit
5. **Set an overflow strategy** — control what happens when the feed reaches capacity

The feed is accessible at `/lists/:list_id` in the Mastodon web UI, the same as a regular list.

### Scheduled workers

Add these to your `sidekiq.yml` (or equivalent scheduler config) to enable pull sources and
time-based removal:

```yaml
# sidekiq.yml
:scheduler:
  :schedule:
    custom_feeds_pull_sources:
      :cron: '*/5 * * * *'
      :class: CustomFeeds::SchedulePullSourcesWorker

    custom_feeds_time_based_removal:
      :cron: '*/5 * * * *'
      :class: CustomFeeds::TimeBasedRemovalWorker

    custom_feeds_stats:
      :cron: '*/5 * * * *'
      :class: CustomFeeds::StatsCollectorWorker
```

---

## Upgrading

```bash
# Bump the tag in Gemfile, then:
bundle update mastodon-custom-feeds
bin/rails db:migrate
bin/rails mastodon_custom_feeds:install:javascript
yarn build:production
```

---

## License

[AGPL-3.0](https://www.gnu.org/licenses/agpl-3.0.html) — the same license as Mastodon itself.
