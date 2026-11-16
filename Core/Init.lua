local addonName, ns = ...

local L = ns.L
local Tracker = ns.Tracker
local Tooltip = ns.Tooltip

local frame = _G.CreateFrame("Frame")
local initialized = false
local scanPending = false

local function scheduleScan()
  if scanPending then return end
  scanPending = true
  if _G.C_Timer and _G.C_Timer.After then
    _G.C_Timer.After(0.15, function()
      scanPending = false
      Tracker.ScanQuestLog()
    end)
  else
    scanPending = false
    Tracker.ScanQuestLog()
  end
end

local function bootstrap()
  if initialized then return end
  initialized = true

  _G.QuestDropStatDB = _G.QuestDropStatDB or {}
  Tracker.Init(_G.QuestDropStatDB)
  Tooltip.Init()

  if ns.UI and ns.UI.Init then
    ns.UI.Init()
    Tracker.RegisterUpdateCallback(function()
      ns.UI.RefreshIfShown()
    end)
  end

  if not (_G.QuestDB and _G.ItemDB and _G.NpcDB) then
    _G.DEFAULT_CHAT_FRAME:AddMessage(L["QUESTIEDB_MISSING"])
  end

  Tracker.ScanQuestLog()
  _G.DEFAULT_CHAT_FRAME:AddMessage(L["LOADED_MSG"])
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("QUEST_ACCEPTED")
frame:RegisterEvent("QUEST_TURNED_IN")
frame:RegisterEvent("QUEST_REMOVED")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
frame:RegisterEvent("LOOT_READY")

frame:SetScript("OnEvent", function(_, event, arg1, arg2)
  if event == "ADDON_LOADED" then
    if arg1 == addonName and _G.IsLoggedIn and _G.IsLoggedIn() then
      bootstrap()
    end
  elseif event == "PLAYER_LOGIN" then
    bootstrap()
  elseif event == "QUEST_ACCEPTED" then
    -- Classic fires (questLogIndex, questID) or (questID) depending on client build
    local questID = (type(arg2) == "number" and arg2 > 0) and arg2 or arg1
    if type(questID) == "number" then
      Tracker.OnQuestAccepted(questID)
    else
      scheduleScan()
    end
  elseif event == "QUEST_TURNED_IN" or event == "QUEST_REMOVED" then
    if type(arg1) == "number" and event == "QUEST_TURNED_IN" then
      Tracker.OnQuestTurnedIn(arg1)
    else
      scheduleScan()
    end
  elseif event == "QUEST_LOG_UPDATE" then
    scheduleScan()
  elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
    Tracker.OnCombatLogEvent()
  elseif event == "LOOT_READY" then
    Tracker.OnLootReady()
  end
end)

_G.SLASH_QUESTDROPSTAT1 = "/qds"
_G.SLASH_QUESTDROPSTAT2 = "/questdropstat"
_G.SlashCmdList["QUESTDROPSTAT"] = function(msg)
  local cmd = type(msg) == "string" and msg:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
  if cmd == "scan" then
    Tracker.ScanQuestLog()
    return
  end
  if ns.UI and ns.UI.Toggle then
    ns.UI.Toggle()
  end
end
