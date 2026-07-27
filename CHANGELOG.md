# Changelog

All notable changes to **nexdev_garages** are documented here.
Format follows [Keep a Changelog](https://keepachangelog.com/) and this project
adheres to [Semantic Versioning](https://semver.org/).

> How releases work: bump `version` in `fxmanifest.lua`, add a matching
> `## vX.Y.Z` section at the top of this file, then push to `main`. The release
> workflow tags the version, pulls these notes straight from this file, and posts
> them to Discord.
>
> Use `### Added`, `### Changed`, `### Fixed`, `### Removed` and `### Notes`
> subheadings — those map to the sections of the Discord announcement. Anything
> written outside them still gets posted, it just lands under Notes.

## v1.1.0 — 2026-07-27

### Added
- The interface now scales proportionally to the player's resolution, so every
  panel keeps identical proportions from 720p through 4K and ultrawide.

### Changed
- Rebuilt the whole interface on a layered design system: opaque panels,
  card-based lists, and consistent header/footer chrome across every screen and
  dialog.
- Switched the UI typeface to Google Sans.
- Vehicle details now use a compact spec grid instead of one row per value,
  making the expanded vehicle card roughly a quarter shorter.
- Parking fee and accepted vehicle classes moved from their own strip into the
  garage footer, returning a full row to the vehicle list.
- Rebuilt the garage log's plate filter to match the search field above it, and
  added an inline clear button.
- Restructured internal event and NUI channel names for consistency.

### Fixed
- Changing a plate with the admin command now updates the plate on the vehicle
  itself, not only in the database.

### Removed
- Bundled font files, now that the typeface is loaded at runtime.

### Notes
- Config hook events, the phone callbacks and the runtime garage registration
  events are unchanged, so existing `config/hooks-client.lua` customisations and
  third-party integrations keep working without edits.
- Google Sans provides no Cyrillic or Greek characters. The bundled `en` and
  `es` locales are unaffected; a locale in those scripts would fall back to the
  system typeface.
- The interface loads its typeface from Google's font CDN. Clients without
  outbound access to it fall back to the system typeface.
- Default config changes for new installs: the accent colour is now white, and
  the cinematic garage ships disabled. Existing `config/` files are untouched.

## v1.0.0 — 2026-07-26

### Notes
- Baseline entry. Changes from this version onward are tracked here.
