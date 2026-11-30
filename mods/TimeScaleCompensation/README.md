# TimeScaleCompensation

A Project Zomboid Build 42 mod for servers that run a short day/night cycle but
do not want hunger, thirst, fatigue and fire fuel to accelerate with the clock.

## Why

Vanilla survival stats are advanced per game minute. `IsoGameCharacter.updateStats_Awake`
multiplies the hunger/thirst/fatigue increase by:

```
hungerIncrease * SandboxOptions.getStatsDecreaseMultiplier()
               * getAppetiteMultiplier()
               * GameTime.getMultiplier()
               * GameTime.getDeltaMinutesPerDay()
               * getHungerMultiplier()
```

`getDeltaMinutesPerDay()` is `30 / minutesPerDay`: a 30-minute day is six times
faster than a 3-hour day for these stats. `StatsDecrease=5` only goes down to
the vanilla "Very Slow" multiplier (around 0.65), so it cannot cancel a 6x
day-length change.

Campfires are server-side Lua: `SCampfireSystem:lowerFuelAmount()` is called by
`Events.EveryOneMinute` and subtracts 1 fuel per game minute. A short day also
burns campfire fuel six times faster in real time.

## What this mod does

The reference day is configurable and defaults to **180 minutes (3 real hours)**,
the day length that represents one human 24-hour day. The mod computes:

```
factor = actualDayMinutes / (referenceDayMinutes * GameTime.getMultiplier())
factor = min(1.0, factor * globalScale)
```

A 30-minute day with a 180-minute reference gives `30 / 180 = 1/6`: hunger,
thirst, fatigue and fire fuel run at one sixth of vanilla real-time speed, i.e.
as if a day were 3 real hours. A 3-hour day gives `1.0` (vanilla).

- **Client** (`media/lua/client/TimeScaleStats.lua`): keeps only `factor` of
  each positive hunger/thirst/fatigue change. Negative changes from eating,
  drinking or sleeping are left untouched. The client does not store the
  reference/scale values: it asks the server for them and applies whatever the
  server sends. This is a client-side layer because the vanilla stats are
  simulated on the client in multiplayer.
- **Server** (`media/lua/server/TimeScaleFire.lua`): owns the parameters, sends
  them to each requesting client (`requestParams` / `setParams`), replaces
  `SCampfireSystem:lowerFuelAmount()` with a fractional drain of `factor` per
  game minute, and scales the server-authoritative protein decrease by the same
  factor. Campfire, BBQ and fireplace fuel and protein therefore follow the
  reference-day ratio. Changing server parameters does not require recopying the
  client mod.

## Sandbox options

These are server-owned. The client receives them at runtime; it has no local
copy to edit. Changing them only requires a server restart (or a future live
command), not a new client zip.

- `ReferenceDayMinutes` (default 180) - the day length that represents one
  human 24-hour day. 180 = 3 real hours.
- `GlobalScalePercent` (default 100) - fine-tuning on top of the automatic
  ratio. 100 = use the ratio; 50 = half as fast; 0 = no stat increase / no fuel
  drain. The final factor is capped at 100% (vanilla).
- `DebugLog` (default false) - writes a status line to `console.txt` every 60
  real seconds; useful for testing only.

## Install

The mod uses the B42 folder layout (`common/mod.info`). Copy the
`TimeScaleCompensation` folder into:

```
%USERPROFILE%\Zomboid\mods\TimeScaleCompensation\common\mod.info
```

For a dedicated server, the same folder goes into the server's
`Zomboid/mods/TimeScaleCompensation` (inside the container this is
`/steam/Zomboid/mods`; the `-cachedir` `mods` folder also works). Add
`TimeScaleCompensation` to `Mods=` and do not add it to `WorkshopItems=`
unless it is published to the Workshop.

All clients must install the client part; the server cannot change client-side
stat simulation by itself.

## Test plan

Test server: `/DATA/AppData/ProjectZomboid_test` (separate compose project,
ports 16264/16265, RCON 27016). Production `/DATA/AppData/ProjectZomboid` is
not touched.

1. `DayLength=2` (30 minutes), `StatsDecrease=5`, `Nutrition=true`,
   `ReferenceDayMinutes=180`, `GlobalScalePercent=100`.
2. Client joins, stands still for 10 real minutes, records hunger/thirst/fatigue
   and protein.
3. The expected factor at 30 minutes / 180 minutes is `1/6 = 0.1667`: the stats
   should advance about six times slower than vanilla for the same real time.
4. Protein is server-side: the server log prints
   `[TimeScaleCompensation] protein user=... value=...` every 60 real seconds.
   The negative protein delta should be about one sixth of vanilla.
5. Campfire test is optional; the automatic test campfire helper has been
   removed. If a campfire is lit manually, the server log prints
   `[TimeScaleCompensation] fire factor=0.1667 ...` and fuel should drain at one
   sixth of vanilla.

## Limitations

- Hunger/thirst/fatigue compensation needs the client mod. A server-only mod
  cannot change the client-side stat calculation.
- Protein is server-authoritative in multiplayer and is handled on the server.
  Calories, carbohydrates and lipids are not compensated yet; ask before
  extending the nutrition coverage.
- The server side covers `SCampfireSystem` (campfire/BBQ/fireplace) and protein.
  Generators, food spoilage, crops and animals are not covered yet.
- The client delta-scaling is a Lua post-adjustment; it is intentionally simple
  and should be tested with the server's mod list before production rollout.
