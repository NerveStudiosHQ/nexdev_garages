--
-- NEX Garages — interior routing buckets: each player browses the showroom alone.
--

local INTERIOR_BUCKET_BASE = 20000
local playersInside = {} -- src -> previous bucket

lib.callback.register("nex_garages:server:enter-interior", function(src, garageId)
  local allowed, garage = IsGarageAccessibleToPlayer(src, garageId)
  if not allowed or not garage then return { ok = false } end
  if garage.garageType == "impound" then return { ok = false } end

  -- Vehicles physically parked in this garage
  local _, identifier, jobName, gangName = Nex.DB.PlayerIdentifiers(src)
  local rows

  if garage.garageType == "job" then
    local job = Nex.Bridge.Server.GetPlayerJob(src)
    rows = Nex.DB.GetJobVehicles(jobName, job and job.grade or 0)
  elseif garage.garageType == "gang" then
    rows = Nex.DB.GetGangVehicles(gangName, 99)
  else
    rows = Nex.DB.GetPlayerVehicles(identifier)
  end

  local parked = {}
  for _, row in ipairs(rows) do
    if row.garage_id == garageId and row.in_garage == 1 and row.impound ~= 1 then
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
