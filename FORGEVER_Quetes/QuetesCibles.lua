local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

-- Cibles de tes quêtes (01/01/2027, demandé : « sur la gauche de l'écran, le visage 3D de ce monstre, et pouvoir cliquer
-- dessus pour le cibler avec un crâne posé dessus »). Une ligne par objectif pas fini : le monstre à tuer, ou celui qui
-- porte l'objet demandé. Un clic du joueur lance la macro du bouton sécurisé du jeu (cibler, puis poser le signe) ;
-- l'addon ne cible et ne marque jamais seul. Les boutons ne changent que hors combat (règle du jeu) ; les chiffres, eux,
-- suivent aussi pendant le combat.
-- Monstres : QuetesMonstresData.lua et ConfortQuetesData.lua (QuestieDB, GPL-3.0) ; noms : ceux que rend le jeu.

-- (une carte par quête : son titre en haut, HEAD, puis une ligne par monstre, H ; GAP entre deux cartes)
local MAX, W, H, HEAD, FOOT, GAP, FACE = 5, 250, 40, 24, 5, 4, 32
local MAX_MACRO = 250 -- octets d'une macro (le jeu en lit 255)
local KILL_ICON = "Interface\\Icons\\INV_Sword_04"

ns.ConfortDefine("quetes", "Repères", {
  { key = "questFaces", label = "Cibles de tes quêtes à l'écran", desc = "À gauche de l'écran : le visage du monstre à tuer, ou de celui qui porte l'objet demandé, et ta progression. Un clic le cible et lui pose ton signe. Clic droit : la flèche t'y mène. Un clic sur le nom de la quête la suit.", def = true },
  { key = "questFacesHere", parent = "questFaces", label = "Cibles : seulement les quêtes de la zone où tu es", desc = "Les monstres d'une autre zone attendent que tu y sois. Dans un donjon : les quêtes de ce donjon.", def = true, search = "zone actuelle en cours ici current zone" },
  { key = "questFacesTracked", parent = "questFaces", label = "Cibles : seulement les quêtes suivies", desc = "Celles affichées à l'écran. Coupé : toutes les quêtes de ton journal.", def = true },
  { key = "questFacesItems", parent = "questFaces", label = "Aussi les monstres qui portent un objet de quête", desc = "Celui qui donne l'objet le plus souvent, ou celui qui est près de toi.", def = true },
  { key = "questFacesMax", parent = "questFaces", kind = "choice", label = "Cibles affichées au plus", desc = "Les plus proches d'abord.", def = 4, options = { { 1, "1" }, { 2, "2" }, { 3, "3" }, { 4, "4" }, { 5, "5" } } },
})

local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function ask(fn, ...) if type(fn) ~= "function" then return nil end local ok, a = pcall(fn, ...); if ok then return a end end
local function calm() return not (InCombatLockdown and InCombatLockdown()) end

