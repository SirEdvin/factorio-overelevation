-- Identical feed, demand and progression, independent rows. The comparison
-- rows have clear corridors. Only the two-deck row must clear both neighbours.
local build=require('__overelevation__.construction')
local case=require('case')
local belt='transport-belt'
local tags={'electronic-circuit','advanced-circuit'}
local function put(name,x,y,d,kind)
  local e=storage.s.create_entity{name=name,position={x+.5,y+.5},direction=d or 4,
    type=kind,force='player',raise_built=true}
  assert(e and e.valid,name..' '..x..','..y)
  return e
end
local function ramp(x,y,d,a,b,name,parts)
  local list=assert(build.assembly(prototypes.mod_data['oe-catalogue'].data,
    {x=x+.5,y=y+.5,direction=d,level=a,target=b,quality='normal',source=name}))
  for _,p in ipairs(list) do
    local e=put(p.name,p.position.x-.5,p.position.y-.5,d)
    if parts then parts[#parts+1]=e end
  end
end
local function row(name,y)
  local r={name=name,sent=0,got=0,first={},feed=put(belt,-1,y),sink=put(belt,20,y),parts={}}
  local function tile(id,x,dy,d,kind)
    r.parts[#r.parts+1]=put(id,x,y+dy,d,kind)
  end
  if name=='two' or name=='one' then
    ramp(0,y,4,0,1,belt,r.parts);ramp(17,y,4,1,0,belt,r.parts)
    if name=='two' then
      ramp(3,y,4,1,2,belt,r.parts);ramp(14,y,4,2,1,belt,r.parts)
      for x=6,13 do tile('oe-part-2-2-'..belt,x,0) end
    else
      tile('oe-part-1-1-oe-support',10,0)
      for x=3,16 do tile((x==10 and 'oe-node-' or 'oe-part-')..'1-1-'..belt,x,0) end
    end
  else
    for x=0,19 do
      if name=='underground' and x>=7 and x<=12 then
        if x==7 or x==12 then tile('underground-belt',x,0,4,x==7 and 'input' or 'output') end
      elseif name=='detour' and x>=6 and x<=13 then
        if x==6 then tile(belt,x,0,8);tile(belt,x,1,8) end
        tile(belt,x,2,x==13 and 0 or 4)
        if x==13 then tile(belt,x,1,0);tile(belt,x,0,4) end
      else tile(belt,x,0) end
    end
  end
  return r
end
local function neighbours()
  local r={got=0,sent=0,water=0}
  for y=-3,3 do
    local e=put(belt,9,y,0)
    if y==3 then r.feed=e elseif y==-3 then r.sink=e end
  end
  ramp(9,6,0,0,1,'pipe');ramp(9,-4,0,1,0,'pipe')
  for y=-3,3 do put('oe-part-1-1-pipe',9,y,0) end
  r.source,r.dest=put('pipe',9,7),put('pipe',9,-7)
  assert(r.source.get_fluid_segment_id(1)==r.dest.get_fluid_segment_id(1))
  assert(r.source.get_fluid_segment_capacity(1)==1500)
  assert(r.source.insert_fluid{name='water',amount=750,temperature=35}==750)
  return r
end
local function setup(p)
  local s=game.create_surface('oe-crossing');storage.s=s
  s.generate_with_lab_tiles=true;s.always_day=true
  s.request_to_generate_chunks({8,12},2);s.force_generate_chunk_requests()
  local f=game.forces.player
  f.technologies.logistics.research_recursive()
  f.technologies['oe-elevation-2'].research_recursive()
  assert(f.recipes['underground-belt'].enabled and f.recipes['oe-ramp'].enabled)
  if p then
    p.set_controller{type=defines.controllers.god};assert(p.teleport({10,.5},s))
    p.zoom=1;p.game_view_settings.show_entity_info=false
    local tiles={}
    for x=-13,32 do for y=-12,17 do
      tiles[#tiles+1]={name=(math.abs(y)<=1 or math.abs(x-9)<=1) and 'concrete' or 'stone-path',position={x,y}}
    end end
    s.set_tiles(tiles)
  end
  storage.n=neighbours()
  storage.rows={row('two',0),row('ground',16),row('detour',20),row('one',26),row('underground',30)}
  -- The second build reverses the order on a separate site.
  local other=game.create_surface('oe-reverse');other.generate_with_lab_tiles=true
  other.request_to_generate_chunks({8,0},2);other.force_generate_chunk_requests()
  storage.s=other
  storage.rows[6]=row('two',0);storage.rows[6].name='reverse'
  storage.reverse=neighbours();storage.s=s
  for _,r in ipairs(storage.rows) do log('OE_BILL '..r.name..' pieces='..#r.parts) end
end
local function traffic(r,t)
  local stopping=r==storage.rows[1] and t>1900 and t<=2700
  for lane,tag in ipairs(tags) do
    local out=r.sink.get_transport_line(lane)
    assert(#out==out.get_item_count(tag),'Wrong circuit lane')
    if not stopping then
      local n=out.remove_item{name=tag,count=1}
      if n>0 and not r.first[lane] then r.first[lane]=t-1 end
      r.got=r.got+n
    end
    if t<=3800 and r.feed.get_transport_line(lane).insert_at_back(tag) then r.sent=r.sent+1 end
  end
  if t==1000 then r.baseline=r.got end
  if t==1800 then
    log('OE_RATE '..r.name..' first='..serpent.line(r.first)..' window=800 count='..(r.got-r.baseline))
    assert(r.got-r.baseline==200,r.name)
  end
  if t==2600 then r.stop=r.sent;r.blocked=r.got end
  if t==2700 and stopping then assert(r.stop==r.sent and r.blocked==r.got) end
  if t==2700 then r.restored=r.got end
  -- The backed-up sink itself holds stacks. Separate its release burst
  -- from the same 800-tick steady window used before the interruption.
  if t==2900 then r.resumed=r.got end
  if t==3700 then
    log('OE_RECOVERY '..r.name..' first200='..(r.resumed-r.restored)..' next800='..(r.got-r.resumed))
    assert(r.resumed>r.restored and r.got-r.resumed==200,r.name)
  end
  if t==4800 then
    log('OE_TOTAL '..r.name..' sent='..r.sent..' got='..r.got)
    assert(r.sent==r.got and r.got>r.stop)
  end
end
local function supply(r,t)
  for lane=1,2 do
    local line=r.sink.get_transport_line(lane)
    assert(#line==line.get_item_count('iron-plate'))
    local n=line.remove_item{name='iron-plate',count=1}
    if n==1 then
      if r.last and r.last[lane] then assert(t-r.last[lane]==8) end
      r.last=r.last or {};r.last[lane]=t
    end
    r.got=r.got+n
    if t<=4900 and r.feed.get_transport_line(lane).insert_at_back('iron-plate') then r.sent=r.sent+1 end
  end
  local f=r.dest.get_fluid_segment_fluid(1)
  assert(f.name=='water' and f.amount==750 and f.temperature==35)
  assert(r.dest.extract_fluid{name='water',amount=10}==10)
  assert(r.source.insert_fluid{name='water',amount=10,temperature=35}==10)
  r.water=r.water+10
  if t==1900 then r.before=r.got end
  if t==2700 then assert(r.got-r.before==200) end
  if t==4800 then r.edit=r.got end
  if t==4896 then assert(r.got-r.edit==24) end
  if t==5200 then
    assert(r.sent==r.got and r.water==52000)
    log('OE_NEIGHBOURS iron='..r.got..' water='..r.water..' held='..f.amount..' stall=200 demolition=24')
  end
end
local function test(t,p)
  if t==1 and not storage.s then setup(p);game.speed=8 end
  if t==1500 or t==1501 then
    local deck=game.surfaces['oe-deck-'..storage.s.index..'-2']
    local e=assert(deck.find_entity('oe-carrier-transport-belt',{9.5,.5}))
    assert(#e.get_transport_line(1)>0 and #e.get_transport_line(2)>0)
    log('OE_LIVE '..t..' sent='..storage.rows[1].sent..' got='..storage.rows[1].got)
  end
  if t<=4800 then for _,r in ipairs(storage.rows) do traffic(r,t) end end
  if t==4800 then
    local r=storage.rows[1]
    local inv=game.create_inventory(4)
    for _,e in ipairs(r.parts) do assert(e.mine{inventory=inv}) end
    assert(inv.get_item_count(belt)==20 and inv.get_item_count('oe-ramp')==4)
    inv.destroy()
    local area={{0,0},{20,1}}
    assert(storage.s.count_entities_filtered{name='oe-mouth-transport-belt',area=area}==0)
    for level=1,2 do
      local deck=game.surfaces['oe-deck-'..storage.s.index..'-'..level]
      assert(deck.count_entities_filtered{type={'linked-belt','transport-belt'},area=area}==0)
    end
    assert(storage.s.count_entities_filtered{name='oe-mouth-transport-belt',area={{0,26},{20,27}}}==2)
    log('OE_REMOVED belts=20 ramps=4')
  end
  supply(storage.n,t);supply(storage.reverse,t)
  if t==1400 or t==5200 then game.speed=1 end
  if t==1501 then game.speed=8 end
  return t==1500 or t==5200
end
if not case.client then return function(t) return test(t) end end

local function capture(p,name,position,size)
  assert(not p.game_view_settings.show_entity_info)
  game.take_screenshot{player=p,surface=storage.s,position=position or {10,.5},zoom=1,resolution=size or {960,576},
    show_gui=false,show_entity_info=false,path=name..'.png',force_render=true}
end

local function exhibits(p)
  local s=storage.s
  p.force.technologies['oe-elevation-3'].research_recursive()
  local tiles={}
  for x=-8,46 do for y=-67,-12 do
    tiles[#tiles+1]={name='concrete',position={x,y}}
  end end
  s.set_tiles(tiles)
  local c=prototypes.mod_data['oe-catalogue'].data
  -- The same pipe network at ground and level one. Each elevated tile
  -- is a support, so every arm is an independently removable connection.
  for _,point in ipairs{{0,0},{1,0},{2,0},{2,1},{2,2},{3,2},{4,2},{4,1},{4,3},
      {5,2},{6,2},{6,1},{6,3},{7,3},{8,3},{8,2},{8,1},{9,1},{10,1},{10,2},{11,2}} do
    local x,y=point[1]+30,point[2]-24
    put('pipe',x,y-6)
    put('oe-part-1-1-oe-support',x,y)
    put('oe-node-1-1-pipe',x,y)
  end
  ramp(30,-18,4,0,1,'pipe')
  ramp(33,-18,4,1,2,'pipe')
  ramp(36,-18,4,2,1,'pipe')
  ramp(39,-18,4,1,0,'pipe')
  for i,d in ipairs{0,4,8,12} do
    local x=7*i-8
    local dy=d==0 and 1 or d==8 and -1 or 0
    for _,side in ipairs{-1,1} do
      local t={x=x+.5,y=-28.5+side*6+dy,source='splitter',side=side,
        level=1,target=2,direction=d,quality='normal'}
      for _,part in ipairs(assert(build.assembly(c,t))) do
        put(part.name,part.position.x-.5,part.position.y-.5,d)
      end
    end
    local dx=d==4 and -1 or d==12 and 1 or 0
    ramp(x+dx,-29+dy,d,0,1,'pipe')
    ramp(x+dx+3,-29+dy,d,1,0,belt)
  end
  -- Follow each source through a splitter, incline and two opposite turns.
  -- Use the same positions and camera in both editions, leaving turbo empty
  -- where its source isn't installed.
  for i,prefix in ipairs{'','fast-','express-','turbo-'} do
    local name=prefix..belt
    if c.sources[name] then
      local y=-42-i*5
      local t={x=2.5,y=y+.5,source=prefix..'splitter',side=1,
        level=1,target=2,direction=4,quality='normal'}
      for _,part in ipairs(assert(build.assembly(c,t))) do
        put(part.name,part.position.x-.5,part.position.y-.5,4)
      end
      local function anchor(x,dy,d)
        put('oe-part-2-2-oe-support',x,y+dy,d)
        put('oe-node-2-2-'..name,x,y+dy,d)
      end
      for x=6,8 do put('oe-part-2-2-'..name,x,y+1,4) end
      anchor(9,1,0)
      put('oe-part-2-2-'..name,9,y,0)
      anchor(9,-1,4)
      for x=10,12 do put('oe-part-2-2-'..name,x,y-1,4) end
      ramp(13,y-1,4,2,1,name)
      -- A native control one camera-width east. Compare the same two bends
      -- at the same tick, compensating for the projected deck height.
      for x=6,8 do put(name,x+20,y+1,4) end
      put(name,29,y+1,0);put(name,29,y,0)
      for x=9,12 do put(name,x+20,y-1,4) end
    end
  end
  for level=1,3 do
    local prefix=level..'-'..level..'-'
    for _,x in ipairs{level*2+2,10} do
      local foot=put('oe-part-'..prefix..'oe-support',x,-16,0)
      put('oe-node-'..prefix..(level==2 and 'pipe' or belt),x,-16,0)
      if x==10 and level==1 then storage.lower=foot end
    end
  end
  -- Keep the clickable tower clear of the research achievement stack.
  assert(p.teleport({16.5,-15.5},s))
  p.zoom=1
  log('OE_TOWER_READY')
end
return function(p)
  if not p then return end
  storage.frame=(storage.frame or 0)+1
  local t=storage.frame
  if t<=5200 then test(t,p) end
  -- Run the same sparse load down a second crossing and a vanilla belt.
  -- A full lane can hide a change of item size or an offset at the mouth.
  if t==1 then
    storage.samples={row('two',13),row('ground',10)}
  end
  if t<=640 and (t-1)%64==0 then
    for _,r in ipairs(storage.samples) do
      for i,name in ipairs(tags) do assert(r.feed.get_transport_line(i).insert_at_back(name)) end
    end
  end
  if t>=608 and t<=656 then
    capture(p,'items-'..t,{10,12},{768,192})
  end
  if t==1000 then capture(p,'ground-loaded',{10,16.5},{768,128}) end
  -- The feed already holds two circuits at tick 2. Wait until both lanes
  -- have drained, before the removal check takes the crossing apart.
  if t==4798 then
    local r=storage.rows[1]
    assert(r.sent==r.got and r.got>0)
    capture(p,'idle')
  end
  if t>=320 and t<560 and t%2==0 then
    capture(p,('flow/%03d'):format((t-320)/2),nil,{768,320})
  end
  if t==1000 or t==1012 or t==2650 or t==2690 or t==3600 or t==4896 then capture(p,'crossing-'..t) end
  if t==5000 then exhibits(p) end
  if t==5207 then capture(p,'pipes',{36,-23.5},{512,544}) end
  if t==5208 then capture(p,'facings',{10,-28.5},{1024,640}) end
  if t==5209 or t==5210 then
    capture(p,'tiers-'..t,{9,-55},{576,704})
    capture(p,'ground-'..t,{29,-55+34/32},{576,704})
  end
  if t>5210 and p.selected==storage.lower then
    capture(p,'lower',{7.5,-16},{576,224})
    log('OE_LOWER '..p.selected.name)
    return true
  end
  if t>5200 and t%60==0 then log('OE_HOVER '..(p.selected and p.selected.name or '-')) end
  assert(t<6400,'Did not select the lower support')
end
