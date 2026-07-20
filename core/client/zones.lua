--
-- NEX Garages — map presence: blips, interaction zones, markers and prompts.
-- Everything created here is tracked in `handles` and rebuilt from scratch
-- whenever garage availability changes (job switch, private garage updates...).
--

local ZONE_HEIGHT = 4.0

local handles = {
  blips = {},
  zones = {},
  points = {},
  peds = {},
}

local promptState = nil -- nil | "onFoot" | "inVehicle" (what the current TextUI shows)
local locationCache = nil
local vehicleParkTarget = { garageId = nil, vehicle = nil }

function getAvailableGarageLocations()
  if not locationCache then
    locationCache = lib.callback.await("nexdev_garages:server:get-available-garage-locations", false)
  end
  return locationCache or {}
end

---@return "textUi"|"radial"|"ox_target"
local function parkMethod()
  local cfg = Nex.Config.ParkVehicle
  if cfg and cfg.method and cfg.method ~= "" then
    return cfg.method
  end
  if Nex.Config.Integrations.radial.enabled then
    return "radial"
  end
  return "textUi"
end

local function clearVehicleParkTarget()
  if vehicleParkTarget.vehicle and vehicleParkTarget.garageId then
    Nex.Bridge.Client.RemoveVehicleParkTarget(vehicleParkTarget.vehicle, vehicleParkTarget.garageId)
  end
  vehicleParkTarget.garageId = nil
  vehicleParkTarget.vehicle = nil
end

--
-- Teardown
--

local function clearAll()
  for _, blip in ipairs(handles.blips) do RemoveBlip(blip) end
  for _, zone in ipairs(handles.zones) do zone:remove() end
  for _, point in ipairs(handles.points) do point:remove() end
  for _, ped in ipairs(handles.peds) do Nex.Bridge.Client.RemoveTarget(ped) end

  clearVehicleParkTarget()
  handles = { blips = {}, zones = {}, points = {}, peds = {} }
  promptState = nil
end

--
-- Blips
--

local function blipLabel(garage, garageId)
  local label = Locale.garage
  if garage.garageType == "impound" then label = Locale.impound
  elseif garage.garageType == "job" then label = Locale.jobGarage
  elseif garage.garageType == "gang" then label = Locale.gangGarage end

  if garage.uniqueBlips then
    label = ("%s: %s"):format(label, garageId)
  end
  return label
end

