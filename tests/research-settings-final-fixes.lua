local preset = require('case').preset
if preset ~= 'default' then
  data.raw['int-setting']['oe-levels'].default_value = ({one = 1, two = 2})[preset]
end
