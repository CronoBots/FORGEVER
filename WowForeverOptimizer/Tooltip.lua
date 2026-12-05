local ADDON, ns = ...

local function GetTooltipLink(tooltip)
  local link
  if TooltipUtil and TooltipUtil.GetDisplayedItem then
    local ok, _, l = pcall(TooltipUtil.GetDisplayedItem, tooltip)
    if ok then link = l end
  end
  if not link and tooltip.GetItem then
    local ok, _, l = pcall(tooltip.GetItem, tooltip)
    if ok then link = l end
  end
  if ns.isStr(link) then return link end
  return nil
end

local function OnTooltipItem(tooltip)
  if not ns.db or not ns.db.tooltip then return end
  if not tooltip or not tooltip.AddLine then return end
  local link = GetTooltipLink(tooltip)
  if not link then return end

  local ok, new, old, where = pcall(ns.CompareToEquipped, ns, link)
  if not ok or not ns.isNum(new) then return end

  local profile = ns:GetProfile()
  local short = (profile.name:match("–%s*(.+)$")) or profile.name
  local line = string.format("|cff33ccffOptimiseur|r (%s) : %.1f", short, new)

  if where == "porté" or new == old then
    line = line .. "  |cffaaaaaa(porté / identique)|r"
  else
    local diff = new - old
    local pct = old > 0 and (diff / old * 100) or 100
    local color = diff > 0.05 and "00ff00" or (diff < -0.05 and "ff4040" or "aaaaaa")
    line = line .. string.format("  |cff%s%+.1f (%+.0f %%)|r", color, diff, pct)
    if where then line = line .. " |cffaaaaaavs " .. where .. "|r" end
  end
  tooltip:AddLine(line)

  -- ensemble : pièces portées et bonus chiffrés pris en compte
  local sid = ns:ItemSetID(link)
  local set = sid and ns.SETS and ns.SETS[sid]
  if set then
    local worn = ns:EquippedSetCounts(nil)[sid] or 0
    local total = #set.items
    local parts = {}
    for _, b in ipairs(set.b) do
      parts[#parts + 1] = string.format("%s(%d)|r", b[1] <= worn and "|cff00ff00" or "|cff808080", b[1])
    end
    tooltip:AddLine(string.format("|cff33ccffOptimiseur|r ensemble : %d/%d portés, bonus chiffrés %s", worn, total, table.concat(parts, " ")))
  end
end

function ns:InitTooltip()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnTooltipItem)
  else
    GameTooltip:HookScript("OnTooltipSetItem", OnTooltipItem)
    if ItemRefTooltip then ItemRefTooltip:HookScript("OnTooltipSetItem", OnTooltipItem) end
  end
end
