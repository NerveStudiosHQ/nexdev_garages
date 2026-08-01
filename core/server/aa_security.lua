--
-- NEX.dev Garages — server security helpers
-- Pending takeout/spawn ledgers, proximity, entity plate lookups, sell locks.
--

Nex.Security = Nex.Security or {}

local pendingTakeouts = {} -- src -> { plate, garageId, charged, model, expiresAt, token }
local pendingSpawns = {}   -- src -> { modelHash, garageId, expiresAt, kind }
local sellPlateLocks = {}  -- plate -> true
local interiorSessions = {} -- src -> garageId (player is in the walk-in showroom IPL)
local takeoutToken = 0

local DEFAULT_PROXIMITY_GRACE = 8.0
local TAKEOUT_TIMEOUT_SECONDS = 60
local SPAWN_TIMEOUT_SECONDS = 45

---@param coords any
---@return vector3|nil
local function toVec3(coords)
  if not coords then return nil end
  if type(coords) == "vector3" or type(coords) == "vector4" then
    return vector3(coords.x, coords.y, coords.z)
  end
  if type(coords) == "table" then
    local x = coords.x or coords[1]
    local y = coords.y or coords[2]
    local z = coords.z or coords[3]
    if x and y and z then return vector3(x + 0.0, y + 0.0, z + 0.0) end
  end
  return nil
end

---@param src integer
---@return vector3|nil
function Nex.Security.GetPlayerCoords(src)
  local ped = GetPlayerPed(src)
  if not ped or ped == 0 then return nil end
  return GetEntityCoords(ped)
end

---@param src integer
---@param garage table|nil
---@param grace? number
---@param garageId? string
---@return boolean
function Nex.Security.IsPlayerNearGarage(src, garage, grace, garageId)
  if not garage then return false end

  -- Walk-in interior teleports the player to the IPL — not the lot coords
  if garageId and interiorSessions[src] == garageId then
    return true
  end

  local playerCoords = Nex.Security.GetPlayerCoords(src)
  local garageCoords = toVec3(garage.coords) or toVec3(garage.spawn)
  if not playerCoords or not garageCoords then return false end

  local distance = tonumber(garage.distance) or 15.0
  grace = tonumber(grace) or DEFAULT_PROXIMITY_GRACE
  return #(playerCoords - garageCoords) <= (distance + grace)
end

---@param src integer
---@param garageId string
function Nex.Security.BeginInteriorSession(src, garageId)
  if not garageId or garageId == "" then return end
  interiorSessions[src] = garageId
end

---@param src integer
function Nex.Security.EndInteriorSession(src)
  interiorSessions[src] = nil
end

---@param src integer
---@param plate string
---@param maxDist? number
---@return integer|nil vehicle
function Nex.Security.FindNearbyVehicleByPlate(src, plate, maxDist)
  plate = trimPlate(plate or "")
  if plate == "" then return nil end

  local playerCoords = Nex.Security.GetPlayerCoords(src)
  if not playerCoords then return nil end

  maxDist = tonumber(maxDist) or 10.0
  local closest, closestDist

  for _, vehicle in ipairs(GetAllVehicles()) do
    if DoesEntityExist(vehicle) then
      local vehPlate = GetVehicleNumberPlateText(vehicle)
      if vehPlate and trimPlate(vehPlate) == plate then
        local dist = #(GetEntityCoords(vehicle) - playerCoords)
        if dist <= maxDist and (not closestDist or dist < closestDist) then
          closest = vehicle
          closestDist = dist
        end
      end
    end
  end

  return closest
end

---@param model any
---@return number
local function modelHash(model)
  if type(model) == "number" then return model end
  return joaat(tostring(model or ""))
end

--
-- Takeout ledger (blocks client-trusted refund amounts)
--

