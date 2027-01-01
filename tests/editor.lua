-- Click the paid body (six tiles west of the character), change priority,
-- close the panel and reopen it. The private surface must stay hidden.
return function(p)
  if not p or not p.character then return end
  if not storage.began then
    storage.began=game.tick
    p.force.technologies['oe-elevation-1'].researched=true
    local function put(name,x,y)
      return (assert(p.surface.create_entity{name=name,position={x,y},force=p.force,
        direction=defines.direction.east,raise_built=true}))
    end
    put('oe-part-1-1-oe-support',-5.5,.5)
    storage.body=put('oe-part-1-1-splitter',-5.5,1)
    local id=defines.wire_connector_id.circuit_red
    local source=put('constant-combinator',-7.5,3.5)
    assert(source.get_wire_connector(id,true).connect_to(storage.body.get_wire_connector(id,true)))
    storage.deck=assert(game.surfaces['oe-deck-'..p.surface.index..'-1'].find_entity('oe-carrier-splitter',{-5.5,1}))
    p.game_view_settings.show_entity_info=false
    p.surface.always_day=true
    p.zoom=1
    p.teleport({.5,.5})
  end
  local step=game.tick-storage.began
  if step==90 then log('OE_READY') end
  if p.selected==storage.body and not storage.hover then storage.hover=true;log('OE_HOVER') end
  local frame=p.gui.screen['oe-splitter']
  assert(p.surface==storage.body.surface)
  if frame and not storage.opened then
    assert(p.opened==frame and storage.hover)
    storage.opened=true; log('OE_OPEN')
  elseif frame and storage.closed then
    assert(storage.deck.splitter_input_priority=='left')
    assert(storage.deck.get_or_create_control_behavior().set_output_side)
    log('OE_REOPEN')
    return true
  elseif frame and not storage.changed and storage.deck.splitter_input_priority=='left' then
    storage.changed=true;log('OE_CHANGED')
  elseif frame and storage.changed and not storage.wired and storage.deck.get_or_create_control_behavior().set_output_side then
    storage.wired=true;log('OE_WIRED')
  elseif not frame and storage.wired and not storage.closed then
    storage.closed=true;log('OE_CLOSED')
  end
end
