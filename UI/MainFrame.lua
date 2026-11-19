local _, ns = ...

local UI = {}
ns.UI = UI

local L = ns.L
local Tracker = ns.Tracker

local MAIN_WIDTH = 920
local MAIN_HEIGHT = 530
local LEFT_WIDTH = 250
local TREE_ROW_WIDTH = 214
local DETAIL_WIDTH = 596

local mainFrame = nil
local minimapButton = nil
local hudFrame = nil
local hudDriver = nil
local hudPreviewUntil = 0
local currentMode = "active"
local selectedQuestID = nil
local collapsedZones = {}

local treeRows = {}
local detailPool = {
  frames = {},
  usedFrames = 0,
  strings = {},
  usedStrings = 0,
  textures = {},
  usedTextures = 0,
}

local function formatRateCell(drops, kills)
  if not kills or kills <= 0 then
    return L["NO_DATA"]
  end
  local pct = (drops / kills) * 100
  return string.format("%.1f%% (%d/%d)", pct, drops, kills)
end

local function createBackdropFrame(frameType, name, parent)
  local template = _G.BackdropTemplateMixin and "BackdropTemplate" or nil
  return _G.CreateFrame(frameType, name, parent, template)
end

local function applyDarkPanelBackdrop(frame, bgAlpha, borderColor)
  if not frame.SetBackdrop then return end
  frame:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  frame:SetBackdropColor(0.06, 0.06, 0.08, bgAlpha or 0.92)
  local bc = borderColor or { 0.45, 0.45, 0.5, 0.9 }
  frame:SetBackdropBorderColor(bc[1], bc[2], bc[3], bc[4])
end

local function resetDetailPool()
  for i = 1, detailPool.usedFrames do
    local f = detailPool.frames[i]
    f:Hide()
    f:ClearAllPoints()
    if f.SetBackdrop then
      f:SetBackdrop(nil)
    end
  end
  for i = 1, detailPool.usedStrings do
    detailPool.strings[i]:Hide()
    detailPool.strings[i]:ClearAllPoints()
  end
  for i = 1, detailPool.usedTextures do
    detailPool.textures[i]:Hide()
    detailPool.textures[i]:ClearAllPoints()
  end
  detailPool.usedFrames = 0
  detailPool.usedStrings = 0
  detailPool.usedTextures = 0
end

local function acquireBox(parent)
  detailPool.usedFrames = detailPool.usedFrames + 1
  local idx = detailPool.usedFrames
  local f = detailPool.frames[idx]
  if not f then
    f = createBackdropFrame("Frame", nil, parent)
    detailPool.frames[idx] = f
  end
  f:SetParent(parent)
  f:Show()
  return f
end

local function acquireText(parent, fontObject)
  detailPool.usedStrings = detailPool.usedStrings + 1
  local idx = detailPool.usedStrings
  local fs = detailPool.strings[idx]
  if not fs then
    fs = parent:CreateFontString(nil, "OVERLAY", fontObject or "GameFontHighlightSmall")
    detailPool.strings[idx] = fs
  else
    fs:SetParent(parent)
    fs:SetFontObject(fontObject or "GameFontHighlightSmall")
  end
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(true)
  fs:SetTextColor(1, 1, 1)
  fs:Show()
  return fs
end

local function acquireTexture(parent)
  detailPool.usedTextures = detailPool.usedTextures + 1
  local idx = detailPool.usedTextures
  local tex = detailPool.textures[idx]
  if not tex then
    tex = parent:CreateTexture(nil, "ARTWORK")
    detailPool.textures[idx] = tex
  end
  tex:SetParent(parent)
  tex:Show()
  return tex
end

local function getOrCreateTreeRow(parent, idx)
  local btn = treeRows[idx]
  if btn then
    btn:Show()
    return btn
  end

  btn = _G.CreateFrame("Button", nil, parent)
  btn:SetSize(TREE_ROW_WIDTH, 22)

  local bg = btn:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(1, 1, 1, 0)
  btn.bg = bg

  local hl = btn:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.08)

  local label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  label:SetPoint("LEFT", 6, 0)
  label:SetPoint("RIGHT", -56, 0)
  label:SetJustifyH("LEFT")
  label:SetWordWrap(false)
  btn.label = label

  local rightLabel = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  rightLabel:SetPoint("RIGHT", -6, 0)
  rightLabel:SetJustifyH("RIGHT")
  btn.rightLabel = rightLabel

  treeRows[idx] = btn
  return btn
end

