# 🚽 Toilet Tycoon

![Toilet Tycoon](assets/thumbnails/thumb_1_mega_complex.png)

A Roblox tycoon where you turn a shabby 50¢ loo into a royal Mega Complex. Fix stalls, hire staff, keep desperate customers from bursting, and flush your business for permanent perks.

- **Roblox place ID:** `93479654687392`
- **Max players per server:** 8 (each player gets their own plot)

## How it plays

Customers walk in, queue up getting more and more desperate (‼ and a red bar over their heads), use a stall, pay at the entrance kiosk and leave. You keep them happy by fixing problems fast — 💩 clogs, 🧽 dirt, 🧻 no paper, wet floors — and spend your cash on more stalls, better toilets, staff and decor.

### Expansions

| # | Stage | Cost | Stalls | Base pay |
|---|---|---|---|---|
| 1 | The Shed | free | 1–3 | $15 |
| 2 | Extension | $1,200 | 4–6 | $35 |
| 3 | Second Wing | $12,000 | 7–10 | $90 |
| 4 | Upstairs Floor | $200,000 | 11–15 | $250 |
| 5 | VIP Lounge | $2.5M | 16–17 | $600 |
| 6 | Mega Complex (with garden loos) | $20M | 18–20 | $1,500 |

### Features

- **Upgrade Board** with Build, Staff, Tools, Perks and Styles tabs: fix stalls, upgrade toilet tiers, open expansions, and hire cashiers and workers (Mop Kid, Janitor Jim, Paper Pete, Plumber Pam).
- **VIP customers** who only use VIP stalls, wait on the sofa and pay 5×.
- **Random events:** Rush Hour, Pipe Burst, Health Inspector and Halftime Rush.
- **Golden Customer:** a street event that walks past every plot and picks the best-rated toilet in the server for a big reward.
- **Flushing (rebirth):** reset your run for Plunger Points and spend them on 11 permanent perks (Head Start, Big Tipper, Lucky Flush, VIP Magnet…). Every flush from 1 to 5 unlocks new perks, and big flush counts give titles on your plot sign.
- **Renovation styles:** Shabby, Modern Mall, Stadium and Royal, each with its own fame bonus and props.
- **Loo Mart decor shop** and a build mode to place decor around your plot.
- **Visiting:** walk over to other players' toilets, use a stall (the owner gets paid) and leave a like.
- **Daily rewards** (7-day streak), **14 badges** and a **first-time tutorial**.
- **Owner-only admin panel** (🛡 button or F2): player list, give cash/fame/points, teleport, kick/ban, server events, announcements, fly and noclip.
- Server-authoritative economy with rate-limited remotes, DataStore saving with `UpdateAsync`, and purchase receipts so Robux items are never lost or doubled.

## Robux store

**Game passes** (live):

| Pass | Price | ID |
|---|---|---|
| 2× Cash | 299 | 2108572919 |
| VIP Pass | 249 | 2107469145 |
| Auto-Collect Tills | 199 | 2104128251 |
| Extra Worker Slot | 149 | 2108891486 |
| Golden Plunger | 149 | 2107445746 |
| Premium Toilet Pack | 129 | 2105862141 |
| Super Sneakers | 99 | 2109820544 |
| Bigger Build | 99 | 2108980834 |
| Neon Decor Pack | 79 | 2104362230 |
| Spooky Decor Pack | 79 | 2108381630 |
| Beach Decor Pack | 79 | 2109466658 |

**Developer products** (IDs still to be added in `Store.luau`): Bag / Box / Truck of Cash, 2× Cash for 30 min, Instant Rush Hour, Clean Everything, Call the Golden Customer, and Buy the Dev a Toilet Roll.

Prices shown in game are fetched live from Roblox, so Managed Pricing (regional prices) works automatically.

## Code layout

```
src/
├── ReplicatedStorage/
│   ├── Config.luau          every tunable number: stages, tiers, staff, events, perks, flush rules
│   ├── Catalog.luau         toilet/door/wall/floor designs, decor items and renovation styles
│   ├── Store.luau           game pass + developer product IDs
│   └── Rewards.luau         daily rewards, badges and tutorial steps
├── ServerScriptService/
│   ├── Main.server.luau     players, saving, economy, store/receipts, Golden Customer, visiting
│   ├── Admin.server.luau    owner-only admin commands
│   └── Modules/
│       ├── Plot.luau        one player's toilet: customers, stalls, staff, events, flushing
│       ├── CustomerLooks.luau  randomised customer and worker outfits
│       └── Shared.luau      shared state between Main and Admin
├── ServerStorage/
│   └── AdminPanel/AdminClient.client.luau   admin UI (only given to admins)
└── StarterPlayer/StarterPlayerScripts/
    ├── ClientMain.client.luau     HUD, Upgrade Board, flush screen, effects
    ├── ClientShop.client.luau     Loo Mart design + decor shop
    ├── ClientBuild.client.luau    decor build mode
    ├── ClientVisit.client.luau    visiting other plots
    ├── ClientStore.client.luau    Robux store and 2× timer
    └── ClientRewards.client.luau  daily calendar and tutorial arrow
assets/      game icons, thumbnails, and pass/product pictures
```

The scripts are only half of the game: the maps, building templates (`ServerStorage.Templates`), decor models (`ReplicatedStorage.Items`) and style props live in the Roblox place itself.

## Syncing with Studio (optional)

`default.project.json` is a [Rojo](https://rojo.space) project that maps each file to its script in the place. Every service is marked `$ignoreUnknownInstances`, so syncing only updates these scripts and never touches the models and maps.

```bash
rojo serve
```

Then connect from the Rojo plugin in Studio with the Toilet Tycoon place open.

## Notes for testing in Studio

- Studio uses a separate DataStore (`ToiletData_studio`); live servers use `ToiletData_v1`.
- Turn on **Enable Studio Access to API Services** in Game Settings so saving works in Studio.
- Store items with `id = 0` can be test-bought for free in Studio.
- As the creator you automatically own every game pass, so they always show as "Owned" for you.
