# pfUI_unitframe_pollfix

A small external component for **pfUI on World of Warcraft 1.12**. It fixes unitframes that remain on stale target, health or power data when a client or server-side bot system updates units without sending every event pfUI normally expects.

It was created to solve unitframe update problems observed on SoloCraft, but the polling approach may also help other Vanilla-compatible setups with the same missing-event behaviour.

## Features

- Automatically discovers unitframes registered in `pfUI.uf.frames`.
- Refreshes a frame when its displayed unit changes or when health, maximum health, level, power, maximum power or power type changes.
- Uses three polling groups instead of separate settings for every individual frame.
- Raid frames are identified from pfUI's raid pools, including raid pets.
- Group frames are identified from pfUI's party structure, including party targets and party pets.
- Any registered pfUI unitframe not identified as raid or group automatically uses the Single Unit Frames settings.
- Registers as a native pfUI component without modifying pfUI's own files.

## Polling groups

### Single Unit Frames

Default polling rate: **0.10 seconds**.

This is the fallback category and normally includes frames such as player, target, target of target, pet, focus and their related single-unit frames. Any future or otherwise unknown pfUI unitframe also falls back to this category unless it is specifically identified as a group or raid frame.

### Group Unit Frames

Default polling rate: **0.20 seconds**.

Includes pfUI's normal party frames plus its party target and party pet frames.

### Raid Unit Frames

Default polling rate: **0.33 seconds**.

Includes pfUI's raid frame pool and raid pet pool. Raid-grid frames remain in this category even when pfUI temporarily uses the raid grid to display a five-person party.

## Requirements

- World of Warcraft 1.12-compatible client
- pfUI

## Installation with GitAddonsManager

Add this HTTPS Git URL to GitAddonsManager:

```text
https://github.com/Seraphic8x2244/pfUI_unitframe_pollfix.git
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

The three polling groups are independent:

### Single Unit Frames

- Enable Single Unit Frame Fix
- Single Unit Polling Rate
- Default: **0.10 seconds**

### Group Unit Frames

- Enable Group Unit Frame Fix
- Group Unit Polling Rate
- Default: **0.20 seconds**

### Raid Unit Frames

- Enable Raid Unit Frame Fix
- Raid Unit Polling Rate
- Default: **0.33 seconds**

The whole component can be disabled under:

**Components → Modules → Disable Module UnitframePollFix**

Changing the whole module state requires a UI reload. Individual settings take effect immediately.

## How it works

pfUI normally refreshes unitframes in response to events such as `PLAYER_TARGET_CHANGED`, `UNIT_HEALTH`, `UNIT_MAXHEALTH`, `UNIT_MANA`, `UNIT_RAGE` and `UNIT_ENERGY`. Some client and bot combinations update the underlying unit data without consistently delivering those events to pfUI.

This component periodically reads the unit currently assigned to each registered pfUI frame. If the unit identity changes it requests a full redraw. If health, maximum health, level, current power, maximum power or power type changes it requests a lighter base redraw. Frames are only redrawn when the observed state actually changes. Power covers mana, rage, energy and other active resource types exposed by the client.

Classification is deliberately simple: **raid first, then group, otherwise single**. This means newly added pfUI unitframes are automatically covered without adding another settings entry.

## Licence

MIT. See [LICENSE](LICENSE).
