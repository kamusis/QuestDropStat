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

local NON_KILL_LOOT_SPELL_IDS = {
  -- Skinning
  [8613] = true, [8617] = true, [8618] = true, [10768] = true,
  [32678] = true, [50305] = true, [74522] = true, [102216] = true,
  [158756] = true, [194174] = true,
  -- Herb Gathering
  [2366] = true, [2368] = true, [3570] = true, [11993] = true,
  [28695] = true, [50300] = true, [74519] = true, [110413] = true,
  -- Mining
  [2575] = true, [2576] = true, [3564] = true, [10248] = true,
  [29354] = true, [50310] = true, [74517] = true, [102161] = true,
  -- Corpse Salvage (Engineering), Pick Lock, Fishing
  [49383] = true, [1804] = true,
  [7620] = true, [7731] = true, [7732] = true, [18248] = true,
  [33095] = true, [51294] = true, [131474] = true,
}

local NON_KILL_LOOT_BASE_IDS = { 8613, 2366, 2575, 1804 }
local nonKillLootNamesCache = nil

---Resolve localized spell name across Classic Era / Forever / Retail APIs.
---@param spellID number
---@return string?
local function resolveSpellName(spellID)
  if type(spellID) ~= "number" then return nil end
  if _G.C_Spell and _G.C_Spell.GetSpellName then
    local name = _G.C_Spell.GetSpellName(spellID)
    if type(name) == "string" and name ~= "" then return name end
  end
  if _G.C_Spell and _G.C_Spell.GetSpellInfo then
    local info = _G.C_Spell.GetSpellInfo(spellID)
    if type(info) == "table" and type(info.name) == "string" and info.name ~= "" then
      return info.name
    end
  end
  if _G.GetSpellInfo then
    local name = _G.GetSpellInfo(spellID)
    if type(name) == "string" and name ~= "" then return name end
  end
  return nil
end

---Return true when spellID corresponds to Skinning or another gathering/non-kill loot cast.
---@param spellID number?
---@return boolean
local function isNonKillLootSpell(spellID)
  local Compat = Tracker.deps and Tracker.deps.Compat
  if Compat and Compat.IsSecret and Compat.IsSecret(spellID) then
    return false
  end
  if type(spellID) ~= "number" then
    return false
  end
  if NON_KILL_LOOT_SPELL_IDS[spellID] then
    return true
  end
  if not nonKillLootNamesCache then
    nonKillLootNamesCache = {}
    for _, baseID in ipairs(NON_KILL_LOOT_BASE_IDS) do
      local baseName = resolveSpellName(baseID)
      if baseName then
        nonKillLootNamesCache[baseName] = true
      end
    end
  end
  local name = resolveSpellName(spellID)
  return name ~= nil and nonKillLootNamesCache[name] == true
end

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
    IsFishingLoot = function()
      return _G.IsFishingLoot and _G.IsFishingLoot() or false
    end,
  }
end

local function isEmptyRealmKey(key)
  return type(key) == "string" and key:match("%-$") ~= nil
end

