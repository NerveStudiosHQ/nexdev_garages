--
-- NEX.dev Garages — cinematic garage: in-world vehicle browser that replaces the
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
local currentGarageType = "personal"
local canGoInside = false
local uiCtx = nil -- { locale, format, ui } built by app.lua for the overlay

-- "browse" = cycling vehicles, "actions" = the actions drawer is open,
-- "modal" = an action modal owns NUI focus and the loop idles
local mode = "browse"
local actionItems = {}
local actionIndex = 1
local originalPos = nil -- ped position before being seated in the preview
local originalHeading = 0.0

local SCREEN_FX = "MinigameTransitionIn" -- entry pulse (bright flash)
local SCREEN_FX_PULSE_MS = 900 -- cut the pulse after the flash — left running it holds a fullscreen blur
local WIPE_COVER_MS = 550 -- when the intro slice wipe fully covers the screen (matches the overlay timing)
local enterBlendOverride = nil -- 0 = hard-cut the camera behind the wipe cover

-- GTA HUD component ids hidden every frame while the cinematic is open
local HUD_COMPONENT_IDS = {
  1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22,
}

local hudHideLoop = false

local function cinematicConfig()
  return Nex.Config.CinematicGarage or {}
end

-- Bright pulse on entry, a second pulse flashes the transition back out.
-- MinigameTransitionIn is a stateful In/Out effect: it keeps the whole screen
-- BLURRED until stopped, so it is cut right after the flash. The held vignette
-- is drawn by the overlay as a crisp gradient — no game-side blur or timecycle,
-- the previewed vehicle stays sharp.
local function startScreenEffects()
  if cinematicConfig().screenEffects == false then return end
  AnimpostfxPlay(SCREEN_FX, 0, false)
  SetTimeout(SCREEN_FX_PULSE_MS, function()
    AnimpostfxStop(SCREEN_FX)
  end)
end

local function stopScreenEffects()
  if cinematicConfig().screenEffects == false then return end
  AnimpostfxStop(SCREEN_FX)
  AnimpostfxPlay("MinigameTransitionOut", 0, false)
end

-- Shallow DoF only renders on frames where SetUseHiDof is asserted; the loop
-- dies with the cinematic and the DoF params die with the cams
local function startDofLoop()
  local dof = cinematicConfig().dof
  if not dof or dof.enabled == false then return end

  CreateThread(function()
    while active do
      SetUseHiDof()
      Wait(0)
    end
  end)
end

--
-- Showroom lighting: dim the whole world, keep the car lit
--

local SHOWROOM_TIMECYCLE = "glasses_black" -- flat dark tint, no blur — scales with strength

-- The tint darkens the final image evenly (car included), so a light rig
-- pushes the preview back up to full brightness: an overhead fill plus a
-- front and rear spot aimed at the body. Script lights re-render every
-- frame; positions follow the preview entity so switching vehicles just works.
local function startShowroom()
  local cfg = cinematicConfig().showroom
  if not cfg or cfg.enabled == false then return end

  local darkness = tonumber(cfg.darkness) or 0.7
  if darkness > 0 then
    SetTimecycleModifier(SHOWROOM_TIMECYCLE)
    SetTimecycleModifierStrength(darkness)
  end

  if cfg.lights == false then return end
  local color = cfg.lightColor or {}
  local r, g, b = color.r or 255, color.g or 255, color.b or 255

  CreateThread(function()
    while active do
      local veh = previewVehicle
      if veh and DoesEntityExist(veh) then
        local target = GetEntityCoords(veh)

        -- Soft overhead fill so the roof and windows never go black
        DrawLightWithRange(target.x, target.y, target.z + 3.0, r, g, b, 9.0, 1.6)

        -- Front / rear spots angled down from high, aimed at the body
        for _, offset in ipairs({ vector3(0.0, 6.0, 3.2), vector3(0.0, -6.0, 3.2) }) do
          local pos = GetOffsetFromEntityInWorldCoords(veh, offset.x, offset.y, offset.z)
          local dir = target - pos
          local len = #dir
          if len > 0.01 then
            dir = dir / len
            DrawSpotLight(pos.x, pos.y, pos.z, dir.x, dir.y, dir.z, r, g, b, 20.0, 1.4, 0.0, 15.0, 28.0)
          end
        end
      end

      Wait(0)
    end
  end)
