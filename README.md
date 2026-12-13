# p_deaddrops

<img width="1920" height="1080" alt="thumbnail" src="docs/thumbnail.jpg" />

### [More Scripts can be found here!](https://pscripts-store.com/)

## Preview

VIDEO LINK

## What is this resource?

Free Dead Drops & Burner Phone system for FiveM. Players get anonymous jobs as text messages on an old-school burner phone, then pick up and leave packages, cash and goods at hidden drops around the map, with police alerts and a reputation system.
> Free and open source, no escrow and nothing locked behind a paywall. The phone is not an overlay: its screen is a live page drawn on the phone prop in the player's hand, controlled with the arrow keys like a real Nokia. And yes, it has Snake.

## Phone themes

Pick one with `Config.Phone.theme`.

| `classic` | `ice` | `amber` | `color` |
| :---: | :---: | :---: | :---: |
| <img width="200" alt="classic theme" src="docs/theme_classic.jpg" /> | <img width="200" alt="ice theme" src="docs/theme_ice.jpg" /> | <img width="200" alt="amber theme" src="docs/theme_amber.jpg" /> | <img width="200" alt="color theme" src="docs/theme_color.jpg" /> |
| green 3310 LCD | blue backlight | amber pager | early color |

## Features

- Burner Phone: custom prop with a live screen (DUI), 4 looks to pick from (green 3310 LCD, ice blue, amber pager, early color); inbox with options to delete a text or all texts from finished jobs
- Contacts: a Fixer, a Supplier, a Fence and a Broker, each with its own jobs and its own trust in you (reputation per contact, saved in MySQL). The Broker only calls once someone vouches for you
- 4 Job Types: courier (package from A to B), buy (cash at A, goods at B), sell (goods at A, cash at B), duo (several packages, for two players)
- Hidden Drops: 6 custom props with animated doors and lids: utility box, ammo can, newspaper box, wall meter cabinet, wheelie bin, ground hatch. They appear only for the player doing the job, outside against a wall
- Code Locks: some drops have a padlock; the code comes by text, three wrong codes jam the lock and set off an alarm
- Duo Jobs: every burner has a number; send the job to your partner's number. Two boxes at the start, one each, opened within 15 seconds of each other; each box's code is on the partner's phone, so you read them out to each other. Then both halves go to the drop, its code split between the two phones. You watch each other's back: police near one of you show on the other's map, only the partner sees the car tailing you and spots people waiting at the drop
- Risks: stings (the contact tipped off the police about the second stop, sometimes you get a warning), ambushes at the drop, a car tailing you after the pickup that you have to lose
- Bonus Conditions: extra pay for coming at night, on foot or with a mask
- Opening the Package: take a little for yourself, but it may hold a dye pack or a GPS tracker, and the pay is halved
- Big Score: now and then every burner gets the same text; the first one to search the drop takes it all, the police hear about it a few minutes later
- Police Side: dispatch calls through p_bridge (a witness at the drop, a burner heard during a job), tips about stings, dye packs and trackers on the map, taking a burner off a cuffed or surrendering suspect and reading it as evidence (texts and the next drop)
- Heat: busy spots get more witness calls and are left alone for a while once they are burned
- Police Alerts and Minimum: witness calls through any dispatch p_bridge supports, job types can need police on duty
- Timers: every job has a time limit, the phone counts it down
- Destroy Phone: throw the burner away when things get hot, the job and messages go with it
- Snake: the real thing, with a best score
- Secure: every step is checked on the server (job owner, distance to the drop, time spent at it, lock codes, the lookout, money and items)
- Multi-Framework: ESX, QBCore, Qbox, and every inventory, target, notify and dispatch p_bridge supports

## Requirements

- [p_bridge](https://github.com/PiotreeQ/p_bridge) (Required)
- [ox_lib](https://github.com/overextended/ox_lib/releases/) (Required)
- [oxmysql](https://github.com/overextended/oxmysql/releases/) (Required)
- ESX, QBCore, Qbox - Any of these frameworks (custom frameworks can be added in the bridge)

## Installation

*SQL installation is automatic*
1. Download the latest release and unzip the p_deaddrops folder into your resources folder
2. Ensure p_deaddrops after p_bridge, ox_lib and oxmysql
3. Go to the INSTALL folder and add the items to your inventory
4. Restart the server

Building the phone page from source (only when you change it): `cd web`, `pnpm install`, `pnpm build`.

## Configuration

Everything is in `config/main.lua`:

- `Config.Phone.theme` - the look of the screen: `classic`, `ice`, `amber`, `color`
- `Config.Contacts` - who sends jobs, which job types each one gives, who has to be unlocked
- `Config.Jobs` - pay, prices, items, time limits, distances and alert chances for each job type
- `Config.Duo` - the split of the pay, how far apart the two boxes are, how many seconds to open both, police marks
- `Config.Risks` - chances of stings, ambushes, tails and bonus conditions
- `Config.Open`, `Config.Codes`, `Config.Heat` - opening packages, padlocks, burned spots
- `Config.Police` - police jobs, minimums, the chance a burner on a job gets the police called, taking burners, tips on the map
- `Config.BigScore` - how often, how many players and police, the reward
- `Config.Drops.containers` - the 6 drop props: door positions, what lies inside, the padlock, the animation
- `Config.Spots` - where drops can be and which prop each one uses. Stand on a spot and use p_bridge's `/setup point` to get coords; `heading` is the direction the back of the prop faces (towards the wall)
- `Config.Reputation` - points for done and failed jobs, levels and their pay bonus

Items from `Config.Jobs` and `Config.BigScore` that don't exist in your inventory are skipped, so the defaults are safe to keep.

### Testing

Set `Config.Debug = true` to get:
- `/dropoffer [contact]` - an offer right away, from one contact if you name it (admin)
- `/droprisk <sting|ambush|tail|code|dye|tracker>` - put a risk on your job (admin)
- `/bigscore` - start a big score now (admin)
- `/dropspot <number>` - teleport to a drop spot to check it
- `/burnerscreen` - move the live screen on the phone prop, for when you use another phone model. It prints the line to paste into the config

## Exports and events

```lua
-- server
exports.p_deaddrops:getReputation(source) -- { level, points, done, contacts = { { id, name, level, points, next, done } } }
exports.p_deaddrops:addReputation(source, points, contact) -- contact: 'fixer', 'supplier', 'fence', 'broker' (optional)
exports.p_deaddrops:getJob(source) -- the job in progress or nil

AddEventHandler('p_deaddrops:jobDone', function(source, kind, amount) end)
AddEventHandler('p_deaddrops:jobFailed', function(source, kind) end)
AddEventHandler('p_deaddrops:bigScore', function(source, cash) end)
```

## Documentation

https://pscripts-store.com/docs

## Need Support?

[Click here for support!](https://discord.gg/piotreqscripts)