local function renderDetails()
  if not mainFrame then return end
  local container = mainFrame.detailChild
  resetDetailPool()

  if not selectedQuestID then
    local hint = acquireText(container, "GameFontNormal")
    hint:SetPoint("TOPLEFT", 16, -24)
    hint:SetWidth(DETAIL_WIDTH - 32)
    hint:SetTextColor(0.65, 0.65, 0.68)
    hint:SetText(L["SELECT_QUEST_HINT"])
    container:SetHeight(120)
    return
  end

  local view = Tracker.GetQuestStatsView(selectedQuestID)
  if not view then
    selectedQuestID = nil
    renderDetails()
    return
  end

  local y = -8

  -- Quest header
  local titleText = acquireText(container, "GameFontNormalLarge")
  titleText:SetPoint("TOPLEFT", 6, y)
  titleText:SetWidth(DETAIL_WIDTH - 12)
  local levelPrefix = (view.level and view.level > 0) and string.format("[%d] ", view.level) or ""
  titleText:SetText(levelPrefix .. (view.title or ("Quest #" .. tostring(view.questID))))
  y = y - math.max(22, titleText:GetStringHeight() + 4)

  local statusStr = L["STATUS_ACTIVE"]
  local sr, sg, sb = 1.0, 0.82, 0.2
  if view.turnedIn then
    statusStr = L["STATUS_TURNED_IN"]
    sr, sg, sb = 0.4, 0.9, 0.5
  elseif view.completed then
    statusStr = L["STATUS_COMPLETED"]
    sr, sg, sb = 0.3, 1.0, 0.4
  elseif not view.active then
    statusStr = L["STATUS_INACTIVE"]
    sr, sg, sb = 0.7, 0.7, 0.7
  end

  local metaText = acquireText(container, "GameFontHighlightSmall")
  metaText:SetPoint("TOPLEFT", 6, y)
  metaText:SetWidth(DETAIL_WIDTH - 12)
  metaText:SetTextColor(sr, sg, sb)
  metaText:SetText(string.format("%s  •  %s", view.zone or L["UNKNOWN_ZONE"], statusStr))
  y = y - 22

  for _, item in ipairs(view.items) do
    -- Item header box
    local headerBox = acquireBox(container)
    headerBox:SetPoint("TOPLEFT", 4, y)
    applyDarkPanelBackdrop(headerBox, 0.75, { 0.35, 0.35, 0.42, 0.85 })

    local icon = acquireTexture(headerBox)
    icon:SetPoint("TOPLEFT", 8, -9)
    icon:SetSize(30, 30)
    icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")

    local progText = acquireText(headerBox, "GameFontNormal")
    progText:SetPoint("TOPRIGHT", -10, -8)
    progText:SetWidth(76)
    progText:SetJustifyH("RIGHT")
    progText:SetWordWrap(false)
    if item.mine.completed then
      progText:SetTextColor(0.3, 1.0, 0.4)
    else
      progText:SetTextColor(1.0, 0.9, 0.4)
    end
    progText:SetText(string.format("%d / %d", item.mine.currentCount, item.mine.requiredCount))

    local itemName = acquireText(headerBox, "GameFontNormal")
    itemName:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, 1)
    itemName:SetWidth(DETAIL_WIDTH - 134)
    itemName:SetWordWrap(false)
    itemName:SetText(item.name)

    local runLine = acquireText(headerBox, "GameFontHighlightSmall")
    runLine:SetPoint("TOPLEFT", itemName, "BOTTOMLEFT", 0, -4)
    runLine:SetWidth(DETAIL_WIDTH - 64)
    runLine:SetTextColor(0.8, 0.85, 0.9)
    local runMsg = string.format(
      L["THIS_RUN_FORMAT"],
      item.mine.runKills,
      item.mine.runDrops,
      item.mine.runRate
    )
    if item.mine.startCount and item.mine.startCount > 0 then
      runMsg = runMsg .. "  |cffaaaaaa(" .. string.format(L["PARTIAL_TRACK_NOTE"], item.mine.startCount, item.mine.requiredCount) .. ")|r"
    end
    runLine:SetText(runMsg)

    local headerHeight = math.max(48, 12 + itemName:GetStringHeight() + 4 + runLine:GetStringHeight() + 8)
    headerBox:SetSize(DETAIL_WIDTH - 8, headerHeight)

    y = y - (headerHeight + 6)

    -- Per-NPC breakdown table header
    local tblHeader = acquireBox(container)
    tblHeader:SetPoint("TOPLEFT", 4, y)
    tblHeader:SetSize(DETAIL_WIDTH - 8, 22)
    applyDarkPanelBackdrop(tblHeader, 0.85, { 0.35, 0.35, 0.4, 0.8 })

    local colNpc = acquireText(tblHeader, "GameFontNormalSmall")
    colNpc:SetPoint("LEFT", 8, 0)
    colNpc:SetWidth(310)
    colNpc:SetText(L["COL_NPC"])

    local colMine = acquireText(tblHeader, "GameFontNormalSmall")
    colMine:SetPoint("LEFT", 322, 0)
    colMine:SetWidth(126)
    colMine:SetJustifyH("RIGHT")
    colMine:SetText(L["COL_MINE"])

    local colTotal = acquireText(tblHeader, "GameFontNormalSmall")
    colTotal:SetPoint("LEFT", 454, 0)
    colTotal:SetWidth(126)
    colTotal:SetJustifyH("RIGHT")
    colTotal:SetText(L["COL_TOTAL"])

    y = y - 24

    for rowIdx, npcRow in ipairs(item.npcs) do
      local rowBox = acquireBox(container)
      rowBox:SetPoint("TOPLEFT", 4, y)
      rowBox:SetSize(DETAIL_WIDTH - 8, 20)
      local rowBg = acquireTexture(rowBox)
      rowBg:SetAllPoints()
      if rowIdx % 2 == 0 then
        rowBg:SetColorTexture(1, 1, 1, 0.03)
      else
        rowBg:SetColorTexture(0, 0, 0, 0.15)
      end

      local isUnhunted = npcRow.totalKills <= 0
      local r, g, b = 0.92, 0.92, 0.94
      if isUnhunted then
        r, g, b = 0.5, 0.5, 0.54
      end

      local cNpc = acquireText(rowBox, "GameFontHighlightSmall")
      cNpc:SetPoint("LEFT", 8, 0)
      cNpc:SetWidth(310)
      cNpc:SetWordWrap(false)
      cNpc:SetTextColor(r, g, b)
      cNpc:SetText(npcRow.npcName)

      local cMine = acquireText(rowBox, "GameFontHighlightSmall")
      cMine:SetPoint("LEFT", 322, 0)
      cMine:SetWidth(126)
      cMine:SetJustifyH("RIGHT")
      cMine:SetTextColor(r, g, b)
      cMine:SetText(formatRateCell(npcRow.mineDrops, npcRow.mineKills))

      local cTotal = acquireText(rowBox, "GameFontHighlightSmall")
      cTotal:SetPoint("LEFT", 454, 0)
      cTotal:SetWidth(126)
      cTotal:SetJustifyH("RIGHT")
      if isUnhunted then
        cTotal:SetTextColor(0.5, 0.5, 0.54)
        cTotal:SetText(L["UNHUNTED_NOTE"])
      else
        cTotal:SetTextColor(1.0, 0.85, 0.35)
        cTotal:SetText(formatRateCell(npcRow.totalDrops, npcRow.totalKills))
      end

      y = y - 20
    end

    y = y - 14
  end

  -- Bottom character completion records table
  if view.charRecords and #view.charRecords > 0 then
    local secTitle = acquireText(container, "GameFontNormal")
    secTitle:SetPoint("TOPLEFT", 6, y)
    secTitle:SetWidth(280)
    secTitle:SetTextColor(1.0, 0.82, 0.2)
    secTitle:SetText(L["SEC_CHAR_RECORDS"])

    local secTotal = acquireText(container, "GameFontNormal")
    secTotal:SetPoint("TOPRIGHT", -8, y)
    secTotal:SetWidth(280)
    secTotal:SetJustifyH("RIGHT")
    secTotal:SetTextColor(1.0, 0.85, 0.35)
    local totalPctStr = (view.totalKills and view.totalKills > 0) and string.format("%.1f%%", view.totalRate) or L["NO_DATA"]
    secTotal:SetText(string.format(L["TOTAL_DROP_RATE"], totalPctStr, view.totalDrops or 0, view.totalKills or 0))
    y = y - 20

    local cHeader = acquireBox(container)
    cHeader:SetPoint("TOPLEFT", 4, y)
    cHeader:SetSize(DETAIL_WIDTH - 8, 22)
    applyDarkPanelBackdrop(cHeader, 0.85, { 0.35, 0.35, 0.4, 0.8 })

    local hName = acquireText(cHeader, "GameFontNormalSmall")
    hName:SetPoint("LEFT", 8, 0)
    hName:SetWidth(98)
    hName:SetWordWrap(false)
    hName:SetText(L["COL_CHAR_NAME"])

    local hRace = acquireText(cHeader, "GameFontNormalSmall")
    hRace:SetPoint("LEFT", 108, 0)
    hRace:SetWidth(92)
    hRace:SetWordWrap(false)
    hRace:SetText(L["COL_RACE"])

    local hClass = acquireText(cHeader, "GameFontNormalSmall")
    hClass:SetPoint("LEFT", 202, 0)
    hClass:SetWidth(64)
    hClass:SetWordWrap(false)
    hClass:SetText(L["COL_CLASS"])

    local hLvl = acquireText(cHeader, "GameFontNormalSmall")
    hLvl:SetPoint("LEFT", 268, 0)
    hLvl:SetWidth(52)
    hLvl:SetJustifyH("CENTER")
    hLvl:SetWordWrap(false)
    hLvl:SetText(L["COL_COMPLETE_LEVEL"])

    local hProg = acquireText(cHeader, "GameFontNormalSmall")
    hProg:SetPoint("LEFT", 322, 0)
    hProg:SetWidth(54)
    hProg:SetJustifyH("CENTER")
    hProg:SetWordWrap(false)
    hProg:SetText(L["COL_PROGRESS"])

    local hRate = acquireText(cHeader, "GameFontNormalSmall")
    hRate:SetPoint("LEFT", 378, 0)
    hRate:SetWidth(124)
    hRate:SetJustifyH("RIGHT")
    hRate:SetWordWrap(false)
    hRate:SetText(L["COL_DROP_RATE"])

    local hStatus = acquireText(cHeader, "GameFontNormalSmall")
    hStatus:SetPoint("LEFT", 504, 0)
    hStatus:SetWidth(76)
    hStatus:SetJustifyH("RIGHT")
    hStatus:SetWordWrap(false)
    hStatus:SetText(L["COL_STATUS"])

    y = y - 24

    for rowIdx, rec in ipairs(view.charRecords) do
      local rowBox = acquireBox(container)
      rowBox:SetPoint("TOPLEFT", 4, y)
      rowBox:SetSize(DETAIL_WIDTH - 8, 20)
      local rowBg = acquireTexture(rowBox)
      rowBg:SetAllPoints()
      if rowIdx % 2 == 0 then
        rowBg:SetColorTexture(1, 1, 1, 0.03)
      else
        rowBg:SetColorTexture(0, 0, 0, 0.15)
      end

      local cr, cg, cb = 0.92, 0.92, 0.94
      if rec.classFile then
        if _G.C_ClassColor and _G.C_ClassColor.GetClassColor then
          local cc = _G.C_ClassColor.GetClassColor(rec.classFile)
          if cc then cr, cg, cb = cc.r, cc.g, cc.b end
        elseif _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[rec.classFile] then
          local cc = _G.RAID_CLASS_COLORS[rec.classFile]
          cr, cg, cb = cc.r, cc.g, cc.b
        end
      end

      local cName = acquireText(rowBox, "GameFontHighlightSmall")
      cName:SetPoint("LEFT", 8, 0)
      cName:SetWidth(98)
      cName:SetWordWrap(false)
      cName:SetTextColor(cr, cg, cb)
      cName:SetText(rec.name)

      local cRace = acquireText(rowBox, "GameFontHighlightSmall")
      cRace:SetPoint("LEFT", 108, 0)
      cRace:SetWidth(92)
      cRace:SetWordWrap(false)
      cRace:SetTextColor(0.9, 0.9, 0.92)
      cRace:SetText(rec.race or L["NO_DATA"])

      local cClass = acquireText(rowBox, "GameFontHighlightSmall")
      cClass:SetPoint("LEFT", 202, 0)
      cClass:SetWidth(64)
      cClass:SetWordWrap(false)
      cClass:SetTextColor(cr, cg, cb)
      cClass:SetText(rec.class or L["NO_DATA"])

      local cLvl = acquireText(rowBox, "GameFontHighlightSmall")
      cLvl:SetPoint("LEFT", 268, 0)
      cLvl:SetWidth(52)
      cLvl:SetJustifyH("CENTER")
      cLvl:SetWordWrap(false)
      if rec.completedLevel then
        cLvl:SetTextColor(1.0, 0.85, 0.35)
        cLvl:SetText(tostring(rec.completedLevel))
      else
        cLvl:SetTextColor(0.55, 0.55, 0.6)
        cLvl:SetText(L["NO_DATA"])
      end

      local cProg = acquireText(rowBox, "GameFontHighlightSmall")
      cProg:SetPoint("LEFT", 322, 0)
      cProg:SetWidth(54)
      cProg:SetJustifyH("CENTER")
      cProg:SetWordWrap(false)
      cProg:SetTextColor(0.9, 0.9, 0.92)
      cProg:SetText(string.format("%d/%d", rec.currentCount or 0, rec.requiredCount or 0))

      local cRate = acquireText(rowBox, "GameFontHighlightSmall")
      cRate:SetPoint("LEFT", 378, 0)
      cRate:SetWidth(124)
      cRate:SetJustifyH("RIGHT")
      cRate:SetWordWrap(false)
      if rec.kills and rec.kills > 0 then
        cRate:SetTextColor(0.95, 0.95, 0.98)
        cRate:SetText(formatRateCell(rec.drops, rec.kills))
      else
        cRate:SetTextColor(0.55, 0.55, 0.6)
        cRate:SetText(L["NO_DATA"])
      end

      local statusText = L["STATUS_INACTIVE_SHORT"]
      local strR, strG, strB = 0.65, 0.65, 0.68
      if rec.statusCode == "turnedIn" then
        statusText = L["STATUS_TURNED_IN"]
        strR, strG, strB = 0.4, 0.9, 0.5
      elseif rec.statusCode == "completed" then
        statusText = L["STATUS_COMPLETED"]
        strR, strG, strB = 0.3, 1.0, 0.4
      elseif rec.statusCode == "active" then
        statusText = L["STATUS_ACTIVE"]
        strR, strG, strB = 1.0, 0.85, 0.35
      end

      local cStatus = acquireText(rowBox, "GameFontHighlightSmall")
      cStatus:SetPoint("LEFT", 504, 0)
      cStatus:SetWidth(76)
      cStatus:SetJustifyH("RIGHT")
      cStatus:SetWordWrap(false)
      cStatus:SetTextColor(strR, strG, strB)
      cStatus:SetText(statusText)

      y = y - 20
    end

    y = y - 10
  end

  container:SetHeight(math.max(200, math.abs(y) + 16))
