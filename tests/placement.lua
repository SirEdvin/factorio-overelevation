-- Native client: Ctrl+J with supplied splitter, Ctrl+Up, click twice,
-- Q, then repeat. No test hooks in the production planner.
local function check_stock(p, paid)
  local inv = p.get_main_inventory()
  local n = paid and 1 or 0
  assert(inv.get_item_count('oe-support') == 1-n and inv.get_item_count('oe-ramp') == 1-n)
  assert(inv.get_item_count('transport-belt') == 3-3*n)
  local cursor = p.cursor_stack
  local held = cursor.valid_for_read and cursor.name == 'splitter' and cursor.count or 0
  assert(inv.get_item_count('splitter') + held == 2-n)
  assert(p.surface.count_entities_filtered{type = {'simple-entity-with-owner','container'}, force = p.force} == n*6)
  assert(p.surface.count_entities_filtered{name = {'entity-ghost','item-request-proxy','item-on-ground'}} == 0)
  assert(storage.neighbour.valid and storage.neighbour.get_transport_line(1).get_item_count() == 1)
end

local function setup(p)
  local s = p.surface
  p.game_view_settings.show_entity_info = false
  s.always_day = true
  p.zoom = 1
  local tiles = {}
  for x = -12, 12 do
    for y = -8, 8 do tiles[#tiles+1] = {name = 'grass-1', position = {x,y}} end
  end
  s.set_tiles(tiles)
  for _, e in pairs(s.find_entities_filtered{area = {{-12,-8},{13,9}}, force = 'neutral'}) do e.destroy() end
  assert(p.teleport({-.5,.5}))
  p.force.technologies['oe-elevation-1'].research_recursive()
  game.create_force('peer').technologies['oe-elevation-2'].research_recursive()
  local inv = p.get_main_inventory()
  inv.clear()
  assert(inv.insert{name = 'steel-plate', count = 6} == 6)
  assert(inv.insert{name = 'iron-gear-wheel', count = 6} == 6)
  assert(p.begin_crafting{recipe = 'oe-support', count = 1} == 1)
  assert(p.begin_crafting{recipe = 'oe-ramp', count = 1} == 1)
  assert(inv.insert{name = 'transport-belt', count = 3} == 3)
  assert(p.cursor_stack.set_stack{name = 'splitter', count = 2})
  storage.neighbour = assert(s.create_entity{name = 'transport-belt', force = p.force, position = {3.5, .5}})
  assert(storage.neighbour.get_transport_line(1).insert_at_back('iron-plate'))
  storage.began, storage.clicks = game.tick, 0
end

script.on_event(defines.events.on_player_selected_area, function(event)
  assert(event.item == 'oe-planner')
  storage.clicks = storage.clicks+1
  log('OE_CLICK ' .. storage.clicks)
end)

return function(p)
  if not p then return end
  if not storage.began then setup(p); return end
  if not storage.ready and game.tick > storage.began+150 then
    check_stock(p, false)
    assert(p.get_main_inventory().get_item_count('steel-plate') == 0)
    storage.ready = true
    log('OE_READY')
  end
  if not storage.ready then return end
  local frame = p.gui.left['oe-preview']
  if frame and frame.status.caption[1] == 'oe.locked' then
    assert(tonumber(frame.status.caption[2]) == 2)
    if not storage.locked then storage.locked = true; log('OE_LOCKED') end
  end
  if storage.clicks <= 2 then check_stock(p, false) end
  if storage.clicks == 2 and not frame and not storage.unlocked then
    assert(storage.locked and p.cursor_stack.valid_for_read and p.cursor_stack.name == 'splitter')
    p.force.technologies['oe-elevation-2'].research_recursive()
    storage.unlocked = true
    log('OE_UNLOCKED')
  elseif storage.unlocked and frame and frame.status.caption[1] == 'oe.confirm' and tonumber(frame.status.caption[3]) == 2 then
    if not storage.retry then storage.retry = true; log('OE_RETRY') end
  elseif storage.clicks >= 3 and not frame then
    assert(storage.retry)
    check_stock(p, true)
    assert(p.surface.count_entities_filtered{name = 'oe-part-1-2-splitter'} == 1)
    assert(p.surface.count_entities_filtered{name = 'oe-part-1-2-transport-belt'} == 3)
    return true
  end
end
