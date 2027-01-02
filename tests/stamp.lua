-- Ctrl+C exercises the player setup event; create_blueprint() alone does not.
local red=defines.wire_connector_id.circuit_red
local body='oe-part-1-2-splitter'
local function put(name,x,y,d)
  return (assert(storage.s.create_entity{name=name,position={x,y},force='player',direction=d or 4,raise_built=true},name))
end
local function anchor(x,y,item)
  put('oe-part-3-3-oe-support',x,y)
  put('oe-node-3-3-'..item,x,y,8)
end
local function setup(p)
  local s=game.create_surface('oe-stamp');storage.s=s
  s.generate_with_lab_tiles=true;s.always_day=true
  s.request_to_generate_chunks({0,0},2);s.force_generate_chunk_requests()
  p.set_controller{type=defines.controllers.god};p.teleport({0,0},s);p.zoom=1
  p.force.chart(s,{{-32,-32},{32,32}})
  for i=1,3 do p.force.technologies['oe-elevation-'..i].researched=true end
  local e=put(body,-8.5,0)
  put('oe-part-1-2-oe-support',-8.5,-.5)
  put('oe-branch-1-2-oe-ramp',-6.5,.5)
  for i=1,3 do put('oe-part-1-2-transport-belt',-8.5+i,.5) end
  storage.deck=game.surfaces['oe-deck-'..s.index..'-1']
  local n=assert(storage.deck.find_entity('oe-carrier-splitter',e.position))
  n.splitter_output_priority='right';n.splitter_filter='iron-plate'
  local control=n.get_or_create_control_behavior()
  control.set_input_side=true
  control.input_right_condition={first_signal={type='virtual',name='signal-A'},comparator='>',constant=17}
  local source=put('constant-combinator',-10.5,2.5)
  assert(e.get_wire_connector(red,true).connect_to(source.get_wire_connector(red,true)))
  anchor(-6.5,-3.5,'pipe');anchor(-6.5,4.5,'bundle-wide')
  for i=1,7 do put('oe-part-3-3-'..(i<=4 and 'pipe' or 'bundle-wide'),-6.5,-3.5+i,8) end
  storage.port=put('roboport',8,0)
  storage.chest=put('storage-chest',11.5,.5)
  assert(storage.port.get_inventory(defines.inventory.roboport_robot).insert{name='construction-robot',count=32}==32)
  log('OE_READY')
end
script.on_event(defines.events.on_player_setup_blueprint,function(event)
  local bp=event.stack or event.record
  local entities=bp.get_blueprint_entities()
  log('OE_COPY '..#entities)
  assert(#entities==18,serpent.line(entities))
  for _,e in pairs(entities) do
    if e.name==body then
      local v=assert(e.tags and e.tags.oe_splitter,serpent.line(e))
      assert(v.output.priority=='right' and v.side==1 and v.filter.name=='iron-plate')
      storage.copied=game.tick
    end
  end
end)
local function paste(p,r)
  p.build_from_cursor{position={16,r.y},direction=4,flip_horizontal=r.flip}
end
local function stamp(p,r)
  paste(p,r)
  local ghosts=storage.s.find_entities_filtered{area=r.area,type='entity-ghost'}
  local west,east
  for _,e in pairs(ghosts) do
    local name=e.ghost_name
    if name==body then r.pos=e.position;r.d=e.direction;assert(e.tags.oe_splitter)
    elseif name=='oe-node-3-3-pipe' then r.pipe=e.position
    elseif name=='oe-node-3-3-bundle-wide' then r.wide=e.position end
  end
  log('OE_PASTE '..serpent.line{#ghosts,r})
  assert(#ghosts==18 and r.pos and r.wide.y==r.pipe.y and math.abs(r.wide.x-r.pipe.x)==8)
  local sign=r.wide.x>r.pipe.x and 1 or -1
  r.extra={x=r.pipe.x-sign*3,y=r.pipe.y}
  anchor(r.extra.x,r.extra.y,'pipe')
  r.plain=(sign==1 and 5 or 4)+2
end
local function supply(r,structure)
  local bill=structure and {['oe-ramp']=1,['oe-support']=3} or {splitter=1,['transport-belt']=3,
    ['constant-combinator']=1,pipe=r.plain,['bundle-wide']=11-r.plain}
  for item,n in pairs(bill) do assert(storage.chest.insert{name=item,count=n}==n) end
end
local function verify(r)
  local s=storage.s
  local b=assert(s.find_entity(body,r.pos))
  local n=assert(storage.deck.find_entity('oe-carrier-splitter',r.pos))
  local src=assert(s.find_entities_filtered{area=r.area,name='constant-combinator'}[1])
  local pin=b.get_wire_connector(red,false)
  assert(pin.is_connected_to(src.get_wire_connector(red,false)))
  assert(pin.is_connected_to(n.get_wire_connector(red,false),defines.wire_origin.script))
  assert(pin.connection_count==2)
  local hand=r.flip and 'left' or 'right'
  assert(n.splitter_filter and n.splitter_filter.name=='iron-plate' and n.splitter_output_priority==hand)
  local control=n.get_or_create_control_behavior()
  assert(control.set_input_side and control['input_'..hand..'_condition'].constant==17)
  assert(b.direction==r.d and n.direction==r.d and (r.d==0 or r.d==8))
  local sign=r.d==8 and 1 or -1
  for i=1,3 do
    local pos={r.pos.x+sign*(r.flip and .5 or -.5),r.pos.y+i*sign}
    assert(s.find_entity('oe-part-1-2-transport-belt',pos).direction==r.d)
    if i==2 then assert(s.find_entity('oe-branch-1-2-oe-ramp',pos).direction==r.d) end
  end
  local f=assert(s.find_entity('oe-fluid-3-pipe',r.extra))
  assert(f.get_fluid_segment_id(1)==s.find_entity('oe-fluid-3-wide-pipe',r.wide).get_fluid_segment_id(1))
  assert(f.get_fluid_segment_capacity(1)==100*(r.plain+1)+375*(11-r.plain))
  assert(s.count_entities_filtered{area=r.area,type='entity-ghost'}==0 and storage.chest.get_item_count()==0)
  if r.native then assert(n==r.native and b==r.body and f==r.tip) end
  r.native,r.body,r.tip=n,b,f
  log('OE_BUILT '..hand..' direction='..n.direction..' plain='..r.plain..' wide='..(11-r.plain))
end
return function(p)
  if not p then return end
  if not storage.s then setup(p);return end
  storage.port.energy=100000000
  if not storage.copied then return end
  local t=game.tick-storage.copied
  if t==10 then
    assert(p.is_cursor_blueprint());game.speed=8
    storage.rows={}
  end
  if t==10 or t==4610 then
    local y=t==10 and -11 or 11
    local r={y=y,area={{5,y-7},{28,y+7}},flip=y>0}
    table.insert(storage.rows,r);stamp(p,r)
  end
  if t<10 then return end
  local step=t%4600
  if step==14 or step==2000 or step==4300 or step==4500 then
      local r=storage.rows[#storage.rows]
      local count=storage.s.count_entities_filtered{area=r.area,type='entity-ghost'}
      log('OE_CHECK t='..t..' pending='..count)
      if step==14 then assert(count==20);supply(r,r.flip)
      elseif step==2000 then
        assert(count==(r.flip and 16 or 4) and storage.chest.get_item_count()==0)
        assert(not storage.deck.find_entity('oe-carrier-splitter',r.pos))
        supply(r,not r.flip)
      else
        verify(r)
        if step==4300 then paste(p,r) end
      end
    if step==4500 and r.flip then game.speed=1;return true end
  end
end
