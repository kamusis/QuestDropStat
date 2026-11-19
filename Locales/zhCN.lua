if GetLocale() ~= "zhCN" then
  return
end

local _, ns = ...
local L = ns.L

-- Addon general
L["ADDON_NAME"] = "QuestDropStat"
L["LOADED_MSG"] = "|cff33ff99[QuestDropStat]|r 已加载，输入 |cffffff00/qds|r 打开掉率统计界面。"
L["QUESTIEDB_MISSING"] = "|cffff5555[QuestDropStat]|r 未检测到 QuestieDB，无法自动关联任务怪。"
L["UNKNOWN_NPC"] = "未知怪物 #%d"
L["UNKNOWN_ITEM"] = "未知物品 #%d"
L["UNKNOWN_ZONE"] = "其他区域"

-- Chat completion summary
L["COMPLETE_SUMMARY_FULL"] = "|cff33ff99[QuestDropStat]|r 《%s》%s (%d/%d)：共击杀 %d 只任务怪，掉落 %d 次，实测掉率 %.1f%%"
L["COMPLETE_SUMMARY_PARTIAL"] = "|cff33ff99[QuestDropStat]|r 《%s》%s (%d/%d)：共击杀 %d 只任务怪，掉落 %d 次（插件开启后记录），实测掉率 %.1f%%"
L["HUD_PROGRESS_FULL"] = "|cff33ff99《%s》|r%s (%d/%d)：共击杀 %d 只任务怪，掉落 %d 次，实测掉率 %.1f%%"
L["HUD_PROGRESS_PARTIAL"] = "|cff33ff99《%s》|r%s (%d/%d)：共击杀 %d 只任务怪，掉落 %d 次（插件开启后记录），实测掉率 %.1f%%"
L["HUD_PREVIEW"] = "|cff33ff99[QuestDropStat]|r 屏幕进度提示（左键拖拽调整，Shift+右键小地图或 /qds lock 锁定）"
L["HUD_ENABLED_MSG"] = "|cff33ff99[QuestDropStat]|r 屏幕进度提示：已开启"
L["HUD_DISABLED_MSG"] = "|cff33ff99[QuestDropStat]|r 屏幕进度提示：已关闭"
L["HUD_LOCKED_MSG"] = "|cff33ff99[QuestDropStat]|r 屏幕提示位置：已锁定（脱离战斗 5 秒后自动隐藏）"
L["HUD_UNLOCKED_MSG"] = "|cff33ff99[QuestDropStat]|r 屏幕提示位置：已解锁（常驻显示，可拖拽位置）"
L["STATE_ON"] = "开启"
L["STATE_OFF"] = "关闭"
L["STATE_LOCKED"] = "已锁定"
L["STATE_UNLOCKED"] = "已解锁"

-- Tooltip
L["TOOLTIP_DROP_LINE"] = "%s: %.1f%% (%d/%d)"
L["TOOLTIP_ACCOUNT_TAG"] = "总计"
L["TOOLTIP_CHAR_TAG"] = "本角色"

-- Minimap button
L["MINIMAP_TOOLTIP_TITLE"] = "QuestDropStat 任务掉率统计"
L["MINIMAP_TOOLTIP_HINT"] = "左键点击：打开/关闭统计界面\n右键点击：屏幕提示（%s）\nShift+右键：锁定/解锁位置（%s）\n拖动：调整按钮位置"

-- Main UI
L["UI_TITLE"] = "QuestDropStat - 任务物品掉率统计"
L["TAB_ACTIVE"] = "当前任务"
L["TAB_HISTORY"] = "历史记录"
L["BTN_RESET_CHAR"] = "清空本角色"
L["NO_ACTIVE_QUESTS"] = "当前没有需要拾取物品的任务。"
L["NO_HISTORY_QUESTS"] = "暂无任务历史统计记录。"
L["SELECT_QUEST_HINT"] = "请在左侧任务树中选择一个任务，查看进度与掉落率统计。"
L["STATUS_ACTIVE"] = "进行中"
L["STATUS_COMPLETED"] = "已集齐"
L["STATUS_TURNED_IN"] = "已交付"
L["STATUS_INACTIVE"] = "未完成/已放弃"
L["PARTIAL_TRACK_NOTE"] = "中途开始统计（起始 %d/%d）"

-- Right detail summary cards
L["THIS_RUN_FORMAT"] = "本次追踪：击杀 %d 只，掉落 %d 次（%.1f%%）"
L["SEC_MINE"] = "本角色"
L["SEC_OTHERS"] = "其它角色"
L["SEC_TOTAL"] = "总计"
L["PROGRESS_LABEL"] = "进度: %d/%d"
L["SAMPLE_LABEL"] = "掉率: %s (%d/%d)"
L["NO_DATA"] = "--"
L["OTHERS_NONE"] = "暂无其它角色数据"
L["OTHERS_CHAR_COUNT"] = "共 %d 个其它角色"
L["CHAR_PROGRESS_ITEM"] = "%s (%d/%d, %.1f%%)"
L["CHAR_PROGRESS_NO_KILLS"] = "%s (%d/%d)"

-- Per-NPC table
L["COL_NPC"] = "任务怪名称"
L["COL_MINE"] = "本角色"
L["COL_OTHERS"] = "其它角色"
L["COL_TOTAL"] = "总计"
L["UNHUNTED_NOTE"] = "尚未击杀"

-- Character completion records table
L["SEC_CHAR_RECORDS"] = "各角色任务完成记录"
L["TOTAL_DROP_RATE"] = "总计掉率: %s (%d/%d)"
L["COL_CHAR_NAME"] = "角色名"
L["COL_RACE"] = "种族"
L["COL_CLASS"] = "职业"
L["COL_COMPLETE_LEVEL"] = "等级"
L["COL_PROGRESS"] = "进度"
L["COL_DROP_RATE"] = "掉率"
L["COL_STATUS"] = "完成状况"
L["STATUS_INACTIVE_SHORT"] = "已放弃"
L["STATUS_ACTIVE_PROGRESS"] = "进行中 (%d/%d)"
L["STATUS_INACTIVE_PROGRESS"] = "已放弃 (%d/%d)"

L["RESET_CONFIRM"] = "确定要清空当前角色在 QuestDropStat 中的所有统计数据吗？"
L["RESET_DONE"] = "|cff33ff99[QuestDropStat]|r 已清空当前角色的统计数据。"