end

local function renderTree()
  if not mainFrame then return end
  local container = mainFrame.treeChild
  local zones = Tracker.GetQuestTree(currentMode)

  for _, btn in ipairs(treeRows) do
    btn:Hide()
  end

  local stillVisible = false
  for _, z in ipairs(zones) do
    for _, q in ipairs(z.quests) do
      if q.questID == selectedQuestID then
        stillVisible = true
        break
      end
    end
  end
  if not stillVisible then
    selectedQuestID = zones[1] and zones[1].quests[1] and zones[1].quests[1].questID or nil
  end

  if #zones == 0 then
    mainFrame.emptyTreeText:SetText(currentMode == "active" and L["NO_ACTIVE_QUESTS"] or L["NO_HISTORY_QUESTS"])
    mainFrame.emptyTreeText:Show()
    container:SetHeight(80)
    renderDetails()
    return
  end
  mainFrame.emptyTreeText:Hide()

  local rowIdx = 0
  local y = -4
  for _, z in ipairs(zones) do
    rowIdx = rowIdx + 1
    local zBtn = getOrCreateTreeRow(container, rowIdx)
    zBtn:SetPoint("TOPLEFT", 2, y)
    zBtn.bg:SetColorTexture(0.2, 0.2, 0.25, 0.45)

    local isCollapsed = collapsedZones[z.zone] == true
    local arrow = isCollapsed and "+ " or "- "
    zBtn.label:SetPoint("LEFT", 6, 0)
    zBtn.label:SetPoint("RIGHT", -8, 0)
    zBtn.label:SetTextColor(1.0, 0.82, 0.0)
    zBtn.label:SetText(arrow .. z.zone)
    zBtn.rightLabel:SetText("")

    local zoneKey = z.zone
    zBtn:SetScript("OnClick", function()
      collapsedZones[zoneKey] = not collapsedZones[zoneKey]
      renderTree()
    end)

    y = y - 23

    if not isCollapsed then
      for _, q in ipairs(z.quests) do
        rowIdx = rowIdx + 1
        local qBtn = getOrCreateTreeRow(container, rowIdx)
        qBtn:SetPoint("TOPLEFT", 2, y)

        if q.questID == selectedQuestID then
          qBtn.bg:SetColorTexture(0.22, 0.45, 0.72, 0.45)
        else
          qBtn.bg:SetColorTexture(0, 0, 0, 0)
        end

        qBtn.label:SetPoint("LEFT", 16, 0)
        qBtn.label:SetPoint("RIGHT", -56, 0)
        if q.completed then
          qBtn.label:SetTextColor(0.4, 0.95, 0.5)
          qBtn.rightLabel:SetTextColor(0.4, 0.95, 0.5)
        else
          qBtn.label:SetTextColor(0.95, 0.95, 0.95)
          qBtn.rightLabel:SetTextColor(1.0, 0.85, 0.4)
        end

        local lvl = (q.level and q.level > 0) and string.format("[%d] ", q.level) or ""
        qBtn.label:SetText(lvl .. (q.title or ""))
        qBtn.rightLabel:SetText(string.format("%d/%d", q.totalCur, q.totalReq))

        local qID = q.questID
        qBtn:SetScript("OnClick", function()
          selectedQuestID = qID
          renderTree()
        end)

        y = y - 22
      end
    end
  end

  container:SetHeight(math.max(100, math.abs(y) + 10))
  renderDetails()
