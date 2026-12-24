-- Classement d'avant raid (3.9.4), une ligne par spé :
-- * les 28 spés que traitent les guides (BisConsensus.lua) : dans chaque emplacement, l'objet que le plus des 5 sources
--   de confiance mettent en premier (à égalité : le plus cité, puis le mieux placé) est classé 1er, dans les deux
--   camps ; anneaux et bijoux : les deux premiers ; ex aequo parfaits départagés par les poids de stats ;
-- * variantes que les guides ne traitent pas (Fureur deux mains, Survie en mêlée…) : set simulé par WoWSims.
-- Le détail d'un objet dit pourquoi il est en tête (« 1er choix de 4 sources sur 5 », « cité par 3 sources sur 5 »…).
dofile("tools/test/wowmock.lua")
-- Date figée avant l'ouverture des raids : les listes des sources sont celles d'avant raid
local T0 = os.time({ year = 2026, month = 12, day = 8, hour = 12 })
time = function(t) return t and os.time(t) or T0 end
date = function(f, t) return os.date(f, t or T0) end
local HEADS = dofile("tools/test/bis_heads.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function load(cls, fac)
  PLAYER = { class = cls, level = 60, faction = fac, name = "Test" }
  local n = LoadAddon("FORGEVER")
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  return n
end
local PAIRED = { finger = true, trinket = true }

-- 1) Objets en tête d'après les sources : classés 1ers dans chaque camp où le personnage peut les obtenir ;
--    et dans chaque emplacement, autant de pièces en tête que d'objets des sources disponibles (2 pour les paires)
local byClass, classes = {}, {}
for _, row in ipairs(HEADS) do
  local c = row[1]:match("^(%u+)_")
  if not byClass[c] then byClass[c] = {}; classes[#classes + 1] = c end
  table.insert(byClass[c], row)
end
table.sort(classes)
local res, order, consensus, countBad, notFirst = {}, {}, nil, {}, {}
for _, cls in ipairs(classes) do
  for _, fac in ipairs({ "Horde", "Alliance" }) do
    local ns = load(cls, fac)
    consensus = ns.BIS_CONSENSUS
    local idx = ns:RankIndex()
    local listed = {}
    for _, l in pairs(idx.byLoc) do for _, d in ipairs(l) do listed[d.id] = true end end
    for _, row in ipairs(byClass[cls]) do
      local prof, g, id = row[1], row[2], row[3]
      if listed[id] then
        local ok, r = pcall(ns.SlotRank, ns, "wfo:" .. id, prof)
        local k = prof .. "#" .. g .. "#" .. id
        if res[k] == nil then order[#order + 1] = row; res[k] = true end
        res[k] = res[k] and ok and r == 1
      end
    end
    -- Choix fait dans le jeu, camp par camp
    for prof, groups in pairs(ns.BIS_CONSENSUS) do
      if prof:match("^(%u+)_") == cls then
        for g, list in pairs(groups) do
          local avail, heads = 0, 0
          -- (24/12/2026) une arme à une main peut être citée en main droite ET en main gauche : en main gauche, celle
          -- qui est aussi dans la liste de main droite n'est pas recomptée
          local also = {}
          if g == "oh" then for _, v in ipairs(groups.mh or {}) do also[v[1]] = true end end
          for _, v in ipairs(list) do
            if listed[v[1]] and not also[v[1]] then
              avail = avail + 1
              if ns:IsRankBis(v[1], prof) then
                heads = heads + 1
                local ok, r = pcall(ns.SlotRank, ns, "wfo:" .. v[1], prof)
                if not (ok and r == 1) then notFirst[#notFirst + 1] = fac .. ":" .. prof .. ":" .. g .. ":" .. v[1] end
              end
            end
          end
          if heads ~= math.min(avail, PAIRED[g] and 2 or 1) then countBad[#countBad + 1] = fac .. ":" .. prof .. ":" .. g end
        end
      end
    end
  end
end
local per, profs = {}, {}
for _, row in ipairs(order) do
  local prof = row[1]
  if not per[prof] then per[prof] = { n = 0, ok = 0, miss = {} }; profs[#profs + 1] = prof end
  local p = per[prof]
  p.n = p.n + 1
  if res[row[1] .. "#" .. row[2] .. "#" .. row[3]] then p.ok = p.ok + 1
  else p.miss[#p.miss + 1] = row[2] .. ":" .. row[3] .. " (" .. row[4] .. "/" .. row[5] .. ")" end
end
table.sort(profs)
for _, prof in ipairs(profs) do
  local p = per[prof]
  check(string.format("%-17s %2d / %2d objets des sources classés 1ers%s", prof, p.ok, p.n,
    #p.miss > 0 and ("  écarts : " .. table.concat(p.miss, " ")) or ""), p.n >= 12 and p.ok == p.n)
end
check("28 spés classées par les sources", #profs == 28)
-- (audit du 24/12/2026) main gauche des spés à deux armes : l'arme que les sources y mettent, pas un reste
do
  local oh = consensus.WARRIOR_FURY.oh
  check("Fureur, main gauche : Rafaleuse (871), premier choix de 4 sources sur 5", oh[1][1] == 871 and oh[1][2] == 4 and oh[1][3] == 5, oh[1][1] .. " " .. oh[1][2] .. "/" .. oh[1][3])
  local inMh = false
  for _, v in ipairs(consensus.WARRIOR_FURY.mh) do if v[1] == 871 then inMh = true end end
  check("… et plus rangée en main droite", not inMh)
  local feet = consensus.HUNTER_SV_WEAVE.feet
  check("Chasseur Survie, pieds : les bottes du set de donjon 2 (226881), 3 sources sur 5", feet[1][1] == 226881 and feet[1][2] == 3 and feet[1][3] == 5, feet[1][1])
  local hands = FORGEVER_NS and FORGEVER_NS.BIS_SET_HANDS
  check("mains des sets simulés connues", type(hands) == "table" and hands.WARRIOR_FURY and hands.WARRIOR_FURY[2] == 871)
end
check("dans le jeu, chaque pièce en tête est 1re (deux camps)" .. (#notFirst > 0 and (" : " .. table.concat(notFirst, " ")) or ""), #notFirst == 0)
check("dans le jeu, une pièce en tête par emplacement (deux pour les paires)" .. (#countBad > 0 and (" : " .. table.concat(countBad, " ")) or ""), #countBad == 0)

-- 2) Données : profils et emplacements connus, objets de la base, votes cohérents et bien rangés
local ns = load("PRIEST", "Horde")
local GROUPS = { head = 1, neck = 1, shoulder = 1, back = 1, chest = 1, wrist = 1, hands = 1, waist = 1, legs = 1, feet = 1,
  finger = 1, trinket = 1, ["2h"] = 1, mh = 1, oh = 1, ranged = 1 }
local bad, nprof = {}, 0
for prof, groups in pairs(ns.BIS_CONSENSUS) do
  nprof = nprof + 1
  if not (ns.PROFILES and ns.PROFILES[prof]) then bad[#bad + 1] = prof end
  for g, list in pairs(groups) do
    if not GROUPS[g] then bad[#bad + 1] = prof .. ":" .. g end
    local prev
    for i, v in ipairs(list) do
      local id, t, n, c, r = v[1], v[2], v[3], v[4], v[5]
      local okv = ns.ITEMS_DB[id] and t >= 0 and t <= c and c <= n and n >= 2 and n <= 5 and r >= 1 and r <= i
      if prev then
        okv = okv and (prev[2] > t or (prev[2] == t and prev[4] >= c)) and prev[5] <= r
      end
      if not okv then bad[#bad + 1] = prof .. ":" .. g .. ":" .. tostring(id) end
      prev = v
    end
  end
end
check("données : 28 profils, emplacements connus, objets de la base, votes rangés" .. (#bad > 0 and (" (" .. table.concat(bad, ", ") .. ")") or ""),
  nprof == 28 and #bad == 0)
check("données : date du relevé", type(ns.BIS_CONSENSUS_DATE) == "string" and ns.BIS_CONSENSUS_DATE:match("^%d%d%d%d%-%d%d%-%d%d$") ~= nil)
check("données : date de la dernière relecture des guides, jamais après celle du classement", type(ns.BIS_SOURCES_READ) == "string"
  and ns.BIS_SOURCES_READ:match("^%d%d%d%d%-%d%d%-%d%d$") ~= nil and ns.BIS_SOURCES_READ <= ns.BIS_CONSENSUS_DATE)

-- 3) Variantes que les guides ne traitent pas : set simulé par WoWSims
local variants = {}
for prof in pairs(ns.BIS_SETS) do if not ns.BIS_CONSENSUS[prof] then variants[#variants + 1] = prof end end
table.sort(variants)
local vOk = #variants >= 10
for _, prof in ipairs(variants) do
  local id = next(ns.BIS_SETS[prof])
  vOk = vOk and ns:IsSimBis(id, prof) and ns:IsRankBis(id, prof) and ns:BisReason(id, prof) == "simulation WoWSims"
end
check("variantes classées par la simulation WoWSims : " .. table.concat(variants, ", "), vOk)
check("Fureur deux mains, Survie en mêlée, Givrefeu : variantes WoWSims",
  ns.BIS_CONSENSUS.WARRIOR_FURY_2H == nil and ns.BIS_CONSENSUS.HUNTER_SV_MELEE == nil and ns.BIS_CONSENSUS.MAGE_FROSTFIRE == nil
  and ns.BIS_SETS.WARRIOR_FURY_2H ~= nil and ns.BIS_SETS.HUNTER_SV_MELEE ~= nil and ns.BIS_SETS.MAGE_FROSTFIRE ~= nil)

-- 4) Pourquoi en tête (prêtre)
local function headOf(prof, g, rank)
  for _, v in ipairs(ns.BIS_CONSENSUS[prof][g]) do if v[5] == rank then return v end end
end
local holy = ns.BIS_CONSENSUS.PRIEST_HOLY
-- Exemples pris parmi les objets que le prêtre peut porter et obtenir, comme le fait l'addon : un 1er choix sans
-- source connue (bâton 812, amulette 1443) n'est pas en tête. Emplacements parcourus dans un ordre fixe, car
-- l'ordre de pairs() change d'une exécution à l'autre.
local holyIds = {}
for _, l in pairs(ns:RankIndex().byLoc) do for _, d in ipairs(l) do holyIds[d.id] = true end end
local holyGroups = {}
for g in pairs(holy) do holyGroups[#holyGroups + 1] = g end
table.sort(holyGroups)
local clear, cited, other
for _, g in ipairs(holyGroups) do
  local list = {}
  for _, v in ipairs(holy[g]) do if holyIds[v[1]] then list[#list + 1] = v end end
  local k = PAIRED[g] and 2 or 1
  local v, nxt = list[1], list[k + 1]
  if k == 1 and nxt and v[2] >= 2 and v[2] > nxt[2] then clear = clear or v end
  if k == 1 and nxt and v[2] == nxt[2] and v[4] > nxt[4] then cited = cited or v end
  if nxt and not other and not ns:IsRankBis(nxt[1], "PRIEST_HOLY") then other = nxt end
end
check("raison : « 1er choix de N sources sur M »", clear and ns:BisReason(clear[1], "PRIEST_HOLY") == string.format("1er choix de %d sources sur %d", clear[2], clear[3]))
check("raison : « cité par N sources sur M » quand les 1ers choix sont à égalité",
  cited and ns:BisReason(cited[1], "PRIEST_HOLY") == string.format("cité par %d sources sur %d", cited[4], cited[3]))
check("raison : rien pour un objet qui n'est pas en tête", other and ns:BisReason(other[1], "PRIEST_HOLY") == nil)
local simHoly
for id in pairs(ns.BIS_SETS.PRIEST_HOLY or {}) do if not ns:IsRankBis(id, "PRIEST_HOLY") then simHoly = id; break end end
check("prêtre Sacré : le set WoWSims n'impose plus son classement", simHoly ~= nil and not ns:IsSimBis(simHoly, "PRIEST_HOLY")
  and ns:BisReason(simHoly, "PRIEST_HOLY") == nil)
-- Infobulle d'un prêtre Sacré : la raison suit le rang
ns:InvalidateCaches("profil")
ns._detected, ns._detectedByPoints = "PRIEST_HOLY", true
assert(ns:GetProfileKey() == "PRIEST_HOLY", "spé forcée")
local t = { out = {} }
function t:AddLine(l) self.out[#self.out + 1] = l end
function t:AddDoubleLine(x, y) self.out[#self.out + 1] = x .. "  ||  " .. y end
t.GetItem = function() return "x", "|cffa335ee|Hitem:" .. clear[1] .. "::::::::60:::::|h[x]|h|r" end
pcall(ns._OnTooltipItem, t)
local txt = table.concat(t.out, "\n")
check("infobulle : « Rang · … · 1er choix de " .. clear[2] .. " sources sur " .. clear[3] .. " »",
  txt:find("1er choix de " .. clear[2] .. " sources sur " .. clear[3], 1, true) ~= nil)

-- Ex aequo parfait en tête d'un emplacement simple : les poids de stats départagent. Les ex aequo changent avec les
-- relevés : on prend le premier des données (ordre fixe) dont les deux objets sont à la portée du personnage.
local ties, profs = {}, {}
for prof in pairs(ns.BIS_CONSENSUS) do profs[#profs + 1] = prof end
table.sort(profs)
for _, prof in ipairs(profs) do
  local gs = {}
  for g in pairs(ns.BIS_CONSENSUS[prof]) do gs[#gs + 1] = g end
  table.sort(gs)
  for _, g in ipairs(gs) do
    local l = ns.BIS_CONSENSUS[prof][g]
    if not PAIRED[g] and l[2] and l[1][5] == 1 and l[2][5] == 1 then ties[#ties + 1] = { prof, g, l[1], l[2] } end
  end
end
local tieLabel, tieOk = "aucun", false
for _, c in ipairs(ties) do
  local prof, g, a, b = c[1], c[2], c[3], c[4]
  for _, fac in ipairs({ "Horde", "Alliance" }) do
    if tieLabel == "aucun" then
      local tn = load(prof:match("^(%u+)_"), fac)
      local ids = {}
      for _, l in pairs(tn:RankIndex().byLoc) do for _, d in ipairs(l) do ids[d.id] = true end end
      if ids[a[1]] and ids[b[1]] then
        local sa = tn:ScoreItem("wfo:" .. a[1], { profileKey = prof, intrinsic = true })
        local sb = tn:ScoreItem("wfo:" .. b[1], { profileKey = prof, intrinsic = true })
        local win = (sa >= sb) and a or b
        tieLabel = prof .. ", " .. g .. ", " .. fac
        tieOk = tn:IsRankBis(win[1], prof) and not tn:IsRankBis((win == a and b or a)[1], prof)
          and tn:BisReason(win[1], prof) == "ex aequo entre les sources, départagé par les stats"
      end
    end
  end
end
check("ex aequo (" .. tieLabel .. ") : le meilleur pour les stats en tête, « ex aequo entre les sources, départagé par les stats »",
  tieOk)

-- 5) Chasseur Maîtrise des bêtes : la majorité des sources passe devant le set WoWSims
local hn = load("HUNTER", "Horde")
local neck = hn.BIS_CONSENSUS.HUNTER_BM.neck[1]
local simNeck
for id in pairs(hn.BIS_SETS.HUNTER_BM) do
  local d = hn.DBItem(id)
  if d and d.loc == "INVTYPE_NECK" then simNeck = id end
end
check(string.format("Maîtrise des bêtes, cou : Marque de Fordring en tête (%d sources sur %d), pas le pendentif WoWSims", neck[2], neck[3]),
  neck[1] == 15411 and hn:IsRankBis(15411, "HUNTER_BM") and simNeck and simNeck ~= 15411 and not hn:IsRankBis(simNeck, "HUNTER_BM")
  and hn:SlotRank("wfo:15411", "HUNTER_BM") == 1)

-- 6) Anglais
WFO_DB = { lang = "en" }
local en = load("PRIEST", "Horde")
check("anglais : « first choice of 4 sources out of 5 »", en.Tr("1er choix de 4 sources sur 5") == "first choice of 4 sources out of 5")
check("anglais : « first choice of one source out of 5 »", en.Tr("1er choix d'une source sur 5") == "first choice of one source out of 5")
check("anglais : « cited by 3 sources out of 5 »", en.Tr("cité par 3 sources sur 5") == "cited by 3 sources out of 5")
check("anglais : « tied between the sources, decided by stats »",
  en.Tr("ex aequo entre les sources, départagé par les stats") == "tied between the sources, decided by stats")
check("anglais : « Ranked first for your spec: WoWSims simulation »",
  en.Tr("En tête pour ta spé : simulation WoWSims") == "Ranked first for your spec: WoWSims simulation")
WFO_LOCALE = nil

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("CLASSEMENT DES SOURCES OK") end
