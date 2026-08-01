--[[
  NEX.dev Garages — optional gameplay & admin features
]]

Nex.Config.Features = {
  -- Per-garage slot limit (0 = unlimited). Garages can set maxVehicles in garages.lua.
  capacity = {
    enabled = true,
    defaultMax = 0,
  },

  -- Charge to park a vehicle (0 = free). Per-garage storeFee overrides.
  storeFee = {
    enabled = false,
    defaultFee = 0,
    societyFund = false,
  },

  -- Take-out animation when driving a vehicle out of the garage UI
  takeoutAnimation = {
    enabled = true,
    useFade = false,    -- must be true to enable black screen fade on take-out
    fadeDuration = 500,
  },

  -- Block take-out / transfer when vehicle has outstanding finance (balance > 0)
  finance = {
    blockTakeout = true,
    blockTransfer = true,
  },

  -- Auto-impound vehicles left out too long
  autoImpound = {
    enabled = true,
    hoursOut = 72,
    defaultLot = "Impound A",
    fee = 500,
    retrievable = true,
  },

  -- Odometer + service reminders
  mileage = {
    enabled = true,
    serviceIntervalKm = 500,
    serviceEngineThreshold = 70,
    serviceBodyThreshold = 70,
  },

  -- Pay to repair stored vehicle from garage UI
  repair = {
    enabled = true,
    costPerPercent = 25,
    minCost = 100,
    societyFund = false,
  },

  -- Sell vehicle to another player from garage UI. The buyer chooses how to pay.
  sellVehicle = {
    enabled = true,
    minPrice = 0,
    maxPrice = 5000000,
    sellerReceives = "bank",      -- "cash" | "bank" — where the seller is paid
    buyerPayment = "choice",        -- "choice" = buyer picks cash/bank/split | "auto" = cash then bank
    allowSplitPayment = true,     -- allow cash + bank when neither alone covers the price
    offerTimeoutSeconds = 30,
  },

  -- Share keys: other players can take out your personal vehicle
  sharedAccess = {
    enabled = true,
    maxShares = 5,
  },

  -- Pinned vehicles sort to top of garage list
  pins = {
    enabled = true,
  },

  -- Track left-out vehicle: waypoint + temporary blip
  trackBlip = {
    enabled = true,
    sprite = 225,
    color = 3,
    durationSeconds = 120,
    live = true,            -- follow the vehicle in real time (even while someone drives it)
    liveUpdateSeconds = 1,  -- how often the blip position refreshes
    liveRoute = true,       -- keep a GPS route drawn to the moving blip
  },

  -- Audit log (DB table nexdev_garage_logs)
  audit = {
    enabled = true,
    command = "garagelog",
    maxRows = 100,
  },

  -- Phone / third-party script integration (see exports in core/server/phone.lua)
  phone = {
    enabled = true,
  },
}
