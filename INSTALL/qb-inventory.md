# qb-inventory, ps-inventory, lj-inventory

Add to `qb-core/shared/items.lua` and copy the pictures from `INSTALL/images` to your inventory's `html/images`.

```lua
burner_phone = { name = 'burner_phone', label = 'Burner Phone', weight = 150, type = 'item', image = 'burner_phone.png', unique = true, useable = true, shouldClose = true, description = 'Cheap phone, no name on it.' },
dead_drop_package = { name = 'dead_drop_package', label = 'Package', weight = 1000, type = 'item', image = 'dead_drop_package.png', unique = false, useable = true, shouldClose = true, description = 'Taped up tight. Better not to ask.' },
seized_burner = { name = 'seized_burner', label = 'Seized Burner', weight = 200, type = 'item', image = 'seized_burner.png', unique = true, useable = true, shouldClose = true, description = 'Evidence. Use it to read the phone.' },
```

Optional, items for the fence and the supplier (skip them if your server has its own, see `Config.Jobs`):

```lua
goldchain = { name = 'goldchain', label = 'Gold Chain', weight = 60, type = 'item', image = 'goldchain.png', unique = false, useable = false, shouldClose = true, description = 'Heavy, shiny, probably not yours.' },
rolex = { name = 'rolex', label = 'Rolex', weight = 150, type = 'item', image = 'rolex.png', unique = false, useable = false, shouldClose = true, description = 'Two-tone, green dial. The papers are missing.' },
goldbar = { name = 'goldbar', label = 'Gold Bar', weight = 1000, type = 'item', image = 'goldbar.png', unique = false, useable = false, shouldClose = true, description = 'Cast gold. Worth a lot, hard to explain.' },
advancedlockpick = { name = 'advancedlockpick', label = 'Advanced Lockpick', weight = 200, type = 'item', image = 'advancedlockpick.png', unique = false, useable = true, shouldClose = true, description = 'A proper set: picks, rake and a tension wrench.' },
```

Qbox (`qbx_core`) with ox_inventory: use `ox_inventory.md`.
