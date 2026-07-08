--
-- NEX Garages — cinematic garage: in-world vehicle browser that replaces the
-- list menu when Nex.Config.CinematicGarage.enabled is set. Stored vehicles are
-- previewed one at a time at the garage spawn point (local-only entities,
-- invisible to other players) behind a scripted camera, while a slim NUI
-- overlay shows the vehicle info. Input stays in-game — NUI focus is never taken.
--

local active = false
local busy = false -- swallow input while switching / confirming
local previewVehicle = nil
local cam = nil
local spawnPoint = nil
local spawnCandidates = nil -- full garage.spawn list for the real takeout spawn
local list = {} -- { { row = DB row, ui = mapped UI payload }, ... }
local index = 1
local currentGarageId = nil
local uiCtx = nil -- { locale, format, ui } built by app.lua for the overlay
local originalPos = nil -- ped position before being seated in the preview
local originalHeading = 0.0

local SCREEN_FX = "MinigameTransitionIn" -- looped: vignette + bloom while active

local function cinematicConfig()
  return Nex.Config.CinematicGarage or {}
end

-- Vignette + bloom held for the whole cinematic; a second pulse flashes the
-- transition back out
local function startScreenEffects()
  if cinematicConfig().screenEffects == false then return end
  AnimpostfxPlay(SCREEN_FX, 0, true)
end

local function stopScreenEffects()
  if cinematicConfig().screenEffects == false then return end
  AnimpostfxStop(SCREEN_FX)
  AnimpostfxPlay("MinigameTransitionOut", 0, false)
end

-- The overlay never takes NUI focus — plain messages only
local function sendOverlay(action, data)
  SendNUIMessage({ action = action, data = data })
end

local function pushOverlayUpdate()
  local entry = list[index]
  if not entry then return end

  local payload = {
    vehicle = entry.ui,
    index = index,
    total = #list,
    garageLabel = currentGarageId,
    returnCost = Nex.Config.Retrieval.returnCost or 0,
  }
  if uiCtx then
    payload.locale = uiCtx.locale
    payload.format = uiCtx.format
    payload.ui = uiCtx.ui
  end

  sendOverlay("nex:cinematicUpdate", payload)
end

--
-- Preview vehicle
--

local function deletePreview()
  if not previewVehicle then return end
  DeleteVehicleEntity(previewVehicle)
  previewVehicle = nil
end

---@param entry table { row, ui }
---@return boolean spawned
local function spawnPreview(entry)
  local model = Nex.Bridge.Client.GetModelColumn(entry.row)
  if not model then return false end

  local ok, hash = pcall(lib.requestModel, model, 10000)
  if not ok or not hash then
    Nex.Bridge.Client.Notify(Locale.spawnPlacementFailed, "error")
    return false
  end

  -- Not networked: invisible to other players, zero sync cost
  local vehicle = CreateVehicle(hash, spawnPoint.x, spawnPoint.y, spawnPoint.z, spawnPoint.w or 0.0, false, false)
  if not DoesEntityExist(vehicle) then
    SetModelAsNoLongerNeeded(hash)
    return false
  end

  SetEntityHeading(vehicle, spawnPoint.w or 0.0)
  SetVehicleOnGroundProperly(vehicle)
  FreezeEntityPosition(vehicle, true)
  SetEntityInvincible(vehicle, true)
  SetVehicleDoorsLocked(vehicle, 2)
  SetEntityCollision(vehicle, false, false)

  -- Looks only — fuel/damage scripts may not handle local vehicles
  local props = Nex.Bridge.Client.GetModsColumn(entry.row)
  if props then
    pcall(Nex.Bridge.Client.SetVehicleProperties, vehicle, props)
  end
  if entry.ui.plate then
    SetVehicleNumberPlateText(vehicle, entry.ui.plate)
  end

  SetModelAsNoLongerNeeded(hash)
  previewVehicle = vehicle

  -- Sit the player behind the wheel of the preview (restored on cancel)
  if cinematicConfig().seatPlayer ~= false then
    SetPedIntoVehicle(cache.ped, vehicle, -1)
  end

  return true
end

