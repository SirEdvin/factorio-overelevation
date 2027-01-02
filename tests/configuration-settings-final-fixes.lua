-- Each reload uses a fresh isolated mods directory and the same populated save.
local preset=require('case').preset
local auto=data.raw['bool-setting']['oe-auto-integrate-mods']
auto.hidden=true
auto.forced_value=preset~='off'
for name,n in pairs{['oe-levels']=preset=='low' and 1 or 3,['oe-span-limit']=preset=='short' and 4 or 10} do
  local setting=data.raw['int-setting'][name]
  setting.default_value=n
  setting.allowed_values={n}
end
