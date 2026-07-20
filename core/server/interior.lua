--
-- NEX Garages — interior routing buckets: each player browses the showroom alone.
--

local INTERIOR_BUCKET_BASE = 20000
local playersInside = {} -- src -> previous bucket

---@param garage table
---@param identifier string
---@param jobName string
---@param gangName string
---@param grade number
---@return table[]
local function getInteriorVehicleRows(garage, identifier, jobName, gangName, grade)
  local rows = {}

  if garage.garageType == "job" then
    rows = Nex.DB.GetJobVehicles(jobName, grade)
    if garage.vehiclesType == "owned" then
      for _, row in ipairs(Nex.DB.GetPlayerVehicles(identifier)) do
        rows[#rows + 1] = row
      end
    end
  elseif garage.garageType == "gang" then
    rows = Nex.DB.GetGangVehicles(gangName, grade)
    if garage.vehiclesType == "personal" then
      for _, row in ipairs(Nex.DB.GetPlayerVehicles(identifier)) do
        rows[#rows + 1] = row
      end
    end
  else
    rows = Nex.DB.GetPlayerVehicles(identifier)
  end

  return rows
end

lib.callback.register("nexdev_garages:server:enter-interior", function(src, garageId)
  local allowed, garage = IsGarageAccessibleToPlayer(src, garageId)
  if not allowed or not garage then return { ok = false } end
  if garage.garageType == "impound" then return { ok = false } end
  if not Nex.Security.IsPlayerNearGarage(src, garage) then return { ok = false } end

  local _, identifier, jobName, gangName = Nex.DB.PlayerIdentifiers(src)
  local job = Nex.Bridge.Server.GetPlayerJob(src)
  local grade = job and job.grade or 0
  if garage.garageType == "gang" then
    local gang = select(2, pcall(Nex.Bridge.Server.GetPlayerGang, src))
    grade = gang and gang.grade or 0
  end
  local rows = getInteriorVehicleRows(garage, identifier, jobName, gangName, grade)

  local uniqueLocations = garage.uniqueLocations ~= false
  local parked = {}
  for _, row in ipairs(rows) do
    if Nex.DB.IsVehicleParkedAtGarage(row, garageId, uniqueLocations) then
      parked[#parked + 1] = row
    end
  end

  playersInside[src] = {
    bucket = GetPlayerRoutingBucket(src),
    garageId = garageId,
  }

  Nex.Security.BeginInteriorSession(src, garageId)

  local bucket = INTERIOR_BUCKET_BASE + src
  SetPlayerRoutingBucket(src, bucket)
  SetRoutingBucketPopulationEnabled(bucket, false)

  return { ok = true, vehicles = parked }
end)

lib.callback.register("nexdev_garages:server:exit-interior", function(src)
  local session = playersInside[src]
  local previous = 0
  if Nex.Config.ReturnToPreviousRoutingBucket and session and session.bucket then
    previous = session.bucket
  end

  SetPlayerRoutingBucket(src, previous)
  playersInside[src] = nil
  Nex.Security.EndInteriorSession(src)

  return true
end)

--
-- Cinematic garage isolation: the browsing player moves into a private bucket
-- so other players (and their freshly spawned vehicles) never wander into the
-- shot. Unlike interiors this ALWAYS restores the previous bucket on exit —
-- the player never moved anywhere, they must land back with their friends.
--

local CINEMATIC_BUCKET_BASE = 30000
local playersInCinematic = {} -- src -> previous bucket

lib.callback.register("nexdev_garages:server:cinematic-enter-bucket", function(src)
  if playersInCinematic[src] ~= nil then return true end -- already isolated

  playersInCinematic[src] = GetPlayerRoutingBucket(src)
  local bucket = CINEMATIC_BUCKET_BASE + src
  SetPlayerRoutingBucket(src, bucket)
  SetRoutingBucketPopulationEnabled(bucket, false)
  return true
end)

lib.callback.register("nexdev_garages:server:cinematic-exit-bucket", function(src)
  local previous = playersInCinematic[src]
  if previous == nil then return true end

  playersInCinematic[src] = nil
  SetPlayerRoutingBucket(src, previous)
  return true
end)

AddEventHandler("playerDropped", function()
  local src = source
  playersInside[src] = nil
  playersInCinematic[src] = nil
  Nex.Security.EndInteriorSession(src)
end)

-- Never strand players in an isolation bucket across a resource restart
AddEventHandler("onResourceStop", function(resource)
  if resource ~= GetCurrentResourceName() then return end
  for src, previous in pairs(playersInCinematic) do
    SetPlayerRoutingBucket(src, previous)
  end
end)
