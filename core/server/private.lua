--
-- NEX Garages — private garages: admin/realestate command + CRUD callbacks.
--

---@param src integer
---@return boolean
local function canManagePrivateGarages(src)
  if Nex.Bridge.Server.IsAdmin(src) then return true end

  local job = Nex.Bridge.Server.GetPlayerJob(src)
  return job and tableContains(Nex.Config.PrivateGarages.jobRestriction or {}, job.name) or false
end

local function privGaragesArray()
  local list = {}
  for _, garage in pairs(Nex.PrivateGarages) do
    list[#list + 1] = garage
  end
  table.sort(list, function(a, b) return a.id < b.id end)
  return list
end

local function onlinePlayersPayload()
  local players = {}
  for _, player in ipairs(Nex.Bridge.Server.GetPlayers()) do
    players[#players + 1] = {
      id = player.id,
      identifier = player.identifier,
      name = player.name or ("ID " .. player.id)
    }
  end
  return players
end

RegisterCommand(Nex.Config.PrivateGarages.command or "privategarages", function(source)
  local src = source
  if src <= 0 then return end

  if not canManagePrivateGarages(src) then
    return Nex.Bridge.Server.Notify(src, Locale.commandPermissionsError, "error")
  end

  TriggerClientEvent("nexdev_garages:client:open-private-garages", src, privGaragesArray(), onlinePlayersPayload())
end, false)

---@param name string
---@param excludeId? number
---@return boolean
local function garageNameTaken(name, excludeId)
  if Nex.Garages[name] then return true end
  for _, garage in pairs(Nex.PrivateGarages) do
    if garage.name == name and garage.id ~= excludeId then return true end
  end
  return false
end

lib.callback.register("nexdev_garages:server:priv-garage-save", function(src, data)
  if not canManagePrivateGarages(src) then
    return { ok = false, notice = Locale.commandPermissionsError }
  end

  local name = tostring(data.name or ""):sub(1, 100)
  if name == "" then return { ok = false } end

  if Nex.ContainsBlacklistedWord(name) then
    return { ok = false, notice = Locale.blacklistedWordError }
  end

  if garageNameTaken(name, data.id) then
    return { ok = false, notice = Locale.garageNameExistsError }
  end

  local coords = data.coords or {}
  local owners = {}
  for _, owner in ipairs(data.owners or {}) do
    if owner.identifier then
      owners[#owners + 1] = { identifier = owner.identifier, name = owner.name or "" }
    end
  end

  local vehicleType = data.type
  if vehicleType ~= "car" and vehicleType ~= "air" and vehicleType ~= "sea" then vehicleType = "car" end

  if data.id then
    MySQL.update.await(
      "UPDATE player_priv_garages SET owners = ?, name = ?, type = ?, x = ?, y = ?, z = ?, h = ?, distance = ? WHERE id = ?",
      { json.encode(owners), name, vehicleType, coords.x, coords.y, coords.z, coords.h, data.distance or 10, data.id }
    )
  else
    MySQL.insert.await(
      "INSERT INTO player_priv_garages (owners, name, type, x, y, z, h, distance) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
      { json.encode(owners), name, vehicleType, coords.x, coords.y, coords.z, coords.h, data.distance or 10 }
    )
  end

  LoadPrivateGarages()
  TriggerClientEvent("nexdev_garages:client:update-blips-text-uis", -1)

  sendWebhook(src, Nex.Webhooks.PrivateGarages, data.id and "Private Garage Updated" or "Private Garage Created", "success", {
    { key = "Name", value = name },
    { key = "Owners", value = #owners }
  })

  return { ok = true, garages = privGaragesArray() }
end)

lib.callback.register("nexdev_garages:server:priv-garage-delete", function(src, id)
  if not canManagePrivateGarages(src) then
    return { ok = false, notice = Locale.commandPermissionsError }
  end

  local garage = Nex.PrivateGarages[tonumber(id)]
  if not garage then return { ok = false } end

  MySQL.update.await("DELETE FROM player_priv_garages WHERE id = ?", { garage.id })

  LoadPrivateGarages()
  TriggerClientEvent("nexdev_garages:client:update-blips-text-uis", -1)

  sendWebhook(src, Nex.Webhooks.PrivateGarages, "Private Garage Deleted", "danger", {
    { key = "Name", value = garage.name }
  })

  return { ok = true, garages = privGaragesArray() }
end)
