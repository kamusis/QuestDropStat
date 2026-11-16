local _, ns = ...
local L = ns.L

-- Addon general
L["ADDON_NAME"] = "QuestDropStat"
L["LOADED_MSG"] = "|cff33ff99[QuestDropStat]|r Loaded. Type |cffffff00/qds|r to open the drop rate window."
L["QUESTIEDB_MISSING"] = "|cffff5555[QuestDropStat]|r QuestieDB was not found. Quest mob lookup is disabled."
L["UNKNOWN_NPC"] = "NPC #%d"
L["UNKNOWN_ITEM"] = "Item #%d"
L["UNKNOWN_ZONE"] = "Other"

-- Chat completion summary
L["COMPLETE_SUMMARY_FULL"] = "|cff33ff99[QuestDropStat]|r [%s] %s (%d/%d): killed %d quest mobs, dropped %d times, drop rate %.1f%%"
L["COMPLETE_SUMMARY_PARTIAL"] = "|cff33ff99[QuestDropStat]|r [%s] %s (%d/%d): killed %d quest mobs, dropped %d times (recorded after addon start), drop rate %.1f%%"

-- Tooltip
L["TOOLTIP_DROP_LINE"] = "%s: %.1f%% (%d/%d)"
L["TOOLTIP_ACCOUNT_TAG"] = "Total"
L["TOOLTIP_CHAR_TAG"] = "Mine"

-- Minimap button
L["MINIMAP_TOOLTIP_TITLE"] = "QuestDropStat"
L["MINIMAP_TOOLTIP_HINT"] = "Left-click: Toggle window\nDrag: Move button"

-- Main UI
L["UI_TITLE"] = "QuestDropStat - Quest Item Drop Rates"
L["TAB_ACTIVE"] = "Active Quests"
L["TAB_HISTORY"] = "History"
L["BTN_REFRESH"] = "Refresh"
L["BTN_RESET_CHAR"] = "Reset Char"
L["NO_ACTIVE_QUESTS"] = "No active quests with item loot objectives."
L["NO_HISTORY_QUESTS"] = "No recorded quest history yet."
L["SELECT_QUEST_HINT"] = "Select a quest from the left list to view progress and drop rates."
L["STATUS_ACTIVE"] = "In Progress"
L["STATUS_COMPLETED"] = "Collected"
L["STATUS_TURNED_IN"] = "Turned In"
L["STATUS_INACTIVE"] = "Abandoned / Inactive"
L["PARTIAL_TRACK_NOTE"] = "Partial run (started at %d/%d)"

-- Right detail summary cards
L["THIS_RUN_FORMAT"] = "This Run: %d kills, %d drops (%.1f%%)"
L["SEC_MINE"] = "Current Character"
L["SEC_OTHERS"] = "Other Characters"
L["SEC_TOTAL"] = "Account Total"
L["PROGRESS_LABEL"] = "Progress: %d/%d"
L["SAMPLE_LABEL"] = "Rate: %s (%d/%d)"
L["NO_DATA"] = "--"
L["OTHERS_NONE"] = "No records on other characters yet."
L["OTHERS_CHAR_COUNT"] = "%d other char(s)"
L["CHAR_PROGRESS_ITEM"] = "%s (%d/%d, %.1f%%)"
L["CHAR_PROGRESS_NO_KILLS"] = "%s (%d/%d)"

-- Per-NPC table
L["COL_NPC"] = "Quest Mob"
L["COL_MINE"] = "Current Char"
L["COL_OTHERS"] = "Other Chars"
L["COL_TOTAL"] = "Total"
L["UNHUNTED_NOTE"] = "Not yet killed"
L["RESET_CONFIRM"] = "Reset all QuestDropStat records for the current character?"
L["RESET_DONE"] = "|cff33ff99[QuestDropStat]|r Current character records have been reset."
