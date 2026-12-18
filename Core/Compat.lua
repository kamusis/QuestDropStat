local _, ns = ...

local Compat = {}
ns.Compat = Compat

local issecretvalue = _G.issecretvalue

---Check whether a value is a restricted Blizzard secret value.
---@param value any
---@return boolean
function Compat.IsSecret(value)
  return issecretvalue ~= nil and issecretvalue(value) == true
end

---Parse NPC ID from a WoW creature or vehicle GUID.
---@param guid string?
---@return number?
function Compat.ParseNpcIdFromGUID(guid)
  if type(guid) ~= "string" or Compat.IsSecret(guid) then
    return nil
  end
  local parts = {}
  for part in guid:gmatch("[^-]+") do
    parts[#parts + 1] = part
  end
  local unitType = parts[1]
  if unitType ~= "Creature" and unitType ~= "Vehicle" then
    return nil
  end
  return tonumber(parts[6])
end

---Parse item ID from a WoW item link or item string.
---@param link string?
---@return number?
function Compat.ParseItemIdFromLink(link)
  if type(link) ~= "string" or Compat.IsSecret(link) then
    return nil
  end
  return tonumber(link:match("item:(%d+)"))
end

local function resolvePlayerRealm()
  local realm = _G.GetRealmName and _G.GetRealmName() or nil
  if type(realm) == "string" and realm ~= "" then
    return realm
  end
  if _G.GetNormalizedRealmName then
    realm = _G.GetNormalizedRealmName()
    if type(realm) == "string" and realm ~= "" then
      return realm
    end
  end
  return ""
end

---Return normalized character identifier "Name-Realm".
---@return string
function Compat.GetCharacterKey()
  local name = _G.UnitName and _G.UnitName("player") or "Unknown"
  local realm = resolvePlayerRealm()
  return tostring(name) .. "-" .. realm
end

---Return current player metadata (name, realm, race, class, classFile, level, guid).
---@return table
function Compat.GetCharacterMeta()
  local name = _G.UnitName and _G.UnitName("player") or "Unknown"
  local realm = resolvePlayerRealm()
  local race = _G.UnitRace and _G.UnitRace("player") or nil
  local className, classFile = nil, nil
  if _G.UnitClass then
    className, classFile = _G.UnitClass("player")
  end
  local level = _G.UnitLevel and _G.UnitLevel("player") or nil
  local guid = _G.UnitGUID and _G.UnitGUID("player") or nil
  if Compat.IsSecret(guid) then
    guid = nil
  end
  return {
    name = tostring(name),
    realm = realm ~= "" and realm or nil,
    race = race,
    class = className,
    classFile = classFile,
    level = (type(level) == "number" and level > 0) and level or nil,
    guid = (type(guid) == "string" and guid ~= "") and guid or nil,
  }
end

---Return localized item name using ItemDB first, then WoW GetItemInfo.
---@param itemID number
---@return string?
function Compat.GetItemName(itemID)
  if _G.ItemDB and _G.ItemDB.name then
    local dbName = _G.ItemDB.name(itemID)
    if type(dbName) == "string" and dbName ~= "" then
      return dbName
    end
  end
  if _G.GetItemInfo then
    local name = _G.GetItemInfo(itemID)
    if type(name) == "string" and name ~= "" then
      return name
    end
  end
  if _G.C_Item and _G.C_Item.GetItemNameByID then
    local name = _G.C_Item.GetItemNameByID(itemID)
    if type(name) == "string" and name ~= "" then
      return name
    end
  end
  return nil
end

---Return icon texture ID or path for an item.
---@param itemID number
---@return number|string|nil
function Compat.GetItemIcon(itemID)
  if _G.C_Item and _G.C_Item.GetItemIconByID then
    local icon = _G.C_Item.GetItemIconByID(itemID)
    if icon then return icon end
  end
  if _G.GetItemIcon then
    local icon = _G.GetItemIcon(itemID)
    if icon then return icon end
  end
  if _G.GetItemInfoInstant then
    local _, _, _, _, icon = _G.GetItemInfoInstant(itemID)
    if icon then return icon end
  end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

---Return localized NPC name using NpcDB.
---@param npcID number
---@return string?
function Compat.GetNpcName(npcID)
  if _G.NpcDB and _G.NpcDB.name then
    local name = _G.NpcDB.name(npcID)
    if type(name) == "string" and name ~= "" then
      return name
    end
  end
  return nil
end

---Return localized Quest title using QuestDB.
---@param questID number
---@return string?
function Compat.GetQuestName(questID)
  if _G.QuestDB and _G.QuestDB.name then
    local name = _G.QuestDB.name(questID)
    if type(name) == "string" and name ~= "" then
      return name
    end
  end
  return nil
end

---Read current quest log entries across Classic Era / Forever APIs.
---@return table[] entries
function Compat.GetQuestLogEntries()
  local entries = {}
  local currentZone = ns.L["UNKNOWN_ZONE"]

  if _G.C_QuestLog and _G.C_QuestLog.GetNumQuestLogEntries and _G.C_QuestLog.GetInfo then
    local numEntries = _G.C_QuestLog.GetNumQuestLogEntries() or 0
    for i = 1, numEntries do
      local info = _G.C_QuestLog.GetInfo(i)
      if info then
        if info.isHeader then
          currentZone = info.title or currentZone
        elseif info.questID and info.questID > 0 and not info.isHidden then
          local isComplete = _G.C_QuestLog.IsComplete and _G.C_QuestLog.IsComplete(info.questID) or false
          entries[#entries + 1] = {
            questLogIndex = i,
            questID = info.questID,
            title = info.title,
            level = info.level or 0,
            zone = currentZone,
            isComplete = isComplete,
          }
        end
      end
    end
    return entries
  end

  if _G.GetNumQuestLogEntries and _G.GetQuestLogTitle then
    local numEntries = _G.GetNumQuestLogEntries() or 0
    for i = 1, numEntries do
      local title, level, _, isHeader, _, isComplete, _, questID = _G.GetQuestLogTitle(i)
      if not title then break end
      if isHeader then
        currentZone = title
      elseif questID and questID > 0 then
        entries[#entries + 1] = {
          questLogIndex = i,
          questID = questID,
          title = title,
          level = level or 0,
          zone = currentZone,
          isComplete = (isComplete == 1),
        }
      end
    end
  end

  return entries
end

---Read live objective progress rows for a quest in the quest log.
---@param questID number
---@param questLogIndex number?
---@return table[] objectives
function Compat.GetLiveObjectives(questID, questLogIndex)
  if _G.C_QuestLog and _G.C_QuestLog.GetQuestObjectives then
    local rows = _G.C_QuestLog.GetQuestObjectives(questID)
    if type(rows) == "table" and #rows > 0 then
      local out = {}
      for _, row in ipairs(rows) do
        out[#out + 1] = {
          type = row.type,
          text = row.text or "",
          numFulfilled = tonumber(row.numFulfilled) or 0,
          numRequired = tonumber(row.numRequired) or 0,
          finished = row.finished == true,
        }
      end
      return out
    end
  end

  local out = {}
  if questLogIndex and _G.GetNumQuestLeaderBoards and _G.GetQuestLogLeaderBoard then
    local count = _G.GetNumQuestLeaderBoards(questLogIndex) or 0
    for i = 1, count do
      local text, objType, finished = _G.GetQuestLogLeaderBoard(i, questLogIndex)
      local fulfilled, required = 0, 0
      if type(text) == "string" then
        local a, b = text:match("(%d+)%s*/%s*(%d+)%s*$")
        if a and b then
          fulfilled = tonumber(a) or 0
          required = tonumber(b) or 0
        end
      end
      out[#out + 1] = {
        type = objType,
        text = text or "",
        numFulfilled = fulfilled,
        numRequired = required,
        finished = finished == true or (required > 0 and fulfilled >= required),
      }
    end
  end
  return out
end

---Extract item name prefix from an objective text like "Bloodstone Amulet: 1/10" or "血石护符：1/10".
---@param text string?
---@return string?
local function parseObjectiveItemName(text)
  if type(text) ~= "string" then return nil end
  local stripped = text:gsub("%s*%d+%s*/%s*%d+%s*$", "")
  stripped = stripped:gsub("：%s*$", ""):gsub(":%s*$", "")
  stripped = stripped:gsub("^%s+", ""):gsub("%s+$", "")
  if stripped == "" then return nil end
  return stripped
end

---Normalize string for loose comparison.
---@param s string?
---@return string
local function normalizeText(s)
  if type(s) ~= "string" then return "" end
  return s:lower():gsub("[%s%p]+", "")
end

---Return true when QuestieDB marks the item as obtainable only from world objects (no NPC drops).
---@param itemID number
---@return boolean
function Compat.IsWorldObjectOnlyItem(itemID)
  if not _G.ItemDB then return false end
  local npcs = _G.ItemDB.npcDrops and _G.ItemDB.npcDrops(itemID) or nil
  if type(npcs) == "table" and #npcs > 0 then
    return false
  end
  local objs = _G.ItemDB.objectDrops and _G.ItemDB.objectDrops(itemID) or nil
  return type(objs) == "table" and #objs > 0
end

---Resolve quest item objectives combining QuestDB metadata with live quest log progress.
---@param questID number
---@param questLogIndex number?
---@return table[] itemObjectives
function Compat.ResolveQuestItemObjectives(questID, questLogIndex)
  local liveRows = Compat.GetLiveObjectives(questID, questLogIndex)
  local liveItemRows = {}
  for _, row in ipairs(liveRows) do
    if row.type == "item" then
      liveItemRows[#liveItemRows + 1] = row
    end
  end

  local result = {}
  local seenItems = {}
  local matchedLive = {}

  local dbObjectives = _G.QuestDB and _G.QuestDB.objectives and _G.QuestDB.objectives(questID) or nil
  local dbItemList = dbObjectives and dbObjectives[3] or nil

  if type(dbItemList) == "table" and #dbItemList > 0 then
    for idx, entry in ipairs(dbItemList) do
      local itemID = entry and entry[1]
      if type(itemID) == "number" and itemID > 0 and not seenItems[itemID] then
        local itemName = Compat.GetItemName(itemID) or entry[2] or string.format(ns.L["UNKNOWN_ITEM"], itemID)
        local normName = normalizeText(itemName)
        local liveMatch = nil

        for liveIdx, row in ipairs(liveItemRows) do
          if not matchedLive[liveIdx] then
            local rowName = parseObjectiveItemName(row.text)
            if rowName and normName ~= "" and normalizeText(rowName) == normName then
              liveMatch = row
              matchedLive[liveIdx] = true
              break
            end
          end
        end

        if not liveMatch and #dbItemList == #liveItemRows and not matchedLive[idx] then
          liveMatch = liveItemRows[idx]
          matchedLive[idx] = true
        end

        local curCount = liveMatch and liveMatch.numFulfilled or (_G.GetItemCount and _G.GetItemCount(itemID) or 0)
        local reqCount = liveMatch and liveMatch.numRequired or 0
        local finished = liveMatch and liveMatch.finished or (reqCount > 0 and curCount >= reqCount)

        seenItems[itemID] = true
        if not Compat.IsWorldObjectOnlyItem(itemID) then
          result[#result + 1] = {
            itemID = itemID,
            name = itemName,
            numFulfilled = curCount,
            numRequired = reqCount,
            finished = finished,
          }
        end
      end
    end
  end

  -- Fallback for any live "item" objectives not present in QuestDB (e.g. custom server quests)
  for liveIdx, row in ipairs(liveItemRows) do
    if not matchedLive[liveIdx] then
      local objName = parseObjectiveItemName(row.text)
      if objName and _G.ItemDB and _G.ItemDB.IdsByName then
        local ids = _G.ItemDB.IdsByName(objName)
        if type(ids) == "table" and ids[1] and not seenItems[ids[1]] then
          local itemID = ids[1]
          seenItems[itemID] = true
          if not Compat.IsWorldObjectOnlyItem(itemID) then
            result[#result + 1] = {
              itemID = itemID,
              name = Compat.GetItemName(itemID) or objName,
              numFulfilled = row.numFulfilled,
              numRequired = row.numRequired,
              finished = row.finished,
            }
          end
        end
      end
    end
  end

  -- Include requiredSourceItems if they are not already listed in objectives[3]
  local reqSourceItems = _G.QuestDB and _G.QuestDB.requiredSourceItems and _G.QuestDB.requiredSourceItems(questID) or nil
  if type(reqSourceItems) == "table" then
    for _, itemID in ipairs(reqSourceItems) do
      if type(itemID) == "number" and itemID > 0 and not seenItems[itemID] then
        local droppers = _G.ItemDB and _G.ItemDB.npcDrops and _G.ItemDB.npcDrops(itemID) or nil
        if type(droppers) == "table" and #droppers > 0 then
          local count = _G.GetItemCount and _G.GetItemCount(itemID) or 0
          seenItems[itemID] = true
          result[#result + 1] = {
            itemID = itemID,
            name = Compat.GetItemName(itemID) or string.format(ns.L["UNKNOWN_ITEM"], itemID),
            numFulfilled = count,
            numRequired = 1,
            finished = count >= 1,
          }
        end
      end
    end
  end

  return result
end

---Return true when the character has already turned in this quest on the server.
---@param questID number
---@return boolean
function Compat.IsQuestFlaggedCompleted(questID)
  if type(questID) ~= "number" then return false end
  if _G.C_QuestLog and _G.C_QuestLog.IsQuestFlaggedCompleted then
    return _G.C_QuestLog.IsQuestFlaggedCompleted(questID) == true
  end
  if _G.IsQuestFlaggedCompleted then
    return _G.IsQuestFlaggedCompleted(questID) == true
  end
  return false
end

---Return eligible dropper NPC IDs for an item from QuestieDB.
---@param itemID number
---@return number[]
function Compat.GetItemNpcDrops(itemID)
  if _G.ItemDB and _G.ItemDB.npcDrops then
    local drops = _G.ItemDB.npcDrops(itemID)
    if type(drops) == "table" then
      return drops
    end
  end
  return {}
end
