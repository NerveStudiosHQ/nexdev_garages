--
-- NEX.dev Garages — private garages: admin/realestate UI flows.
--

-- Server verified permissions for the command and sends us the data
RegisterNetEvent("nexdev_garages:client:private-show", function(garages, players)
  OpenNui("nexdev_garages:nui:open-private-garages", {
    garages = garages or {},
    players = players or {}
  })
end)

---@param body table form payload from the UI
---@param isUpdate boolean
---@param cb function
function PrivGarageSave(body, isUpdate, cb)
  local name = tostring(body.name or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if not Nex.Bridge.Client.RejectFilteredText(name ~= "" and name or nil, cb) then
    return
  end

  local coords = body.coords
  if coords == "current" or not coords then
    local pedCoords = GetEntityCoords(cache.ped)
    coords = {
      x = round(pedCoords.x, 2),
      y = round(pedCoords.y, 2),
      z = round(pedCoords.z, 2),
      h = round(GetEntityHeading(cache.ped), 1)
    }
  end

  local resp = lib.callback.await("nexdev_garages:server:private-save", false, {
    id = isUpdate and body.id or nil,
    name = body.name,
    type = body.type or "car",
    distance = tonumber(body.distance) or 10,
    coords = coords,
    owners = body.owners or {}
  })

  if Nex.Bridge.Client.FinishNuiIfFiltered(resp, cb) then return end

  cb(resp or { ok = false })
end

---@param id number
---@param cb function
function PrivGarageDelete(id, cb)
  local resp = lib.callback.await("nexdev_garages:server:private-delete", false, id)
  cb(resp or { ok = false })
end
