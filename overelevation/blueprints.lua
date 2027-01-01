local config = require('splitter-settings')
local pipes = require('pipe-routes')
local events = defines.events

script.on_event(events.on_player_setup_blueprint,function(event)
  local bp = event.record or event.stack
  if not bp or not storage.active then return end
  for index,e in pairs(event.mapping.get()) do
    local group = e.valid and storage.active[e.unit_number]
    if group and group.body==e then
      bp.set_blueprint_entity_tag(index,'oe_splitter',config.snapshot(group.splitter,group.side))
    end
  end
end)

script.on_event(events.on_pre_build,function(event)
  if event.flip_horizontal==event.flip_vertical then
    if storage.reflections then storage.reflections[event.player_index]=nil end
    return
  end
  storage.reflections = storage.reflections or {}
  storage.reflections[event.player_index] = event.tick
end)

-- Wait for the whole stamp, not the first ghost. Pending work is an
-- explicit list of this placement's entities, never a surface scan.
local function settle()
  local batch = storage.pipe_stamp
  storage.pipe_stamp = nil
  script.on_event(events.on_tick,nil)
  local c = prototypes.mod_data['oe-catalogue'].data
  for _,e in ipairs(batch.ends) do
    if e.valid and not e.to_be_deconstructed() then pipes.stamp(e,c,batch.members) end
  end
end
script.on_load(function()
  if storage.pipe_stamp then script.on_event(events.on_tick,settle) end
end)

return function(e,part,c,event,ghost)
  local source = c.sources[part.source]
  if not source then return end
  if source.kind=='splitter' then
    local tags = ghost and e.tags or event.tags
    if not tags or type(tags.oe_splitter)~='table' then return end
    if ghost then
      if storage.reflections and storage.reflections[event.player_index]==event.tick then
        tags.oe_splitter.flip = not tags.oe_splitter.flip
        e.tags=tags
      end
    else
      storage.splitter_settings = storage.splitter_settings or {}
      storage.splitter_settings[e.unit_number] = tags.oe_splitter
    end
  elseif source.kind=='pipe' and ghost then
    if not storage.pipe_stamp then
      storage.pipe_stamp={ends={},members={}}
      script.on_event(events.on_tick,settle)
    end
    local batch=storage.pipe_stamp
    if part.anchor or part.a~=part.b then batch.ends[#batch.ends+1]=e
    else batch.members[e.unit_number]=true end
  end
end
