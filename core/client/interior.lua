--
-- NEX.dev Garages — interiors: underground showroom players can walk around in.
-- Uses a per-player routing bucket (server-side) so players don't see each other.
--

local interior = {
  active = false,
  garageId = nil,
  garage = nil,
  displayVehicles = {}, -- { { entity, row } }
}

local function fadeOut()
  DoScreenFadeOut(400)
  while not IsScreenFadedOut() do Wait(10) end
end

local function fadeIn()
  DoScreenFadeIn(400)
end

local function ensureInteriorLoaded()
  local cfg = Nex.Config.Interior or {}
  local entrance = cfg.entrance
  if not entrance then return 0 end

  local ipl = cfg.ipl
  if ipl and ipl ~= "" then
    RequestIpl(ipl)
  end

  local timeout = GetGameTimer() + 10000
  while GetGameTimer() < timeout do
    local interiorId = GetInteriorAtCoords(entrance.x, entrance.y, entrance.z)
    if interiorId ~= 0 then
      PinInteriorInMemory(interiorId)

      for _, prop in ipairs(cfg.interiorProps or {}) do
        EnableInteriorProp(interiorId, prop)
      end

      RefreshInterior(interiorId)
      return interiorId
    end

    Wait(50)
  end

  return 0
end

local function deleteDisplayVehicles()
  for _, display in ipairs(interior.displayVehicles) do
    if DoesEntityExist(display.entity) then
      SetEntityAsMissionEntity(display.entity, true, true)
      DeleteEntity(display.entity)
    end
  end
  interior.displayVehicles = {}
end

local function playEntranceCutscene()
  local cutscene = Nex.Config.Interior.cutscene
  local from = cutscene and cutscene.from
  local to = cutscene and cutscene.to
  if not from or not to then return end

  local camFrom = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", from.x, from.y, from.z + 1.0, 0.0, 0.0, from.w, 50.0, false, 0)
  local camTo = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA", to.x, to.y, to.z + 1.0, 0.0, 0.0, to.w, 50.0, false, 0)

  SetCamActive(camFrom, true)
  RenderScriptCams(true, false, 0, true, true)
  SetCamActiveWithInterp(camTo, camFrom, 2400, 1, 1)

  Wait(2500)

  RenderScriptCams(false, true, 600, true, true)
  DestroyCam(camFrom, false)
  DestroyCam(camTo, false)
end

