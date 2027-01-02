-- Compare real paid bridge tiles with an equal-length ground route. Use
-- separate maps so native belt geometry is the only difference between rows.
local build=require('__overelevation__.construction')
local east,north=defines.direction.east,defines.direction.north
local belt,fast='transport-belt','fast-transport-belt'
local tags={'electronic-circuit','advanced-circuit','copper-plate'}
local function put(s,name,x,y,d)
  local e = s.create_entity{name=name,position={x+.5,y+.5},direction=d,force='player',raise_built=true}
  assert(e and e.valid,name .. ' ' .. x .. ',' .. y)
  return e
end

local function lab(name)
  local s=game.create_surface('oe-directed-' .. name)
  s.generate_with_lab_tiles=true
  s.request_to_generate_chunks({0,0},2)
  s.force_generate_chunk_requests()
  return s
end

local function row(shape,raised)
  local s=lab(shape .. (raised and '-upper' or '-ground'))
  local r={s=s,shape=shape,raised=raised,first={},sent={0,0,0},got={0,0,0},parts={}}
  local function add(name,x,y,d)
    local e=put(s,name,x,y,d)
    if not raised or name==belt or name==fast then r.parts[#r.parts+1]=e end
    return e
  end
  local function node(x,y,d,name)
    add('oe-part-2-2-oe-support',x,y,d)
    return add('oe-node-2-2-' .. name,x,y,d)
  end
  local function ramp(x,y,a,b)
    local id='oe-part-' .. a .. '-' .. b .. '-'
    add(id .. 'oe-ramp',x+1,y,east)
    for i=0,2 do add(id .. belt,x+i,y,east) end
  end
  local bend=shape=='turn'
  local shift = bend and 2 or 0
  r.feed=add(belt,-1,0,east)
  r.sink=add(belt,20-shift,-shift,east)
  if raised then
    ramp(0,0,0,1); ramp(3,0,1,2)
    ramp(14-shift,-shift,2,1); ramp(17-shift,-shift,1,0)
  end
  for i=0,19 do
    local delta=bend and math.min(2,math.max(0,i-10)) or 0
    local x,y=i-delta,-delta
    local d=bend and (i==10 or i==11) and north or east
    if not raised then add(belt,x,y,d)
    elseif i>=6 and i<=13 then
      if (i==10 and shape~='straight') or (bend and i==12) then node(x,y,d,belt)
      else add('oe-part-2-2-' .. belt,x,y,d) end
    end
  end
  if shape=='side' then
    for y=1,3 do
      if not raised then r.branch=add(fast,10,y,north)
      elseif y==3 then node(10,y,north,fast)
      else add('oe-part-2-2-' .. fast,10,y,north) end
    end
  end
  if raised then
    local mouth = assert(s.find_entity('oe-mouth-transport-belt',{.5,.5}))
    local lower = mouth.linked_belt_neighbour.surface
    local upper = assert(lower.find_entity('oe-mouth-transport-belt',{3.5,.5})).linked_belt_neighbour.surface
    for _, surface in ipairs{s,lower,upper} do
      for _, e in pairs(surface.find_entities_filtered{type={'transport-belt','linked-belt'}}) do
        if e~=r.feed and e~=r.sink then r.parts[#r.parts+1]=e end
      end
    end
    if shape=='side' then r.branch=assert(upper.find_entity('oe-carrier-' .. fast,{10.5,3.5})) end
    r.lower,r.upper=lower,upper
    r.ground = put(s,belt,9,0,north)
    assert(r.ground.get_transport_line(1).insert_at_back('iron-plate'))
  end
  return r
end

local function advance(r,step)
  if r.branch and step<=3400 and r.branch.get_transport_line(1).insert_at_back(tags[3]) then r.sent[3]=r.sent[3]+1 end
  for i=1,2 do
    local out=r.sink.get_transport_line(i)
    local side = i==2 and r.branch and out.get_item_count(tags[3]) or 0
    assert(out.get_item_count()==out.get_item_count(tags[i])+side,'Wrong lane')
    if step<=1800 or step>2600 then
      if side>0 then r.got[3]=r.got[3]+out.remove_item(tags[3]) end
      local n=out.remove_item{name=tags[i],count=1}
      if n>0 and not r.first[i] then r.first[i]=step-1 end
      r.got[i]=r.got[i]+n
    end
    if step<=3400 and (not r.branch or i==1 or step%16==1) and r.feed.get_transport_line(i).insert_at_back(tags[i]) then
      r.sent[i]=r.sent[i]+1
    end
  end
  if step==1000 then r.before=r.got[1] end
  if step==1800 then assert(r.got[1]-r.before==100,r.shape) end
end

local function check_treads(r)
  local seen={}
  for _,o in pairs(rendering.get_all_objects('overelevation')) do
    if o.surface==r.s and o.type=='animation' then
      seen[o.animation]=(seen[o.animation] or 0)+1
    end
  end
  local face=prototypes.mod_data['oe-catalogue'].data.sources[belt].face
  if r.shape=='turn' then
    assert(seen[face['4:0']]==1 and seen[face['0:4']]==1,'Missing or duplicate bend')
  elseif r.shape=='side' then
    assert(not seen[face['0:4']],'Side-load painted as a bend')
  else assert(seen[face.run4]==20,'Missing or duplicate straight tread') end
end

local function compare(a,b,step)
  if step==2500 or step==2501 then check_treads(b) end
  local held={0,0,0}
  for _, e in ipairs(b.parts) do
    for i=1,e.get_max_transport_line_index() do
      local line=e.get_transport_line(i)
      for j,tag in ipairs(tags) do held[j]=held[j]+line.get_item_count(tag) end
    end
  end
  log('OE_DIRECTED ' .. b.shape .. ' step=' .. step .. ' first=' .. serpent.line(b.first) .. ' sent=' .. serpent.line(b.sent) .. ' delivered=' .. serpent.line(b.got))
  for i=1,3 do
    assert(b.sent[i]==b.got[i]+held[i])
    assert(a.first[i]==b.first[i] and a.sent[i]==b.sent[i] and a.got[i]==b.got[i],b.shape .. ' ground ' .. serpent.line{a.first,a.sent,a.got})
    if step==4400 then assert(held[i]==0) end
  end
  assert(b.ground.get_transport_line(1).get_item_count('iron-plate')==1)
  if step==4400 and b.branch then assert(b.got[3]>0) end
end

-- Exercise real planner bills, not only the scripted assembly order above.
local function edits(r)
  local p=assert(game.get_player(1))
  p.set_controller{type=defines.controllers.god}
  assert(p.teleport({0,0},r.s))
  local inv=p.get_main_inventory()
  inv.clear()
  for _,item in ipairs{belt,'oe-support'} do assert(inv.insert{name=item,count=100}==100) end
  local function line(x,y,dx,dy,source)
    local t={source=source or belt,level=2,target=2,quality='normal',direction=east,
      start={x=x+.5,y=y+.5},x=x+dx+.5,y=y+dy+.5}
    local bill,why=build.plan(p,t)
    assert(not why and build.commit(p,t,bill),serpent.line(why))
  end
  local function at(x,y)
    return r.upper.find_entity('oe-carrier-' .. belt,{x+.5,y+.5}) or r.upper.find_entity('oe-stop-' .. belt,{x+.5,y+.5})
  end
  local function mine(x,y)
    local foot=assert(r.s.find_entity('oe-part-2-2-oe-support',{x+.5,y+.5}))
    local before,paid=inv.get_item_count('oe-support'),inv.get_item_count(belt)
    assert(p.mine_entity(foot) and not foot.valid)
    assert(inv.get_item_count('oe-support')==before+1 and inv.get_item_count(belt)==paid)
  end
  line(-5,5,5,0); line(0,5,5,0)
  assert(at(-1,5) and at(1,5))
  mine(0,5)
  for x=-5,5 do assert(at(x,5),'Disconnected straight continuation at ' .. x) end
  assert(r.s.find_entity('oe-part-2-2-' .. belt,{.5,5.5}))
  line(-6,8,6,0); line(0,8,6,0)
  assert(at(-1,8) and at(1,8))
  mine(0,8)
  assert(not at(-1,8) and not at(1,8),'Over-limit continuation')
  line(-4,12,4,3)
  assert(at(-1,12) and at(0,13))
  mine(0,12)
  assert(not at(-1,12) and not at(0,13),'Corner continuation')
  assert(r.s.count_entities_filtered{type='entity-ghost'}==0)
  log('OE_CONTINUATION exact=1 excessive=0 corner=0')
  line(-4,18,4,0)
  local last=assert(at(0,18))
  line(1,18,0,0)
  assert(#last.belt_neighbours.outputs==0,'Unrequested forward contact with a single support')
  line(1,18,4,0)
  assert(#last.belt_neighbours.outputs==0,'Unrequested forward contact between separate runs')
  assert(last.get_transport_line(1).insert_at_back(tags[1]))
  local function census()
    local total=0
    for x=-4,5 do
      local e=at(x,18)
      for i=1,e.get_max_transport_line_index() do
        local n=e.get_transport_line(i).get_item_count(tags[1])
        if n>0 then log('OE_QUEUE x='..x..' lane='..i..' n='..n) end
        assert(i==1 or n==0,'Changed lane')
        total=total+n
      end
    end
    assert(total==1,'Queue='..total..' spill='..r.upper.count_entities_filtered{type='item-entity'})
  end
  census()
  local before=inv.get_item_count()
  line(0,18,1,0)
  assert(inv.get_item_count()==before and #at(0,18).belt_neighbours.outputs==1,'Explicit one-tile join')
  census()
  assert(inv.insert{name=fast,count=3}==3)
  line(1,21,0,-3,fast)
  assert(inv.get_item_count(fast)==0 and #at(1,18).belt_neighbours.inputs==2)
  assert(r.upper.count_entities_filtered{type='item-entity'}==0)
  log('OE_CONTACT isolated=0 independent=0 deliberate=1')
  line(-4,24,4,0); line(1,24,4,0)
  storage.queue={feed=at(-4,24),sink=at(5,24),stop=at(0,24),sent={0,0},got={0,0}}
end

local function extend(step)
  local q=storage.queue
  if step==4700 then
    local p=game.get_player(1)
    local t={source=belt,level=2,target=2,quality='normal',direction=east,
      start={x=.5,y=24.5},x=1.5,y=24.5}
    local bill,why=build.plan(p,t)
    for i=1,2 do assert(q.stop.get_transport_line(i).get_item_count(tags[i])>=2) end
    assert(not why and #bill==0 and build.commit(p,t,bill) and not q.stop.valid)
  end
  for i=1,2 do
    if step<=4660 and q.feed.get_transport_line(i).insert_at_back(tags[i]) then q.sent[i]=q.sent[i]+1 end
    local out=q.sink.get_transport_line(i)
    assert(out.get_item_count()==out.get_item_count(tags[i]),'Wrong lane after extending')
    q.got[i]=q.got[i]+out.remove_item(tags[i])
    if step<=4700 then assert(q.got[i]==0) end
    if step==5300 then
      assert(q.got[i]==q.sent[i] and q.got[i]>0)
      log('OE_EXTENDED lane='..i..' sent='..q.sent[i]..' delivered='..q.got[i])
    end
  end
end

return function(step)
  if step==1 then
    game.forces.player.technologies['oe-elevation-2'].research_recursive()
    storage.pairs={}
    for _, shape in ipairs{'straight','turn','side'} do
      storage.pairs[#storage.pairs+1]={row(shape,false),row(shape,true)}
    end
    game.speed=16
  end
  if step==2400 then game.speed=1 end
  for _, pair in ipairs(storage.pairs) do
    advance(pair[1],step); advance(pair[2],step)
    if step==1000 or step==1800 or step==2500 or step==2501 or step==3400 or step==4400 then compare(pair[1],pair[2],step) end
  end
  if step==1100 then
    local r=storage.pairs[1][2]
    local main=assert(r.upper.find_entity('oe-carrier-' .. belt,{9.5,.5}))
    local before=#main.belt_neighbours.inputs
    put(r.s,'oe-part-2-2-oe-support',9,1,north)
    put(r.s,'oe-node-2-2-' .. belt,9,1,north)
    assert(#main.belt_neighbours.inputs==before,'Unrequested side feed from isolated support')
  end
  if step==4400 then edits(storage.pairs[1][2]) end
  if step>4400 then extend(step) end
  return step==2500 or step==5300
end
