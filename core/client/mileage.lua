--
-- NEX Garages — client mileage tracker (distance-based; GTA has no odometer native).
--

Nex.Mileage = Nex.Mileage or {}

local tracker = {
  plate = nil,
  baseKm = 0,
  sessionKm = 0,
  lastCoords = nil,
  resumePending = false,
}

local TICK_MS = 1000
local MIN_SPEED_MS = 1.0
local MAX_STEP_METERS = 120.0

---@return boolean
function Nex.Mileage.IsEnabled()
  local cfg = Nex.Config.Features and Nex.Config.Features.mileage
  return cfg and cfg.enabled ~= false
end

---@param plate string
---@param baseKm? number
function Nex.Mileage.Start(plate, baseKm)
  if not Nex.Mileage.IsEnabled() then return end

  plate = trimPlate(plate or "")
  if plate == "" then return end

  tracker.plate = plate
  tracker.baseKm = math.max(0, tonumber(baseKm) or 0)
  tracker.sessionKm = 0
  tracker.lastCoords = nil
  tracker.resumePending = false
end

function Nex.Mileage.Stop()
  tracker.plate = nil
  tracker.baseKm = 0
  tracker.sessionKm = 0
  tracker.lastCoords = nil
  tracker.resumePending = false
end

---@param plate string
---@return number|nil
function Nex.Mileage.Get(plate)
  if not Nex.Mileage.IsEnabled() then return nil end

  plate = trimPlate(plate or "")
  if plate == "" or tracker.plate ~= plate then return nil end

  return round(tracker.baseKm + tracker.sessionKm, 2)
end

---@param vehicle integer
---@return number|nil
function Nex.Mileage.GetForVehicle(vehicle)
  if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return nil end

  local plate = trimPlate(Nex.Bridge.Client.GetPlate(vehicle) or GetVehicleNumberPlateText(vehicle) or "")
  if plate == "" then return nil end

  return Nex.Mileage.Get(plate)
end

---@param vehicle integer
local function tryResumeTracking(vehicle)
  if not Nex.Mileage.IsEnabled() or tracker.resumePending then return end
  if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return end
  if GetPedInVehicleSeat(vehicle, -1) ~= cache.ped then return end

  local plate = trimPlate(Nex.Bridge.Client.GetPlate(vehicle) or GetVehicleNumberPlateText(vehicle) or "")
  if plate == "" or tracker.plate == plate then return end

  tracker.resumePending = true
  CreateThread(function()
    local km = lib.callback.await("nexdev_garages:server:get-vehicle-mileage", false, plate)
    tracker.resumePending = false
    if km == nil then return end
    if not cache.vehicle or cache.vehicle ~= vehicle then return end
    if GetPedInVehicleSeat(vehicle, -1) ~= cache.ped then return end
    Nex.Mileage.Start(plate, km)
  end)
end

CreateThread(function()
  while true do
    local waitMs = 2000

    if Nex.Mileage.IsEnabled() then
      local vehicle = cache.vehicle
      if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) and GetPedInVehicleSeat(vehicle, -1) == cache.ped then
        waitMs = TICK_MS

        if tracker.plate then
          local plate = trimPlate(Nex.Bridge.Client.GetPlate(vehicle) or GetVehicleNumberPlateText(vehicle) or "")
          if plate == tracker.plate then
            local coords = GetEntityCoords(vehicle)
            local speed = GetEntitySpeed(vehicle)

            if tracker.lastCoords and speed >= MIN_SPEED_MS then
              local stepMeters = #(coords - tracker.lastCoords)
              if stepMeters > 0 and stepMeters <= MAX_STEP_METERS then
                tracker.sessionKm = tracker.sessionKm + (stepMeters / 1000.0)
              end
            end

            tracker.lastCoords = coords
          else
            tracker.lastCoords = nil
          end
        else
          tryResumeTracking(vehicle)
        end
      elseif tracker.lastCoords then
        tracker.lastCoords = nil
      end
    end

    Wait(waitMs)
  end
end)
