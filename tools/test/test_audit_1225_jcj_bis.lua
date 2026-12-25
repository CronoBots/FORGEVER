-- Audit du 25/12/2026 : modules JcJ et BiS (armes du mauvais type, ligne « deux mains » d'une spé à deux armes, noms et
-- provenances coupés, sources des listes, plafond d'honneur, rangs fermés cette semaine, appel aux armes déduit)
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function rowOf(b, slot) for _, r in ipairs(b.rows) do if r.slot == slot then return r end end end
local function listFind(field, text)
  for _, d in ipairs(WFOHubFrame.list) do if clean(d[field]):find(text, 1, true) then return d end end
end

-- 1. Notes du tableau BiS : comme ns:ScoreItem (DPS du mauvais type d'arme ×0,1, effets d'arme comptés)
do
  local seen, bad, proc = 0, nil, 0
  for _, key in ipairs({ "HUNTER_SV", "WARRIOR_FURY_2H", "ROGUE_COMBAT_VENOM", "MAGE_FROSTFIRE" }) do
    local b = ns.BisBoard(key, "pre")
    for _, slot in ipairs({ "2h", "mh", "oh", "ranged", "head" }) do
      for _, e in ipairs((rowOf(b, slot) or { items = {} }).items) do
        if e.s and not ns.IsExcludedLoc(e.d.loc) then -- (jets : notés 0 pour le chasseur qui fait ce test)
          local want = ns:ScoreItem("wfo:" .. e.id, { profileKey = key, intrinsic = true })
          local s = e.s >= 1e6 and e.s - 1e6 or e.s
          seen = seen + 1
          if (e.d.stats or {}).PROC then proc = proc + 1 end
          if math.abs(want - s) > 0.1 then bad = key .. " " .. slot .. " " .. e.id .. " : " .. s .. " au lieu de " .. want end
        end
      end
    end
  end
  check("BiS : même note que l'infobulle pour les armes (" .. seen .. " objets, " .. proc .. " à effet)", seen > 20 and not bad, bad)
end

-- 2. Spé à deux armes : la ligne « deux mains » des guides est une variante, pas un premier choix
do
  local b = ns.BisBoard("WARRIOR_FURY", "raid")
  local r = rowOf(b, "2h")
  check("Fureur, raid : la ligne « deux mains » reste, dite variante", r and r.alt == true)
  local inHeads = false
  for _, e in ipairs(ns.BisHeads(b)) do if r and e == r.items[1] then inHeads = true end end
  check("Fureur, raid : l'arme à deux mains ne compte pas parmi les premiers choix", r and not inHeads)
  check("Armes : sa ligne « deux mains » reste un premier choix", rowOf(ns.BisBoard("WARRIOR_ARMS", "raid"), "2h").alt == nil)
end

-- 3. La page BiS : sources et dates, noms et provenances longs
ns:ShowHub("bis"); RunTimers()
local function sub(key, list) ns.ShowBis(key, list); RunTimers(); return clean(WFOHubFrame.pageSub._text) end
do
  local day, pday = ns.ShortDate(ns.BIS_SOURCES_READ), ns.ShortDate(ns.BIS_PVP_READ)
  local t = sub("WARRIOR_FURY", "pre")
  check("avant raid : les cinq guides et la date", t:find("5 guides (WoWSims, Icy Veins, Wowhead, Method, Overgear), relus le " .. day, 1, true), t)
  t = sub("HUNTER_BM", "raid")
  check("raid : les guides de la spé", t:find("3 guides (WoWSims, Icy Veins, Wowhead), relus le " .. day, 1, true), t)
  t = sub("DRUID_FERAL", "raid")
  check("raid, un seul guide : son nom, au singulier", t:find("d'un guide (Icy Veins), relu le " .. day, 1, true), t)
  t = sub("HUNTER_BM", "pvp")
  check("JcJ : ForeverDB et la date", t:find("ForeverDB, relevée le " .. pday, 1, true), t)
  for key in pairs(ns.BIS_CONSENSUS) do
    if ns.BisBoard(key, "pre").sources == 4 then
      t = sub(key, "pre")
      check("quatre guides sur cinq : pas de noms devinés", t:find("4 guides, relus", 1, true), t)
      break
    end
  end
  local s = ns._BisSubs("Donjon", "Pic Rochenoire inférieur (LBRS)")
  check("provenance : de la plus longue à la plus courte", #s == 3 and s[1] == "Donjon · Pic Rochenoire inférieur (LBRS)" and s[2] == "Donjon · LBRS" and s[3] == "LBRS", table.concat(s, " | "))
  s = ns._BisSubs("Raid", "Les profondeurs des Saisons")
  check("provenance sans abréviation : le lieu seul en dernier", #s == 2 and s[2] == "Les profondeurs des Saisons")
  check("provenance sans lieu", #ns._BisSubs("JcJ", nil) == 1)
  -- (largeur simulée : 6 px par lettre)
  local F, keep = MockFrame, rawget(MockFrame, "GetUnboundedStringWidth")
  F.GetUnboundedStringWidth = function(self) return select(2, clean(self._text):gsub("[^\128-\191]", "")) * 6 end
  ns.ShowBis("WARRIOR_FURY", "pre"); RunTimers()
  local cut, cells, lost = 0, 0, nil
  for _, r in ipairs(WFOHubFrame.rows) do
    local c = r._shown and rawget(r, "cardF")
    if c and r.data and r.data.row then r.data.draw(c, r, r.data, 800, 46) end -- (cases de 234 px : 178 utiles)
    for _, b in ipairs(c and rawget(c, "bisP") and c.bisP.cells or {}) do
      if b._shown and b.data then
        cells = cells + 1
        if b.from then cut = cut + 1; if not clean(b.from):find("·", 1, true) then lost = b.from end end
      end
    end
  end
  F.GetUnboundedStringWidth = keep
  check("cases étroites : provenance raccourcie, entière au survol (" .. cut .. " sur " .. cells .. ")", cells > 20 and cut > 0 and cut < cells and not lost, lost)
  -- Survol : la provenance entière
  local lines, add = {}, GameTooltip.AddLine
  GameTooltip.AddLine = function(_, t2) lines[#lines + 1] = clean(t2) end
  for _, r in ipairs(WFOHubFrame.rows) do
    local c = r._shown and rawget(r, "cardF")
    for _, b in ipairs(c and rawget(c, "bisP") and c.bisP.cells or {}) do
      if #lines == 0 and b._shown and b.from then b.why = false; b._scripts.OnEnter(b); check("survol : provenance entière", lines[1] == clean(b.from), lines[1]) end
    end
  end
  GameTooltip.AddLine = add
end

-- 4. « Où aller d'abord » : la ligne JcJ dit le rang et ouvre les récompenses
do
  local b, pl = ns.BisBoard("HUNTER_BM", "pvp"), nil
  for _, x in ipairs(ns.BisPlaces(b)) do if x.kind == "JcJ" then pl = x end end
  local top = 0
  for _, e in ipairs(ns.BisHeads(b)) do top = math.max(top, ns.PvPNeedRank(e.id)) end
  check("lieu « JcJ » : le plus haut rang demandé", pl and pl.rank == top and top >= 8, pl and pl.rank)
  ns.ShowBis("HUNTER_BM", "pvp"); RunTimers()
  local row
  for _, r in ipairs(ns._HeroFrame.side.rows) do if r._shown and r.x and r.x.title == ns.Tr("JcJ") then row = r end end
  check("ligne « JcJ » : rang et lien", row and row.x.sub == "jusqu'au rang " .. top and row.x.go ~= nil, row and row.x.sub)
  if row then row.x.go(); RunTimers(); check("clic : la page Récompenses", WFOHubFrame.page == "pvpshop") end
end

-- 5. Mon JcJ : pas de titre seul, niveau requis, étiquettes, sources
C_CurrencyInfo = C_CurrencyInfo or {}
C_CurrencyInfo.GetCurrencyInfo = function(id) return id == 1792 and { quantity = 23500, name = "Points d'honneur" } or nil end
GetPVPLifetimeStats, GetPVPSessionStats, GetPVPYesterdayStats, GetPVPThisWeekStats, GetPVPLastWeekStats = nil, nil, nil, nil, nil
ns._PvpOpen("games"); RunTimers()
check("Mes parties sans aucun chiffre : pas de titre « Victoires honorables » seul", not listFind("header", "Victoires honorables"))
GetPVPLifetimeStats = function() return 12, 0 end
ns._PvpOpen("games"); RunTimers()
check("Mes parties avec un chiffre : le titre revient", listFind("header", "Victoires honorables") ~= nil and listFind("title", "À vie") ~= nil)
do
  local lvl, gear = UnitLevel, ns.PvPGear
  local d
  for id in pairs(ns.ITEMS_DB) do local x = ns.DBItem(id); if x and (x.src or ""):sub(1, 1) == "p" and x.req == 60 and ns:PvPRankRequired(x) > 0 then d = x break end end
  ns.PvPGear = function() return { { d = d, gain = 5, pct = 10, rank = 8 } } end
  local function line() ns._PvpHome(); RunTimers(); for _, x in ipairs(WFOHubFrame.list) do if x.id == d.id then return clean(x.sub) end end end
  UnitLevel = function() return 23 end
  check("pièce JcJ au niveau 23 : « niveau 60 »", line() == "Rang 8 · niveau 60", line())
  UnitLevel = function() return 60 end
  check("au niveau 60 : rien de plus", not tostring(line()):find("niveau", 1, true), line())
  UnitLevel, ns.PvPGear = lvl, gear
end
do
  local keepS, keepO = ns.BGStats, ns.ConfortOn
  ns.ConfortOn = function(self, k) if k == "bgStats" then return true end return keepO(self, k) end
  local function bg(map, name) return { map = map, name = name, n = 4, w = 2, known = 4, winPct = 50, min = 15, dur = 15, durN = 4, call = map == 489, current = true,
    bestHonor = map == 489, honorGame = 300, honorH = 1200, ptsExp = map == 30 and 0 or 92, ptsExpH = 300 } end
  ns.BGStats = function() return { bg(489, "Goulet des Chanteguerres"), bg(30, "Vallée d'Alterac") } end
  ns._PvpHome(); RunTimers()
  local r = listFind("title", "Goulet des Chanteguerres")
  check("accueil : une seule étiquette dans le titre, l'autre dessous", r and clean(r.title) == "Goulet des Chanteguerres  pendant l'appel aux armes" and clean(r.sub):find("le plus d'honneur · ", 1, true) == 1, r and clean(r.title) .. " / " .. clean(r.sub))
  local last = r and clean(r.tipLines[#r.tipLines]) or ""
  check("infobulle : source des points de rang en dernier", last:find("guide JcJ Wowhead du 16/12/2026", 1, true) and last:find("seuls les 150 points", 1, true), last)
  local av = listFind("title", "Vallée d'Alterac")
  check("Alterac : règle pas vérifiée en jeu", av and clean(av.tipLines[#av.tipLines]):find("pas vérifiée en jeu", 1, true))
  ns._PvpOpen("bg"); RunTimers()
  r = listFind("title", "Goulet des Chanteguerres")
  check("vue Champs de bataille : les deux étiquettes restent dans le titre", r and clean(r.title):find("pendant l'appel aux armes", 1, true) and clean(r.title):find("le plus d'honneur", 1, true))
  ns.BGStats, ns.ConfortOn = keepS, keepO
end

-- 6. Récompenses : plafond d'honneur et rangs fermés
do
  local INFO = { renownLevel = 11, renownReputationEarned = 100, renownLevelThreshold = 2500, currentWeekProgressiveMaxLevel = 12, maxLevel = 14 }
  C_MajorFactions = { GetMajorFactionProgressionInfo = function(id) if id == 2800 then return INFO end end }
  local w, keep = ns:HubWishlist(), {}
  for k in pairs(w) do keep[k] = true end
  wipe(w)
  local n = 0
  for id in pairs(ns.ITEMS_DB) do
    local d = ns.DBItem(id)
    if n < 3 and d and d.loc == "INVTYPE_2HWEAPON" and (d.src or ""):sub(1, 1) == "p" and (ns.PvPCost(d) or {}).honor and ns:PvPRankRequired(d) == 14 then w[id] = true; n = n + 1 end
  end
  ns._ShopOpen("goal"); RunTimers()
  check("trois armes épiques : le plafond d'honneur est rappelé", n == 3 and listFind("title", "Plafond d'honneur : 25") ~= nil, n)
  check("la fiche garde « Tu as X sur Y »", clean(ns._HeroFrame.line._text):find("Tu as 23", 1, true) ~= nil, ns._HeroFrame.line._text)
  local shut = listFind("title", "Rang 14 : pas encore accessible cette semaine")
  check("rang 14 fermé cette semaine : dit, avec le rang ouvert", shut and shut.sub:find("jusqu'au rang 12", 1, true))
  check("les points de rang restent dans la fiche", clean(ns._HeroFrame.todo._text):find("points de rang", 1, true) ~= nil)
  ns._ShopOpen("arms"); RunTimers()
  local h = listFind("header", "Rang 14")
  check("titre du rang 14 : points et semaine", h and h.header:find("points de rang · pas encore accessible cette semaine", 1, true), h and h.header)
  INFO.maxLevel = 13
  ns._ShopOpen("arms"); RunTimers()
  check("rang au-dessus de la saison", clean((listFind("header", "Rang 14") or {}).header):find("pas accessible cette saison", 1, true))
  INFO.maxLevel, INFO.currentWeekProgressiveMaxLevel = 14, 0
  ns._ShopOpen("arms"); RunTimers()
  check("plafond de la semaine inconnu : rien de plus", not clean((listFind("header", "Rang 14") or {}).header):find("accessible", 1, true))
  for id in pairs(w) do if n > 1 then w[id] = nil; n = n - 1 end end
  ns._ShopOpen("goal"); RunTimers()
  check("sous le plafond : aucune ligne", listFind("title", "Plafond d'honneur") == nil)
  wipe(w); for k in pairs(keep) do w[k] = true end
end

-- 7. Appel aux armes : annoncé par le jeu ou déduit
do
  local keepP, keepC = C_PvP, C_Calendar
  C_PvP, C_Calendar = nil, nil
  local c = ns:CallToArms()
  check("sans réponse du jeu : déduit de la ronde", c.sure == false and c.name ~= nil)
  C_PvP = { GetBattlegroundInfo = function(i) return i == 1 and { battlegroundID = 2, name = "Goulet des Chanteguerres", isHoliday = true } or nil end }
  local d = ns:CallToArms()
  check("liste du jeu : annoncé", d.sure == true and d.map == 489)
  ns._PvpHome(); RunTimers()
  local band = ns._Calls[ns._Pvp.view()]
  local lines, add = {}, GameTooltip.AddLine
  GameTooltip.AddLine = function(_, t) lines[#lines + 1] = clean(t) end
  local function hover() lines = {}; for _, fn in ipairs(band._hooks.OnEnter or {}) do fn(band) end return table.concat(lines, "|") end
  local a = hover()
  C_PvP = nil
  ns._PvpHome(); RunTimers()
  local b2 = hover()
  GameTooltip.AddLine = add
  check("survol : une seule ligne, « suivants » quand le jeu l'annonce", a:find("Les suivants", 1, true) == 1 and #lines == 1, a)
  check("survol : « pas encore confirmé par le jeu » sinon", b2:find("pas encore confirmé par le jeu", 1, true) ~= nil, b2)
  C_PvP, C_Calendar = keepP, keepC
end
print(fails == 0 and "AUDIT JCJ ET BIS : TOUT OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
