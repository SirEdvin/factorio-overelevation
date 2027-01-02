-- Mark a paid crossing before the save. After reload, robots get power and
-- return each paid item. A second crossing has cargo on the actual lines.
local east = defines.direction.east
local belt, ramp = 'transport-belt','oe-ramp'
local function put(s,name,x,y,q)
  local e = assert(s.create_entity{name=name,position={x+.5,y+.5},direction=east,force='player',quality=q,raise_built=true})
  assert(e.valid)
  return e
end

local function crossing(s,y,quality)
  local parts = {}
  local function add(item,x,a,b,q)
    parts[#parts+1] = put(s,'oe-part-' .. a .. '-' .. b .. '-' .. item,x,y,q)
  end
  for _, row in ipairs{{0,0,1},{9,1,0}} do
    add(ramp,row[1]+1,row[2],row[3])
    for i=0,2 do add(belt,row[1]+i,row[2],row[3],quality) end
  end
  for x=3,8 do add(belt,x,1,1,quality) end
  local mouth = {name='oe-mouth-transport-belt',quality=quality or 'normal'}
  local input = assert(s.find_entity(mouth,{.5,y+.5}))
  local output = assert(s.find_entity(mouth,{11.5,y+.5}))
  local deck = input.linked_belt_neighbour.surface
  return {parts=parts,input=input,output=output,deck=deck,y=y}
end

local function setup()
  local s = game.create_surface('oe-removal')
  s.generate_with_lab_tiles = true
  s.request_to_generate_chunks({0,0},2)
  s.force_generate_chunk_requests()
  game.forces.player.technologies['oe-elevation-2'].research_recursive()
  storage.s=s
  storage.quality = script.active_mods.quality and 'uncommon' or 'normal'
  storage.bulk = crossing(s,0,storage.quality)
  storage.live = crossing(s,4)
  storage.feed,storage.sink = put(s,belt,-1,4),put(s,belt,12,4)
  storage.sent,storage.delivered=0,0
  storage.port = assert(s.create_entity{name='roboport',position={6,10},force='player'})
  storage.chest = put(s,'storage-chest',9,10)
  storage.wet = put(s,'oe-node-2-2-pipe',5,4)
  storage.foot = put(s,'oe-part-2-2-oe-support',5,4)
  storage.water = assert(s.find_entity('oe-fluid-2-pipe',{5.5,4.5}))
  assert(storage.water.insert_fluid{name='water',amount=70,temperature=25}==70)
end

local function reject(e)
  e.order_deconstruction('player')
  assert(e.valid and not e.to_be_deconstructed(), 'Marked loaded ' .. e.name)
end

return function(step,warm)
  if step == 1 then setup(); game.speed=16 end
  local s,r,b = storage.s,storage.live,storage.bulk
  if step <= 620 and storage.feed.get_transport_line(1).insert_at_back('iron-plate') then storage.sent=storage.sent+1 end
  if step == 550 then
    local piece = b.parts[10]
    assert(piece.order_deconstruction('player'))
    local carrier = {name='oe-carrier-transport-belt',quality=storage.quality}
    assert(not b.deck.find_entity(carrier,{4.5,.5}))
    piece.cancel_deconstruction('player')
    assert(b.deck.find_entity(carrier,{4.5,.5}))
    for i=#b.parts,1,-1 do assert(b.parts[i].order_deconstruction('player')) end
    assert(not b.input.valid and not b.output.valid)
    assert(storage.sink.get_transport_line(1).get_item_count()>0)
    reject(r.parts[11]); reject(storage.foot)
    game.speed=1
  elseif step == 650 or step == 651 then
    for _, e in ipairs(b.parts) do assert(e.valid and e.to_be_deconstructed()) end
    assert(r.input.valid and r.output.valid and storage.water.get_fluid_segment_fluid(1).amount==70)
    if not warm then
      local p = assert(game.get_player(1))
      p.set_controller{type=defines.controllers.god}
      assert(p.teleport({4.5,3.5},s))
      p.get_main_inventory().clear()
      local function refused(e)
        local name,pos,q,h,d = e.name,e.position,e.quality,e.health,e.direction
        p.mine_entity(e)
        local parts = s.find_entities_filtered{name=name,position=pos}
        assert(#parts==1 and parts[1].quality==q and parts[1].health==h and parts[1].direction==d,name)
        assert(p.get_main_inventory().get_item_count()==0,'Refund on refusal')
        return parts[1]
      end
      storage.foot=refused(storage.foot)
      assert(storage.water.valid and storage.water.get_fluid_segment_fluid(1).amount==70,'Lost water')
      r.parts[11]=refused(r.parts[11])
      reject(storage.foot); reject(r.parts[11])
      assert(storage.port.get_inventory(defines.inventory.roboport_robot).insert{name='construction-robot',count=10}==10)
      log('OE_REFUSAL robot=2 hand=2')
    end
  elseif step == 680 then
    local drained = storage.water.remove_fluid(1,70)
    assert(drained and drained.name=='water' and drained.amount==70 and drained.temperature==25)
    assert(game.get_player(1).mine_entity(storage.foot))
    assert(not storage.water.valid and storage.wet.valid)
  elseif step == 1400 then
    assert(storage.sent == storage.delivered and storage.sent>0)
    assert(game.get_player(1).mine_entity(r.parts[11]))
    assert(not r.deck.find_entity('oe-carrier-transport-belt',{5.5,4.5}))
    local inv = game.get_player(1).get_main_inventory()
    assert(inv.get_item_count(belt)==1 and inv.get_item_count('oe-support')==1 and inv.get_item_count()==2)
    -- Reuse the five surviving span tiles and both live ramps. No other
    -- payment should be necessary to restore the missing sixth tile.
    local request = assert(s.create_entity{name='entity-ghost',inner_name='oe-part-1-1-transport-belt',
      position={5.5,4.5},direction=east,force='player',raise_built=true})
    assert(inv.remove{name=belt,count=1}==1)
    local _,real=request.revive{raise_revive=true}
    assert(real and real.valid and r.deck.find_entity('oe-carrier-transport-belt',{5.5,4.5}))
    assert(r.input.valid and r.output.valid and inv.get_item_count()==1)
  elseif step == 2400 then
    storage.stale = assert(s.create_entity{name='entity-ghost',inner_name='oe-part-1-1-oe-support',
      position={29.5,10.5},direction=east,force='player',raise_built=true})
    assert(storage.chest.insert{name='oe-support',count=1}==1)
  elseif step > 2400 and storage.stale.valid then
    for _, bot in pairs(s.find_entities_filtered{type='construction-robot'}) do
      if bot.get_inventory(defines.inventory.robot_cargo).get_item_count('oe-support')==1 then
        assert(storage.stale.destroy())
        storage.obstacle=put(s,'wooden-chest',29,10)
        log('OE_CANCEL in_flight=1')
        break
      end
    end
    assert(step<3300,'No pickup')
  elseif step == 4600 then
    assert(storage.obstacle and storage.obstacle.valid and not storage.stale.valid)
    assert(storage.chest.get_item_count('oe-support')==1)
    for _, e in ipairs(b.parts) do assert(not e.valid) end
    assert(storage.chest.get_item_count{name=belt,quality=storage.quality}==12 and storage.chest.get_item_count(ramp)==2)
    assert(storage.chest.get_item_count()==15)
    assert(s.count_entities_filtered{name={'entity-ghost','item-request-proxy','item-on-ground'}}==0)
    assert(b.deck.count_entities_filtered{area={{0,0},{12,1}},force='player'}==0)
    log('OE_REMOVED belts=12 quality=' .. storage.quality .. ' ramps=2 drained=' .. storage.delivered)
  end
  if not warm then
    storage.port.energy=100000000
    local line=storage.sink.get_transport_line(1)
    storage.delivered=storage.delivered+line.remove_item('iron-plate')
  end
  return step==650 or step==4600
end
