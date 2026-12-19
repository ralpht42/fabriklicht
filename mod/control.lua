local function emit(p, line)
  helpers.write_file("fabriklicht.txt", line.."\n", true, p.index)
end
script.on_event(defines.events.on_research_finished,function(e)
  for _,p in pairs(e.research.force.connected_players) do emit(p,"T") end
end)
local function red_alert(player)
  local a=defines.alert_type
  for _,kind in ipairs({a.entity_under_attack,a.entity_destroyed,a.expansion_base_built}) do
    if player.is_alert_enabled(kind) then
      for _,group in pairs(player.get_alerts{type=kind}) do
        if group[kind] and next(group[kind]) then return 1 end
      end
    end
  end
  return 0
end
script.on_nth_tick(12,function(e)
  for _,p in pairs(game.connected_players) do
    local h,s=-1,-1
    -- Remote view can change the player's inventory context. Keep the
    -- physical character reference only while it still belongs to this user.
    storage.characters=storage.characters or {}
    local c=p.character
    if not c and p.controller_type==defines.controllers.remote
        and p.physical_controller_type==defines.controllers.character then
      local previous=storage.characters[p.index]
      if previous and previous.valid and previous.surface==p.physical_surface
          and (not previous.player or previous.player==p) then
        c=previous
      end
    end
    storage.characters[p.index]=c
    if c and c.valid then
      h=c.get_health_ratio() or -1
      local inv=c.get_inventory(defines.inventory.character_armor)
      if inv and inv[1] and inv[1].valid_for_read then
        local g=inv[1].grid
        if g and g.max_shield>0 then s=g.shield/g.max_shield end
      end
    end
    helpers.write_file("fabriklicht-state.txt",h.." "..s.." "..e.tick.." "..red_alert(p),false,p.index)
  end
end)