local function mergeCharBuckets(dst, src)
  if not dst or not src or dst == src then return end
  dst.drops = dst.drops or {}
  dst.quests = dst.quests or {}

  for itemID, npcMap in pairs(src.drops or {}) do
    dst.drops[itemID] = dst.drops[itemID] or {}
    for npcID, sb in pairs(npcMap) do
      local dbucket = dst.drops[itemID][npcID]
      if not dbucket then
        dst.drops[itemID][npcID] = {
          kills = sb.kills or 0,
          drops = sb.drops or 0,
          qty = sb.qty or 0,
          name = sb.name,
        }
      else
        dbucket.kills = (dbucket.kills or 0) + (sb.kills or 0)
        dbucket.drops = (dbucket.drops or 0) + (sb.drops or 0)
        dbucket.qty = (dbucket.qty or 0) + (sb.qty or 0)
        if not dbucket.name and sb.name then
          dbucket.name = sb.name
        end
      end
    end
  end

  for questID, sq in pairs(src.quests or {}) do
    local dq = dst.quests[questID]
    if not dq then
      dst.quests[questID] = sq
    else
      dq.title = dq.title or sq.title
      dq.zone = dq.zone or sq.zone
      if (sq.level or 0) > (dq.level or 0) then
        dq.level = sq.level
      end
      dq.active = dq.active or sq.active
      dq.completed = dq.completed or sq.completed
      dq.turnedIn = dq.turnedIn or sq.turnedIn
      if sq.firstSeenAt and (not dq.firstSeenAt or sq.firstSeenAt < dq.firstSeenAt) then
        dq.firstSeenAt = sq.firstSeenAt
      end
      dq.completedAt = dq.completedAt or sq.completedAt
      dq.completedLevel = dq.completedLevel or sq.completedLevel
      dq.items = dq.items or {}

      for itemID, si in pairs(sq.items or {}) do
        local di = dq.items[itemID]
        if not di then
          dq.items[itemID] = si
        else
          di.name = di.name or si.name
          di.startCount = math.min(di.startCount or 0, si.startCount or 0)
          di.currentCount = math.max(di.currentCount or 0, si.currentCount or 0)
          di.requiredCount = math.max(di.requiredCount or 0, si.requiredCount or 0)
          di.kills = (di.kills or 0) + (si.kills or 0)
          di.drops = (di.drops or 0) + (si.drops or 0)
          di.qty = (di.qty or 0) + (si.qty or 0)
          di.completed = di.completed or si.completed
          di.announced = di.announced or si.announced
          di.byNpc = di.byNpc or {}
          for npcID, snb in pairs(si.byNpc or {}) do
            local dnb = di.byNpc[npcID]
            if not dnb then
              di.byNpc[npcID] = snb
            else
              dnb.kills = (dnb.kills or 0) + (snb.kills or 0)
              dnb.drops = (dnb.drops or 0) + (snb.drops or 0)
              dnb.qty = (dnb.qty or 0) + (snb.qty or 0)
            end
          end
        end
      end
    end
  end
end

local function isSameLegacyChar(meta, key, bucket)
  local bm = bucket and bucket.meta
  if not bm or not meta or not meta.name or bm.name ~= meta.name then
    return false
  end
  if meta.race and bm.race and bm.race ~= meta.race then
    return false
  end
  if meta.class and bm.class and bm.class ~= meta.class then
    return false
  end
  return isEmptyRealmKey(key) or true
end

local function scoreCharBucket(bucket)
  if type(bucket) ~= "table" then return 0 end
  local questCount = 0
  for _ in pairs(bucket.quests or {}) do
    questCount = questCount + 1
  end
  local dropCount = 0
  for _ in pairs(bucket.drops or {}) do
    dropCount = dropCount + 1
  end
  return questCount * 1000 + dropCount
end