---@param src integer
---@param data { plate: string, garageId: string, charged: number, model: any }
function Nex.Security.BeginTakeout(src, data)
  takeoutToken = takeoutToken + 1
  local token = takeoutToken
  local entry = {
    token = token,
    plate = trimPlate(data.plate),
    garageId = data.garageId,
    charged = math.max(0, math.floor(tonumber(data.charged) or 0)),
    model = data.model,
    modelHash = modelHash(data.model),
    expiresAt = os.time() + TAKEOUT_TIMEOUT_SECONDS,
  }
  pendingTakeouts[src] = entry

  Nex.Security.AuthorizeSpawn(src, {
    model = data.model,
    garageId = data.garageId,
    kind = "takeout",
  })

  SetTimeout(TAKEOUT_TIMEOUT_SECONDS * 1000, function()
    local current = pendingTakeouts[src]
    if not current or current.token ~= token then return end
    pendingTakeouts[src] = nil
    Nex.Security.ClearSpawnAuth(src)

    -- Spawn never completed: put the vehicle back and refund the exact fee
    local row = Nex.DB.GetVehicleByPlate(current.plate)
    if row and not Nex.DB.IsVehicleStored(row) then
      Nex.DB.SetInGarage(current.plate)
      if current.charged > 0 then
        Nex.Bridge.Server.PlayerAddMoney(src, current.charged, "bank")
      end
    end
  end)
end

---@param src integer
---@param plate string
---@return table|nil
function Nex.Security.ConsumeTakeoutFailure(src, plate)
  plate = trimPlate(plate or "")
  local entry = pendingTakeouts[src]
  if not entry or entry.plate ~= plate then return nil end
  if os.time() > entry.expiresAt then
    pendingTakeouts[src] = nil
    return nil
  end
  pendingTakeouts[src] = nil
  Nex.Security.ClearSpawnAuth(src)
  return entry
end

---@param src integer
---@param plate? string
function Nex.Security.CompleteTakeout(src, plate)
  local entry = pendingTakeouts[src]
  if not entry then return end
  if plate and entry.plate ~= trimPlate(plate) then return end
  pendingTakeouts[src] = nil
end

--
-- Spawn authorizations (gates CreateVehicleServerSetter)
--

---@param src integer
---@param data { model: any, garageId: string, kind?: string }
function Nex.Security.AuthorizeSpawn(src, data)
  pendingSpawns[src] = {
    modelHash = modelHash(data.model),
    garageId = data.garageId,
    kind = data.kind or "takeout",
    expiresAt = os.time() + SPAWN_TIMEOUT_SECONDS,
  }
end

---@param src integer
function Nex.Security.ClearSpawnAuth(src)
  pendingSpawns[src] = nil
end

---@param src integer
---@param model any
---@param point any
---@return boolean ok
function Nex.Security.ConsumeSpawnAuth(src, model, point)
  local auth = pendingSpawns[src]
  if not auth then return false end
  if os.time() > auth.expiresAt then
    pendingSpawns[src] = nil
    return false
  end

  if modelHash(model) ~= auth.modelHash then return false end

  local garage = GetGarage(auth.garageId)
  if not garage then return false end

  local spawnCoords = toVec3(garage.spawn) or toVec3(garage.coords)
  local pointCoords = toVec3(point)
  if not spawnCoords or not pointCoords then return false end

  -- Spawn markers can be a short distance from the interaction point
  if #(spawnCoords - pointCoords) > 40.0 then return false end

  -- Consume spawn auth only — takeout ledger clears on success/failure separately
  pendingSpawns[src] = nil
  return true
end

--
-- Sell mutex
--

---@param plate string
---@return boolean locked
function Nex.Security.LockSellPlate(plate)
  plate = trimPlate(plate)
  if plate == "" or sellPlateLocks[plate] then return false end
  sellPlateLocks[plate] = true
  return true
end

---@param plate string
function Nex.Security.UnlockSellPlate(plate)
  sellPlateLocks[trimPlate(plate)] = nil
end

AddEventHandler("playerDropped", function()
  local src = source
  pendingTakeouts[src] = nil
  pendingSpawns[src] = nil
  interiorSessions[src] = nil
end)