end

local function stopShowroom()
  local cfg = cinematicConfig().showroom
  if not cfg or cfg.enabled == false then return end
  ClearTimecycleModifier()
end

local function stopHudHide()
  if cinematicConfig().hideHud == false then return end

  Nex.Bridge.Client.SetHudVisible(true)
  DisplayRadar(true)
  TriggerEvent("nexdev_garages:client:cinematic-hud", true)
end

local function startHudHide()
  if cinematicConfig().hideHud == false then return end

  Nex.Bridge.Client.SetHudVisible(false)
  TriggerEvent("nexdev_garages:client:cinematic-hud", false)

  if hudHideLoop then return end
  hudHideLoop = true

  CreateThread(function()
    while active do
      DisplayRadar(false)
      HideHudAndRadarThisFrame()

      for _, component in ipairs(HUD_COMPONENT_IDS) do
        HideHudComponentThisFrame(component)
      end

      ThefeedHideThisFrame()
      HideHelpTextThisFrame()
      Wait(0)
    end

    hudHideLoop = false
  end)
end

-- The overlay never takes NUI focus — plain messages only
local function sendOverlay(action, data)
  SendNUIMessage({ action = action, data = data })
end

--
-- Private routing bucket: browse alone so other players and their vehicles
-- never appear in the shot (or park on the preview pad mid-browse). The swap
-- happens behind the wipe; the previous bucket is always restored on exit so
-- the player lands back with their friends — and BEFORE the real vehicle
-- spawns on takeout, so it is created in the bucket everyone else is in.
--

local usingPrivateBucket = false

local function enterPrivateBucket()
  if cinematicConfig().privateBucket == false then return end
  usingPrivateBucket = lib.callback.await("nexdev_garages:server:cinematic-enter", false) == true
end

local function exitPrivateBucket()
  if not usingPrivateBucket then return end
  usingPrivateBucket = false
  lib.callback.await("nexdev_garages:server:cinematic-exit", false)
end

-- One panel sweeping across the whole screen; used on the way in AND out.
-- Returns true once the screen is fully covered.
local function playWipeAndWaitForCover()
  if cinematicConfig().wipeTransition == false then return false end
  sendOverlay("nexdev_garages:nui:cinematic-wipe", { ui = uiCtx and uiCtx.ui or nil })
  Wait(WIPE_COVER_MS)
  return true
end

local function pushOverlayUpdate()
  local entry = list[index]
  if not entry then return end

  local cfg = cinematicConfig()
  local payload = {
    vehicle = entry.ui,
    index = index,
    total = #list,
    garageLabel = currentGarageId,
    returnCost = Nex.Config.Retrieval.returnCost or 0,
    -- The heavy black vignette is drawn by the overlay (CEF can't blur game
    -- pixels, so a deep soft gradient is the reliable way to get the look)
    effects = {
      vignette = cfg.screenEffects ~= false and (tonumber(cfg.vignetteStrength) or 1.0) or 0,
    },
  }
  if uiCtx then
    payload.locale = uiCtx.locale
    payload.format = uiCtx.format
    payload.ui = uiCtx.ui
    payload.features = uiCtx.features
  end

  sendOverlay("nexdev_garages:nui:cinematic-update", payload)
end

-- Same interior availability rule as the classic panel
---@param garage table
---@return boolean
local function computeCanGoInside(garage)
  if (garage.type or "car") ~= "car" then return false end
  local garageType = garage.garageType or "personal"
  if garageType == "personal" then return Nex.Config.PublicGarages.interiors == true end
  if garageType == "private" then return Nex.Config.PrivateGarages.interiors == true end
  if garageType == "job" then return Nex.Config.JobGarages.interiors == true end
  if garageType == "gang" then return Nex.Config.GangGarages.interiors == true end
  return false
