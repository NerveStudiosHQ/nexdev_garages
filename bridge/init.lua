--
-- NEX.dev Garages — framework bridge bootstrap (shared)
-- Detects the running framework and records which tables/columns to use.
--

QBCore, ESX = nil, nil

Nex.Bridge = {
  Client = {},
  Server = {},
}

local FRAMEWORKS = {
  {
    name = "Qbox",
    resource = "qbx_core",
    vehiclesTable = "player_vehicles",
    idColumn = "citizenid",
    propsColumn = "mods",
    playersTable = "players",
    playersIdColumn = "citizenid",
  },
  {
    name = "QBCore",
    resource = "qb-core",
    vehiclesTable = "player_vehicles",
    idColumn = "citizenid",
    propsColumn = "mods",
    playersTable = "players",
    playersIdColumn = "citizenid",
    setup = function()
      QBCore = exports["qb-core"]:GetCoreObject()
    end,
  },
  {
    name = "ESX",
    resource = "es_extended",
    vehiclesTable = "owned_vehicles",
    idColumn = "owner",
    propsColumn = "vehicle",
    playersTable = "users",
    playersIdColumn = "identifier",
    setup = function()
      ESX = exports["es_extended"]:getSharedObject()
    end,
  },
}

local function resolveFramework()
  for _, fw in ipairs(FRAMEWORKS) do
    local forced = Nex.Config.Framework == fw.name
    local detected = Nex.Config.Framework == "auto" and GetResourceState(fw.resource) == "started"
    if forced or detected then
      return fw
    end
  end
  return nil
end

local framework = resolveFramework()
if not framework then
  error("[nexdev_garages] Set Nex.Config.Framework to \"QBCore\", \"Qbox\" or \"ESX\"!")
end

if framework.setup then framework.setup() end

Nex.Config.Framework = framework.name
Nex.Bridge.VehiclesTable = framework.vehiclesTable
Nex.Bridge.PlayerIdentifier = framework.idColumn
Nex.Bridge.VehProps = framework.propsColumn
Nex.Bridge.PlayersTable = framework.playersTable
Nex.Bridge.PlayersTableId = framework.playersIdColumn