end

local function setTabButtonSelected(btn, selected)
  if not btn then return end
  if btn.SetBackdropColor and btn.SetBackdropBorderColor then
    if selected then
      btn:SetBackdropColor(0.18, 0.38, 0.62, 0.95)
      btn:SetBackdropBorderColor(1.0, 0.82, 0.2, 1.0)
    else
      btn:SetBackdropColor(0.09, 0.09, 0.12, 0.85)
      btn:SetBackdropBorderColor(0.35, 0.35, 0.4, 0.8)
    end
  end
  if btn.label then
    if selected then
      btn.label:SetTextColor(1.0, 0.88, 0.35)
    else
      btn.label:SetTextColor(0.72, 0.72, 0.76)
    end
  end
end

local function createTabButton(parent, width, height, text)
  local btn = createBackdropFrame("Button", nil, parent)
  btn:SetSize(width, height)
  applyDarkPanelBackdrop(btn, 0.85, { 0.35, 0.35, 0.4, 0.8 })

  local hl = btn:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.08)

  local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  label:SetPoint("CENTER", 0, 0)
  label:SetText(text)
  btn.label = label
  return btn
end

local function updateModeButtons()
  if not mainFrame then return end
  setTabButtonSelected(mainFrame.btnActive, currentMode == "active")
  setTabButtonSelected(mainFrame.btnHistory, currentMode == "history")
