# ButterFingers (Ashita v4)

A customizable Job Ability, Engagement, and Item animation-lock utility for **Ashita v4**, built for local/offline LandSandBoat servers (such as **XI: Forever Offline**).

## Features
* **Configurable Animation Lock Delay:** Holds movement lock briefly so initial ability animations trigger naturally, then releases cleanly after your chosen delay (default: `0.50s`).
* **Model Blink Interrupt:** Refreshes character appearance (`0x00D`) on unlock to help reset lingering upper-body poses without drawing/sheathing weapons.
* **Move While Using Items:** Allows activating consumable items (Potions, Echo Drops, Remedies, etc.) while running without interrupting use.
* **Vanilla Spell Casting:** Leaves spell cast-bar movement rules untouched for balanced gameplay.

## Installation
1. Download `ButterFingers.lua`.
2. Place it inside your Ashita v4 addons directory:
   `Ashita/addons/ButterFingers/ButterFingers.lua`
3. Load the add-on in-game:
   `/addon load butterfingers`
4. *(Optional)* Add `/addon load butterfingers` to your `scripts/default.txt` startup script so it loads automatically.

## Commands
* `/bf <seconds>` or `/butterfingers <seconds>` — Sets the animation lock delay on the fly (e.g., `/bf 0.50`, `/bf 0.25`).
* `/bf` — Displays the currently active delay.

## Disclaimer & Credits
* **Offline / Local Server Use:** Intended for local single-player or private sandbox servers (such as LandSandBoat / XI: Forever Offline). Always follow the rules of any server you play on.
* **Credits:** Memory signatures and lock offsets (`0xFC` / `ENDELAY`) adapted from `ButterFeet` and `ja0wait`.
