local _, ns = ...

local UI = {}
ns.UI = UI

local L = ns.L
local Tracker = ns.Tracker

local MAIN_WIDTH = 780
local MAIN_HEIGHT = 510
local LEFT_WIDTH = 250
local TREE_ROW_WIDTH = 214
local DETAIL_WIDTH = 456

local mainFrame = nil
local minimapButton = nil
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
    detailPool.frames[i]:Hide()
    detailPool.frames[i]:ClearAllPoints()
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
    headerBox:SetSize(DETAIL_WIDTH - 8, 48)
    applyDarkPanelBackdrop(headerBox, 0.75, { 0.35, 0.35, 0.42, 0.85 })

    local icon = acquireTexture(headerBox)
    icon:SetPoint("LEFT", 8, 0)
    icon:SetSize(30, 30)
    icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")

    local itemName = acquireText(headerBox, "GameFontNormal")
    itemName:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, 1)
    itemName:SetWidth(270)
    itemName:SetText(item.name)

    local progText = acquireText(headerBox, "GameFontNormal")
    progText:SetPoint("TOPRIGHT", -10, -8)
    progText:SetJustifyH("RIGHT")
    if item.mine.completed then
      progText:SetTextColor(0.3, 1.0, 0.4)
    else
      progText:SetTextColor(1.0, 0.9, 0.4)
    end
    progText:SetText(string.format("%d / %d", item.mine.currentCount, item.mine.requiredCount))

    local runLine = acquireText(headerBox, "GameFontHighlightSmall")
    runLine:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 8, -1)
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

    y = y - 54

    -- 3-column summary row: Mine | Others | Total
    local otherLinesCount = math.min(4, #item.others.chars)
    local extraOtherLine = (#item.others.chars > 4) and 1 or 0
    local cardHeight = math.max(58, 40 + (otherLinesCount + extraOtherLine) * 14)

    -- Card 1: Current Character
    local cardMine = acquireBox(container)
    cardMine:SetPoint("TOPLEFT", 4, y)
    cardMine:SetSize(144, cardHeight)
    applyDarkPanelBackdrop(cardMine, 0.65, { 0.3, 0.55, 0.4, 0.8 })

    local mineTitle = acquireText(cardMine, "GameFontNormalSmall")
    mineTitle:SetPoint("TOPLEFT", 8, -6)
    mineTitle:SetTextColor(0.45, 0.95, 0.6)
    mineTitle:SetText(L["SEC_MINE"])

    local mineProg = acquireText(cardMine, "GameFontHighlightSmall")
    mineProg:SetPoint("TOPLEFT", 8, -22)
    mineProg:SetWidth(128)
    mineProg:SetText(string.format(L["PROGRESS_LABEL"], item.mine.currentCount, item.mine.requiredCount))

    local mineRate = acquireText(cardMine, "GameFontHighlightSmall")
    mineRate:SetPoint("TOPLEFT", 8, -36)
    mineRate:SetWidth(128)
    local mineRateStr = (item.mine.kills > 0) and string.format("%.1f%%", item.mine.rate) or L["NO_DATA"]
    mineRate:SetText(string.format(L["SAMPLE_LABEL"], mineRateStr, item.mine.drops, item.mine.kills))

    -- Card 2: Other Characters
    local cardOthers = acquireBox(container)
    cardOthers:SetPoint("TOPLEFT", cardMine, "TOPRIGHT", 6, 0)
    cardOthers:SetSize(156, cardHeight)
    applyDarkPanelBackdrop(cardOthers, 0.65, { 0.35, 0.45, 0.6, 0.8 })

    local othersTitle = acquireText(cardOthers, "GameFontNormalSmall")
    othersTitle:SetPoint("TOPLEFT", 8, -6)
    othersTitle:SetTextColor(0.55, 0.8, 1.0)
    othersTitle:SetText(L["SEC_OTHERS"])

    local othersRate = acquireText(cardOthers, "GameFontHighlightSmall")
    othersRate:SetPoint("TOPLEFT", 8, -22)
    othersRate:SetWidth(140)
    local othersRateStr = (item.others.kills > 0) and string.format("%.1f%%", item.others.rate) or L["NO_DATA"]
    othersRate:SetText(string.format(L["SAMPLE_LABEL"], othersRateStr, item.others.drops, item.others.kills))

    if #item.others.chars == 0 then
      local noneText = acquireText(cardOthers, "GameFontHighlightSmall")
      noneText:SetPoint("TOPLEFT", 8, -36)
      noneText:SetWidth(140)
      noneText:SetTextColor(0.6, 0.6, 0.64)
      noneText:SetText(L["OTHERS_NONE"])
    else
      for cIdx = 1, otherLinesCount do
        local oc = item.others.chars[cIdx]
        local cLine = acquireText(cardOthers, "GameFontHighlightSmall")
        cLine:SetPoint("TOPLEFT", 8, -36 - (cIdx - 1) * 14)
        cLine:SetWidth(140)
        cLine:SetWordWrap(false)
        cLine:SetTextColor(0.85, 0.88, 0.92)
        if oc.kills > 0 then
          cLine:SetText(string.format(L["CHAR_PROGRESS_ITEM"], oc.charKey, oc.currentCount, oc.requiredCount, oc.rate))
        else
          cLine:SetText(string.format(L["CHAR_PROGRESS_NO_KILLS"], oc.charKey, oc.currentCount, oc.requiredCount))
        end
      end
      if extraOtherLine == 1 then
        local moreText = acquireText(cardOthers, "GameFontHighlightSmall")
        moreText:SetPoint("TOPLEFT", 8, -36 - otherLinesCount * 14)
        moreText:SetWidth(140)
        moreText:SetTextColor(0.65, 0.65, 0.7)
        moreText:SetText(string.format(L["OTHERS_CHAR_COUNT"], #item.others.chars))
      end
    end

    -- Card 3: Account Total
    local cardTotal = acquireBox(container)
    cardTotal:SetPoint("TOPLEFT", cardOthers, "TOPRIGHT", 6, 0)
    cardTotal:SetSize(136, cardHeight)
    applyDarkPanelBackdrop(cardTotal, 0.65, { 0.65, 0.52, 0.25, 0.85 })

    local totalTitle = acquireText(cardTotal, "GameFontNormalSmall")
    totalTitle:SetPoint("TOPLEFT", 8, -6)
    totalTitle:SetTextColor(1.0, 0.82, 0.3)
    totalTitle:SetText(L["SEC_TOTAL"])

    local totalRate = acquireText(cardTotal, "GameFontHighlightSmall")
    totalRate:SetPoint("TOPLEFT", 8, -22)
    totalRate:SetWidth(120)
    local totalRateStr = (item.total.kills > 0) and string.format("%.1f%%", item.total.rate) or L["NO_DATA"]
    totalRate:SetText(string.format(L["SAMPLE_LABEL"], totalRateStr, item.total.drops, item.total.kills))

    y = y - (cardHeight + 8)

    -- Per-NPC breakdown table header
    local tblHeader = acquireBox(container)
    tblHeader:SetPoint("TOPLEFT", 4, y)
    tblHeader:SetSize(DETAIL_WIDTH - 8, 22)
    applyDarkPanelBackdrop(tblHeader, 0.85, { 0.35, 0.35, 0.4, 0.8 })

    local colNpc = acquireText(tblHeader, "GameFontNormalSmall")
    colNpc:SetPoint("LEFT", 8, 0)
    colNpc:SetWidth(156)
    colNpc:SetText(L["COL_NPC"])

    local colMine = acquireText(tblHeader, "GameFontNormalSmall")
    colMine:SetPoint("LEFT", 168, 0)
    colMine:SetWidth(90)
    colMine:SetJustifyH("RIGHT")
    colMine:SetText(L["COL_MINE"])

    local colOthers = acquireText(tblHeader, "GameFontNormalSmall")
    colOthers:SetPoint("LEFT", 262, 0)
    colOthers:SetWidth(90)
    colOthers:SetJustifyH("RIGHT")
    colOthers:SetText(L["COL_OTHERS"])

    local colTotal = acquireText(tblHeader, "GameFontNormalSmall")
    colTotal:SetPoint("LEFT", 356, 0)
    colTotal:SetWidth(86)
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
      cNpc:SetWidth(156)
      cNpc:SetWordWrap(false)
      cNpc:SetTextColor(r, g, b)
      cNpc:SetText(npcRow.npcName)

      local cMine = acquireText(rowBox, "GameFontHighlightSmall")
      cMine:SetPoint("LEFT", 168, 0)
      cMine:SetWidth(90)
      cMine:SetJustifyH("RIGHT")
      cMine:SetTextColor(r, g, b)
      cMine:SetText(formatRateCell(npcRow.mineDrops, npcRow.mineKills))

      local cOthers = acquireText(rowBox, "GameFontHighlightSmall")
      cOthers:SetPoint("LEFT", 262, 0)
      cOthers:SetWidth(90)
      cOthers:SetJustifyH("RIGHT")
      cOthers:SetTextColor(r, g, b)
      cOthers:SetText(formatRateCell(npcRow.othersDrops, npcRow.othersKills))

      local cTotal = acquireText(rowBox, "GameFontHighlightSmall")
      cTotal:SetPoint("LEFT", 356, 0)
      cTotal:SetWidth(86)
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

local function updateModeButtons()
  if not mainFrame then return end
  if currentMode == "active" then
    mainFrame.btnActive:Disable()
    mainFrame.btnHistory:Enable()
  else
    mainFrame.btnActive:Enable()
    mainFrame.btnHistory:Disable()
  end
end

local function updateMinimapButtonPosition()
  if not minimapButton or not _G.Minimap then return end
  local angle = (_G.QuestDropStatDB and _G.QuestDropStatDB.minimapAngle) or 225
  local rad = math.rad(angle)
  local radius = (_G.Minimap:GetWidth() / 2) + 6
  minimapButton:ClearAllPoints()
  minimapButton:SetPoint("CENTER", _G.Minimap, "CENTER", math.cos(rad) * radius, math.sin(rad) * radius)
end

local function createMinimapButton()
  if minimapButton or not _G.Minimap then return end

  local btn = _G.CreateFrame("Button", "QuestDropStatMinimapButton", _G.Minimap)
  btn:SetSize(31, 31)
  btn:SetFrameStrata("MEDIUM")
  btn:SetFrameLevel(8)
  btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  btn:RegisterForClicks("LeftButtonUp")
  btn:RegisterForDrag("LeftButton")

  local icon = btn:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20)
  icon:SetPoint("CENTER", 0, 1)
  icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10_Blue")

  local border = btn:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

  btn:SetScript("OnClick", function()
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
    _G.GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    _G.GameTooltip:AddLine(L["MINIMAP_TOOLTIP_TITLE"], 1, 0.82, 0)
    _G.GameTooltip:AddLine(L["MINIMAP_TOOLTIP_HINT"], 0.85, 0.85, 0.85, true)
    _G.GameTooltip:Show()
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
  local btnActive = _G.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  btnActive:SetSize(104, 22)
  btnActive:SetPoint("TOPLEFT", 12, -34)
  btnActive:SetText(L["TAB_ACTIVE"])
  btnActive:SetScript("OnClick", function()
    currentMode = "active"
    updateModeButtons()
    renderTree()
  end)

  local btnHistory = _G.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  btnHistory:SetSize(104, 22)
  btnHistory:SetPoint("LEFT", btnActive, "RIGHT", 6, 0)
  btnHistory:SetText(L["TAB_HISTORY"])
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

  local btnRefresh = _G.CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  btnRefresh:SetSize(80, 22)
  btnRefresh:SetPoint("RIGHT", btnReset, "LEFT", -6, 0)
  btnRefresh:SetText(L["BTN_REFRESH"])
  btnRefresh:SetScript("OnClick", function()
    Tracker.ScanQuestLog()
    UI.Refresh()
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
end

---Refresh the main UI contents.
function UI.Refresh()
  if not mainFrame then return end
  renderTree()
end

---Refresh UI only if currently visible.
function UI.RefreshIfShown()
  if mainFrame and mainFrame:IsShown() then
    renderTree()
  end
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
  end
end
