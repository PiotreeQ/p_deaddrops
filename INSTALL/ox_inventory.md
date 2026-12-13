# ox_inventory

Add to `ox_inventory/data/items.lua` and copy the pictures from `INSTALL/images` to `ox_inventory/web/images`.

```lua
['burner_phone'] = {
    label = 'Burner Phone',
    weight = 150,
    stack = false,
    close = true,
    description = 'Cheap phone, no name on it.',
},

['dead_drop_package'] = {
    label = 'Package',
    weight = 1000,
    stack = true,
    close = true,
    description = 'Taped up tight. Better not to ask.',
},

['seized_burner'] = {
    label = 'Seized Burner',
    weight = 200,
    stack = false,
    close = true,
    description = 'Evidence. Use it to read the phone.',
},
```

## Optional: items for the fence and the supplier

Skip this if your server already has its own gold, watches and lockpicks: the config takes the
first item name from each list that exists (`Config.Jobs`), so you can also just point it at yours.

```lua
['goldchain'] = {
    label = 'Gold Chain',
    weight = 60,
    stack = true,
    close = true,
    description = 'Heavy, shiny, probably not yours.',
},

['rolex'] = {
    label = 'Rolex',
    weight = 150,
    stack = true,
    close = true,
    description = 'Two-tone, green dial. The papers are missing.',
},

['goldbar'] = {
    label = 'Gold Bar',
    weight = 1000,
    stack = true,
    close = true,
    description = 'Cast gold. Worth a lot, hard to explain.',
},

['advancedlockpick'] = {
    label = 'Advanced Lockpick',
    weight = 200,
    stack = true,
    close = true,
    description = 'A proper set: picks, rake and a tension wrench.',
},
```
