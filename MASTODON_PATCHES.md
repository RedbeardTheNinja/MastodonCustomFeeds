# Mastodon Source Patches

Everything the gem can do from outside Mastodon, it does. The engine adds its
API and web routes, merges its jobs into the Sidekiq schedule, registers its
Prometheus collector and loads its own migrations. The settings UI ships its
own stylesheet.

That leaves these one-time edits to Mastodon source, all of them frontend wiring
or a single generic streaming event. Anchors below match Mastodon **v5.0.0**. For Mastodon 4.7, use gem v0.1.0 and the
`MASTODON_PATCHES.md` in that tag.

| # | File | Change |
|---|---|---|
| 1 | `Gemfile` | add the gem |
| 2 | `app/javascript/mastodon/features/navigation_panel/index.tsx` | nav entry |
| 3 | `app/javascript/mastodon/features/ui/util/async-components.ts` | async component |
| 4 | `app/javascript/mastodon/features/ui/index.jsx` | route |
| 5 | `app/javascript/mastodon/reducers/index.ts` | reducer |
| 6 | `app/javascript/mastodon/actions/streaming.js` | `feeds.remove` event |

After applying them, copy the frontend files in and rebuild:

```bash
bin/rails mastodon_custom_feeds:install:javascript
yarn build:production
```

---

## 1. `Gemfile`

```ruby
gem 'mastodon-custom-feeds', github: 'RedbeardTheNinja/MastodonCustomFeeds', branch: 'main',
                             require: 'mastodon_custom_feeds'
```

`main` supports Mastodon 5.0; `tag: 'v0.1.0'` is the Mastodon 4.7 release.

## 2. `navigation_panel/index.tsx` — nav entry

Mastodon 5.0 shows lists as a "Custom Feeds" section in the navigation panel. The
settings link goes inside that section, after "Create Feed", labelled "Feed Settings"
so it does not repeat the section title.

Icon, in the `@phosphor-icons/react` import:

```diff
   MagnifyingGlassIcon,
+  SlidersHorizontalIcon,
   UserPlusIcon,
 } from '@phosphor-icons/react';
```

Link, after the "Create Feed" link in the `custom-feeds` `ListSection`:

```diff
               <NavigationLink key='new' to='/lists/new' icon={PlusIcon}>
                 <FormattedMessage
                   id='tabs_bar.create_custom_feed'
                   defaultMessage='Create Feed'
                 />
               </NavigationLink>
+              <NavigationLink
+                key='settings'
+                to='/custom_feeds'
+                icon={SlidersHorizontalIcon}
+              >
+                <FormattedMessage
+                  id='navigation_bar.custom_feeds'
+                  defaultMessage='Feed Settings'
+                />
+              </NavigationLink>
```

The mobile slide-out menu reuses this panel. The collapsed desktop sidebar
(`collapsed.tsx`) has its own feeds menu and does not get the link.

## 3. `ui/util/async-components.ts` — async component

```diff
+export function CustomFeedsSettings() {
+  return import('../../custom_feeds_settings');
+}
```

## 4. `ui/index.jsx` — route

Add `CustomFeedsSettings` to the import from `./util/async-components`, then:

```diff
             <WrappedRoute path='/lists' component={Lists} content={children} />
+            <WrappedRoute path='/custom_feeds' component={CustomFeedsSettings} content={children} />
```

## 5. `reducers/index.ts` — reducer

```diff
+import { customFeedsReducer } from './custom_feeds';
 ...
   lists: listsReducer,
+  customFeeds: customFeedsReducer,
```

## 6. `actions/streaming.js` — remove a status from one timeline

When a removal strategy fires, the gem publishes `feeds.remove` on the list's
streaming channel. Mastodon's `delete` event removes a status from *every*
timeline, so a separate event is needed to drop it from just this one:

```diff
+import { timelineDeleteStatus } from './timelines_typed';
 ...
         case 'delete':
           dispatch(deleteFromTimelines(data.payload));
           break;
+        case 'feeds.remove':
+          // @ts-expect-error
+          dispatch(timelineDeleteStatus({ statusId: data.payload, timelineKey: timelineId }));
+          break;
```

This is the most generally useful of the six and the best candidate for upstreaming.

---

## Extending the gem from your app

Without editing gem files:

- **Backend feed types:** subclass `CustomFeeds::FeedTypes::Base` (`key`,
  `extra_phases`, `deliver`, `cleanup`) and call `register!` in a `to_prepare` block.
- **Interaction listeners:** `CustomFeeds::Interactions.subscribe(:name) { |type, status_id, account_id| ... }`.
- **Prometheus:** `MastodonCustomFeeds::Engine.prometheus_collectors << MyCollector.new`.
- **Frontend:** register feed types, step option editors and header buttons in
  `features/custom_feeds_settings/extensions.local.ts`. The install task creates
  it once and never overwrites it. See `extensions.ts` for the API.

## Upgrading the gem

1. `bundle update mastodon-custom-feeds`
2. `bin/rails db:migrate`
3. `bin/rails mastodon_custom_feeds:install:javascript`
4. `yarn build:production`

The source edits above are one-time. They need revisiting only if Mastodon
restructures the files they touch.
