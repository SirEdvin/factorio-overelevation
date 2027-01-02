local sources = require('catalogue')()
local levels = settings.startup['oe-levels'].value
local catalogue = {sources = {}, items = {}, entities = {}, levels = levels,
  span = settings.startup['oe-span-limit'].value}

-- Keep private simulation entities out of mining, pipette and blueprints.
-- The separate paid world component is the only owner of the refund.
local function internal(p, name)
  local copy = table.deepcopy(p)
  copy.name, copy.localised_name = name, p.localised_name or {'entity-name.' .. p.name}
  copy.hidden, copy.hidden_in_factoriopedia = true, true
  copy.selectable_in_game = false
  copy.minable, copy.placeable_by, copy.next_upgrade, copy.fast_replaceable_group = nil, nil, nil, nil
  copy.related_underground_belt = nil
  copy.flags = copy.flags or {}
  local existing = {}
  for _, value in pairs(copy.flags) do existing[value] = true end
  for _, flag in ipairs{'not-blueprintable', 'not-deconstructable', 'not-on-map'} do
    if not existing[flag] then table.insert(copy.flags, flag) end
  end
  return copy
end

local function generate(entry)
  local source = data.raw[entry.kind][entry.name]
  local variants = {}
  local function add(p)
    variants[#variants+1] = p
    return p.name
  end
  if entry.kind == 'pipe' then
    entry.carriers = {}
    entry.outlets = {}
    for level = 1, levels do
      local layer = 'oe-fluid-' .. level
      local p = internal(source, layer .. '-' .. entry.name)
      -- The paid hardware, not this co-located fluid box, owns the picture.
      p.pictures, p.draw_window = nil, false
      p.collision_mask = {layers = {[layer] = true}}
      -- Cardinal port IDs are stable across save/load and provider reordering.
      -- No normal ports: a same-height neighbour is not necessarily a paid edge.
      for i, port in ipairs(p.fluid_box.pipe_connections) do
        p.fluid_box.pipe_connections[i] = {connection_type = 'linked', linked_connection_id = 1 + port.direction / 4}
      end
      entry.carriers[level] = add(p)
      if level == 1 then
        for i, port in ipairs(source.fluid_box.pipe_connections) do
          local id = 1 + port.direction / 4
          local outlet = table.deepcopy(p)
          outlet.name = 'oe-outlet-' .. id .. '-' .. entry.name
          outlet.fluid_box.pipe_connections[i] = table.deepcopy(port)
          entry.outlets[id] = add(outlet)
        end
      end
    end
  else
    -- Deck surfaces supply the height. Do not duplicate these per level.
    local carrier = internal(source, 'oe-carrier-' .. entry.name)
    entry.carrier = add(carrier)
    if entry.kind == 'transport-belt' then
      local mouth = internal(data.raw['linked-belt']['linked-belt'], 'oe-mouth-' .. entry.name)
      mouth.structure = nil
      for _, field in ipairs{'speed', 'animation_speed_coefficient', 'belt_animation_set', 'max_health',
        'resistances', 'heating_energy', 'surface_conditions', 'localised_name'} do
        mouth[field] = table.deepcopy(source[field])
      end
      mouth.allow_side_loading = false
      entry.mouth = add(mouth)
      -- A closed end must accept items without feeding a neighbour. Only
      -- the private simulation pair can fast-replace each other.
      local stop = table.deepcopy(mouth)
      stop.name, stop.allow_side_loading = 'oe-stop-' .. entry.name, true
      -- A stop is a whole tile. Only a paired mouth shares its cost.
      if source.heating_energy then
        local amount,unit = tostring(source.heating_energy):match('^%s*([%d%.eE%+%-]+)%s*(.-)%s*$')
        mouth.heating_energy = (tonumber(amount)/2) .. unit
      end
      carrier.fast_replaceable_group = 'oe-terminal-' .. entry.name
      stop.fast_replaceable_group = carrier.fast_replaceable_group
      entry.stop = add(stop)
    end
  end
  for _, p in ipairs(variants) do
    for class in pairs(defines.prototypes.entity) do
      if data.raw[class] and data.raw[class][p.name] then
        log('[Overelevation] Skipping ' .. entry.name .. ': occupied ID ' .. p.name)
        return
      end
    end
  end
  data:extend(variants)
  if entry.kind == 'pipe' then require('pipe-art')(entry)
  else require('belt-art')(entry) end
  for _, p in ipairs(variants) do catalogue.entities[p.name] = entry.name end
  catalogue.items[entry.item] = entry.name
  catalogue.sources[entry.name] = entry
end

for level = 1, levels do data:extend{{type = 'collision-layer', name = 'oe-fluid-' .. level}} end
for _, entry in ipairs(sources) do generate(entry) end
require('parts').define(catalogue)
data:extend{{type = 'mod-data', name = 'oe-catalogue', data = catalogue}}