local function resolveCharKey(db, rawKey, meta)
  local matchedKeys = {}
  local canonicalKey = nil
  local canonicalScore = -1

  for k, bucket in pairs(db.chars) do
    local bm = bucket and bucket.meta
    local sameByGuid = meta and meta.guid and bm and bm.guid and bm.guid == meta.guid
    local sameLegacy = (not (meta and meta.guid and bm and bm.guid))
      and (isEmptyRealmKey(rawKey) or isEmptyRealmKey(k))
      and isSameLegacyChar(meta, k, bucket)

    if sameByGuid or sameLegacy or k == rawKey then
      matchedKeys[#matchedKeys + 1] = k
      if not isEmptyRealmKey(k) then
        local score = scoreCharBucket(bucket)
        if not canonicalKey or score > canonicalScore or (score == canonicalScore and k < canonicalKey) then
          canonicalKey = k
          canonicalScore = score
        end
      end
    end
  end

  if not isEmptyRealmKey(rawKey) then
    canonicalKey = rawKey
  elseif not canonicalKey then
    canonicalKey = rawKey
  end

  db.chars[canonicalKey] = db.chars[canonicalKey] or {
    drops = {},
    quests = {},
  }
  local target = db.chars[canonicalKey]
  for _, k in ipairs(matchedKeys) do
    if k ~= canonicalKey and db.chars[k] then
      mergeCharBuckets(target, db.chars[k])
      db.chars[k] = nil
    end
  end

  return canonicalKey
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
  if Tracker.db.onScreenEnabled == nil then
    Tracker.db.onScreenEnabled = true
  end
  if Tracker.db.onScreenLocked == nil then
    Tracker.db.onScreenLocked = true
  end

  local meta = Compat.GetCharacterMeta and Compat.GetCharacterMeta() or {}
  local rawKey = charKey or Compat.GetCharacterKey()
  Tracker.charKey = resolveCharKey(Tracker.db, rawKey, meta)

  local charData = Tracker.db.chars[Tracker.charKey]
  charData.drops = charData.drops or {}
  charData.quests = charData.quests or {}
  charData.meta = charData.meta or {}
  for k, v in pairs(meta) do
    if v ~= nil then
      charData.meta[k] = v
    end
  end

  Tracker.engagedGUIDs = {}
  Tracker.engagedCount = 0
  Tracker.countedKillGUIDs = {}
  Tracker.countedKillCount = 0
  Tracker.seenLootItemForGUID = {}
  Tracker.seenLootCount = 0
  Tracker.recentLootQty = {}
  Tracker.lastKilledMob = nil
  Tracker.lastLootCapture = nil
  Tracker.lastHudContext = nil
  Tracker.recentCompletedHud = nil
  Tracker.activeGatherCast = nil
  Tracker.lastGatherLoot = nil
  Tracker.chatLootSeq = 0

  Tracker.activeNpcIndex = {}
  Tracker.activeItemIndex = {}
  Tracker.activeItemNameIndex = {}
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

local function formatSummaryText(qRec, itemRec, fullKey, partialKey)
  local L = Tracker.deps.L
  local pct = formatPercent(itemRec.drops, itemRec.kills)
  local template = (itemRec.startCount and itemRec.startCount > 0)
    and L[partialKey]
    or L[fullKey]
  return string.format(
    template,
    qRec.title or ("#" .. tostring(qRec.questID)),
    itemRec.name or ("#" .. tostring(itemRec.itemID)),
    itemRec.currentCount or 0,
    itemRec.requiredCount or 0,
    itemRec.kills or 0,
    itemRec.drops or 0,
    pct
  )
end

local function announceItemCompletion(qRec, itemRec)
  local msg = formatSummaryText(qRec, itemRec, "COMPLETE_SUMMARY_FULL", "COMPLETE_SUMMARY_PARTIAL")
  Tracker.recentCompletedHud = {
    text = formatSummaryText(qRec, itemRec, "HUD_PROGRESS_FULL", "HUD_PROGRESS_PARTIAL"),
    time = Tracker.deps.time(),
  }
  Tracker.deps.print(msg)
end

local function rebuildActiveIndexes()
  local Compat = Tracker.deps.Compat
  local charData = Tracker.db.chars[Tracker.charKey]
  local npcIdx = {}
  local itemIdx = {}
  local itemNameIdx = {}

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

          if type(itemRec.name) == "string" and itemRec.name ~= "" then
            itemNameIdx[itemRec.name] = itemID
          end
          local dbItemName = Compat.GetItemName(itemID)
          if type(dbItemName) == "string" and dbItemName ~= "" then
            itemNameIdx[dbItemName] = itemID
          end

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
  Tracker.activeItemNameIndex = itemNameIdx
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

local function markQuestTurnedIn(qRec, playerLevel, overwriteLevel)
  qRec.active = false
  qRec.turnedIn = true
  qRec.completed = true
  if playerLevel and (overwriteLevel or not qRec.completedLevel) then
    qRec.completedLevel = playerLevel
  end
  if not qRec.completedAt then
    qRec.completedAt = Tracker.deps.time()
  end
  for _, itemRec in pairs(qRec.items or {}) do
    itemRec.completed = true
    if itemRec.requiredCount and itemRec.requiredCount > 0
      and (itemRec.currentCount or 0) < itemRec.requiredCount then
      itemRec.currentCount = itemRec.requiredCount
    end
    if not itemRec.announced and (itemRec.kills or 0) > 0 then
      itemRec.announced = true
      announceItemCompletion(qRec, itemRec)
    end
  end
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
      elseif qRec.completed or (Compat.IsQuestFlaggedCompleted and Compat.IsQuestFlaggedCompleted(questID)) then
        markQuestTurnedIn(qRec, playerLevel, false)
      else
        qRec.active = false
      end
    elseif not qRec.active and not qRec.turnedIn
      and Compat.IsQuestFlaggedCompleted and Compat.IsQuestFlaggedCompleted(questID) then
      markQuestTurnedIn(qRec, playerLevel, false)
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
    markQuestTurnedIn(qRec, playerLevel, true)
  end
  rebuildActiveIndexes()
  notifyUpdate()
end

---Handle QUEST_REMOVED which on Forever can fire before or instead of QUEST_TURNED_IN.
---@param questID number
function Tracker.OnQuestRemoved(questID)
  if not Tracker.db or type(questID) ~= "number" then return end
  local Compat = Tracker.deps.Compat
  if Compat.IsQuestFlaggedCompleted and Compat.IsQuestFlaggedCompleted(questID) then
    Tracker.OnQuestTurnedIn(questID)
    return
  end
  Tracker.ScanQuestLog()
end

---Update cached player level on PLAYER_LEVEL_UP.
---@param newLevel number?
function Tracker.OnPlayerLevelUp(newLevel)
  syncCharMeta(type(newLevel) == "number" and newLevel or nil)
  notifyUpdate()
end

---Manually set completion level for a recorded quest on the current character.
---@param questID number
---@param level number
---@return boolean ok
function Tracker.SetQuestCompletedLevel(questID, level)
  if not Tracker.db or type(questID) ~= "number" or type(level) ~= "number" or level <= 0 then
    return false
  end
  local charData = Tracker.db.chars[Tracker.charKey]
  local qRec = charData and charData.quests and charData.quests[questID]
  if not qRec then
    return false
  end
  qRec.completedLevel = level
  notifyUpdate()
  return true
end

---Manually adjust recorded drops for a quest item (e.g. to backfill a missed drop).
---@param questID number
---@param itemID number
---@param delta number?
---@param npcID number?
---@return boolean ok
function Tracker.AdjustItemDrops(questID, itemID, delta, npcID)
  if not Tracker.db or type(questID) ~= "number" or type(itemID) ~= "number" then
    return false
  end
  local d = (type(delta) == "number" and delta ~= 0) and delta or 1
  local charData = Tracker.db.chars[Tracker.charKey]
  local qRec = charData and charData.quests and charData.quests[questID]
  local itemRec = qRec and qRec.items and qRec.items[itemID]
  if not itemRec then
    return false
  end

  local targetNpcID = npcID
  if not targetNpcID and itemRec.byNpc then
    local bestKills = -1
    for id, b in pairs(itemRec.byNpc) do
      if (b.kills or 0) > bestKills then
        bestKills = b.kills or 0
        targetNpcID = id
      end
    end
  end
  if not targetNpcID then
    local droppers = Tracker.deps.Compat.GetItemNpcDrops(itemID)
    if type(droppers) == "table" and droppers[1] then
      targetNpcID = droppers[1]
    end
  end
  if not targetNpcID then
    return false
  end

  itemRec.drops = math.max(0, (itemRec.drops or 0) + d)
  itemRec.qty = math.max(0, (itemRec.qty or 0) + d)

  local npcBucket = ensureItemNpcBucket(itemRec, targetNpcID)
  npcBucket.drops = math.max(0, (npcBucket.drops or 0) + d)
  npcBucket.qty = math.max(0, (npcBucket.qty or 0) + d)

  local lifeBucket = ensureNpcDropBucket(charData, itemID, targetNpcID)
  lifeBucket.drops = math.max(0, (lifeBucket.drops or 0) + d)
  lifeBucket.qty = math.max(0, (lifeBucket.qty or 0) + d)

  notifyUpdate()
  return true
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
  local now = Tracker.deps.time()
  Tracker.lastKilledMob = {
    guid = guid,
    npcID = npcID,
    time = now,
  }
  Tracker.lastHudContext = {
    npcID = npcID,
    time = now,
  }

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

  local now = Tracker.deps.time()
  Tracker.lastHudContext = {
    npcID = npcID,
    time = now,
  }
  local recent = Tracker.recentLootQty[itemID]
  if not recent or (now - recent.time) > 3 then
    Tracker.recentLootQty[itemID] = { qty = qty, time = now }
  else
    recent.qty = recent.qty + qty
    recent.time = now
  end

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
      Tracker.lastHudContext = {
        npcID = npcID,
        time = Tracker.deps.time(),
      }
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

local function resolveLootItemID(slot)
  local Compat = Tracker.deps.Compat
  local link = Tracker.deps.GetLootSlotLink(slot)
  local itemID = Compat.ParseItemIdFromLink(link)
  local _, lootName, slotQty = Tracker.deps.GetLootSlotInfo(slot)
  if not itemID and type(lootName) == "string" and not Compat.IsSecret(lootName) then
    itemID = Tracker.activeItemNameIndex[lootName]
  end
  return itemID, slotQty
end

local function resolveFallbackLootSource(now)
  local Compat = Tracker.deps.Compat
  for _, unit in ipairs({ "target", "mouseover" }) do
    if Tracker.deps.UnitIsDead(unit) then
      local tapDenied = Tracker.deps.UnitIsTapDenied(unit)
      if Compat.IsSecret(tapDenied) or not tapDenied then
        local unitGUID = Tracker.deps.UnitGUID(unit)
        local npcID = Compat.ParseNpcIdFromGUID(unitGUID)
        if unitGUID and npcID then
          return unitGUID, npcID
        end
      end
    end
  end
  if Tracker.lastKilledMob and (now - Tracker.lastKilledMob.time) <= 15 then
    return Tracker.lastKilledMob.guid, Tracker.lastKilledMob.npcID
  end
  return nil, nil
end

local function buildLootSelfPattern(fmt)
  if type(fmt) ~= "string" or fmt == "" then return nil end
  local escaped = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
  escaped = escaped:gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)")
  return "^" .. escaped .. "$"
