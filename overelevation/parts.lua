-- Every component in an assembly encodes BOTH ports in its prototype. The
-- native blueprint may reorder or omit individual ghosts and may lose tags.
local function name(item, a, b, anchor, direct, role, heated)
  local prefix = heated and 'oe-insulated-' or 'oe-'
  return prefix .. (role and role .. '-' or direct and 'link-' or anchor and 'node-' or 'part-')
    .. a .. '-' .. b .. '-' .. item
end

local function define(catalogue)
  local hardware = require('hardware')
  hardware.define()
  local parts = {}
  local function variant(item, a, b, source, anchor, direct, role, heated)
    local structure = not source and item or nil
    if heated and structure then item = 'oe-heated-'..item:sub(4) end
    local high = math.max(a,b)
    local id = name(item,a,b,anchor,direct,role,heated and source ~= nil)
    local layer = source and 'oe-deck-' or 'oe-support-'
    local layers = {[layer .. high] = true}
    -- Identical foot masks can stack without a separate, refundable base.
    -- The deck above and the planner still enforce one member per level.
    local foot = structure == 'oe-support'
    if foot then
      layers = {object = true, transport_belt = true, water_tile = true, ['oe-foot'] = true}
    elseif a ~= b and source and source.kind ~= 'splitter' then
      if math.min(a,b) > 0 then layers[layer .. math.min(a,b)] = true
      else layers.object, layers.transport_belt, layers.water_tile = true, true, true end
    elseif source and source.kind == 'splitter' then
      layers = {[layer .. a] = true}
    end
    local width = source and source.kind == 'splitter' and 2 or 1
    local y = (2 - ((foot or source and source.kind == 'splitter') and a or high)) * .33
    local ground = source and data.raw[source.kind][source.name]
    local icon = '__overelevation__/graphics/' .. (a == b and 'support' or 'ramp') .. '.png'
    local label = source and (ground.localised_name or {'entity-name.' .. ground.name}) or {'item-name.' .. item}
    local prototype = {type = 'simple-entity-with-owner', name = id,
      flags = {'placeable-player', 'player-creation', 'not-upgradable'},
      localised_name = {'oe.part', label, tostring(a), tostring(b)},
      icon = heated and structure and data.raw.item[item].icon or icon, hidden_in_factoriopedia = true, max_health = ground and ground.max_health or 200,
      surface_conditions = ground and table.deepcopy(ground.surface_conditions),
      resistances = ground and table.deepcopy(ground.resistances),
      collision_box = {{.1-width/2,-.4},{width/2-.1,.4}},
      collision_mask = {layers = layers, not_colliding_with_itself = foot},
      -- Leave a handle at either edge of a supported tile. Otherwise the
      -- higher-priority transport covers the entire footing's hit box.
      selection_box = {{(anchor and .22 or .02)-width/2,y-.15},
                       {width/2-(anchor and .22 or .02),y+.15}},
      selection_priority = source and 52 or 51,
      render_layer = foot and 'object-under' or a~=b and 'higher-object-under' or hardware.layers[a],
      picture = hardware.picture(structure or item,a,b,source,anchor,heated),
      minable = {mining_time = .1, result = item}, placeable_by = {item = item, count = 1}}
    -- Keep mounting shoes behind animated treads, including the end tile
    -- where ground cargo still draws on the native item layer.
    if a~=b and math.min(a,b)==0 then prototype.render_layer='transport-belt-endings'
    elseif source and (source.face or source.pictures) then prototype.render_layer='higher-object-under' end
    if width == 2 then
      -- A zero-slot terminal has a native wire target, but no inventory
      -- through which a surface inserter could interact with deck cargo.
      prototype.type, prototype.inventory_size, prototype.direction_count = 'container', 0, 4
      prototype.render_layer = nil
      prototype.circuit_connector = table.deepcopy(ground.circuit_connector)
      prototype.circuit_wire_max_distance = ground.circuit_wire_max_distance
    end
    data:extend{prototype}
    parts[id] = {item = item, structure = structure, heated = heated, a = a, b = b, source = source and source.name, anchor = anchor, direct = direct, role = role}
  end
  local function part(item,a,b,source,anchor,direct,role)
    variant(item,a,b,source,anchor,direct,role)
    if mods['space-age'] then variant(item,a,b,source,anchor,direct,role,true) end
  end
  data:extend{{type = 'collision-layer', name = 'oe-foot'}}
  for i = 1, catalogue.levels do
    data:extend{{type = 'collision-layer', name = 'oe-deck-' .. i},
      {type = 'collision-layer', name = 'oe-support-' .. i}}
  end
  for a = 0, catalogue.levels do
    for b = math.max(0, a-1), math.min(catalogue.levels, a+1) do
      if a > 0 then part('oe-support',a,b) end
      if a ~= b then
        part('oe-ramp',a,b)
        -- A branch must never wake as a standalone ramp before its body arrives.
        part('oe-ramp',a,b,nil,nil,nil,'branch')
      end
      for _, source in pairs(catalogue.sources) do
        if a > 0 or (b > 0 and source.kind ~= 'splitter') then part(source.item,a,b,source) end
        if a > 0 and a ~= b and source.kind == 'splitter' then part(source.item,a,b,source,nil,nil,'merge') end
        -- A missing support is not permission to treat its tile as a span
        -- interior. This distinction must survive a partial blueprint.
        if a > 0 and a == b and source.kind ~= 'splitter' then part(source.item,a,b,source,true) end
        -- Adjacent anchors have no paid interior to record the drawn edge.
        if b > 0 and source.kind == 'transport-belt' then part(source.item,a,b,source,a == b,true) end
      end
    end
  end
  catalogue.parts = parts
end

return {name = name, define = define}
