-- Snapshot after the edition's recipe changes, before Overelevation discovery.
oe_test_recipes = table.deepcopy(data.raw.recipe)
assert(not data.raw['mod-data'] or not data.raw['mod-data']['oe-catalogue'])