end

local function parseSelfLootMessage(msg)
  local Compat = Tracker.deps.Compat
  if type(msg) ~= "string" or Compat.IsSecret(msg) then return nil, 0 end

  local matched = false
  local qty = 1

  local patMulti = buildLootSelfPattern(_G.LOOT_ITEM_SELF_MULTIPLE)
  local patSingle = buildLootSelfPattern(_G.LOOT_ITEM_SELF)
  if patMulti then
    local _, qStr = msg:match(patMulti)
    if qStr then
      matched = true
      qty = tonumber(qStr) or 1
    end
  end
  if not matched and patSingle and msg:match(patSingle) then
    matched = true
  end

  -- Fallback for offline unit tests or clients missing LOOT_ITEM_SELF globals
  if not matched and not _G.LOOT_ITEM_SELF then
    if msg:find("^你获得了物品") or msg:find("^你拾取了物品") or msg:find("^You receive loot:") then
      matched = true
      local qStr = msg:match("|r%s*[xX×](%d+)")
      if qStr then qty = tonumber(qStr) or 1 end
    end
  end

  if not matched then return nil, 0 end
  local itemID = Compat.ParseItemIdFromLink(msg)
  return itemID, qty
end

---Return true when the current loot window is caused by Skinning, Fishing, or other gathering rather than a kill.
---@param now number
---@return boolean
local function isNonKillLootActive(now)
  local Compat = Tracker.deps.Compat
  local fishing = Tracker.deps.IsFishingLoot and Tracker.deps.IsFishingLoot()
  if not Compat.IsSecret(fishing) and fishing == true then
    return true
  end
  if Tracker.lastGatherLoot and (now - Tracker.lastGatherLoot.time) <= 2 then
    return true
  end
  if Tracker.activeGatherCast and (now - Tracker.activeGatherCast.time) <= 5 then
    return true
  end
  return false
