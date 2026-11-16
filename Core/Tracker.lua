local _, ns = ...

local Tracker = {}
ns.Tracker = Tracker

local COMBAT_ENGAGE_EVENTS = {
  SWING_DAMAGE = true,
  RANGE_DAMAGE = true,
  SPELL_DAMAGE = true,
  SPELL_PERIODIC_DAMAGE = true,
  DAMAGE_SHIELD = true,
  SWING_MISSED = true,
  RANGE_MISSED = true,
  SPELL_MISSED = true,
  SPELL_AURA_APPLIED = true,
  SPELL_CAST_SUCCESS = true,
}

local AFFILIATION_MINE = 0x00000001
local MAX_SESSION_GUIDS = 2000

local function hasFlag(flags, mask)
  if type(flags) ~= "number" then
    return false
  end
  if _G.bit and _G.bit.band then
    return _G.bit.band(flags, mask) ~= 0
  end
  if _G.bit32 and _G.bit32.band then
    return _G.bit32.band(flags, mask) ~= 0
  end
  return math.floor(flags / mask) % 2 == 1
end

local function formatPercent(drops, kills)
  if not kills or kills <= 0 then
    return 0
  end
  return (drops / kills) * 100
end

local function createDefaultDeps()
  return {
    Compat = ns.Compat,
    L = ns.L,
    print = function(msg)
      if _G.DEFAULT_CHAT_FRAME and _G.DEFAULT_CHAT_FRAME.AddMessage then
        _G.DEFAULT_CHAT_FRAME:AddMessage(msg)
      elseif _G.print then
        _G.print(msg)
      end
    end,
    time = function()
      return _G.time and _G.time() or 0
    end,
    UnitGUID = function(unit)
      return _G.UnitGUID and _G.UnitGUID(unit) or nil
    end,
    UnitExists = function(unit)
      return _G.UnitExists and _G.UnitExists(unit) or false
    end,
    UnitIsPlayer = function(unit)
      return _G.UnitIsPlayer and _G.UnitIsPlayer(unit) or false
    end,
    UnitPlayerControlled = function(unit)
      return _G.UnitPlayerControlled and _G.UnitPlayerControlled(unit) or false
    end,
    UnitIsDead = function(unit)
      return _G.UnitIsDead and _G.UnitIsDead(unit) or false
    end,
    UnitIsTapDenied = function(unit)
      return _G.UnitIsTapDenied and _G.UnitIsTapDenied(unit) or false
    end,
    UnitAffectingCombat = function(unit)
      return _G.UnitAffectingCombat and _G.UnitAffectingCombat(unit) or false
    end,
    UnitThreatSituation = function(unit, targetUnit)
      if _G.UnitThreatSituation then
        return _G.UnitThreatSituation(unit, targetUnit)
      end
      return nil
    end,
    UnitLevel = function(unit)
      return _G.UnitLevel and _G.UnitLevel(unit) or nil
    end,
    CombatLogGetCurrentEventInfo = function()
      if _G.CombatLogGetCurrentEventInfo then
        return _G.CombatLogGetCurrentEventInfo()
      end
      return nil
    end,
    GetNumLootItems = function()
      return _G.GetNumLootItems and _G.GetNumLootItems() or 0
    end,
    GetLootSlotLink = function(slot)
      return _G.GetLootSlotLink and _G.GetLootSlotLink(slot) or nil
    end,
    GetLootSlotInfo = function(slot)
      if _G.GetLootSlotInfo then
        return _G.GetLootSlotInfo(slot)
      end
      return nil
    end,
    GetLootSourceInfo = function(slot)
      if _G.GetLootSourceInfo then
        return _G.GetLootSourceInfo(slot)
      end
      return nil
    end,
  }
end

---Initialize Tracker state with SavedVariables DB and character key.
---@param db table
---@param charKey string?
---@param customDeps table?
function Tracker.Init(db, charKey, customDeps)
  Tracker.deps = createDefaultDeps()
  if type(customDeps) == "table" then
    for k, v in pairs(customDeps) do
      Tracker.deps[k] = v
    end
  end

  local Compat = Tracker.deps.Compat
  Tracker.db = db
  Tracker.db.version = Tracker.db.version or 1
  Tracker.db.chars = Tracker.db.chars or {}
  Tracker.db.minimapAngle = Tracker.db.minimapAngle or 225

  Tracker.charKey = charKey or Compat.GetCharacterKey()
  Tracker.db.chars[Tracker.charKey] = Tracker.db.chars[Tracker.charKey] or {
    drops = {},
    quests = {},
  }
  local charData = Tracker.db.chars[Tracker.charKey]
  charData.drops = charData.drops or {}
  charData.quests = charData.quests or {}
  if Compat.GetCharacterMeta then
    local meta = Compat.GetCharacterMeta()
    charData.meta = charData.meta or {}
    for k, v in pairs(meta) do
      if v ~= nil then
        charData.meta[k] = v
      end
    end
  end

  Tracker.engagedGUIDs = {}
  Tracker.engagedCount = 0
  Tracker.countedKillGUIDs = {}
  Tracker.countedKillCount = 0
  Tracker.seenLootItemForGUID = {}
  Tracker.seenLootCount = 0

  Tracker.activeNpcIndex = {}
  Tracker.activeItemIndex = {}
  Tracker.onUpdateCallbacks = {}
