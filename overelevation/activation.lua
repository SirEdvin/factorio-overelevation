-- Each node (a supported tile or complete incline) and each span interior
-- owns its own native entities. An edit need only walk to the next anchors.
local route = require('route')
local thermal = require('thermal')
local part_name = require('parts').name
local carriers = require('carriers')
local pipes = require('pipe-routes')
local config = require('splitter-settings')
local views = require('views')
local refusal = require('access')
local function offset(pos,d,n)
  local v = route.vectors[d]
  return {x=pos.x+n*v[1], y=pos.y+n*v[2]}
end

local function paid(ctx,pos,item)
  for _, row in ipairs(route.local_parts(ctx.surface,pos,ctx.c)) do
    local e,p = row.entity,row.part
    if e.type ~= 'entity-ghost' and e.force == ctx.force and not e.to_be_deconstructed()
        and (item and p.structure == item or not item and p.source) then
      if route.occupies(ctx.c,p,ctx.level) then return e,p end
    end
  end
end

local function publish(group)
  for _, e in ipairs(group.parts) do storage.active[e.unit_number] = group end
  views.transport(group)
  thermal.install(group)
end

local function port(group,e,level,face,native,source)
  if level == 0 then return end
  group.ports[e.unit_number] = {level=level, heated=prototypes.mod_data['oe-catalogue'].data.parts[e.name].heated, face=face, entity=e, native=native, source=source, edges={}, owner=group,
    position=e.position, quality=e.quality.name}
end

-- An isolated support is paid but has no transport contacts. Creating a
-- native belt earlier would let Factorio side-load an unrelated neighbour.
local function materialize(tip,closed)
  if tip.native then return tip.native end
  tip.native = carriers.install(tip.owner,tip.entity,tip.source,tip.level,tip.level,closed)
  if tip.native then thermal.install(tip.owner) end
  return tip.native
end

local function end_at(ctx,pos,d)
  local e,p = paid(ctx,pos)
  if not e then return end
  local group = storage.active[e.unit_number]
  if group and group.body == e then
    for _,tip in pairs(group.ports) do
      if tip.entity == e and tip.face == d and tip.position.x == pos.x and tip.position.y == pos.y then return tip end
    end
    return
  end
  local tip = group and group.ports[e.unit_number]
  if tip and tip.level == ctx.level and (not tip.face or tip.face == d) then return tip end
  if not group and p.a == p.b and not p.anchor and ctx.c.sources[p.source].kind ~= 'splitter'
      and e.direction%8 == d%8 then return nil,e end
end