local function addBlip(garageId, garage)
  if garage.hideBlip or not garage.blip then return end

  local blip = AddBlipForCoord(garage.coords.x, garage.coords.y, garage.coords.z)
  SetBlipSprite(blip, garage.blip.id)
  SetBlipColour(blip, garage.blip.color)
  SetBlipScale(blip, garage.blip.scale)
  SetBlipAsShortRange(blip, true)
  BeginTextCommandSetBlipName("STRING")
  AddTextComponentString(blipLabel(garage, garageId))
  EndTextCommandSetBlipName(blip)

  handles.blips[#handles.blips + 1] = blip
end

--
-- Prompt handling (non-target mode)
--

local function currentPromptFor(garage, drivingVehicle)
  if garage.garageType == "impound" then
    return Nex.Config.Controls.openImpound
  end
  if drivingVehicle then
    return Nex.Config.Controls.storeVehicle
  end
  return Nex.Config.Controls.openGarage
end

local function onZoneTick(garageId, garage)
  -- The cinematic browser seats the ped in preview vehicles — without this
  -- guard the tick would flip the prompt to "store vehicle" mid-cinematic
  if IsCinematicGarageOpen and IsCinematicGarageOpen() then return end

  local method = parkMethod()
  local drivingVehicle = cache.vehicle and GetPedInVehicleSeat(cache.vehicle, -1) == cache.ped or false
  local control = currentPromptFor(garage, drivingVehicle)

  local trigger = function()
    if drivingVehicle then
      TriggerEvent("nexdev_garages:client:store-vehicle", garageId, garage.type, false)
    else
      TriggerEvent("nexdev_garages:client:open-garage", garageId, garage.type, false)
    end
  end

  if drivingVehicle and method == "ox_target" and garage.garageType ~= "impound" then
    if promptState then
      Nex.Bridge.Client.HideTextUI()
      Nex.Bridge.Client.RadialMenuRemove(garageId)
      promptState = nil
    end

    if vehicleParkTarget.garageId ~= garageId or vehicleParkTarget.vehicle ~= cache.vehicle then
      clearVehicleParkTarget()
      Nex.Bridge.Client.AddVehicleParkTarget(cache.vehicle, garageId, garage.type)
      vehicleParkTarget.garageId = garageId
      vehicleParkTarget.vehicle = cache.vehicle
    end
    return
  end

  clearVehicleParkTarget()

  local wanted = drivingVehicle and "inVehicle" or "onFoot"
  if promptState ~= wanted then
    if method == "radial" then
      Nex.Bridge.Client.RadialMenuAdd(garageId, control.prompt, trigger)
    else
      Nex.Bridge.Client.ShowTextUI(control.prompt)
    end
    promptState = wanted
  end

  if method == "radial" then return end

  if IsControlJustPressed(0, control.key) then
    trigger()
  end
end

local function onZoneLeave(garageId)
  clearVehicleParkTarget()

  if parkMethod() == "radial" then
    Nex.Bridge.Client.RadialMenuRemove(garageId)
  else
    Nex.Bridge.Client.HideTextUI()
  end
  promptState = nil
end

-- Lets other files (cinematic.lua) force the prompt to re-show on the next
-- zone tick after they hid the TextUI themselves.
function ResetGaragePrompt()
  promptState = nil
end

--
-- Zone / marker / target creation
--

local function addInteraction(garageId, garage)
  if Nex.Config.Integrations.target.enabled then
    local ped = Nex.Bridge.Client.RegisterTarget(false, garage.coords, garageId, garage.type, garage.garageType)
    handles.peds[#handles.peds + 1] = ped
    return
  end

  handles.zones[#handles.zones + 1] = lib.zones.box({
    coords = garage.coords,
    size = vector3(garage.distance, garage.distance, ZONE_HEIGHT),
    rotation = garage.coords.w or 0,
    onExit = function() onZoneLeave(garageId) end,
    inside = function() onZoneTick(garageId, garage) end,
  })

  if garage.hideMarkers or not garage.markers then return end

  local marker = garage.markers
  local point = lib.points.new({
    coords = garage.coords,
    distance = garage.distance * 4,
  })

  function point:nearby()
    ---@diagnostic disable-next-line: missing-parameter
    DrawMarker(
      marker.id, garage.coords.x, garage.coords.y, garage.coords.z,
      0, 0, 0, 0, 0, 0,
      marker.size.x, marker.size.y, marker.size.z,
      marker.color.r, marker.color.g, marker.color.b, marker.color.a,
      marker.bobUpAndDown, marker.faceCamera, 0, marker.rotate, marker.drawOnEnts
    )
  end

  handles.points[#handles.points + 1] = point
end

--
-- Rebuild
--

local function rebuild()
  clearAll()

  for garageId, garage in pairs(getAvailableGarageLocations()) do
    if garage then
      addInteraction(garageId, garage)
      addBlip(garageId, garage)
    end
  end
end

RegisterNetEvent("nexdev_garages:client:update-blips-text-uis", function()
  locationCache = lib.callback.await("nexdev_garages:server:get-available-garage-locations", false)
  rebuild()
end)

CreateThread(function()
  Wait(2500)
  rebuild()
end)

AddEventHandler("onResourceStop", function(resourceName)
  if GetCurrentResourceName() ~= resourceName then return end
  clearVehicleParkTarget()
  for _, ped in ipairs(handles.peds) do DeleteEntity(ped) end
end)
