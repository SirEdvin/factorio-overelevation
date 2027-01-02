-- Production splitter against the same length of vanilla belt. Each of the
-- four inputs (two ports x two lanes) has its own material and ledger.
local build = require('__overelevation__.construction')
local east = defines.direction.east
local red,green = defines.wire_connector_id.circuit_red,defines.wire_connector_id.circuit_green
local signal = {type='virtual',name='signal-I',quality='normal'}
local items = {'iron-plate','stone','copper-plate','coal'}
local belt = 'transport-belt'
local function row(mode,raised)
  local s = game.create_surface('oe-' .. mode .. (raised and '-up' or '-flat'))
  s.generate_with_lab_tiles = true
  s.request_to_generate_chunks({0,0},1)
  s.force_generate_chunk_requests()
  local r = {s=s,mode=mode,feed={},sink={},sent={0,0,0,0},got={0,0,0,0},out={0,0,0,0}}
  local function put(name,x,y)
    local e = s.create_entity{name=name,position={x+.5,y+.5},direction=east,force='player',raise_built=true}
    assert(e and e.valid,name)
    return e
  end
  local function ramp(x,y,a,b)
    local id = 'oe-part-' .. a .. '-' .. b .. '-'
    for i=0,2 do put(id .. belt,x+i,y) end
    put(id .. 'oe-ramp',x+1,y)
  end
  for port=1,2 do
    local y = port-1
    r.feed[port],r.sink[port] = put(belt,-7,y),put(belt,7,y)
    if raised then
      ramp(-6,y,0,1); ramp(4,y,1,0)
      for i=1,3 do
        put('oe-part-1-1-transport-belt',-i,y)
        put('oe-part-1-1-transport-belt',i,y)
      end
    else
      for i=1,6 do put(belt,-i,y); put(belt,i,y) end
    end
  end
  if raised then
    r.terminal = put('oe-part-1-1-splitter',0,.5)
    local deck = assert(s.find_entity('oe-mouth-transport-belt',{-5.5,.5})).linked_belt_neighbour.surface
    assert(not deck.find_entity('oe-carrier-splitter',{.5,1}))
    r.foot = put('oe-part-1-1-oe-support',0,0)
    r.body = assert(deck.find_entity('oe-carrier-splitter',{.5,1}),'Inactive splitter')
    assert(#r.terminal.get_inventory(defines.inventory.chest)==0)
    for port=1,2 do
      for i=1,3 do
        for _,k in ipairs{-i,i} do assert(deck.find_entity('oe-carrier-transport-belt',{k+.5,port-.5}),k) end
      end
    end
  else
    r.body = put('splitter',0,.5)
    r.terminal = r.body
  end
  if mode ~= 'balanced' then
    r.body.splitter_output_priority = 'right'
    if mode=='filtered' then r.body.splitter_filter = items[1] end
    for _,id in ipairs{red,green} do
      local source = put('constant-combinator',id==red and -1 or 1,3)
      local control = source.get_or_create_control_behavior()
      local section = control.get_section(1) or control.add_section()
      section.set_slot(1,{value=signal,min=id==red and -3 or 2})
      assert(source.get_wire_connector(id,true).connect_to(r.terminal.get_wire_connector(id,true)))
    end
    local control = r.body.get_or_create_control_behavior()
    control.set_input_side = true
    if raised then log('OE_CIRCUIT input=' .. serpent.line(control.input_left_condition) .. ' networks=' .. serpent.line(control.input_networks)) end
  end
  return r
end

local function tick(r,t)
  for port=1,2 do
    for lane=1,2 do
      local k = 2*(port-1)+lane
      if t <= 2600 and r.feed[port].get_transport_line(lane).insert_at_back(items[k]) then r.sent[k]=r.sent[k]+1 end
      if port==1 or t<=1100 or t>1800 then
        local line = r.sink[port].get_transport_line(lane)
        for _,item in ipairs(line.get_contents()) do
          local i = items[lane]==item.name and lane or lane+2
          assert(items[i]==item.name,'Changed lane')
          if r.mode=='filtered' then assert((port==2)==(i==1),'Wrong filter destination') end
          local n = line.remove_item{name=item.name,count=item.count}
          r.got[i],r.out[k] = r.got[i]+n,r.out[k]+n
        end
      end
    end
  end
end

local function compare(a,b,t)
  for _,r in ipairs{a,b} do
    if r.mode~='balanced' then
      assert(r.body.get_signal(signal,red)==-3 and r.body.get_signal(signal,green)==2,'Missing wire')
      assert(r.body.splitter_input_priority=='left' and r.body.splitter_output_priority=='right')
      if r.mode=='filtered' then assert(r.body.splitter_filter.name==items[1]) end
    end
    if t==1100 then r.stop={r.out[1],r.out[2],r.out[3],r.out[4]}
    elseif t==1700 or t==1701 then
      assert(r.stop[3]==r.out[3] and r.stop[4]==r.out[4] and r.stop[2]<r.out[2])
      if r.mode=='priority' then assert(r.sent[1]>r.sent[3]) end
    elseif t==3400 then
      for i=1,4 do assert(r.sent[i]>0 and r.sent[i]==r.got[i],'Lost cargo') end
      assert(r.out[3]>r.stop[3])
    end
  end
  log('OE_PAIR ' .. b.mode .. ' t=' .. t .. ' sent=' .. serpent.line(b.sent) .. ' out=' .. serpent.line(b.out))
  for _,field in ipairs{'sent','got','out'} do
    for i=1,4 do assert(a[field][i]==b[field][i],field .. ' ground=' .. serpent.line(a[field]) .. ' upper=' .. serpent.line(b[field])) end
  end
end

local function plan_ports(player)
  local s = game.create_surface('oe-drawn-junction')
  s.generate_with_lab_tiles = true
  s.request_to_generate_chunks({0,0},1)
  s.force_generate_chunk_requests()
  player.teleport({.5,.5},s)
  local inv = player.get_main_inventory()
  inv.clear()
  for item,n in pairs{['oe-support']=5,splitter=1,[belt]=16} do assert(inv.insert{name=item,count=n}==n) end
  local function draw(source,x,y,goal,n)
    local plan = {source=source,level=1,target=1,side=1,direction=east,quality='normal',
      start={x=x+.5,y=y+.5},x=goal+.5,y=y+.5}
    local bill,err=build.plan(player,plan)
    assert(not err and #bill==n,serpent.line(err)..' bill='..#bill)
    assert(build.commit(player,plan,bill))
    local repeat_bill,reason=build.plan(player,plan)
    assert(not reason and #repeat_bill==0)
  end
  draw('splitter',0,0,0,2)
  for y=0,1 do draw(belt,-4,y,0,5); draw(belt,0,y,4,5) end
  assert(inv.get_item_count()==0 and s.count_entities_filtered{type='entity-ghost'}==0)
  local deck=game.surfaces['oe-deck-'..s.index..'-1']
  local native=assert(deck.find_entity('oe-carrier-splitter',{.5,1}))
  assert(#native.belt_neighbours.inputs==2 and #native.belt_neighbours.outputs==2)
  log('OE_DRAWN ports=4 splitters=1 supports=5 belts=16 repeat=0')
end

return function(t,warm)
  if t==1 then
    game.forces.player.technologies['oe-elevation-1'].research_recursive()
    storage.pairs={}
    for _,mode in ipairs{'balanced','priority','filtered'} do storage.pairs[mode]={row(mode,false),row(mode,true)} end
    game.speed=8
  elseif t==1600 then game.speed=1 end
  for _,pair in pairs(storage.pairs) do
    for _,r in ipairs(pair) do tick(r,t) end
    if t==1100 or t==1700 or t==1701 or t==2600 or t==3400 then compare(pair[1],pair[2],t) end
  end
  if t==1701 then
    local r=storage.pairs.filtered[2]
    local player=assert(game.get_player(1))
    player.set_controller{type=defines.controllers.god}
    player.teleport({.5,1},r.s)
    player.get_main_inventory().clear()
    player.mine_entity(r.terminal)
    r.terminal=assert(r.s.find_entity('oe-part-1-1-splitter',{.5,1}))
    assert(player.get_main_inventory().get_item_count()==0 and r.body.valid)
    plan_ports(player)
  end
  return t==1700 or t==3400
end