-- Only activate a complete straight run. Paid carriers beyond a cancelled
-- ghost stay where they were installed; never request another copy here.
local function connect(ctx,start,d)
  if start.edges[d] or start.face and start.face ~= d then return end
  local back = (d+8)%16
  local group = {parts={}, native={}, ports={}}
  local prev = start.source
  for n=1,ctx.c.span do
    local target,part = end_at(ctx,offset(start.position or start.entity.position,d,n),back)
    if not target and not part then return end
    local source = target and target.source or ctx.c.sources[ctx.c.parts[part.name].source]
    if (source.kind == 'pipe') ~= (prev.kind == 'pipe') then return end
    if source.kind == 'pipe' then
      if not carriers.compatible(prev,source,d) then return end
    elseif part and part.direction ~= d then return end
    if target then
      if target.edges[back] then return end
      local belt = source.kind ~= 'pipe'
      if not belt then
        local expected = pipes.span(start,target,d,n)
        if not expected then return end
        for i,tile in ipairs(group.parts) do
          if ctx.c.parts[tile.name].item~=expected[i].item or tile.quality.name~=expected[i].quality then return end
        end
      end
      if belt then
        if start.entity.direction ~= d or target.entity.direction == back then return end
        -- Two aligned ramps already specify their common face. Otherwise a
        -- one-tile join needs a drawn edge on the departing anchor.
        if n == 1 and not (start.face and target.face) and start.source.kind ~= 'splitter'
            and not ctx.c.parts[start.entity.name].direct then return end
      end
      if not materialize(target,belt) or not materialize(start) then return end
      local previous = start.native
      for _, tile in ipairs(group.parts) do
        local material = ctx.c.sources[ctx.c.parts[tile.name].source]
        local native = carriers.install(group,tile,material,ctx.level,ctx.level)
        if not native then carriers.discard(group); return end
        if source.kind == 'pipe' and not carriers.join(previous,native,d) then
          carriers.discard(group); return
        end
        previous = native
      end
      if source.kind == 'pipe' and not carriers.join(previous,target.native,d) then
        carriers.discard(group); return
      end
      if belt and start.source.kind ~= 'splitter' and not carriers.terminal(start,false) then
        carriers.discard(group); return
      end
      group.ends = {{tip=start,face=d},{tip=target,face=back}}
      start.edges[d], target.edges[back] = group,group
      publish(group)
      return
    end
    group.parts[#group.parts+1] = part
    prev = source
  end
end

local function inspect(ctx,group)
  publish(group)
  for _, tip in pairs(group.ports) do
    ctx.level = tip.level
    for d=0,12,4 do
      connect(ctx,tip,d)
      if tip.source.kind ~= 'pipe' and not tip.edges[d] and (not tip.face or tip.face == d) then
        -- A newly finished receiver must also wake an upstream span.
        for n=1,ctx.c.span do
          local upstream,tile = end_at(ctx,offset(tip.position or tip.entity.position,d,n),(d+8)%16)
          if upstream then connect(ctx,upstream,(d+8)%16); break end
          if not tile then break end
        end
      end
    end
  end
end

-- Install in travel order. On a splitter the inner tile meets the native
-- body directly; only the outer tile is a port for the next drawn span.
local function incline(ctx,group,ramp,p,mode)
  if storage.active[ramp.unit_number] then return end
  local d = ramp.direction
  local base = #group.parts+1
  group.parts[base] = ramp
  local source
  for k=-1,1 do
    local e,t = paid(ctx,offset(ramp.position,d,k))
    if not e or e.direction ~= d or t.heated ~= p.heated or t.a ~= p.a or t.b ~= p.b or storage.active[e.unit_number] then return end
    if source and source.name ~= t.source then return end
    source = ctx.c.sources[t.source]
    if source.kind == 'splitter' then return end
    if mode and (source.kind ~= 'transport-belt' or e.quality ~= group.body.quality or
        prototypes.entity[source.name].belt_speed ~= group.splitter.prototype.belt_speed) then return end
    group.parts[#group.parts+1] = e
  end
  local prev
  for k=1,3 do
    local e = group.parts[base+k]
    local a = (k == 1 or p.b == 0) and p.a or p.b
    local b = (k == 3 or p.b ~= 0) and p.b or p.a
    local closed = source.kind == 'transport-belt' and k == 3 and p.b > 0 and mode ~= 'merge'
    local native = carriers.install(group,e,source,a,b,closed)
    if not native or prev and source.kind == 'pipe' and not carriers.join(prev,native,d) then return end
    if k == 1 and mode ~= 'split' then port(group,e,p.a,(d+8)%16,native,source) end
    if k == 3 and mode ~= 'merge' then port(group,e,p.b,d,native,source) end
    prev = native
  end
  return true
end

-- The two rows share one native splitter. Each contact, however, has a
-- distinct position or face, so drawing one span never bills its sibling.
local function splitter(ctx,body,p)
  local d = body.direction
  local sides = {offset(body.position,(d+4)%16,-.5),offset(body.position,(d+4)%16,.5)}
  local foot,branch
  for i,pos in ipairs(sides) do
    local e,t = paid(ctx,pos,'oe-support')
    if e and t.heated == p.heated and t.a == p.a and t.b == p.b and not storage.active[e.unit_number] then
      if foot then return end
      foot,branch = e,3-i
    end
  end
  if not foot or storage.active[body.unit_number] then return end
  local source = ctx.c.sources[p.source]
  local group = {parts={foot,body},native={},ports={},body=body}
  local merge = p.role == 'merge'
  local ramp,rp
  if p.a ~= p.b then
    ramp,rp = paid(ctx,offset(sides[branch],d,merge and -2 or 2),'oe-ramp')
    if not ramp or rp.heated ~= p.heated or rp.role ~= 'branch' or ramp.direction ~= d or rp.a ~= (merge and p.b or p.a)
        or rp.b ~= (merge and p.a or p.b) then return end
    group.side = branch == 1 and -1 or 1
  end
  local native = carriers.install(group,body,source,p.a,p.a)
  if not native then return end
  group.splitter = native
  if ramp and not incline(ctx,group,ramp,rp,merge and 'merge' or 'split') then carriers.discard(group); return end
  for _,id in ipairs{defines.wire_connector_id.circuit_red,defines.wire_connector_id.circuit_green} do
    local terminal = body.get_wire_connector(id,true)
    local pin = native.get_wire_connector(id,true)
    if terminal and pin and not terminal.connect_to(pin,false,defines.wire_origin.script) then
      carriers.discard(group); return
    end
  end
  for i,pos in ipairs(sides) do
    for _,face in ipairs{d,(d+8)%16} do
      if not ramp or i ~= branch or face ~= (merge and (d+8)%16 or d) then
        group.ports[i .. ':' .. face] = {level=p.a,face=face,position=pos,entity=body,
          native=native,source=source,edges={},owner=group}
      end
    end
  end
  config.restore(group)
  inspect(ctx,group)
end

local function slope(ctx,ramp,p)
  if storage.active[ramp.unit_number] then return end
  if p.role == 'branch' then
    for _,step in ipairs{-2,2} do
      ctx.level = step < 0 and p.a or p.b
      local body,t = paid(ctx,offset(ramp.position,ramp.direction,step))
      if body and ctx.c.sources[t.source].kind == 'splitter' and body.direction == ramp.direction
          and t.a ~= t.b and (t.role == 'merge') == (step > 0) then
        splitter(ctx,body,t)
        if storage.active[ramp.unit_number] then return end
      end
    end
    return
  end
  local group = {parts={},native={},ports={}}
  if incline(ctx,group,ramp,p) then inspect(ctx,group) else carriers.discard(group) end
end

local function activate(e,p,c)
  storage.active = storage.active or {}
  -- A sibling's build event can publish the entire group before this
  -- member's event. Never let native rotation move just its payment proxy.
  e.rotatable = false
  if storage.active[e.unit_number] or e.to_be_deconstructed() or refusal(e.force,p.a,p.b,p.heated) then return end
  local ctx = {surface=e.surface, force=e.force, c=c, level=p.a}
  if p.source and c.sources[p.source].kind == 'splitter' then return splitter(ctx,e,p) end
  if p.structure == 'oe-support' then
    local body,t = paid(ctx,e.position)
    if body and c.sources[t.source].kind == 'splitter' then return splitter(ctx,body,t) end
  end
  if p.structure == 'oe-ramp' then slope(ctx,e,p); return end
  if p.a ~= p.b then
    if not p.source or c.sources[p.source].kind == 'splitter' then return end
    for k=-1,1 do
      local centre,t = paid(ctx,offset(e.position,e.direction,k),'oe-ramp')
      if centre and t.a == p.a and t.b == p.b and centre.direction == e.direction then
        slope(ctx,centre,t); return
      end
    end
    return
  end
  if p.source and not p.anchor and c.sources[p.source].kind ~= 'splitter' then
    for n=1,c.span do
      local start,tile = end_at(ctx,offset(e.position,e.direction,-n),e.direction)
      if start then connect(ctx,start,e.direction); return end
      if not tile then return end
    end
    return
  end
  local foot,fp = paid(ctx,e.position,'oe-support')
  if not foot then return end
  local tile,t = paid(ctx,foot.position)
  if not tile or t.heated ~= fp.heated or not t.anchor or storage.active[tile.unit_number] then return end
  local source = c.sources[t.source]
  local group = {parts={foot,tile}, native={}, ports={}}
  local native
  if source.kind == 'pipe' then
    native = carriers.install(group,tile,source,p.a,p.a)
    if not native then return end
  end
  port(group,tile,p.a,nil,native,source)
  inspect(ctx,group)
end

-- A zero-cost join changes only the departure marker, not its inventory,
-- carrier or any attached spans. Blueprint capture now records the join.
script.on_event('oe-join',function(event)
  local e = event.entity
  if not e or not e.valid or e.to_be_deconstructed() then return end
  local c = prototypes.mod_data['oe-catalogue'].data
  local ghost = e.type == 'entity-ghost'
  local p = c.parts[ghost and e.ghost_name or e.name]
  if not p or not p.source or p.direct or p.b == 0 or refusal(e.force,p.a,p.b,p.heated)
      or c.sources[p.source].kind ~= 'transport-belt' or p.a == p.b and not p.anchor then return end
  local id = e.unit_number
  local group = storage.active and storage.active[id]
  local tip = group and group.ports[id]
  if group and (not tip or tip.edges[e.direction]) then return end
  local name = part_name(p.item,p.a,p.b,p.anchor,true,nil,p.heated)
  local replacement = e.surface.create_entity{name=ghost and 'entity-ghost' or name,
    inner_name=ghost and name or nil,position=e.position,direction=e.direction,force=e.force,quality=e.quality}
  if not replacement then return end
  if not ghost then
    replacement.health,replacement.rotatable = e.health,false
    if e.last_user then replacement.last_user = e.last_user end
  end
  if e.valid and not e.destroy() then replacement.destroy(); return end
  if not group then return end
  for i,part in ipairs(group.parts) do if part == e then group.parts[i] = replacement end end
  tip.entity = replacement
  group.ports[id],group.ports[replacement.unit_number] = nil,tip
  storage.active[id],storage.active[replacement.unit_number] = nil,group
  connect({surface=replacement.surface,force=replacement.force,c=c,level=tip.level},tip,replacement.direction)
end)

return activate
