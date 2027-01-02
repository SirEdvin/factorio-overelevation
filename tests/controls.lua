-- Try a cursor-only selector and level lookup, independent of hover priority.
local tool = 'oe-test-planner'
local function preview(p)
  local t = storage.plan
  if t.line then t.line.destroy(); t.tip.destroy() end
  local a = storage.tower[t.level].position
  assert(not p.selected, 'Preview must not target an existing entity for native rotation')
  local x, y = a.x, a.y - (t.level - 2) * 0.33
  local dx, dy = t.dx, t.dy
  local tip = {x + dx * 3, y + dy * 3}
  local color = {0, 1, 1}
  t.line = rendering.draw_line{surface = p.surface, from = {x,y}, to = tip, width = 4, color = color}
  t.tip = rendering.draw_line{surface = p.surface, from = tip, width = 4, color = color,
    to = {tip[1] - dy * t.side, tip[2] + dx * t.side}}
  log('OE_PREVIEW level=' .. t.level .. ' dx=' .. dx .. ' dy=' .. dy .. ' side=' .. t.side)
end

script.on_event('oe-test-plan', function(event)
  local p = game.get_player(event.player_index)
  local cursor = p.cursor_stack
  assert(not storage.plan and cursor.valid_for_read and cursor.name == 'transport-belt')
  assert(p.clear_cursor())
  assert(cursor.set_stack{name = tool, count = 1})
  -- Linked R also rotates the hovered entity unless ordinary hover is suspended.
  storage.plan = {level = 1, dx = 1, dy = 0, side = 1, picked = {},
    hover = p.game_view_settings.update_entity_selection}
  p.game_view_settings.update_entity_selection = false
  p.clear_selected_entity()
  preview(p)
end)

for _, key in ipairs{'up', 'down', 'rotate', 'flip-horizontal', 'flip-vertical'} do
  script.on_event('oe-test-' .. key, function(event)
    local t = storage.plan
    if not t then return end
    if key == 'up' then t.level = math.min(3, t.level + 1)
    elseif key == 'down' then t.level = math.max(1, t.level - 1)
    elseif key == 'rotate' then t.dx, t.dy = -t.dy, t.dx
    else
      if key == 'flip-horizontal' then t.dx = -t.dx else t.dy = -t.dy end
      t.side = -t.side
    end
    preview(game.get_player(event.player_index))
  end)
end

script.on_event(defines.events.on_player_selected_area, function(event)
  assert(event.item == tool)
  local t = storage.plan
  local pos = {math.floor(event.position.x) + 0.5, math.floor(event.position.y) + 0.5}
  local e = event.surface.find_entity('oe-test-target-' .. t.level, pos)
  assert(e == storage.tower[t.level] and t.line.valid and t.tip.valid)
  t.picked[t.level] = true
  log('OE_PICKED ' .. t.level)
end)

script.on_event(defines.events.on_player_cursor_stack_changed, function(event)
  local t = storage.plan
  if not t then return end
  local p = game.get_player(event.player_index)
  local cursor = p.cursor_stack
  if cursor.valid_for_read then return end
  assert(t.picked[1] and t.picked[2] and t.picked[3] and t.level == 2)
  assert(t.dx == 0 and t.dy == 1 and t.side == -1)
  t.line.destroy(); t.tip.destroy()
  p.game_view_settings.update_entity_selection = t.hover
  storage.hover = t.hover
  storage.plan = nil
  local source = p.get_main_inventory().find_item_stack('transport-belt')
  assert(source and cursor.swap_stack(source))
  storage.cancelled = game.tick
end)

return function(p)
  if not p then return end
  if not storage.tower then
    p.surface.always_day = true
    p.game_view_settings.show_entity_info = false
    p.zoom = 1
    assert(p.teleport({-0.5,0.5}))
    storage.tower = {}
    for i = 1, 3 do
      storage.tower[i] = assert(p.surface.create_entity{name = 'oe-test-target-' .. i,
        position = {3.5,0.5}, force = 'player', direction = defines.direction.north})
    end
    assert(p.cursor_stack.set_stack{name = 'transport-belt', count = 7})
    storage.initial = p.get_main_inventory().get_item_count('transport-belt')
    log('OE_READY')
  end
  if storage.cancelled and game.tick > storage.cancelled + 15 then
    assert(p.game_view_settings.update_entity_selection == storage.hover)
    for _, e in ipairs(storage.tower) do assert(e.valid and e.direction == defines.direction.north) end
    assert(p.cursor_stack.valid_for_read and p.cursor_stack.name == 'transport-belt' and p.cursor_stack.count == 7)
    assert(p.get_main_inventory().get_item_count('transport-belt') == storage.initial)
    rendering.draw_circle{surface = p.surface, target = storage.tower[2], radius = 0.6,
      color = {0,1,0}, width = 3, filled = false}
    return true
  end
end
