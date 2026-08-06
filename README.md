# pfUI_unitframe_pollfix

A small external component for **pfUI on World of Warcraft 1.12**. It fixes unitframes that remain on stale target or health data when a client or server-side bot system updates units without sending every event pfUI normally expects.

It was created to solve target, party and raid frame update problems observed on SoloCraft, but the polling approach may also help other Vanilla-compatible setups with the same missing-event behaviour.

## Features

- Refreshes the pfUI target frame when the client's actual target changes.
- Refreshes pfUI party health when health, maximum health or level changes.
- Refreshes pfUI raid health while following pfUI's live raid-frame assignments.
- Independent enable switches for target, party and raid polling.
- Independent polling rates for target, party and raid frames.
- Registers as a native pfUI component without modifying pfUI's own files.

## Requirements

- World of Warcraft 1.12-compatible client
- pfUI

## Installation with GitAddonsManager

Add the HTTPS Git URL for this repository to GitAddonsManager, for example:

```text
https://github.com/YOUR-GITHUB-USERNAME/pfUI_unitframe_pollfix.git
```

Use the repository's default branch, normally `main`.

The addon files are stored at the repository root so GitAddonsManager can clone the repository directly as the correctly named addon folder.

## Manual installation

1. Close World of Warcraft.
2. Place the `pfUI_unitframe_pollfix` folder in:
   `World of Warcraft\Interface\AddOns\`
3. Start the game and enable `pfUI_unitframe_pollfix` at the addon screen.

The final path should be:

```text
World of Warcraft\Interface\AddOns\pfUI_unitframe_pollfix\pfUI_unitframe_pollfix.toc
```

## Settings

Open `/pfui`, then go to:

**Components → Unitframe Poll Fix**

The following controls are independent:

### Target frame

- Enable Target Frame Fix
- Target Polling Rate

### Party frames

- Enable Party Frame Fix
- Party Polling Rate

### Raid frames

- Enable Raid Frame Fix
- Raid Polling Rate

The default polling rate is **0.20 seconds**. For large raids, **0.33 or 0.50 seconds** may reduce polling work while still updating smoothly.

The whole component can be disabled under:

**Components → Modules → Disable Module UnitframePollFix**

Changing the whole module state requires a UI reload. Individual settings take effect immediately.

## How it works

pfUI normally refreshes unitframes in response to events such as `PLAYER_TARGET_CHANGED`, `UNIT_HEALTH` and `UNIT_MAXHEALTH`. Some client and bot combinations update the underlying unit data without consistently delivering those events to pfUI.

This component checks the relevant unit state at a configurable interval. It only asks pfUI to redraw a frame when the observed target, health, maximum health, level or raid-frame assignment has actually changed.

## Licence

MIT. See [LICENSE](LICENSE).
