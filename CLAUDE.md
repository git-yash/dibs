# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project overview

`dibs` is an iMessage app (Messages extension) for iOS/iPadOS, written in Swift with UIKit. It is currently the unmodified Xcode template; there are no tests, packages, or third-party dependencies.

## Build

There is one shared scheme, `dibs MessagesExtension` (quote it because of the space). Build for the simulator:

```sh
xcodebuild -project dibs.xcodeproj -scheme "dibs MessagesExtension" \
  -destination 'generic/platform=iOS Simulator' build
```

- Deployment target is iOS 26.1, so a matching Xcode/SDK is needed.
- Run the tests (Swift Testing, in `dibsTests/`):
  ```sh
  xcodebuild test -project dibs.xcodeproj -scheme dibsTests \
    -destination 'platform=iOS Simulator,name=iPhone 17'
  ```
  Run a single suite or test with `-only-testing:dibsTests/AccountModelTests` or `-only-testing:dibsTests/AccountModelTests/newUserIsAskedForAName()`.
- How the tests are wired: the test bundle can't load the extension's module, so `Account/*.swift` files are compiled straight into `dibsTests` through a membership exception in `project.pbxproj`. A new file under `Account/` must be added to that list, or the tests won't see it. Tests run inside `dibsTestHost`, an empty app with the same Keychain Sharing entitlement: without a host, real Keychain calls fail with -34018, and the iMessage-only `dibs` app can't host tests. Model tests swap the Keychain for `InMemorySecureStore` (via the `SecureStore` protocol); sharing one instance between two `AccountModel`s simulates two devices whose iCloud Keychains have synced.
- Running the extension requires the Messages app in a simulator (Xcode launches it when you run the scheme); it cannot be exercised from the command line alone.

## Architecture

- **Two targets:**
  - `dibs` (`com.apple.product-type.application.messages`): an empty container app holding only the app icon. It exists to ship the extension.
  - `dibs MessagesExtension` (`com.apple.product-type.app-extension.messages`): all the code lives here.
- **Entry point:** `dibs MessagesExtension/MessagesViewController.swift`, a subclass of `MSMessagesAppViewController`. No storyboard: `Info.plist` sets `NSExtensionPrincipalClass = $(PRODUCT_MODULE_NAME).MessagesViewController` (module name `dibs_MessagesExtension`).
- **UI is SwiftUI:** the controller is a thin layer that hosts `Views/RootView.swift` in a `UIHostingController` and writes Messages events into `ExtensionModel` (`@Observable`, `@MainActor`). `RootView` switches on `presentationStyle` to `CompactView`, `ExpandedView`, or `TranscriptView` (the live-layout bubble). Views ask for a style change through `model.expand()`/`collapse()`, never by touching the controller.
- **Messages lifecycle:** the controller gets `willBecomeActive`/`didResignActive` for conversation activation, `didReceive` for messages from other instances of the extension, `didStartSending`/`didCancelSending`, and `will/didTransition(to:)` for compact vs. expanded presentation. Shared state between participants travels in `MSMessage` (usually `MSSession` and a URL payload), not on a backend.
- **Accounts (`Account/`):** `AccountModel` (owned by `ExtensionModel`) gates the UI: `RootView` shows `NameEntryView` until an account exists, and the controller auto-expands on first run because compact mode has no keyboard. The 32-byte key lives in iCloud Keychain via `KeychainStore`/`AccountKeyStore`, in the shared access group read from Info.plist key `DibsKeychainAccessGroup` (`$(AppIdentifierPrefix)com.test.dibs.shared`). Both targets' `.entitlements` files must list that group, or Keychain calls fail with -34018. The backend sits behind the `AccountService` protocol; `LocalAccountService` is a Keychain-backed stand-in until the Supabase `register`/`claim` functions exist. Focus text fields only after `ExtensionModel.isPresentationSettled` turns true, because focusing mid-transition can crash.
- **Project file format:** `objectVersion = 77` with `PBXFileSystemSynchronizedRootGroup`. Files added to the `dibs/` or `dibs MessagesExtension/` folders are picked up automatically, so you don't need to edit `project.pbxproj` to add source files.
- **Swift settings:** Swift 5 mode with `SWIFT_APPROACHABLE_CONCURRENCY` and `MEMBER_IMPORT_VISIBILITY` upcoming features enabled. Because of the latter, every file must import the module that defines the members it uses (e.g. `import Messages` in a SwiftUI view that reads `MSMessage.url`), even if another file already imports it. Bundle IDs are placeholders (`com.test.dibs`, `com.test.dibs.MessagesExtension`).