end

local function updateMinimapButtonPosition()
  if not minimapButton or not _G.Minimap then return end
  local angle = (_G.QuestDropStatDB and _G.QuestDropStatDB.minimapAngle) or 225
  local rad = math.rad(angle)
  local radius = (_G.Minimap:GetWidth() / 2) + 6
  minimapButton:ClearAllPoints()
  minimapButton:SetPoint("CENTER", _G.Minimap, "CENTER", math.cos(rad) * radius, math.sin(rad) * radius)
end

local function showMinimapTooltip(btn)
  if not _G.GameTooltip or not btn then return end
  _G.GameTooltip:SetOwner(btn, "ANCHOR_LEFT")
  _G.GameTooltip:AddLine(L["MINIMAP_TOOLTIP_TITLE"], 1, 0.82, 0)
  local stateText = Tracker.IsOnScreenEnabled() and L["STATE_ON"] or L["STATE_OFF"]
  local lockText = Tracker.IsOnScreenLocked() and L["STATE_LOCKED"] or L["STATE_UNLOCKED"]
  _G.GameTooltip:AddLine(string.format(L["MINIMAP_TOOLTIP_HINT"], stateText, lockText), 0.85, 0.85, 0.85, true)
  _G.GameTooltip:Show()
end

local function createHudFrame()
  if hudFrame or not _G.UIParent then return end

  local f = _G.CreateFrame("Frame", "QuestDropStatHudFrame", _G.UIParent)
  f:SetSize(560, 28)
  f:SetFrameStrata("MEDIUM")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")

  local pos = _G.QuestDropStatDB and _G.QuestDropStatDB.onScreenPos
  if type(pos) == "table" and pos.point then
    f:SetPoint(pos.point, _G.UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 180)
  else
    f:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 180)
  end

  local dragBg = f:CreateTexture(nil, "BACKGROUND")
  dragBg:SetAllPoints()
  dragBg:SetColorTexture(0.05, 0.08, 0.12, 0.45)
  dragBg:Hide()
  f.dragBg = dragBg

  local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  text:SetPoint("CENTER", 0, 0)
  text:SetWidth(548)
  text:SetJustifyH("CENTER")
  text:SetWordWrap(true)
  if text.SetShadowOffset then
    text:SetShadowOffset(1, -1)
    text:SetShadowColor(0, 0, 0, 0.9)
  end
  f.text = text

  f:SetScript("OnEnter", function(self)
    self.dragBg:Show()
  end)
  f:SetScript("OnLeave", function(self)
    if not self.isDragging and Tracker.IsOnScreenLocked() then
      self.dragBg:Hide()
    end
  end)
  f:SetScript("OnDragStart", function(self)
    if Tracker.IsOnScreenLocked() then return end
    self.isDragging = true
    self.dragBg:Show()
    self:StartMoving()
  end)
  f:SetScript("OnDragStop", function(self)
    self.isDragging = false
    self:StopMovingOrSizing()
    if self.GetPoint and _G.QuestDropStatDB then
      local point, _, relPoint, x, y = self:GetPoint()
      if point then
        _G.QuestDropStatDB.onScreenPos = {
          point = point,
          relPoint = relPoint or point,
          x = x or 0,
          y = y or 0,
        }
      end
    end
    if Tracker.IsOnScreenLocked() then
      self.dragBg:Hide()
    else
      self.dragBg:Show()
    end
  end)

  f:Hide()
  hudFrame = f

  local driver = _G.CreateFrame("Frame", nil, _G.UIParent)
  local elapsedAcc = 0
  driver:SetScript("OnUpdate", function(_, elapsed)
    elapsedAcc = elapsedAcc + (elapsed or 0)
    if elapsedAcc < 0.25 then return end
    elapsedAcc = 0
    if Tracker.IsOnScreenEnabled() or (hudFrame and hudFrame:IsShown()) then
      UI.UpdateHud()
    end
  end)
  hudDriver = driver
