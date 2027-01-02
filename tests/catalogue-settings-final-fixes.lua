local preset = require('case').preset
if preset == 'default' then return end
local auto = data.raw['bool-setting']['oe-auto-integrate-mods']
auto.hidden = true
auto.forced_value = preset == 'on' or preset == 'excluded'
if preset == 'excluded' or preset == 'combined' then
  local list = data.raw['string-setting']['oe-excluded-prototypes']
  list.default_value = '  fixture-pipe , ,missing-pipe,fixture-pipe, fast-splitter ,private-pipe '
end
