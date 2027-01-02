-- Every freezable carrier pays Factorio's own heat cost. The only scripted
-- work is moving energy between isolated buffers and real heat-pipe feeds.
local art = require('__overelevation__.hardware')
local M = {}
local feeds = {{-1,0},{1,0},{0,-1},{0,1},{0,0}}

function M.cold(world)
  return world.planet and world.planet.name=='aquilo'
end

function M.associate(world,s,level)
  if M.cold(world) and not s.planet then
    game.planets['oe-cold-'..level].associate_surface(s)
  end
end

local function key(s,x,y)
  return s.index..':'..math.floor(x)..':'..math.floor(y)
end

local function connect(socket,pipe)
  if pipe.force~=socket.pad.force or pipe.name:sub(1,11)=='oe-thermal-' then return end
  socket.source = pipe
  storage.thermal.live[socket.id] = socket
end

function M.built(e)
  local index = storage.thermal and storage.thermal.sockets
  if not index then return end
  local pos = e.position
  for _,socket in pairs(index[key(e.surface,pos.x,pos.y)] or {}) do connect(socket,e) end
end

-- A socket is passive until a matching pipe exists. Native build events
-- wake only the sockets at the pipe's tile; no surface polling.
local function listen(group,world,pad,pos,side)
  local index = storage.thermal.sockets
  for i,v in ipairs(feeds) do
    if not side or side==i then
      local x,y = pos.x+v[1],pos.y+v[2]
      local id = key(world,x,y)
      local row = index[id] or {}
      index[id] = row
      local socket = {id=id..':'..pad.unit_number, key=id, pad=pad, group=group}
      row[socket.id] = socket
      table.insert(group.heat.sockets,socket)
      for _,e in pairs(world.find_entities_filtered{type='heat-pipe',position={x,y}}) do connect(socket,e) end
    end
  end
end

local function overlay(h,e,p,pad)
  local tower = p.structure=='oe-support'
  local height = tower and (p.a==3 and .5/art.rise or 0) or (p.a+p.b)/2
  local role = tower and 'tower-'..p.a or art.slope('frame',p.a,p.b)
  local o = rendering.draw_sprite{sprite=art.name('hot-'..role,e.direction),surface=e.surface,
    target={e.position.x,e.position.y-height*art.rise},visible=false,
    render_layer=tower and 'object-under' or 'higher-object-under'}
  table.insert(h.lamps,{object=o,pad=pad})
end

local function link(group,a,b)
  table.insert(group.heat.links,{a,b})
end

local function wake(group)
  if group and group.heat then storage.thermal.active[group.heat.id]=group end
end

local function pad_for(h,e,axis)
  local pad = assert(e.surface.create_entity{name='oe-thermal-'..axis,position=e.position,force=e.force})
  pad.destructible,pad.rotatable,pad.operable = false,false,false
  table.insert(h.pads,pad)
  return pad
end

