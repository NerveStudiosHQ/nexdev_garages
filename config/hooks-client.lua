--
-- NEX.dev Garages — client hooks
-- Drop your own code into these events/callbacks to integrate other resources.
--

---@param vehicle integer Vehicle entity
---@param vehicleDbData table Vehicle row from the database
---@param type "personal" | "job" | "gang"
RegisterNetEvent("nexdev_garages:client:InsertVehicle:config", function(vehicle, vehicleDbData, type)
  -- Runs when the player stores their vehicle (after all ownership checks pass)
end)

---@param vehicle integer Vehicle entity
RegisterNetEvent("nexdev_garages:client:ImpoundVehicle:config", function(vehicle)
  -- Runs just before the vehicle is marked impounded and the entity is deleted
end)

---@param vehicle integer Vehicle entity
---@param vehicleDbData table Vehicle row from the database
---@param type "personal" | "job" | "gang"
RegisterNetEvent("nexdev_garages:client:TakeOutVehicle:config", function(vehicle, vehicleDbData, type)
  -- Runs after a vehicle has been taken out of a garage
end)

---@param plate string
---@param newOwnerPlayerId integer
RegisterNetEvent("nexdev_garages:client:TransferVehicle:config", function(plate, newOwnerPlayerId)
  -- Runs when a vehicle is transferred to another player
end)

-- Return cb(false) to block storing a vehicle
---@param vehicle integer Vehicle entity
---@param plate string
---@param garageId string
---@param vehicleDbData table Vehicle row from the database
---@param props table Vehicle properties
---@param fuel integer Fuel level
---@param body integer Body health
---@param engine integer Engine health
---@param damageModel table Damage model
RegisterNetEvent("nexdev_garages:client:insert-vehicle-verification", function(vehicle, plate, garageId, vehicleDbData, props, fuel, body, engine, damageModel, cb)
  cb(true)
end)

-- Return false to block taking a vehicle out
---@param plate string
---@param vehicleDbData table Vehicle row from the database
---@param garageId string
lib.callback.register("nexdev_garages:client:takeout-vehicle-verification", function(plate, vehicleDbData, garageId)
  return true
end)

-- Fired when the cinematic garage browser opens/closes (visible = true restores HUD)
---@param visible boolean
RegisterNetEvent("nexdev_garages:client:cinematic-hud", function(visible)
  -- Hook point for custom HUD resources, e.g. exports["my-hud"]:SetVisible(visible)
end)

-- Return false to block a player-to-player transfer
---@param fromPlayerSrc integer
---@param toPlayerSrc integer
---@param plate string
---@return boolean allowTransfer
lib.callback.register("nexdev_garages:client:transfer-vehicle-verification", function(fromPlayerSrc, toPlayerSrc, plate)
  return true
end)

-- Return false to block a garage-to-garage transfer
---@param currentGarageId string
---@param fromGarageId string
---@param toGarageId string
---@param plate string
---@return boolean allowTransfer
lib.callback.register("nexdev_garages:client:transfer-garage-verification", function(currentGarageId, fromGarageId, toGarageId, plate)
  return true
end)