end

local function createMinimapButton()
  if minimapButton or not _G.Minimap then return end

  local btn = _G.CreateFrame("Button", "QuestDropStatMinimapButton", _G.Minimap)
  btn:SetSize(31, 31)
  btn:SetFrameStrata("MEDIUM")
  btn:SetFrameLevel(8)
  btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  btn:RegisterForDrag("LeftButton")

  local icon = btn:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20)
  icon:SetPoint("CENTER", 0, 1)
  icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10_Blue")

  local border = btn:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

  btn:SetScript("OnClick", function(self, button)
    if button == "RightButton" then
      if _G.IsShiftKeyDown and _G.IsShiftKeyDown() then
        local locked = Tracker.ToggleOnScreenLock()
        if _G.DEFAULT_CHAT_FRAME and _G.DEFAULT_CHAT_FRAME.AddMessage then
          _G.DEFAULT_CHAT_FRAME:AddMessage(locked and L["HUD_LOCKED_MSG"] or L["HUD_UNLOCKED_MSG"])
        end
        if locked then
          hudPreviewUntil = 0
        end
        UI.UpdateHud()
        if _G.GameTooltip and _G.GameTooltip.IsOwned and _G.GameTooltip:IsOwned(self) then
          showMinimapTooltip(self)
        end
        return
      end

      local enabled = Tracker.ToggleOnScreen()
      if _G.DEFAULT_CHAT_FRAME and _G.DEFAULT_CHAT_FRAME.AddMessage then
        _G.DEFAULT_CHAT_FRAME:AddMessage(enabled and L["HUD_ENABLED_MSG"] or L["HUD_DISABLED_MSG"])
      end
      if enabled then
        hudPreviewUntil = (_G.GetTime and _G.GetTime() or 0) + 5
      else
        hudPreviewUntil = 0
      end
      UI.UpdateHud()
      if _G.GameTooltip and _G.GameTooltip.IsOwned and _G.GameTooltip:IsOwned(self) then
        showMinimapTooltip(self)
      end
      return
    end
    UI.Toggle()
  end)

  btn:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = _G.Minimap:GetCenter()
      local cx, cy = _G.GetCursorPosition()
      local scale = _G.Minimap:GetEffectiveScale()
      cx, cy = cx / scale, cy / scale
      local angle = math.deg(math.atan2(cy - my, cx - mx))
      if _G.QuestDropStatDB then
        _G.QuestDropStatDB.minimapAngle = angle
      end
      updateMinimapButtonPosition()
    end)
  end)

  btn:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
  end)

  btn:SetScript("OnEnter", function(self)
    showMinimapTooltip(self)
  end)

  btn:SetScript("OnLeave", function()
    _G.GameTooltip:Hide()
  end)

  minimapButton = btn
  updateMinimapButtonPosition()
