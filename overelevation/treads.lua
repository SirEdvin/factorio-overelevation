-- The game advances these animations. Only completed edges change a bend;
-- there is no per-tick search for neighbouring belts or nearby players.
local art = require('__overelevation__.hardware')
local vectors = require('__overelevation__.route').vectors
local function track(list,world,pos,d,source,a,b,from,player)
  local face = source.face
  local straight = face['run'..d]
  local v = vectors[d]
  local level = source.kind=='splitter' and a or math.max(a,b)
  local function animate(spec)
    spec.surface = world
    spec.render_layer = spec.render_layer or art.layers[level]
    spec.animation_speed = spec.animation_speed or face.speed
    if player then
      spec.render_layer,spec.players,spec.tint = 'air-object',{player},{.46,.82,.74,.82}
    end
    local obj = rendering.draw_animation(spec)
    list[#list+1] = obj
    return obj
  end
  -- Alternating sheets (e.g. turbo) carry one chevron across two tiles.
  -- Phase follows the factory grid, not the height-shifted drawing point.
  local function phase(dx,dy)
    if face.half_cycle and (math.floor(pos.x+dx)+math.floor(pos.y+dy))%2==1 then
      return face.half_cycle
    end
  end
  local x,y = pos.x,pos.y-a*art.rise
  if source.kind=='splitter' then
    for _,side in ipairs{-.5,.5} do
      local dx,dy=-side*v[2],side*v[1]
      animate{animation=straight,target={x+dx,y+dy},animation_offset=phase(dx,dy)}
    end
    for _,key in ipairs{'patch','body'} do
      local name=face[key..d]
      if name then animate{animation=name,target={x,y},animation_speed=face.drive,render_layer=art.covers[level]} end
    end
  elseif a~=b then
    for i=-1,1 do
      local spec=art.incline(pos,v,a,b,i)
      spec.animation,spec.animation_offset=straight,phase(i*v[1],i*v[2])
      if i==-1 and a==0 or i==1 and b==0 then spec.render_layer='floor-mechanics' end
      animate(spec)
    end
  else
    return animate{animation=from and face[from..':'..d] or straight,target={x,y},animation_offset=phase(0,0)}
  end
end

local function bend(tip)
  if not tip or not tip.tread or not tip.tread.valid or not tip.entity.valid then return end
  local d = tip.entity.direction
  local input
  for side in pairs(tip.edges) do
    if side~=d then
      if input or side==(d+8)%16 then input=nil;break end
      input=(side+8)%16
    end
  end
  local face=tip.source.face
  local name=input and face[input..':'..d] or face['run'..d]
  if tip.tread.animation~=name then tip.tread.animation=name end
end

return {track=track,bend=bend}
