local refusal = require('access')
local thermal = require('thermal')
script.on_nth_tick(10,thermal.update)
local activate = require('activation')
local route = require('route')
local planner = require('planner')
local editor = require('splitter-editor')
local blueprint = require('blueprints')
local events = defines.events
-- Match native movement even at a ground/deck handoff. Keep the ordinary
-- on_tick slot free for the blueprint batch handler.
script.on_nth_tick(1,require('cargo'))
script.on_event(events.on_selected_entity_changed,require('views').highlight)

script.on_event({events.on_gui_selection_state_changed,events.on_gui_switch_state_changed},function(event)
  if not planner.change(event) then editor.change(event) end
end)

-- Identical ground-foot masks intentionally stack. Native collision checks
-- alone therefore permit a second payment for the *same* tower member.
local function conflicting_foot(e,part,c)
  for _,row in ipairs(route.local_parts(e.surface,e.position,c)) do
    local other = row.entity
    if other ~= e and route.occupies(c,row.part,part.a) and
        (e.type == 'entity-ghost' or other.type ~= 'entity-ghost') then
      local old = row.part
      if not old.source or old.heated ~= part.heated or old.a ~= part.a or old.b ~= part.b or other.force ~= e.force or
          not old.anchor and c.sources[old.source].kind ~= 'splitter' then return true end
    end
  end
  return false
end

-- Never rely on blueprint tags for authorization. Even the foot under an
-- inclined splitter needs the upper port's research, in either build order.
local function built(event)
  local e = event.entity
  if not e.valid then return end
  if e.type=='heat-pipe' then return thermal.built(e) end
  local c = prototypes.mod_data['oe-catalogue'].data
  local ghost = e.type == 'entity-ghost'
  local part = c.parts[ghost and e.ghost_name or e.name]
  if not part then return end
  if event.name == events.on_cancelled_deconstruction and storage.repairs then
    storage.repairs[e.unit_number] = nil
  end
  local force = e.force
  local reason = refusal(force, part.a, part.b, part.heated)
  if part.structure == 'oe-support' and conflicting_foot(e,part,c) then reason = reason or {'oe.blocked'} end
  if not reason then
    blueprint(e,part,c,event,ghost)
    if not ghost then activate(e,part,c) end
    return
  end
  if event.name == events.on_cancelled_deconstruction then return end
  local surface,pos,quality = e.surface,e.position,e.quality
  if e.destroy() and not ghost then
    surface.spill_item_stack{position=pos,stack={name=part.item,count=1,quality=quality},
      allow_belts=false,force=force}
  end
  local recipient = event.player_index and game.get_player(event.player_index) or force
  recipient.print(reason)
end

local parts = {{filter='type',type='simple-entity-with-owner'},{filter='type',type='heat-pipe'}}
local both = {parts[1],parts[2], {filter='ghost_type',type='simple-entity-with-owner'}}
-- Filter by generated names rather than handling every chest in the factory.
for name,p in pairs(prototypes.mod_data['oe-catalogue'].data.parts) do
  if p.source and prototypes.mod_data['oe-catalogue'].data.sources[p.source].kind == 'splitter' then
    parts[#parts+1] = {filter='name',name=name}
    both[#both+1] = parts[#parts]
    both[#both+1] = {filter='ghost_name',name=name}
  end
end
script.on_event(events.on_built_entity, built, both)
script.on_event(events.script_raised_built, built, both)
script.on_event(events.on_robot_built_entity, built, parts)
script.on_event(events.script_raised_revive, built, parts)
script.on_event(events.on_space_platform_built_entity, built, parts)
script.on_event(events.on_cancelled_deconstruction, built, parts)
local removal = require('removal')
local upgrade = require('cold-decks')
removal.register(parts)
script.on_configuration_changed(function()
  planner.reset()
  -- Recreate cached icons with the current size, never their payloads.
  for _,obj in pairs(storage.cargo_views or {}) do if obj.valid then obj.destroy() end end
  storage.cargo_views=nil
  removal.reconfigure()
  upgrade()
end)
