# VanaClock

A configurable frameless ImGui Vana'diel and Earth clock HUD addon for Ashita v4 (tested on HorizonXI and Retail, presumably works anywhere that Ashita v4 works).

## Features
* **Always-on Vana'diel HUD** — Displays Vana'diel time, elemental day, moon phase name + percentage, optional Vana'diel date, and Earth clocks without requiring manual timezone setup first.
* **Native `ffxi.time` integration** — Reads live game time, date, elemental weekday, and moon data directly from Ashita v4's `ffxi.time` library (with automatic fallback).
* **Earth Countdowns** — Optional live countdowns to the next elemental day, next Full Moon (or remaining duration while active), and next New Moon.
* **Effortless Drag-and-Drop** — Normal left-click drag anywhere on the widget when unlocked, automatically saved per character to `config/addons/vanaclock/<Char>_<Id>/settings.lua`. Right-click the widget for quick Lock/Unlock, Layout flip, Reset, and Settings.
* **Tabbed Configuration UI (`/vc`)** — Configure Display items, Vertical/Horizontal layout, Font Scale, Opacity, Padding, Colors, Custom Timezone Clocks, Lock/Click-through, and Hide-UI rules (Zoning, Cutscenes, Map, Chat).

## Arrange the HUD

Open `/vc` and select **Arrange**. Drag the **::** handle to a new position or use **Up** and **Down**. Changes appear on the HUD immediately and save per character. The list reads top to bottom for a vertical clock and left to right for a horizontal clock.

* Enable **Rule after** on an item to draw a line between groups. For example, place a rule after Moon to separate Vana'diel information from your Earth clocks. A horizontal HUD uses a vertical line in place of the text separator at that gap. Change the line color and opacity under **Appearance > Rules**.
* Each custom timezone clock moves independently. A combined date and time moves as one item, as do moon phase and percentage. Use **Display** to change which items appear.
* Hidden items retain their positions. Rules travel with their items and disappear while the item is hidden or last. **Reset Order and Rules** restores the original sequence and clears all rules while keeping your timezones, display choices and HUD position.

## Installation
1. Download the latest release zip from the **Releases** page and extract it directly into your Ashita directory (the folder containing `Ashita-cli.exe`), or copy the files into `<Ashita>/addons/vanaclock`.
2. Load it in-game with `/addon load vanaclock` (or add `/addon load vanaclock` to the custom section of `scripts/default.txt`).
3. Type `/vc` (or right-click the widget) to open the settings window.

## Slash Commands
* `/vc` or `/vanaclock` — Toggle the configuration window.
* `/vc lock` / `/vc unlock` — Lock or unlock drag positioning.
* `/vc hide` / `/vc show` — Hide or show the clock widget.
* `/vc pos <x> <y>` — Set exact screen coordinates.
* `/vc reset [all]` — Reset position (or reset all settings with `all`).
* `/vc add <name> <utc_offset>` — Add or update a custom timezone clock using a fixed offset in hours (e.g. `/vc add JST 9` or `/vc add Nepal 5.75`). Only the local clock follows system daylight saving changes.
* `/vc del <name>` / `/vc clear` — Remove custom timezone clocks.
* `/vc save` / `/vc reload` — Save or reload settings from disk.