end

local function createMainFrame()
  if mainFrame then return end

  local f = createBackdropFrame("Frame", "QuestDropStatMainFrame", _G.UIParent)
  f:SetSize(MAIN_WIDTH, MAIN_HEIGHT)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetClampedToScreen(true)
  applyDarkPanelBackdrop(f, 0.94, { 0.55, 0.55, 0.6, 1.0 })
  f:SetScript("OnHide", function()
    UI.UpdateHud()
  end)
  f:Hide()

  if _G.UISpecialFrames then
    table.insert(_G.UISpecialFrames, "QuestDropStatMainFrame")
  end

  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 14, -10)
  title:SetText(L["UI_TITLE"])

  local closeBtn = _G.CreateFrame("Button", nil, f, "UIPanelCloseButton")
  closeBtn:SetPoint("TOPRIGHT", -4, -4)

  -- Top toolbar
  local btnActive = createTabButton(f, 104, 24, L["TAB_ACTIVE"])
  btnActive:SetPoint("TOPLEFT", 12, -33)
  btnActive:SetScript("OnClick", function()
    currentMode = "active"
    updateModeButtons()
    renderTree()
  end)

  local btnHistory = createTabButton(f, 104, 24, L["TAB_HISTORY"])
  btnHistory:SetPoint("LEFT", btnActive, "RIGHT", 6, 0)
  btnHistory:SetScript("OnClick", function()
    currentMode = "history"
    updateModeButtons()
    renderTree()
  end)

  local btnReset = _G.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  btnReset:SetSize(92, 22)
  btnReset:SetPoint("TOPRIGHT", -14, -34)
  btnReset:SetText(L["BTN_RESET_CHAR"])
  btnReset:SetScript("OnClick", function()
    _G.StaticPopup_Show("QUESTDROPSTAT_RESET_CHAR")
  end)

  -- Left quest tree pane
  local leftPane = createBackdropFrame("Frame", nil, f)
  leftPane:SetPoint("TOPLEFT", 12, -62)
  leftPane:SetPoint("BOTTOMLEFT", 12, 12)
  leftPane:SetWidth(LEFT_WIDTH)
  applyDarkPanelBackdrop(leftPane, 0.85, { 0.35, 0.35, 0.4, 0.9 })

  local treeScroll = _G.CreateFrame("ScrollFrame", "QuestDropStatTreeScroll", leftPane, "UIPanelScrollFrameTemplate")
  treeScroll:SetPoint("TOPLEFT", 6, -6)
  treeScroll:SetPoint("BOTTOMRIGHT", -26, 6)

  local treeChild = _G.CreateFrame("Frame", nil, treeScroll)
  treeChild:SetSize(TREE_ROW_WIDTH, 200)
  treeScroll:SetScrollChild(treeChild)

  local emptyTreeText = leftPane:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  emptyTreeText:SetPoint("CENTER", -8, 0)
  emptyTreeText:SetWidth(LEFT_WIDTH - 40)
  emptyTreeText:SetJustifyH("CENTER")
  emptyTreeText:SetTextColor(0.6, 0.6, 0.65)
  emptyTreeText:Hide()

  -- Right detail pane
  local rightPane = createBackdropFrame("Frame", nil, f)
  rightPane:SetPoint("TOPLEFT", leftPane, "TOPRIGHT", 8, 0)
  rightPane:SetPoint("BOTTOMRIGHT", -12, 12)
  applyDarkPanelBackdrop(rightPane, 0.85, { 0.35, 0.35, 0.4, 0.9 })

  local detailScroll = _G.CreateFrame("ScrollFrame", "QuestDropStatDetailScroll", rightPane, "UIPanelScrollFrameTemplate")
  detailScroll:SetPoint("TOPLEFT", 8, -8)
  detailScroll:SetPoint("BOTTOMRIGHT", -28, 8)

  local detailChild = _G.CreateFrame("Frame", nil, detailScroll)
  detailChild:SetSize(DETAIL_WIDTH, 300)
  detailScroll:SetScrollChild(detailChild)

  f.btnActive = btnActive
  f.btnHistory = btnHistory
  f.treeChild = treeChild
  f.emptyTreeText = emptyTreeText
  f.detailChild = detailChild
  mainFrame = f

  updateModeButtons()
