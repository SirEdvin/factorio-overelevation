-- Hardware that depends on a complete connection belongs to that connection,
-- not to a replaceable payment proxy. Clearing a span removes just its sockets.
local art = require('__overelevation__.hardware')
local vectors = require('__overelevation__.route').vectors
local function draw(group,s,pos,level,role,d,layer)
  group.views = group.views or {}
  group.views[#group.views+1] = rendering.draw_sprite{sprite=art.name(role,d),surface=s,
    target={pos.x,pos.y-level*art.rise},render_layer=layer}
end

local function incline(group,ramp,p,kind)
  local pos,d = ramp.position,ramp.direction
  local layer = art.layers[math.max(p.a,p.b)]
  local role = art.slope(kind=='pipe' and 'pipe' or 'belt',p.a,p.b)
  draw(group,ramp.surface,pos,(p.a+p.b)/2,role,d,layer)
  if kind=='pipe' then return end
  local v = vectors[d]
  group.grade = {x=pos.x,y=pos.y,dx=v[1],dy=v[2],middle=(p.a+p.b)/2,
    rate=(p.b-p.a)/3,level=math.max(p.a,p.b)}
  storage.grades = storage.grades or {}
  group.grade_ids = {}
  for _,e in ipairs(group.native) do
    if e~=group.splitter and e.surface~=ramp.surface then
      storage.grades[e.unit_number] = group.grade
      group.grade_ids[e.unit_number] = true
    end
  end
end

local function sockets(group)
  for _,edge in ipairs(group.ends) do
    local tip = edge.tip
    if not tip.face then
      draw(group,tip.entity.surface,tip.position,tip.level,'socket',edge.face,art.layers[tip.level])
    end
  end
end

local function discard(group)
  for _,o in ipairs(group.views or {}) do if o.valid then o.destroy() end end
  for id in pairs(group.grade_ids or {}) do storage.grades[id]=nil end
end

local function replace(group,id,e)
  if group.grade_ids and group.grade_ids[id] then
    group.grade_ids[id],group.grade_ids[e.unit_number] = nil,true
    storage.grades[id],storage.grades[e.unit_number] = nil,group.grade
  end
end

local function preview(player,t,parts,c)
  local function add(role,p,level)
    t.drawings[#t.drawings+1] = rendering.draw_sprite{sprite=art.name(role,p.direction),surface=player.surface,
      players={player},target={p.position.x,p.position.y-level*art.rise},render_layer='air-object',
      tint={.46,.82,.74,.82}}
  end
  for _,p in ipairs(parts) do
    local spec = c.parts[p.name]
    local a,b = spec.a,spec.b
    local source = c.sources[spec.source]
    if p.item=='oe-support' then add('tower-'..a,p,a==3 and .5/art.rise or 0)
    elseif p.item=='oe-ramp' then
      add(art.slope('frame',a,b),p,(a+b)/2)
      add(art.slope(c.sources[t.source].kind=='pipe' and 'pipe' or 'belt',a,b),p,(a+b)/2)
    elseif source.kind=='splitter' then add('splitter',p,a)
    elseif a==b then add(source.kind=='pipe' and (spec.anchor and 'hub' or 'pipe') or 'belt',p,a) end
  end
end

-- The native selection brackets sit on the shared floor tile. Outline the
-- selected deck at its projected height as well, only for this observer.
local function highlight(event)
  local index=event.player_index
  local previous=storage.highlights and storage.highlights[index]
  if previous then
    if previous.valid then previous.destroy() end
    storage.highlights[index]=nil
  end
  local player=game.get_player(index)
  local e=player and player.selected
  if not e then return end
  local part=prototypes.mod_data['oe-catalogue'].data.parts[e.name]
  if not part or part.a~=part.b or e.type=='container' then return end
  local y=-part.a*art.rise
  local foot=part.item=='oe-support'
  storage.highlights=storage.highlights or {}
  storage.highlights[index]=rendering.draw_rectangle{surface=e.surface,players={player},
    color=foot and {1,.7,.1} or {.15,1,.85},width=3,
    left_top={entity=e,offset={-.51,y-.24}},right_bottom={entity=e,offset={.51,y+.24}}}
end

return {incline=incline,sockets=sockets,replace=replace,discard=discard,preview=preview,highlight=highlight}
