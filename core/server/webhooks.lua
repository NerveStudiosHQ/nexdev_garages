--
-- NEX Garages — Discord webhooks
-- Paste your webhook URLs below to enable logging per category.
--

Nex.Webhooks = {
  VehicleTakeOutAndInsert = "",
  VehiclePlayerTransfer = "",
  VehicleGarageTransfer = "",
  Impound = "",
  PrivateGarages = "",
  CustomGarages = "",
}

--[[
  EXAMPLE WEBHOOK CALL

  sendWebhook(src, Nex.Webhooks.VehicleTakeOutAndInsert, "Webhook Title", "success", {
    { key = "Data fields", value = "Data value" },
    { key = "Data fields 2", value = "Data value 2" }
  })
]]--

function sendWebhook(playerId, webhookUrl, title, type, data)
  if not webhookUrl or webhookUrl == "" then return end

  local identifier = Nex.Bridge.Server.GetPlayerIdentifier(playerId)
  if not identifier then return false end

  local color = 0xff6700
  if type == "success" then color = 0x2ecc71 end
  if type == "danger" then color = 0xe74c3c end

  local player = Nex.Bridge.Server.GetPlayerInfo(playerId)
  if not player then return false end

  local fields = {
    {
      name = "Player",
      value = string.format("%s (%s)", player.name, identifier),
      inline = false
    }
  }
  for _, row in pairs(data) do
    fields[#fields + 1] = {
      name = row.key,
      value = tostring(row.value),
      inline = true
    }
  end

  local body = {
    username = "NEX Garages",
    avatar_url = "",
    content = "",
    embeds = {
      {
        type = "rich",
        title = title,
        description = "",
        color = color,
        fields = fields
      }
    }
  }

  PerformHttpRequest(
    webhookUrl,
    function(err, text, header) end,
    "POST",
    json.encode(body),
    { ["Content-Type"] = "application/json" }
  )
end
