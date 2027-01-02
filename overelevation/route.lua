-- The entity grid is the reservation index. Inspect only cells on the proposed
-- path, including ghosts, which ordinary manual placement can otherwise replace.
local name = require('__overelevation__.parts').name
local east, west = defines.direction.east, defines.direction.west
local north, south = defines.direction.north, defines.direction.south
local vectors = {[north] = {0,-1}, [east] = {1,0}, [south] = {0,1}, [west] = {-1,0}}

local function local_parts(surface, pos, c)
  local result = {}
  for _, e in pairs(surface.find_entities_filtered{position = pos,
      type = {'simple-entity-with-owner','container','entity-ghost'}}) do
    local id = e.type == 'entity-ghost' and e.ghost_name or e.name
    local part = c.parts[id]
    if part then result[#result+1] = {entity = e, part = part, name = id} end
  end
  return result
end

local function occupies(c, part, level)
  if part.a == level then return true end
  return part.b == level and part.structure ~= 'oe-support' and
    (not part.source or c.sources[part.source].kind ~= 'splitter')
end

local function can_place(player, p)
  local spec = {name = p.name, position = p.position, direction = p.direction,
    force = player.force, build_check_type = defines.build_check_type.manual}
  if not player.surface.can_place_entity(spec) then return false end
  -- Check the candidate footprint, not the generic entity-ghost box.
  spec.build_check_type = defines.build_check_type.manual_ghost
  return player.surface.can_place_entity(spec)
end

local function part(item, a, b, pos, direction, quality, role, heated)
  local structure = item == 'oe-support' or item == 'oe-ramp'
  if structure and heated then item = 'oe-heated-'..item:sub(4) end
  return {name = name(item,a,b,nil,nil,role,heated and not structure), item = item, position = pos, direction = direction,
    quality = quality or 'normal'}
end

-- Reservation isn't payment. A second hand pass can fund a pending request
-- but must never recreate it or substitute a different quality.
local function due(result, p, existing)
  if existing then
    if existing.type ~= 'entity-ghost' or existing.ghost_name ~= p.name then return end
    p.ghost, p.direction, p.quality = existing, existing.direction, existing.quality.name
  end
  result[#result+1] = p
end

-- A drag follows the selected axis first. Include the corner exactly once,
-- with the direction of its outgoing belt. Coordinates are tile centres.
local function path(t)
  local start = t.start or t
  local x, y = start.x, start.y
  local points = {{position = {x = x, y = y}, direction = t.direction, anchor = true}}
  local function line(dx, dy, n, direction)
    if n == 0 then return end
    points[#points].direction = direction
    for i = 1, n do
      x, y = x+dx, y+dy
      points[#points+1] = {position = {x = x, y = y}, direction = direction, anchor = i == n}
    end
  end
  local function horizontal()
    line(t.x > x and 1 or -1, 0, math.abs(t.x-x), t.x > x and east or west)
  end
  local function vertical()
    line(0, t.y > y and 1 or -1, math.abs(t.y-y), t.y > y and south or north)
  end
  if t.direction == east or t.direction == west then horizontal(); vertical()
  else vertical(); horizontal() end
  return points
end

-- A slope reserves both decks throughout its footprint, but exposes only
-- one port on each end. Locate its centre on the side opposite the flat.
local function ramp_port(player, c, points, i, row, source, level)
  if #points < 2 or (i ~= 1 and i ~= #points) then return end
  local e, old = row.entity, row.part
  if old.a == old.b or old.source ~= source.name then return end
  local heading = points[i].direction
  local forward = heading == e.direction
  if not forward and (source.kind ~= 'pipe' or (heading+8)%16 ~= e.direction) then return end
  local exit = (i == 1) == forward
  if (exit and old.b or old.a) ~= level then return end
  local v = vectors[e.direction]
  local sign = exit and -1 or 1
  local centre = {x = e.position.x + sign*v[1], y = e.position.y + sign*v[2]}
  for _, other in ipairs(local_parts(player.surface, centre, c)) do
    local ramp = other.entity
    if other.part.structure == 'oe-ramp' and other.part.a == old.a and other.part.b == old.b
        and ramp.direction == e.direction and ramp.force == player.force
        and not ramp.to_be_deconstructed() then return ramp end
  end
end

local function flat(player, c, t)
  local points, result = path(t), {}
  local source, level = c.sources[t.source], t.level
  local blocked = false
  for i, cell in ipairs(points) do
    local pos = cell.position
    local foot = part('oe-support', level, level, pos, cell.direction, nil, nil, t.heated)
    local deck = part(source.item, level, level, pos, cell.direction, t.quality, nil, t.heated)
    cell.foot, cell.deck = foot, deck
    for _, row in ipairs(local_parts(player.surface, pos, c)) do
      local e, old = row.entity, row.part
      if occupies(c, old, level) then
        local usable = e.force == player.force and not e.to_be_deconstructed()
        if usable and old.source and c.sources[old.source].kind == 'splitter' and source.kind == 'transport-belt'
            and #points > 1 and (i == 1 or i == #points) and e.direction == cell.direction then
          cell.carrier, cell.support, cell.splitter = e,e,true
        elseif usable and old.structure == 'oe-support' and old.a ~= old.b then
          cell.splitter_foot = e
        elseif usable and old.structure == 'oe-support' and #points>1 and (i==1 or i==#points)
            and e.type~='entity-ghost' then
          cell.support, cell.anchor = e, true
          foot.name, foot.item = row.name, old.item
        elseif usable and row.name == foot.name then
          cell.support, cell.anchor = e, true
        elseif usable and old.a == old.b and old.source == source.name and e.quality.name == deck.quality then
          cell.carrier = e
          if old.anchor then cell.anchor = true end
        elseif usable and i == #points and i > 1 and old.anchor and source.kind == 'transport-belt'
            and c.sources[old.source].kind == 'transport-belt' then
          -- A branch can end on a different tier. Keep the receiver's payment.
          cell.carrier, cell.anchor = e, true
          deck.item = old.item
        elseif usable and old.a ~= old.b then
          local ramp = ramp_port(player, c, points, i, row, source, level)
          if ramp then cell.carrier, cell.support, cell.ramp = e, ramp, true else cell.blocked = true end
        else cell.blocked = true end
      end
    end
    -- An interior tile is never a port. A coincident path may reuse a
    -- matching direction, but not cross or silently reverse a paid span.
    local id = cell.carrier and (cell.carrier.type == 'entity-ghost' and cell.carrier.ghost_name or cell.carrier.name)
    if cell.splitter_foot and not cell.splitter then cell.blocked = true end
    if cell.anchor and not cell.splitter and not cell.ramp then
      -- Allow a mixed join only at a complete paid anchor. A half-built
      -- node must be repaired with the variant encoded by the surviving part.
      local mounted = cell.support and c.parts[foot.name] or nil
      local carrier = id and c.parts[id] or nil
      local wanted = t.heated or false
      local a = mounted and (mounted.heated or false)
      local b = carrier and (carrier.heated or false)
      if mounted and carrier then
        if a~=b then cell.blocked = true end
      elseif mounted and a~=wanted or carrier and b~=wanted then cell.blocked = true end
    end
    if cell.splitter then
      cell.available = true
    elseif cell.carrier and not cell.support and cell.anchor and not c.parts[id].anchor then
      cell.blocked = true
    elseif cell.carrier and not cell.anchor and cell.carrier.direction%8 ~= cell.direction%8 then
      cell.blocked = true
    elseif cell.carrier and i < #points and source.kind == 'transport-belt' and cell.carrier.direction ~= cell.direction then
      cell.blocked = true
    elseif cell.carrier and i == #points and i > 1 and source.kind == 'transport-belt'
        and cell.carrier.direction == (cell.direction+8)%16 then
      cell.blocked = true
    end
    if not cell.carrier and not can_place(player, deck) then cell.blocked = true end
    cell.available = cell.support or can_place(player, foot)
    if cell.anchor and not cell.available then cell.blocked = true end
    if cell.blocked then blocked = true end
  end

  -- Choose the furthest reachable clear foot on each leg. A blocked tile at
  -- the limit need not invalidate the route if an earlier footing works.
  local last, candidate = 1, nil
  for i, cell in ipairs(points) do
    if i-last > c.span then
      if not candidate then cell.blocked, blocked = true, true; break end
      points[candidate].anchor = true
      last, candidate = candidate, nil
    end
    if cell.anchor then last, candidate = i, nil
    elseif cell.available and not cell.carrier then candidate = i end
  end
  for i, cell in ipairs(points) do
    if cell.anchor then
      local direct = source.kind == 'transport-belt' and points[i+1] and points[i+1].anchor
      if cell.carrier then
        local e = cell.carrier
        cell.deck.name = e.type == 'entity-ghost' and e.ghost_name or e.name
        local old = c.parts[cell.deck.name]
        if direct and not old.direct and not cell.splitter then
          result.joins = result.joins or {}
          result.joins[#result.joins+1] = e
        end
      else cell.deck.name = name(source.item,level,level,true,direct,nil,t.heated) end
      if not cell.splitter then due(result, cell.foot, cell.support) end
    end
    if not cell.splitter then due(result, cell.deck, cell.carrier) end
  end
  return result, blocked and {'oe.blocked'} or nil, points
end

return {flat = flat, can_place = can_place, part = part, due = due, local_parts = local_parts,
  occupies = occupies, vectors = vectors}
