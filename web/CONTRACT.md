# nexdev_garages NUI Contract (rebuilt)

Single source of truth between `core/client/app.lua` and the React app.

## Lua → UI (SendNUIMessage; `{ action, data }`)

| action | data | purpose |
|---|---|---|
| `nexdev_garages:nui:open-garage` | see GaragePayload below | open main garage panel (personal/job/gang/impound/private all use this) |
| `nexdev_garages:nui:open-spawner` | `{ garageId, garageLabel, vehicleType, vehicles: SpawnerVehicle[], locale, format }` | job garage "spawner" list |
| `nexdev_garages:nui:open-impound-lot` | `{ plate, model, name, lots: string[], timeOptions: number[], locale, format }` | police `iv` command modal |
| `nexdev_garages:nui:open-private-garages` | `{ garages: PrivGarage[], players: Player[], locale, format }` | `/privategarages` admin UI |
| `nexdev_garages:nui:open-plate-modal` | `{ plate, locale }` | `/vplate` admin modal |
| `nexdev_garages:nui:open-sell-offer` | `{ sellerName, vehicleName, plate, price, timeoutSeconds, locale, format }` | buyer-side confirmation for an incoming vehicle sale |
| `nexdev_garages:nui:sell-offer-ended` | – | dismiss the sell-offer modal (expired / seller left); other views unaffected |
| `nexdev_garages:nui:cinematic-update` | `{ vehicle: Vehicle, index, total, garageLabel, returnCost, locale, format, ui }` | cinematic garage browser HUD (open + every vehicle switch); overlay only — NUI focus is never taken, input stays in-game |
| `nexdev_garages:nui:cinematic-close` | – | dismiss the cinematic overlay; other views unaffected |
| `nexdev_garages:nui:cinematic-wipe` | `{ ui? }` | full-screen single-panel wipe, fired on cinematic entry AND exit; screen fully covered at ~450ms, Lua cuts behind it at WIPE_COVER_MS (550) — keep the timings in sync |
| `nexdev_garages:nui:cinematic-actions` | `{ open, items: [{id,label,cost?}], selected }` | actions drawer in the cinematic HUD; Lua owns the input, `selected` is 1-based; `{ open: false }` hides it |
| `nexdev_garages:nui:cinematic-modal` | `{ kind: "rename"\|"transfer"\|"share"\|"sell", vehicle, garageId, transfers, locale, format, ui }` | opens the classic action modal over the cinematic scene (Lua grants NUI focus alongside) |
| `nexdev_garages:nui:close` | – | force-close UI |

### GaragePayload
```
{
  garageId: string,
  garageLabel: string,
  garageType: "personal" | "job" | "gang" | "impound" | "private",
  vehicleType: "car" | "air" | "sea",
  canGoInside: boolean,
  isImpoundWhitelisted: boolean,   // police view at impound: extra actions
  vehicles: Vehicle[],
  transfers: { betweenGarages: boolean, betweenPlayers: boolean, cost: number },
  returnCost: number,
  locale: table of Locale strings,
  format: { locale: "en-US", currency: "USD" }
}
```

### Vehicle
```
{
  plate, name, model,            // name = nickname or label
  defaultName, nickname?, canRename: boolean,
  fuel: 0-100, engine: 0-100, body: 0-100,   // engine/body scaled from 0-1000 by client
  state: "here" | "elsewhere" | "out" | "impounded",
  location: string,              // garage label or impound name
  impound: false | { by, reason, fee, retrievable, availableAt (unix ms | 0), canRelease },
  canTransfer: boolean,
  image: string | false          // remote URL from VehicleImageLinks / VehicleImages (false -> monogram placeholder)
}
```

### SpawnerVehicle
`{ index, model, name, plate|false, minJobGrade, locked: boolean, livery, extras, hasSetupMenu: boolean, image: string|false }`

## UI → Lua (RegisterNUICallback; POST json, respond json)

| callback | body | response |
|---|---|---|
| `nexdev_garages:nui:close` | `{}` | `{}` (releases focus) |
| `nexdev_garages:nui:take-out` | `{ plate }` | `{ ok, notice? }` — handles here / return&drive / impound-release fee server-side |
| `nexdev_garages:nui:track` | `{ plate }` | `{ ok }` sets waypoint blip |
| `nexdev_garages:nui:go-inside` | `{}` | `{ ok }` closes UI + starts interior enter |
| `nexdev_garages:nui:get-transfer-options` | `{ plate }` | `{ garages: [{id,label,current}], players: [{id,name}] }` — `current` = vehicle already stored at that garage |
| `nexdev_garages:nui:transfer-garage` | `{ plate, toGarageId }` | `{ ok, notice? }` |
| `nexdev_garages:nui:transfer-player` | `{ plate, targetId }` | `{ ok, notice? }` |
| `nexdev_garages:nui:rename-vehicle` | `{ plate, nickname }` | `{ ok, name?, nickname?, defaultName?, notice? }` — personal vehicles only; empty nickname clears custom name |
| `nexdev_garages:nui:spawn-job-vehicle` | `{ index, livery?, extras? }` | `{ ok }` |
| `nexdev_garages:nui:get-vehicle-setup` | `{ index }` | `{ liveries: n, extras: number[] }` (client probes model) |
| `nexdev_garages:nui:impound-confirm` | `{ plate, lot, reason, retrievable, timeHours, fee }` | `{ ok }` (police `iv` flow) |
| `nexdev_garages:nui:impound-return-to-owner` | `{ plate }` | `{ ok }` (police at impound garage view) |
| `nexdev_garages:nui:priv-garage-create` | `{ name, type, owners:[{identifier,name}], coords:{x,y,z,h}|"current", distance }` | `{ ok, garages }` |
| `nexdev_garages:nui:priv-garage-update` | `{ id, ...same }` | `{ ok, garages }` |
| `nexdev_garages:nui:priv-garage-delete` | `{ id }` | `{ ok, garages }` |
| `nexdev_garages:nui:priv-garage-get-coords` | `{}` | `{ x,y,z,h }` current player position |
| `nexdev_garages:nui:plate-confirm` | `{ plate, newPlate }` | `{ ok, notice? }` |
| `nexdev_garages:nui:sell-vehicle` | `{ plate, targetId, price }` | `{ ok, pending?, notice? }` — `pending` = offer sent, buyer must accept before ownership/money move |
| `nexdev_garages:nui:sell-offer-respond` | `{ accept: boolean }` | `{ ok, notice? }` — buyer answers the `nexdev_garages:nui:open-sell-offer` popup; accept charges cash or bank |
| `nexdev_garages:nui:cinematic-modal-closed` | `{}` | `{}` — a cinematic action modal closed (done or cancelled); Lua releases focus and refreshes the cinematic |

Escape key: UI listens for `keydown Escape` → posts `nexdev_garages:nui:close`.

## CEF constraints honored
- No `backdrop-filter`, no `:has()`, no native CSS nesting, no `oklch`, no container queries.
- Tailwind v3 (compiles to rgb()), Vite build target `chrome103`.
- Fonts bundled locally (extracted Inter + JetBrains Mono woff2), no external requests.
