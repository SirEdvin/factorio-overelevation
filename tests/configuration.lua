local preset=require('case').preset
local function put(name,x,y)
  return (assert(storage.s.create_entity{name=name,position={x+.5,y+.5},direction=4,force='player',raise_built=true},name))
end
local function span(y,level,n,mixed)
  local prefix=level..'-'..level..'-'
  for i=0,n do
    local anchor=i==0 or i==n
    if anchor then put('oe-part-'..prefix..'oe-support',i,y) end
    local item=mixed and i>n/2 and 'bundle-wide' or 'pipe'
    put((anchor and 'oe-node-' or 'oe-part-')..prefix..item,i,y)
  end
  return assert(storage.s.find_entity('oe-fluid-'..level..'-pipe',{.5,y+.5}))
end
local function setup()
  local s=game.create_surface('oe-config');storage.s=s
  s.generate_with_lab_tiles=true;s.request_to_generate_chunks({0,0},2);s.force_generate_chunk_requests()
  local f=game.forces.player
  f.technologies['oe-elevation-3'].research_recursive()
  f.technologies['logistics-2'].research_recursive()
  storage.water=span(0,1,4)
  assert(storage.water.insert_fluid{name='water',amount=321,temperature=42}==321)
  storage.high=span(5,3,4)
  storage.long=span(10,1,8)
  storage.mixed=span(15,1,6,true)
  assert(storage.mixed.get_fluid_segment_capacity(1)==1525)
  storage.ground=put('wide-pipe',3,20)
  storage.feed=put('transport-belt',-1,-6)
  storage.sink=put('transport-belt',7,-6)
  for _,v in ipairs{{0,0,1},{4,1,0}} do
    local prefix='oe-part-'..v[2]..'-'..v[3]..'-'
    put(prefix..'oe-ramp',v[1]+1,-6)
    for i=0,2 do put(prefix..'transport-belt',v[1]+i,-6) end
  end
  put('oe-part-1-1-transport-belt',3,-6)
  storage.sent,storage.received=0,0
end
local function check()
  local f=game.forces.player
  local c=prototypes.mod_data['oe-catalogue'].data
  local provider=preset~='removed'
  local integrated=provider and preset~='off'
  assert((script.active_mods['test-pipes']~=nil)==provider and storage.ground.valid==provider)
  assert(settings.startup['oe-auto-integrate-mods'].value==(preset~='off'))
  assert(c.levels==(preset=='low' and 1 or 3) and c.span==(preset=='short' and 4 or 10))
  assert((c.sources['wide-pipe']~=nil)==integrated)
  assert((f.technologies['oe-elevation-3']~=nil)==(preset~='low') and storage.high.valid==(preset~='low'))
  assert(f.technologies['oe-elevation-1'].researched and f.recipes['oe-ramp'].enabled)
  assert(f.technologies['logistics-2'].researched and f.recipes['fast-transport-belt'].enabled)
  assert(storage.long.get_fluid_segment_capacity(1)==900)
  local treads,pipes=0,{}
  for _,o in pairs(rendering.get_all_objects('overelevation')) do
    if o.surface==storage.s and o.type=='animation' then
      assert(o.animation==c.sources['transport-belt'].face.run4)
      treads=treads+1
    elseif o.surface==storage.s and o.type=='sprite' and o.sprite:sub(1,8)=='oe-pipe-' then
      local pos=o.target.position
      if pos.y==.5-17/32 then
        assert(not pipes[pos.x],'Duplicate water pipe')
        pipes[pos.x]=o.sprite
      end
    end
  end
  assert(treads==7,'Missing or duplicate treads after configuration change: '..treads)
  for i=0,4 do
    local key=i==0 and 'ending_right' or i==4 and 'ending_left' or 'straight_horizontal'
    assert(pipes[i+.5]=='oe-pipe-'..key..'-pipe','Missing water pipe '..i)
  end
  local water=storage.water.get_fluid_segment_fluid(1)
  assert(water.name=='water' and water.temperature==42 and water.amount==321)
  local cap=storage.mixed.get_fluid_segment_capacity(1)
  log('OE_CONFIG '..preset..' levels='..c.levels..' span='..c.span..' mixed='..cap..' water='..water.amount)
  if integrated then assert(cap==1525)
  else
    -- Keep payments for surviving ordinary tiles, not a half-connected span.
    assert(cap==100,'Stale mixed edge '..cap)
    assert(storage.s.count_entities_filtered{area={{0,15},{7,16}},name='oe-part-1-1-pipe'}==3)
    put('oe-node-1-1-pipe',6,15)
    for i=4,5 do put('oe-part-1-1-pipe',i,15) end
    assert(storage.mixed.get_fluid_segment_capacity(1)==700)
  end
end
return function(t)
  if t==1 then setup() end
  if t==101 then check() end
  local line=storage.sink.get_transport_line(1)
  storage.received=storage.received+line.remove_item{name='iron-plate',count=1}
  if t<250 and storage.feed.get_transport_line(1).insert_at_back('iron-plate') then storage.sent=storage.sent+1 end
  if t==100 then assert(storage.sent>0 and storage.received==0) end
  if t==800 then
    assert(storage.sent==storage.received and storage.sent>20)
    log('OE_RESUME '..preset..' sent='..storage.sent..' received='..storage.received)
  end
  return t==100 or t==800
end