---------------------------------------------------------------------------
-- Quel monstre pour quel objectif
---------------------------------------------------------------------------
-- Nom du monstre dans la phrase de l'objectif : « Guide Mort-bois : 3/6 personnages tués », « Sanglier tacheté tué : 3/8 »,
-- « 3/8 Mottled Boar slain ». nil si la phrase ne parle pas de tuer (réveiller, aider…)
local KILLED = { "tué", "slain", "killed", "getötet", "besiegt", "muert", "asesinad", "matad", "mort", "derrotad", "abatid", "убит" }
local function isKill(w)
  w = w:lower()
  for _, k in ipairs(KILLED) do if w:sub(1, #k) == k then return true end end
  return false
end
local function killName(text)
  text = str(text)
  if not text then return nil end
  local name, after = text:match("^(.-)%s*:%s*%d+%s*/%s*%d+%s*(.-)$")
  if not name then name, after = text:match("^%d+%s*/%s*%d+%s+(.+)$"), "" end
  if not str(name) then return nil end
  name = name:gsub("\194\160", " "):gsub("%s+$", "")
  for w in after:gmatch("%S+") do if isKill(w) then return name end end
  local short, last = name:match("^(.-)%s+(%S+)$")
  if short and short ~= "" and isKill(last) then return short end
  return nil
end
ns._QuestKillName = killName -- (tests)

-- Nom d'un PNJ dans la langue du jeu : connu, sinon demandé au client, qui répond parfois après coup
local names, waiting = {}, {} -- waiting[npc] = nombre d'essais
local function npcName(id)
  if names[id] then return names[id] end
  local n = ns.NpcClientName and ns.NpcClientName(id) or ns._ClientNpcName and ns._ClientNpcName(id)
  if n then names[id], waiting[id] = n, nil else waiting[id] = waiting[id] or 0 end
  return n
end
-- Le client connaît-il son allure ? (un modèle demandé trop tôt reste vide)
local ready = {}
local function hasLook(id)
  if ready[id] then return true end
  if ns._ClientNpcName and ns._ClientNpcName(id) then ready[id], waiting[id] = true, nil; return true end
  waiting[id] = waiting[id] or 0
  return false
end

-- Monstres vivants dont la barre de nom est à l'écran : [nom] = unité
-- Un monstre déjà attaqué par un autre joueur (barre grise) ne donne ni butin ni expérience : il ne compte pas comme en vue.
-- Second résultat : les noms dont tous ceux en vue sont pris. (01/01/2027, « ne pas cibler un monstre déjà attaqué ».) Le jeu
-- interdit à un addon de viser un cadre de nom précis : on ne peut que choisir un autre nom, ou ne pas cibler du tout.
-- met : leur numéro, lu sur celui que tu as devant toi (02/01/2027, « pas l'image des cibles ? » : un monstre que nos
-- données ne relient pas à sa quête a son visage quand même, dès que tu en as croisé un). Le jeu cache ce numéro en donjon.
local met = {}
local function seen()
  local out, lost = {}, {}
  for _, plate in ipairs(ask(C_NamePlate and C_NamePlate.GetNamePlates) or {}) do
    local unit = plate.namePlateUnitToken or plate.unitToken
    local n = unit and str(ask(UnitName, unit))
    if n and ask(UnitIsDead, unit) ~= true then
      if not met[n] then
        local guid = str(ask(UnitGUID, unit))
        met[n] = guid and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
      end
      if ask(UnitIsTapDenied, unit) == true then lost[n] = true else out[n] = out[n] or unit end
    end
  end
  for n in pairs(out) do lost[n] = nil end
  return out, lost
end

-- La place la plus proche d'un objectif : { map, x, y }, distance
local function nearest(q, key, map)
  local t = map and ns._QuestSpots and ns._QuestSpots(map)[q]
  local best, far
  for _, p in ipairs(t and t[key] or {}) do
    local d = num(ask(ns.DistanceTo, map, p.x, p.y)) or 1e6
    if not far or d < far then best, far = { map = map, x = p.x, y = p.y }, d end
  end
  return best, far
end

-- Monstres de chaque objectif à tuer d'une quête : { { npc, … }, … } et true si leur ordre est celui du jeu
local function kills(q)
  local raw, out = ns.QUEST_KILLS and ns.QUEST_KILLS[q], {}
  if not raw then return out, false end
  for part in raw:gsub("^%?", ""):gmatch("[^;]+") do
    local l = {}
    for id in part:gmatch("%d+") do l[#l + 1] = tonumber(id) end
    out[#out + 1] = l
  end
  return out, raw:sub(1, 1) ~= "?"
end

-- L'objectif à tuer n° i : { names, npc }
local function killTarget(q, i, count, text)
  local groups, sure = kills(q)
  local function named(l)
    local t = { names = {}, npc = l[1] }
    for _, id in ipairs(l) do local n = npcName(id); if n then t.names[#t.names + 1] = n; t.ids = t.ids or {}; t.ids[n] = id end end
    return t
  end
  -- Le monstre dont le nom est écrit dans l'objectif ; sinon, le même rang que dans le journal
  local best
  for _, l in ipairs(groups) do
    for _, id in ipairs(l) do
      local n = npcName(id)
      if n and text:find(n, 1, true) and (not best or #n > #best.by) then best = named(l); best.by, best.npc = n, id end
    end
  end
  if best then return best end
  local name = killName(text)
  local l = sure and #groups == count and groups[i] or nil
  if name then return { names = { name }, npc = l and l[1] or nil } end
  if l then local t = named(l); if #t.names > 0 then return t end end
  return nil
end

-- Porteurs d'un objet : les plus généreux d'abord, sans ceux qui le donnent trois fois moins souvent que le meilleur
local PER_ITEM = 24
local function carriers(q, text)
  for item, list in ((ns.CONFORT_QUEST_DROPS or {})[q] or ""):gmatch("(%d+):([%d,%-]+)") do
    item = tonumber(item)
    local iname = str(ask(C_Item and C_Item.GetItemNameByID, item))
    -- (nom pas encore reçu : demandé au jeu, et relu une seconde plus tard)
    if iname then waiting[-item] = nil
    else waiting[-item] = waiting[-item] or 0; ask(C_Item and C_Item.RequestLoadItemDataByID, item) end
    if iname and text:find(iname, 1, true) then
      local mobs, best = {}, 0
      for a, b in (list .. ","):gmatch("(%d+)%-?(%d*),") do
        a, b = tonumber(a), tonumber(b) or tonumber(a)
        for npc = a, math.min(b, a + PER_ITEM) do
          if #mobs >= PER_ITEM then break end
          local p = ns._QuestDropChance and ns._QuestDropChance(item, npc) or 0
          mobs[#mobs + 1] = { npc = npc, p = p }
          best = math.max(best, p)
        end
      end
      table.sort(mobs, function(a, b) if a.p ~= b.p then return a.p > b.p end return a.npc < b.npc end)
      local t = { names = {}, ids = {}, item = item, chance = mobs[1] and mobs[1].p > 0 and mobs[1].p or nil }
      for _, m in ipairs(mobs) do
        local n = m.p >= best / 3 and npcName(m.npc)
        if n and not t.ids[n] then t.names[#t.names + 1] = n; t.ids[n] = m.npc; t.npc = t.npc or m.npc end
      end
      return #t.names > 0 and t or nil
    end
  end
end

-- Cet objectif se fait-il dans la zone où tu es ? (01/01/2027 : « uniquement pour les quêtes de la zone en cours »)
-- D'après nos lieux d'abord ; sans lieu connu pour cette quête ici, d'après ce que le jeu montre sur la carte de la zone.
-- Dans un donjon : les quêtes rangées sous son nom dans ton journal.
local zoneNames
local function zoneTest(map)
  local zone = map and ns._Fleche and ns._Fleche.zoneOf(map) or map
  local spots, shown = zone and ns._QuestSpots and ns._QuestSpots(zone) or {}, {}
  for _, m in ipairs(zone == map and { zone } or { zone, map }) do
    for _, p in ipairs(ask(C_QuestLog.GetQuestsOnMap, m) or {}) do if type(p) == "table" and num(p.questID) then shown[p.questID] = true end end
  end
  -- (noms des zones : le titre sous lequel ton journal range la quête)
  if not (zoneNames and next(zoneNames)) then
    zoneNames = {}
    for id in pairs(ns.CONFORT_QUEST_PINS or {}) do local m = ask(C_Map and C_Map.GetMapInfo, id); if type(m) == "table" and str(m.name) then zoneNames[m.name] = id end end
  end
  local inside = ask(IsInInstance) == true
  local name = inside and str(ask(GetInstanceInfo)) or nil
  return zone, function(q, key, header, t)
    if t.near then return true end
    if inside then return name ~= nil and header == name or shown[q] == true end
    if not zone then return true end
    if spots[q] and next(spots[q]) then return spots[q][key] ~= nil and #spots[q][key] > 0 end
    -- (le jeu la montre ici, mais ses lieux connus sont ailleurs : elle t'attend là-bas)
    if #(ask(ns.QuestPlaces, q) or {}) > 0 then return false end
    -- (aucun lieu connu : rangée par ton journal sous une autre zone, elle n'est pas d'ici, même si la carte la dessine —
    -- « je suis au Berceau-de-l'Hiver et ça me propose des cibles d'une autre région ? », 01/01/2027)
    if header and zoneNames[header] and zoneNames[header] ~= zone then return false end
    return shown[q] == true
  end
end

local function tracked(Q, q) return not Q.GetQuestWatchType or ask(Q.GetQuestWatchType, q) ~= nil end
-- Une ligne par objectif : { key, quest, title, names, npc, item, chance, have, need, near, at, far, super }
local function targets(max)
  local Q, out = C_QuestLog, {}
  if not (Q and Q.GetNumQuestLogEntries and Q.GetInfo and Q.GetQuestObjectives) then return out end
  local map, near = num(ask(C_Map and C_Map.GetBestMapForUnit, "player")), nil
  local lost; near, lost = seen()
  local super = num(ask(C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID))
  local only, items = ns:ConfortOn("questFacesTracked"), ns:ConfortOn("questFacesItems")
  local zone, here = zoneTest(map)
  if not ns:ConfortOn("questFacesHere") then here = nil end
  local header
  for i = 1, num(ask(Q.GetNumQuestLogEntries)) or 0 do
    local info = ask(Q.GetInfo, i)
    if type(info) == "table" and info.isHeader then header = str(info.title) end
    local q = type(info) == "table" and not info.isHeader and num(info.questID)
    if q and (not only or q == super or tracked(Q, q)) and ask(Q.IsComplete, q) ~= true then
      local objs, count = ask(Q.GetQuestObjectives, q) or {}, 0
      for _, o in ipairs(objs) do if type(o) == "table" and o.type == "monster" then count = count + 1 end end
      local m, it = 0, 0
      for n, o in ipairs(objs) do
        local text, t, key = type(o) == "table" and str(o.text) or nil, nil, nil
        if text and o.type == "monster" then
          m = m + 1; key = "m" .. m
          if not o.finished then t = killTarget(q, m, count, text) end
        elseif text and o.type == "item" then
          it = it + 1; key = "i" .. it
          if items and not o.finished then t = carriers(q, text) end
        end
        if t then
          -- Celui qui est devant toi passe en tête de la macro, et c'est son visage
          for k, name in ipairs(t.names) do
            if near[name] then
              t.near = near[name]
              table.remove(t.names, k); table.insert(t.names, 1, name)
              if t.ids and t.ids[name] then t.npc = t.ids[name] end
              break
            end
          end
          -- Aucun de libre en vue, mais d'autres noms comptent aussi : les noms déjà pris passent en dernier
          if not t.near then
            local free, gone = {}, {}
            for _, name in ipairs(t.names) do table.insert(lost[name] and gone or free, name) end
            if gone[1] then
              t.taken = true
              for _, name in ipairs(gone) do free[#free + 1] = name end
              t.names = free
              if t.ids and t.ids[free[1]] then t.npc = t.ids[free[1]] end
            end
          end
          t.npc = t.npc or met[t.names[1]]
          t.key, t.quest, t.n, t.title = q .. ":" .. n, q, n, str(info.title) or ("#" .. q)
          t.have, t.need, t.super = num(o.numFulfilled) or 0, num(o.numRequired) or 0, q == super
          key = (ns.QuestKeys and ns.QuestKeys(q, objs) or {})[n] or key -- (nos données la rangent parfois autrement)
          t.spot = key
          t.at, t.far = nearest(q, key, zone)
          if not t.at and not here then -- (ses lieux sont dans une autre zone : la flèche sait y mener)
            local done = {}
            for _, p in ipairs(ask(ns.QuestPlaces, q) or {}) do
              if p.key == key and not done[p.map] then
                done[p.map] = true
                local at, d = nearest(q, key, p.map)
                if at and (not t.at or d < t.far) then t.at, t.far = at, d end
              end
            end
          end
          if not here or here(q, key, header, t) then out[#out + 1] = t end
        end
      end
    end
  end
  local function before(a, b)
    if a.super ~= b.super then return a.super end
    local x, y = a.far or 1e9, b.far or 1e9
    if x ~= y then return x < y end
    return a.quest < b.quest or a.quest == b.quest and a.n < b.n
  end
  table.sort(out, before)
  -- Un même monstre demandé deux fois : une seule ligne
  local had, list = {}, {}
  for _, t in ipairs(out) do if not had[t.names[1]] then had[t.names[1]] = true; list[#list + 1] = t end end
  -- Trop de lignes : ceux qui sont devant toi d'abord ; l'ordre à l'écran, lui, ne bouge pas quand un monstre passe
  if max and #list > max then
    local keep = {}
    for _, near in ipairs({ true, false }) do
      for _, t in ipairs(list) do if (t.near ~= nil) == near and #keep < max then keep[#keep + 1] = t end end
    end
    table.sort(keep, before)
    return keep
  end
  return list
end

-- Les monstres d'une même quête à la suite, à la place du premier d'entre eux
local function grouped(l)
  local out, done = {}, {}
  for _, t in ipairs(l) do
    if not done[t.quest] then
      done[t.quest] = true
      for _, o in ipairs(l) do if o.quest == t.quest then out[#out + 1] = o end end
    end
  end
  return out
end

-- Les rares tout près (module Rares, réglage « Cibler un rare tout près ») : sous les quêtes, pour que rien ne se décale sous
-- ta souris ; deux au plus. Celui qu'une quête demande déjà a sa ligne là-haut.
local RARE, MAX_RARE = "rare", 2
local function rares(had)
  local out = {}
  if not (ns.RareClose and ns:ConfortOn("rareFaces")) then return out end
  for _, c in ipairs(ask(ns.RareClose) or {}) do
    if #out >= MAX_RARE then break end
    local dup = false
    for _, t in ipairs(had) do for _, n in ipairs(t.names) do if n == c.name then dup = true end end end
    if not dup then
      out[#out + 1] = { key = "r" .. c.r.id, quest = RARE, rare = c.r, names = { c.name }, npc = c.r.id, near = c.near, taken = c.taken, at = c.at, have = 0, need = 0,
        title = ns.FrEn("Rare tout près", "Rare nearby") }
    end
  end
  return out
end

-- La macro : rien ne reste ciblé d'avant (hors combat), puis chaque nom tant que rien n'est ciblé, jamais un mort ; le
-- signe seulement sur un ennemi vivant qui n'en a pas. keep : on vise déjà l'un d'eux, le jeu passe au suivant du même nom.
local function macro(list, keep)
  local m = ns.TargetMark()
  local tail = m > 0 and ("\n" .. ns.MarkCommand() .. " [harm,nodead] ~" .. m) or ""
  local s = keep and "" or "/cleartarget [nocombat][dead]\n"
  for i, name in ipairs(list) do
    local line = "/targetexact " .. (i > 1 and "[noexists] " or "") .. name .. "\n/cleartarget [dead]"
    if i > 1 and #s + #line + 1 + #tail > MAX_MACRO then break end
    s = s .. (i > 1 and "\n" or "") .. line
  end
  return s .. tail
end

---------------------------------------------------------------------------
-- À l'écran
---------------------------------------------------------------------------
local box, rows, cards, list = nil, {}, {}, {}
local refresh
local function place()
  local p = ns.db.confortPos and ns.db.confortPos.ciblesQuete
  box:ClearAllPoints()
  if type(p) == "table" and p[1] then box:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0)
  else box:SetPoint("TOPLEFT", UIParent, "LEFT", 24, 140) end -- (par le haut : le premier cadre reste en place quand leur nombre change)
end
local function drop()
  if not (box and box.moving) then return end
  box.moving = false
  box:StopMovingOrSizing()
  ns.db.confortPos = ns.db.confortPos or {}
  local x, y = num(ask(box.GetLeft, box)), num(ask(box.GetTop, box))
  if x and y then ns.db.confortPos.ciblesQuete = { "TOPLEFT", "BOTTOMLEFT", x, y }; place()
  else local p, _, rp, px, py = box:GetPoint(); ns.db.confortPos.ciblesQuete = { p, rp, px, py } end
end
local function lift()
  if not calm() then ns.Notice(ns.FrEn("Les cibles se déplacent hors combat.", "Targets can be moved out of combat.")) return end
  GameTooltip:Hide(); box:StartMoving(); box.moving = true
end
-- La poignée (01/01/2027, « pouvoir déplacer le module de suivi cible » : glisser un cadre marchait déjà, mais rien ne le
-- montrait) : un bandeau au-dessus du bloc dès que la souris y passe. Glisser : déplacer ; clic droit : à sa place de départ.
local grip
local function showGrip()
  if not grip then
    grip = CreateFrame("Frame", "FORGEVERCiblesPoignee", box, "TooltipBackdropTemplate")
    grip:SetSize(W, 22); grip:SetPoint("BOTTOMLEFT", box, "TOPLEFT", 0, 0); grip:EnableMouse(true); grip:RegisterForDrag("LeftButton"); grip:SetClampedToScreen(true)
    grip.text = grip:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); grip.text:SetPoint("CENTER")
    grip:SetScript("OnDragStart", lift); grip:SetScript("OnDragStop", drop)
    grip:SetScript("OnMouseUp", function(_, mouse)
      if mouse ~= "RightButton" or box.moving or not calm() then return end
      if ns.db.confortPos then ns.db.confortPos.ciblesQuete = nil end
      place()
    end)
    grip:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(ns.FrEn("Cibles de tes quêtes", "Your quest targets"), 1, 0.82, 0)
      ns.TrAdd(GameTooltip, "Glisser : déplacer", 0.3, 1, 0.3)
      GameTooltip:AddLine(ns.FrEn("Clic droit : remettre à sa place de départ", "Right-click: back to its starting place"), 0.3, 1, 0.3)
      GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    grip.wait = 0
    -- (souris partie : il s'efface une demi-seconde plus tard ; rien ne tourne quand il est caché)
    grip:SetScript("OnUpdate", function(self, s)
      if box.moving or self:IsMouseOver() or box:IsMouseOver() then self.wait = 0 return end
      self.wait = self.wait + s
      if self.wait > 0.5 then self:Hide() end
    end)
  end
  grip.text:SetText(ns.FrEn("Cibles de tes quêtes · glisser", "Your quest targets · drag"))
  grip.wait = 0; grip:Show()
end
local function tip(b)
  local t = b.t
  if not t then return end
  showGrip()
  GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
  GameTooltip:AddLine(t.names[1], 1, 0.82, 0)
  GameTooltip:AddLine(t.title, 1, 1, 1, true)
  if t.rare then
    GameTooltip:AddLine(ns.RareLevelText(t.rare), 0.7, 0.72, 0.78)
    local up = (ns.RareUseful(t.rare) or {})[1]
    if up then GameTooltip:AddLine(ns.FrEn("Utile pour toi : ", "Useful for you: ") .. ns:ItemLinkOrName(up.d.id), 1, 0.82, 0.3) end
  end
  if t.item then
    local iname = str(ask(C_Item and C_Item.GetItemNameByID, t.item))
    if iname then GameTooltip:AddDoubleLine(iname, t.chance and ns._QuestChanceText and ns._QuestChanceText(t.chance) or " ", 0.3, 1, 0.35, 1, 1, 1) end
  end
  if #t.names > 1 then
    GameTooltip:AddLine(ns.FrEn("Comptent aussi :", "Also count:"), 0.7, 0.72, 0.78)
    for i = 2, math.min(#t.names, 6) do GameTooltip:AddLine("  " .. t.names[i], 1, 1, 1) end
  end
  local m = ns.TargetMark()
  -- (en raid, le jeu réserve les signes au chef et à ses assistants : « plus de crâne avec le bouton », 01/01/2027)
  local barred = m > 0 and ask(IsInRaid) == true and not (ask(UnitIsGroupLeader, "player") or ask(UnitIsGroupAssistant, "player"))
  ns.TrAdd(GameTooltip, m > 0 and not barred and "Clic : le cibler et lui poser ton signe" or "Clic : le cibler", 0.3, 1, 0.3)
  if barred then ns.TrAdd(GameTooltip, "En raid, seuls le chef et ses assistants posent un signe.", 0.7, 0.72, 0.78) end
  if t.at then ns.TrAdd(GameTooltip, "Clic droit : la flèche t'y mène", 0.3, 1, 0.3) end
  ns.TrAdd(GameTooltip, "Glisser : déplacer", 0.7, 0.72, 0.78)
  GameTooltip:Show()
end
local BAR = W - 8 - 8 - FACE - 9 - 66 -- (66 : la place de la distance)
-- La carte d'une quête : le fond des infobulles du jeu, son rond (celui du journal : doré si la flèche la suit) et son titre
local function card(i)
  local c = CreateFrame("Frame", nil, box, "TooltipBackdropTemplate")
  c:SetWidth(W); c:SetFrameLevel(box:GetFrameLevel() + 1); c:Hide()
  c.ring = c:CreateTexture(nil, "ARTWORK"); c.ring:SetSize(17, 17); c.ring:SetPoint("TOPLEFT", 9, -6)
  c.dots = c:CreateTexture(nil, "OVERLAY"); c.dots:SetSize(17, 17); c.dots:SetPoint("CENTER", c.ring)
  c.title = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); c.title:SetPoint("LEFT", c.ring, "RIGHT", 5, 0); c.title:SetPoint("RIGHT", c, "RIGHT", -9, 0)
  c.title:SetJustifyH("LEFT"); if c.title.SetWordWrap then c.title:SetWordWrap(false) end
  c.hover = c:CreateTexture(nil, "BACKGROUND", nil, 2); c.hover:SetPoint("TOPLEFT", 4, -4); c.hover:SetPoint("TOPRIGHT", -4, -4); c.hover:SetHeight(HEAD - 4)
  c.hover:SetColorTexture(1, 0.82, 0, 0.14); c.hover:Hide()
  -- Le titre : un clic suit la quête, comme son rond dans le journal (la flèche y mène) ; un second clic ne la suit plus
  -- (01/01/2027, « cliquer sur une suit la quête ? »). Il se saisit aussi pour déplacer : ce geste-là ne compte pas comme un clic.
  c:EnableMouse(true); c:RegisterForDrag("LeftButton"); c:SetScript("OnDragStop", drop)
  c:SetScript("OnMouseDown", function() c.dragged = false end)
  c:SetScript("OnDragStart", function() c.dragged = true; lift() end)
  c:SetScript("OnMouseUp", function(_, mouse)
    if mouse ~= "LeftButton" or c.dragged == true or not num(c.q) then return end
    local S = C_SuperTrack
    ask(S and S.SetSuperTrackedQuestID, num(ask(S and S.GetSuperTrackedQuestID)) == c.q and 0 or c.q)
    GameTooltip:Hide()
  end)
  c:SetScript("OnEnter", function()
    showGrip()
    if not num(c.q) then return end -- (carte des rares : rien à suivre d'un clic)
    c.hover:Show()
    GameTooltip:SetOwner(c, "ANCHOR_RIGHT")
    GameTooltip:AddLine(c.title:GetText() or "", 1, 0.82, 0, true)
    if num(ask(C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID)) == c.q then GameTooltip:AddLine(ns.FrEn("Clic : ne plus la suivre", "Click: stop following it"), 0.3, 1, 0.3)
    else GameTooltip:AddLine(ns.FrEn("Clic : suivre cette quête", "Click: follow this quest"), 0.3, 1, 0.3) end
    ns.TrAdd(GameTooltip, "Glisser : déplacer", 0.7, 0.72, 0.78)
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function() c.hover:Hide(); GameTooltip:Hide() end)
  cards[i] = c
  return c
end
local function build(i)
  local b = CreateFrame("Button", "FORGEVERCibleQuete" .. i, box, "SecureActionButtonTemplate")
  b.t, b.drawn = false, false
  b:SetSize(W - 8, H); b:Hide() -- (sa place : layout)
  b:SetFrameLevel(box:GetFrameLevel() + 5)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:SetAttribute("useOnKeyDown", false); b:SetAttribute("type1", "macro")
  b.hover = b:CreateTexture(nil, "HIGHLIGHT"); b.hover:SetAllPoints(); b.hover:SetColorTexture(1, 0.82, 0, 0.12)
  -- Halo quand il est devant toi
  b.glow = b:CreateTexture(nil, "ARTWORK"); b.glow:SetPoint("TOPLEFT", 0, -2); b.glow:SetPoint("BOTTOMLEFT", 0, 2); b.glow:SetWidth(3); b.glow:SetColorTexture(0.3, 1, 0.35, 0.95); b.glow:Hide()
  b.face = b:CreateTexture(nil, "ARTWORK"); b.face:SetSize(FACE, FACE); b.face:SetPoint("LEFT", 8, 0)
  b.edge = b:CreateTexture(nil, "BACKGROUND"); b.edge:SetPoint("TOPLEFT", b.face, -1, 1); b.edge:SetPoint("BOTTOMRIGHT", b.face, 1, -1); b.edge:SetColorTexture(0.55, 0.42, 0.14, 1)
  b.dark = b:CreateTexture(nil, "BORDER"); b.dark:SetAllPoints(b.face); b.dark:SetColorTexture(0.05, 0.06, 0.1, 1)
  b.model = CreateFrame("PlayerModel", nil, b); b.model:SetAllPoints(b.face); b.model:Hide()
  if b.model.EnableMouse then b.model:EnableMouse(false) end
  if b.model.SetKeepModelOnHide then b.model:SetKeepModelOnHide(true) end
  -- (le modèle peut arriver après coup : le gros plan sur la tête est redemandé à ce moment-là)
  pcall(b.model.SetScript, b.model, "OnModelLoaded", function(m) if m.SetPortraitZoom then pcall(m.SetPortraitZoom, m, 1) end end)
  -- Par-dessus le visage : le signe qui sera posé
  b.over = CreateFrame("Frame", nil, b); b.over:SetAllPoints(); b.over:SetFrameLevel(b:GetFrameLevel() + 3)
  b.count = b.over:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); b.count:SetPoint("TOPRIGHT", -8, -4); b.count:SetJustifyH("RIGHT")
  b.name = b.over:CreateFontString(nil, "OVERLAY", "GameFontNormal"); b.name:SetPoint("TOPLEFT", b.face, "TOPRIGHT", 9, -1); b.name:SetPoint("RIGHT", b.count, "LEFT", -6, 0)
  -- L'avancée : une barre sous le nom ; à sa droite, la distance (ou « en vue »)
  b.far = b.over:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.far:SetPoint("BOTTOMRIGHT", -8, 5); b.far:SetJustifyH("RIGHT")
  b.trough = b.over:CreateTexture(nil, "BORDER"); b.trough:SetPoint("BOTTOMLEFT", b.face, "BOTTOMRIGHT", 9, 4); b.trough:SetSize(BAR, 4); b.trough:SetColorTexture(1, 1, 1, 0.14)
  b.bar = b.over:CreateTexture(nil, "ARTWORK"); b.bar:SetPoint("LEFT", b.trough); b.bar:SetHeight(4); b.bar:SetColorTexture(1, 0.82, 0, 0.95); b.bar:Hide()
  b.info = b.over:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.info:SetPoint("BOTTOMLEFT", b.face, "BOTTOMRIGHT", 9, 1); b.info:SetJustifyH("LEFT"); b.info:SetTextColor(0.72, 0.75, 0.82); b.info:Hide() -- (un rare : son niveau)
  b.name:SetJustifyH("LEFT"); if b.name.SetWordWrap then b.name:SetWordWrap(false) end
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", lift)
  b:SetScript("OnDragStop", drop)
  b:SetScript("OnEnter", tip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- Tu vises déjà l'un d'eux : la macro passe au suivant (hors combat ; en combat elle reste telle qu'elle est)
  b:SetScript("PreClick", function(self, mouse)
    if mouse ~= "LeftButton" or not (self.t and calm()) then return end
    local on, keep = ask(UnitIsDead, "target") ~= true and str(ask(UnitName, "target")), false
    for _, n in ipairs(self.t.names) do if on == n then keep = true end end
    -- Seulement les noms dont un monstre libre est en vue, ou dont on ne voit aucun ; tous pris : le clic ne cible rien
    local near, lost = seen()
    local free = {}
    for _, n in ipairs(self.t.names) do if near[n] then table.insert(free, 1, n) elseif not lost[n] then free[#free + 1] = n end end
    self.none = not free[1]
    self:SetAttribute("macrotext1", free[1] and macro(free, keep) or "")
  end)
  b:SetScript("PostClick", function(self, mouse)
    local t = self.t
    if mouse == "LeftButton" and t then
      if self.none == true then ns.Notice(ns.FrEn("Ceux en vue sont déjà pris par un autre joueur.", "The ones in sight are already taken by another player."))
      elseif ask(UnitIsTapDenied, "target") == true then ns.Notice(ns.FrEn("Déjà pris par un autre joueur : reclique pour le suivant.", "Already taken by another player: click again for the next one.")) end
      self.none = false
      if calm() then self:SetAttribute("macrotext1", macro(t.names)) end -- (en combat, la macro reste comme elle est : toujours la complète)
    end
    if mouse ~= "RightButton" or not (t and t.at) then return end
    if ns.GoTo(t.at.map, t.at.x, t.at.y, t.names[1]) then
      if ns.GoLabel then if t.rare then ns.GoLabel.rare = t.rare.id else ns.GoLabel.quest, ns.GoLabel.n = t.quest, t.n end end -- (le repère part quand l'objectif est fini)
      ns.Notice(string.format(ns.FrEn("La flèche te mène à : %s", "The arrow leads you to: %s"), t.names[1]))
    end
  end)
  rows[i] = b
  return b
end

-- Un nom trop long rapetisse un peu, plutôt que d'être coupé
local function fit(t, room)
  if not t.SetTextScale then return end
  t:SetTextScale(1)
  local w = num(ask(t.GetUnboundedStringWidth, t))
  if w and w > room and w > 0 then t:SetTextScale(math.max(0.8, room / w)) end
end
-- (toujours la vraie 3D, demandée : un portrait plat l'avait remplacée le 01/01/2027, « plus de 3D sur la cible ? »)
-- Le visage : son modèle en 3D dès que le jeu le connaît, sinon le portrait du monstre en vue, sinon une image
local function paintFace(b, t)
  if t.npc and b.model.SetCreature and hasLook(t.npc) then
    if b.drawn ~= t.npc then
      b.model:Show()
      if pcall(b.model.SetCreature, b.model, t.npc) then
        b.drawn = t.npc
        if b.model.SetPortraitZoom then pcall(b.model.SetPortraitZoom, b.model, 1) end
      else b.drawn = false end
    end
    if b.drawn then b.model:Show(); b.face:Hide(); return end
  end
  b.drawn = false
  b.model:Hide(); b.face:Show()
  if t.near and SetPortraitTexture and pcall(SetPortraitTexture, b.face, t.near) then b.face:SetTexCoord(0, 1, 0, 1); return end
  b.face:SetTexture(t.item and ask(C_Item and C_Item.GetItemIconByID, t.item) or KILL_ICON); b.face:SetTexCoord(0.07, 0.93, 0.07, 0.93)
end
-- Les chiffres (permis aussi en combat) : « 3/6 », une coche quand c'est fini
local function paintCount(b)
  local t = b.t
  if not t then return end
  b.trough:SetShown(not t.rare); b.info:SetShown(t.rare ~= nil)
  if t.rare then b.count:SetText(""); b.bar:Hide(); b.over:SetAlpha(1); b.info:SetText(ns.RareLevelText(t.rare)) return end
  local o = (ask(C_QuestLog.GetQuestObjectives, t.quest) or {})[t.n]
  if type(o) == "table" then t.have, t.need, t.finished = num(o.numFulfilled) or t.have, num(o.numRequired) or t.need, o.finished == true end
  b.count:SetText(t.finished and "|A:common-icon-checkmark:14:14|a" or t.need > 0 and (t.have .. "/" .. t.need) or "")
  local part = t.finished and 1 or t.need > 0 and math.min(1, t.have / t.need) or 0
  b.bar:SetShown(part > 0); if part > 0 then b.bar:SetWidth(BAR * part) end
  b.over:SetAlpha(t.finished and 0.55 or 1)
end
-- « 85 m », « 1,2 km », ou « en vue » ; suivie chaque seconde, aussi en combat
local function paintFar(b)
  local t = b.t
  if not t then return end
  if t.near then b.far:SetText(ns.FrEn("en vue", "in sight")); b.far:SetTextColor(0.3, 1, 0.35) return end
  if t.taken then b.far:SetText(ns.FrEn("déjà pris", "taken")); b.far:SetTextColor(0.75, 0.6, 0.45) return end
  if t.rare then t.far = t.at and num(ask(ns.DistanceTo, t.at.map, t.at.x, t.at.y))
  elseif t.at then local at, d = nearest(t.quest, t.spot, t.at.map); if at then t.at, t.far = at, d end end
  local d = t.at and t.far
  if not d or d >= 1e6 then b.far:SetText("") return end
  b.far:SetText(ask(ns.DistanceText, d) or "")
  b.far:SetTextColor(0.72, 0.75, 0.82)
end
local function paint(b, t)
  b.t = t
  b:SetAttribute("macrotext1", macro(t.names))
  b.name:SetText(t.names[1])
  b.glow:SetShown(t.near ~= nil)
  paintFace(b, t); paintCount(b); paintFar(b)
  fit(b.name, W - 8 - 8 - FACE - 9 - 14 - (num(ask(b.count.GetStringWidth, b.count)) or 30))
  b:Show()
  if GameTooltip:IsOwned(b) then tip(b) end
end
-- Chaque quête et ses monstres, l'une sous l'autre ; rend la hauteur de l'ensemble
local function layout()
  local y, k, n = 0, 0, #list
  local i = 1
  while i <= n do
    local q, c, first = list[i].quest, nil, i
    k = k + 1; c = cards[k] or card(k)
    while i <= n and list[i].quest == q do
      local b = rows[i]
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", box, "TOPLEFT", 4, -(y + HEAD + (i - first) * H))
      i = i + 1
    end
    local t = list[first]
    c:ClearAllPoints(); c:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -y); c:SetHeight(HEAD + (i - first) * H + FOOT)
    c.q = q; c.title:SetText(t.title); fit(c.title, W - 42)
    if t.super then c.title:SetTextColor(1, 0.82, 0) else c.title:SetTextColor(0.85, 0.87, 0.92) end
    ns.GameArt(c.ring, t.super and "ui-questpoi-questnumber-supertracked" or "ui-questpoi-questnumber")
    ns.GameArt(c.dots, t.super and "quest-in-progress-icon-brown" or "quest-in-progress-icon-yellow")
    if t.rare then -- (l'étoile que le jeu met aux rares ; sinon leur tête de dragon)
      c.dots:Hide(); c.title:SetTextColor(0.75, 0.85, 1)
      ns.GameArt(c.ring, "VignetteKill")
      if not c.ring:IsShown() then c.ring:SetTexture("Interface\\Icons\\INV_Misc_Head_Dragon_Black"); c.ring:SetTexCoord(0.07, 0.93, 0.07, 0.93); c.ring:Show() end
    elseif not c.ring:IsShown() then -- (dessin absent de ce client : le point d'interrogation des quêtes)
      c.ring:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon"); c.ring:SetTexCoord(0, 1, 0, 1); c.ring:Show(); c.dots:Hide()
    end
    c:Show()
    y = y + HEAD + (i - first) * H + FOOT + GAP
  end
  for j = k + 1, #cards do cards[j]:Hide() end
  return math.max(1, y - GAP)
end
local function hidden()
  if not (ns:ConfortOn("questFaces") or ns:ConfortOn("rareFaces")) or ask(UnitOnTaxi, "player") then return true end
  local inside, kind = false, nil
  if IsInInstance then inside, kind = IsInInstance() end
  return inside and (kind == "pvp" or kind == "arena") -- (champ de bataille : tes quêtes attendent dehors)
end
local retry
local later = false
local function draw()
  if box and box.moving then return end
  local off = hidden()
  list = not off and ns:ConfortOn("questFaces") and grouped(targets(math.min(num(ns:Confort("questFacesMax")) or 4, MAX))) or {}
  local near = off and {} or rares(list)
  for _, t in ipairs(near) do list[#list + 1] = t end
  -- (un rare parti ou laissé derrière toi ne prévient pas : relu toutes les cinq secondes, tant qu'il y en a un)
  if near[1] and not later then later = true; C_Timer.After(5, function() later = false; refresh() end) end
  local n = #list
  if n > 0 and not box then
    box = CreateFrame("Frame", "FORGEVERCiblesQuete", UIParent); box.moving = false
    box:SetFrameStrata("LOW"); box:SetMovable(true); box:SetClampedToScreen(true); box:SetSize(W, H)
    box.wait = 0
    box:SetScript("OnUpdate", function(self, s)
      self.wait = self.wait + s
      if self.wait < 1 then return end
      self.wait = 0
      for _, b in ipairs(rows) do if b:IsShown() then paintFar(b) end end
    end)
    place()
  end
  if not box then return end
  for i = 1, n do paint(rows[i] or build(i), list[i]) end
  for i = n + 1, #rows do rows[i]:Hide(); rows[i].t = false; rows[i]:SetAttribute("macrotext1", nil) end
  box:SetShown(n > 0)
  box:SetHeight(layout())
  -- Un nom ou un visage que le jeu cherche encore : on redemande, trente fois au plus
  local more = false
  for id, k in pairs(waiting) do if k < 30 then waiting[id] = k + 1; more = true end end
  if more and not retry and not hidden() then
    retry = true
    C_Timer.After(1, function() retry = false; refresh() end)
  end
end
local soon = false
function refresh()
  if soon then return end
  soon = true
  C_Timer.After(0.5, function()
    soon = false
    if not calm() then
      -- (en combat, le bouton ne change pas ; son dessin, si : une quête prise juste avant le combat a son visage tout de suite)
      if box and box:IsShown() then seen() end
      for _, b in ipairs(rows) do
        if b:IsShown() and b.t then
          paintCount(b)
          b.t.npc = b.t.npc or met[b.t.names[1]]
          if b.t.npc and b.drawn ~= b.t.npc and hasLook(b.t.npc) then paintFace(b, b.t) end
        end
      end
    end
    ns.ConfortCalm("questFaces", draw)
  end)
end
ns.ConfortEvent({ "questFaces", "rareFaces" }, { "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "SUPER_TRACKING_CHANGED", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD",
  "UNIT_FACTION", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_CONTROL_GAINED", "PLAYER_CONTROL_LOST" }, function() refresh() end)
ns.ConfortEvent({ "questFaces", "rareFaces" }, "PLAYER_REGEN_DISABLED", drop) -- (en combat, le jeu ne laisse plus le lâcher)
ns.ConfortWhen({ "questFaces", "rareFaces", "questFacesTracked", "questFacesHere", "questFacesItems", "questFacesMax", "targetMark" }, function()
  _G["BINDING_NAME_CLICK FORGEVERCibleQuete1:LeftButton"] = ns.FrEn("Cibler le monstre de ta quête", "Target your quest's monster")
  refresh()
end)
ns._QuestFaces = { soon = function() refresh() end, targets = targets, macro = macro, draw = function() draw() end, rows = function() return rows end, box = function() return box end, grip = function() return grip end, cards = function() return cards end } -- (tests)
