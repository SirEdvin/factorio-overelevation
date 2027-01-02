-- Two real clients in the same force, pointing at the same tile. No access
-- to the planner's storage: observe the preview, inventory and built world.
local belt = 'transport-belt'
local function prepare(p)
  p.set_controller{type=defines.controllers.god}
  assert(p.teleport({-.5,.5}, storage.lab))
  p.game_view_settings.show_entity_info = false
  p.zoom = 1
  local inv = p.get_main_inventory()
  inv.clear()
  assert(inv.insert{name='oe-support',count=5} == 5)
  assert(p.cursor_stack.set_stack{name=belt,count=20})
end

local function stock(p, spent)
  local inv, cursor = p.get_main_inventory(), p.cursor_stack
  local held = cursor.valid_for_read and cursor.name == belt and cursor.count or 0
  assert(inv.get_item_count(belt) + held == 20-spent)
  assert(inv.get_item_count('oe-support') == 5-spent)
end

local function status(p)
  local frame = p.gui.left['oe-preview']
  if not frame then return '-' end
  local label = frame.status.caption
  if label[1] == 'oe.confirm' then return label[2] .. '>' .. label[3] end
  return label[1]
end

local function views()
  local counts, previews, paid = {0,0}, {0,0}, 0
  for _, obj in pairs(rendering.get_all_objects('overelevation')) do
    if obj.type=='animation' and obj.render_layer~='air-object' then
      assert(not obj.players and obj.surface==storage.lab)
      paid=paid+1
    else
      assert(obj.players and #obj.players==1)
      local i = obj.players[1].index
      if obj.type=='rectangle' then counts[i]=counts[i]+1
      elseif obj.type=='animation' then previews[i]=previews[i]+1
      else assert(obj.type=='sprite') end
    end
  end
  assert(paid==(storage.clicks>0 and 1 or 0))
  return counts[1], counts[2], previews[1], previews[2]
end

script.on_event(defines.events.on_player_selected_area, function(event)
  if event.item ~= 'oe-planner' then return end
  log('OE_INPUT ' .. event.player_index .. ' ' .. serpent.line{event.position,event.cursor_position})
  storage.clicks = storage.clicks+1
end)

return function(first)
  if #game.connected_players ~= 2 then return end
  local second = game.get_player(2)
  if not storage.lab then
    local s = game.create_surface('oe-planning')
    s.generate_with_lab_tiles = true
    s.always_day = true
    s.request_to_generate_chunks({0,0},2)
    s.force_generate_chunk_requests()
    storage.lab, storage.clicks = s, 0
    first.force.technologies['oe-elevation-3'].research_recursive()
    prepare(first); prepare(second)
    log('OE_READY ' .. first.name .. ' ' .. second.name)
  end
  local a, b = status(first), status(second)
  local n, m, left, right = views()
  local state = a .. '/' .. b .. ' tiles=' .. n .. ',' .. m .. ' clicks=' .. storage.clicks
  if state ~= storage.last then log('OE_VIEW ' .. state); storage.last = state end
  local count = storage.lab.count_entities_filtered{type='simple-entity-with-owner'}
  assert(storage.lab.count_entities_filtered{name={'entity-ghost','item-on-ground'}} == 0)
  stock(first,0)
  if storage.clicks == 0 then
    stock(second,0)
    assert(count == 0)
    if a == '2>2' and b == '1>1' and n == 1 and m == 1 then storage.independent = true end
    if a == 'oe.ground' and b == '1>1' then storage.ground = true end
    if a == '0>1' and b == '1>1' and n == 4 and m == 1 then
      assert(left==3 and right==1)
      storage.ramp = true
    end
  elseif storage.clicks == 1 then
    assert(storage.independent and storage.ground and storage.ramp)
    assert(a == '1>1' and b == '-' and n == 1 and m == 0)
    assert(count == 2)
    stock(second,1)
  elseif storage.clicks == 2 then
    assert(count == 2 and a == '1>1' and n == 1)
    stock(second,1)
    storage.stale = true
  elseif storage.clicks == 3 then
    assert(storage.stale and count == 2)
    stock(second,1)
    if a == 'oe.blocked' and n == 5 then storage.blocked = true end
    if a == '-' and b == '-' and n == 0 and m == 0 then
      assert(storage.blocked and left==0 and right==0)
      for _, p in ipairs{first,second} do
        assert(p.cursor_stack.valid_for_read and p.cursor_stack.name == belt)
        assert(p.game_view_settings.update_entity_selection)
      end
      log('OE_PEERS independent=2 stale_spent=0 blocked=5 cancelled=2')
      return true
    end
  else error('Unexpected planner gesture') end
end
