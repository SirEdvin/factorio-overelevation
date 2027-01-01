-- The only connection to the player mod is the normal construction event.
-- Robots finish the same crossing twice, with opposite shortages at save time.
local east = defines.direction.east
local belt, ramp = 'transport-belt', 'oe-ramp'
local tags = {'copper-plate','electronic-circuit'}
local function setup(first)
  local s = game.create_surface('oe-delivery-' .. first)
  s.generate_with_lab_tiles = true
  s.request_to_generate_chunks({0,0},2)
  s.force_generate_chunk_requests()
  local function put(name,x,y)
    return (assert(s.create_entity{name=name,force='player',position={x,y},direction=east}))
  end
  local r = {s=s, first=first, port=put('roboport',10,7), chest=put('storage-chest',13.5,7.5),
    feed=put(belt,-.5,.5), sink=put(belt,20.5,.5), sent={0,0}, received={0,0}, built={}}
  assert(r.port.get_inventory(defines.inventory.roboport_robot).insert{name='construction-robot',count=30} == 30)
  local function ghost(item,x,a,b)
    local name = 'oe-part-' .. a .. '-' .. b .. '-' .. item
    assert(s.create_entity{name='entity-ghost',inner_name=name,force='player',position={x+.5,.5},
      direction=east,raise_built=true})
  end
  for _, row in ipairs{{0,0,1},{3,1,2},{14,2,1},{17,1,0}} do
    ghost(ramp,row[1]+1,row[2],row[3])
    for i=0,2 do ghost(belt,row[1]+i,row[2],row[3]) end
  end
  for x=6,13 do ghost(belt,x,2,2) end
  assert(s.count_entities_filtered{type='entity-ghost'} == 24)
  return r
end

local cost = {[belt]=20,[ramp]=4}
local function supply(r,item)
  assert(r.chest.insert{name=item,count=cost[item]} == cost[item])
end

script.on_event(defines.events.on_robot_built_entity, function(event)
  local e = event.entity
  for _, r in ipairs(storage.rows) do
    if r.s == e.surface then
      assert(e.direction == east, e.name .. ':' .. e.direction)
      local item = prototypes.mod_data['oe-catalogue'].data.parts[e.name].item
      r.built[item] = (r.built[item] or 0)+1
    end
  end
end)

local function inspect(r,step)
  local s = r.s
  local partial = step <= 2201
  local paid = partial and cost[r.first] or 24
  assert(s.count_entities_filtered{type='simple-entity-with-owner'} == paid, serpent.line(r.built))
  assert(s.count_entities_filtered{type='entity-ghost'} == 24-paid)
  assert(s.count_entities_filtered{name={'item-on-ground','item-request-proxy'}} == 0)
  assert(r.chest.get_item_count() == 0)
  for item,n in pairs(cost) do
    assert((r.built[item] or 0) == ((not partial or item == r.first) and n or 0))
  end
  local mouths = s.find_entities_filtered{name='oe-mouth-transport-belt'}
  assert(#mouths == (partial and 0 or 2), 'mouths=' .. #mouths)
  for _, e in pairs(mouths) do assert(e.linked_belt_neighbour) end
  log('OE_DELIVERY first=' .. r.first .. ' paid=' .. paid .. ' pending=' .. 24-paid)
end

local function tick(r,step)
  r.port.energy = 100000000
  if step == 2 then supply(r,r.first) end
  if step == 2200 or step == 2201 or step == 4400 then inspect(r,step) end
  if step == 2201 then supply(r,r.first==belt and ramp or belt) end
  for lane,tag in ipairs(tags) do
    local out = r.sink.get_transport_line(lane)
    assert(out.get_item_count() == out.get_item_count(tag))
    if step <= 2201 then
      assert(out.get_item_count()==0 and #r.feed.belt_neighbours.outputs == 0)
    end
    if step < 5300 or step > 6100 then
      r.received[lane] = r.received[lane] + out.remove_item{name=tag,count=1}
    end
    if step <= 7000 and r.feed.get_transport_line(lane).insert_at_back(tag) then
      r.sent[lane] = r.sent[lane]+1
    end
    if step == 4400 then
      assert(r.received[lane] > 0, 'No automatic flow: ' .. r.first .. ' sent=' .. r.sent[lane])
      r.start = r.start or {}
      r.start[lane] = r.received[lane]
    elseif step == 5200 then
      assert(r.received[lane]-r.start[lane] == 100)
    elseif step == 6000 then r.stop = r.stop or {}; r.stop[lane] = r.sent[lane]
    elseif step == 6100 then assert(r.stop[lane]==r.sent[lane])
    elseif step == 8100 then
      assert(r.sent[lane]==r.received[lane] and r.sent[lane]>r.stop[lane])
      log('OE_DRAIN first=' .. r.first .. ' lane=' .. lane .. ' sent=' .. r.sent[lane] .. ' received=' .. r.received[lane])
    end
  end
end

return function(step)
  if step == 1 then
    game.forces.player.technologies['oe-elevation-2'].research_recursive()
    storage.rows={setup(belt),setup(ramp)}
    game.speed=16
  elseif step == 2100 then game.speed=1 end
  for _, r in ipairs(storage.rows) do tick(r,step) end
  return step == 2200 or step == 8100
end
