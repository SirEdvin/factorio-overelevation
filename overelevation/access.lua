-- Read the building force at the point of use; there is no unlock cache to
-- refresh for new forces, force merges, configuration changes or cold loads.
return function(force, a, b, heated)
  local high = math.max(a, b)
  if math.min(a,b) < 0 or high > settings.startup['oe-levels'].value then return {'oe.disabled'} end
  for i = 1, high do
    local tech = force.technologies['oe-elevation-' .. i]
    if not tech or not tech.researched then return {'oe.locked', i} end
  end
  if heated then
    local tech = force.technologies['oe-heated-platforms']
    if not tech or not tech.researched then return {'oe.heat-locked'} end
  end
end
