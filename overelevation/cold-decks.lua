-- Upgrade pre-heating saves without replacing loaded belts or splitters.
-- A 2.1 pipe cannot teleport between surfaces. Unlink it first so that
-- Factorio apportions only this box's share, not the entire fluid system.
local thermal = require('thermal')
local carriers = require('carriers')
local views = require('views')

local function move_pipe(group,i,e,level)
  local target=carriers.deck(e.surface,level,e.position)
  local links=e.get_fluid_box_linked_connections()
  for _,link in pairs(links) do e.remove_fluid_box_linked_connection(link.this_linked_connection_id) end
  local f=e.get_fluid(1)
  local new=assert(target.create_entity{name=e.name,position=e.position,force=e.force,quality=e.quality})
  new.destructible,new.rotatable,new.operable=false,false,false
  if f then
    assert(math.abs(new.set_fluid(1,f)-f.amount)<.001,'Overelevation: unable to migrate stored fluid safely')
  end
  for _,link in pairs(links) do
    local id=link.this_linked_connection_id
    new.add_fluid_box_linked_connection(id,link.other_entity,link.other_linked_connection_id)
    assert(new.get_fluid_box_linked_connection(id)==link.other_entity)
  end
  group.native[i]=new
  for _,tip in pairs(group.ports) do if tip.native==e then tip.native=new end end
  assert(e.destroy())
end

local function upgrade()
  for index,decks in pairs(storage.decks or {}) do
    local world=game.get_surface(index)
    if world then
      for level,s in pairs(decks) do if s.valid then thermal.associate(world,s,level) end end
    end
  end
  local seen={}
  for _,group in pairs(storage.active or {}) do
    if not seen[group] and thermal.cold(group.parts[1].surface) then
      seen[group]=true
      for i,e in ipairs(group.native) do
        local level=e.name:match('^oe%-fluid%-(%d+)%-')
        if level and e.surface==group.parts[1].surface then move_pipe(group,i,e,tonumber(level)) end
      end
      thermal.install(group)
    end
  end
end

local function clear(event)
  local decks=storage.decks and storage.decks[event.surface_index]
  if not decks then return end
  storage.decks[event.surface_index]=nil
  for id,group in pairs(storage.active or {}) do
    local part=group.parts[1]
    if part.valid and part.surface.index==event.surface_index then
      thermal.discard(group)
      views.discard(group)
      storage.active[id]=nil
      if storage.splitter_settings then storage.splitter_settings[id]=nil end
    end
  end
  for _,s in pairs(decks) do if s.valid then game.delete_surface(s) end end
end

script.on_event({defines.events.on_pre_surface_deleted,defines.events.on_pre_surface_cleared},clear)
script.on_event(defines.events.on_force_created,function(event)
  for _,decks in pairs(storage.decks or {}) do
    for _,s in pairs(decks) do if s.valid then event.force.set_surface_hidden(s,true) end end
  end
end)
return upgrade