function M.install(group)
  if group.heat then return end
  local ends = group.ends
  local part = ends and ends[1].tip.entity or group.parts[1]
  local world = part.surface
  if not M.cold(world) then return end
  local c = prototypes.mod_data['oe-catalogue'].data
  storage.thermal = storage.thermal or {sockets={},live={},active={},serial=0}
  local state = storage.thermal
  state.serial = state.serial+1
  local h = {id=state.serial,pads={},links={},sockets={},lamps={}}
  group.heat = h
  if ends then
    local left,right = ends[1].tip,ends[2].tip
    if left.pad and right.pad then
      -- No side contacts. Native in-line pipes conduct within the paid
      -- interior. Only the two boundary exchanges need Lua, even at 64 tiles.
      local axis = ends[1].face%8==4 and 'horizontal' or 'vertical'
      for _,e in ipairs(group.native) do pad_for(h,e,axis) end
      if #h.pads==0 then link(group,left.pad,right.pad)
      else
        link(group,left.pad,h.pads[1]); link(group,h.pads[#h.pads],right.pad)
      end
      wake(group)
      return
    end
  end
  local p = c.parts[part.name]
  if not ends and p.heated then
    -- An isolated belt node materialises later. Give it its socket only
    -- when the first completed span really creates its native carrier.
    if #group.native==0 then group.heat=nil; return end
    for i,e in ipairs(group.native) do
      local pad = pad_for(h,e,'pad')
      if i>1 then link(group,h.pads[i-1],pad) end
      for _,tip in pairs(group.ports) do if tip.native==e then tip.pad=pad end end
    end
    for _,e in ipairs(group.parts) do
      local spec = c.parts[e.name]
      if spec.structure then
        local foot = spec.structure=='oe-support'
        local pad = foot and h.pads[1] or h.pads[#h.pads-1]
        if foot then listen(group,world,pad,e.position,spec.a)
        else
          local side = e.direction%8==4 and 3 or 1
          listen(group,world,pad,e.position,side)
          listen(group,world,pad,e.position,side+1)
        end
        overlay(h,e,spec,pad)
      end
    end
    wake(group)
  else
    -- Ordinary transport needs local ground heating for each tile; pads
    -- have no contacts. A ground mouth already pays its share in the world.
    for _,e in ipairs(group.native) do
      if e.surface~=world then
        local pad=pad_for(h,e,'pad')
        local foot = not ends and p.structure=='oe-support' and (not group.body or e==group.splitter)
        listen(group,world,pad,foot and part.position or e.position,foot and p.a or nil)
      end
    end
    if #group.native==0 then group.heat=nil end
  end
end

function M.discard(group)
  local h = group.heat
  if not h then return end
  local state = storage.thermal
  state.active[h.id]=nil
  for _,s in ipairs(h.sockets) do
    state.live[s.id]=nil
    local row=state.sockets[s.key]
    row[s.id]=nil
    if not next(row) then state.sockets[s.key]=nil end
  end
  for _,l in ipairs(h.lamps) do if l.object.valid then l.object.destroy() end end
  for _,e in ipairs(h.pads) do if e.valid then e.destroy() end end
  for _,tip in pairs(group.ports) do tip.pad=nil end
  group.heat=nil
end

-- Specific heat is J/degree. Never raise a source, draw below equilibrium,
-- or deposit more energy than was removed. All private pads are identical.
local function update()
  local state=storage.thermal
  if not state then return end
  for id,s in pairs(state.live) do
    local a,b=s.source,s.pad
    if not a.valid or not b.valid then state.live[id]=nil
    elseif a.temperature>b.temperature and a.temperature>30 then
      local ca,cb=a.prototype.heat_buffer_prototype.specific_heat,b.prototype.heat_buffer_prototype.specific_heat
      local maximum=b.prototype.heat_buffer_prototype.max_temperature
      local delta=math.min((a.temperature-b.temperature)*ca/(ca+cb),maximum-b.temperature)
      a.temperature=a.temperature-delta*cb/ca
      b.temperature=b.temperature+delta
      if #s.group.heat.lamps>0 then wake(s.group) end
    end
  end
  if not next(state.active) then return end
  local pending={}
  for id,group in pairs(state.active) do
    local h=group.heat
    local hot=false
    for _,pair in ipairs(h.links) do
      local a,b=pair[1],pair[2]
      if a.valid and b.valid then
        local mean=(a.temperature+b.temperature)*.5
        a.temperature,b.temperature=mean,mean
        if mean>=30 then hot=true end
      end
    end
    for _,lamp in ipairs(h.lamps) do
      local on=lamp.pad.valid and lamp.pad.temperature>=30
      if lamp.object.valid then lamp.object.visible=on end
      hot=hot or on
    end
    if not hot then state.active[id]=nil
    elseif group.ends then
      for _,endpoint in ipairs(group.ends) do pending[endpoint.tip.owner]=true end
    else
      for _,tip in pairs(group.ports) do
        for _,edge in pairs(tip.edges) do if edge.heat and #edge.heat.links>0 then pending[edge]=true end end
      end
    end
  end
  for group in pairs(pending) do wake(group) end
end

M.update=update
return M
