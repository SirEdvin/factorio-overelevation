-- Production carriers, not the experimental linked-box prototypes in pipes.lua.
local function put(name,x,y,d)
  return (assert(storage.s.create_entity{name=name,force='player',position={x,y},direction=d or 4,
    raise_built=true},name))
end
local function slope(x,y,a,b,d)
  local prefix='oe-part-'..a..'-'..b..'-'
  for i=0,2 do
    local u,v=x+.5+(d==4 and i or 0),y+.5+(d==8 and i or 0)
    put(prefix..'pipe',u,v,d)
    if i==1 then put(prefix..'oe-ramp',u,v,d) end
  end
end
local function pump(r,reverse)
  if r.pump then
    assert(r.pump.get_fluid_count()==0 and r.sink.get_fluid_count()==0)
    r.pump.destroy();r.sink.destroy()
  end
  r.pump=put('pump',reverse and -2 or 22,r.y,reverse and 12 or 4)
  r.sink=put('pipe',reverse and -3.5 or 23.5,r.y)
  r.feed=reverse and r.east or r.west
  r.sent,r.delivered=0,0
  r.temperature=reverse and 65 or 35
end
local function row(y,bridge)
  local r={y=y+.5,name='water'}
  if bridge then
    for _,v in ipairs{{0,0,1},{3,1,2},{14,2,1},{17,1,0}} do slope(v[1],y,v[2],v[3],4) end
    for x=13,6,-1 do
      local e=put('oe-part-2-2-pipe',x+.5,r.y)
      if x==9 then r.edit=e end
    end
  else
    for x=0,19 do put('pipe',x+.5,r.y) end
  end
  r.west,r.east=put('pipe',-.5,r.y),put('pipe',20.5,r.y)
  assert(r.west.get_fluid_segment_id(1)==r.east.get_fluid_segment_id(1))
  assert(r.west.get_fluid_segment_capacity(1)==2200)
  pump(r,false)
  return r
end
local function crossing()
  slope(9,-7,0,1,8);slope(9,5,1,0,8)
  for y=-4,4 do put('oe-part-1-1-pipe',9.5,y+.5,8) end
  local gas={feed=put('pipe',9.5,-7.5),pump=put('pump',9.5,10,8),sink=put('pipe',9.5,11.5),
    name='petroleum-gas',sent=0,delivered=0,temperature=25}
  local dest=put('pipe',9.5,8.5)
  assert(dest.get_fluid_segment_id(1)==gas.feed.get_fluid_segment_id(1))
  local oil={pump=put('pump',9.5,3,8),sink=put('pipe',9.5,4.5),name='crude-oil',sent=0,delivered=0,temperature=25}
  for y=1,-3,-1 do oil.feed=put('pipe',9.5,y+.5) end
  storage.neighbours={gas,oil}
end
local function setup()
  local s=game.create_surface('oe-pressure');storage.s=s
  s.generate_with_lab_tiles=true;s.request_to_generate_chunks({0,0},2);s.force_generate_chunk_requests()
  game.forces.player.technologies['oe-elevation-2'].research_recursive()
  storage.bridge=row(0,true);storage.ground=row(-16,false);crossing()
  -- Compatible materials but incompatible contents. The final payment must
  -- not even transiently join the first wet segment to a partial span.
  for _,x in ipairs{0,6} do
    put('oe-part-1-1-oe-support',x+.5,18.5);put('oe-node-1-1-pipe',x+.5,18.5)
    local e=assert(s.find_entity('oe-fluid-1-pipe',{x+.5,18.5}))
    assert(e.insert_fluid{name=x==0 and 'water' or 'crude-oil',temperature=25,amount=80}==80)
  end
  for x=1,5 do put('oe-part-1-1-pipe',x+.5,18.5) end
end
local function check_conflict()
  local s=storage.s
  for _,x in ipairs{0,6} do
    local e=assert(s.find_entity('oe-fluid-1-pipe',{x+.5,18.5}))
    local f=e.get_fluid_segment_fluid(1)
    assert(e.get_fluid_segment_capacity(1)==100 and f.name==(x==0 and 'water' or 'crude-oil') and f.amount==80)
  end
  assert(not s.find_entity('oe-fluid-1-pipe',{3.5,18.5}))
