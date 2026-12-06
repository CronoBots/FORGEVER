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

local function shortName(profile)
  return (profile.name:match("–%s*(.+)$")) or profile.name
end

local function gainText(diff, pct)
  local color = diff > 0.05 and "00ff00" or (diff < -0.05 and "ff4040" or "aaaaaa")
  return string.format("|cff%s%+.1f (%+.0f %%)|r", color, diff, pct)
end

-- Lignes ajoutées à l'infobulle, mises en cache par lien (l'infobulle est redessinée très souvent)
local lineCache, lineGen = {}, -1

local function BuildLines(link)
  local lines = {}
  local new, old, where = ns:CompareToEquipped(link)
  if not ns.isNum(new) then return lines end
  local profile, key = ns:GetProfile()

  local line = string.format("|cff33ccffOptimiseur|r (%s) : %.1f", shortName(profile), new)
  if where == "porté" or new == old then
    line = line .. "  |cffaaaaaa(porté / identique)|r"
  else
    local diff = new - old
    local pct = old > 0 and (diff / old * 100) or 100
    line = line .. "  " .. gainText(diff, pct)
    if where then line = line .. " |cffaaaaaavs " .. where .. "|r" end
  end
  lines[#lines + 1] = line

  -- Rang dans le classement des objets du jeu pour cet emplacement (ta spé)
  if ns:Opt("tooltipRank") ~= false then
    local ok, rank, total, label, best = pcall(ns.SlotRank, ns, link, key)
    if ok and rank then
      local col = rank == 1 and "ff8000" or (rank <= 10 and "a335ee" or (rank <= 50 and "0070dd" or "aaaaaa"))
      local r = string.format("|cff33ccffRang|r : |cff%s%s|r sur %d (%s)", col, rank == 1 and "1er" or (rank .. "e"), total, label)
      if rank > 1 and best and best.id and ns.GetItemID(link) ~= best.id then
        r = r .. "  |cffaaaaaameilleur : " .. ns:ItemLinkOrName(best.id) .. "|r"
      end
      lines[#lines + 1] = r
    end
  end

  -- Autres spés de la classe
  if ns:Opt("tooltipSpecs") and where ~= "porté" then
    -- Les deux meilleures autres spés seulement, en court (« Survie +78 % »), pour garder l'infobulle lisible
    local others = {}
    for _, k in ipairs(ns:ClassProfileKeys()) do
      if k ~= key then
        local diff, pct = ns:UpgradeGain(link, k)
        if diff and diff > 0.05 then others[#others + 1] = { k = k, pct = pct } end
      end
    end
    table.sort(others, function(a, b) return a.pct > b.pct end)
    local parts = {}
    for i = 1, math.min(2, #others) do
      local nm = shortName(ns.PROFILES[others[i].k]):gsub("%s*%(.-%)", "")
      parts[#parts + 1] = nm .. string.format(" |cff00ff00+%.0f %%|r", others[i].pct)
    end
    if #others > 2 then parts[#parts + 1] = "+" .. (#others - 2) end
    if #parts > 0 then lines[#lines + 1] = "|cff33ccffAussi en|r " .. table.concat(parts, ", ") end
  end

  -- Ensemble : pièces portées et bonus chiffrés pris en compte
  local sid = ns:ItemSetID(link)
  local set = sid and ns.SETS and ns.SETS[sid]
  if set then
    local worn = ns:EquippedSetCounts(nil)[sid] or 0
    local parts = {}
    for _, b in ipairs(set.b) do
      parts[#parts + 1] = string.format("%s(%d)|r", b[1] <= worn and "|cff00ff00" or "|cff808080", b[1])
    end
    lines[#lines + 1] = string.format("|cff33ccffEnsemble|r : %d/%d portés, bonus chiffrés %s", worn, #set.items, table.concat(parts, " "))
  end

  -- Objet porté : prochaine amélioration disponible en jeu pour cet emplacement
  if where == "porté" or new == old then
    local e = ns:Equipped()
    local slot
    for sl, l in pairs(e.links) do if l == link then slot = sl end end
    if slot and ns.ITEMS_DB then
      for _, r in ipairs(ns:BestInGame(1)) do
        for _, sl in ipairs(r.group.slots) do
          if sl == slot and r.list[1] then
            local x = r.list[1]
            lines[#lines + 1] = string.format("|cff33ccffProchaine amélioration|r : %s %s", ns:ItemLinkOrName(x.d.id), gainText(x.gain, x.pct))
            lines[#lines + 1] = "|cffaaaaaa   " .. ns:SourceText(x.d) .. "|r"
          end
        end
      end
    end
    if slot and ns:IsLocked(slot) then lines[#lines + 1] = "|cffaaaaaaEmplacement verrouillé (Alt + clic droit pour le libérer)|r" end
  end

  -- Où l'obtenir (base intégrée)
  local info = ns.ItemInfo(link)
  if info and info.db and info.db.src ~= "" then
    lines[#lines + 1] = "|cffaaaaaa" .. ns:SourceText(info.db) .. "|r"
  end
  return lines
end

local function OnTooltipItem(tooltip)
  if not tooltip or not tooltip.AddLine then return end
  local link = GetTooltipLink(tooltip)
  if not link then return end
  -- Nom français et niveau requis de l'objet survolé, pour le site (synchroniseur)
  if ns.NoteItem then pcall(ns.NoteItem, ns, link) end
  -- Quantités sur tes personnages et dans la banque de guilde (tous les objets, pas seulement l'équipement)
  if ns.AddCountLines then pcall(ns.AddCountLines, ns, tooltip, tonumber(link:match("item:(%d+)"))) end
  -- Prix à l'hôtel des ventes (dernier scan) et moyenne des jours précédents
  if ns.db and ns.AHPrice then
    local id = tonumber(link:match("item:(%d+)"))
    local okP, price = pcall(ns.AHPrice, ns, id)
    if okP and price then
      local okD, deal, avg = pcall(ns.AHDeal, ns, id, price)
      tooltip:AddDoubleLine("|cff33ccffHôtel des ventes|r", ns.MoneyText(price)
        .. ((okD and avg) and ("  |cffaaaaaa(moy. " .. ns.MoneyText(avg) .. ")|r") or "")
        .. ((okD and deal) and string.format("  |cff00ff00−%.0f %%|r", deal) or ""), 1, 1, 1, 1, 1, 1)
    end
  end
  -- Marchand ou hôtel des ventes : prix d'achat chez le marchand, rachat, et le plus avantageux
  if ns.db and ns.PriceCompare then
    local okV, c = pcall(ns.PriceCompare, ns, tonumber(link:match("item:(%d+)")))
    if okV and c and c.ah then
      if c.buy then tooltip:AddDoubleLine("|cff33ccffMarchand|r", ns.MoneyText(c.buy) .. (c.save and "  |cff40ff40(moins cher à l'HV)|r" or "  |cff40ff40(moins cher ici)|r"), 1, 1, 1, 1, 1, 1) end
      if c.resale then tooltip:AddLine(string.format("|cff40ff40Revente : +%s par unité (marchand → HV)|r", ns.MoneyText(math.floor(c.resale + 0.5)))) end
      if c.sell then
        if c.better then tooltip:AddLine(string.format("|cff40ff40Vends-le à l'HV : +%s de plus qu'au marchand|r", ns.MoneyText(math.floor(c.better + 0.5))))
        else tooltip:AddLine("|cffffd100Vends-le au marchand : il paie plus que l'HV après commission|r") end
      end
    end
  end
  -- Objet que tu sais fabriquer : coût de revient et marge à l'hôtel des ventes
  if ns.db and ns.CraftTooltipLine then
    local okC, line = pcall(ns.CraftTooltipLine, ns, tonumber(link:match("item:(%d+)")))
    if okC and line then tooltip:AddLine("|cffffd100" .. line .. "|r") end
  end
  if not ns.opts or not ns.opts.tooltip then return end
  if lineGen ~= ns.gen then wipe(lineCache); lineGen = ns.gen end
  local lines = lineCache[link]
  if not lines then
    local ok, res = pcall(BuildLines, link)
    lines = ok and res or {}
    if #lines > 0 then lineCache[link] = lines end -- objet pas encore chargé : on réessaiera
  end
  for _, l in ipairs(lines) do tooltip:AddLine(l) end
end

function ns:InitTooltip()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnTooltipItem)
  else
    GameTooltip:HookScript("OnTooltipSetItem", OnTooltipItem)
    if ItemRefTooltip then ItemRefTooltip:HookScript("OnTooltipSetItem", OnTooltipItem) end
  end
end
