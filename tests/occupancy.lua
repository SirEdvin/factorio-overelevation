-- Probe only: a rotatable combinator stands in for a support, not a carrier.
local east, north = defines.direction.east, defines.direction.north
local function args(level, kind, x, y, direction)
  local name = level == 0 and kind or 'oe-test-deck-' .. level .. '-' .. kind
  return {name = name, position = {x + 0.5, y + 0.5}, direction = direction or north, force = 'player'}
end

local function setup(player)
  local surface = player.surface
  surface.always_day = true
  player.game_view_settings.show_entity_info = false
  player.zoom = 1
  local tiles = {}
  for x = -14, 14 do
    for y = -10, 10 do tiles[#tiles + 1] = {name = 'grass-1', position = {x, y}} end
  end
  surface.set_tiles(tiles)
  for _, e in pairs(surface.find_entities_filtered{area = {{-14,-10},{15,11}}, force = 'neutral'}) do
    e.destroy()
  end
  assert(player.teleport({-0.5, 0.5}))
  storage.neighbours = {}
  local function build(spec)
    assert(surface.can_place_entity(spec), spec.name .. ' ' .. serpent.line(spec.position))
    local e = assert(surface.create_entity(spec))
    storage.neighbours[#storage.neighbours + 1] = {entity = e, direction = e.direction}
    return e
  end
  for i, order in ipairs{{0,1,2},{2,1,0}} do
    local x = i == 1 and -8 or 8
    for _, level in ipairs(order) do
      for d = -3, 3 do
        if level == 0 then build(args(0, 'transport-belt', x, d))
        elseif level == 1 then build(args(1, 'pipe', x, d))
        else build(args(2, 'constant-combinator', x + d, 0, east)) end
      end
    end
    for level = 1, 2 do
      for _, kind in ipairs{'pipe', 'constant-combinator'} do
        assert(not surface.can_place_entity(args(level, kind, x, 0, level == 1 and east or north)))
      end
    end
    assert(not surface.can_place_entity(args(0, 'oe-test-foot', x, 0)))
    log('OE_CROSSING_OK order=' .. table.concat(order))
  end

  -- First pass under an open tower, then add a separate middle target.
  storage.belt = {}
  for x = 1, 5 do storage.belt[x] = build(args(1, 'transport-belt', x, 0, east)) end
  build(args(0, 'oe-test-foot', 3, 0))
  assert(not surface.can_place_entity(args(0, 'wooden-chest', 3, 0)))
  for y = -1, 1 do storage.upper = build(args(3, 'pipe', 3, y)) end
  assert(storage.upper.insert_fluid{name = 'water', amount = 150} == 150)
  assert(storage.belt[1].get_transport_line(1).insert_at_back('iron-plate'))
  storage.began = game.tick
end

local function intact()
  for _, n in ipairs(storage.neighbours) do
    assert(n.entity.valid and n.entity.direction == n.direction, 'Neighbour edited')
  end
  for i = 1, 4 do assert(storage.belt[i].belt_neighbours.outputs[1] == storage.belt[i+1]) end
  assert(storage.belt[5].get_transport_line(1).get_item_count('iron-plate') == 1, 'Pass-through failed')
  local water = storage.upper.get_fluid_segment_fluid(1)
  assert(storage.upper.get_fluid_segment_capacity(1) == 300)
  assert(water and water.name == 'water' and water.amount == 150, serpent.line(water))
end

script.on_event(defines.events.on_player_rotated_entity, function(event)
  assert(event.entity == storage.middle and storage.hovered and event.previous_direction == north)
  assert(event.entity.direction == east)
  intact()
  storage.rotated = true
  log('OE_ROTATED')
end)
script.on_event(defines.events.on_player_mined_entity, function(event)
  assert(storage.rotated and event.entity == storage.middle)
  storage.mined = game.tick
  log('OE_MINED')
end)

return function(player)
  if not player then return end
  if not storage.began then setup(player) end
  if game.tick == storage.began + 180 then
    intact()
    local spec = args(2, 'constant-combinator', 3, 0)
    assert(player.surface.can_place_entity(spec))
    storage.middle = assert(player.surface.create_entity(spec))
    rendering.draw_circle{surface = player.surface, target = storage.middle, radius = 0.43,
      color = {0, 1, 1}, width = 2, filled = false}
    log('OE_READY')
  end
  if storage.mined and game.tick > storage.mined + 30 then
    assert(not storage.middle.valid and player.surface.can_place_entity(args(2, 'constant-combinator', 3, 0)))
    intact()
    rendering.draw_circle{surface = player.surface, target = {3.5, 0.5}, radius = 0.5,
      color = {0, 1, 0}, width = 3, filled = false}
    return true
  end
  if storage.middle and storage.middle.valid and player.selected == storage.middle and not storage.hovered then
    assert(not player.game_view_settings.show_entity_info)
    storage.hovered = true
    log('OE_HOVERED')
  end
end
