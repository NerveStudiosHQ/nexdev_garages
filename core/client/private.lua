--
-- NEX Garages — private garages: admin/realestate UI flows.
--

-- Server verified permissions for the command and sends us the data
RegisterNetEvent("nex_garages:client:open-private-garages", function(garages, players)
  OpenNui("nex:openPrivateGarages", {
    garages = garages or {},
    players = players or {}
  })
end)

---@param body table form payload from the UI
---@param isUpdate boolean
---@param cb function
function PrivGarageSave(body, isUpdate, cb)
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

  local resp = lib.callback.await("nex_garages:server:priv-garage-save", false, {
    id = isUpdate and body.id or nil,
    name = body.name,
    type = body.type or "car",
    distance = tonumber(body.distance) or 10,
    coords = coords,
    owners = body.owners or {}
  })

  cb(resp or { ok = false })
end

---@param id number
---@param cb function
function PrivGarageDelete(id, cb)
  local resp = lib.callback.await("nex_garages:server:priv-garage-delete", false, id)
  cb(resp or { ok = false })
end