-- Put the ped back where they opened the garage (cancel / failure paths only —
-- after a successful takeout they stay in the real vehicle)
local function restorePlayerPosition()
  if cinematicConfig().seatPlayer == false then return end
  if not originalPos then return end

  SetEntityCoords(cache.ped, originalPos.x, originalPos.y, originalPos.z, false, false, false, false)
  SetEntityHeading(cache.ped, originalHeading)
end

--
-- Camera
--

-- Frame the vehicle from the configured front three-quarter offsets. The first
-- call blends in from gameplay; switches interp between cams, destroying the
-- retired cam once the interp is done so nothing leaks.
---@param vehicle integer
---@param interpMs number 0 = no interp (entering the cinematic)
local function pointCameraAt(vehicle, interpMs)
  local cfg = cinematicConfig()
  local camera = cfg.camera
  local pos = GetOffsetFromEntityInWorldCoords(vehicle, camera.coords.x, camera.coords.y, camera.coords.z)
  local focus = GetOffsetFromEntityInWorldCoords(vehicle, camera.focus.x, camera.focus.y, camera.focus.z)

  local newCam = CreateCam("DEFAULT_SCRIPTED_CAMERA", true)
  SetCamCoord(newCam, pos.x, pos.y, pos.z)
  PointCamAtCoord(newCam, focus.x, focus.y, focus.z)
  SetCamFov(newCam, camera.fov or 35.0)

  if cam and DoesCamExist(cam) and interpMs > 0 then
    local oldCam = cam
    SetCamActiveWithInterp(newCam, oldCam, interpMs, 1, 1)
    SetTimeout(interpMs + 100, function()
      if DoesCamExist(oldCam) then DestroyCam(oldCam, false) end
    end)
  else
    local entering = cam == nil
    if cam and DoesCamExist(cam) then DestroyCam(cam, false) end
    SetCamActive(newCam, true)
    if entering then
      RenderScriptCams(true, true, cfg.transitionMs or 650, true, true)
    end
  end

  cam = newCam
end

--
-- Browsing
--

-- Preview the entry at newIndex; on model failure keep stepping in `step`
-- direction (wrapping) so one broken row never strands the browser.
---@param newIndex integer
---@param step integer 1 | -1
---@param interpMs number
---@return boolean shown
local function showIndex(newIndex, step, interpMs)
  for _ = 1, #list do
    if newIndex > #list then newIndex = 1 end
    if newIndex < 1 then newIndex = #list end

    deletePreview()
    if spawnPreview(list[newIndex]) then
      index = newIndex
      pointCameraAt(previewVehicle, interpMs)
      pushOverlayUpdate()
      return true
    end

    newIndex = newIndex + step
  end

  return false
end

---@param blendMs? number camera blend back to gameplay; 0 = instant cut
---@param pedStays? boolean true after a successful takeout — the ped is in the real vehicle
local function closeCinematic(blendMs, pedStays)
  if not active then return end
  active = false
  busy = false

  deletePreview()
  if not pedStays then restorePlayerPosition() end
  originalPos = nil

  stopScreenEffects()
  sendOverlay("nex:cinematicClose")

  if blendMs == 0 then
    RenderScriptCams(false, false, 0, true, true)
  else
    RenderScriptCams(false, true, blendMs or cinematicConfig().transitionMs or 650, true, true)
  end

  if cam and DoesCamExist(cam) then DestroyCam(cam, false) end
  cam = nil
  DestroyAllCams(true)

  list = {}
  index = 1
  spawnPoint = nil
  spawnCandidates = nil
  currentGarageId = nil
  uiCtx = nil

  -- We hid the interaction TextUI on entry — let the zone tick re-show it
  ResetGaragePrompt()
end

