if GetLocale() ~= "zhTW" then
  return
end

local _, ns = ...
local L = ns.L

-- Addon general
L["ADDON_NAME"] = "QuestDropStat"
L["LOADED_MSG"] = "|cff33ff99[QuestDropStat]|r 已載入，輸入 |cffffff00/qds|r 開啟掉落率統計介面。"
L["QUESTIEDB_MISSING"] = "|cffff5555[QuestDropStat]|r 未偵測到 QuestieDB，無法自動關聯任務怪。"
L["UNKNOWN_NPC"] = "未知怪物 #%d"
L["UNKNOWN_ITEM"] = "未知物品 #%d"
L["UNKNOWN_ZONE"] = "其他區域"

-- Chat completion summary
L["COMPLETE_SUMMARY_FULL"] = "|cff33ff99[QuestDropStat]|r 《%s》%s (%d/%d)：共擊殺 %d 隻任務怪，掉落 %d 次，實測掉落率 %.1f%%"
L["COMPLETE_SUMMARY_PARTIAL"] = "|cff33ff99[QuestDropStat]|r 《%s》%s (%d/%d)：共擊殺 %d 隻任務怪，掉落 %d 次（插件開啟後紀錄），實測掉落率 %.1f%%"
L["HUD_PROGRESS_FULL"] = "|cff33ff99《%s》|r%s (%d/%d)：共擊殺 %d 隻任務怪，掉落 %d 次，實測掉落率 %.1f%%"
L["HUD_PROGRESS_PARTIAL"] = "|cff33ff99《%s》|r%s (%d/%d)：共擊殺 %d 隻任務怪，掉落 %d 次（插件開啟後紀錄），實測掉落率 %.1f%%"
L["HUD_PREVIEW"] = "|cff33ff99[QuestDropStat]|r 螢幕進度提示（左鍵拖曳調整，Shift+右鍵小地圖或 /qds lock 鎖定）"
L["HUD_ENABLED_MSG"] = "|cff33ff99[QuestDropStat]|r 螢幕進度提示：已開啟"
L["HUD_DISABLED_MSG"] = "|cff33ff99[QuestDropStat]|r 螢幕進度提示：已關閉"
L["HUD_LOCKED_MSG"] = "|cff33ff99[QuestDropStat]|r 螢幕提示位置：已鎖定（脫離戰鬥 5 秒後自動隱藏）"
L["HUD_UNLOCKED_MSG"] = "|cff33ff99[QuestDropStat]|r 螢幕提示位置：已解鎖（常駐顯示，可拖曳位置）"
L["STATE_ON"] = "開啟"
L["STATE_OFF"] = "關閉"
L["STATE_LOCKED"] = "已鎖定"
L["STATE_UNLOCKED"] = "已解鎖"

-- Tooltip
L["TOOLTIP_DROP_LINE"] = "%s: %.1f%% (%d/%d)"
L["TOOLTIP_ACCOUNT_TAG"] = "總計"
L["TOOLTIP_CHAR_TAG"] = "本角色"

-- Minimap button
L["MINIMAP_TOOLTIP_TITLE"] = "QuestDropStat 任務掉落率統計"
L["MINIMAP_TOOLTIP_HINT"] = "左鍵點擊：開啟/關閉統計介面\n右鍵點擊：螢幕提示（%s）\nShift+右鍵：鎖定/解鎖位置（%s）\n拖曳：調整按鈕位置"

-- Main UI
L["UI_TITLE"] = "QuestDropStat - 任務物品掉落率統計"
L["TAB_ACTIVE"] = "目前任務"
L["TAB_HISTORY"] = "歷史紀錄"
L["BTN_RESET_CHAR"] = "清空本角色"
L["NO_ACTIVE_QUESTS"] = "目前沒有需要拾取物品的任務。"
L["NO_HISTORY_QUESTS"] = "暫無任務歷史統計紀錄。"
L["SELECT_QUEST_HINT"] = "請在左側任務樹中選擇一個任務，檢視進度與掉落率統計。"
L["STATUS_ACTIVE"] = "進行中"
L["STATUS_COMPLETED"] = "已集齊"
L["STATUS_TURNED_IN"] = "已回報"
L["STATUS_INACTIVE"] = "未完成/已放棄"
L["PARTIAL_TRACK_NOTE"] = "中途開始統計（起始 %d/%d）"

-- Right detail summary cards
L["THIS_RUN_FORMAT"] = "本次追蹤：擊殺 %d 隻，掉落 %d 次（%.1f%%）"
L["SEC_MINE"] = "本角色"
L["SEC_OTHERS"] = "其他角色"
L["SEC_TOTAL"] = "總計"
L["PROGRESS_LABEL"] = "進度: %d/%d"
L["SAMPLE_LABEL"] = "掉落率: %s (%d/%d)"
L["NO_DATA"] = "--"
L["OTHERS_NONE"] = "暫無其他角色資料"
L["OTHERS_CHAR_COUNT"] = "共 %d 個其他角色"
L["CHAR_PROGRESS_ITEM"] = "%s (%d/%d, %.1f%%)"
L["CHAR_PROGRESS_NO_KILLS"] = "%s (%d/%d)"

-- Per-NPC table
L["COL_NPC"] = "任務怪名稱"
L["COL_MINE"] = "本角色"
L["COL_OTHERS"] = "其他角色"
L["COL_TOTAL"] = "總計"
L["UNHUNTED_NOTE"] = "尚未擊殺"

-- Character completion records table
L["SEC_CHAR_RECORDS"] = "各角色任務完成紀錄"
L["TOTAL_DROP_RATE"] = "總計掉落率: %s (%d/%d)"
L["COL_CHAR_NAME"] = "角色名"
L["COL_RACE"] = "種族"
L["COL_CLASS"] = "職業"
L["COL_COMPLETE_LEVEL"] = "等級"
L["COL_PROGRESS"] = "進度"
L["COL_DROP_RATE"] = "掉落率"
L["COL_STATUS"] = "完成狀況"
L["STATUS_INACTIVE_SHORT"] = "已放棄"
L["STATUS_ACTIVE_PROGRESS"] = "進行中 (%d/%d)"
L["STATUS_INACTIVE_PROGRESS"] = "已放棄 (%d/%d)"

L["RESET_CONFIRM"] = "確定要清空目前角色在 QuestDropStat 中的所有統計資料嗎？"
L["RESET_DONE"] = "|cff33ff99[QuestDropStat]|r 已清空目前角色的統計資料。"
