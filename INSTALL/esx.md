# ESX (default inventory)

Run this in your database, then copy the pictures from `INSTALL/images` to your inventory's image folder.

```sql
INSERT INTO `items` (`name`, `label`, `weight`, `rare`, `can_remove`) VALUES
    ('burner_phone', 'Burner Phone', 1, 0, 1),
    ('dead_drop_package', 'Package', 1, 0, 1),
    ('seized_burner', 'Seized Burner', 1, 0, 1);
```

Optional, items for the fence and the supplier (skip them if your server has its own, see `Config.Jobs`):

```sql
INSERT INTO `items` (`name`, `label`, `weight`, `rare`, `can_remove`) VALUES
    ('goldchain', 'Gold Chain', 1, 0, 1),
    ('rolex', 'Rolex', 1, 0, 1),
    ('goldbar', 'Gold Bar', 1, 0, 1),
    ('advancedlockpick', 'Advanced Lockpick', 1, 0, 1);
```

ESX with ox_inventory: use `ox_inventory.md`.
