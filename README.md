# nex_garages

A multi-framework garage & impound system for FiveM with a modern React +
Tailwind UI. Personal, job, gang, impound and private garages for cars, boats
and aircraft — with an in-game admin editor so you rarely have to touch a
config file.

---

## Frameworks

Works on **ESX**, **QBCore**, and **Qbox** out of the box. Auto-detects the
running framework — no flag to flip.

## Dependencies

- [`ox_lib`](https://github.com/overextended/ox_lib)
- [`oxmysql`](https://github.com/overextended/oxmysql)
- OneSync enabled

## Installation

1. Download the resource from your [Cfx.re Portal](https://portal.cfx.re/assets/granted-assets)
   granted assets and drop the `nex_garages` folder into your `resources/` directory.
2. Add `ensure nex_garages` to your `server.cfg`.
3. Make sure `ox_lib` and `oxmysql` start **before** `nex_garages`.
4. Restart the server.

The SQL schema installs itself on first start (`AutoRunSQL = true` in
`config/main.lua`). Prefer running it by hand? Set it to `false` and import
the files from `install/` for your framework instead.

## Features

- **Garage types** — personal, job (with rank locks), gang, impound and
  player-owned private garages, each supporting cars, boats or aircraft
- **In-game admin editor** — `/garagesadmin` creates, edits, hides and
  teleports to garages live, including JSON import/export between servers
- **Impound** — police command with selectable lots, reasons, fees, hold
  timers and an owner-retrievable toggle, plus optional automatic impound of
  abandoned vehicles
- **Vehicle actions** — transfer between garages or to other players, share
  access, sell to players, rename, pin favourites, track left-out vehicles,
  and repair at the garage for a configurable fee
- **Persistence** — fuel, engine, body, mods, mileage and optional per-panel
  deformation survive storage and retrieval
- **Economy** — store fees, retrieval costs, capacity limits and
  society-fund payments for job garages
- **Interiors** — walkable underground garage interiors ("go inside")
- **Cinematic garage mode (beta)** — optional in-world browser that replaces
  the list menu: preview your stored vehicles behind a cinematic camera,
  cycle with the arrow keys, and drive straight out
- **Extras** — job vehicle spawner with livery/extra setup, vehicle class
  restrictions per garage, audit log, Discord webhooks, nickname word filter,
  phone app integration, vehicle thumbnails via CDN

## Configuration

Everything you'll want to change lives in `config/` — split per domain and
fully editable (not escrowed), as is the whole `bridge/` folder.

| File | What it controls |
|---|---|
| `config/main.lua` | Locale, currency/date format, framework selector, UI accent color, cinematic mode, SQL auto-install, debug |
| `config/public-garages.lua` | Public garage locations |
| `config/job-garages.lua` | Job garage locations & spawner fleets |
| `config/gang-garages.lua` | Gang garage locations |
| `config/impound-locations.lua` | Impound lot locations |
| `config/interior.lua` | Walk-in showroom interior |
| `config/garage-defaults.lua` | Shared blip & marker defaults for the location files |
| `config/custom-garages.lua` | Behaviour of the in-game garage editor |
| `config/private-garages.lua` | Player-owned private garages + `/privategarages` command |
| `config/impound.lua` | Impound command, lots, fees, timers, auto-impound |
| `config/features.lua` | Capacity, store fees, repair, mileage, sharing, selling, pins, finance, audit, phone |
| `config/vehicles.lua` | Spawning behaviour, damage persistence, retrieval fees, transfers |
| `config/vehicle-images.lua` | Thumbnail image sources (CDN / Fivemanage) |
| `config/integrations.lua` | Fuel / keys / notify / banking / gangs / textUI / target / radial |
| `config/controls.lua` | Key binds & interaction prompts |
| `config/commands.lua` | Staff & admin command names |
| `config/word-filter.lua` | Blocked words for nicknames, impound reasons, etc. |
| `config/hooks-client.lua` / `config/hooks-server.lua` | Custom event hooks to veto or react to actions |
| `locales/*.json` | Translations (English & Spanish included — add your own) |

## Optional integrations (auto-detected)

| Type | Supported scripts |
|---|---|
| Fuel | `ox_fuel`, `LegacyFuel`, `ps-fuel`, `lj-fuel`, `cdn-fuel`, `okokGasStation`, `hyon_gas_station`, `nd_fuel`, `myFuel`, `ti_fuel`, `Renewed-Fuel`, `rcore_fuel` |
| Vehicle keys | `qb-vehiclekeys`, `qs-vehiclekeys`, `wasabi_carlock`, `MrNewbVehicleKeys`, `mk_vehiclekeys`, `cd_garage`, `okokGarage`, `t1ger_keys`, `Renewed`, `tgiann-hotwire`, jaksam's `vehicles_keys` |
| Notifications | `ox_lib`, `okokNotify`, `ps-ui`, framework default |
| Banking / society | `qb-banking`, `qb-management`, `esx_addonaccount`, `Renewed-Banking`, `okokBanking`, `fd_banking` |
| Gangs | `qb-gangs`, `rcore_gangs`, framework default |
| TextUI | `ox_lib`, `qb-DrawText`, `okokTextUI`, `ps-ui` |
| Interaction | Distance prompts (default), `ox_target` / `qb-target` peds, or `ox_lib` radial menu |

## Commands

Command names are configurable in `config/commands.lua` / `config/impound.lua`
/ `config/private-garages.lua`. Defaults:

| Command | Who | What |
|---|---|---|
| `/impound` | Police jobs | Impound the nearest vehicle (lot, reason, fee, timer) |
| `/garagesadmin` | Admins | In-game garage editor |
| `/privategarages` | Admins / configured jobs | Create & manage private garages |
| `/aplate` | Admins | Change a vehicle's plate |
| `/returnvehicle` | Admins | Force a vehicle back into its garage |
| `/dbdv` | Admins | Delete the closest vehicle from the database |
| `/setjobvehicle` / `/deletejobvehicle` | Admins | Convert the current vehicle to/from a job vehicle |
| `/addgangvehicle` / `/deletegangvehicle` | Admins | Convert the current vehicle to/from a gang vehicle |

## Discord webhooks

Webhook logging is configured through `server.cfg` convars — no file editing
needed. Add the categories you want and restart:

```cfg
set nex_garages_webhook_store_takeout   "https://discord.com/api/webhooks/..."
set nex_garages_webhook_player_transfer "https://discord.com/api/webhooks/..."
set nex_garages_webhook_garage_transfer "https://discord.com/api/webhooks/..."
set nex_garages_webhook_impound         "https://discord.com/api/webhooks/..."
set nex_garages_webhook_private_garages "https://discord.com/api/webhooks/..."
set nex_garages_webhook_custom_garages  "https://discord.com/api/webhooks/..."
```

| Convar | Logs |
|---|---|
| `nex_garages_webhook_store_takeout` | Vehicles stored and taken out |
| `nex_garages_webhook_player_transfer` | Vehicles transferred / sold to other players |
| `nex_garages_webhook_garage_transfer` | Vehicles moved between garages |
| `nex_garages_webhook_impound` | Impounds, releases and returns to owner |
| `nex_garages_webhook_private_garages` | Private garage management |
| `nex_garages_webhook_custom_garages` | In-game garage editor changes |

Leave a convar unset to disable that category. Use `set` (not `setr`) so the
URLs never reach clients.

## Support

Open a ticket on our Discord. Include your server artifact version, your
framework, the resource version (from `fxmanifest.lua`), and a screenshot or
console output of the issue.