Context for Claude Code. Read this before making changes.

## What we're building

An **iMessage extension** that helps a friend group agree on **when** and **where** to eat, without leaving the group chat. Working name: TBD (candidates: Sup, Forkcast, Bet).

This is still a work in progress, nothing listed below has been implemented yet. Take everything with a grain of salt. 

Core loop:
1. Organizer taps Send in the extension (filters are optional).
2. *(Optional time layer)* Group taps which suggested time slots work → app locks the best slot.
3. App builds a shortlist of places that fit the group (open and reservable at that time, diets, distance, taste history).
4. Everyone votes Yes / Fine / No in the bubble's expanded view.
5. App picks the winner and updates the same bubble in place.
6. Reservation hand-off via deep link; a rating prompt appears at the next session.

## Scope

- **In:** iMessage extension (the only client), Supabase backend, Google Places data.
- **Out for now:** standalone iOS app UI, web app, TikTok/Reels, natural-language input in the UI (the backend accepts it, though), live table availability.
- **Stretch:** Photon bot (natural-language entry point in iMessage).
- **Fallback to consider:** App Clip or web link so friends without the extension can still vote.

## Stack

- **Client:** Swift, Messages framework (`MSMessagesAppViewController`). SwiftUI inside the extension where possible.
  - Bubbles: `MSMessageLiveLayout` (interactive), with an `MSMessageTemplateLayout` static fallback for people without the extension.
  - Use `MSSession` so updates replace the same bubble instead of posting new ones.
  - Compact view = quick Send / chips. Expanded view = filters, voting, time picking, details.
- **Backend:** Supabase. Postgres + PostGIS, Edge Functions (TypeScript/Deno), Realtime, `pg_cron`, anonymous auth.
- **Places data:** Google Places API (New): Text Search, Nearby Search, Place Details, Place Photos.
- **Geo:** H3 (`h3-js`) resolution 7 for trending; PostGIS `ST_DWithin` for exact distance.

## Hard platform constraints (don't design around things that can't work)

- Extension-only apps get **no push notifications and no background work**. All updates happen when someone opens or taps a bubble.
- Apple doesn't publish the live-layout bubble's maximum size. Keep bubbles compact (about a third of the screen, 1 to 3 buttons) and test on devices.
- `localParticipantIdentifier` differs per device, so group identity travels in the message URL (`group_id`, `session_id`).
- **No menu or allergen API exists.** Place Photos returns no menu labels, photo names can't be cached, and attribution is required.
- **No free, official live-reservation API.** Use the Places `reservable` field + hours, then a deep link to OpenTable/Resy with date, time and party size. Don't ship scrapers (terms-of-service risk).
- Follow Google Places terms: cache only `place_id` long-term; show attributions.

## Accounts (no visible sign-in)

- A random 32-byte **account key** is stored in **iCloud Keychain** (`kSecAttrSynchronizable = true`, `kSecAttrAccessibleAfterFirstUnlock`, never `...ThisDeviceOnly`), queried with `kSecAttrSynchronizableAny`.
  - Service: `com.yourteam.<app>.account`. Access group: `TEAMID.com.yourteam.<app>.shared`.
  - Keychain Sharing entitlement on **both** the container app and the extension (error -34018 otherwise).
- Each device also has its **own** Supabase anonymous session. **Never sync Supabase sessions across devices**: refresh tokens are single-use, and reuse revokes the session.
- Edge Functions: `register {display_name, key_hash}`, `claim {account_key}`, `merge`, `delete_account`.
- First launch asks "New here / Used before?". There's a merge-on-mismatch check at launch, and an "Are you Priya?" merge prompt.
- Raise the anonymous sign-in rate limit (the default is 30/hour per IP).

```sql
create table accounts (
  id uuid primary key default gen_random_uuid(),
  display_name text not null,
  key_hash text not null unique,
  created_at timestamptz default now(),
  last_seen timestamptz default now(),
  merged_into uuid references accounts(id)
);
create table account_devices (
  auth_uid uuid primary key references auth.users(id) on delete cascade,
  account_id uuid not null references accounts(id) on delete cascade,
  linked_at timestamptz default now()
);
create function current_account_id() returns uuid
language sql stable security definer as $$
  select account_id from account_devices where auth_uid = auth.uid()
$$;
```

All tables use RLS keyed on `current_account_id()` and group membership.

## Filters

Chips in the UI, natural language optional. Both become one filter object:

`cuisines, exclude_cuisines, price, hunger, when, location, radius_mi, reservations, min_rating, vibe, soft_prefs, raw_text`

