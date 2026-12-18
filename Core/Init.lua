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

local function isCombatLogProtected()
  if _G.WOW_PROJECT_CAMELOT ~= nil and _G.WOW_PROJECT_ID == _G.WOW_PROJECT_CAMELOT then
    return true
  end
  if _G.GetBuildInfo then
    local tocVersion = select(4, _G.GetBuildInfo())
    if type(tocVersion) == "number" and tocVersion >= 16000 and tocVersion < 20000 then
      return true
    end
    if type(tocVersion) == "number" and tocVersion >= 120000 then
      return true
    end
  end
  return type(_G.CombatLogGetCurrentEventInfo) ~= "function"
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("QUEST_ACCEPTED")
frame:RegisterEvent("QUEST_TURNED_IN")
frame:RegisterEvent("QUEST_REMOVED")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:RegisterEvent("LOOT_READY")
frame:RegisterEvent("LOOT_OPENED")
frame:RegisterEvent("LOOT_CLOSED")
frame:RegisterEvent("CHAT_MSG_LOOT")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
frame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
frame:RegisterEvent("UNIT_HEALTH")
frame:RegisterEvent("UNIT_FLAGS")
frame:RegisterEvent("PLAYER_LEVEL_UP")

local function registerPlayerSpellEvent(event)
  if frame.RegisterUnitEvent then
    local ok = pcall(frame.RegisterUnitEvent, frame, event, "player")
    if ok then return end
  end
  frame:RegisterEvent(event)
end

registerPlayerSpellEvent("UNIT_SPELLCAST_START")
registerPlayerSpellEvent("UNIT_SPELLCAST_SUCCEEDED")
registerPlayerSpellEvent("UNIT_SPELLCAST_FAILED")
registerPlayerSpellEvent("UNIT_SPELLCAST_INTERRUPTED")

if not isCombatLogProtected() then
  frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
end

frame:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
  if event == "ADDON_LOADED" then
    if arg1 == addonName and _G.IsLoggedIn and _G.IsLoggedIn() then
      bootstrap()
    end
  elseif event == "PLAYER_LOGIN" then
    bootstrap()
  elseif event == "PLAYER_ENTERING_WORLD" then
    if not initialized then
      bootstrap()
    else
      Tracker.ReconcileCharKey()
    end
  elseif event == "QUEST_ACCEPTED" then
    -- Classic fires (questLogIndex, questID) or (questID) depending on client build
    local questID = (type(arg2) == "number" and arg2 > 0) and arg2 or arg1
    if type(questID) == "number" then
      Tracker.OnQuestAccepted(questID)
    else
      scheduleScan()
    end
  elseif event == "QUEST_TURNED_IN" then
    if type(arg1) == "number" then
      Tracker.OnQuestTurnedIn(arg1)
    else
      scheduleScan()
    end
  elseif event == "QUEST_REMOVED" then
    if type(arg1) == "number" then
      Tracker.OnQuestRemoved(arg1)
    end
    scheduleScan()
  elseif event == "QUEST_LOG_UPDATE" then
    scheduleScan()
  elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
    Tracker.OnCombatLogEvent()
  elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
    Tracker.OnLootReady()
  elseif event == "LOOT_CLOSED" then
    Tracker.OnLootClosed()
  elseif event == "UNIT_SPELLCAST_START" then
    if arg1 == "player" then
      Tracker.OnPlayerSpellcastStart(arg3)
    end
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    if arg1 == "player" then
      Tracker.OnPlayerSpellcastSucceeded(arg3)
    end
  elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
    if arg1 == "player" then
      Tracker.OnPlayerSpellcastFailed(arg3)
    end
  elseif event == "CHAT_MSG_LOOT" then
    Tracker.OnChatMsgLoot(arg1)
  elseif event == "PLAYER_TARGET_CHANGED" then
    Tracker.OnUnitState("target")
    if ns.UI and ns.UI.UpdateHud then
      ns.UI.UpdateHud()
    end
  elseif event == "UPDATE_MOUSEOVER_UNIT" then
    Tracker.OnUnitState("mouseover")
  elseif event == "NAME_PLATE_UNIT_ADDED" then
    Tracker.OnUnitState(arg1)
  elseif event == "UNIT_HEALTH" or event == "UNIT_FLAGS" then
    if type(arg1) == "string" and (arg1 == "target" or arg1 == "mouseover" or arg1:match("^nameplate%d+$")) then
      Tracker.OnUnitState(arg1)
    end
  elseif event == "PLAYER_LEVEL_UP" then
    Tracker.OnPlayerLevelUp(arg1)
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
  if cmd == "lock" then
    local locked = Tracker.ToggleOnScreenLock()
    if _G.DEFAULT_CHAT_FRAME and _G.DEFAULT_CHAT_FRAME.AddMessage then
      _G.DEFAULT_CHAT_FRAME:AddMessage(locked and L["HUD_LOCKED_MSG"] or L["HUD_UNLOCKED_MSG"])
    end
    if ns.UI and ns.UI.UpdateHud then
      ns.UI.UpdateHud()
    end
    return
  end
  local qidStr, lvlStr = cmd:match("^level%s+(%d+)%s+(%d+)$")
  if qidStr and lvlStr then
    Tracker.SetQuestCompletedLevel(tonumber(qidStr), tonumber(lvlStr))
    return
  end
  local aqStr, aiStr, adStr, anStr = cmd:match("^adddrop%s+(%d+)%s+(%d+)%s*(%-?%d*)%s*(%d*)$")
  if aqStr and aiStr then
    local ok = Tracker.AdjustItemDrops(tonumber(aqStr), tonumber(aiStr), tonumber(adStr) or 1, tonumber(anStr))
    if ok and _G.DEFAULT_CHAT_FRAME and _G.DEFAULT_CHAT_FRAME.AddMessage then
      _G.DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff33ff99[QuestDropStat]|r Updated drops for quest %s item %s.", aqStr, aiStr))
    end
    return
  end
  if ns.UI and ns.UI.Toggle then
    ns.UI.Toggle()
  end
end
