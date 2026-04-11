# Mastodon Source Patches

These are the five one-time edits required to integrate `mastodon-custom-feeds` into a
Mastodon installation. They are small and stable — none of them touch business logic,
only navigation wiring and framework registration.

**Tested against:** Mastodon `main` branch as of 2026-04 (targets 4.3.x / 4.4.x).

After applying these patches, run the JS install task and rebuild:

```bash
bin/rails mastodon_custom_feeds:install:javascript
yarn build:production
```

---

## 1. `config/routes/api.rb` — add API route

Inside the `namespace :v1` block, alongside other resource routes:

```diff
     resources :lists, only: [:index, :create, :show, :update, :destroy] do
       resource :accounts, only: [:show, :create, :destroy], module: :lists
     end
+
+    resources :custom_feeds, only: [:index, :create, :show, :update, :destroy]
```

---

## 2. `app/javascript/mastodon/features/navigation_panel/index.tsx` — nav entry

**Step 2a** — add the message descriptor (in the `defineMessages` block with other nav messages):

```diff
   favourites: { id: 'navigation_bar.favourites', defaultMessage: 'Favorites' },
   bookmarks: { id: 'navigation_bar.bookmarks', defaultMessage: 'Bookmarks' },
+  customFeeds: {
+    id: 'navigation_bar.custom_feeds',
+    defaultMessage: 'Custom Feeds',
+  },
   preferences: {
```

**Step 2b** — add the icon import (alongside other icon imports at the top of the file):

```diff
+import TuneActiveIcon from '@/material-icons/400-24px/tune-fill.svg?react';
+import TuneIcon from '@/material-icons/400-24px/tune.svg?react';
```

(Skip this if these icons are already imported in the file.)

**Step 2c** — add the nav link (after `<FollowedTagsPanel />`):

```diff
             <FollowedTagsPanel />
+
+            <ColumnLink
+              transparent
+              to='/custom_feeds'
+              icon='tune'
+              iconComponent={TuneIcon}
+              activeIconComponent={TuneActiveIcon}
+              text={intl.formatMessage(messages.customFeeds)}
+            />
+
             <ColumnLink
               transparent
               to='/favourites'
```

---

## 3. `app/javascript/mastodon/features/ui/util/async-components.js` — async component

```diff
+export function CustomFeedsSettings () {
+  return import('../../custom_feeds_settings');
+}
+
```

Add this alongside other async component exports in the file.

---

## 4. `app/javascript/mastodon/features/ui/index.jsx` — route registration

**Step 4a** — import the async component (in the destructured import from `./util/async-components`):

```diff
   Lists,
   ListEdit,
   ListMembers,
+  CustomFeedsSettings,
   Collections,
```

**Step 4b** — add the route (alongside other settings routes):

```diff
             <WrappedRoute path='/lists' component={Lists} content={children} />
+            <WrappedRoute path='/custom_feeds' component={CustomFeedsSettings} content={children} />
             <WrappedRoute path='/followed_tags' component={FollowedTags} content={children} />
```

---

## 5. `app/javascript/mastodon/reducers/index.ts` — reducer registration

**Step 5a** — add the import (alongside other reducer imports):

```diff
+import { customFeedsReducer } from './custom_feeds';
 import { listsReducer } from './lists';
```

**Step 5b** — register the reducer in `combineReducers`:

```diff
   lists: listsReducer,
+  customFeeds: customFeedsReducer,
   followedTags: followedTagsReducer,
```

---

## Upgrade notes

These five patches are one-time. When upgrading the gem:

1. `bundle update mastodon-custom-feeds`
2. `bin/rails db:migrate`
3. `bin/rails mastodon_custom_feeds:install:javascript`
4. `yarn build:production`

The five source patches above do **not** need to be re-applied unless Mastodon significantly
restructures its navigation system or reducer architecture (rare between minor versions).