end

---Initialize UI popup dialogs and minimap button.
function UI.Init()
  if _G.StaticPopupDialogs then
    _G.StaticPopupDialogs["QUESTDROPSTAT_RESET_CHAR"] = {
      text = L["RESET_CONFIRM"],
      button1 = _G.YES or "Yes",
      button2 = _G.NO or "No",
      OnAccept = function()
        Tracker.ResetCurrentCharacter()
        selectedQuestID = nil
        UI.Refresh()
        _G.DEFAULT_CHAT_FRAME:AddMessage(L["RESET_DONE"])
      end,
      timeout = 0,
      whileDead = true,
      hideOnEscape = true,
      preferredIndex = 3,
    }
  end
  createMinimapButton()
  createHudFrame()
  UI.UpdateHud()
end

---Update on-screen floating progress text visibility and content.
function UI.UpdateHud()
  if not hudFrame then return end
  if not Tracker.IsOnScreenEnabled() then
    hudFrame:Hide()
    return
  end

  local locked = Tracker.IsOnScreenLocked()
  hudFrame:EnableMouse(not locked)
  if not locked or hudFrame.isDragging then
    hudFrame.dragBg:Show()
  else
    hudFrame.dragBg:Hide()
  end

  local lines = Tracker.GetActiveHudLines()
  local now = _G.GetTime and _G.GetTime() or 0
  local previewing = (not locked) or (mainFrame and mainFrame:IsShown()) or (hudPreviewUntil > now)

  if #lines > 0 then
    hudFrame.text:SetText(table.concat(lines, "\n"))
    local h = math.max(24, (hudFrame.text:GetStringHeight() or 16) + 10)
    hudFrame:SetHeight(h)
    hudFrame:Show()
  elseif previewing then
    hudFrame.text:SetText(L["HUD_PREVIEW"])
    local h = math.max(24, (hudFrame.text:GetStringHeight() or 16) + 10)
    hudFrame:SetHeight(h)
    hudFrame:Show()
  elseif not hudFrame.isDragging then
    hudFrame:Hide()
  end
end

---Refresh the main UI contents.
function UI.Refresh()
  if mainFrame then
    renderTree()
  end
  UI.UpdateHud()
end

---Refresh UI only if currently visible.
function UI.RefreshIfShown()
  if mainFrame and mainFrame:IsShown() then
    renderTree()
  end
  UI.UpdateHud()
end

---Toggle visibility of the main UI window.
function UI.Toggle()
  if not mainFrame then
    createMainFrame()
  end
  if mainFrame:IsShown() then
    mainFrame:Hide()
  else
    Tracker.ScanQuestLog()
    renderTree()
    mainFrame:Show()
    UI.UpdateHud()
  end
end