end

---Register a listener invoked when quest/drop stats change.
---@param fn function
function Tracker.RegisterUpdateCallback(fn)
  if type(fn) == "function" then
    Tracker.onUpdateCallbacks[#Tracker.onUpdateCallbacks + 1] = fn
  end
end

local function notifyUpdate()
  if not Tracker.onUpdateCallbacks then return end
  for _, fn in ipairs(Tracker.onUpdateCallbacks) do
    fn()
  end
end

local function trackSessionGuid(tbl, countField, key)
  if not tbl[key] then
    if Tracker[countField] >= MAX_SESSION_GUIDS then
      for k in pairs(tbl) do
        tbl[k] = nil
      end
      Tracker[countField] = 0
    end
    tbl[key] = true
    Tracker[countField] = Tracker[countField] + 1
  end
end

local function ensureNpcDropBucket(charData, itemID, npcID)
  charData.drops[itemID] = charData.drops[itemID] or {}
  local bucket = charData.drops[itemID][npcID]
  if not bucket then
    local Compat = Tracker.deps.Compat
    bucket = {
      kills = 0,
      drops = 0,
      qty = 0,
      name = Compat.GetNpcName(npcID),
    }
    charData.drops[itemID][npcID] = bucket
  elseif not bucket.name then
    bucket.name = Tracker.deps.Compat.GetNpcName(npcID)
  end
  return bucket
end

local function ensureItemNpcBucket(itemRec, npcID)
  itemRec.byNpc = itemRec.byNpc or {}
  local bucket = itemRec.byNpc[npcID]
  if not bucket then
    bucket = { kills = 0, drops = 0, qty = 0 }
    itemRec.byNpc[npcID] = bucket
  end
  return bucket
end

local function announceItemCompletion(qRec, itemRec)
  local L = Tracker.deps.L
  local pct = formatPercent(itemRec.drops, itemRec.kills)
  local template = (itemRec.startCount and itemRec.startCount > 0)
    and L["COMPLETE_SUMMARY_PARTIAL"]
    or L["COMPLETE_SUMMARY_FULL"]
  local msg = string.format(
    template,
    qRec.title or ("#" .. tostring(qRec.questID)),
    itemRec.name or ("#" .. tostring(itemRec.itemID)),
    itemRec.currentCount or 0,
    itemRec.requiredCount or 0,
    itemRec.kills or 0,
    itemRec.drops or 0,
    pct
  )
  Tracker.deps.print(msg)
end

local function rebuildActiveIndexes()
  local Compat = Tracker.deps.Compat
  local charData = Tracker.db.chars[Tracker.charKey]
  local npcIdx = {}
  local itemIdx = {}

  for questID, qRec in pairs(charData.quests) do
    if qRec.active and qRec.items then
      for itemID, itemRec in pairs(qRec.items) do
        if not itemRec.completed then
          itemIdx[itemID] = itemIdx[itemID] or {}
          itemIdx[itemID][#itemIdx[itemID] + 1] = {
            questID = questID,
            qRec = qRec,
            itemRec = itemRec,
          }

          local droppers = Compat.GetItemNpcDrops(itemID)
          if type(droppers) == "table" then
            for _, npcID in ipairs(droppers) do
              npcIdx[npcID] = npcIdx[npcID] or {}
              npcIdx[npcID][#npcIdx[npcID] + 1] = {
                questID = questID,
                itemID = itemID,
                qRec = qRec,
                itemRec = itemRec,
              }
            end
          end

          -- Also include any custom NPCs previously observed dropping this item
          if itemRec.byNpc then
            for npcID in pairs(itemRec.byNpc) do
              local exists = false
              if npcIdx[npcID] then
                for _, entry in ipairs(npcIdx[npcID]) do
                  if entry.questID == questID and entry.itemID == itemID then
                    exists = true
                    break
                  end
                end
              end
              if not exists then
                npcIdx[npcID] = npcIdx[npcID] or {}
                npcIdx[npcID][#npcIdx[npcID] + 1] = {
                  questID = questID,
                  itemID = itemID,
                  qRec = qRec,
                  itemRec = itemRec,
                }
              end
            end
          end
        end
      end
    end
  end

  Tracker.activeNpcIndex = npcIdx
  Tracker.activeItemIndex = itemIdx
end

local function syncCharMeta(levelOverride)
  if not Tracker.db then return nil end
  local charData = Tracker.db.chars[Tracker.charKey]
  if not charData then return nil end
  local Compat = Tracker.deps.Compat
  local meta = Compat.GetCharacterMeta and Compat.GetCharacterMeta() or {}
  charData.meta = charData.meta or {}
  for k, v in pairs(meta) do
    if v ~= nil then
      charData.meta[k] = v
    end
  end
  if type(levelOverride) == "number" and levelOverride > 0 then
    charData.meta.level = levelOverride
  end
  return charData.meta.level
end

---Scan the player's quest log, sync item objectives, and emit completion summaries.
function Tracker.ScanQuestLog()
  if not Tracker.db then return end
  local Compat = Tracker.deps.Compat
  local charData = Tracker.db.chars[Tracker.charKey]
  local playerLevel = syncCharMeta()
  local now = Tracker.deps.time()

  local entries = Compat.GetQuestLogEntries()
  local loggedQuests = {}
  local seenQuests = {}

  for _, entry in ipairs(entries) do
    loggedQuests[entry.questID] = true
    local itemObjectives = Compat.ResolveQuestItemObjectives(entry.questID, entry.questLogIndex)
    if #itemObjectives > 0 then
      seenQuests[entry.questID] = true
      local resolvedItemSet = {}
      for _, obj in ipairs(itemObjectives) do
        resolvedItemSet[obj.itemID] = true
      end
      local qRec = charData.quests[entry.questID]
      if not qRec then
        qRec = {
          questID = entry.questID,
          title = entry.title or Compat.GetQuestName(entry.questID) or ("Quest #" .. tostring(entry.questID)),
          zone = entry.zone or Tracker.deps.L["UNKNOWN_ZONE"],
          level = entry.level or 0,
          active = true,
          completed = false,
          turnedIn = false,
          firstSeenAt = now,
          completedAt = nil,
          items = {},
        }
        charData.quests[entry.questID] = qRec
      else
        qRec.title = entry.title or qRec.title
        qRec.zone = entry.zone or qRec.zone
        qRec.level = entry.level or qRec.level
        qRec.active = true
        qRec.turnedIn = false
      end

      local allItemsDone = true
      for _, obj in ipairs(itemObjectives) do
        local itemRec = qRec.items[obj.itemID]
        local isDone = obj.finished or (obj.numRequired > 0 and obj.numFulfilled >= obj.numRequired)
        if not itemRec then
          itemRec = {
            itemID = obj.itemID,
            name = obj.name,
            startCount = obj.numFulfilled,
            currentCount = obj.numFulfilled,
            requiredCount = obj.numRequired,
            kills = 0,
            drops = 0,
            qty = 0,
            completed = isDone,
            announced = isDone,
            byNpc = {},
          }
          qRec.items[obj.itemID] = itemRec
        else
          itemRec.name = obj.name or itemRec.name
          itemRec.currentCount = obj.numFulfilled
          if obj.numRequired and obj.numRequired > 0 then
            itemRec.requiredCount = obj.numRequired
          end
          local nowDone = obj.finished or (itemRec.requiredCount > 0 and itemRec.currentCount >= itemRec.requiredCount)
          if nowDone and not itemRec.completed then
            itemRec.completed = true
            if not itemRec.announced and itemRec.kills > 0 then
              itemRec.announced = true
              announceItemCompletion(qRec, itemRec)
            end
          elseif not nowDone and itemRec.completed then
            itemRec.completed = false
          end
          isDone = itemRec.completed
        end

        if not isDone then
          allItemsDone = false
        end
      end

      for existingItemID, existingItemRec in pairs(qRec.items) do
        if not resolvedItemSet[existingItemID]
          and (existingItemRec.kills or 0) == 0
          and (existingItemRec.drops or 0) == 0 then
          qRec.items[existingItemID] = nil
        end
      end

      qRec.completed = allItemsDone
      if allItemsDone and not qRec.completedAt then
        qRec.completedAt = now
      elseif not allItemsDone then
        qRec.completedAt = nil
      end
      if allItemsDone then
        if not qRec.completedLevel and playerLevel then
          qRec.completedLevel = playerLevel
        end
      else
        qRec.completedLevel = nil
      end
    end
  end

  for questID, qRec in pairs(charData.quests) do
    if qRec.active and not seenQuests[questID] then
      local hasSamples = false
      for _, ir in pairs(qRec.items or {}) do
        if (ir.kills or 0) > 0 or (ir.drops or 0) > 0 then
          hasSamples = true
          break
        end
      end
      if loggedQuests[questID] and not hasSamples then
        charData.quests[questID] = nil
      else
        qRec.active = false
        if qRec.completed then
          qRec.turnedIn = true
        end
      end
    end
    if charData.quests[questID] and (qRec.completed or qRec.turnedIn) and not qRec.completedLevel and playerLevel then
      qRec.completedLevel = playerLevel
    end
  end

  rebuildActiveIndexes()
  notifyUpdate()
end

---Reset active run when a quest is freshly accepted so repeatable or abandoned quests start clean.
---@param questID number
function Tracker.OnQuestAccepted(questID)
  if not Tracker.db or type(questID) ~= "number" then return end
  local charData = Tracker.db.chars[Tracker.charKey]
  local existing = charData.quests[questID]
  if existing and (not existing.active or existing.turnedIn or existing.completed) then
    charData.quests[questID] = nil
  end
  Tracker.ScanQuestLog()
end

---Mark a quest as turned in when removed/turned in.
---@param questID number
function Tracker.OnQuestTurnedIn(questID)
  if not Tracker.db or type(questID) ~= "number" then return end
  local playerLevel = syncCharMeta()
  local charData = Tracker.db.chars[Tracker.charKey]
  local qRec = charData.quests[questID]
  if qRec then
    qRec.active = false
    qRec.turnedIn = true
    qRec.completed = true
    if playerLevel then
      qRec.completedLevel = playerLevel
    end
    if not qRec.completedAt then
      qRec.completedAt = Tracker.deps.time()
    end
  end
  rebuildActiveIndexes()
  notifyUpdate()
end

---Update cached player level on PLAYER_LEVEL_UP.
---@param newLevel number?
function Tracker.OnPlayerLevelUp(newLevel)
  syncCharMeta(type(newLevel) == "number" and newLevel or nil)
  notifyUpdate()
end

---Record one valid mob kill for matching active quest items.
---@param guid string
---@param npcID number
---@param extraItemID number?
function Tracker.RecordKill(guid, npcID, extraItemID)
  if not guid or not npcID or Tracker.countedKillGUIDs[guid] then
    return
  end

  local targets = {}
  local npcEntries = Tracker.activeNpcIndex[npcID]
  if npcEntries then
    for _, entry in ipairs(npcEntries) do
      targets[#targets + 1] = entry
    end
  end

  if extraItemID and Tracker.activeItemIndex[extraItemID] then
    for _, entry in ipairs(Tracker.activeItemIndex[extraItemID]) do
      local already = false
      for _, t in ipairs(targets) do
        if t.questID == entry.questID and t.itemID == extraItemID then
          already = true
          break
        end
      end
      if not already then
        targets[#targets + 1] = {
          questID = entry.questID,
          itemID = extraItemID,
          qRec = entry.qRec,
          itemRec = entry.itemRec,
        }
      end
    end
  end

  if #targets == 0 then
    return
  end

  trackSessionGuid(Tracker.countedKillGUIDs, "countedKillCount", guid)

  local charData = Tracker.db.chars[Tracker.charKey]
  local incrementedLifetimeItem = {}
  local incrementedQuestItem = {}

  for _, target in ipairs(targets) do
    local itemID = target.itemID
    local qKey = tostring(target.questID) .. ":" .. tostring(itemID)
    if not incrementedQuestItem[qKey] then
      incrementedQuestItem[qKey] = true
      target.itemRec.kills = (target.itemRec.kills or 0) + 1
      local npcBucket = ensureItemNpcBucket(target.itemRec, npcID)
      npcBucket.kills = npcBucket.kills + 1
    end

    if not incrementedLifetimeItem[itemID] then
      incrementedLifetimeItem[itemID] = true
      local lifeBucket = ensureNpcDropBucket(charData, itemID, npcID)
      lifeBucket.kills = lifeBucket.kills + 1
    end
  end

  notifyUpdate()
end

---Record one personal drop from loot window for an active quest item.
---@param guid string
---@param npcID number
---@param itemID number
---@param quantity number
function Tracker.RecordDrop(guid, npcID, itemID, quantity)
  if not guid or not npcID or not itemID then return end
  local itemEntries = Tracker.activeItemIndex[itemID]
  if not itemEntries or #itemEntries == 0 then return end

  if not Tracker.countedKillGUIDs[guid] then
    Tracker.RecordKill(guid, npcID, itemID)
  end

  local dedupKey = tostring(guid) .. ":" .. tostring(itemID)
  if Tracker.seenLootItemForGUID[dedupKey] then
    return
  end
  trackSessionGuid(Tracker.seenLootItemForGUID, "seenLootCount", dedupKey)

  local qty = (type(quantity) == "number" and quantity > 0) and quantity or 1
  local charData = Tracker.db.chars[Tracker.charKey]

  local lifeBucket = ensureNpcDropBucket(charData, itemID, npcID)
  lifeBucket.drops = lifeBucket.drops + 1
  lifeBucket.qty = lifeBucket.qty + qty

  for _, entry in ipairs(itemEntries) do
    local itemRec = entry.itemRec
    itemRec.drops = (itemRec.drops or 0) + 1
    itemRec.qty = (itemRec.qty or 0) + qty
    local npcBucket = ensureItemNpcBucket(itemRec, npcID)
    npcBucket.drops = npcBucket.drops + 1
    npcBucket.qty = npcBucket.qty + qty
  end

  notifyUpdate()
end

---Inspect a visible unit token (target, mouseover, nameplateN) to track engagement and deaths without CLEU.
---@param unit string?
function Tracker.OnUnitState(unit)
  if not Tracker.db or type(unit) ~= "string" then return end
  local Compat = Tracker.deps.Compat
  if Compat.IsSecret(unit) then return end

  if not Tracker.deps.UnitExists(unit) then return end
  if Tracker.deps.UnitIsPlayer(unit) or Tracker.deps.UnitPlayerControlled(unit) then return end

  local guid = Tracker.deps.UnitGUID(unit)
  if not guid or Compat.IsSecret(guid) then return end

  local npcID = Compat.ParseNpcIdFromGUID(guid)
  if not npcID or not Tracker.activeNpcIndex[npcID] then return end

  local tapDenied = Tracker.deps.UnitIsTapDenied(unit)
  if Compat.IsSecret(tapDenied) then return end

  local isDead = Tracker.deps.UnitIsDead(unit)
  if Compat.IsSecret(isDead) then return end

  if not isDead then
    if tapDenied then return end
    local threat = Tracker.deps.UnitThreatSituation("player", unit)
    local hasThreat = (not Compat.IsSecret(threat)) and threat ~= nil
    local unitCombat = Tracker.deps.UnitAffectingCombat(unit)
    local playerCombat = Tracker.deps.UnitAffectingCombat("player")
    if Compat.IsSecret(unitCombat) or Compat.IsSecret(playerCombat) then return end

    if hasThreat or (unit == "target" and playerCombat and unitCombat) then
      trackSessionGuid(Tracker.engagedGUIDs, "engagedCount", guid)
    end
    return
  end

  if not Tracker.countedKillGUIDs[guid] then
    local playerCombat = Tracker.deps.UnitAffectingCombat("player")
    local targetInCombat = (unit == "target") and (not tapDenied) and (not Compat.IsSecret(playerCombat)) and playerCombat
    if Tracker.engagedGUIDs[guid] or targetInCombat then
      Tracker.RecordKill(guid, npcID)
    end
  end
end

---Handle COMBAT_LOG_EVENT_UNFILTERED.
function Tracker.OnCombatLogEvent(...)
  if not Tracker.db then return end
  local Compat = Tracker.deps.Compat
  local _, subEvent, _, sourceGUID, _, sourceFlags, _, destGUID = ...
  if not subEvent then
    _, subEvent, _, sourceGUID, _, sourceFlags, _, destGUID = Tracker.deps.CombatLogGetCurrentEventInfo()
  end

  if Compat.IsSecret(subEvent) or Compat.IsSecret(sourceGUID) or Compat.IsSecret(destGUID) then
    return
  end
  if type(subEvent) ~= "string" or type(destGUID) ~= "string" then
    return
  end

  local playerGUID = Tracker.deps.UnitGUID("player")
  local petGUID = Tracker.deps.UnitGUID("pet")
  local isMine = (sourceGUID ~= nil and (sourceGUID == playerGUID or (petGUID and sourceGUID == petGUID)))
    or hasFlag(sourceFlags, AFFILIATION_MINE)

  if COMBAT_ENGAGE_EVENTS[subEvent] then
    if isMine then
      local npcID = Compat.ParseNpcIdFromGUID(destGUID)
      if npcID and Tracker.activeNpcIndex[npcID] then
        trackSessionGuid(Tracker.engagedGUIDs, "engagedCount", destGUID)
      end
    end
    return
  end

  if subEvent == "UNIT_DIED" or subEvent == "PARTY_KILL" then
    if subEvent == "PARTY_KILL" and isMine then
      local npcID = Compat.ParseNpcIdFromGUID(destGUID)
      if npcID and Tracker.activeNpcIndex[npcID] then
        trackSessionGuid(Tracker.engagedGUIDs, "engagedCount", destGUID)
      end
    end
    if Tracker.engagedGUIDs[destGUID] and not Tracker.countedKillGUIDs[destGUID] then
      local npcID = Compat.ParseNpcIdFromGUID(destGUID)
      if npcID and Tracker.activeNpcIndex[npcID] then
        Tracker.RecordKill(destGUID, npcID)
      end
    end
  end
end

---Handle LOOT_READY using only the player's own loot slots and source GUIDs.
function Tracker.OnLootReady()
  if not Tracker.db then return end
  local Compat = Tracker.deps.Compat
  local numItems = Tracker.deps.GetNumLootItems()
  if not numItems or numItems <= 0 then
    return
  end

  local lootedAnyMob = {}

  -- Pass 1: record kills for any corpse GUID opened by the player that belongs to an active quest NPC
  for slot = 1, numItems do
    local sources = { Tracker.deps.GetLootSourceInfo(slot) }
    local link = Tracker.deps.GetLootSlotLink(slot)
    local itemID = Compat.ParseItemIdFromLink(link)
    local relevantItem = itemID and Tracker.activeItemIndex[itemID] ~= nil

    for i = 1, #sources, 2 do
      local guid = sources[i]
      local npcID = Compat.ParseNpcIdFromGUID(guid)
      if guid and npcID and not lootedAnyMob[guid] then
        if Tracker.activeNpcIndex[npcID] or relevantItem then
          lootedAnyMob[guid] = true
          if not Tracker.countedKillGUIDs[guid] then
            Tracker.RecordKill(guid, npcID, relevantItem and itemID or nil)
          end
        end
      end
    end
  end

  -- Pass 2: record drops for active quest items
  for slot = 1, numItems do
    local link = Tracker.deps.GetLootSlotLink(slot)
    local itemID = Compat.ParseItemIdFromLink(link)
    if itemID and Tracker.activeItemIndex[itemID] then
      local _, _, slotQty = Tracker.deps.GetLootSlotInfo(slot)
      local sources = { Tracker.deps.GetLootSourceInfo(slot) }
      if #sources >= 2 then
        for i = 1, #sources, 2 do
          local guid = sources[i]
          local srcQty = sources[i + 1]
          local npcID = Compat.ParseNpcIdFromGUID(guid)
          if guid and npcID then
            Tracker.RecordDrop(guid, npcID, itemID, srcQty or slotQty or 1)
          end
        end
      elseif Tracker.deps.UnitIsDead("target") then
        local targetGUID = Tracker.deps.UnitGUID("target")
        local npcID = Compat.ParseNpcIdFromGUID(targetGUID)
        if targetGUID and npcID then
          Tracker.RecordDrop(targetGUID, npcID, itemID, slotQty or 1)
        end
      end
    end
  end
end

---Reset all stored records for the current character.
function Tracker.ResetCurrentCharacter()
  if not Tracker.db then return end
  Tracker.db.chars[Tracker.charKey] = {
    drops = {},
    quests = {},
  }
  Tracker.ScanQuestLog()
end

---Return zone-grouped quest list for UI ("active" or "history").
---@param mode "active"|"history"
---@return table[] zones
function Tracker.GetQuestTree(mode)
  local zonesMap = {}
  local zoneList = {}
  local charData = Tracker.db.chars[Tracker.charKey]

  for questID, qRec in pairs(charData.quests) do
    local include = (mode == "active" and qRec.active)
      or (mode == "history" and not qRec.active)
    if include then
      local zoneName = qRec.zone or Tracker.deps.L["UNKNOWN_ZONE"]
      if not zonesMap[zoneName] then
        local z = { zone = zoneName, quests = {} }
        zonesMap[zoneName] = z
        zoneList[#zoneList + 1] = z
      end

      -- Summarize first/total item progress for tree label
      local totalCur, totalReq = 0, 0
      for _, itemRec in pairs(qRec.items or {}) do
        totalCur = totalCur + (itemRec.currentCount or 0)
        totalReq = totalReq + (itemRec.requiredCount or 0)
      end

      zonesMap[zoneName].quests[#zonesMap[zoneName].quests + 1] = {
        questID = questID,
        title = qRec.title,
        level = qRec.level or 0,
        completed = qRec.completed == true,
        turnedIn = qRec.turnedIn == true,
        active = qRec.active == true,
        totalCur = totalCur,
        totalReq = totalReq,
      }
    end
  end

  table.sort(zoneList, function(a, b) return a.zone < b.zone end)
  for _, z in ipairs(zoneList) do
    table.sort(z.quests, function(a, b)
      if a.level ~= b.level then return a.level < b.level end
      return (a.title or "") < (b.title or "")
    end)
  end

  return zoneList
end

---Build full current-character, other-characters, and account-total statistics for a quest.
---@param questID number
---@return table? view
function Tracker.GetQuestStatsView(questID)
  local charData = Tracker.db.chars[Tracker.charKey]
  local qRec = charData.quests[questID]
  if not qRec then return nil end

  local Compat = Tracker.deps.Compat
  local L = Tracker.deps.L
  local itemsView = {}

  for itemID, itemRec in pairs(qRec.items or {}) do
    local myLifeKills, myLifeDrops = 0, 0
    local myDropsTable = charData.drops[itemID] or {}
    for _, bucket in pairs(myDropsTable) do
      myLifeKills = myLifeKills + (bucket.kills or 0)
      myLifeDrops = myLifeDrops + (bucket.drops or 0)
    end

    local othersKills, othersDrops = 0, 0
    local otherChars = {}
    local npcMap = {}

    local function getOrCreateNpcRow(npcID)
      if not npcMap[npcID] then
        npcMap[npcID] = {
          npcID = npcID,
          npcName = Compat.GetNpcName(npcID) or string.format(L["UNKNOWN_NPC"], npcID),
          mineKills = 0,
          mineDrops = 0,
          othersKills = 0,
          othersDrops = 0,
          totalKills = 0,
          totalDrops = 0,
        }
      end
      return npcMap[npcID]
    end

    for npcID, bucket in pairs(myDropsTable) do
      local row = getOrCreateNpcRow(npcID)
      row.mineKills = bucket.kills or 0
      row.mineDrops = bucket.drops or 0
      if bucket.name and row.npcName:match("^NPC #") then
        row.npcName = bucket.name
      end
    end

    for otherKey, otherData in pairs(Tracker.db.chars) do
      if otherKey ~= Tracker.charKey then
        local otherQuest = otherData.quests and otherData.quests[questID]
        local otherItemOnQuest = otherQuest and otherQuest.items and otherQuest.items[itemID]
        local otherDropsTable = otherData.drops and otherData.drops[itemID]

        local oKills, oDrops = 0, 0
        if otherDropsTable then
          for npcID, bucket in pairs(otherDropsTable) do
            local k = bucket.kills or 0
            local d = bucket.drops or 0
            oKills = oKills + k
            oDrops = oDrops + d
            local row = getOrCreateNpcRow(npcID)
            row.othersKills = row.othersKills + k
            row.othersDrops = row.othersDrops + d
          end
        end

        othersKills = othersKills + oKills
        othersDrops = othersDrops + oDrops

        if otherItemOnQuest or oKills > 0 then
          otherChars[#otherChars + 1] = {
            charKey = otherKey,
            currentCount = otherItemOnQuest and otherItemOnQuest.currentCount or 0,
            requiredCount = otherItemOnQuest and otherItemOnQuest.requiredCount or itemRec.requiredCount or 0,
            completed = otherItemOnQuest and otherItemOnQuest.completed or false,
            kills = oKills,
            drops = oDrops,
            rate = formatPercent(oDrops, oKills),
          }
        end
      end
    end

    table.sort(otherChars, function(a, b) return a.charKey < b.charKey end)

    -- Include known QuestieDB droppers even if not yet killed
    local dbDroppers = Compat.GetItemNpcDrops(itemID)
    if type(dbDroppers) == "table" then
      for _, npcID in ipairs(dbDroppers) do
        getOrCreateNpcRow(npcID)
      end
    end

    local npcRows = {}
    for _, row in pairs(npcMap) do
      row.totalKills = row.mineKills + row.othersKills
      row.totalDrops = row.mineDrops + row.othersDrops
      row.mineRate = formatPercent(row.mineDrops, row.mineKills)
      row.othersRate = formatPercent(row.othersDrops, row.othersKills)
      row.totalRate = formatPercent(row.totalDrops, row.totalKills)
      npcRows[#npcRows + 1] = row
    end

    table.sort(npcRows, function(a, b)
      if (a.totalKills > 0) ~= (b.totalKills > 0) then
        return a.totalKills > 0
      end
      if a.totalKills ~= b.totalKills then
        return a.totalKills > b.totalKills
      end
      return a.npcID < b.npcID
    end)

    local totalKills = myLifeKills + othersKills
    local totalDrops = myLifeDrops + othersDrops

    itemsView[#itemsView + 1] = {
      itemID = itemID,
      name = itemRec.name or Compat.GetItemName(itemID) or string.format(L["UNKNOWN_ITEM"], itemID),
      icon = Compat.GetItemIcon(itemID),
      mine = {
        currentCount = itemRec.currentCount or 0,
        requiredCount = itemRec.requiredCount or 0,
        startCount = itemRec.startCount or 0,
        runKills = itemRec.kills or 0,
        runDrops = itemRec.drops or 0,
        runRate = formatPercent(itemRec.drops or 0, itemRec.kills or 0),
        kills = myLifeKills,
        drops = myLifeDrops,
        rate = formatPercent(myLifeDrops, myLifeKills),
        completed = itemRec.completed == true,
      },
      others = {
        chars = otherChars,
        kills = othersKills,
        drops = othersDrops,
        rate = formatPercent(othersDrops, othersKills),
      },
      total = {
        kills = totalKills,
        drops = totalDrops,
        rate = formatPercent(totalDrops, totalKills),
      },
      npcs = npcRows,
    }
  end

  table.sort(itemsView, function(a, b) return a.itemID < b.itemID end)

  local questTotalKills, questTotalDrops = 0, 0
  for _, iv in ipairs(itemsView) do
    questTotalKills = questTotalKills + (iv.total.kills or 0)
    questTotalDrops = questTotalDrops + (iv.total.drops or 0)
  end

  local charRecords = {}
  for cKey, cData in pairs(Tracker.db.chars) do
    local cq = cData.quests and cData.quests[questID]
    if cq then
      local meta = cData.meta or {}
      local curSum, reqSum = 0, 0
      local cKills, cDrops = 0, 0
      for itemID, ir in pairs(cq.items or {}) do
        curSum = curSum + (ir.currentCount or 0)
        reqSum = reqSum + (ir.requiredCount or 0)

        local lifeDrops = cData.drops and cData.drops[itemID]
        if lifeDrops then
          for _, bucket in pairs(lifeDrops) do
            cKills = cKills + (bucket.kills or 0)
            cDrops = cDrops + (bucket.drops or 0)
          end
        else
          cKills = cKills + (ir.kills or 0)
          cDrops = cDrops + (ir.drops or 0)
        end
      end

      local statusCode = "inactive"
      if cq.turnedIn then
        statusCode = "turnedIn"
      elseif cq.completed then
        statusCode = "completed"
      elseif cq.active then
        statusCode = "active"
      end

      local fallbackName = cKey:match("^([^-]+)") or cKey
      charRecords[#charRecords + 1] = {
        charKey = cKey,
        name = meta.name or fallbackName,
        race = meta.race or L["NO_DATA"],
        class = meta.class or L["NO_DATA"],
        classFile = meta.classFile,
        completedLevel = cq.completedLevel,
        statusCode = statusCode,
        currentCount = curSum,
        requiredCount = reqSum,
        kills = cKills,
        drops = cDrops,
        rate = formatPercent(cDrops, cKills),
        isCurrent = (cKey == Tracker.charKey),
      }
    end
  end

  local statusOrder = { turnedIn = 1, completed = 2, active = 3, inactive = 4 }
  table.sort(charRecords, function(a, b)
    if a.isCurrent ~= b.isCurrent then
      return a.isCurrent
    end
    local sa = statusOrder[a.statusCode] or 9
    local sb = statusOrder[b.statusCode] or 9
    if sa ~= sb then
      return sa < sb
    end
    return a.charKey < b.charKey
  end)

  return {
    questID = questID,
    title = qRec.title,
    zone = qRec.zone,
    level = qRec.level or 0,
    active = qRec.active == true,
    completed = qRec.completed == true,
    turnedIn = qRec.turnedIn == true,
    totalKills = questTotalKills,
    totalDrops = questTotalDrops,
    totalRate = formatPercent(questTotalDrops, questTotalKills),
    items = itemsView,
    charRecords = charRecords,
  }
end

---Return tooltip drop lines for a hovered NPC ID (active quest items first, plus any recorded items).
---@param npcID number
---@return table[] lines
function Tracker.GetNpcTooltipStats(npcID)
  if not Tracker.db or not npcID then return {} end
  local charData = Tracker.db.chars[Tracker.charKey]
  local Compat = Tracker.deps.Compat
  local L = Tracker.deps.L

  local seenItems = {}
  local orderedItems = {}

  -- Active quest items dropped by this NPC first
  local activeList = Tracker.activeNpcIndex[npcID]
  if activeList then
    for _, entry in ipairs(activeList) do
      if not seenItems[entry.itemID] then
        seenItems[entry.itemID] = true
        orderedItems[#orderedItems + 1] = { itemID = entry.itemID, isActive = true }
      end
    end
  end

  -- Also include any historically recorded items from this NPC
  for _, cData in pairs(Tracker.db.chars) do
    for itemID, npcMap in pairs(cData.drops or {}) do
      if npcMap[npcID] and npcMap[npcID].kills > 0 and not seenItems[itemID] then
        seenItems[itemID] = true
        orderedItems[#orderedItems + 1] = { itemID = itemID, isActive = false }
      end
    end
  end

  local out = {}
  for _, entry in ipairs(orderedItems) do
    local itemID = entry.itemID
    local myBucket = charData.drops[itemID] and charData.drops[itemID][npcID]
    local myKills = myBucket and myBucket.kills or 0
    local myDrops = myBucket and myBucket.drops or 0

    local totalKills, totalDrops = 0, 0
    for _, cData in pairs(Tracker.db.chars) do
      local b = cData.drops and cData.drops[itemID] and cData.drops[itemID][npcID]
      if b then
        totalKills = totalKills + (b.kills or 0)
        totalDrops = totalDrops + (b.drops or 0)
      end
    end

    if entry.isActive or totalKills > 0 then
      out[#out + 1] = {
        itemID = itemID,
        itemName = Compat.GetItemName(itemID) or string.format(L["UNKNOWN_ITEM"], itemID),
        isActive = entry.isActive,
        mineKills = myKills,
        mineDrops = myDrops,
        mineRate = formatPercent(myDrops, myKills),
        totalKills = totalKills,
        totalDrops = totalDrops,
        totalRate = formatPercent(totalDrops, totalKills),
      }
    end
  end

  return out
end
