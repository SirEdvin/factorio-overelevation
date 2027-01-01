data:extend{
  {type = 'int-setting', name = 'oe-levels', setting_type = 'startup', order = 'a',
    minimum_value = 1, default_value = 3, maximum_value = 3},
  {type = 'int-setting', name = 'oe-span-limit', setting_type = 'startup', order = 'b',
    minimum_value = 1, default_value = 10, maximum_value = 64},
  {type = 'bool-setting', name = 'oe-auto-integrate-mods', setting_type = 'startup', order = 'c',
    default_value = true},
  {type = 'string-setting', name = 'oe-excluded-prototypes', setting_type = 'startup', order = 'd',
    default_value = '', allow_blank = true}
}
