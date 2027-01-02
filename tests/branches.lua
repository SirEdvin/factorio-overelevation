-- Exercise the real planner, not hand-placed private splitter prototypes.
local build = require('__overelevation__.construction')
local function quote(player,merge)
  local t = {source='fixture-splitter',level=2,target=3,direction=defines.direction.east,
    quality='normal',side=1,merge=merge,x=.5,y=.5}
  local inv = player.get_main_inventory()
  inv.clear()
  for item,n in pairs{['oe-support']=1,['oe-ramp']=1,['bundle-splitter']=1,
      ['bundle-transport-belt']=3,['fast-transport-belt']=3} do
    assert(inv.insert{name=item,count=n}==n)
  end
  local speed=prototypes.entity[t.source].belt_speed
  local matches={}
  for _,source in pairs(prototypes.mod_data['oe-catalogue'].data.sources) do
    if source.kind=='transport-belt' and prototypes.entity[source.name].belt_speed==speed then
      matches[#matches+1]=source.item
    end
  end
  table.sort(matches)
  local bill,err=build.plan(player,t)
  log('OE_BRANCH speed=' .. speed .. ' matches=' .. serpent.line(matches) .. ' bill=' ..
    serpent.line(bill) .. ' reason=' .. serpent.line(err) .. ' stock=' .. inv.get_item_count())
  assert(#matches==2 and #matches*3+3==inv.get_item_count())
  assert(not bill and err[1]=='oe.branch' and not build.commit(player,t,bill))
  t.branch='transport-belt'
  assert(not build.plan(player,t),'Accepted a slower belt')
  t.branch='fast-transport-belt'
  local other=assert(build.plan(player,t))
  assert(other[4].item=='fast-transport-belt')
  t.branch='fixture-transport-belt'
  assert(not build.commit(player,t,other) and inv.get_item_count()==9)
  bill,err=build.plan(player,t)
  assert(not err and #bill==6,serpent.line(err))
  for i=4,6 do
    assert(bill[i].item=='bundle-transport-belt')
    assert(bill[i].position.x==.5+(merge and -1 or 1)*(i-3))
  end
  log('OE_CHOICE merge='..tostring(merge)..' wrong-speed=0 stale=0 selected=3')
end

local vectors = require('__overelevation__.route').vectors
local red = defines.wire_connector_id.circuit_red
local signal = {type='virtual',name='signal-I',quality='normal'}
local items = {'iron-plate','copper-plate'}
local function bus(index,direction,side,other)
  local s = game.create_surface('oe-bus-' .. index)
  s.generate_with_lab_tiles=true
  s.request_to_generate_chunks({0,0},1)
  s.force_generate_chunk_requests()
  local v = vectors[direction]
  local function at(x,y)
    return {x=.5+x*v[1]-y*v[2],y=.5+x*v[2]+y*v[1]}
  end
  local function deck(level) return game.surfaces['oe-deck-'..s.index..'-'..level] end
  local function put(name,pos)
    local e = s.create_entity{name=name,position=pos,force='player',direction=direction,raise_built=true}
    assert(e and e.valid,name)
    return e
  end
  local function belt(x,y,level,anchor)
    local suffix=level..'-'..level..'-'
    if anchor then put('oe-part-'..suffix..'oe-support',at(x,y)) end
    put((anchor and 'oe-node-' or 'oe-part-')..suffix..'bundle-transport-belt',at(x,y))
  end
  local function junction(x,merge)
    local pos=at(x,0)
    local t={source='fixture-splitter',level=2,target=other,side=side,direction=direction,
      x=pos.x,y=pos.y,branch='fixture-transport-belt',merge=merge,quality='normal'}
    local parts=assert(build.assembly(prototypes.mod_data['oe-catalogue'].data,t))
    local body
    for n,i in ipairs(merge and {4,6,5,3,1,2} or {2,1,3,5,6,4}) do
      local e=put(parts[i].name,parts[i].position)
      if i==2 then body=e end
      if n<6 then
        assert(not deck(2) or not deck(2).find_entity('oe-carrier-fixture-splitter',parts[2].position),'Unpaid junction')
      end
    end
    local native=assert(deck(2).find_entity('oe-carrier-fixture-splitter',parts[2].position),'Missing junction')
    assert(native.direction==direction)
    return native,body
  end
  local take,terminal=junction(0,false)
  local back,receiver=junction(10,true)
  local priority=side==1 and 'right' or 'left'
  take.splitter_output_priority=priority
  take.splitter_filter=items[1]
  local source=put('constant-combinator',at(10,-2*side))
  local control=source.get_or_create_control_behavior()
  local section=control.get_section(1) or control.add_section()
  section.set_slot(1,{value=signal,min=side})
  assert(source.get_wire_connector(red,true).connect_to(receiver.get_wire_connector(red,true)))
  back.get_or_create_control_behavior().set_input_side=true
  for x=1,9 do belt(x,0,2) end
  for x=4,6 do belt(x,side,other) end
  local r={s=s,take=take,back=back,terminal=terminal,receiver=receiver,source=source,side=side,priority=priority,
    other=other,direction=direction,feed={},sink={},sent={0,0},got={0,0},via={0,0}}
  for i,y in ipairs{0,side} do
    for j=1,4 do belt(-j,y,2,j==4);belt(10+j,y,2,j==4) end
    r.feed[i]=assert(deck(2).find_entity('oe-carrier-fixture-transport-belt',at(-4,y)))
    r.sink[i]=assert(deck(2).find_entity('oe-stop-fixture-transport-belt',at(14,y)))
  end
  for _,e in ipairs{take,back} do assert(#e.belt_neighbours.inputs==2 and #e.belt_neighbours.outputs==2) end
  r.upper=assert(deck(other).find_entity('oe-carrier-fixture-transport-belt',at(5,side)))
  r.straight=assert(deck(2).find_entity('oe-carrier-fixture-transport-belt',at(5,0)))
  return r
end

local function run(r,t)
  for i,tile in ipairs{r.upper,r.straight} do
    for lane=1,2 do
      local line=tile.get_transport_line(lane)
      assert(line.get_item_count(items[3-i])==0,'Filter crossed branches')
      if #line>0 then r.via[i]=r.via[i]+1 end
      if t<=1400 and r.feed[i].get_transport_line(lane).insert_at_back(items[i]) then r.sent[i]=r.sent[i]+1 end
      if i==1 or t<500 or t>1100 then
        local out=r.sink[i].get_transport_line(lane)
        for k,item in ipairs(items) do r.got[k]=r.got[k]+out.remove_item{name=item,count=100} end
      end
    end
  end
  if t==900 or t==901 or t==2200 then
    assert(r.back.get_signal(signal,red)==r.side and r.back.splitter_input_priority==r.priority)
    assert(r.take.splitter_filter.name==items[1] and r.take.splitter_output_priority==r.priority)
    assert(r.via[1]>0 and r.via[2]>0 and r.got[1]>0 and r.got[2]>0)
    log('OE_BUS t='..t..' direction='..r.direction..' side='..r.side..' deck='..r.other..
      ' sent='..serpent.line(r.sent)..' got='..serpent.line(r.got))
    if t<2200 then assert(r.sent[1]>r.sent[2],'Merge ignored input priority')
    else
      for i=1,2 do assert(r.sent[i]==r.got[i],'Bus lost items') end
    end
  end
end

-- Turbo belts carry a single chevron across two consecutive tiles. Check
-- the real render objects, not just the provider's alternate flag.
local function turbo(s)
  local c=prototypes.mod_data['oe-catalogue'].data
  if not c.sources['turbo-splitter'] then return end
  local t={source='turbo-splitter',level=1,target=2,direction=4,side=1,
    x=.5,y=.5,quality='normal'}
  for _,p in ipairs(assert(build.assembly(c,t))) do
    assert(s.create_entity{name=p.name,position=p.position,direction=4,force='player',raise_built=true})
  end
  local belt=c.sources['turbo-transport-belt'].face.run4
  local lanes=c.sources['turbo-splitter'].face.run4
  local counts={[belt]={[0]=0,[32]=0},[lanes]={[0]=0,[32]=0}}
  for _,obj in pairs(rendering.get_all_objects('overelevation')) do
    if obj.surface==s and obj.type=='animation' then
      local seen=counts[obj.animation]
      if seen then seen[obj.animation_offset]=seen[obj.animation_offset]+1 end
    end
  end
  assert(counts[belt][0]==2 and counts[belt][32]==1,'Ramp phase')
  assert(counts[lanes][0]==1 and counts[lanes][32]==1,'Splitter phase')
end

return function(t,warm)
  if t==1 then
    local s=game.create_surface('oe-bus')
    s.generate_with_lab_tiles=true
    s.request_to_generate_chunks({0,0},2)
    s.force_generate_chunk_requests()
    game.forces.player.technologies['oe-elevation-3'].research_recursive()
    storage.rows={bus(1,4,1,3),bus(2,8,-1,3),bus(3,12,1,1),bus(4,0,-1,1)}
    game.speed=8
  elseif t==820 then game.speed=1
  elseif t==901 then
    local p=assert(game.get_player(1))
    p.set_controller{type=defines.controllers.god}
    assert(p.teleport({.5,-2.5},game.surfaces['oe-bus']))
    assert(p.surface.name=='oe-bus',p.surface.name)
    quote(p,false)
    quote(p,true)
    turbo(p.surface)
  end
  for _,r in ipairs(storage.rows) do run(r,t) end
  return t==900 or t==2200
end