end
-- The two inner incline tips keep their inward connections when the
-- crossing is removed. Ignore the north/south pipe directly below them.
local function check_bridge_art(connected)
  local seen={}
  for _,o in pairs(rendering.get_all_objects('overelevation')) do
    if o.surface==storage.s and o.type=='sprite' and o.sprite:sub(1,8)=='oe-pipe-' then
      local pos=o.target.position
      local x=pos.x-.5
      if pos.y>=-1 and pos.y<=.5 and x>=0 and x<20 and o.sprite~='oe-pipe-straight_vertical-pipe' then
        assert(not seen[x],'Duplicate bridge tile '..x)
        seen[x]=o.sprite
      end
    end
  end
  for x=0,19 do
    local expected='oe-pipe-straight_horizontal-pipe'
    if not connected then
      if x==5 then expected='oe-pipe-ending_left-pipe'
      elseif x==14 then expected='oe-pipe-ending_right-pipe'
      elseif x>5 and x<14 then expected=nil end
    end
    assert(seen[x]==expected,'Wrong bridge picture at '..x..': '..tostring(seen[x]))
  end
end
local function tick(r,t,neighbour)
  local function amount(f)
    if not f then return 0 end
    assert(f.name==r.name and math.abs(f.temperature-r.temperature)<.001,serpent.line(f))
    return f.amount
  end
  local held=amount(r.feed.get_fluid_segment_fluid(1))
  local sink=amount(r.sink.get_fluid_segment_fluid(1))
  local buffered=0
  for i=1,r.pump.fluids_count do buffered=buffered+amount(r.pump.get_fluid(i)) end
  local error=math.abs(r.sent-r.delivered-held-sink-buffered)
  storage.peak=math.max(storage.peak or 0,error)
  assert(error<.001,serpent.line{t,r.name,r.sent,r.delivered,held,buffered,sink,error})
  if not neighbour and (t==180 or t==181) then assert(sink==100 and held==2200) end
  if neighbour or t>180 then
    local n=r.sink.extract_fluid{name=r.name,amount=100}
    if neighbour and t>60 then assert(n>0,'Stopped '..r.name..' at '..t) end
    r.delivered=r.delivered+n
  end
  if neighbour or t<=300 or t>=1000 and t<=1100 then
    r.sent=r.sent+r.feed.insert_fluid{name=r.name,amount=2500,temperature=r.temperature}
  end
  r.pump.energy=100000
end
return function(t,warm)
  if t==1 then setup() end
  local a,b=storage.ground,storage.bridge
  if t==181 then check_bridge_art(true) end
  if t==1000 then pump(a,true);pump(b,true) end
  for _,r in ipairs(storage.neighbours) do tick(r,t,true) end
  if t<=1800 then
    tick(a,t);tick(b,t)
    assert(a.sent==b.sent and a.delivered==b.delivered,serpent.line{t,a.sent,b.sent,a.delivered,b.delivered})
  end
  if t==180 or t==181 or t==300 or t==999 or t==1100 or t==1800 then
    check_conflict()
    log('OE_PRESSURE tick='..t..' sent='..b.sent..' ground='..a.delivered..' bridge='..b.delivered..' peak='..storage.peak)
  end
  if t==185 or t==1800 then
    local p=game.get_player(1)
    if t==185 then p.set_controller{type=defines.controllers.god};p.teleport({0,0},storage.s);p.get_main_inventory().clear() end
    p.mine_entity(b.edit)
    b.edit=storage.s.find_entity('oe-part-2-2-pipe',{9.5,.5})
    assert((b.edit~=nil)==(t==185) and p.get_item_count('pipe')==(t==185 and 0 or 1))
    check_bridge_art(t==185)
  end
  if t==999 or t==1800 then assert(b.delivered==b.sent and b.sent>2200) end
  if t==1900 then
    assert(b.west.get_fluid_segment_id(1)~=b.east.get_fluid_segment_id(1))
    for _,r in ipairs(storage.neighbours) do log('OE_NEIGHBOUR '..r.name..' delivered='..r.delivered) end
  end
  return t==180 or t==1900
end