end

---Return true when a visible unit matching guid is tap-denied (killed/tagged by someone else).
---@param guid string
---@return boolean
local function isTapDeniedLootGUID(guid)
  local Compat = Tracker.deps.Compat
  for _, unit in ipairs({ "target", "mouseover" }) do
    if Tracker.deps.UnitExists(unit) then
      local unitGUID = Tracker.deps.UnitGUID(unit)
      if unitGUID and not Compat.IsSecret(unitGUID) and unitGUID == guid then
        local tapDenied = Tracker.deps.UnitIsTapDenied(unit)
        if not Compat.IsSecret(tapDenied) and tapDenied == true then
          return true
        end
      end
    end
  end
  return false
end

---Track start of a player gathering/skinning cast so upcoming LOOT_READY is not counted as a kill.
---@param spellID number?
function Tracker.OnPlayerSpellcastStart(spellID)
  if not Tracker.db then return end
  if isNonKillLootSpell(spellID) then
    Tracker.activeGatherCast = {
      spellID = spellID,
      time = Tracker.deps.time(),
    }
  else
    Tracker.activeGatherCast = nil
  end
end

---Track completion of a player gathering/skinning cast immediately before loot opens.
---@param spellID number?
function Tracker.OnPlayerSpellcastSucceeded(spellID)
  if not Tracker.db then return end
  if isNonKillLootSpell(spellID) then
    Tracker.lastGatherLoot = {
      spellID = spellID,
      time = Tracker.deps.time(),
    }
    Tracker.activeGatherCast = nil
  else
    Tracker.activeGatherCast = nil
  end
