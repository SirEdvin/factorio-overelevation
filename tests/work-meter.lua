-- Appended to control.lua only in a disposable diagnostic copy of the ZIP.
-- Count calls, never elapsed time; inspect actual subscriptions after reload.
local counters={}
local function count(key)
  counters[key]=(counters[key] or 0)+1
end
local function wrap(module,key)
  local original=assert(module[key])
  module[key]=function(...)
    count(key)
    return original(...)
  end
end
wrap(require('route'),'local_parts')
for _,key in ipairs{'install','discard','join','terminal'} do wrap(require('carriers'),key) end
for _,id in ipairs{events.script_raised_built,events.script_raised_destroy,events.on_robot_built_entity,
    events.on_built_entity,events.on_player_mined_entity,events.on_marked_for_deconstruction} do
  local original=assert(script.get_event_handler(id))
  local filters=assert(script.get_event_filter(id))
  script.on_event(id,function(event)
    count('events')
    return original(event)
  end,filters)
end
remote.add_interface('oe-meter',{read=function()
  local snapshot=counters
  counters={}
  snapshot.tick=script.get_event_handler(events.on_tick)~=nil
  return snapshot
end})
