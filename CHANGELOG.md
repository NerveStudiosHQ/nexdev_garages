# Changelog

All notable changes to **nex_garages** are documented here. The top entry is
what gets published to the GitHub release and the Discord announcement, so keep it
curated. Format follows [Keep a Changelog](https://keepachangelog.com/) and this
project adheres to [Semantic Versioning](https://semver.org/).

> How releases work: bump `version` in `fxmanifest.lua`, add a matching
> `## vX.Y.Z` section at the top of this file, then push to `main`. The release
> workflow tags the version, pulls these notes via `detect-version-bump.mjs`
> (`curatedNotes()`), and posts them to Discord. With no matching section it falls
> back to auto-generated notes parsed from commit messages.

## v1.0.1

### Added
- Cinematic garage browser (beta) — browse stored vehicles in-world with camera
  transitions, an actions drawer, screen effects and an accent-edged wipe
- Vehicle selling upgrades: buyer-consent purchase offers, nearby-player gating,
  and paying with bank or cash
- ox_target / radial menu interaction support and configurable TextUI prompts
- Follow tracked vehicles live with a moving blip
- Config-driven UI accent color
- Discord webhook URLs can now be set via server.cfg convars
- Storing a vehicle now plays the walk-out animation before the vehicle is
  parked (screen fade is opt-in via `config/store-animation.lua`), including
  when the store presentation is disabled
- Vehicle mods are now read in full for garage previews and persistence

### Changed
- Config split into per-domain files: `features.lua`, `park-vehicle.lua`,
  `store-animation.lua`, `vehicle-mods.lua` and `custom-garages.lua`
- Reorganized the impound information section in the UI
- UI polish: dropdown placeholders, Cancel buttons and contained car thumbnails

### Fixed
- Shared vehicles can be parked again
- Quieter SQL setup on resource start

## v1.0.0

Initial release.
Multi-framework garage & impound system (ESX / QBCore / Qbox) with a React + Tailwind UI.

- Personal, job, gang and impound garages plus player-owned private garages
- In-game admin editor (`/garagesadmin`) — create, edit, hide and teleport to
  garages without touching the config, with JSON import/export
- Police impound flow with lots, fees, hold timers and owner-retrievable toggle
- Vehicle transfers (garage-to-garage and player-to-player), sharing, selling,
  renaming and pinned favourites
- Persistent vehicle state: fuel, engine, body, mods, mileage and optional
  per-panel deformation
- Garage repair service, store fees, capacity limits and society-fund payments
- Job spawner garages with livery/extra setup and rank locks
- Walk-in garage interiors, vehicle tracking, audit logs, Discord webhooks
- Auto-detects framework and common fuel / keys / notify / banking / target
  resources; SQL schema installs itself on first start

_Curated, per-version notes are tracked here from this release onward — add a new
`## vX.Y.Z` section above this one on each version bump._
