-- FORGEVER — Ce qu'on sait d'un boss de donjon : niveau, type de créature, s'il est d'un seul camp, facultatif ou appelé,
-- et sa description. Données : BossInfoData.lua (d'après OneForAll - Forever) ; niveau et type manquants appris en jeu
-- quand tu croises le boss (survol, cible, barre de nom). Lecture seule, aucune action.
local _, ns = ...

local TYPE_FR = { Humanoid = "Humanoïde", Undead = "Mort-vivant", Beast = "Bête", Demon = "Démon", Dragonkin = "Draconien",
  Mechanical = "Mécanique", Giant = "Géant", Elemental = "Élémentaire", Aberration = "Aberration", Critter = "Bestiole" }

-- Ton camp : « Horde », « Alliance » ou nil
local function mySide()
  local ok, f = pcall(UnitFactionGroup, "player")
  return ok and (f == "Horde" or f == "Alliance") and f or nil
end

-- { level = "52" ou nil, type = texte dans ta langue ou nil, side = « Horde »/« Alliance » (seul camp qui l'affronte),
--   optional, summoned, desc = texte dans ta langue } ; nil si on ne sait rien
local cache = {}
function ns.BossInfo(npc)
  npc = tonumber(npc)
  if not npc or npc == 0 then return nil end
  local learned = ns.db and ns.db.bossInfo and ns.db.bossInfo[npc]
  local c = cache[npc]
  if c and c.learned == learned then return c.info or nil end
  local raw = ns.BOSS_INFO and ns.BOSS_INFO[npc]
  local d = ns.BOSS_DESC and ns.BOSS_DESC[npc]
  local info
  if raw or d or learned then
    local lvl, typ, flags = (raw or "||"):match("^([^|]*)|([^|]*)|(.*)$")
    info = {}
    if lvl and lvl ~= "" then info.level = lvl elseif learned and learned.lvl then info.level = tostring(learned.lvl) end
    if typ and typ ~= "" then info.type = ns.LANG == "en" and typ or (TYPE_FR[typ] or typ)
    elseif learned and ns.isStr(learned.typ) then info.type = learned.typ end
    flags = flags or ""
    if flags:find("H", 1, true) then info.side = "Horde" elseif flags:find("A", 1, true) then info.side = "Alliance" end
    info.optional = flags:find("o", 1, true) ~= nil
    info.summoned = flags:find("s", 1, true) ~= nil
    if d then info.desc = ns.LANG == "en" and d[2] or d[1] end
  end
  cache[npc] = { learned = learned, info = info or false }
  return info
end

-- Boss que seul l'autre camp affronte (amical pour toi : « les Nains perdus » pour l'Alliance)
function ns.BossOtherSide(npc)
  local i = ns.BossInfo(npc)
  local me = i and i.side and mySide()
  return me ~= nil and me ~= i.side
end

-- Ce qu'il est, en quelques mots : « Horde seulement », « Facultatif », « Rare », « Invoqué » ou « Élite »
function ns.BossRank(npc)
  local i = ns.BossInfo(npc)
  if i and i.side then return i.side == "Horde" and ns.FrEn("Horde seulement", "Horde only") or ns.FrEn("Alliance seulement", "Alliance only") end
  if i and i.optional then return ns.FrEn("Facultatif", "Optional") end
  if ns.IsRareBoss and ns.IsRareBoss(npc) then return ns.FrEn("Rare", "Rare") end
  if i and i.summoned then return ns.FrEn("Invoqué", "Summoned") end
  return ns.FrEn("Élite", "Elite")
end

-- Une ligne : « Niveau 52 · Humanoïde · Élite » (ce qui est connu)
function ns.BossInfoLine(npc)
  local i = ns.BossInfo(npc)
  local t = {}
  if i and i.level then t[#t + 1] = ns.FrEn("Niveau ", "Level ") .. i.level end
  if i and i.type then t[#t + 1] = i.type end
  t[#t + 1] = ns.BossRank(npc)
  return table.concat(t, "  ·  ")
end

-- Appris en jeu : niveau et type d'un boss que nos données ne donnent pas (nouveaux donjons de Forever)
local bosses
local function isBoss(npc)
  if not bosses then
    bosses = {}
    local ok, idx = pcall(ns.InstanceIndex, ns)
    for _, z in pairs(ok and type(idx) == "table" and idx or {}) do for id in pairs(z.bosses or {}) do bosses[id] = true end end
  end
  return bosses[npc]
end
-- npcOf : numéro du PNJ, ou la fonction qui le lit sur l'unité (Items.lua)
function ns:LearnBossInfo(unit, npcOf)
  if not (self.db and unit and UnitExists(unit)) then return end
  local npc = type(npcOf) == "function" and npcOf(unit) or npcOf
  if not (npc and isBoss(npc)) then return end
  local raw = ns.BOSS_INFO and ns.BOSS_INFO[npc]
  local lvl, typ = (raw or "||"):match("^([^|]*)|([^|]*)|")
  if lvl ~= "" and typ ~= "" then return end -- (déjà dans nos données)
  local okD, dead = pcall(UnitIsDead, unit)
  if okD and dead == true then return end
  local old = self.db.bossInfo and self.db.bossInfo[npc] or {}
  local t, changed = { lvl = old.lvl, typ = old.typ }, false -- (table neuve : ns.BossInfo voit le changement)
  if lvl == "" then
    local ok, l = pcall(UnitLevel, unit)
    if ok and ns.isNum(l) and l > 0 and t.lvl ~= l then t.lvl = l; changed = true end -- (-1 : « ?? », dépend de ton niveau)
  end
  if typ == "" then
    local ok, c = pcall(UnitCreatureType, unit)
    if ok and ns.isStr(c) and c ~= "" and t.typ ~= c then t.typ = c; changed = true end
  end
  if changed then
    self.db.bossInfo = self.db.bossInfo or {}
    self.db.bossInfo[npc] = t
  end
end
ns._BossInfoReset = function() cache, bosses = {}, nil end -- (tests)
