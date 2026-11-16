local _, ns = ...

local Tooltip = {}
ns.Tooltip = Tooltip

local installed = false

local function appendUnitStats(tooltip, guid)
  if not tooltip or not guid or ns.Compat.IsSecret(guid) then
    return
  end
  local npcID = ns.Compat.ParseNpcIdFromGUID(guid)
  if not npcID then
    return
  end

  local lines = ns.Tracker.GetNpcTooltipStats(npcID)
  if not lines or #lines == 0 then
    return
  end

  local L = ns.L
  for _, entry in ipairs(lines) do
    local label = entry.itemName
    if entry.totalKills > 0 then
      local leftText = string.format(
        L["TOOLTIP_DROP_LINE"],
        label,
        entry.totalRate,
        entry.totalDrops,
        entry.totalKills
      )
      local rightText = nil
      if entry.mineKills > 0 and entry.mineKills ~= entry.totalKills then
        rightText = string.format("%s %.1f%% (%d/%d)", L["TOOLTIP_CHAR_TAG"], entry.mineRate, entry.mineDrops, entry.mineKills)
      end
      if rightText then
        tooltip:AddDoubleLine(leftText, rightText, 0.3, 0.9, 0.6, 0.75, 0.85, 0.75)
      else
        tooltip:AddLine(leftText, 0.3, 0.9, 0.6)
      end
    elseif entry.isActive then
      tooltip:AddLine(string.format("%s: %s", label, L["NO_DATA"]), 0.6, 0.8, 0.6)
    end
  end
  tooltip:Show()
end

---Install NPC unit tooltip hooks safely across Classic Era and Forever clients.
function Tooltip.Init()
  if installed then return end
  installed = true

  local usesTooltipData = _G.GameTooltip
    and type(_G.GameTooltip.GetPrimaryTooltipData) == "function"
    and _G.TooltipDataProcessor
    and type(_G.TooltipDataProcessor.AddTooltipPostCall) == "function"
    and _G.Enum and _G.Enum.TooltipDataType and _G.Enum.TooltipDataType.Unit

  if usesTooltipData then
    _G.TooltipDataProcessor.AddTooltipPostCall(_G.Enum.TooltipDataType.Unit, function(tooltip, data)
      if tooltip ~= _G.GameTooltip then return end
      if type(data) ~= "table" or ns.Compat.IsSecret(data) then return end
      if data.guid and not ns.Compat.IsSecret(data.guid) then
        appendUnitStats(tooltip, data.guid)
      end
    end)
  elseif _G.GameTooltip and _G.GameTooltip.HasScript and _G.GameTooltip:HasScript("OnTooltipSetUnit") then
    _G.GameTooltip:HookScript("OnTooltipSetUnit", function(tooltip)
      local _, unit = tooltip:GetUnit()
      if unit and _G.UnitGUID then
        appendUnitStats(tooltip, _G.UnitGUID(unit))
      end
    end)
  end
end
