local ADDON, ns = ...

-- Enchantements (fichiers du jeu) : le meilleur pour chaque emplacement, classé pour ta spé.

-- Type d'emplacement des fichiers du jeu -> emplacements du personnage
local ENCH_SLOT = { [1] = { 1 }, [2] = { 2 }, [3] = { 3 }, [4] = { 15 }, [5] = { 5 }, [6] = { 9 }, [7] = { 10 }, [9] = { 7 }, [10] = { 8 },
  [13] = { 16, 17 }, [14] = { 18 } }
-- Enchantements à effet (non chiffrables en stats, mais souvent les meilleurs) : Croisé, Arme ardente, Vol de vie,
-- Froid glacial, Impie, Frappe et Impact supérieurs
ns.PROC_ENCHANTS = { [1900] = true, [803] = true, [1898] = true, [1894] = true, [1899] = true, [1897] = true, [1896] = true }

-- DÉBUT NOT_IN_GAME
-- Généré par tools/check_enchants.py (Wowhead Forever, 2026-12-18), ne pas modifier à la main.
-- Enchantements des fichiers du jeu absents des serveurs : objet « PTR Only » sur Wowhead Forever et aucune
-- recette Forever avec une source. Jamais conseillés.
local NOT_IN_GAME = {
}
-- FIN NOT_IN_GAME

-- DÉBUT RECIPE_BY_NAME
-- Généré par tools/check_enchants.py (Wowhead Forever, 2026-12-18), ne pas modifier à la main.
-- Objet de l'enchantement → sort de sa recette Forever, quand seul le nom anglais les relie (même nom sur
-- Wowhead Forever, mêmes valeurs dans la description de la recette).
local RECIPE_BY_NAME = {
  [273458] = 7418, [273459] = 7420, [273460] = 7426, [273461] = 7428, [273463] = 7454, [273464] = 7457,
  [273466] = 7748, [273470] = 7779, [273475] = 7857, [273477] = 7861, [273480] = 13378, [273485] = 13485,
  [273486] = 13501, [273491] = 13538, [273492] = 13607, [273497] = 13626, [273498] = 13631, [273501] = 13640,
  [273502] = 13642, [273503] = 13644, [273505] = 13648, [273509] = 13659, [273510] = 13661, [273511] = 13663,
  [273517] = 13700, [273519] = 13794, [273520] = 13815, [273522] = 13822, [273523] = 13836, [273526] = 13858,
  [273529] = 13887, [273530] = 13890, [273532] = 13905, [273534] = 13917, [273537] = 13935, [273539] = 13939,
  [273540] = 13941, [273544] = 13948, [273623] = 1248640, [289559] = 1328948,
}
-- FIN RECIPE_BY_NAME

