local route = require('__overelevation__.route')
local pipes = require('__overelevation__.pipe-routes')
local refusal = require('__overelevation__.access')

-- A splitter's sound reference is not its belt tier.
local builtin = {splitter = 'transport-belt', ['fast-splitter'] = 'fast-transport-belt',
  ['express-splitter'] = 'express-transport-belt', ['turbo-splitter'] = 'turbo-transport-belt'}

local function branches(c, source)
  local speed = prototypes.entity[source.name].belt_speed
  local belt = c.sources[builtin[source.name]]
  if belt and prototypes.entity[belt.name].belt_speed == speed then return {belt.name} end
  local choices = {}
  for _, candidate in pairs(c.sources) do
    if candidate.kind == 'transport-belt' and prototypes.entity[candidate.name].belt_speed == speed then
      choices[#choices+1] = candidate.name
    end
  end
  table.sort(choices)
  return choices
end

local function assembly(c, t)
  local a, b = t.level, t.target
  local source = c.sources[t.source]
  local vector = route.vectors[t.direction]
  local dx, dy = vector[1], vector[2]
  local result = {}
  local function add(item, ahead, side, quality, role)
    local pos = {x = t.x + ahead*dx - side*dy, y = t.y + ahead*dy + side*dx}
    result[#result+1] = route.part(item, a, b, pos, t.direction, quality, role, t.heated)
  end
  if source.kind == 'splitter' then
    add('oe-support',0,0)
    add(source.item,0,t.side*.5,t.quality,a ~= b and t.merge and 'merge' or nil)
    if a ~= b then
      local choices = branches(c,source)
      if #choices == 0 then return nil, {'oe.no-belt'} end
      local belt
      for _,id in ipairs(choices) do
        if #choices == 1 or t.branch == id then belt = c.sources[id] end
      end
      if not belt then return nil, {'oe.branch'} end
      -- The body encodes common deck first. The incline encodes travel order.
      local sign = t.merge and -1 or 1
      if t.merge then a,b = b,a end
      add('oe-ramp',2*sign,t.side,nil,'branch')
      for i = 1, 3 do add(belt.item,i*sign,t.side,t.quality) end
    end
  else
    add('oe-ramp',1,0)
    for i = 0, 2 do add(source.item,i,0,t.quality) end
  end
  return result
end

local function plan(player, t)
  local reason = refusal(player.force, t.level, t.target, t.heated)
  if reason then return nil, reason end
  local c = prototypes.mod_data['oe-catalogue'].data
  local source = c.sources[t.source]
  if t.level == 0 and t.target == 0 then return nil, {'oe.ground'} end
  if not source or math.abs(t.target-t.level) > 1 or t.level == 0 and source.kind == 'splitter' then
    return nil, {'oe.source'}
  end
  local group = player.permission_group
  if group and not group.allows_action(defines.input_action.build) then return nil, {'oe.blocked'} end
  if source.kind ~= 'splitter' and t.level == t.target then
    if source.kind=='pipe' then
      local change,reason,points = pipes.split(player,c,t)
      if change then return change,reason,points end
    end
    local bill,err,cells = route.flat(player,c,t)
    if err or source.kind ~= 'pipe' then return bill,err,cells end
    return pipes.extend(player,c,t,bill,cells)
  end
  local parts, err = assembly(c, t)
  if not parts then return nil, err end
  local bill, existing = {}, {}
  -- The centre of a ramp and the splitter's foot share space with a
  -- carrier. Match the entire footprint before checking for outsiders.
  for _, p in ipairs(parts) do
    local match
    for _, row in ipairs(route.local_parts(player.surface, p.position, c)) do
      local e = row.entity
      if row.name == p.name and e.force == player.force and not e.to_be_deconstructed()
          and e.direction == p.direction and e.quality.name == p.quality
          and e.position.x == p.position.x and e.position.y == p.position.y then
        match = e
        existing[e.unit_number] = true
        break
      end
    end
    if not match and (not c.parts[p.name] or not route.can_place(player, p)) then return parts, {'oe.blocked'} end
    route.due(bill,p,match)
  end
  for _, p in ipairs(parts) do
    local slope = c.parts[p.name].structure ~= 'oe-support' and (source.kind ~= 'splitter' or p.item ~= source.item)
    for _, row in ipairs(route.local_parts(player.surface, p.position, c)) do
      if not existing[row.entity.unit_number] and (route.occupies(c, row.part, t.level)
          or slope and route.occupies(c, row.part, t.target)) then
        return parts, {'oe.blocked'}
      end
    end
  end
  if source.kind == 'pipe' then return pipes.extend(player,c,t,bill,parts) end
  return bill, nil, parts
end

local fulfill
-- Re-evaluate the exact preview. A removed endpoint or a newly blocked foot
-- can change the bill even when an alternative route would still be legal.
local function commit(player, t, preview)
  local parts, reason = plan(player, t)
  if reason or not preview or #parts ~= #preview then return false end
  if (parts.edit~=nil) ~= (preview.edit~=nil) then return false end
  if parts.edit then
    if #parts.edit.old~=#preview.edit.old then return false end
    for i,e in ipairs(parts.edit.old) do if e~=preview.edit.old[i] then return false end end
  end
  if #(parts.contacts or {}) ~= #(preview.contacts or {}) then return false end
  for i,e in ipairs(parts.contacts or {}) do if e ~= preview.contacts[i] then return false end end
  if #(parts.joins or {}) ~= #(preview.joins or {}) then return false end
  for i,e in ipairs(parts.joins or {}) do if e ~= preview.joins[i] then return false end end
  for i, p in ipairs(parts) do
    local old = preview[i]
    if old.ghost ~= p.ghost or old.name ~= p.name or old.quality ~= p.quality or old.direction ~= p.direction or
        old.position.x ~= p.position.x or old.position.y ~= p.position.y then return false end
  end
  return fulfill(player.surface,player.force,parts,player,player.get_main_inventory())
end

fulfill = function(surface,force,parts,player,inv)
  local created, pending = {}, {}
  if parts.edit then
    for _,spec in ipairs(parts.edit.reuse) do parts[#parts+1]=spec end
  end
  for _, p in ipairs(parts) do
    local pos = p.position
    local in_reach = player and player.physical_surface == surface and
      (pos.x-player.physical_position.x)^2 + (pos.y-player.physical_position.y)^2 <= player.build_distance^2
    local pay = {name = p.item, count = 1, quality = p.quality}
    local paid = not p.credit and in_reach and inv and inv.remove(pay) == 1
    if p.ghost then
      if paid then pending[#pending+1] = {ghost=p.ghost, payment=pay} end
    else
      local real = paid or p.credit
      local e = surface.create_entity{name = real and p.name or 'entity-ghost',
        inner_name = not real and p.name or nil, position = pos, direction = p.direction,
        quality = p.quality, force = force, player = player}
      if not e then
        if paid then inv.insert(pay) end
        for _, row in ipairs(pending) do inv.insert(row.payment) end
        for _, row in ipairs(created) do
          row.entity.destroy()
          if row.payment then inv.insert(row.payment) end
        end
        return false
      end
      if p.credit then
        e.health=p.credit.health
        if p.credit.last_user then e.last_user=p.credit.last_user end
      end
      created[#created+1] = {entity = e, payment = paid and pay}
    end
  end
  if parts.edit then pipes.retire(prototypes.mod_data['oe-catalogue'].data,parts.edit,inv) end
  -- Revive only after the new reservations all succeeded. If native revival
  -- is refused, leave that request intact and return its own payment.
  for _, row in ipairs(created) do
    if row.entity.valid and row.entity.type~='entity-ghost' then script.raise_script_built{entity=row.entity} end
  end
  local replacements = {}
  for _, row in ipairs(pending) do
    local ghost = row.ghost
    local revived
    if ghost.valid then
      local _, entity = ghost.revive{raise_revive=true, overflow=inv}
      revived = entity
      if entity then replacements[ghost] = entity end
    end
    if not revived then inv.insert(row.payment) end
  end
  for _, e in ipairs(parts.joins or {}) do
    local part = replacements[e] or e
    if part.valid then script.raise_event('oe-join',{entity=part}) end
  end
  return true
end

return {plan = plan, commit = commit, branches = branches, assembly = assembly, fulfill = fulfill}
