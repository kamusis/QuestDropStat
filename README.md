# QuestDropStat

A lightweight World of Warcraft Classic Era / Forever addon that tracks personal and account-wide quest item drop rates per quest mob, with an interactive quest browser, character completion history, unit tooltips, and a draggable on-screen progress HUD.

## Features

- **Automatic Quest & Mob Mapping via `QuestieDB`**
  - Automatically detects quests in your quest log that require looting items from mobs (`QuestDB.objectives`, `QuestDB.requiredSourceItems`, and quest-log item fallback).
  - Excludes pure world-object pickup quests (items with empty `ItemDB.npcDrops` and non-empty `ItemDB.objectDrops`) while preserving custom/unindexed mob-drop quests.
  - Requires **only `QuestieDB`** (`Questie` and `QuestieTrace` are not required).
- **Accurate Personal Kill & Loot Tracking**
  - **Forever (`16001`) Compatible**: Tracks engaged kills safely via unit state events (`UnitThreatSituation`, `UnitIsTapDenied`, `UnitIsDead`, etc.) without registering protected `COMBAT_LOG_EVENT_UNFILTERED`, while still supporting CLEU on Classic Era (`11509`).
  - **Personal Loot Only**: Multi-layer capture (`LOOT_READY`, `LOOT_OPENED`, slot-name matching, source GUID fallbacks, and deduplicated `LOOT_ITEM_SELF` `CHAT_MSG_LOOT` fallback). Party members' loots and untouched remote kills are excluded.
  - **Clean Denominators**: Automatically stops counting kills once an item objective reaches full count, and handles `QUEST_REMOVED` + `IsQuestFlaggedCompleted` turn-in transitions cleanly.
  - **Mid-Quest Safe**: Tracks `startCount` when installed or enabled mid-quest so drop rates are always calculated accurately from tracked drops over tracked kills (`drops / kills`).
- **Master-Detail Browser (`/qds`)**
  - **Left Pane**: Collapsible zone-grouped quest tree with **Active Quests** and **History** tabs.
  - **Right Pane**:
    - Per-item run summary (`kills`, `drops`, drop rate, and partial-run start note if applicable).
    - Per-mob drop rate breakdown (`Quest Mob | Current Char | Total`), including known `QuestieDB` droppers not yet killed.
    - Account-wide **Character Completion Records** table (`Character | Race | Class | Level | Progress | Drop Rate | Status`) with class colors and overall account total drop rate.
- **Draggable On-Screen Progress Text**
  - Displays live progress matching the completion summary format while targeting, fighting, or looting an active quest mob, lingering for 5 seconds after combat/loot/completion.
  - **Click-through when locked** so it never blocks mouse clicks in combat.
- **Unit Tooltips & Chat Summary**
  - Appends observed drop rates (account total and current character) to quest mob tooltips.
  - Prints a summary line in chat when a quest item objective is completed.
- **Built-in Localization (`i18n`)**
  - `enUS` (default fallback), `zhCN`, and `zhTW`.

## Requirements

- World of Warcraft Client: Classic Forever / Camelot (`16001`) or Classic Era (`11509`)
- Required Dependency: **QuestieDB**

## Installation

1. Copy or clone the `QuestDropStat` folder into your WoW `Interface\AddOns\` directory:
   ```text
   <WoW>\Interface\AddOns\QuestDropStat\
   ```
2. Ensure `QuestieDB` is installed and enabled in your AddOns list.
3. Restart the game client (or log in to your character).

## Usage & Controls

### Minimap Button
- **Left-click**: Open / close the main QuestDropStat window.
- **Right-click**: Toggle the on-screen progress text ON / OFF.
- **Shift + Right-click**: Lock / unlock the on-screen text position (when unlocked, the text stays visible with a subtle drag area so you can drag it freely; when locked, it is click-through and auto-hides 5s after combat/loot).
- **Drag (Left-button)**: Reposition the minimap button.

### Slash Commands
- `/qds` or `/questdropstat` — Toggle the main window.
- `/qds lock` — Lock / unlock the on-screen progress text position.
- `/qds scan` — Manually rescan the current quest log.
- `/qds level <questID> <level>` — Manually set the recorded completion level for a quest on the current character.
- `/qds adddrop <questID> <itemID> [delta] [npcID]` — Manually adjust recorded drop counts (defaults `delta` to `1` and targets the highest-kill NPC if `npcID` is omitted).

## File Structure

```text
QuestDropStat/
├── QuestDropStat.toc
├── Locales/
│   ├── Locale.lua
│   ├── enUS.lua
│   ├── zhCN.lua
│   └── zhTW.lua
├── Core/
│   ├── Compat.lua
│   ├── Tracker.lua
│   ├── Tooltip.lua
│   └── Init.lua
└── UI/
    └── MainFrame.lua
```

## SavedVariables

Data is stored account-wide in `QuestDropStatDB` (`WTF\Account\<ACCOUNT>\SavedVariables\QuestDropStat.lua`), partitioned per character (`Name-Realm`) with separate per-`(itemID, npcID)` drop buckets and per-quest completion records.
