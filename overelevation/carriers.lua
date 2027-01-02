-- Only complete paid groups get simulation entities. Ownership runs from
-- world parts to native lines or fluid boxes, never to a Lua copy of cargo.
local views = require('__overelevation__.views')
local thermal = require('__overelevation__.thermal')
local function deck(world, level, pos)
  if level == 0 then return world end
  storage.decks = storage.decks or {}
  local decks = storage.decks[world.index] or {}
  storage.decks[world.index] = decks
  local s = decks[level]
  if not s or not s.valid then
    s = game.create_surface('oe-deck-' .. world.index .. '-' .. level)
    s.generate_with_lab_tiles = true
    thermal.associate(world,s,level)
    for _, force in pairs(game.forces) do force.set_surface_hidden(s,true) end
    decks[level] = s
  end
  if not s.is_chunk_generated({math.floor(pos.x/32),math.floor(pos.y/32)}) then
    s.request_to_generate_chunks(pos,0)
    s.force_generate_chunk_requests()
  end
  return s
end

local function create(group, part, surface, name, role)
  local e = surface.create_entity{name=name, position=part.position, direction=role == 'pipe' and 0 or part.direction,
    force=part.force, quality=part.quality, type=role ~= 'pipe' and role or nil}
  if not e then return end
  e.destructible, e.rotatable, e.operable = false, false, false
  group.native[#group.native+1] = e
  return e
end

local function compatible(a, b, d)
  local i, j = 1+d/4, 1+(d+8)%16/4
  for _, left in pairs(a.ports[i]) do
    for _, right in pairs(b.ports[j]) do if left == right then return true end end
  end
  return false
end

-- Frozen pipes have local storage, not a fluid segment. Never ask a
-- frozen box for a segment ID or mistake an absent segment for an empty one.
local function fluid(e)
  if e.has_fluid_segment(1) then return e.get_fluid_segment_fluid(1) end
  return e.get_fluid(1)
end

local function content(e)
  return fluid(e) or (e.has_fluid_segment(1) and e.get_fluid_segment_filter(1) or e.get_fluid_filter(1))
end

local function join(a, b, d)
  local i, j = 1+d/4, 1+(d+8)%16/4
  local prev = a.get_fluid_box_linked_connection(i)
  if prev then return prev == b end
  if b.get_fluid_box_linked_connection(j) then return false end
  local l,r = content(a),content(b)
  local left,right = l and l.name,r and r.name
  if left and right and left ~= right then return false end
  a.add_fluid_box_linked_connection(i,b,j)
  return a.get_fluid_box_linked_connection(i) == b
end

local function install(group, part, source, a, b, closed)
  local s, pos = part.surface, part.position
  if source.kind == 'pipe' then
    local name = source.carriers[math.max(a,b)]
    if a == 0 then name = source.outlets[1+(part.direction+8)%16/4]
    elseif b == 0 then name = source.outlets[1+part.direction/4] end
    if a>0 and b>0 and thermal.cold(s) then s=deck(s,math.max(a,b),pos) end
    return create(group,part,s,name,'pipe')
  end
  if closed then return create(group,part,deck(s,a,pos),source.stop,'input') end
  if a == b then return create(group,part,deck(s,a,pos),source.carrier) end
  -- A linked pair replaces one belt tile, not two. Bind only the new pair.
  local input = create(group,part,deck(s,a,pos),source.mouth,'input')
  local output = create(group,part,deck(s,b,pos),source.mouth,'output')
  if not input or not output or input.linked_belt_neighbour or output.linked_belt_neighbour then return end
  input.connect_linked_belts(output)
  if input.linked_belt_neighbour == output then return input end
end

-- In 2.1.25 fast-replacing a loaded linked input can put a lone left
-- item on the right. Move the actual stacks out before replacement and
-- back onto their own lanes in this event, even on failed replacement.
local function hold(e)
  local rows = {}
  for lane=1,2 do
    local line = e.get_transport_line(lane)
    for i=#line,1,-1 do
      rows[#rows+1] = {lane=lane,position=line.get_item_position(i)}
    end
  end
  if #rows == 0 then return end
  local inv = game.create_inventory(#rows)
  for i,row in ipairs(rows) do
    local line = e.get_transport_line(row.lane)
    assert(inv[i].transfer_stack(line[#line]))
  end
  return function(target)
    for i,row in ipairs(rows) do
      target.get_transport_line(row.lane).force_insert_at(row.position,inv[i],inv[i].count)
      inv[i].clear()
    end
    inv.destroy()
  end
end

local function terminal(tip,closed)
  local old = tip.native
  local id = closed and tip.source.stop or tip.source.carrier
  if not old or old.name == id then return true end
  local old_id = old.unit_number
  local restore = hold(old)
  local e = old.surface.create_entity{name=id,position=old.position,direction=tip.entity.direction,
    force=old.force,quality=old.quality,type=closed and 'input' or nil,fast_replace=true}
  if not e or old.valid then
    if e then e.destroy() end
    if restore then restore(old) end
    return false
  end
  if restore then restore(e) end
  e.destructible,e.rotatable,e.operable = false,false,false
  for i,member in ipairs(tip.owner.native) do
    if member == old then tip.owner.native[i] = e; break end
  end
  views.replace(tip.owner,old_id,e)
  tip.native = e
  return true
end

local function discard(group)
  thermal.discard(group)
  views.discard(group)
  for _, e in ipairs(group.native) do if e.valid then e.destroy() end end
end

return {deck=deck,fluid=fluid,content=content,install=install, compatible=compatible, join=join, discard=discard, terminal=terminal}
