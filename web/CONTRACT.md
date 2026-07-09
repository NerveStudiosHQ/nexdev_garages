# nex_garages NUI Contract (rebuilt)

Single source of truth between `core/client/app.lua` and the React app.

## Lua → UI (SendNUIMessage; `{ action, data }`)

| action | data | purpose |
|---|---|---|
| `nex:openGarage` | see GaragePayload below | open main garage panel (personal/job/gang/impound/private all use this) |
| `nex:openSpawner` | `{ garageId, garageLabel, vehicleType, vehicles: SpawnerVehicle[], locale, format }` | job garage "spawner" list |
| `nex:openImpoundLot` | `{ plate, model, name, lots: string[], timeOptions: number[], locale, format }` | police `iv` command modal |
| `nex:openPrivateGarages` | `{ garages: PrivGarage[], players: Player[], locale, format }` | `/privategarages` admin UI |
| `nex:openPlateModal` | `{ plate, locale }` | `/vplate` admin modal |
| `nex:openAuditLog` | `{ entries, plateFilter, actionFilter, actions, locale, format }` | `/garagelog` audit log panel (admin) |
| `nex:openSellOffer` | `{ sellerName, vehicleName, plate, price, timeoutSeconds, locale, format }` | buyer-side confirmation for an incoming vehicle sale |
| `nex:sellOfferEnded` | – | dismiss the sell-offer modal (expired / seller left); other views unaffected |
| `nex:cinematicUpdate` | `{ vehicle: Vehicle, index, total, garageLabel, returnCost, locale, format, ui }` | cinematic garage browser HUD (open + every vehicle switch); overlay only — NUI focus is never taken, input stays in-game |
| `nex:cinematicClose` | – | dismiss the cinematic overlay; other views unaffected |
| `nex:cinematicWipe` | `{ ui? }` | full-screen single-panel wipe, fired on cinematic entry AND exit; screen fully covered at ~450ms, Lua cuts behind it at WIPE_COVER_MS (550) — keep the timings in sync |
| `nex:cinematicActions` | `{ open, items: [{id,label,cost?}], selected }` | actions drawer in the cinematic HUD; Lua owns the input, `selected` is 1-based; `{ open: false }` hides it |
| `nex:cinematicModal` | `{ kind: "rename"\|"transfer"\|"share"\|"sell", vehicle, garageId, transfers, locale, format, ui }` | opens the classic action modal over the cinematic scene (Lua grants NUI focus alongside) |
| `nex:close` | – | force-close UI |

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
| `nex:close` | `{}` | `{}` (releases focus) |
| `nex:takeOut` | `{ plate }` | `{ ok, notice? }` — handles here / return&drive / impound-release fee server-side |
| `nex:track` | `{ plate }` | `{ ok }` sets waypoint blip |
| `nex:goInside` | `{}` | `{ ok }` closes UI + starts interior enter |
| `nex:getTransferOptions` | `{ plate }` | `{ garages: [{id,label,current}], players: [{id,name}] }` — `current` = vehicle already stored at that garage |
| `nex:transferGarage` | `{ plate, toGarageId }` | `{ ok, notice? }` |
| `nex:transferPlayer` | `{ plate, targetId }` | `{ ok, notice? }` |
| `nex:renameVehicle` | `{ plate, nickname }` | `{ ok, name?, nickname?, defaultName?, notice? }` — personal vehicles only; empty nickname clears custom name |
| `nex:spawnJobVehicle` | `{ index, livery?, extras? }` | `{ ok }` |
| `nex:getVehicleSetup` | `{ index }` | `{ liveries: n, extras: number[] }` (client probes model) |
| `nex:impoundConfirm` | `{ plate, lot, reason, retrievable, timeHours, fee }` | `{ ok }` (police `iv` flow) |
| `nex:impoundReturnToOwner` | `{ plate }` | `{ ok }` (police at impound garage view) |
| `nex:privGarage:create` | `{ name, type, owners:[{identifier,name}], coords:{x,y,z,h}|"current", distance }` | `{ ok, garages }` |
| `nex:privGarage:update` | `{ id, ...same }` | `{ ok, garages }` |
| `nex:privGarage:delete` | `{ id }` | `{ ok, garages }` |
| `nex:privGarage:getCoords` | `{}` | `{ x,y,z,h }` current player position |
| `nex:plateConfirm` | `{ plate, newPlate }` | `{ ok, notice? }` |
| `nex:sellVehicle` | `{ plate, targetId, price }` | `{ ok, pending?, notice? }` — `pending` = offer sent, buyer must accept before ownership/money move |
| `nex:sellOfferRespond` | `{ accept: boolean }` | `{ ok, notice? }` — buyer answers the `nex:openSellOffer` popup; accept charges cash or bank |
| `nex:cinematicModalClosed` | `{}` | `{}` — a cinematic action modal closed (done or cancelled); Lua releases focus and refreshes the cinematic |

Escape key: UI listens for `keydown Escape` → posts `nex:close`.

## CEF constraints honored
- No `backdrop-filter`, no `:has()`, no native CSS nesting, no `oklch`, no container queries.
- Tailwind v3 (compiles to rgb()), Vite build target `chrome103`.
- Fonts bundled locally (extracted Inter + JetBrains Mono woff2), no external requests.