local list
local function load()
  if list then return list end
  list = {}
  for _, raw in ipairs(ns.ENCHANTS_DB or {}) do
    local f = {}
    for x in (raw .. "|"):gmatch("([^|]*)|") do f[#f + 1] = x end
    -- Enchantement absent des serveurs de Forever (liste NOT_IN_GAME ci-dessus) : ignoré
    if not NOT_IN_GAME[tonumber(f[3]) or 0] then
      local types = { [tonumber(f[4]) or 0] = true }
      for t in (f[5] or ""):gmatch("%d+") do types[tonumber(t)] = true end
      local slots = {}
      for t in pairs(types) do for _, s in ipairs(ENCH_SLOT[t] or {}) do slots[s] = true end end
      local stats = {}
      -- Clés de stats : majuscules, chiffres permis après la première lettre (« MP5 », régénération de mana)
      for k, v in (f[7] or ""):gmatch("(%u[%u%d]*)=([%d%.%-]+)") do stats[k] = tonumber(v) end
      -- Effets sans stats dans les fichiers du jeu, mais chiffrables : hâte 1 % (Rapidité), esquive 1 % (Protection),
      -- en points comme les autres (10 pour 1 % de hâte, 12 pour 1 % d'esquive)
      if f[8] == "Arcanum of Rapidity" and not next(stats) then stats.HASTE = ns.RATING_FALLBACK.HASTE or 10 end
      -- Lunettes à dégâts : +N dégâts par tir, comptés en DPS de l'arme (tir toutes les 2,9 s environ)
      local SCOPE_DMG = { ["Crude Scope"] = 1, ["Standard Scope"] = 2, ["Accurate Scope"] = 3, ["Deadly Scope"] = 5, ["Sniper Scope"] = 7 }
      local dmg = SCOPE_DMG[f[8] or ""]
      if dmg and not next(stats) then stats.DPS = dmg / 2.9 end
      if f[8] == "Arcanum of Protection" and not next(stats) then stats.DODGE = ns.RATING_FALLBACK.DODGE or 12 end
      list[#list + 1] = { effect = tonumber(f[1]) or 0, spell = tonumber(f[2]) or 0, item = tonumber(f[3]), type = tonumber(f[4]) or 0,
        slots = slots, weapon = tonumber(f[6]) or 0, stats = stats, nameEN = f[8], dmg = dmg }
    end
  end
  return list
end

local byEffect
local fits
-- slot, link : un même effet sert à plusieurs emplacements (« +5 Agilité », n° 904 : cou, brassards et bottes) ; celui de
-- l'emplacement demandé d'abord, pour ne pas nommer « Bottes » l'enchantement d'un collier
function ns.EnchantByEffect(id, slot, link)
  if slot and id then
    for _, e in ipairs(load()) do if e.effect == id and fits(e, slot, link) then return e end end
  end
  if not byEffect then
    byEffect = {}
    for _, e in ipairs(load()) do byEffect[e.effect] = e end
  end
  return byEffect[id]
end

-- Enchantement par son sort (recette d'enchanteur : « s1248599 » -> Agilité excellente sur les brassards)
local bySpell
function ns.EnchantBySpell(id)
  if not id then return nil end
  if not bySpell then
    bySpell = {}
    for _, e in ipairs(load()) do if e.spell > 0 and not bySpell[e.spell] then bySpell[e.spell] = e end end
  end
  return bySpell[id]
end
-- … ou par son objet (parchemin, nécessaire d'armure, huile)
local byItem
function ns.EnchantByItem(id)
  if not id then return nil end
  if not byItem then
    byItem = {}
    for _, e in ipairs(load()) do if e.item and e.item > 0 and not byItem[e.item] then byItem[e.item] = e end end
  end
  return byItem[id]
end

-- Nom de l'enchantement dans la langue du jeu (nom du sort), sinon nom anglais des fichiers du jeu
function ns:EnchantName(e)
  if not e then return "?" end
  local name
  if C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, e.spell); if ok and ns.isStr(n) then name = n end
  elseif GetSpellInfo then
    local ok, n = pcall(GetSpellInfo, e.spell); if ok and ns.isStr(n) then name = n end
  end
  -- Objet appliqué (lunette, renfort, pièce de forge, arcanum) : son nom d'objet plutôt que le nom du sort
  -- (« Lunette de précision ultra SAF-T » et non « Bonus de crit. à distance +2 ») ; noms internes de Forever aussi
  local itemKind = e.type == 14 or (e.nameEN or ""):find("Kit") or (e.nameEN or ""):find("Scope") or (e.nameEN or ""):find("Spike")
    or (e.nameEN or ""):find("Spurs") or (e.nameEN or ""):find("Arcan") or (e.nameEN or ""):find("Chain") or (e.nameEN or ""):find("Counterweight")
  if (itemKind or not name or name:find("^Objet ") or name:find(" R%d+$")) and e.item then
    local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, n = pcall(GetInfo, e.item)
    if ok and ns.isStr(n) and n ~= "" then name = n
    elseif C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, e.item) end
  end
  if name and (name:find("^Objet ") or name:find(" R%d+$")) and e.nameEN then name = e.nameEN end
  return name or e.nameEN or ("Enchantement " .. e.effect)
end

function fits(e, slot, link)
  if not e.slots[slot] then return false end
  if e.type ~= 13 then return true end
  local loc = link and ns.GetEquipLoc(link) or ""
  -- 0 toute arme, 1 deux mains, 2 bouclier, 4 bâton, 5 main gauche tenue
  if e.weapon == 2 then return loc == "INVTYPE_SHIELD" end
  if e.weapon == 5 then return loc == "INVTYPE_HOLDABLE" end
  if loc == "INVTYPE_SHIELD" or loc == "INVTYPE_HOLDABLE" then return false end
  if e.weapon == 1 or e.weapon == 4 then return loc == "INVTYPE_2HWEAPON" end
  return true
end

-- Liste JcJ suivie (page Meilleur équipement) : les enchantements que les joueurs JcJ posent, qui ne se chiffrent pas en
-- stats. Bottes : Vitesse (+8 % de vitesse de déplacement ; Vitesse mineure n'en donne que 4 % dans Forever) pour toutes
-- les spés ; épaules : Chromatic Mantle of the Dawn (+5 à toutes les résistances) pour toutes les spés ; cape : Résistance
-- supérieure pour les lanceurs de sorts et les soigneurs ; arme, dans les deux mains : Croisé pour la mêlée et les chasseurs
-- (les druides farouches et les paladins Vindicte ont leurs propres choix : leurs stats décident).
-- Objet tenu en main gauche : Intelligence supérieure pour les lanceurs de sorts et les soigneurs. Cou : les poids JcJ de la
-- spé y donnent les choix du guide (Force, Agilité, Puissance des sorts ou des soins) ; bouclier : le guide n'en dit rien,
-- les poids décident.
-- Source : Skill Capped, « WoW Forever PvP Gear Guide », Enchants by Role, et la page de chaque spé pour la main gauche
-- (relus le 25/12/2026) ; vitesses et effets : Wowhead Forever.
-- Date du dernier relevé du guide (dite au joueur avec le conseil : ns:EnchantTrust)
ns.PVP_ENCHANTS_READ = "2026-12-25"
local PVP_NO_CRUSADER = { DRUID_FERAL = true, DRUID_BEAR = true, PALADIN_RET = true }
local function pvpPicks(slot, key)
  local p = ns.PROFILES and ns.PROFILES[key] or {}
  if slot == 8 then return { 8737, 911 } end
  if slot == 3 then return { 2488 } end
  local caster = p.hit == "spell" or (not p.dps and not p.threat)
  if slot == 15 and caster then return { 1888 } end
  if slot == 17 and caster then return { 7659 } end
  -- (chasseurs : leurs stats décident, 27/12/2026 — Croisé ne se déclenche qu'au corps à corps, et l'Agilité d'une arme
  -- à deux mains leur sert tout le temps ; choix du joueur, contre le guide)
  if (slot == 16 or slot == 17) and not PVP_NO_CRUSADER[key] and not p.threat and p.dps == "melee" then return { 1900 } end
end
-- Enchantement JcJ à conseiller pour l'emplacement, ou nil (liste JcJ non suivie, ou rien de propre au JcJ ici)
function ns:PvPEnchant(slot, link)
  if not self.BisMode or self:BisMode() ~= "pvp" then return nil end
  for _, id in ipairs(pvpPicks(slot, self:GetProfileKey()) or {}) do
    local e = ns.EnchantByEffect(id, slot, link)
    if e and fits(e, slot, link) and (not ns.EnchantObtainable or ns.EnchantObtainable(e)) then return e end
  end
end

-- Meilleur enchantement chiffrable pour l'emplacement (et l'objet porté), et l'enchantement actuel
function ns:BestEnchant(slot, link)
  local key = self:GetProfileKey()
  local best, bestScore = nil, 0
  for _, e in ipairs(load()) do
    if fits(e, slot, link) and (not ns.EnchantObtainable or ns.EnchantObtainable(e)) then
      local s = self:StatsScore(e.stats, key)
      if s > bestScore then best, bestScore = e, s end
    end
  end
  -- Liste JcJ : l'enchantement JcJ passe devant tout enchantement à stats
  local pvp = self:PvPEnchant(slot, link)
  -- (épaules : conseillé, mais sans valeur, donc pas compté parmi les enchantements manquants : personne ne l'a encore vu en
  -- vente dans Forever, voir EnchantHowTo)
  if pvp then best, bestScore = pvp, slot == 3 and bestScore or bestScore + 1 end
  -- Lunettes : bonus de dégâts à distance (pas des stats) ; la meilleure est celle de plus haut rang
  if slot == 18 and not best then
    local rank = { ["Crude Scope"] = 1, ["Standard Scope"] = 2, ["Accurate Scope"] = 3, ["Deadly Scope"] = 4, ["Sniper Scope"] = 5 }
    -- (la lunette SAF-T de Forever donne du critique, pas des dégâts : sa valeur exacte n'est pas dans les fichiers
    -- du jeu, elle n'est donc pas proposée d'office ; voir son infobulle)
    local br = 0
    for _, e in ipairs(load()) do
      local r = rank[e.nameEN or ""]
      if r and r > br and fits(e, slot, link) then best, br = e, r end
    end
    if best then bestScore = br * 0.01 end
  end
  local curId = link and ns.GetEnchantID(link) or 0
  local cur = curId > 0 and ns.EnchantByEffect(curId, slot, link) or nil
  local curScore = cur and self:StatsScore(cur.stats, key) or 0
  return best, bestScore, cur, curScore, curId
end

-- Tous les enchantements possibles pour l'emplacement (et l'objet porté), du plus utile à ta spé au moins utile :
-- { { e, score, cur (celui posé), ok (obtenable dans Forever) } }
function ns:SlotEnchants(slot, link)
  local key = self:GetProfileKey()
  local pvp = self:PvPEnchant(slot, link) -- (liste JcJ : en tête)
  local curId = link and ns.GetEnchantID(link) or 0
  local out = {}
  for _, e in ipairs(load()) do
    if fits(e, slot, link) then
      out[#out + 1] = { e = e, score = self:StatsScore(e.stats, key) or 0, pvp = pvp == e or nil, cur = curId > 0 and e.effect == curId,
        ok = not ns.EnchantObtainable or ns.EnchantObtainable(e) and true or false }
    end
  end
  table.sort(out, function(a, b)
    if a.ok ~= b.ok then return a.ok end
    if (a.pvp or false) ~= (b.pvp or false) then return a.pvp or false end
    if a.score ~= b.score then return a.score > b.score end
    return a.e.effect < b.e.effect
  end)
  return out
end

-- Conseil d'enchantement pour chaque emplacement porté
function ns:EnchantAdvice()
  local out = {}
  local e = self:Equipped()
  for slot = 1, 18 do
    local link = e.links[slot]
    if link and self:IsEnchantable(slot, link) then
      local best, bs, cur, cs, curId = self:BestEnchant(slot, link)
      local top, topScore = best, bs
      -- Enchantement visé (choisi à la main) : c'est lui qu'on conseille
      local w = self:EnchantWish(slot)
      local we = w and ns.EnchantByEffect(w, slot, link)
      local aimed = we and fits(we, slot, link) or nil
      if aimed then best, bs = we, math.max(self:StatsScore(we.stats, self:GetProfileKey()), cs + 0.1) end
      local status
      -- Enchantement actuel sans stats chiffrables (effet, dégâts…) ou absent de la base : sa valeur est
      -- inconnue, on ne conseille pas de le remplacer par un enchantement à stats
      local unmeasured = curId > 0 and (not cur or next(cur.stats) == nil)
      -- (liste JcJ : l'enchantement JcJ se conseille aussi à la place d'un enchantement à effet, Vitesse mineure comprise)
      local pvp = not aimed and self:PvPEnchant(slot, link)
      if aimed then status = curId == we.effect and "ok" or curId == 0 and "missing" or "better"
      -- (épaules de la liste JcJ : personne ne l'a encore vu en vente dans Forever. Posé, il est reconnu ; absent, la case
      -- reste comme avant, ni « à poser » ni « mieux possible ». Il se lit dans « Tous les enchantements ».)
      elseif pvp and slot == 3 and curId ~= pvp.effect then status = curId == 0 and "none" or "proc"
      elseif pvp then status = curId == pvp.effect and "ok" or curId == 0 and "missing" or "better"
      elseif curId > 0 and (ns.PROC_ENCHANTS[curId] or unmeasured) then status = "proc"
      elseif curId == 0 then status = best and "missing" or "none"
      elseif best and bs > cs + 0.05 then status = "better"
      else status = "ok" end
      -- Le meilleur pour ta spé et ton objectif, celui de la liste JcJ compris : étoile sur sa case (22/12/2026). Un
      -- enchantement à effet, dont la valeur ne se calcule pas, n'en a une que s'il est celui conseillé.
      local pv = self:PvPEnchant(slot, link)
      local isTop = curId > 0 and top and (curId == top.effect or (not pv and not unmeasured and not ns.PROC_ENCHANTS[curId] and cs >= topScore - 0.05)) or false
      local easy, es
      if (status == "better" or status == "missing") and not pvp then
        easy, es = self:BestEasyEnchant(slot, link)
        if easy == best or not easy or es <= cs + 0.05 then easy, es = nil, nil end
      end
      -- (02/01/2027, « je fais l'enchantement conseillé et maintenant c'en est un autre ») Posé, c'est déjà le meilleur que
      -- tu peux avoir : le seul mieux est une recette que personne chez toi ne connaît. Il ne reste rien à faire ; ce
      -- mieux se lit au survol (later), et redevient un conseil le jour où quelqu'un chez toi l'apprend.
      local later
      if status == "better" and not aimed and not pvp and not easy and cs > 0 then
        local okH, _, reach = pcall(self.EnchantHowTo, self, best)
        if okH and not reach and (ns.EnchantRecipe(best) or self:EnchantKind(best) == "Enchantement") then status, later = "ok", best end
      end
      out[#out + 1] = { slot = slot, link = link, best = best, bestScore = bs, cur = cur, curScore = cs, curId = curId, status = status, top = isTop,
        easy = easy, easyScore = es, later = later }
    end
  end
  return out
end

-- Le bonus à conseiller pour un emplacement : le meilleur si quelqu'un chez toi peut le faire (ou recette simple),
-- sinon le plus facile à avoir. x : conseil de ns:EnchantAdvice().
function ns:EnchantPick(x)
  if not x or not x.best then return nil end
  local okH, _, bestEasy = pcall(self.EnchantHowTo, self, x.best)
  return ((okH and bestEasy) or not x.easy) and x.best or x.easy
end

-- Image officielle d'un enchantement (demandé le 10/12/2026, capture à l'appui) : celle du métier d'Enchantement pour
-- un enchantement d'enchanteur ; celle de l'objet posé pour un renfort, une lunette, un arcanum, un pic de bouclier…
-- (Pas l'icône du sort de l'effet : Forever n'en a pas pour la plupart et montre alors son logo « W ».)
local ENCHANTING_ICON = "Interface\\Icons\\Trade_Engraving"
local function enchIcon(en)
  if not en then return nil end
  if ns.isStr(en.nameEN) and en.nameEN:find("^Enchant") then return ENCHANTING_ICON end
  local itemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  if en.item and itemIcon then local ok, ic = pcall(itemIcon, en.item); if ok and ic then return ic end end
  return ENCHANTING_ICON
end
ns._EnchantIcon = enchIcon

-- Lignes « quoi poser et comment l'avoir » : nom et effet, recette (formule d'enchantement ou patron du renfort),
-- puis qui sait le faire ou où apprendre la recette
local function howLines(self, e, lead)
  local out = {}
  local st = self:EnchantStatsText(e) or ""
  out[1] = lead .. "|cff40ff40" .. self:EnchantName(e) .. "|r" .. (st ~= "" and (" (" .. st .. ")") or "")
  local r = ns.EnchantRecipe and ns.EnchantRecipe(e)
  if r and r.teach and ns.ItemLinkOrName then
    local okN, nm = pcall(ns.ItemLinkOrName, ns, r.teach)
    if okN and ns.isStr(nm) then out[#out + 1] = "Recette : " .. nm end
  elseif r and ns.RecipeName then
    local okN, nm = pcall(ns.RecipeName, ns, r)
    if okN and ns.isStr(nm) then out[#out + 1] = "Recette : " .. nm end
  end
  local okH, how = pcall(self.EnchantHowTo, self, e)
  if okH and ns.isStr(how) then out[#out + 1] = how end
  return out
end

-- Deux lignes pour un bonus qui est déjà le meilleur que tu peux avoir, alors qu'un plus rare existe (x.later)
function ns:EnchantLaterLines(x)
  local st = self:EnchantStatsText(x.later) or ""
  return { "|cff4dff66✓ " .. ns.FrEn("Le meilleur que tu peux avoir pour l'instant", "The best you can get for now") .. "|r",
    "|cff9a9a9a" .. ns.FrEn("Plus rare, si tu croises un enchanteur qui l'a : ", "Rarer, if you meet an enchanter who has it: ") .. self:EnchantName(x.later)
      .. (st ~= "" and (" (" .. st .. ")") or "") .. "|r" }
end

-- Case d'enchantement d'une pièce portée (page Équipement de FORGEVER et fiche du personnage du jeu), nil si rien :
--   state « best »    : l'enchantement posé est déjà le meilleur (contour vert) ;
--   state « better »  : posé, mais il existe mieux (contour or) ;
--   state « missing » : rien de posé alors que quelque chose d'utile existe (contour rouge) ; la case montre, en
--                       gris, l'icône de ce qu'il faut poser, et l'infobulle sa recette et qui peut le faire.
-- x : conseil de ns:EnchantAdvice() pour cet emplacement.
ns.ENCH_BOX_COLORS = { best = { 0.30, 0.85, 0.40 }, better = { 1, 0.78, 0.20 }, missing = { 0.95, 0.30, 0.30 } }
function ns:EnchantBoxInfo(slot, link, x)
  if not ns.isStr(link) then return nil end
  local curId = ns.GetEnchantID(link) or 0
  if curId > 0 then
    local en = ns.EnchantByEffect and ns.EnchantByEffect(curId, slot, link)
    local lines = {}
    local st = en and self:EnchantStatsText(en) or ""
    if st ~= "" then lines[1] = st end
    if x and x.top then lines[#lines + 1] = "|cffffd100★ " .. ns.FrEn("Le meilleur ici pour ta spé", "The best here for your spec") .. "|r" end
    -- (le même choix que la liste et les objectifs : d'abord celui que tu peux avoir)
    local better = x and x.status == "better" and (self:EnchantPick(x) or x.best)
    if better then
      local okL, more = pcall(howLines, self, better, "Mieux possible : ")
      for _, l in ipairs(okL and more or {}) do lines[#lines + 1] = l end
      if better ~= x.best then lines[#lines + 1] = "Le meilleur, plus dur à avoir : " .. self:EnchantName(x.best) end
    elseif x and x.later then
      for _, l in ipairs(self:EnchantLaterLines(x)) do lines[#lines + 1] = l end
    end
    return { icon = enchIcon(en) or "Interface\\Icons\\INV_Enchant_EssenceMagicLarge",
      title = en and self:EnchantName(en) or "Bonus appliqué", state = better and "better" or "best", top = x and x.top or false,
      sub = #lines > 0 and table.concat(lines, "\n") or nil }
  end
  if x and x.status == "missing" then
    local okW, w = pcall(self.EnchantSlotWord, self, slot, link)
    local pick = self:EnchantPick(x)
    local lines = {}
    if pick then
      local okL, l = pcall(howLines, self, pick, "À poser : ")
      lines = okL and l or {}
      if pick ~= x.best then lines[#lines + 1] = "Le meilleur, plus dur à avoir : " .. self:EnchantName(x.best) end
    end
    return { plus = true, icon = pick and enchIcon(pick) or nil, state = "missing",
      title = "Sans " .. ((okW and w) or "enchantement"), sub = #lines > 0 and table.concat(lines, "\n") or nil }
  end
end

---------------------------------------------------------------------------
-- Où trouver un enchantement : recette (enchantement, travail du cuir pour les renforts d'armure),
-- qui la connaît (toi, tes personnages, ta guilde), et la meilleure option que tu peux avoir tout de suite
---------------------------------------------------------------------------
local PROF_FR = { [333] = "Enchantement", [165] = "Travail du cuir", [164] = "Forge", [202] = "Ingénierie", [197] = "Couture" }
local recipeIndex
local function recipeOf(e)
  if not recipeIndex then
    recipeIndex = { spell = {}, item = {} }
    for skillLine in pairs(PROF_FR) do
      for _, r in ipairs(ns.ProfessionRecipes and ns.ProfessionRecipes(skillLine) or {}) do
        r.skillLine = skillLine
        if r.spell then recipeIndex.spell[r.spell] = r end
        if r.teach then recipeIndex.item[r.teach] = recipeIndex.item[r.teach] or r end
        if r.creates then recipeIndex.item[r.creates] = recipeIndex.item[r.creates] or r end
      end
    end
  end
  local r = recipeIndex.spell[e.spell] or (e.item and recipeIndex.item[e.item])
    or (e.item and RECIPE_BY_NAME[e.item] and recipeIndex.spell[RECIPE_BY_NAME[e.item]])
  if r then return r end
  -- Repli : même nom de sort (le sort de l'effet et celui de la recette n'ont pas toujours le même numéro)
  local GetName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
  if not GetName then return nil end
  if not recipeIndex.name then
    recipeIndex.name = {}
    for sp, rr in pairs(recipeIndex.spell) do
      local ok, n = pcall(GetName, sp)
      if ok and ns.isStr(n) and n ~= "" then recipeIndex.name[n] = recipeIndex.name[n] or rr end
    end
  end
  local ok, n = pcall(GetName, e.spell)
  return ok and ns.isStr(n) and recipeIndex.name[n] or nil
end
ns.EnchantRecipe = recipeOf
ns.EnchantList = load

-- Liste de recettes d'un membre (« s123,i456,… ») → ensemble de codes, découpée une seule fois. Valeurs faibles : le
-- ramasse-miettes libère les ensembles inutilisés, et une liste changée est une autre chaîne (donc relue)
local listSets = setmetatable({}, { __mode = "v" })
local function codeSet(list)
  local set = listSets[list]
  if not set then
    set = {}
    for code in list:gmatch("[^,]+") do set[code] = true end
    listSets[list] = set
  end
  return set
end

-- Qui sait le faire : toi, tes autres personnages (recettes lues), ta guilde (addon)
local function whoKnows(e, r)
  local me, alts, guild = false, {}, {}
  local seenAlt = {}
  if r and r.spell and ns.TrainerKnown and ns.TrainerKnown(r.spell) then me = true end
  local crafts = ns.db and ns.db.crafts or {}
  for _, key in ipairs({ e.item or false, r and r.creates or false, r and r.spell and ("s" .. r.spell) or false }) do
    local c = key and crafts[key]
    if c and c.by then
      for who in pairs(c.by) do
        if who == ns.charKey then me = true
        else
          local f = ns.FirstName(who)
          if not seenAlt[f] then seenAlt[f] = true; alts[#alts + 1] = f end
        end
      end
    end
  end
  if ns.GuildMembers then
    local ok, members = pcall(ns.GuildMembers, ns)
    local codes = {}
    if r and r.spell then codes["s" .. r.spell] = true end
    if e.item then codes["i" .. e.item] = true end
    if r and r.creates then codes["i" .. r.creates] = true end
    -- Tes personnages vus dans la guilde : comptés avec toi ou tes rerolls, pas une seconde fois dans la guilde
    local myFirst = ns.FirstName(ns.charKey)
    for name, m in pairs(ok and members or {}) do
      for prof, list in pairs(m.recipes or {}) do
        local hit = false
        if not ns:MemberHasProf(name, m, prof) then list = "" end -- (vieille liste d'un métier qu'il n'a pas)
        local set = codeSet(tostring(list))
        for code in pairs(codes) do if set[code] then hit = true; break end end
        if hit then
          local mineChar = ns.IsMyCharName and ns:IsMyCharName(name, m.class)
          if not mineChar then guild[#guild + 1] = (tostring(name):match("^[^%-]+") or name)
          elseif ns.FirstName(name) == myFirst then me = true
          elseif not seenAlt[ns.FirstName(name)] then seenAlt[ns.FirstName(name)] = true; alts[#alts + 1] = ns.FirstName(name) end
          break
        end
      end
    end
  end
  return me, alts, guild
end

-- Recettes nouvelles de Forever dont la source est encore inconnue (vérifié sur les bases Forever) : on ne les
-- conseille pas tant que personne ne peut les avoir (ni toi, ni tes personnages, ni ta guilde, ni l'HV)
local UNKNOWN_SRC = {
  [1310308] = "Lunette SAF-T : schéma d'ingénierie (300) dont la source est encore inconnue.",
}
function ns.EnchantObtainable(e)
  if not e or not UNKNOWN_SRC[e.spell] then return true end
  local me, alts, guild = whoKnows(e, recipeOf(e))
  if me or #alts > 0 or #guild > 0 then return true end
  return (e.item and ns.AHPrice and ns:AHPrice(e.item)) and true or false
end

-- Facile à avoir : quelqu'un de chez toi la connaît, ou la recette s'apprend chez un maître ou un vendeur
local function access(e)
  local r = recipeOf(e)
  local me, alts, guild = whoKnows(e, r)
  local easy = me or #alts > 0 or #guild > 0 or (r and (r.src:find("t", 1, true) or r.src:find("v", 1, true)) and #r.rep == 0) or false
  return { r = r, me = me, alts = alts, guild = guild, easy = easy and true or false }
end

-- Recette à mettre dans la liste de courses pour cet enchantement (nil : pas de recette connue, rien à fabriquer)
function ns:EnchantRecipeSpell(e)
  if not e then return nil end
  local r = recipeOf(e)
  for _, s in ipairs({ r and r.spell or false, e.spell or false }) do
    if s and self.RecipeBySpell and self:RecipeBySpell(s) then return s end
  end
end
-- Les membres de la guilde qui savent le poser : { { name = prénom, raw = nom pour lui écrire, online = vrai/faux } },
-- ceux en ligne d'abord (25/12/2026, « contacter le membre de la guilde qui peut le réaliser »)
function ns:EnchantMakers(e)
  if not e then return {} end
  local me, alts, guild = whoKnows(e, recipeOf(e))
  -- (toi ou un de tes personnages sait le faire : c'est ce que dit le conseil, pas « demande à la guilde »)
  if me or #alts > 0 then return {} end
  local okR, roster = pcall(self.GuildRoster, self)
  local byShort = {}
  for full, m in pairs(okR and type(roster) == "table" and roster or {}) do
    byShort[tostring(full):match("^[^%-]+") or full] = m
  end
  local out, seen = {}, {}
  for _, name in ipairs(guild) do
    if not seen[name] then
      seen[name] = true
      local m = byShort[name]
      out[#out + 1] = { name = name, raw = m and ns.isStr(m.raw) and m.raw or name, online = m and m.online and true or false }
    end
  end
  table.sort(out, function(a, b) if a.online ~= b.online then return a.online end return a.name < b.name end)
  return out
end
-- Message privé prêt pour un artisan : ce que tu demandes, et si tu as les composants. Rien ne part sans Entrée.
function ns:EnchantAskText(e, missing)
  local name = self:EnchantName(e)
  local okL, link = pcall(function()
    local s = self:EnchantRecipeSpell(e)
    local f = (C_Spell and C_Spell.GetSpellLink) or GetSpellLink
    return s and f and f(s)
  end)
  local what = okL and ns.isStr(link) and link ~= "" and link or name
  if missing and #missing > 0 then
    local t = {}
    for i = 1, math.min(3, #missing) do t[i] = missing[i] end
    return string.format(ns.FrEn("Bonjour, peux-tu me poser %s ? Il me manque encore : %s.", "Hi, could you put %s on my gear? I still need: %s."), what, table.concat(t, ", "))
  end
  return string.format(ns.FrEn("Bonjour, peux-tu me poser %s ? J'ai les composants.", "Hi, could you put %s on my gear? I have the materials."), what)
end
-- Ce qu'il faut réunir pour poser un enchantement conseillé (page Équipement et page « Mes enchantements ») :
-- rows = { { id, n, have, how, bound } } ses composants (ou l'objet à appliquer, ou ce que demande la quête du libram) et
-- combien tu en as dans tes sacs et ta banque ; all : tu as tout ; cost : ce qui manque, au prix de l'hôtel des ventes
-- ou du marchand, l'or du PNJ de la quête compris ; unknown : composants sans prix connu ; gather : composants liés,
-- qui ne s'achètent pas ; quest : la quête de l'arcanum, s'il y en a une.
function ns:EnchantNeeds(pick)
  local mats = {}
  local okR, reag = pcall(ns.RecipeReagents, ns, pick.spell, pick.item)
  -- (recette jamais vue dans une fenêtre de métier : les composants du livre de recettes, ceux que compte la liste
  -- de courses ; sans cela la « formule » passait pour le seul composant)
  if not (okR and reag) then
    local okB, e = pcall(function() local sp = ns:EnchantRecipeSpell(pick); return sp and ns:RecipeBySpell(sp) end)
    if okB and type(e) == "table" and type(e.reag) == "table" and #e.reag >= 2 then
      okR, reag = true, {}
      for i = 1, #e.reag, 2 do reag[#reag + 1] = { id = e.reag[i], n = e.reag[i + 1] } end
    end
  end
  -- (arcanum : ce que demande la quête du libram, avec pour chaque objet comment l'avoir ; tu as déjà l'arcanum : lui seul)
  local okQ, quest = pcall(ns.EnchantQuest, ns, pick)
  quest = okQ and quest and not (pick.item and ns:OwnedCount(pick.item) > 0) and quest or nil
  if okR and reag then
    for _, r in ipairs(reag) do mats[#mats + 1] = r end
  elseif quest then
    for _, r in ipairs(quest.mats) do mats[#mats + 1] = r end
  elseif pick.item then
    mats[1] = { id = pick.item, n = 1 }
  end
  local rows, all, cost, unknown, gather = {}, true, 0, 0, 0
  for _, r in ipairs(mats) do
    local have = ns:OwnedCount(r.id)
    if have < r.n then
      all = false
      -- (lié quand ramassé : il ne s'achète pas, il se trouve)
      if r.bound then gather = gather + 1
      else
        local unit = ns:AHPrice(r.id) or ns:VendorPrice(r.id)
        if unit then cost = cost + unit * (r.n - have) else unknown = unknown + 1 end
      end
    end
    rows[#rows + 1] = { id = r.id, n = r.n, have = have, how = r.how, bound = r.bound }
  end
  -- (l'or que demande le PNJ de la quête compte dans ce qu'il te manque)
  if quest and quest.gold > 0 and not all then cost = cost + quest.gold end
  return { rows = rows, all = all, cost = cost, unknown = unknown, gather = gather, quest = quest }
end
-- Bouton « tout dans mes courses » (pages Équipement et « Mes enchantements ») : ajoute, dit ce qui a été fait, ouvre la liste
function ns:EnchantsShop()
  local n, total, skipped = self:EnchantsToCraftList()
  total, skipped = total or 0, skipped or 0
  -- (arcanums, éperons, insignes : une quête ou un objet, pas une recette ; rien à mettre en courses)
  local rest = skipped > 0 and string.format(ns.FrEn(" %d autre(s) : une quête ou un objet, à voir sur la pièce.", " %d other(s): a quest or an item, see the piece."), skipped) or ""
  if total == 0 then
    ns.Notice(ns.FrEn("Ces enchantements viennent d'une quête ou d'un objet : clique la pièce pour la démarche.", "These enchants come from a quest or an item: click the piece for the steps."))
    return
  end
  ns.Notice((n > 0 and string.format(ns.FrEn("%d enchantement(s) ajouté(s) à ta liste de courses.", "%d enchant(s) added to your shopping list."), n)
    or ns.FrEn("Tout est déjà dans ta liste de courses.", "Everything is already in your shopping list.")) .. rest)
  -- (onglet de l'hôtel des ventes éteint : la liste s'ouvre dans la fenêtre)
  if not (ns:IsAHOpen() and ns.AHShowCraftList and ns.AHShowCraftList()) and ns.OpenCraftList then ns:OpenCraftList() end
end
-- Tous les enchantements conseillés qui manquent, dans la liste de courses ; rend combien de recettes ont été ajoutées
function ns:EnchantsToCraftList()
  local want, skipped = {}, 0
  local ok, adv = pcall(self.EnchantAdvice, self)
  for _, x in ipairs(ok and adv or {}) do
    if x.status == "missing" or x.status == "better" then
      local pick = self:EnchantPick(x)
      local s = pick and self:EnchantRecipeSpell(pick)
      if s then want[s] = (want[s] or 0) + 1 elseif pick then skipped = skipped + 1 end
    end
  end
  -- Renvoie : recettes ajoutées ou dont le nombre a monté, recettes voulues en tout, conseils sans recette (quête, objet)
  local added, total = 0, 0
  for s, n in pairs(want) do
    total = total + 1
    if self:CraftListGet(s) < n then
      added = added + 1
      self:CraftListSet(s, n)
    end
  end
  return added, total, skipped
end

-- Texte court « comment l'avoir » (une ligne) ; easy = quelqu'un de chez toi le fait ou la recette est simple à avoir
-- Arcanums : ce que demande la quête du libram, objet par objet, et comment l'avoir (25/12/2026, « la démarche n'est pas
-- bien expliquée, je voudrais savoir quoi prendre, quel ingrédient et où »). Composants : quêtes 4463, 4481 à 4484 et
-- 7483 à 7485 lues sur Wowhead Forever le 25/12/2026, avec ce qui est lié quand ramassé ; les lieux viennent de
-- WoW classique. Un objet sans lieu sûr ne dit que ce qu'on sait de lui.
local function HOW(fr, en) return { fr, en } end
local H = {
  libram = HOW("Butin rare des monstres de haut niveau (donjons de niveau 50 et plus). Non lié : regarde d'abord à l'hôtel des ventes.",
    "Rare drop from high-level monsters (level 50+ dungeons). Not bound: check the auction house first."),
  libramDM = HOW("Butin de Hache-tripes. Non lié : regarde d'abord à l'hôtel des ventes.", "Drops in Dire Maul. Not bound: check the auction house first."),
  diamond = HOW("Butin des Profondeurs de Rochenoire surtout. Non lié : se trouve à l'hôtel des ventes.", "Mostly drops in Blackrock Depths. Not bound: found at the auction house."),
  pristine = HOW("Butin de Hache-tripes. Non lié : se trouve à l'hôtel des ventes.", "Drops in Dire Maul. Not bound: found at the auction house."),
  shard = HOW("Désenchantement d'objets épiques de haut niveau. Non lié : se trouve à l'hôtel des ventes.", "From disenchanting high-level epic items. Not bound: found at the auction house."),
  tuber = HOW("Lié quand ramassé : à récolter toi-même, à Gangrebois. Soigne une navetille corrompue avec 1 baume végétal cénarien, puis ramasse ses tubercules. Les baumes s'échangent au Cercle cénarien de Gangrebois contre des fragments d'âme corrompus, pris sur les monstres de la zone avec la balise cénarienne dans le sac. Rien sur place ? Quelqu'un vient de la cueillir : elle met souvent une heure à repousser, va voir la suivante.",
    "Bind on pickup: gather it yourself, in Felwood. Heal a corrupted whipper root with 1 Cenarion plant salve, then pick its tubers. Salves are traded by the Cenarion Circle in Felwood for corrupted soul shards, looted in the zone with the Cenarion beacon in your bags. Nothing there? Someone just picked it: it often takes an hour to grow back, so try the next one."),
  breath = HOW("Lié quand ramassé : à récolter toi-même, à Gangrebois. Soigne un dragon nocturne corrompu avec 4 baumes végétaux cénariens, puis ramasse ses fruits. Les baumes s'échangent au Cercle cénarien de Gangrebois contre des fragments d'âme corrompus.",
    "Bind on pickup: gather it yourself, in Felwood. Heal a corrupted night dragon with 4 Cenarion plant salves, then pick its fruit. Salves are traded by the Cenarion Circle in Felwood for corrupted soul shards."),
  force = HOW("Lié quand ramassé : à faire toi-même, au cratère d'Un'Goro. Donne 10 cristaux de puissance verts et 10 bleus à un pylône de cristal (après les quêtes de J.D. Collie sur les pylônes, au refuge des Marshal).",
    "Bind on pickup: make it yourself, in Un'Goro Crater. Give 10 green and 10 blue power crystals to a crystal pylon (after J.D. Collie's pylon quests, at Marshal's Refuge)."),
  ward = HOW("Lié quand ramassé : à faire toi-même, au cratère d'Un'Goro. Donne 10 cristaux de puissance rouges et 10 verts à un pylône de cristal (après les quêtes de J.D. Collie sur les pylônes).",
    "Bind on pickup: make it yourself, in Un'Goro Crater. Give 10 red and 10 green power crystals to a crystal pylon (after J.D. Collie's pylon quests)."),
  spire = HOW("Lié quand ramassé : à faire toi-même, au cratère d'Un'Goro. Donne 10 cristaux de puissance bleus et 10 jaunes à un pylône de cristal (après les quêtes de J.D. Collie sur les pylônes).",
    "Bind on pickup: make it yourself, in Un'Goro Crater. Give 10 blue and 10 yellow power crystals to a crystal pylon (after J.D. Collie's pylon quests)."),
  blasted = HOW("Lié quand ramassé : récompense d'une quête répétable des mages de sang, dans les Terres foudroyées.", "Bind on pickup: reward of a repeatable Bloodmage quest, in the Blasted Lands."),
  shade = HOW("Lié quand ramassé : butin des âmes errantes, au sud du défilé de Deuillevent.", "Bind on pickup: drops from Restless Shades, in the south of Deadwind Pass."),
  scholo = HOW("Lié quand ramassé : butin des morts-vivants de la Scholomance.", "Bind on pickup: drops from the undead of Scholomance."),
  strat = HOW("Lié quand ramassé : butin des abominations de Stratholme.", "Bind on pickup: drops from the abominations of Stratholme."),
  heroes = HOW("Lié quand ramassé : à ramasser toi-même, au sol dans les Maleterres.", "Bind on pickup: pick it up yourself, on the ground in the Plaguelands."),
}
local MATH, LYD = 1, 2
local ARCANUM_QUEST = {
  [11645] = { who = MATH, gold = 30, { 11737, 1, H.libram }, { 11754, 1, H.diamond }, { 11951, 4, H.tuber }, { 11563, 4, H.force } },
  [11642] = { who = MATH, gold = 30, { 11733, 1, H.libram }, { 11754, 1, H.diamond }, { 8411, 1, H.blasted }, { 11952, 4, H.breath } },
  [11622] = { who = MATH, gold = 30, { 11732, 1, H.libram }, { 11754, 1, H.diamond }, { 11752, 1, H.shade }, { 8424, 1, H.blasted } },
  [11643] = { who = MATH, gold = 30, { 11734, 1, H.libram }, { 11754, 1, H.diamond }, { 11564, 4, H.ward }, { 11753, 1, H.shade } },
  [11644] = { who = MATH, gold = 30, { 11736, 1, H.libram }, { 11754, 1, H.diamond }, { 11567, 4, H.spire }, { 11751, 1, H.shade } },
  [18329] = { who = LYD, { 18332, 1, H.libramDM }, { 18335, 1, H.pristine }, { 14344, 2, H.shard }, { 12938, 2, H.heroes } },
  [18330] = { who = LYD, { 18333, 1, H.libramDM }, { 18335, 1, H.pristine }, { 14344, 4, H.shard }, { 12753, 2, H.scholo } },
  [18331] = { who = LYD, { 18334, 1, H.libramDM }, { 18335, 1, H.pristine }, { 14344, 2, H.shard }, { 12735, 1, H.strat } },
}
for id = 11646, 11649 do ARCANUM_QUEST[id] = ARCANUM_QUEST[11645] end
-- { gold = cuivre demandé par le PNJ, mats = { { id, n, how } } }, ou nil : cet enchantement n'est pas une quête de libram
function ns:EnchantQuest(e)
  local q = e and e.item and ARCANUM_QUEST[e.item]
  if not q then return nil end
  local out = { gold = (q.gold or 0) * 10000, mats = {} }
  for i, m in ipairs(q) do out.mats[i] = { id = m[1], n = m[2], how = ns.FrEn(m[3][1], m[3][2]), bound = m[3][1]:find("^Lié") ~= nil } end
  return out
end

function ns:EnchantHowTo(e)
  if not e then return nil end
  local a = access(e)
  local r = a.r
  local function names(t)
    local g = {}
    for i = 1, math.min(#t, 3) do g[i] = t[i] end
    return table.concat(g, ", ") .. (#t > 3 and (" +" .. (#t - 3)) or "")
  end
  if a.me then return "|cff40ff40Tu sais le faire.|r", true end
  if #a.alts > 0 then return "|cff40ff40Ton personnage " .. names(a.alts) .. " sait le faire.|r", true end
  if #a.guild > 0 then return "|cff40ff40Guilde : " .. names(a.guild) .. "|r", true end
  if UNKNOWN_SRC[e.spell] then
    local price = e.item and ns.AHPrice and ns:AHPrice(e.item)
    return "Ingénierie 300 · 1 barre de légionite + 12 barres de thorium lourd · schéma : source encore inconnue" .. (price and (" · HV : " .. ns.MoneyText(price)) or ""), false
  end
  if r then
    local srcs = {}
    for c in r.src:gmatch("%a") do srcs[#srcs + 1] = (ns.PROF_SOURCE_FR or {})[c] or c end
    local line = (PROF_FR[r.skillLine] or "Métier") .. " " .. (r.skill or 0) .. " · recette : " .. (#srcs > 0 and table.concat(srcs, ", ") or "source pas encore connue")
    -- (« a and f() » ne garde que la première valeur : la coche ✓ de la réputation atteinte ne s'affichait jamais)
    local rep, repOk
    if ns.RecipeRep then rep, repOk = ns:RecipeRep(r) end
    if rep then line = line .. " · " .. rep .. (repOk and " ✓" or "") end
    local where = ns.RecipeWhere and ns:RecipeWhere(r) or {}
    if #where > 0 then line = line .. " (" .. where[1] .. ")" end
    if not a.easy then line = line .. " · |cffff8000personne chez toi ne la connaît|r" end
    return line, a.easy
  end
  if self:EnchantKind(e) == "Enchantement" then return "Recette pas encore reconnue : demande à un enchanteur de ta guilde ou du canal Commerce.", false end
  -- Arcanums : quête de libram chez un PNJ (données de WoW classique, reprises par Forever)
  local M = "Mathredis Firestar, Steppes ardentes (quête niv. 55)"
  local L = "Lydros, Hache-tripes Ouest (après « Légendes elfiques »)"
  -- (25/12/2026 : 11622 est la rumination et 11642 la constitution, les deux étaient inversés ; ce qu'il faut est listé
  -- ligne par ligne sous le conseil, ns:EnchantQuest)
  local GIVE = " Apporte-lui tout ce qui est dans la liste."
  local ARC_SRC = {
    [11645] = "Quête « Libram de voracité » : " .. M .. "." .. GIVE .. " Tu choisis la caractéristique.",
    [11642] = "Quête « Libram de constitution » : " .. M .. "." .. GIVE,
    [11622] = "Quête « Libram de rumination » : " .. M .. "." .. GIVE,
    [11643] = "Quête « Libram de ténacité » : " .. M .. "." .. GIVE,
    [11644] = "Quête « Libram de résistance » : " .. M .. "." .. GIVE,
    [18329] = "Quête « Libram de rapidité » : " .. L .. "." .. GIVE,
    [18330] = "Quête « Libram de focalisation » : " .. L .. "." .. GIVE,
    [18331] = "Quête « Libram de protection » : " .. L .. "." .. GIVE,
  }
  for id = 11646, 11649 do ARC_SRC[id] = ARC_SRC[11645] end
  if e.item and ARC_SRC[e.item] then
    local price = ns.AHPrice and ns:AHPrice(e.item)
    return ARC_SRC[e.item] .. (price and (" Ou à l'HV : " .. ns.MoneyText(price) .. ".") or ""), false
  end
  -- Épaules : insignes de l'Aube d'argent, liés quand ramassés (jamais à l'HV). ForeverDB (25/12/2026) : les cinq à une seule
  -- résistance ont été vus en vente dans Forever ; le chromatique ne vient que des données de WoW classique.
  if e.item and e.item >= 18169 and e.item <= 18173 then
    return ns.FrEn("Vendu par les intendants de l'Aube d'argent, dans les Maleterres.", "Sold by the Argent Dawn quartermasters, in the Plaguelands."), false
  elseif e.item == 18182 then
    return ns.FrEn("Aube d'argent, dans les Maleterres. Source de WoW classique : personne ne l'a encore vu en vente dans Forever.",
      "Argent Dawn, in the Plaguelands. Source from WoW Classic: no one has seen it sold in Forever yet."), false
  end
  -- Pas de recette : objet à appliquer soi-même (arcanum, libram…)
  local price = e.item and ns.AHPrice and ns:AHPrice(e.item)
  return price and ("À l'HV : " .. ns.MoneyText(price)) or "À chercher à l'HV ou en récompense de quête", false
end

-- Fiabilité d'un conseil d'enchantement, en une ligne (25/12/2026, « source, date, vu dans Forever ou données Classic ») :
-- d'où vient le choix (guide JcJ et sa date de relevé, ou calcul avec les poids de la spé), puis ce qu'on sait de sa
-- source dans Forever. Rien n'est dit « vérifié en jeu » : l'addon ne le sait pas.
local CLASSIC_ONLY = { [18182] = true, [11622] = true, [11642] = true, [11643] = true, [11644] = true, [11645] = true, [11646] = true,
  [11647] = true, [11648] = true, [11649] = true, [18329] = true, [18330] = true, [18331] = true }
function ns:EnchantTrust(e, slot, link)
  if not e then return nil end
  local FrEn = ns.FrEn
  local okP, pvp = pcall(self.PvPEnchant, self, slot, link)
  local pvpMode = self.BisMode and self:BisMode() == "pvp"
  local why
  if okP and pvp == e then
    why = FrEn("guide PvP de Skill Capped, relu le ", "Skill Capped PvP guide, checked on ") .. (ns.ShortDate and ns.ShortDate(ns.PVP_ENCHANTS_READ) or ns.PVP_ENCHANTS_READ)
  elseif pvpMode and ns.PVP_WEIGHTS and ns.PVP_WEIGHTS[self:GetProfileKey()] and ns.BIS_PVP_READ then
    why = FrEn("calculé avec les poids PvP de ForeverDB, relevés le ", "computed with ForeverDB's PvP weights, read on ") .. (ns.ShortDate and ns.ShortDate(ns.BIS_PVP_READ) or ns.BIS_PVP_READ)
  else
    why = FrEn("calculé avec les poids de stats de ta spé", "computed with your spec's stat weights")
  end
  local okR, r = pcall(recipeOf, e)
  local src
  if UNKNOWN_SRC[e.spell] then src = FrEn("source encore inconnue dans Forever", "source still unknown in Forever")
  elseif e.item and CLASSIC_ONLY[e.item] then src = FrEn("source reprise de WoW classique, pas encore confirmée dans Forever", "source taken from WoW Classic, not confirmed in Forever yet")
  elseif e.item and e.item >= 18169 and e.item <= 18173 then src = FrEn("vu en vente dans Forever", "seen for sale in Forever")
  elseif okR and r and ns.isStr(r.src) and r.src ~= "" then src = FrEn("recette connue dans Forever", "recipe known in Forever")
  else src = FrEn("source non vérifiée", "source not verified") end
  return FrEn("Fiabilité : ", "Reliability: ") .. why .. " · " .. src
end

-- Stats de l'enchantement en clair : « +7 Agilité »
function ns:EnchantStatsText(e)
  if not e or not e.stats then return "" end
  local t = {}
  if e.dmg then t[#t + 1] = string.format("+%d dégâts à distance par tir", e.dmg) end
  for k, v in pairs(e.stats) do
    if k == "DPS" and e.dmg then
      -- (déjà dit en dégâts par tir)
    elseif ns.PERCENT_STATS[ns.SCHOOL_STATS[k] and ns.SCHOOL_STATS[k][1] or k] then
      local base = ns.SCHOOL_STATS[k] and ns.SCHOOL_STATS[k][1] or k
      local per = (self.RatingPerPercent and self:RatingPerPercent(base)) or (ns.RATING_FALLBACK[base] or 1)
      local label = ({ HIT = "de toucher", CRIT = "de critique", HASTE = "de hâte", EXP = "d'expertise", RHIT = "de toucher à distance",
        RCRIT = "de critique à distance", PCRIT = "de critique (mêlée et distance)", SCRIT = "de critique des sorts" })[k] or k
      t[#t + 1] = string.format("+%s %% %s", (string.format("%.1f", v / per):gsub("%.0$", "")), label)
    else
      t[#t + 1] = string.format("+%s %s", v, ns.STAT_LABELS[k] or k)
    end
  end
  table.sort(t)
  if #t == 0 then
    -- Effet sans stats (dégâts de feu, vol de vie, Croisé…) : la description du sort dans le jeu
    local d = C_Spell and C_Spell.GetSpellDescription and select(2, pcall(C_Spell.GetSpellDescription, e.spell))
    if ns.isStr(d) and d ~= "" then return d end
  end
  return table.concat(t, ", ")
end

-- Meilleur enchantement que tu peux avoir sans chercher une recette rare
function ns:BestEasyEnchant(slot, link)
  local key = self:GetProfileKey()
  local best, bestScore = nil, 0
  for _, e in ipairs(load()) do
    if fits(e, slot, link) then
      local s = self:StatsScore(e.stats, key)
      if s > bestScore and access(e).easy then best, bestScore = e, s end
    end
  end
  return best, bestScore
end

-- Nature de ce qu'on applique : enchantement (enchanteur), renfort d'armure (travail du cuir) ou objet à appliquer
-- (arcanum, libram…). Les jambes et la tête n'ont pas d'enchantement d'enchanteur en jeu classique.
function ns:EnchantKind(e)
  if not e then return "Enchantement" end
  local r = recipeOf(e)
  local en = e.nameEN or ""
  if (r and r.skillLine == 165) or en:find("Armor Kit") then return "Renfort d'armure" end
  if (r and r.skillLine == 202) or en:find("Scope") then return "Lunette (ingénierie)" end
  if (r and r.skillLine == 164) or en:find("Spike") or en:find("Spurs") or en:find("Counterweight") or en:find("Weapon Chain") then
    return "Pièce de forge"
  end
  if (r and r.skillLine == 333) or en:find("^Enchant") then return "Enchantement" end
  return "Objet à appliquer"
end

-- Un enchanteur peut-il enchanter cet emplacement ?
function ns:SlotHasEnchanting(slot, link)
  for _, e in ipairs(load()) do
    if fits(e, slot, link) and self:EnchantKind(e) == "Enchantement" then return true end
  end
  return false
end

-- Mots pour « rien d'appliqué » selon ce qui existe vraiment pour l'emplacement : « enchantement »,
-- « renfort ni arcanum » (jambes), « lunette » (arme à distance), « inscription » (épaules)…
local KIND_WORD = { ["Enchantement"] = "enchantement", ["Renfort d'armure"] = "renfort", ["Lunette (ingénierie)"] = "lunette",
  ["Pièce de forge"] = "pièce de forge" }
function ns:EnchantSlotWord(slot, link)
  local seen, words = {}, {}
  local key = self:GetProfileKey()
  -- D'abord ce qui compte pour ta spé ; sinon tout ce qui existe (épaules : insignes de résistance de l'Aube d'argent)
  for pass = 1, 2 do
    for _, e in ipairs(load()) do
      if fits(e, slot, link) and (pass == 2 or self:StatsScore(e.stats, key) > 0) then
        local k = self:EnchantKind(e)
        local w = KIND_WORD[k] or ((slot == 1 or slot == 7) and "arcanum" or (slot == 3 and "inscription" or "objet à appliquer"))
        if not seen[w] then seen[w] = true; words[#words + 1] = w end
      end
    end
    if #words > 0 then break end
  end
  local order = { enchantement = 1, inscription = 2, arcanum = 3, renfort = 4, lunette = 5, ["pièce de forge"] = 6, ["objet à appliquer"] = 7 }
  table.sort(words, function(a, b) return (order[a] or 9) < (order[b] or 9) end)
  if #words == 0 then return "enchantement", ns.FrEn("Enchantement", "Enchant") end
  local label = words[1] == "enchantement" and ns.FrEn("Enchantement", "Enchant") or words[1]:gsub("^%l", string.upper)
  if #words > 1 then label = "Appliqué" end
  return table.concat(words, " ni "), label
end

-- Enchantement visé pour un emplacement (choisi dans « Tous les enchantements ») : conseillé à la place du calcul
function ns:EnchantWish(slot)
  local t = self.db and self.charKey and type(self.db.enchantWish) == "table" and self.db.enchantWish[self.charKey]
  return t and t[slot] or nil
end
function ns:SetEnchantWish(slot, effect)
  if not (self.db and self.charKey) then return end
  self.db.enchantWish = type(self.db.enchantWish) == "table" and self.db.enchantWish or {}
  local t = self.db.enchantWish[self.charKey] or {}
  self.db.enchantWish[self.charKey] = t
  t[slot] = effect
  if self.InvalidateCaches then pcall(self.InvalidateCaches, self) end
  if self.RefreshHub then pcall(self.RefreshHub, self) end
end
-- Fenêtre « Tous les enchantements » d'un emplacement (clic droit sur la case d'enchantement de la page Équipement)
local enchWin, enchSlot
local function tipOf(x, st)
  local t = { ns:EnchantName(x.e) }
  if st ~= "" then t[#t + 1] = st end
  local okH, how = pcall(ns.EnchantHowTo, ns, x.e)
  if okH and ns.isStr(how) then t[#t + 1] = how end
  local okT, trust = pcall(ns.EnchantTrust, ns, x.e, enchSlot, enchSlot and ns:EquippedLink(enchSlot))
  if okT and ns.isStr(trust) then t[#t + 1] = "|cff9a9a9a" .. trust .. "|r" end
  if x.cur then t[#t + 1] = ns.FrEn("Posé sur ta pièce", "On your piece") end
  t[#t + 1] = x.wish and ns.FrEn("Clic : ne plus le viser", "Click: stop aiming for it") or ns.FrEn("Clic : le viser pour cet emplacement", "Click: aim for it on this slot")
  return table.concat(t, "\n")
end
local function drawEnchWin()
  local f = enchWin
  local link = ns:EquippedLink(enchSlot)
  local items = ns:SlotEnchants(enchSlot, link)
  f.title:SetText(ns.FrEn("Enchantements · ", "Enchantments · ") .. ns.Tr(ns.SLOT_NAMES[enchSlot] or ""))
  f.hint:SetText(ns.FrEn("Du plus utile à ta spé au moins utile. En gris : pas encore dans Forever. Clic : le viser.", "From most to least useful for your spec. Grey: not in Forever yet. Click: aim for it."))
  local wish = ns:EnchantWish(enchSlot)
  for _, x in ipairs(items) do x.wish = wish == x.e.effect or nil end
  f:List(items, function(r, x)
    local st = ns:EnchantStatsText(x.e) or ""
    r:Fill(x, { icon = enchIcon(x.e) or "Interface\\Icons\\INV_Enchant_EssenceMagicLarge",
      click = function(y) ns:SetEnchantWish(enchSlot, not y.wish and y.e.effect or nil); drawEnchWin() end,
      name = (x.wish and "|cffffd100" .. ns.FrEn("visé", "aimed") .. " · |r" or "") .. (x.cur and "|cff40ff40✓ |r" or "") .. ns:EnchantName(x.e) .. (st ~= "" and ("  |cffb0b0b0" .. st .. "|r") or ""),
      color = not x.ok and { 0.55, 0.55, 0.55 } or nil,
      info = x.pvp and "PvP" or x.score > 0.05 and string.format("+%.1f", x.score) or "—",
      tip = tipOf(x, st) })
  end, ns.FrEn("Aucun enchantement pour cet emplacement.", "No enchantment for this slot."))
end
function ns:ShowEnchantList(slot)
  if not (ns.ToolWindow and ns.HubEnv) then return end
  enchWin = enchWin or ns.ToolWindow("FORGEVEREnchants", "", 520, 58, 14, drawEnchWin)
  if enchWin:IsShown() and enchSlot == slot then enchWin:Hide() return end
  enchSlot, enchWin.off = slot, 0
  drawEnchWin()
  enchWin:Show()
end
