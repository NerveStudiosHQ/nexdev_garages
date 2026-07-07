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

lib.callback.register("nex_garages:server:enter-interior", function(src, garageId)
  local allowed, garage = IsGarageAccessibleToPlayer(src, garageId)
  if not allowed or not garage then return { ok = false } end
  if garage.garageType == "impound" then return { ok = false } end

  local _, identifier, jobName, gangName = Nex.DB.PlayerIdentifiers(src)
  local job = Nex.Bridge.Server.GetPlayerJob(src)
  local grade = job and job.grade or 0
  local rows = getInteriorVehicleRows(garage, identifier, jobName, gangName, grade)

  local uniqueLocations = garage.uniqueLocations ~= false
  local parked = {}
  for _, row in ipairs(rows) do
    if Nex.DB.IsVehicleParkedAtGarage(row, garageId, uniqueLocations) then
      parked[#parked + 1] = row
    end
  end

  playersInside[src] = GetPlayerRoutingBucket(src)

  local bucket = INTERIOR_BUCKET_BASE + src
  SetPlayerRoutingBucket(src, bucket)
  SetRoutingBucketPopulationEnabled(bucket, false)

  return { ok = true, vehicles = parked }
end)

lib.callback.register("nex_garages:server:exit-interior", function(src)
  local previous = 0
  if Nex.Config.ReturnToPreviousRoutingBucket and playersInside[src] then
    previous = playersInside[src]
  end

  SetPlayerRoutingBucket(src, previous)
  playersInside[src] = nil

  return true
end)

AddEventHandler("playerDropped", function()
  playersInside[source] = nil
end)
