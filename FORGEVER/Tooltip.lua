local ADDON, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

-- Plan, patron, formule : le jeu répond par le lien de l'objet fabriqué (21/12/2026, « c'est le craft le prix affiché à
-- l'HV, pas le plan » : 295 po pour le diadème, le patron en valait 20). Le vrai objet : le numéro de l'infobulle, sinon
-- le plan de cet objet dont le nom est écrit en titre. Renvoie le lien du plan, ou nil.
local books
local function booksOf(made)
  if not books then
    books = {}
    for _, rows in pairs(ns.RECIPES or {}) do
      for _, raw in ipairs(rows) do
        local item, book = raw:match("^%d+|%d*|(%d+)|(%d+)|")
        item, book = tonumber(item), tonumber(book)
        if item and book then books[item] = books[item] or {}; table.insert(books[item], book) end
      end
    end
  end
  return books[made]
end
local function planLink(tooltip, link)
  local made = tonumber(link:match("item:(%d+)"))
  if not made then return nil end
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local okD, data = pcall(function() return tooltip.GetTooltipData and tooltip:GetTooltipData() end)
  data = okD and type(data) == "table" and data or {}
  local plan = ns.isNum(data.id) and data.id ~= made and data.id or nil
  local list = not plan and booksOf(made)
  if list then
    local first = type(data.lines) == "table" and data.lines[1]
    local title = type(first) == "table" and first.leftText
    local name = info(made)
    if not (ns.isStr(title) and ns.isStr(name)) or title == name then return nil end
    for _, b in ipairs(list) do if info(b) == title then plan = b end end
    -- (nom du plan pas encore chargé : « Patron : Diadème… » finit par celui de l'objet)
    if not plan and #list == 1 and title:sub(-#name) == name then plan = list[1] end
  end
  if not plan then return nil end
  local _, l = info(plan)
  return ns.isStr(l) and l or "item:" .. plan
end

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
  if ns.isStr(link) then return planLink(tooltip, link) or link end
  return nil
end
ns._TipLink = GetTooltipLink

local function shortName(profile)
  return (profile.name:match("–%s*(.+)$")) or profile.name
end

-- Réglages › Le gain se compte : sur la pièce portée, sur tout l'équipement (score de toutes tes pièces), ou les deux
local wornTotal = { t = -10, key = nil, v = 0 }
local function totalWorn(key)
  local now = GetTime and GetTime() or 0
  if wornTotal.key == key and now - wornTotal.t < 2 then return wornTotal.v end
  -- (la même mesure que partout : chaque pièce avec son propre toucher et sa propre expertise, bonus d'ensemble compris.
  -- Avant le 24/12/2026, près du plafond, le toucher de tes pièces ne comptait presque plus et le « % en tout » gonflait.)
  local ok, v = pcall(ns.EquippedScore, ns, key)
  v = ok and ns.isNum(v) and v or 0
  wornTotal.t, wornTotal.key, wornTotal.v = now, key, v
  return v
end
ns._TotalWorn = totalWorn -- (tests)
local function gainBare(diff, pct, key)
  local color = diff > 0.05 and "00ff00" or (diff < -0.05 and "ff4040" or "aaaaaa")
  local mode = ns.Confort and ns:Confort("tipMode") or "item"
  if mode ~= "item" and key then
    local all = totalWorn(key)
    if all > 0 then
      local whole = diff / all * 100
      if mode == "overall" then return string.format("|cff%s%+.1f (%+.1f %% %s)|r", color, diff, whole, ns.FrEn("en tout", "overall")) end
      return string.format("|cff%s%+.1f (%+.0f %% · %+.1f %% %s)|r", color, diff, pct, whole, ns.FrEn("en tout", "overall"))
    end
  end
  return string.format("|cff%s%+.1f (%+.0f %%)|r", color, diff, pct)
end
-- Réglages › Apparence › Signes en plus des couleurs : une flèche du jeu (sa police n'a pas les triangles)
local function gainText(diff, pct, key)
  local t = gainBare(diff, pct, key)
  if math.abs(diff) <= 0.05 or not (ns.ConfortOn and ns:ConfortOn("colorSigns")) then return t end
  return "|TInterface\\Buttons\\Arrow-" .. (diff > 0 and "Up" or "Down") .. "-Up:12:12|t " .. t
end

-- Lignes ajoutées à l'infobulle, mises en cache par lien (l'infobulle est redessinée très souvent)
local lineCache, lineGen, lineSets = {}, -1, nil -- (lineSets : version des ensembles enregistrés, Ensembles.lua)

-- Bloc de l'addon, regroupé sous un titre : chaque ligne = { gauche, droite (facultatif) }
local GREY = "|cff9d9d9d"
local function best_id_of(b) return b and b.id end
local function rankText(rank, total, pair)
  local col = rank == 1 and "ff8000" or (rank <= 10 and "a335ee" or (rank <= 50 and "0070dd" or "9d9d9d"))
  return string.format("|cff%s%s|r%s / %d", col, rank == 1 and (pair and "1er (paire)" or "1er") or (rank .. "e"), GREY, total) .. "|r"
end

-- Infobulles allégées (23/12/2026, « comment alléger la description d'un objet ») : une pièce sans intérêt pour ta spé tient
-- en une ligne, une pièce moins bonne ne cite plus la meilleure du jeu. Maj enfoncée : tout le détail.
local function isShort() return not ns._sheetAll and ns.ConfortOn and ns:ConfortOn("tipShort") and not (IsShiftKeyDown and IsShiftKeyDown()) and true or false end
-- Aucune stat, seulement un effet (carotte de monture, insigne JcJ) : la note ne sait rien en dire, et « inutile » serait faux
-- (23/12/2026, capture : « les commentaires sont bizarres et inutiles »)
local function onlyEffect(link)
  local t = ns:GetItemStatTable(link)
  if type(t) ~= "table" then return false end
  for _, v in pairs(t) do if ns.isNum(v) and v > 0 then return false end end
  return true
end
-- Cet objet est-il sur toi (ou sa copie exacte) ? Une même note ne suffit pas : ce peut être une autre pièce de même valeur
local function isWorn(link)
  local id = ns.GetItemID(link)
  for _, l in pairs(ns:Equipped().links) do if l == link or id and ns.GetItemID(l) == id then return true end end
  return false
end
local function BuildLines(link, short)
  local lines = {}
  local new, old, where = ns:CompareToEquipped(link)
  if not ns.isNum(new) then return lines end
  local profile, key = ns:GetProfile()
  local worn = where == "porté" or new == old and isWorn(link)
  local effect = math.abs(new) < 0.05 and onlyEffect(link)
  if effect and short then lines.useless, lines.effect = true, true; return lines end

  -- Pièce que ta classe ne porte à aucun niveau : ni gain ni rang, ils la faisaient passer pour une amélioration
  local base = ns.ItemInfo(link)
  base = base and base.db
  if base and not worn and ns.ClassCanWear and ns.PlayerInfo and ns:PlayerInfo().class and not ns.ClassCanWear(base, ns:PlayerInfo().class, 60) then
    lines[1] = { ns.TIP_BRAND, GREY .. ns.FrEn("ta classe ne peut pas le porter", "your class cannot wear it") .. "|r" }
    lines.useless, lines.basics = true, 1
    if base.src ~= "" then lines.source = GREY .. ns:SourceText(base) .. "|r" end
    return lines
  end

  -- Titre, puis une ligne par spécialisation de la classe (la tienne d'abord) : rang, score, gain
  local rank, total, label, best, pair
  if ns:Opt("tooltipRank") ~= false then
    local ok, r, t, l, b, pr = pcall(ns.SlotRank, ns, link, key, new)
    if ok and r then rank, total, label, best, pair = r, t, l, b, pr end
  end
  local why = ns.BisReason and ns:BisReason(ns.GetItemID(link), key)
  -- (l'emplacement n'est pas répété : le jeu l'écrit déjà en haut de l'infobulle)
  lines[#lines + 1] = { ns.TIP_BRAND, why and (GREY .. why .. "|r") or nil }
  local function specLine(k, isMine)
    local n, o = new, old
    if not isMine then n, o = ns:CompareToEquipped(link, k) end
    if not ns.isNum(n) then return end
    local r, t, pr
    if ns:Opt("tooltipRank") ~= false then
      if isMine then r, t, pr = rank, total, pair else
        local ok, rr, tt, _, _, pp = pcall(ns.SlotRank, ns, link, k, n)
        if ok then r, t, pr = rr, tt, pp end
      end
    end
    if not isMine and n < 0.05 and (o or 0) < 0.05 then return end -- objet sans intérêt pour cette spé : pas de ligne
    local nm = shortName(ns.PROFILES[k] or profile):gsub("%(alternance mêlée / distance%)", "(hybride)")
    local right
    if n < 0.05 then
      -- Aucune stat utile pour cette spé : pas de rang ni de pourcentage trompeurs
      right, r = GREY .. (effect and "effet non noté" or "inutile") .. "|r", nil
    elseif worn then right = isMine and (GREY .. "porté|r") or ""
    else
      local diff = n - (o or 0)
      local pct = ns:GainPct(diff, o, k)
      if isMine then right = gainText(diff, pct, k)
      else -- autres spés : le pourcentage suffit
        local color = diff > 0.05 and "00ff00" or (diff < -0.05 and "ff4040" or "aaaaaa")
        right = string.format("|cff%s%+.0f %%|r", color, pct)
      end
    end
    lines[#lines + 1] = { (isMine and "|cffffffff" or "|cffc8c8c8") .. nm .. "|r" .. (short and n < 0.05 and "" or string.format("%s  %.1f|r", GREY, n)),
      (r and rankText(r, t, pr) or "") .. ((right ~= "" and r) and "  " or "") .. right }
  end
  specLine(key, true)
  if ns:Opt("tooltipSpecs") then
    local hidden = ns.ConfortChar and ns.ConfortChar().tipSpecsHidden or {}
    for _, k in ipairs(ns:ClassProfileKeys()) do
      if k ~= key and not hidden[k] then pcall(specLine, k, false) end
    end
  end
  -- Meilleur que la pièce de l'ensemble enregistré d'une autre spé (la flèche bleue des sacs)
  if ns.OtherSetGain and ns:ConfortOn("setArrows") then
    local ok, k, _, pct = pcall(ns.OtherSetGain, ns, link)
    if ok and k then lines[#lines + 1] = { "|cff59b8ffMieux pour ton ensemble " .. ns.SpecShortName(k) .. "|r", string.format("|cff59b8ff%+.0f %%|r", pct) } end
  end
  -- Emplacement comparé : seulement quand il y a un choix (anneaux, bijoux, armes), dans le titre
  if not worn and label and ns.isStr(where) and where:find("%d") then
    lines[1][2] = GREY .. (why and (why .. " · ") or "") .. "vs " .. where .. "|r"
  end

  lines.useless = new < 0.05
  lines.worse = not worn and new <= (old or 0) + 0.05
  if short and lines.useless and not worn then return lines end
  local basics = #lines

  -- Toucher : part utile sous le plafond (c'est elle qui compte dans le score, et elle bouge avec ton équipement)
  local hitStat = ns:GetItemStatTable(link) and ns:HitOf(link) or nil -- (toucher à distance compris, pour qui tire)
  if ns.isNum(hitStat) and hitStat > 0 and profile.hit and ns.db and ns.db.caps then
    local per = ns:RatingPerPercent("HIT")
    local cap = ns:HitCap(profile)
    local _, curPct = ns:GetCurrentHit(profile.hit)
    local itemPct = hitStat / (per > 0 and per or 1)
    -- Pièce que la comparaison remplace vraiment (« where ») : même toucher retiré que dans le score
    local eq, removed = ns:Equipped().links, 0
    if where == "deux mains" then removed = ns:HitOf(eq[16]) + ns:HitOf(eq[17])
    else for sl, nm in pairs(ns.SLOT_NAMES) do if nm == where then removed = ns:HitOf(eq[sl]) end end end
    local without = (curPct or 0) - (worn and itemPct or removed / (per > 0 and per or 1))
    local useful = math.max(0, math.min(itemPct, cap - without))
    local all = useful >= itemPct - 0.05
    lines[#lines + 1] = { all and string.format("Toucher : |cff40ff40%.1f %% utile|r", useful)
        or string.format("Toucher : |cffffd100%.1f %% utile sur %.1f %%|r", useful, itemPct),
      string.format("%stu es à %.1f / %g %%|r", GREY, curPct or 0, cap) }
  end
  -- Expertise : pareil, la part utile sous l'objectif
  local expStat = (ns:GetItemStatTable(link) or {}).EXP
  local expCap = ns.isNum(expStat) and expStat > 0 and ns.ExpCap and ns:ExpCap(profile) or nil
  if expCap then
    local per = ns:RatingPerPercent("EXP")
    per = per > 0 and per or 1
    local _, curPct = ns:GetCurrentExp()
    local itemPct = expStat / per
    local eq, removed = ns:Equipped().links, 0
    if where == "deux mains" then removed = ns:ExpOf(eq[16]) + ns:ExpOf(eq[17])
    else for sl, nm in pairs(ns.SLOT_NAMES) do if nm == where then removed = ns:ExpOf(eq[sl]) end end end
    local without = (curPct or 0) - (worn and itemPct or removed / per)
    local useful = math.max(0, math.min(itemPct, expCap - without))
    lines[#lines + 1] = { useful >= itemPct - 0.05 and string.format(ns.FrEn("Expertise : |cff40ff40%.1f %% utile|r", "Expertise: |cff40ff40%.1f%% useful|r"), useful)
        or string.format(ns.FrEn("Expertise : |cffffd100%.1f %% utile sur %.1f %%|r", "Expertise: |cffffd100%.1f%% useful of %.1f%%|r"), useful, itemPct),
      string.format(ns.FrEn("%stu es à %.1f / %g %%|r", "%syou are at %.1f / %g%%|r"), GREY, curPct or 0, expCap) }
  end

  -- Objet porté : prochaine amélioration disponible en jeu ; sinon, le meilleur objet de l'emplacement
  local nextUp
  if worn then
    local e = ns:Equipped()
    local slot
    for sl, l in pairs(e.links) do if l == link then slot = sl end end
    -- Copie identique dans les sacs : même objet que celui porté, même conseil
    if not slot then
      local id = ns.GetItemID(link)
      for sl, l in pairs(e.links) do if id and ns.GetItemID(l) == id then slot = sl end end
    end
    if slot and ns.ITEMS_DB then
      for _, r in ipairs(ns:BestInGame(1)) do
        for _, sl in ipairs(r.group.slots) do
          -- Anneaux / bijoux : l'amélioration remplace l'objet le plus faible de la paire ; on ne l'affiche
          -- que sur l'objet qu'elle bat vraiment (sinon le 1er de la liste affichait « +16 » à tort)
          if sl == slot and r.list[1] and (not r.list[1].s or r.list[1].s > new + 0.05) then nextUp = r.list[1] end
        end
      end
    end
    if nextUp then
      local g = nextUp.s and (nextUp.s - new) or nextUp.gain
      -- (pas « Amélioration » seul, que l'anglais lit comme la spé du chaman)
      lines[#lines + 1] = { ns.FrEn("Amélioration : ", "Upgrade: ") .. ns:ItemLinkOrName(nextUp.d.id), gainText(g, ns:GainPct(g, new)) }
      lines[#lines + 1] = { GREY .. "   " .. ns:SourceText(nextUp.d) .. "|r" }
      if rank == 1 and ns.UpgradeContext and ns:UpgradeContext(nextUp.d.id) then
        lines[#lines + 1] = { "|cffffd100   Gain dû seulement à ton toucher au-dessus du plafond : ta pièce reste la meilleure dans l'absolu.|r" }
      end
    end
    if slot and ns:IsLocked(slot) then lines[#lines + 1] = { GREY .. "Emplacement verrouillé (Alt + clic droit pour le libérer)|r" } end
  end
  local sameAsNext = nextUp and (nextUp.d.id == best_id_of(best) or math.abs((nextUp.s or (new + nextUp.gain)) - (best and best.s or 0)) < 0.1)
  if not (short and lines.worse) and rank and rank > 1 and best and best.id ~= ns.GetItemID(link) and not sameAsNext then
    -- (sur l'objet porté : ce que tu gagnerais ; sinon son score, à comparer à celui de l'objet)
    -- (récompense JcJ d'un rang que tu n'as pas : dit à côté de son nom, 25/12/2026)
    local need = ns:PvPRankRequired(ns.DBItem(best.id))
    local ask = need > ns:PvPRank() and " |cffffa64d(" .. ns.FrEn("rang ", "rank ") .. need .. ")|r" or ""
    -- Même nom que l'objet survolé (capture du 25/12/2026 : la pièce d'artisanat et celle du palier de raid s'appellent
    -- pareil, « Meilleur : » semblait nommer l'objet lui-même) : d'où vient l'autre, pour les distinguer
    local names = ns.ITEMS_NAME or {}
    local mine, theirs = names[ns.GetItemID(link) or 0], names[best.id]
    if ns.isStr(mine) and mine == theirs then
      local okS, src = pcall(ns.SourceText, ns, ns.DBItem(best.id))
      ask = ask .. " " .. GREY .. "(" .. (okS and ns.isStr(src) and src ~= "" and src or ns.FrEn("autre version, même nom", "other version, same name")) .. ")|r"
    end
    lines[#lines + 1] = { "Meilleur : " .. ns:ItemLinkOrName(best.id) .. ask,
      worn and new > 0 and gainText(best.s - new, (best.s - new) / new * 100) or string.format("%s%.1f|r", GREY, best.s), best = true }
  end

  lines.basics = basics -- (comparaison à côté d'un autre objet, version courte : le score et le rang seulement)

  -- Où l'obtenir (ligne affichée seulement sur un objet que tu n'as pas, voir OnTooltipItem). Les pièces et les bonus
  -- d'ensemble ne sont plus redits ici : le jeu les donne juste au-dessus.
  local info = ns.ItemInfo(link)
  if not worn and info and info.db and info.db.src ~= "" then lines.source = GREY .. ns:SourceText(info.db) .. "|r" end
  return lines
end

-- Objet lié (« Lié », lié au compte) : il ne se vend pas à l'HV, pas de conseil de vente
local BOUND
local function isBound(tooltip)
  if not BOUND then
    BOUND = { ["Lié"] = true, ["Soulbound"] = true }
    for _, k in ipairs({ "ITEM_SOULBOUND", "ITEM_ACCOUNTBOUND", "ITEM_BNETACCOUNTBOUND", "ITEM_BIND_TO_ACCOUNT", "ITEM_BIND_TO_BNETACCOUNT" }) do
      local v = rawget(_G, k)
      if ns.isStr(v) then BOUND[v] = true end
    end
  end
  -- (sans fonction créée à chaque ligne : l'infobulle d'un bouton survolé se refait plusieurs fois par seconde)
  if not tooltip.GetName then return false end
  local okN, name = pcall(tooltip.GetName, tooltip)
  if not (okN and ns.isStr(name)) then return false end
  for i = 2, 8 do
    local fs = rawget(_G, name .. "TextLeft" .. i)
    if fs and fs.GetText then
      local okT, t = pcall(fs.GetText, fs)
      if okT and ns.isStr(t) and BOUND[t] then return true end
    end
  end
  return false
end
ns._TooltipBound = isBound -- pour les tests

-- « BiS · Pré-raid » : pour quelles classes et spés l'objet est dans les cinq premiers (Items.lua, BisSpecs), dans la
-- couleur de la classe, le rang dans la couleur de qualité correspondante (présentation demandée le 10/12/2026). Les spés
-- d'une classe au même rang tiennent sur une ligne, et une ligne seule rejoint le titre (infobulle trop longue, capture
-- du 11/12/2026). Utile pour partager un butin : objet déjà lié, seule ta classe compte. Pas dans les infobulles de
-- comparaison, déjà longues.
local BIS_COLORS = { "ff8000", "a335ee", "0070dd", "1eff00", "ffffff" }
local CLASS_LABEL
local function classLabel(class)
  if not CLASS_LABEL then
    CLASS_LABEL = {}
    for _, p in pairs(ns.PROFILES) do if p.class then CLASS_LABEL[p.class] = p.name:match("^(.-)%s*–") end end
  end
  return CLASS_LABEL[class] or class
end
local function BisLines(id, bound, which)
  local rows = ns.BisSpecs and ns:BisSpecs(id, which)
  if not rows then return nil end
  local mine, groups, at = ns:PlayerInfo().class, {}, {}
  -- Réglages : seulement ta classe, ou seulement ta spé (une ligne « toutes les spés » de ta classe la comprend)
  local onlySpec = ns.ConfortOn and ns:ConfortOn("bisTipSpec")
  local onlyClass = onlySpec or (ns.ConfortOn and ns:ConfortOn("bisTipClass"))
  local active = onlySpec and ns:GetProfileKey()
  for _, x in ipairs(rows) do
    local keep = (not bound and not onlyClass) or x.class == mine
    if keep and onlySpec and x.key and x.key ~= active then keep = false end
    if keep then
      local k = x.class .. x.rank
      local g = at[k]
      if not g then g = { class = x.class, rank = x.rank, specs = {} }; at[k] = g; groups[#groups + 1] = g end
      if x.spec then g.specs[#g.specs + 1] = x.spec end
    end
  end
  if #groups == 0 then return nil end
  local title, out = which == "raid" and "|cffffd100BiS · Raid|r" or which == "pvp" and "|cffffd100BiS · PvP|r" or "|cffffd100BiS · Pré-raid|r", {}
  for _, g in ipairs(groups) do
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[g.class]
    local hex = c and string.format("%02x%02x%02x", math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5)) or "ffffff"
    local who = "|cff" .. hex .. classLabel(g.class) .. " · " .. (#g.specs > 0 and table.concat(g.specs, ", ") or "toutes les spés") .. "|r"
    local rank = "|cff" .. BIS_COLORS[g.rank] .. (g.rank == 1 and "BiS" or (g.rank .. "e BiS")) .. "|r"
    if #groups == 1 then return { { title, who .. (g.rank > 1 and ("  " .. rank) or "") } } end
    out[#out + 1] = { who, rank }
  end
  table.insert(out, 1, { title, which ~= "pvp" and (GREY .. "5 sources|r") or "" }) -- (la liste JcJ n'a qu'une source)
  return out
end
ns._BisLines = BisLines -- pour les tests
local function isCompareTip(tt)
  return tt == rawget(_G, "ShoppingTooltip1") or tt == rawget(_G, "ShoppingTooltip2")
    or tt == rawget(_G, "ItemRefShoppingTooltip1") or tt == rawget(_G, "ItemRefShoppingTooltip2")
end

local function tipData(tooltip)
  local ok, data = pcall(function() return tooltip.GetTooltipData and tooltip:GetTooltipData() end)
  return ok and type(data) == "table" and data or nil
end
-- Le jeu écrit-il déjà « Prix de vente » dans cette infobulle ?
local function showsPrice(tooltip)
  local data = tipData(tooltip)
  local kind = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.SellPrice or 11
  for _, l in ipairs(data and type(data.lines) == "table" and data.lines or {}) do
    if ns.isNum(l.type) and l.type == kind and ns.isNum(l.price) and l.price > 0 then return true end
  end
  return false
end
-- Objet survolé dans tes sacs ou sur toi : taille de la pile, suffixe à l'hôtel des ventes (« … du singe »), vrai
local function heldItem(tooltip)
  local data = tipData(tooltip)
  local guid = data and data.guid
  if not (ns.isStr(guid) and C_Item and C_Item.GetItemLocation) then return 1, nil, false end
  local okL, loc = pcall(C_Item.GetItemLocation, guid)
  if not (okL and loc) then return 1, nil, false end
  local okN, n = pcall(C_Item.GetStackCount or function() end, loc)
  local okK, key = pcall(C_AuctionHouse and C_AuctionHouse.GetItemKeyFromItem or function() end, loc)
  return okN and ns.isNum(n) and n > 1 and n or 1, okK and type(key) == "table" and key.itemSuffix or nil, true
end
-- Le titre de notre partie d'une infobulle : le logo puis le nom (31/12/2026, « le logo forgever devant FORGEVER »)
ns.TIP_BRAND = "|TInterface\\AddOns\\FORGEVER\\Media\\logo:16:16:0:0|t |cff33ccffFORGEVER|r"
-- Ce que l'objet rapporte : chez le marchand, à l'hôtel des ventes (avec l'âge du prix), le plus rentable en vert
-- (commission de 5 % comptée) ; la pile entière entre parenthèses. Demande du 11/12/2026. Le jeu écrit déjà son « Prix de
-- vente » : celui du marchand n'est redit que s'il est le plus rentable des deux.
-- La ligne « Prix de vente » du jeu retirée (31/12/2026, « faut-il encore afficher le prix comme sans l'addon si on
-- l'optimise en dessous ? » — « oui, masque-la ») : le jeu demande avant d'écrire chacune de ses lignes, et celle-là
-- est refusée sur ses deux infobulles d'objet. Le total refusé est gardé (gamePrice) ; notre ligne « Marchand » le
-- remplace, et si elle n'est finalement pas écrite, la ligne du jeu est remise telle quelle (OnTooltipItem).
local gamePrice, vendorDone = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })
local ONE_PRICE_TIPS = { GameTooltip = true, ItemRefTooltip = true }
local function hideGamePrice(tooltip, line)
  if not (ns.db and ns.AHPriceInfo and ns.ConfortOn and ns:ConfortOn("tipOnePrice")) then return end
  if ns:UsageMode() == "guild" then return end -- (guilde seulement : nous n'écrivons rien, le jeu garde sa ligne)
  if type(tooltip) ~= "table" or type(line) ~= "table" or not (ns.isNum(line.price) and line.price > 0) then return end
  local name = tooltip.GetName and tooltip:GetName()
  if not (ns.isStr(name) and ONE_PRICE_TIPS[name]) then return end
  gamePrice[tooltip] = line.price
  return true
end
ns._HideGamePrice = hideGamePrice -- (tests)
-- (31/12/2026 : toujours en texte. La remettre par le cadre d'argent du jeu — SetTooltipMoney — laissait notre trace
-- sur ce cadre, que le jeu réutilise ensuite pour ses propres prix : erreur « secret number value (execution tainted by
-- 'FORGEVER') » dans MoneyFrame.lua, relevée 23 fois dans les sauvegardes. On ne touche plus jamais à ce cadre.)
local function putGamePriceBack(tooltip, price)
  local label = rawget(_G, "SELL_PRICE")
  label = ns.isStr(label) and label or ns.FrEn("Prix de vente", "Sell Price")
  tooltip:AddLine(label .. ns.FrEn(" : ", ": ") .. ns.MoneyText(price), 1, 1, 1) -- (au cuivre près, comme le jeu)
end
local function SellLines(tooltip, id, link, head, dbl, n, suffix, bound, counted)
  local sell = ns:VendorSellPrice(link) or ns:VendorSellPrice(id)
  -- (ligne du jeu retirée : son total fait foi, et notre ligne « Marchand » est toujours écrite)
  local hiddenTotal = gamePrice[tooltip]
  if hiddenTotal and not sell then sell = math.floor(hiddenTotal / math.max(n, 1)) end
  -- (pile dont le jeu ne dit pas le nombre — lien, courrier, échange : son total le donne quand il tombe juste)
  if hiddenTotal and not counted and sell and sell > 0 and hiddenTotal > sell and hiddenTotal % sell == 0 and hiddenTotal / sell <= 1000 then
    n = math.floor(hiddenTotal / sell)
  end
  local price, t
  -- (31/12/2026, « pour les objets gris pas besoin de marquer le prix de vente à l'HV » : un objet gris part au marchand)
  local grey = ns.isStr(link) and link:find("|cff9d9d9d", 1, true) ~= nil
  if not grey and C_Item and C_Item.GetItemQualityByID then
    local okQ, q = pcall(C_Item.GetItemQualityByID, id)
    grey = okQ and q == 0
  end
  if not bound and not grey then price, t = ns:AHPriceInfo(id, link, suffix) end
  local vendor = sell
  if sell and not hiddenTotal and showsPrice(tooltip) and not (price and price * (1 - ns.AHCutRate()) <= sell) then sell = nil end
  if not (sell or price) then return end
  head()
  -- (31/12/2026, « il faut le prix unitaire… le prix de vente est pas pro ») : le prix d'une pièce d'abord, puis en
  -- gris « ×6 : » et le total de la pile ; le nom à gauche en doré comme « Sert en », le montant aligné à droite
  local function amount(p, best)
    local c, r = best and "|cff40ff40" or "", best and "|r" or ""
    return c .. ns.MoneyShort(p) .. r .. (n > 1 and string.format(" |cff9a9a9a×%d :|r ", n) .. c .. ns.MoneyShort(p * n) .. r or "")
  end
  local atAH = price and price * (1 - ns.AHCutRate()) > (vendor or 0)
  local VENDOR, AH = ns.FrEn("Marchand", "Vendor"), ns.FrEn("Hôtel des ventes", "Auction house")
  -- (pile : le jeu n'écrit que le total, la ligne du marchand donne donc toujours le prix d'une pièce)
  -- (31/12/2026, « du coup détaillé professionnellement dans la partie FORGEVER » : la ligne du jeu reste intacte, et
  -- notre partie donne le même détail pour les deux, prix d'une pièce puis total de la pile)
  if not sell and vendor and n > 1 then sell = vendor end
  if sell then dbl("|cffffd100" .. VENDOR .. "|r", amount(sell, price and not atAH)); vendorDone[tooltip] = true end
  if not price then return end
  -- (la date du prix à côté, toujours : jour/mois, mois/jour en anglais ; demande du 24/12/2026)
  local day = ns.isNum(t) and t > 0 and date and ns.Date("%d/%m", t) or nil
  -- Combien il y en avait à cette lecture (25/12/2026 : « c'est possible de savoir combien il y en avait à l'HV lors de
  -- la dernière analyse ? ») : seulement le nombre compté à la lecture qui donne ce prix
  local stock
  if not suffix and ns.AHCountInfo and ns.isNum(t) then
    local cn, ct = ns:AHCountInfo(id)
    if cn and ct and math.abs(ct - t) < 120 then stock = string.format(ns.FrEn("%d en vente", "%d for sale"), cn) end
  end
  dbl("|cffffd100" .. AH .. "|r" .. (day and (" |cff9a9a9a· " .. day .. "|r") or "") .. (stock and (" |cff9a9a9a· " .. stock .. "|r") or ""),
    amount(price, vendor and atAH))
end

-- Ligne « où l'obtenir » d'un objet de la base, gardée jusqu'au prochain changement (même texte qu'avec le score)
local srcCache, srcGen = {}, nil
ns._SourceChanged = function() wipe(srcCache); wipe(lineCache) end -- (butin ou marchand vu en jeu : Verification.lua)
local function sourceLine(link)
  if srcGen ~= ns.valGen then wipe(srcCache); srcGen = ns.valGen end
  local s = srcCache[link]
  if s == nil then
    local okI, info = pcall(ns.ItemInfo, link)
    local d = okI and info and info.db
    local okS, text = false, nil
    if d and ns.isStr(d.src) and d.src ~= "" then okS, text = pcall(ns.SourceText, ns, d)
    elseif d and d.id and ns.SOURCE_NOTE and ns.SOURCE_NOTE[d.id] then okS, text = true, ns.Tr(ns.SOURCE_NOTE[d.id]) end
    s = okS and ns.isStr(text) and text ~= "Source inconnue" and (GREY .. text .. "|r") or false
    srcCache[link] = s
  end
  return s or nil
end

-- Selon l'endroit (demande du 24/12/2026) : sur une page de l'addon, l'infobulle ne redit pas ce que la page montre
-- déjà. Le cadre survolé (ou un de ses parents) le déclare dans « tipHas » : { source, best, craft, sell, bis } ; sans
-- déclaration, une page de la fenêtre principale montre au moins d'où vient l'objet. Maj enfoncé : tout revient.
local HUB_HAS = { source = true }
local function tipPlace(tooltip)
  local o = tooltip.GetOwner and tooltip:GetOwner()
  local has
  for _ = 1, 16 do
    if type(o) ~= "table" then return nil end
    has = has or rawget(o, "tipHas")
    local n = o.GetName and o:GetName()
    if n == "WFOHubFrame" then return type(has) == "table" and has or HUB_HAS end
    o = o.GetParent and o:GetParent()
  end
  return nil
end
ns._TipPlace = tipPlace -- (tests)

-- Filet au-dessus du bloc « FORGEVER » (demande du 24/12/2026) : un trait fin sur la ligne vide qui le précède, pour
-- le détacher du texte du jeu. Un trait par infobulle, rangé dès qu'elle se vide ou se ferme.
local rules = setmetatable({}, { __mode = "k" })
local function tipRule(tooltip)
  if not (tooltip.NumLines and tooltip.GetName and tooltip.CreateTexture and tooltip.HookScript) then return end
  local n, name = tooltip:NumLines(), tooltip:GetName()
  local line = ns.isNum(n) and ns.isStr(name) and rawget(_G, name .. "TextLeft" .. n)
  if type(line) ~= "table" then return end
  local r = rules[tooltip]
  if not r then
    -- (31/12/2026, « mets le trait en doré » : le doré des noms de ligne, plus le bleu du titre)
    -- (deux moitiés : plein au milieu, estompé aux deux bouts, comme les filets du jeu ; sans dégradé, un trait uni)
    local function half(from, to)
      local t = tooltip:CreateTexture(nil, "ARTWORK")
      t:SetColorTexture(1, 1, 1, 1); t:SetHeight(1)
      if not (CreateColor and pcall(t.SetGradient, t, "HORIZONTAL", CreateColor(1, 0.82, 0, from), CreateColor(1, 0.82, 0, to))) then
        t:SetColorTexture(1, 0.82, 0, 0.6)
      end
      return t
    end
    r = { half(0, 0.9), half(0.9, 0) }
    local function size()
      local w = tooltip.GetWidth and tooltip:GetWidth()
      w = math.max(2, ((ns.isNum(w) and w or 200) - 20) / 2)
      r[1]:SetWidth(w); r[2]:SetWidth(w)
    end
    r.size = size
    rules[tooltip] = r
    local function hide() r[1]:Hide(); r[2]:Hide() end
    tooltip:HookScript("OnTooltipCleared", hide)
    tooltip:HookScript("OnHide", hide)
    tooltip:HookScript("OnSizeChanged", function() pcall(size) end)
  end
  r[1]:ClearAllPoints(); r[2]:ClearAllPoints()
  r[1]:SetPoint("LEFT", line, "LEFT", 0, 0); r[2]:SetPoint("LEFT", r[1], "RIGHT", 0, 0)
  pcall(r.size)
  r[1]:Show(); r[2]:Show()
end
ns._TipRule = function(tooltip) local r = rules[tooltip]; return r and r[1], r and r[2] end -- (tests)

local OnTooltipItemBody
local function OnTooltipItem(tooltip, ...)
  vendorDone[tooltip] = nil
  local ok, err = pcall(OnTooltipItemBody, tooltip, ...)
  -- (ligne du jeu retirée et notre « Marchand » pas écrit — autre présentation, page qui donne déjà le prix, erreur… :
  -- la ligne du jeu revient)
  local price = gamePrice[tooltip]
  gamePrice[tooltip] = nil
  if price and not vendorDone[tooltip] then pcall(putGamePriceBack, tooltip, price) end
  if not ok then error(err, 0) end
end
OnTooltipItemBody = function(tooltip)
  if not tooltip or not tooltip.AddLine then return end
  -- Guilde seulement : aucune ligne dans les infobulles
  if ns:UsageMode() == "guild" then return end
  local link = GetTooltipLink(tooltip)
  if not link then return end
  local id = tonumber(link:match("item:(%d+)"))
  local lines
  local short = isShort()
  if ns.opts and ns.opts.tooltip and not (ns.Yielded and ns.Yielded("tooltip")) then
    -- (gardées tant que la valeur des objets ne change pas : du butin ou des munitions dans les sacs ne les refont pas)
    if lineGen ~= ns.valGen or lineSets ~= ns._setGen then wipe(lineCache); lineGen, lineSets = ns.valGen, ns._setGen end
    local ck = short and "s" .. link or link
    lines = lineCache[ck]
    if not lines then
      ns._unloadedName = false
      local ok, res = pcall(BuildLines, link, short)
      lines = ok and res or {}
      -- Objet ou nom pas encore chargé par le jeu : pas mis en cache, on refait au prochain affichage
      if #lines > 0 and not ns._unloadedName then lineCache[ck] = lines end
    end
  end
  local function dbl(a, b)
    if tooltip.AddDoubleLine then ns.TrAdd2(tooltip, a, b, 1, 1, 1, 1, 1, 1) else ns.TrAdd(tooltip, a .. "  " .. b) end
  end
  local n, suffix, held = heldItem(tooltip)
  local counted = held
  -- (version courte : rien que la page montre déjà, et sur un objet à toi rien sur la façon de l'obtenir)
  local okP, has = pcall(tipPlace, tooltip)
  has = short and okP and has or nil
  local own = short and held or false
  -- (tu en as un dans tes sacs : d'où il vient ne t'apprend plus rien)
  if short and not held and C_Item and C_Item.GetItemCount then
    local okC, c = pcall(C_Item.GetItemCount, id)
    held = okC and ns.isNum(c) and c > 0
  end
  local bound = isBound(tooltip)
  local started = false
  local function head()
    if started then return end
    started = true
    ns.TrAdd(tooltip, " ")
    pcall(tipRule, tooltip)
    if not (lines and #lines > 0) then ns.TrAdd(tooltip, ns.TIP_BRAND) end
  end
  if lines and #lines > 0 then
    head()
    local max = short and isCompareTip(tooltip) and lines.basics or #lines
    for i, l in ipairs(lines) do
      if i > max then break end
      if l.best and has and has.best then -- (la page classe déjà les pièces de l'emplacement)
      elseif l[2] then dbl(l[1], l[2]) else ns.TrAdd(tooltip, l[1], 1, 1, 1) end
    end
    -- (objet à toi, dans tes sacs ou sur toi : tu sais déjà où tu l'as eu)
    if lines.source and not (held or bound) and not (short and lines.worse) and not (has and has.source) then ns.TrAdd(tooltip, lines.source .. ns.CheckText(id), 1, 1, 1) end
  end
  -- D'où vient l'objet (boss, quête, marchand…), aussi sans le score : Réglages › Infobulles › Objets
  if not (lines and #lines > 0 and lines.source and not (held or bound)) and ns:ConfortOn("bossDrops") and not isCompareTip(tooltip)
    and not (has and has.source) then
    local src = not (short and (held or bound or lines and (lines.worse or lines.useless and not lines.effect))) and sourceLine(link) or nil
    if src then head(); ns.TrAdd(tooltip, src .. ns.CheckText(id), 1, 1, 1) end
  end
  -- Objet que tu sais fabriquer : coût de revient et marge
  -- (pas sur une page qui le donne ; sur un objet à toi, seulement quand le fabriquer rapporte)
  if ns.db and ns.CraftTooltipLines and ns:ConfortOn("tipCraft") and not (has and has.craft) then
    local okC, cl, loss = pcall(ns.CraftTooltipLines, ns, id)
    if okC and cl and #cl > 0 and not (own and loss) then
      head()
      for _, x in ipairs(cl) do dbl("|cffffd100" .. x[1] .. "|r", x[2]) end
    end
  end
  -- Prix de vente (marchand, hôtel des ventes), puis prix d'achat chez le marchand s'il est connu
  if ns.db and ns.AHPriceInfo and not isCompareTip(tooltip) and not (has and has.sell) then
    local prices = ns:ConfortOn("tipPrices")
    if not (ns._WhereLine and ns._WhereLine(tooltip, id, link, head, bound)) and prices then pcall(SellLines, tooltip, id, link, head, dbl, n, suffix, bound, counted) end
    local okV, c = prices, nil
    if prices then okV, c = pcall(ns.PriceCompare, ns, id) end
    -- (objet à toi : où l'acheter ne t'apprend plus rien, sauf s'il se revend plus cher)
    if okV and c and c.ah and c.buy and not (own and not c.resale) then
      head()
      dbl("Achat marchand", ns.MoneyShort(c.buy) .. (c.save and " |cff40ff40(moins cher à l'HV)|r" or " |cff40ff40(moins cher ici)|r"))
      if c.resale then dbl("|cff40ff40Revente marchand → HV|r", string.format("|cff40ff40+%s l'unité|r", ns.MoneyShort(math.floor(c.resale + 0.5)))) end
    end
  end
  -- Aides de jeu (désenchantement, qui connaît la recette) : voir ConfortInfobulles.lua
  if ns.db and not isCompareTip(tooltip) then
    for _, fn in ipairs(ns.TOOLTIP_EXTRA or {}) do pcall(fn, tooltip, id, link, head, bound, short and lines, (has or own) and { has = has, own = own } or nil) end
  end
  -- Dans ta liste de souhaits (étoile dorée)
  if ns.db and id and ns.charKey and ns.db.wish and ns:ConfortOn("wishTip") and (ns.db.wish[ns.charKey] or {})[id] and not isCompareTip(tooltip) then
    head(); ns.TrAdd(tooltip, "|cffffd100★ Dans ta liste de souhaits|r")
  end
  -- Quantités sur tes personnages et dans la banque de guilde
  if ns.AddCountLines then pcall(ns.AddCountLines, ns, tooltip, id, head, held and n or nil) end
  -- Classes et spés pour qui l'objet est BiS
  if ns.db and id and ns:Opt("tooltipBis") ~= false and not isCompareTip(tooltip) and not (has and has.bis) then
    -- Liste choisie (Réglages) : avant raid, raid (palier 1), JcJ, les deux premières ou les trois
    local pick = ns.Confort and ns:Confort("bisTipList") or "pre"
    for _, which in ipairs(pick == "all" and { "pre", "raid", "pvp" } or pick == "both" and { "pre", "raid" } or { (pick == "raid" or pick == "pvp") and pick or "pre" }) do
      local okB, bl = pcall(BisLines, id, bound, which)
      if okB and bl then
        head()
        if #bl > 1 then ns.TrAdd(tooltip, " ") end
        for _, l in ipairs(bl) do dbl(l[1], l[2]) end
      end
    end
  end
end

ns._OnTooltipItem = OnTooltipItem -- pour les tests

function ns:InitTooltip()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnTooltipItem)
    local kind = Enum.TooltipDataLineType and Enum.TooltipDataLineType.SellPrice
    if kind ~= nil and type(TooltipDataProcessor.AddLinePreCall) == "function" then pcall(TooltipDataProcessor.AddLinePreCall, kind, hideGamePrice) end
  else
    GameTooltip:HookScript("OnTooltipSetItem", OnTooltipItem)
    if ItemRefTooltip then ItemRefTooltip:HookScript("OnTooltipSetItem", OnTooltipItem) end
  end
end
end)
