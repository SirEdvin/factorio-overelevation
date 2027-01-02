-- Exercise actual GUI events, including retention after changing modes and
-- clearing the choice on leaving the planner. Keep both materials in reach.
local red=defines.wire_connector_id.circuit_red
local function artwork(p,d,preview)
  local sources=prototypes.mod_data['oe-catalogue'].data.sources
  local belt=sources['fixture-transport-belt'].face['run'..d]
  local body=sources['fixture-splitter'].face['body'..d]
  local belts,bodies=0,0
  for _,o in pairs(rendering.get_all_objects('overelevation')) do
    if o.type=='animation' then
      if preview then assert(o.players and #o.players==1 and o.players[1]==p)
      else assert(not o.players) end
      if o.animation==belt then belts=belts+1 end
      if o.animation==body then bodies=bodies+1 end
    end
  end
  assert(belts==3 and bodies==1,'Wrong branch visuals: '..belts..'/'..bodies)
end

local function prepare(p)
  local s=p.surface
  local function put(name,x,y)
    return (assert(s.create_entity{name=name,force=p.force,direction=defines.direction.east,
      position={x,y},raise_built=true}))
  end
  storage.world=assert(s.find_entity('oe-merge-1-2-bundle-splitter',{-3.5,1}))
  assert(not storage.world.rotatable and storage.world.direction==4)
  storage.deck=game.surfaces['oe-deck-'..s.index..'-1']
  storage.native=assert(storage.deck.find_entity('oe-carrier-fixture-splitter',{-3.5,1}))
  storage.native.splitter_output_priority='right'
  storage.native.splitter_filter='iron-plate'
  storage.source=put('constant-combinator',-1.5,2.5)
  assert(storage.source.get_wire_connector(red,true).connect_to(storage.world.get_wire_connector(red,true)))
  -- The new body fits. Only the middle tile of its new upper branch is blocked.
  storage.obstacle=put('oe-part-2-2-transport-belt',-4.5,-1.5)
  put('oe-part-1-1-bundle-transport-belt',-2.5,1.5)
  put('oe-part-1-1-oe-support',-1.5,1.5)
  put('oe-node-1-1-bundle-transport-belt',-1.5,1.5)
  storage.output=assert(storage.deck.find_entity('oe-carrier-fixture-transport-belt',{-2.5,1.5}))
  assert(#storage.native.belt_neighbours.outputs==1)
  storage.turns=0
end

local function check(p,x,y,d,priority)
  local body=assert(p.surface.find_entity('oe-merge-1-2-bundle-splitter',{x,y}))
  local native=assert(storage.deck.find_entity('oe-carrier-fixture-splitter',{x,y}))
  assert(body.direction==d and native.direction==d,'Direction '..body.direction..'/'..native.direction)
  assert(native.splitter_filter.name=='iron-plate' and native.splitter_output_priority==priority)
  local pin=body.get_wire_connector(red,false)
  assert(pin.is_connected_to(storage.source.get_wire_connector(red,false)))
  assert(pin.is_connected_to(native.get_wire_connector(red,false),defines.wire_origin.script))
  assert(p.get_item_count('fast-transport-belt')==3 and p.get_item_count('bundle-transport-belt')==0)
  return body
end

for _,key in ipairs{'oe-rotate','oe-flip-horizontal'} do
  script.on_event(key,function()
    if storage.turns then storage.turns=storage.turns+1 end
  end)
end

local function capture(p,name)
  assert(not p.game_view_settings.show_entity_info)
  game.take_screenshot{player=p,position={-3.5,-1},zoom=1,resolution={448,288},
    show_gui=false,show_entity_info=false,path=name..'.png',force_render=true}
end

return function(p)
  if not p or not p.character then return end
  if storage.turns then
    if storage.turns==0 and not storage.hover and p.selected==storage.world then
      storage.hover=true;log('OE_HOVER')
    elseif storage.turns==1 and not storage.rejected then
      assert(storage.hover and check(p,-3.5,1,4,'right')==storage.world)
      assert(storage.output.valid and storage.native.belt_neighbours.outputs[1]==storage.output)
      assert(storage.obstacle.destroy{raise_destroy=true})
      storage.rejected=true;log('OE_REJECTED')
    elseif storage.turns==2 and not storage.rotated then
      assert(storage.rejected and not storage.world.valid)
      artwork(p,8,false)
      storage.rotated=check(p,-4,.5,8,'right');capture(p,'rotated');log('OE_ROTATED')
    elseif storage.turns==2 and p.selected==storage.rotated and not storage.again then
      storage.again=true;log('OE_HOVER_AGAIN')
    elseif storage.turns==3 then
      artwork(p,8,false)
      assert(storage.again);check(p,-3,.5,8,'left');capture(p,'flipped');log('OE_FLIPPED');return true
    end
    return
  end
  if not storage.began then
    p.force.technologies['oe-elevation-1'].researched=true
    p.force.technologies['oe-elevation-2'].researched=true
    p.game_view_settings.show_entity_info=false
    p.surface.always_day=true
    p.zoom=1
    p.teleport({.5,.5})
    p.get_main_inventory().clear()
    for id,n in pairs{['oe-ramp']=1,['oe-support']=1,['bundle-transport-belt']=3,['fast-transport-belt']=3} do
      assert(p.insert{name=id,count=n}==n)
    end
    assert(p.cursor_stack.set_stack{name='bundle-splitter',count=2})
    storage.began=game.tick
    return
  end
  if game.tick-storage.began==100 then log('OE_READY') end
  local frame = p.gui.left['oe-preview']
  local pick = frame and frame['oe-material']
  if not pick then
    if storage.merge and not storage.paid and p.surface.count_entities_filtered{name='oe-merge-1-2-bundle-splitter'}==1 then
      assert(p.surface.count_entities_filtered{name='oe-part-2-1-bundle-transport-belt'}==3)
      assert(p.surface.count_entities_filtered{type='entity-ghost'}==0)
      assert(p.get_item_count('fast-transport-belt')==3 and p.get_item_count('bundle-transport-belt')==0)
      artwork(p,4,false)
      storage.paid=true;log('OE_PAID')
    end
    if storage.paid and p.cursor_stack.valid_for_read and p.cursor_stack.name=='bundle-splitter' and not storage.reset then
      storage.reset=true;log('OE_RESET')
    end
    return
  end
  local mode = frame['oe-mode']
  assert(mode and #pick.items==3)
  if storage.reset then
    assert(pick.selected_index==1 and frame.status.caption[1]=='oe.branch')
    prepare(p);log('OE_FRESH');return
  elseif storage.paid then
    assert(pick.selected_index==3 and mode.switch_state=='right')
    if not storage.retained then storage.retained=true;log('OE_RETAINED') end
  elseif pick.selected_index==1 then
    assert(frame.status.caption[1]=='oe.branch')
    if not storage.waiting then storage.waiting=true;log('OE_PICK') end
  elseif pick.selected_index==3 then
    assert(frame.status.caption[1]=='oe.confirm',serpent.line(frame.status.caption))
    if not storage.chosen then storage.chosen=true;log('OE_CHOSEN') end
    if mode.switch_state=='right' and not storage.merge then
      assert(tonumber(frame.status.caption[2])==2 and tonumber(frame.status.caption[3])==1)
      artwork(p,4,true)
      storage.merge=true;capture(p,'preview');log('OE_MERGE')
    end
  end
end