local function spawnDisplayVehicles(rows)
  local positions = Nex.Config.Interior.vehiclePositions or {}

  for i, row in ipairs(rows) do
    local pos = positions[i]
    if not pos then break end

    local model = Nex.Bridge.Client.GetModelColumn(row)
    if model then
      local hash = convertModelToHash(model)
      if IsModelInCdimage(hash) then
        RequestModel(hash)
        local timeout = GetGameTimer() + 10000
        while not HasModelLoaded(hash) and GetGameTimer() < timeout do Wait(10) end

        if HasModelLoaded(hash) then
          RequestCollisionAtCoord(pos.x, pos.y, pos.z)
          local colTimeout = GetGameTimer() + 2000
          while not HasCollisionLoadedAroundEntity(cache.ped) and GetGameTimer() < colTimeout do
            RequestCollisionAtCoord(pos.x, pos.y, pos.z)
            Wait(10)
          end

          -- Local-only entity: nobody else is in this routing bucket anyway
          local vehicle = CreateVehicle(hash, pos.x, pos.y, pos.z, pos.w, false, false)
          if DoesEntityExist(vehicle) then
            local props = Nex.Bridge.Client.GetModsColumn(row)
            if props then Nex.Bridge.Client.SetVehicleProperties(vehicle, props) end
            if row.plate then SetVehicleNumberPlateText(vehicle, row.plate) end

            FreezeEntityPosition(vehicle, true)
            SetVehicleDoorsLocked(vehicle, 2)
            SetEntityInvincible(vehicle, true)
            SetVehicleOnGroundProperly(vehicle)

            interior.displayVehicles[#interior.displayVehicles + 1] = { entity = vehicle, row = row }
          end

          SetModelAsNoLongerNeeded(hash)
        end
      end
    end
  end
end

local function exitInterior()
  if not interior.active then return end
  interior.active = false

  Nex.Bridge.Client.HideTextUI()
  fadeOut()

  deleteDisplayVehicles()
  lib.callback.await("nexdev_garages:server:interior-exit", false)

  local garage = interior.garage
  if garage and garage.coords then
    SetEntityCoords(cache.ped, garage.coords.x, garage.coords.y, garage.coords.z, false, false, false, false)
  end

  interior.garageId = nil
  interior.garage = nil

  Wait(400)
  fadeIn()
end

local function takeOutFromInterior(display)
  local row = display.row
  local garage = interior.garage
  local garageId = interior.garageId

  local resp = lib.callback.await("nexdev_garages:server:vehicle-takeout", false, trimPlate(row.plate), garageId)
  if not resp or not resp.ok then
    if resp and resp.notice then Nex.Bridge.Client.Notify(resp.notice, "error") end
    return
  end

  exitInterior()

  local spawned = SpawnOwnedVehicle(resp.row, garage.spawn, resp.origin or "personal")
  if not spawned then
    TriggerServerEvent("nexdev_garages:server:vehicle-takeout-failed", trimPlate(row.plate), garageId)
    return Nex.Bridge.Client.Notify(Locale.vehicleStoreError, "error")
  end

  TriggerServerEvent("nexdev_garages:server:vehicle-takeout-done", trimPlate(row.plate))
  TriggerEvent("nexdev_garages:client:TakeOutVehicle:config", spawned, resp.row, resp.origin or "personal")
end

-- Per-frame interaction loop while inside the interior
local function interiorLoop()
  CreateThread(function()
    local entrance = Nex.Config.Interior.entrance
    local exitControl = Nex.Config.Controls.exitInterior
    local storeControl = Nex.Config.Controls.storeVehicle
    local promptShown = nil -- nil | "exit" | entity

    while interior.active do
      local pedCoords = GetEntityCoords(cache.ped)
      local nearEntrance = entrance and #(pedCoords - vector3(entrance.x, entrance.y, entrance.z)) < 2.5

      local nearDisplay = nil
      if not nearEntrance then
        for _, display in ipairs(interior.displayVehicles) do
          if DoesEntityExist(display.entity) and #(pedCoords - GetEntityCoords(display.entity)) < 3.0 then
            nearDisplay = display
            break
          end
        end
      end

      if nearEntrance then
        if promptShown ~= "exit" then
          Nex.Bridge.Client.HideTextUI()
          Nex.Bridge.Client.ShowTextUI(exitControl.prompt)
          promptShown = "exit"
        end
        if IsControlJustPressed(0, exitControl.key) then
          exitInterior()
          break
        end
      elseif nearDisplay then
        if promptShown ~= nearDisplay.entity then
          Nex.Bridge.Client.HideTextUI()
          Nex.Bridge.Client.ShowTextUI("[E] " .. Locale.vehicleTakeOut .. " - " .. GetRowDisplayName(nearDisplay.row))
          promptShown = nearDisplay.entity
        end
        if IsControlJustPressed(0, storeControl.key) then
          takeOutFromInterior(nearDisplay)
          break
        end
      elseif promptShown then
        Nex.Bridge.Client.HideTextUI()
        promptShown = nil
      end

      Wait(promptShown and 0 or 250)
    end

    if promptShown then Nex.Bridge.Client.HideTextUI() end
  end)
end

---@param garageId string
function EnterGarageInterior(garageId)
  if interior.active then return end

  local garages = getAvailableGarageLocations()
  local garage = garages[garageId]
  if not garage then return end

  local resp = lib.callback.await("nexdev_garages:server:interior-enter", false, garageId)
  if not resp or not resp.ok then return end

  interior.active = true
  interior.garageId = garageId
  interior.garage = garage

  fadeOut()

  ensureInteriorLoaded()

  local entrance = Nex.Config.Interior.entrance
  SetEntityCoords(cache.ped, entrance.x, entrance.y, entrance.z, false, false, false, false)
  SetEntityHeading(cache.ped, entrance.w or 0.0)

  Wait(250)
  spawnDisplayVehicles(resp.vehicles or {})

  Wait(500)
  fadeIn()
  playEntranceCutscene()

  interiorLoop()
end

-- Safety: if the resource restarts while a player is inside, put them back
AddEventHandler("onResourceStop", function(resourceName)
  if GetCurrentResourceName() ~= resourceName then return end
  if not interior.active then return end

  deleteDisplayVehicles()
  local garage = interior.garage
  if garage and garage.coords then
    SetEntityCoords(cache.ped, garage.coords.x, garage.coords.y, garage.coords.z, false, false, false, false)
  end
end)

-- Preload the showroom shell so the first "Go inside" is instant
CreateThread(function()
  local cfg = Nex.Config.Interior
  if cfg and cfg.ipl and cfg.ipl ~= "" then
    RequestIpl(cfg.ipl)
  end
end)