end

---Clear pending gathering cast tracking if the cast was cancelled or interrupted.
---@param spellID number?
function Tracker.OnPlayerSpellcastFailed(spellID)
  if not Tracker.db or not Tracker.activeGatherCast then return end
  local Compat = Tracker.deps.Compat
  if spellID == nil or (not Compat.IsSecret(spellID) and Tracker.activeGatherCast.spellID == spellID) then
    Tracker.activeGatherCast = nil
  end
end

---Reset active gathering loot markers once the loot window closes.
function Tracker.OnLootClosed()
  Tracker.lastGatherLoot = nil
  Tracker.activeGatherCast = nil
end

---Handle LOOT_READY / LOOT_OPENED using only the player's own loot slots and source GUIDs.
function Tracker.OnLootReady()
  if not Tracker.db then return end
  local Compat = Tracker.deps.Compat
  local numItems = Tracker.deps.GetNumLootItems()
  if not numItems or numItems <= 0 then
    return
  end

  local now = Tracker.deps.time()
  local nonKillLoot = isNonKillLootActive(now)
  if nonKillLoot then
    Tracker.suppressGatherChatUntil = now + 2
  else
    Tracker.suppressGatherChatUntil = nil
  end
  local lootedAnyMob = {}

  -- Pass 1: record kills for corpse GUIDs owned/looted as a kill (never for skinning/gathering or tap-denied mobs)
  if not nonKillLoot then
    for slot = 1, numItems do
      local sources = { Tracker.deps.GetLootSourceInfo(slot) }
      local itemID = resolveLootItemID(slot)
      local relevantItem = itemID and Tracker.activeItemIndex[itemID] ~= nil

      for i = 1, #sources, 2 do
        local guid = sources[i]
        local npcID = Compat.ParseNpcIdFromGUID(guid)
        if guid and npcID and not isTapDeniedLootGUID(guid) then
          Tracker.lastLootCapture = { guid = guid, npcID = npcID, time = now }
          if not lootedAnyMob[guid] and (Tracker.activeNpcIndex[npcID] or relevantItem) then
            lootedAnyMob[guid] = true
            if not Tracker.countedKillGUIDs[guid] then
              Tracker.RecordKill(guid, npcID, relevantItem and itemID or nil)
            end
          end
        end
      end
    end
  end

  -- Pass 2: record drops for active quest items
  for slot = 1, numItems do
    local itemID, slotQty = resolveLootItemID(slot)
    if itemID and Tracker.activeItemIndex[itemID] then
      local sources = { Tracker.deps.GetLootSourceInfo(slot) }
      if #sources >= 2 then
        for i = 1, #sources, 2 do
          local guid = sources[i]
          local srcQty = sources[i + 1]
          local npcID = Compat.ParseNpcIdFromGUID(guid)
          if guid and npcID and not isTapDeniedLootGUID(guid) then
            if not nonKillLoot or Tracker.engagedGUIDs[guid] or Tracker.countedKillGUIDs[guid] then
              Tracker.RecordDrop(guid, npcID, itemID, srcQty or slotQty or 1)
            end
          end
        end
      elseif not nonKillLoot then
        local guid, npcID = resolveFallbackLootSource(now)
        if guid and npcID and not isTapDeniedLootGUID(guid) then
          Tracker.RecordDrop(guid, npcID, itemID, slotQty or 1)
        end
      end
    end
  end
