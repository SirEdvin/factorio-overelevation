local carriers = require('carriers')
local views = require('views')
local activate = require('activation')
local close_editor = require('splitter-editor').close
local name = require('parts').name
local pipes = require('pipe-routes')
local build = require('construction')
local events = defines.events

-- A node owns its sloping tiles and the connections to its neighbours,
-- not the neighbouring nodes. A span owns only its interior.
local function affected(e)
  local group = storage.active and storage.active[e.unit_number]
  if not group then return end
  local groups = {}
  for _, tip in pairs(group.ports) do
    for _, edge in pairs(tip.edges) do groups[#groups+1] = edge end
  end
  groups[#groups+1] = group
  return groups
end

local function loaded(groups)
  for _, group in ipairs(groups) do
    local start = group.ends and group.ends[1].tip
    if start and start.source.kind ~= 'pipe' and start.native.valid then
      for i=1,start.native.get_max_transport_line_index() do
        if start.native.get_transport_line(i).get_item_count() > 0 then return true end
      end
    end
    for _, native in ipairs(group.native) do
      if native.valid then
        if native.type == 'pipe' then
          if carriers.fluid(native) then return true end
        else
          for i=1,native.get_max_transport_line_index() do
            if native.get_transport_line(i).get_item_count() > 0 then return true end
          end
        end
      end
    end
  end
  return false
end

local function detach(groups)
  for _, group in ipairs(groups) do
    if group.body then close_editor(group) end
    local start = group.ends and group.ends[1].tip
    if start and start.source.kind == 'transport-belt' and start.entity.valid and start.native.valid then
      carriers.terminal(start,true)
    end
    for _, endpoint in ipairs(group.ends or {}) do
      endpoint.tip.edges[endpoint.face] = nil
      views.bend(endpoint.tip)
    end
    for _, part in ipairs(group.parts) do
      if part.valid then storage.active[part.unit_number] = nil end
    end
    carriers.discard(group)
  end
end

-- In 2.1 changing minable_flag in on_pre_player_mined_item is too late.
-- Rebind just the payment proxy while the refund is still in the mining
-- buffer. Never recreate the carrier, disturb its links or replay cargo.
local function restore(e,buffer)
  local id = e.unit_number
  local group = storage.active[id]
  local replacement = assert(e.surface.create_entity{name=e.name,position=e.position,
    force=e.force,direction=e.direction,quality=e.quality})
  replacement.health, replacement.rotatable = e.health,false
  if e.last_user then replacement.last_user = e.last_user end
  if group.body == e then
    for _,id in ipairs{defines.wire_connector_id.circuit_red,defines.wire_connector_id.circuit_green} do
      local wire = e.get_wire_connector(id,false)
      if wire then
        local pin = replacement.get_wire_connector(id,true)
        for _,connection in pairs(wire.connections) do
          assert(pin.connect_to(connection.target,false,connection.origin))
        end
      end
    end
    group.body = replacement
    for _,port in pairs(group.ports) do if port.entity == e then port.entity = replacement end end
  end
  local item = prototypes.mod_data['oe-catalogue'].data.parts[e.name].item
  buffer.remove{name=item,quality=e.quality,count=1}
  for i,part in ipairs(group.parts) do if part == e then group.parts[i] = replacement end end
  local tip = group.ports[id]
  if tip then
    tip.entity = replacement
    group.ports[id],group.ports[replacement.unit_number] = nil,tip
  end
  storage.active[id],storage.active[replacement.unit_number] = nil,group
end

local function pipe_continuation(tile,tip,c)
  local d = tip.edges[4] and 4 or 8
  local function opposite(edge)
    if not edge then return end
    local ends=edge.ends
    return (ends[1].tip==tip and ends[2].tip or ends[1].tip).entity
  end
  local first,last=tip.edges[(d+8)%16],tip.edges[d]
  if not first or not last or #first.parts+#last.parts+2>c.span then return end
  local parts={tile,opposite(first),opposite(last),axis=d}
  for _,edge in ipairs{first,last} do
    for _,part in ipairs(edge.parts) do parts[#parts+1]=part end
  end
  return parts
end

-- Remember the two actual directed edges before a mark detaches them.
-- A line of coincident paid tiles is not evidence that these were joined.
local function continuation(foot,groups,c)
  if #groups ~= 3 or c.parts[foot.name].structure ~= 'oe-support' then return end
  local node = groups[3]
  if node.body then return end
  local tile = node.parts[2]
  local tip = node.ports[tile.unit_number]
  if tip and tip.source.kind=='pipe' then return pipe_continuation(tile,tip,c) end
  if not tip or tip.source.kind ~= 'transport-belt' then return end
  local d = tile.direction
  local incoming,outgoing = tip.edges[(d+8)%16],tip.edges[d]
  if not incoming or not outgoing or incoming.ends[2].tip ~= tip or outgoing.ends[1].tip ~= tip
      or #incoming.parts + #outgoing.parts + 2 > c.span then return end
  local parts = {tile,incoming.ends[1].tip.entity,outgoing.ends[2].tip.entity}
  for _,edge in ipairs{incoming,outgoing} do
    for _,part in ipairs(edge.parts) do parts[#parts+1] = part end
  end
  return parts
end

local function reconnect_pipe(parts,c,buffer)
  local tile,d=parts[1],parts.axis
  local function live(e)
    local group=storage.active[e.unit_number]
    return group and group.ports[e.unit_number]
  end
  local a,b=live(parts[2]),live(parts[3])
  if not a or not b or a.edges[d] or b.edges[(d+8)%16] or #parts-1>c.span then return end
  local wanted=pipes.span(a,b,d,#parts-1)
  if not wanted then return end
  local old={}
  local axis=d==4 and 'x' or 'y'
  for i,e in ipairs(parts) do
    if i~=2 and i~=3 then
      local index=e.position[axis]-a.position[axis]
      local spec=wanted[index]
      if storage.active[e.unit_number] or not spec or old[index] or spec.position.x~=e.position.x or
          spec.position.y~=e.position.y then return end
      old[index]=e
    end
  end
  local bill={}
  pipes.reconcile(c,bill,old,wanted)
  -- The mining buffer receives surplus, but never funds missing material.
  build.fulfill(tile.surface,tile.force,bill,nil,buffer)
end

local function reconnect(parts,c,buffer)
  -- Robots can take minutes to arrive. Reject the old intent if any of
  -- its witnesses disappeared, changed owner or joined a demolition order.
  for _,part in ipairs(parts) do
    if not part.valid or part.to_be_deconstructed() or part.force ~= parts[1].force then return end
  end
  local tile = parts[1]
  if storage.active[tile.unit_number] then return end
  if parts.axis then return reconnect_pipe(parts,c,buffer) end
  local p = c.parts[tile.name]
  local id = name(p.item,p.a,p.b,nil,nil,nil,p.heated)
  local flat = tile.surface.create_entity{name=id,position=tile.position,direction=tile.direction,
    force=tile.force,quality=tile.quality}
  if not flat then return end
  flat.health = tile.health
  if tile.last_user then flat.last_user = tile.last_user end
  if not tile.destroy() then flat.destroy(); return end
  activate(flat,c.parts[id],c)
end

local function attempt(event)
  local e = event.entity
  local id = e.unit_number
  local c = prototypes.mod_data['oe-catalogue'].data
  if not c.parts[e.name] then return end
  if storage.splitter_settings and event.name~=events.on_marked_for_deconstruction then
    storage.splitter_settings[id]=nil
  end
  local repairs = storage.repairs
  if repairs and repairs[id] then
    local parts = repairs[id]
    repairs[id] = nil
    reconnect(parts,c,event.buffer)
    return
  end
  local groups = affected(e)
  if not groups then return end
  local robot = event.name == events.on_marked_for_deconstruction
  if loaded(groups) then
    local recipient = event.player_index and game.get_player(event.player_index) or e.force
    recipient.print{'oe.loaded'}
    if robot then
      e.cancel_deconstruction(e.force)
    else
      restore(e,event.buffer)
    end
  else
    -- Stop accepting cargo now, not when the robot arrives. Native marks
    -- survive a save; cancellation wakes only this assembly via built().
    local parts = continuation(e,groups,c)
    detach(groups)
    if parts and robot then
      storage.repairs = storage.repairs or {}
      storage.repairs[id] = parts
    elseif parts then reconnect(parts,c,event.buffer) end
  end
end

local function removed(event)
  if storage.splitter_settings then storage.splitter_settings[event.entity.unit_number]=nil end
  if storage.repairs then storage.repairs[event.entity.unit_number] = nil end
  local groups = affected(event.entity)
  if groups then detach(groups) end
end

-- Factorio removes missing prototypes before configuration_changed, without
-- mining events. Invalidate those owners and their incident spans only. An
-- intact over-limit span stays usable until edited; don't rebuild live lines.
local function reconfigure()
  local active=storage.active or {}
  local seen,broken,edges,nodes={},{},{},{}
  local function invalidate(group)
    if broken[group] then return end
    broken[group]=true
    if group.ends then edges[#edges+1]=group;return end
    for _,tip in pairs(group.ports) do
      for _,edge in pairs(tip.edges) do invalidate(edge) end
    end
    nodes[#nodes+1]=group
  end
  for _,group in pairs(active) do
    if not seen[group] then
      seen[group]=true
      for _,part in ipairs(group.parts) do if not part.valid then invalidate(group) end end
      for _,e in ipairs(group.native) do if not e.valid then invalidate(group) end end
    end
  end
  if loaded(edges) or loaded(nodes) then
    error('Overelevation: a removed prototype broke a loaded route. Restore the original save, mods and settings, then drain and dismantle affected routes before changing them.')
  end
  detach(edges);detach(nodes)
  -- Invalid entities no longer expose their old unit numbers.
  for id,group in pairs(active) do if broken[group] then active[id]=nil end end
  for group in pairs(seen) do
    if not broken[group] then views.refresh(group) end
  end
  for id,parts in pairs(storage.repairs or {}) do
    for _,part in ipairs(parts) do if not part.valid then storage.repairs[id]=nil;break end end
  end
end

local function register(parts)
  script.on_event(events.on_marked_for_deconstruction,attempt,parts)
  script.on_event(events.on_player_mined_entity,attempt,parts)
  script.on_event(events.on_robot_mined_entity,attempt,parts)
  script.on_event(events.on_space_platform_mined_entity,attempt,parts)
  script.on_event(events.script_raised_destroy,removed,parts)
  script.on_event(events.on_entity_died,removed,parts)
end

return {register=register,affected=affected,loaded=loaded,detach=detach,reconfigure=reconfigure}
