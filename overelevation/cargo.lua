-- Project the engine's actual item positions. Never advance an animation by
-- elapsed time: a full output can stop one lane halfway up the incline.
local art = require('hardware')
local function project(world,level,e,previous,current)
  local grade = storage.grades and storage.grades[e.unit_number]
  local layer = art.cargo[grade and grade.level or level]
  for lane=1,e.get_max_transport_line_index() do
    local line = e.get_transport_line(lane)
    if #line>0 then
      for _,item in ipairs(line.get_detailed_contents()) do
        local pos = line.get_line_item_position(item.position)
        local h = level
        if grade then
          local along = (pos.x-grade.x)*grade.dx+(pos.y-grade.y)*grade.dy
          h = grade.middle+along*grade.rate
        end
        pos.y = pos.y-h*art.rise-.09
        local id = item.unique_id
        local sprite = 'item/'..item.stack.name
        local obj = previous[id]
        if obj and obj.valid and obj.surface==world then
          previous[id]=nil
          obj.target=pos
          if obj.render_layer~=layer then obj.render_layer=layer end
          if obj.sprite~=sprite then obj.sprite=sprite end
        else
          obj=rendering.draw_sprite{surface=world,sprite=sprite,target=pos,render_layer=layer,
            sprite_width=.38,sprite_height=.38}
        end
        current[id]=obj
      end
    end
  end
end

-- Use the native spatial index of each private belt deck, never storage.active.
-- Bound the detail window even in map view. Overlapping observers share sprites.
return function()
  if not storage.decks then return end
  local seen,current,previous = {},{},storage.cargo_views or {}
  for _,player in pairs(game.connected_players) do
    local world=player.surface
    local decks=storage.decks[world.index]
    if decks then
      local pos,size=player.position,player.display_resolution
      local scale=64*math.max(.5,player.zoom)
      local w,h=math.min(48,size.width/scale+2),math.min(32,size.height/scale+3)
      local query={area={{pos.x-w,pos.y-h},{pos.x+w,pos.y+h}},type={'transport-belt','linked-belt','splitter'}}
      for level,deck in pairs(decks) do
        if deck.valid then
          for _,e in pairs(deck.find_entities_filtered(query)) do
            local id=e.unit_number
            if not seen[id] then
              seen[id]=true
              project(world,level,e,previous,current)
            end
          end
        end
      end
    end
  end
  for _,obj in pairs(previous) do if obj.valid then obj.destroy() end end
  storage.cargo_views=current
end