-- Take out the previewed vehicle through the regular server callback
local function confirmTakeout()
  busy = true

  local entry = list[index]
  local garageId = currentGarageId
  -- Pass the full candidate list so SpawnOwnedVehicle can re-pick a free pad
  -- at confirm time (another player may have parked on the preview point)
  local points = spawnCandidates or spawnPoint

  local resp = lib.callback.await("nex_garages:server:takeout-vehicle", false, entry.ui.plate, garageId)
  if not resp or not resp.ok then
    if resp and resp.notice then Nex.Bridge.Client.Notify(resp.notice, "error") end
    busy = false
    return
  end

  -- The preview occupies the spawn point — clear it before the real spawn
  deletePreview()

  local spawned = SpawnOwnedVehicle(resp.row, points, resp.origin or "personal")
  if not spawned then
    TriggerServerEvent("nex_garages:server:takeout-failed", entry.ui.plate, garageId, resp.charged or 0)
    Nex.Bridge.Client.Notify(Locale.vehicleStoreError, "error")
    return closeCinematic()
  end

  TriggerEvent("nex_garages:client:TakeOutVehicle:config", spawned, resp.row, resp.origin or "personal")
  closeCinematic(800, true)
end

-- Per-frame loops while the cinematic is up. Control disabling gets its own
-- dedicated thread: the input handlers below can yield for seconds (model
-- streaming, the takeout server round-trip) and controls must stay disabled
-- for every one of those frames.
local function controlLoop()
  CreateThread(function()
    while active do
      DisableAllControlActions(0)
      Wait(0)
    end
  end)

  CreateThread(function()
    while active do
      if not busy then
        if IsDisabledControlJustPressed(0, 174) then -- LEFT
          busy = true
          showIndex(index - 1, -1, cinematicConfig().switchMs or 350)
          busy = false
        elseif IsDisabledControlJustPressed(0, 175) then -- RIGHT
          busy = true
          showIndex(index + 1, 1, cinematicConfig().switchMs or 350)
          busy = false
        elseif IsDisabledControlJustPressed(0, 191) or IsDisabledControlJustPressed(0, 38) then -- ENTER / E
          confirmTakeout()
        elseif IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then -- BACKSPACE / ESC
          closeCinematic()
        end
      end

      Wait(0)
    end
  end)
end

--
-- Entrypoint (called from app.lua instead of opening the NUI panel)
--

---@param garageId string
---@param garage table garage config entry
---@param rows table[] vehicle DB rows from the server
---@param ctx table { locale, format, ui } NUI context built by app.lua
---@return boolean opened false = caller should fall back to the classic panel
function OpenCinematicGarage(garageId, garage, rows, ctx)
  if active then return true end

  -- Only vehicles that can actually be taken out here are browsable; when
  -- nothing qualifies (empty garage, or only vehicles parked elsewhere /
  -- impounded) the classic panel handles it instead
  local entries = {}
  for _, row in ipairs(rows) do
    local ui = MapVehiclesForUi({ row })[1]
    if ui and (ui.state == "here" or ui.state == "out") then
      entries[#entries + 1] = { row = row, ui = ui }
    end
  end

  if #entries == 0 then
    return false
  end

  -- Same ordering as the panel UI: pinned first, then by name
  table.sort(entries, function(a, b)
    if a.ui.pinned ~= b.ui.pinned then return a.ui.pinned end
    return a.ui.name < b.ui.name
  end)

  spawnPoint = FindFreeSpawnPoint(garage.spawn)
  spawnCandidates = garage.spawn
  list = entries
  index = 1
  currentGarageId = garageId
  uiCtx = ctx

  local pedCoords = GetEntityCoords(cache.ped)
  originalPos = vector3(pedCoords.x, pedCoords.y, pedCoords.z)
  originalHeading = GetEntityHeading(cache.ped)

  Nex.Bridge.Client.HideTextUI()
  active = true
  busy = false
  startScreenEffects()

  if not showIndex(1, 1, 0) then
    closeCinematic(0)
    return false
  end

  controlLoop()
  return true
end

function IsCinematicGarageOpen()
  return active
end

-- Never leave a frozen preview, a rendering script cam, a stranded ped or a
-- looping screen effect behind on restart
AddEventHandler("onResourceStop", function(resource)
  if resource ~= GetCurrentResourceName() then return end
  if not active then return end

  deletePreview()
  restorePlayerPosition()
  AnimpostfxStop(SCREEN_FX)
  RenderScriptCams(false, false, 0, true, true)
  DestroyAllCams(true)
end)
