/**
 * take_screenshots.mjs
 *
 * Captures screenshots for the mastodon-custom-feeds README.
 *
 * Prerequisites:
 *   1. Dev server running:      bin/dev  (from the Mastodon fork)
 *   2. Sample data seeded:      bin/rails mastodon_custom_feeds:dev:seed
 *
 * Run from the Mastodon fork directory (where Playwright is installed):
 *   node /workspaces/MastodonCustomFeeds/scripts/take_screenshots.mjs
 *
 * Environment variables:
 *   MASTODON_URL      — base URL of the dev server  (default: http://localhost:3000)
 *   MASTODON_EMAIL    — admin account email          (default: admin@localhost)
 *   MASTODON_PASSWORD — admin account password       (default: mastodonadmin)
 *   SCREENSHOTS_DIR   — output directory             (default: docs/screenshots/ in gem root)
 */

import { chromium } from 'playwright';
import { mkdirSync } from 'fs';
import { fileURLToPath } from 'url';
import { dirname, join } from 'path';

const __dirname = dirname(fileURLToPath(import.meta.url));

const BASE     = process.env.MASTODON_URL       ?? 'http://localhost:3000';
const EMAIL    = process.env.MASTODON_EMAIL     ?? 'admin@localhost';
const PASSWORD = process.env.MASTODON_PASSWORD  ?? 'mastodonadmin';
const OUT_DIR  = process.env.SCREENSHOTS_DIR    ?? join(__dirname, '..', 'docs', 'screenshots');

mkdirSync(OUT_DIR, { recursive: true });

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

async function shoot(page, filename) {
  const dest = join(OUT_DIR, filename);
  await page.screenshot({ path: dest, fullPage: false });
  console.log(`  ✓ ${filename}`);
}

async function login(page) {
  await page.goto(`${BASE}/auth/sign_in`, { waitUntil: 'domcontentloaded' });
  await page.fill('#user_email', EMAIL);
  await page.fill('#user_password', PASSWORD);
  await page.click('button[type=submit], input[type=submit]');
  await page.waitForURL(url => !String(url).includes('/auth/sign_in'));
}

/** Navigate to a SPA path and wait for the DOM to be parsed. */
async function goTo(page, path) {
  await page.goto(`${BASE}${path}`, { waitUntil: 'domcontentloaded' });
}

/** Return the href of the list link inside a custom feed card. */
async function listHrefOf(page, cardText) {
  return page
    .locator('.lists__item:has(.custom-feed-card__actions)')
    .filter({ hasText: cardText })
    .locator('a.lists__item__title')
    .getAttribute('href');
}

/** Click the Edit button on a feed card, wait for the inline form to appear. */
async function openEditForm(page, cardText) {
  await page
    .locator('.lists__item:has(.custom-feed-card__actions)')
    .filter({ hasText: cardText })
    .locator('button[aria-label="Edit"]')
    .click();
  await page.waitForSelector('.custom-feed-card--editing');
}

/** Click Cancel in the open inline edit form and wait for it to close. */
async function closeEditForm(page) {
  await page.locator('.custom-feed-card--editing button:has-text("Cancel")').click();
  await page.waitForSelector('.custom-feed-card--editing', { state: 'detached' });
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

async function main() {
  console.log(`Output directory: ${OUT_DIR}`);
  console.log(`Mastodon URL:     ${BASE}\n`);

  const browser = await chromium.launch({ headless: true });
  const context = await browser.newContext({
    viewport: { width: 1280, height: 900 },
  });
  context.setDefaultTimeout(300_000); // 5 minutes — dev container is slow
  const page = await context.newPage();

  try {
    // -------------------------------------------------------------------------
    // Login
    // -------------------------------------------------------------------------
    await login(page);
    console.log('Logged in as', EMAIL);

    // -------------------------------------------------------------------------
    // Custom feeds list  →  custom_feeds_list.png
    // -------------------------------------------------------------------------
    await goTo(page, '/web/custom_feeds');
    await page.waitForSelector(
      '.lists__item:has(.custom-feed-card__actions), .empty-column-indicator'
    );
    await shoot(page, 'custom_feeds_list.png');

    // -------------------------------------------------------------------------
    // Grab the NTM list ID before opening any edit form (link disappears in
    // edit mode).
    // -------------------------------------------------------------------------
    const ntmHref   = await listHrefOf(page, 'New To Me');
    const ntmListId = ntmHref?.match(/\/lists\/(\d+)/)?.[1];

    // -------------------------------------------------------------------------
    // NTM settings form  →  new_to_me_settings.png
    // -------------------------------------------------------------------------
    await openEditForm(page, 'New To Me');
    await shoot(page, 'new_to_me_settings.png');
    await closeEditForm(page);

    // -------------------------------------------------------------------------
    // Remote tag settings form  →  remote_tag_settings.png
    // -------------------------------------------------------------------------
    await openEditForm(page, 'Remote: #mastodon');
    await shoot(page, 'remote_tag_settings.png');
    await closeEditForm(page);

    // -------------------------------------------------------------------------
    // Remote public settings form  →  remote_public_settings.png
    // -------------------------------------------------------------------------
    await openEditForm(page, 'Remote: fosstodon.org');
    await shoot(page, 'remote_public_settings.png');
    await closeEditForm(page);

    // -------------------------------------------------------------------------
    // NTM feed timeline  →  new_to_me_feed.png
    // -------------------------------------------------------------------------
    if (ntmListId) {
      await goTo(page, `/web/lists/${ntmListId}`);
      await page.waitForSelector('.status__wrapper, .empty-column-indicator');
      await shoot(page, 'new_to_me_feed.png');
    } else {
      console.warn('Could not determine NTM list ID — skipping ntm_feed.png');
      console.warn('Make sure bin/rails mastodon_custom_feeds:dev:seed has been run.');
    }

    console.log(`\nAll screenshots saved to: ${OUT_DIR}`);
  } finally {
    await browser.close();
  }
}

main().catch((err) => {
  console.error('\nScreenshot script failed:', err.message);
  process.exit(1);
});