end

---Fallback handler for CHAT_MSG_LOOT when LOOT_READY/LOOT_OPENED missed a self-looted quest item.
---@param msg string?
function Tracker.OnChatMsgLoot(msg)
  if not Tracker.db then return end
  local itemID, qty = parseSelfLootMessage(msg)
  if not itemID or not Tracker.activeItemIndex[itemID] then return end

  local now = Tracker.deps.time()
  Tracker.lastHudContext = {
    npcID = npcID,
    time = now,
  }
  local recent = Tracker.recentLootQty[itemID]
  if recent and (now - recent.time) <= 3 and recent.qty > 0 then
    recent.qty = math.max(0, recent.qty - qty)
    return
  end

  if isNonKillLootActive(now) or (Tracker.suppressGatherChatUntil and now <= Tracker.suppressGatherChatUntil) then
    return
  end

  local guid, npcID = nil, nil
  if Tracker.lastLootCapture and (now - Tracker.lastLootCapture.time) <= 3 then
    guid, npcID = Tracker.lastLootCapture.guid, Tracker.lastLootCapture.npcID
  else
    guid, npcID = resolveFallbackLootSource(now)
  end

  if not npcID then
    local droppers = Tracker.deps.Compat.GetItemNpcDrops(itemID)
    if type(droppers) == "table" and droppers[1] then
      npcID = droppers[1]
    end
  end

  if not guid and npcID then
    Tracker.chatLootSeq = (Tracker.chatLootSeq or 0) + 1
    guid = string.format("chatloot:%d:%d:%d", itemID, now, Tracker.chatLootSeq)
  end

  if guid and npcID then
    Tracker.RecordDrop(guid, npcID, itemID, qty)
  end
end

