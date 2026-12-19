local UDP_PORT = 43821
local PROTOCOL = "FBL1"

local function send(player, message)
  if type(helpers.send_udp) ~= "function" then return false end
  local ok = pcall(helpers.send_udp, UDP_PORT, message, player.index)
  return ok
end

local function send_research(player, event)
  send(player, string.format("%s|R|%d|%d|%s", PROTOCOL, player.index,
    event.tick, event.name))
end

script.on_event(defines.events.on_research_finished, function(e)
  storage.research_events = storage.research_events or {}
  local event = {tick = game.tick, name = e.research.name, expires = game.tick + 180}
  for _, player in pairs(e.research.force.connected_players) do
    event.player = player.index
    send_research(player, event)
    table.insert(storage.research_events, {
      tick = event.tick, name = event.name, expires = event.expires,
      player = player.index
    })
  end
end)

local function red_alert(player)
  local a = defines.alert_type
  for _, kind in ipairs({a.entity_under_attack, a.entity_destroyed,
      a.expansion_base_built}) do
    if player.is_alert_enabled(kind) then
      for _, group in pairs(player.get_alerts{type = kind}) do
        if group[kind] and next(group[kind]) then return 1 end
      end
    end
  end
  return 0
end

script.on_nth_tick(12, function(e)
  storage.characters = storage.characters or {}
  storage.research_events = storage.research_events or {}

  for i = #storage.research_events, 1, -1 do
    local event = storage.research_events[i]
    if e.tick <= event.expires then
      local player = game.get_player(event.player)
      if player and player.connected then send_research(player, event) end
    else
      table.remove(storage.research_events, i)
    end
  end

  for _, player in pairs(game.connected_players) do
    local health, shield = -1, -1
    -- Remote view can change the player's inventory context. Keep the
    -- physical character reference only while it still belongs to this user.
    local character = player.character
    if not character and player.controller_type == defines.controllers.remote
        and player.physical_controller_type == defines.controllers.character then
      local previous = storage.characters[player.index]
      if previous and previous.valid and previous.surface == player.physical_surface
          and (not previous.player or previous.player == player) then
        character = previous
      end
    end
    storage.characters[player.index] = character

    if character and character.valid then
      health = character.get_health_ratio() or -1
      local inventory = character.get_inventory(defines.inventory.character_armor)
      if inventory and inventory[1] and inventory[1].valid_for_read then
        local grid = inventory[1].grid
        if grid and grid.max_shield > 0 then
          shield = grid.shield / grid.max_shield
        end
      end
    end

    local message = string.format("%s|S|%d|%d|%.5f|%.5f|%d", PROTOCOL,
      player.index, e.tick, health, shield, red_alert(player))
    send(player, message)
  end
end)
