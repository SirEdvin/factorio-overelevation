-- Rotate around the paid footing. The body always overlaps its old half,
-- while the 1x3 incline moves to a different quadrant. Stage the new paid
-- proxies and player wires before retiring anything from the old assembly.
local build = require('construction')
local route = require('route')
local remove = require('removal')
local activate = require('activation')
local refusal = require('access')
local config = require('splitter-settings')

local function transform(t,key)
  if key == 'rotate' or key == 'reverse-rotate' then
    t.direction = (t.direction + (key == 'rotate' and 4 or -4)) % 16
  else
    t.direction = ((key == 'flip-horizontal' and 0 or 8) - t.direction) % 16
    t.side = -t.side
  end
end

local function wires(old,new,native)
  for _,id in ipairs{defines.wire_connector_id.circuit_red,defines.wire_connector_id.circuit_green} do
    local pin = old.get_wire_connector(id,false)
    if pin then
      for _,wire in pairs(pin.connections) do
        if wire.target.owner ~= native and not new.get_wire_connector(id,true).connect_to(wire.target,true,wire.origin) then
          return false
        end
      end
    end
  end
  return true
end

local function turn(player,key)
  local body = player.selected
  if not body or not storage.active or player.cursor_ghost or player.cursor_stack and player.cursor_stack.valid_for_read then return end
  local group = storage.active[body.unit_number]
  if not group or group.body ~= body or not group.side or body.force ~= player.force or
      player.surface ~= body.surface or not player.can_reach_entity(body) then return end
  local action = defines.input_action
  local flip = key == 'flip-horizontal' or key == 'flip-vertical'
  local permissions = player.permission_group
  if permissions and not permissions.allows_action(flip and action.flip_entity or action.rotate_entity) then return end
  local c = prototypes.mod_data['oe-catalogue'].data
  local p = c.parts[body.name]
  local reason = refusal(body.force,p.a,p.b,p.heated)
  if reason then return player.print(reason) end
  local foot = group.parts[1]
  local t = {x=foot.position.x,y=foot.position.y,source=p.source,heated=p.heated,branch=c.parts[group.parts[4].name].source,
    direction=body.direction,side=group.side,level=p.a,target=p.b,merge=p.role=='merge',quality=body.quality.name}
  transform(t,key)
  local plan = build.assembly(c,t)
  local function blocked() player.print{'oe.blocked'} end
  if not plan or #plan ~= #group.parts then return blocked() end
  local v = route.vectors[t.direction]
  local side = {x=t.x-t.side*v[2],y=t.y+t.side*v[1]}
  for _,row in ipairs(route.local_parts(body.surface,side,c)) do
    if row.entity ~= body and route.occupies(c,row.part,p.a) then return blocked() end
  end
  for i,spec in ipairs(plan) do
    local old = group.parts[i]
    if not old.valid or old.to_be_deconstructed() or old.force ~= player.force or not player.can_reach_entity(old)
        or spec.item ~= c.parts[old.name].item then return blocked() end
    if i>=3 then
      if not route.can_place(player,spec) then return blocked() end
      for _,row in ipairs(route.local_parts(body.surface,spec.position,c)) do
        if route.occupies(c,row.part,p.a) or route.occupies(c,row.part,p.b) then return blocked() end
      end
    end
  end
  local groups = remove.affected(body)
  if remove.loaded(groups) then return player.print{'oe.loaded'} end
  local saved = config.snapshot(group.splitter)
  local staged = {}
  local function rollback()
    for _,e in pairs(staged) do e.destroy() end
    blocked()
  end
  for i=2,#plan do
    local spec = plan[i]
    -- Incline members in the active group are stored in travel order.
    local old = group.parts[t.merge and i>=4 and 10-i or i]
    local e = body.surface.create_entity{name=spec.name,position=spec.position,direction=t.direction,
      force=body.force,quality=old.quality}
    if not e then return rollback() end
    staged[i] = e
    e.health,e.rotatable = old.health,false
    if old.last_user then e.last_user = old.last_user end
  end
  if not wires(body,staged[2],group.splitter) then return rollback() end
  remove.detach(groups)
  for i=2,#group.parts do group.parts[i].destroy() end
  foot.direction = t.direction
  activate(staged[2],p,c)
  local installed = assert(storage.active[staged[2].unit_number])
  config.apply(installed.splitter,saved,flip)
end

return {transform=transform,turn=turn}