Location: When-In-Use permission, requested at Send. Fall back to "Enter a location". Approximate location is fine.

## Time layer

- The organizer suggests 2 to 5 slots (the full week grid is optional, for plans days away). Each person answers Works / If needed / Can't per slot.
- Ranking: most "Works", then fewest "If needed", then the earlier time.
- Time is decided **before** place, and the shortlist is filtered to places open and `reservable` at the locked time.
- Skipped when the organizer already picked a time (Now / Tonight 7:30).

## Winner algorithm (places)

- Yes = 2 points, Fine = 1, No = objection.
- A place is acceptable only if nobody said No (groups of 6+ may allow 1 No). Among acceptable places, most points wins.
- If none is acceptable: a new round with reason chips, max 3 rounds, then least misery.
- Tie-breaks: fairness (whose picks won recently) → more Yes → ranking score → rating → distance → random.
- Proxy votes ("Add a vote for someone") are allowed for people without the extension.

## Dietary fit ("meal fit")

- Per person, per place: **Great** (5+ suitable mains), **OK** (2–4), **Limited** (0–1), **Avoid** (only for Severe allergies), **Unknown** (no menu data).
- Group fit = the worst individual fit. Only **Avoid** is a hard filter.
- **Privacy rule:** everyone sees only positive badges ("✓ Works for everyone"). The affected person sees private notes (`my_notes`) returned only for their account. Never show who has which restriction.
- Table `place_dietary(place_id, restriction, verdict works|unknown|conflict, confidence, evidence jsonb, source, updated_at)`.
- Always show a disclaimer: confirm allergies with the restaurant.

## Trending nearby

- Weighted events: winner 3, good rating 4, Yes 1, saved 1, bad rating or veto −2.
- 3-day half-life decay over 14 days; cap of 6 points per group per place; 8-week baseline.
- `trend = (recent − usual) / sqrt(usual + 1)`; needs 3+ distinct groups in 7 days.
- Query: `gridDisk(latLngToCell(lat, lng, 7), k = ceil(radiusKm / 2.4))` → `.in("h3_r7", cells)` → exact distance check. Cells are stored as text columns. Recompute hourly with `pg_cron`.

## Social and privacy

- "Joe rated this 7/10" appears only within a shared group; it's opt-in to show across groups. Connections come from shared groups, not contacts.
- App Store requirements: privacy nutrition label, in-app account deletion, report/block for user-generated content.
- Treat dietary and allergy data as health data (Washington My Health My Data Act). Minimize, don't sell, allow deletion.

## Known issues

Deferred until the Supabase `claim`/`register` functions exist. Fix all three together.

- **Stale account key is reused after a deletion on another device.** Device B deletes the account, but the Keychain deletion hasn't synced to device A yet. On A, `claim` finds nothing, the user signs up again, and `AccountModel.createAccount` → `AccountKeyStore.loadOrCreate()` reuses the old key for the new account. When B's deletion syncs, it removes that key from A, and the new account is lost on A's next open. This is client logic, so Supabase alone won't fix it. Fix: when the server doesn't recognize the stored key, delete it and generate a fresh one at signup, stored under a new item name so a pending sync deletion can't hit it. Update `retryAfterServerFailureReusesTheSameKey`, and add a two-device test (delete on one device, re-register on the other before sync, then apply the sync deletion and check the new account survives).
- **A running extension doesn't notice a deletion from another device.** `AccountModel.refresh()` returns early once an account is in memory, so a phone stays on "Hi, <name>" until iOS restarts the extension. Fix with the backend: save the account on the device, show it immediately on open, and re-check with the server in the background on every `willBecomeActive`.
- **The server must be the authority for "signed in".** Deleting an account cascades its `account_devices` rows, so `current_account_id()` returns null for the other devices' sessions. The client should treat that (or an unknown key) as signed out and show the name screen, even if the Keychain still has the key.

## Repo conventions

- `ios/`: Xcode project (container app + Messages extension + shared framework).
- `supabase/`: `migrations/`, `functions/`, `seed.sql`.
- `docs/`: product docs and wireframe exports.
- Never commit API keys. Use `.env` / Supabase secrets; the Google key is restricted by bundle ID.
- Write SQL as migrations, never by hand in the dashboard.
- Add tests for the winner algorithm, time ranking and meal-fit logic. They're pure functions; keep them that way.

## Wireframes

The design canvas is "Restaurant Picker Wireframes" (Claude artifact). Screens: Setup, Home, Filters, Filter card, Vote, Winner bubble, Winner detail, Rate, and the time-layer screens T1 to T6.
