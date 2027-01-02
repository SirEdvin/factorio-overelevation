-- Same one-tile repair in a small factory and after adding distant spans.
-- Run first with the actual product, then with counters in a separate ZIP.
local measured=require('case').preset=='meter'
local function read(ticking)
  if not measured then return end
  local snapshot=remote.call('oe-meter','read')
  assert(snapshot.tick==(ticking or false),serpent.line(snapshot))
  snapshot.tick=nil
  return snapshot
end
local function idle()
  if measured then assert(not next(read()),'Unexpected idle or unrelated work') end
end
local function put(name,x,y,ghost)
  return (assert(storage.s.create_entity{name=ghost and 'entity-ghost' or name,inner_name=ghost and name or nil,
    position={x+.5,y+.5},direction=4,force='player',raise_built=true},name))
end
local function row(x,y)
  for _,u in ipairs{x,x+8} do
    put('oe-part-1-1-oe-support',u,y);put('oe-node-1-1-pipe',u,y)
  end
  for i=1,7 do put('oe-part-1-1-pipe',x+i,y) end
end
local function repair(n)
  local s=storage.s
  local first=s.find_entity('oe-fluid-1-pipe',{.5,.5})
  local last=s.find_entity('oe-fluid-1-pipe',{8.5,.5})
  assert(first.get_fluid_segment_capacity(1)==900)
  read()
  for i=1,32 do
    local chest=put('iron-chest',i,-5)
    assert(chest.destroy{raise_destroy=true})
  end
  idle()
  assert(s.find_entity('oe-part-1-1-pipe',{4.5,.5}).destroy{raise_destroy=true})
  assert(first.get_fluid_segment_id(1)~=last.get_fluid_segment_id(1))
  put('oe-part-1-1-pipe',4,0)
  assert(first.get_fluid_segment_capacity(1)==900 and last.get_fluid_segment_id(1)==first.get_fluid_segment_id(1))
  assert(s.count_entities_filtered{name='oe-fluid-1-pipe'}==9*n)
  if measured then
    local m=read()
    log('OE_WORK spans='..n..' '..serpent.line(m))
    assert(m.events==2 and m.install==7 and m.discard==1 and m.join==8 and m.local_parts<=20)
    if storage.small then
      for k,v in pairs(m) do assert(storage.small[k]==v,k) end
      for k,v in pairs(storage.small) do assert(m[k]==v,k) end
    else storage.small=m end
  end
end
return function(t)
  if t==1 then
    game.forces.player.technologies['oe-elevation-1'].researched=true
    local s=game.create_surface('oe-locality');storage.s=s
    s.generate_with_lab_tiles=true;s.request_to_generate_chunks({32,32},3);s.force_generate_chunk_requests()
    row(0,0);repair(1)
  elseif t==301 then
    idle()
    for i=0,255 do row(i%8*12,12+math.floor(i/8)*3) end
    repair(257)
  elseif t==601 then
    idle()
    -- Save after ghost creation but before the placement's one-shot work.
    for _,x in ipairs{0,6} do
      put('oe-part-1-1-oe-support',x,-12,true);put('oe-node-1-1-pipe',x,-12,true)
    end
    assert(storage.s.count_entities_filtered{type='entity-ghost'}==4)
    read(true)
  elseif t==602 then
    assert(storage.s.count_entities_filtered{type='entity-ghost'}==9)
    if measured then assert(read().local_parts>0) end
  elseif t==902 then
    idle();assert(storage.s.count_entities_filtered{type='entity-ghost'}==9)
    log('OE_IDLE small=300 large=300 cold=300 pending=9 measured='..tostring(measured))
  end
  return t==601 or t==902
end