end

-- Map + filter + sort the server rows into browsable entries. Only vehicles
-- that can be taken out here (parked / left out) are previewable.
---@param rows table[]
---@return table entries
local function buildEntries(rows)
  local entries = {}
  for _, row in ipairs(rows) do
    local ui = MapVehiclesForUi({ row })[1]
    if ui and (ui.state == "here" or ui.state == "out") then
      entries[#entries + 1] = { row = row, ui = ui }
    end
  end

  -- Same ordering as the panel UI: pinned first, then by name
  table.sort(entries, function(a, b)
    if a.ui.pinned ~= b.ui.pinned then return a.ui.pinned end
    return a.ui.name < b.ui.name
  end)

  return entries
end

--
-- Preview vehicle
--

local function deletePreview()
  if not previewVehicle then return end

  -- Deleting a vehicle with the player still seated leaves the ped's vehicle
  -- task pointing at a dead entity — the next car then ignores forward input
  -- (drives in reverse only). Unfreeze first so the ped leaves a normal
  -- vehicle, then eject instantly before deleting.
  if DoesEntityExist(previewVehicle) and GetPedInVehicleSeat(previewVehicle, -1) == cache.ped then
    FreezeEntityPosition(previewVehicle, false)
    ClearPedTasksImmediately(cache.ped)
  end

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

  -- Deliberately NOT the real plate: fuel and key resources key their state
  -- by plate, and the preview must never contaminate the real vehicle's
  -- fuel/keys/lock state (the HUD shows the real plate from the payload)
  SetVehicleNumberPlateText(vehicle, "NEX PREV")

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

-- Shallow depth of field: the vehicle sits inside a sharp focus window and
-- the scene behind it falls out of focus. Distance-based (camera DoF), so the
-- car itself stays crisp — unlike a fullscreen blur postfx. Needs
-- SetUseHiDof() every rendered frame, see the loop in OpenCinematicGarage.
---@param newCam integer
---@param camDistance number camera -> focus point distance
local function applyCameraDof(newCam, camDistance)
  local dof = cinematicConfig().dof
  if not dof or dof.enabled == false then return end

  SetCamUseShallowDofMode(newCam, true)
  -- Focus runs from just in front of the vehicle to a few metres past it;
  -- everything beyond the far plane blurs progressively
  SetCamNearDof(newCam, math.max(0.1, camDistance - (tonumber(dof.nearOffset) or 2.5)))
  SetCamFarDof(newCam, camDistance + (tonumber(dof.farOffset) or 7.0))
  SetCamDofStrength(newCam, tonumber(dof.strength) or 0.75)
end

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
  applyCameraDof(newCam, #(pos - focus))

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
      local blend = enterBlendOverride or cfg.transitionMs or 650
      enterBlendOverride = nil
      RenderScriptCams(true, blend > 0, blend, true, true)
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

---@param alreadyCovered? boolean an exit wipe is already covering the screen
local function closeCinematic(alreadyCovered)
  if not active then return end

  -- Keep the loops alive (controls disabled, input swallowed) until the wipe
  -- covers the screen, then tear everything down behind it
  busy = true
  local covered = alreadyCovered or playWipeAndWaitForCover()

  active = false
  busy = false
  EnableAllControlActions(0) -- clear this frame's disables immediately

  -- Never leave NUI focus or the actions drawer behind
  if mode == "modal" then SetNuiFocus(false, false) end
  mode = "browse"
  actionItems = {}
  actionIndex = 1

  deletePreview()
  restorePlayerPosition()
  originalPos = nil
  exitPrivateBucket()

  stopScreenEffects()
  stopShowroom()
  stopHudHide()
  sendOverlay("nexdev_garages:nui:cinematic-close")

  if covered then
    -- The wipe hides the transition — hard cut back to gameplay
    RenderScriptCams(false, false, 0, true, true)
  else
    RenderScriptCams(false, true, cinematicConfig().transitionMs or 650, true, true)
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

  local resp = lib.callback.await("nexdev_garages:server:vehicle-takeout", false, entry.ui.plate, garageId)
  if not resp or not resp.ok then
    if resp and resp.notice then Nex.Bridge.Client.Notify(resp.notice, "error") end
    busy = false
    return
  end

  -- Sweep the wipe across, then tear the cinematic down COMPLETELY before
  -- spawning: the real takeout runs exactly like the classic flow — clean
  -- ped state, no frozen preview, no script cam, no cinematic loops
  local covered = playWipeAndWaitForCover()
  closeCinematic(covered)

  -- Let the eject/teleport/loop-shutdown settle for a few frames (all behind
  -- the wipe) — warping the ped in the same frame it left the deleted preview
  -- leaves a broken in-vehicle task that eats the accelerate input
  Wait(200)

  local spawned = SpawnOwnedVehicle(resp.row, points, resp.origin or "personal")
  if not spawned then
    TriggerServerEvent("nexdev_garages:server:vehicle-takeout-failed", entry.ui.plate, garageId)
    return Nex.Bridge.Client.Notify(Locale.vehicleStoreError, "error")
  end

  TriggerServerEvent("nexdev_garages:server:vehicle-takeout-done", entry.ui.plate)

  -- Belt and braces: assert a clean driver-seat state with the instant
  -- native (no task involved) and re-assert the engine
  if not Nex.Config.Spawning.dontPutPlayerInVehicle then
    Wait(100)
    if GetPedInVehicleSeat(spawned, -1) ~= cache.ped then
      ClearPedTasksImmediately(cache.ped)
      SetPedIntoVehicle(cache.ped, spawned, -1)
    end
    SetVehicleEngineOn(spawned, true, true, false)
  end

  TriggerEvent("nexdev_garages:client:TakeOutVehicle:config", spawned, resp.row, resp.origin or "personal")
end

--
-- Actions bar: every management feature from the classic panel, natively
-- inside the cinematic. UP opens the button bar across the top of the screen,
-- LEFT/RIGHT navigate, ENTER runs the selected action. Instant actions
-- (pin / repair / track / go inside) execute in place; input actions
-- (transfer / share / sell / rename) hand NUI focus to the regular themed
-- modals over the cinematic scene, then return here.
--

local function transfersUiPayload()
  local allowed = currentGarageType == "personal" or currentGarageType == "private"
  return {
    betweenGarages = Nex.Config.Transfers.betweenGarages and allowed or false,
    betweenPlayers = Nex.Config.Transfers.betweenPlayers and allowed or false,
    cost = Nex.Config.Transfers.garageCost or 0,
  }
end

---@param entry table { row, ui }
---@return table items { { id, label, cost? }, ... }
local function buildActions(entry)
  local features = Nex.Config.Features or {}
  local transfers = transfersUiPayload()
  local ui = entry.ui
  local items = {}

  if ui.canPin and features.pins and features.pins.enabled ~= false then
    items[#items + 1] = { id = "pin", label = ui.pinned and Locale.unpinVehicle or Locale.pinVehicle }
  end
  if ui.canRepair and features.repair and features.repair.enabled ~= false then
    items[#items + 1] = { id = "repair", label = Locale.repairVehicle, cost = ui.repairCost }
  end
  if ui.state == "out" and features.trackBlip and features.trackBlip.enabled ~= false then
    items[#items + 1] = { id = "track", label = Locale.track }
  end
  if ui.state == "here" and ui.canTransfer and (transfers.betweenGarages or transfers.betweenPlayers) then
    items[#items + 1] = { id = "transfer", label = Locale.vehicleTransfer }
  end
  if ui.canShare and features.sharedAccess and features.sharedAccess.enabled ~= false then
    items[#items + 1] = { id = "share", label = Locale.shareVehicle }
  end
  if ui.state == "here" and ui.canSell and features.sellVehicle and features.sellVehicle.enabled ~= false then
    items[#items + 1] = { id = "sell", label = Locale.sellVehicle }
  end
  if ui.canRename then
    items[#items + 1] = { id = "rename", label = Locale.renameVehicle }
  end
  if canGoInside then
    items[#items + 1] = { id = "goInside", label = Locale.goInside }
  end

  return items
end

local function sendActionsOverlay()
  sendOverlay("nexdev_garages:nui:cinematic-actions", { open = true, items = actionItems, selected = actionIndex })
end

local function closeActionsDrawer()
  mode = "browse"
  sendOverlay("nexdev_garages:nui:cinematic-actions", { open = false })
end

local function openActionsDrawer()
  local entry = list[index]
  if not entry then return end

  actionItems = buildActions(entry)
  if #actionItems == 0 then return end

  actionIndex = 1
  mode = "actions"
  sendActionsOverlay()
end

---@param step integer 1 | -1
local function moveActionSelection(step)
  if #actionItems == 0 then return end
  actionIndex = actionIndex + step
  if actionIndex > #actionItems then actionIndex = 1 end
  if actionIndex < 1 then actionIndex = #actionItems end
  sendActionsOverlay()
end

-- Re-fetch the garage after an action so names, condition, shares and
-- ownership are always current; keeps the same vehicle selected when it is
-- still here, closes cleanly when the garage emptied out
local function refreshList()
  if not active then return end

  local result = lib.callback.await("nexdev_garages:server:menu-fetch", false, currentGarageId)
  local entries = buildEntries(result and result.vehicles or {})

  if #entries == 0 then
    return closeCinematic()
  end

  local currentPlate = list[index] and list[index].ui.plate
  list = entries
  index = 1
  for i, entry in ipairs(entries) do
    if entry.ui.plate == currentPlate then
      index = i
      break
    end
  end

  deletePreview()
  if not showIndex(index, 1, 0) then
    closeCinematic()
  end
end

---@param kind "transfer" | "share" | "sell" | "rename"
---@param entry table { row, ui }
local function openActionModal(kind, entry)
  mode = "modal"
  sendOverlay("nexdev_garages:nui:cinematic-actions", { open = false })

  local payload = {
    kind = kind,
    vehicle = entry.ui,
    garageId = currentGarageId,
    transfers = transfersUiPayload(),
  }
  if uiCtx then
    payload.locale = uiCtx.locale
    payload.format = uiCtx.format
    payload.ui = uiCtx.ui
  end

  sendOverlay("nexdev_garages:nui:cinematic-modal", payload)
  SetNuiFocus(true, true)
end

local function runAction()
  local entry = list[index]
  local item = actionItems[actionIndex]
  if not entry or not item then return end

  if item.id == "pin" then
    busy = true
    local resp = lib.callback.await("nexdev_garages:server:vehicle-pin", false, entry.ui.plate, not entry.ui.pinned)
    busy = false
    if resp and resp.ok then
      entry.ui.pinned = resp.pinned == true
      actionItems = buildActions(entry)
      if actionIndex > #actionItems then actionIndex = #actionItems end
      sendActionsOverlay()
    elseif resp and resp.notice then
      Nex.Bridge.Client.Notify(resp.notice, "error")
    end
  elseif item.id == "repair" then
    busy = true
    local resp = lib.callback.await("nexdev_garages:server:vehicle-repair", false, entry.ui.plate)
    busy = false
    if resp and resp.notice then
      Nex.Bridge.Client.Notify(resp.notice, resp.ok and "success" or "error")
    end
    if resp and resp.ok then
      closeActionsDrawer()
      refreshList() -- respawn the preview so the repaired body is visible
    end
  elseif item.id == "track" then
    busy = true
    TrackVehicleBlip(entry.ui.plate)
    busy = false
  elseif item.id == "goInside" then
    local garageId = currentGarageId
    closeCinematic()
    EnterGarageInterior(garageId)
  elseif item.id == "transfer" or item.id == "share" or item.id == "sell" or item.id == "rename" then
    openActionModal(item.id, entry)
  end
end

-- The overlay posts this when an action modal closes (done or cancelled)
RegisterNUICallback("nexdev_garages:nui:cinematic-modal-closed", function(_, cb)
  cb({})
  SetNuiFocus(false, false)
  if not active then return end
  mode = "browse"
  busy = false
  refreshList()
end)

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
      if not busy and mode ~= "modal" then
        if mode == "browse" then
          if IsDisabledControlJustPressed(0, 174) then -- LEFT
            busy = true
            showIndex(index - 1, -1, cinematicConfig().switchMs or 350)
            busy = false
          elseif IsDisabledControlJustPressed(0, 175) then -- RIGHT
            busy = true
            showIndex(index + 1, 1, cinematicConfig().switchMs or 350)
            busy = false
          elseif IsDisabledControlJustPressed(0, 172) then -- UP
            openActionsDrawer()
          elseif IsDisabledControlJustPressed(0, 191) or IsDisabledControlJustPressed(0, 38) then -- ENTER / E
            -- An error mid-takeout must never leave the cinematic half-open
            -- (stuck controls, dead store prompt) — always tear down
            local ok, err = pcall(confirmTakeout)
            if not ok then
              debugPrint("cinematic: confirm takeout failed:", err)
              pcall(closeCinematic)
            end
          elseif IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then -- BACKSPACE / ESC
            closeCinematic()
          end
        elseif mode == "actions" then
          -- The actions bar is horizontal (top of the screen) — LEFT/RIGHT
          -- move the selection; UP/DOWN still work for muscle memory
          if IsDisabledControlJustPressed(0, 174) or IsDisabledControlJustPressed(0, 172) then -- LEFT / UP
            moveActionSelection(-1)
          elseif IsDisabledControlJustPressed(0, 175) or IsDisabledControlJustPressed(0, 173) then -- RIGHT / DOWN
            moveActionSelection(1)
          elseif IsDisabledControlJustPressed(0, 191) or IsDisabledControlJustPressed(0, 38) then -- ENTER / E
            local ok, err = pcall(runAction)
            if not ok then
              debugPrint("cinematic: action failed:", err)
              pcall(closeCinematic)
            end
          elseif IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then -- BACKSPACE / ESC
            closeActionsDrawer()
          end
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
  local entries = buildEntries(rows)
  if #entries == 0 then
    return false
  end

  spawnPoint = FindFreeSpawnPoint(garage.spawn)
  spawnCandidates = garage.spawn
  list = entries
  index = 1
  currentGarageId = garageId
  currentGarageType = garage.garageType or "personal"
  canGoInside = computeCanGoInside(garage)
  uiCtx = ctx
  mode = "browse"
  actionItems = {}
  actionIndex = 1

  -- Entry wipe: the panel covers the screen, we set everything up behind it,
  -- and the reveal lands straight on the cinematic shot (hard camera cut
  -- instead of a visible blend)
  if playWipeAndWaitForCover() then
    enterBlendOverride = 0
  end

  local pedCoords = GetEntityCoords(cache.ped)
  originalPos = vector3(pedCoords.x, pedCoords.y, pedCoords.z)
  originalHeading = GetEntityHeading(cache.ped)

  Nex.Bridge.Client.HideTextUI()
  active = true
  busy = false
  enterPrivateBucket()
  startScreenEffects()
  startHudHide()
  startDofLoop()
  startShowroom()

  if not showIndex(1, 1, 0) then
    closeCinematic()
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
  ClearTimecycleModifier()
  stopHudHide()
  RenderScriptCams(false, false, 0, true, true)
  DestroyAllCams(true)
end)