---Reconcile active character key once realm name becomes available (e.g. PLAYER_ENTERING_WORLD).
function Tracker.ReconcileCharKey()
  if not Tracker.db then return end
  local Compat = Tracker.deps.Compat
  local meta = Compat.GetCharacterMeta and Compat.GetCharacterMeta() or {}
  local rawKey = Compat.GetCharacterKey()
  local nextKey = resolveCharKey(Tracker.db, rawKey, meta)
  if nextKey ~= Tracker.charKey then
    Tracker.charKey = nextKey
    local charData = Tracker.db.chars[Tracker.charKey]
    charData.meta = charData.meta or {}
    for k, v in pairs(meta) do
      if v ~= nil then
        charData.meta[k] = v
      end
    end
    Tracker.ScanQuestLog()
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

---Return whether on-screen progress text is enabled.
---@return boolean
function Tracker.IsOnScreenEnabled()
  return Tracker.db ~= nil and Tracker.db.onScreenEnabled ~= false
end

---Toggle on-screen progress display and return new state.
---@return boolean enabled
function Tracker.ToggleOnScreen()
  if not Tracker.db then return false end
  Tracker.db.onScreenEnabled = not Tracker.IsOnScreenEnabled()
  return Tracker.db.onScreenEnabled
end

---Return whether on-screen progress text position is locked.
---@return boolean
function Tracker.IsOnScreenLocked()
  return Tracker.db == nil or Tracker.db.onScreenLocked ~= false
end

---Toggle on-screen progress position lock and return new locked state.
---@return boolean locked
function Tracker.ToggleOnScreenLock()
  if not Tracker.db then return true end
  local nextLocked = not Tracker.IsOnScreenLocked()
  Tracker.db.onScreenLocked = nextLocked
  if not nextLocked then
    Tracker.db.onScreenEnabled = true
  end
  return nextLocked
end

---Return live HUD summary lines when fighting or targeting an active quest-drop mob.
---@return string[] lines
function Tracker.GetActiveHudLines()
  if not Tracker.db or not Tracker.IsOnScreenEnabled() then
    return {}
  end

  local Compat = Tracker.deps.Compat
  local now = Tracker.deps.time()
  local activeNpcID = nil

  if Tracker.deps.UnitExists("target")
    and not Tracker.deps.UnitIsPlayer("target")
    and not Tracker.deps.UnitPlayerControlled("target") then
    local tapDenied = Tracker.deps.UnitIsTapDenied("target")
    local targetGUID = Tracker.deps.UnitGUID("target")
    if not Compat.IsSecret(tapDenied) and not tapDenied and targetGUID and not Compat.IsSecret(targetGUID) then
      local npcID = Compat.ParseNpcIdFromGUID(targetGUID)
      if npcID and Tracker.activeNpcIndex[npcID] then
        activeNpcID = npcID
      end
    end
  end

  if not activeNpcID and Tracker.lastHudContext and (now - Tracker.lastHudContext.time) <= 5 then
    if Tracker.activeNpcIndex[Tracker.lastHudContext.npcID] then
      activeNpcID = Tracker.lastHudContext.npcID
    end
  end

  local lines = {}
  if activeNpcID and Tracker.activeNpcIndex[activeNpcID] then
    local seen = {}
    local entries = {}
    for _, entry in ipairs(Tracker.activeNpcIndex[activeNpcID]) do
      local key = tostring(entry.questID) .. ":" .. tostring(entry.itemID)
      if not seen[key] then
        seen[key] = true
        entries[#entries + 1] = entry
      end
    end
    table.sort(entries, function(a, b)
      if a.questID ~= b.questID then return a.questID < b.questID end
      return a.itemID < b.itemID
    end)
    for _, entry in ipairs(entries) do
      lines[#lines + 1] = formatSummaryText(entry.qRec, entry.itemRec, "HUD_PROGRESS_FULL", "HUD_PROGRESS_PARTIAL")
    end
  end

  if #lines == 0 and Tracker.recentCompletedHud and (now - Tracker.recentCompletedHud.time) <= 5 then
    lines[1] = Tracker.recentCompletedHud.text
  end

  return lines
end
