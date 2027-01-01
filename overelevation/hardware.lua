-- The same projected pivot is used by prototype pictures, planner and cargo.
local M = {rise=34/64, layers={'higher-object-above','elevated-rail-metal','elevated-object'},
  cargo={'above-inserters','elevated-rail-above-metal','elevated-higher-object'}}
local function key(role,d)
  if role=='hub' or role=='shoe' or role:sub(1,5)=='tower' then d=4 end
  return role..'-'..d
end

local function sprite(role,d,height)
  return {filename='__overelevation__/graphics/'..key(role,d)..'.png',size=256,scale=.5,
    shift={0,-height*M.rise}}
end

function M.name(role,d)
  return 'oe-view-'..key(role,d)
end

function M.slope(kind,a,b)
  return kind..(a<b and '-up' or '-down')
end

function M.picture(item,a,b,source,anchor)
  local role,height
  if item=='oe-support' then role,height='tower-'..a,a==3 and .5/M.rise or 0
  elseif item=='oe-ramp' then role,height=M.slope('frame',a,b),(a+b)/2
  elseif source.kind=='splitter' then role,height='splitter',a
  elseif a~=b then role,height='shoe',(a+b)/2
  elseif source.kind=='pipe' then role,height=anchor and 'hub' or 'pipe',a
  else role,height='belt',a end
  local picture={}
  for i,dir in ipairs{'north','east','south','west'} do
    local d=(i-1)*4
    local body=sprite(role,d,height)
    local shadow=sprite(role,d,0)
    -- Project onto the factory floor, not onto the next deck. The wider
    -- silhouette under each incline covers the three individual shoes.
    local lift=math.max(height,.15)
    shadow.draw_as_shadow=true
    shadow.tint={0,0,0,.54}
    shadow.shift={lift*.32,lift*.13}
    if item=='oe-support' then shadow.shift={.12,.06-height*M.rise} end
    if role=='shoe' then
      shadow=sprite(source.kind=='pipe' and 'pipe' or 'belt',d,0)
      shadow.draw_as_shadow=true
      shadow.tint={0,0,0,.46}
      shadow.shift={lift*.32,lift*.13}
    end
    picture[dir]={layers={body,shadow}}
  end
  return picture
end

function M.define()
  for _,role in ipairs{'belt','pipe','splitter','socket','belt-up','belt-down','pipe-up','pipe-down',
      'frame-up','frame-down','hub','tower-1','tower-2','tower-3'} do
    for d=0,12,4 do
      if key(role,d)==role..'-'..d then
        local p=sprite(role,d,0)
        p.type,p.name='sprite',M.name(role,d)
        data:extend{p}
      end
    end
  end
end

return M
