-- Relecture des captures du 23/12/2026 : gain en % sans pièce comptée, compte des membres hors ligne, zones, « /wfo captures »
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- 1) Gain en % : de la pièce portée, sinon d'une pièce ordinaire (bijou à effet, emplacement vide)
do
  local score, eq, hit = ns.ScoreItem, ns.Equipped, ns.HitOf
  local e = { links = { [1] = "a", [2] = "b", [13] = "effet" }, sets = {}, setOf = {} }
  ns.Equipped = function() return e end; ns.HitOf = function() return 0 end
  ns.ScoreItem = function(_, l) return ({ a = 60, b = 20, effet = 0 })[l] end
  check("pièce comptée : en % d'elle", ns:GainPct(10, 20) == 50)
  check("bijou à effet : en % d'une pièce ordinaire", ns:GainPct(10, 0) == 25 and ns:GainPct(30, nil) == 75, ns:GainPct(10, 0))
  e = { links = {}, sets = {}, setOf = {} }
  check("rien de porté : 100", ns:GainPct(10, 0) == 100)
  ns.ScoreItem, ns.Equipped, ns.HitOf = score, eq, hit
end
-- 2) Guilde : hors ligne, une ligne par membre
do
  local R, G = ns.GuildRoster, ns.GuildPlayers
  local me = ns.GuildMe()
  local r = { [me] = { online = true }, ["Main-A"] = { online = false }, ["Alt-A"] = { online = false }, ["Joue-B"] = { online = true, zone = "Maleterres de l'est (Eastern Plaguelands)" },
    ["Repos-B"] = { online = false }, ["Mien-A"] = { online = false }, ["Seul-C"] = { online = false } }
  ns.GuildRoster = function() return r end
  ns.GuildPlayers = function() return { { main = "Main-A", chars = { "Alt-A" } }, { main = "Repos-B", chars = { "Joue-B" } }, { main = me, chars = { "Mien-A" } } } end
  local n = {}
  for _, x in ipairs(ns._ContactRows()) do if x.group then n[x.group] = x.n end end
  check("hors ligne : ni les rerolls, ni les autres personnages de ceux qui jouent", n.on == 1 and n.off == 2, tostring(n.on) .. " " .. tostring(n.off))
  check("zone sans son nom anglais", ns._ContactState(r["Joue-B"]) == "Maleterres de l'est", ns._ContactState(r["Joue-B"]))
  ns.GuildRoster, ns.GuildPlayers = R, G
end
-- 3) Quête que le jeu n'a pas encore nommée : pas de numéro
check("quête sans nom : pas de numéro", ns:SourceText(ns.DBItem(19491)) == "Quête", ns:SourceText(ns.DBItem(19491)))

-- 4) Une capture de chaque page
local shots, stuck = 0, false
Screenshot = function() shots = shots + 1; if not stuck then FireEvent("SCREENSHOT_SUCCEEDED") end end
SlashCmdList.WFO = SlashCmdList.WFO or function() end
ns.PageShots()
for _ = 1, 30 do RunTimers() end
local seen, twice = {}, false
for _, x in ipairs(ns.db.pageShots) do if seen[x[1]] then twice = x[1] end; seen[x[1]] = true end
local miss = {}
for _, k in ipairs({ "home", "gear", "transmog", "talents", "pets", "instances", "attune", "attune:left", "attune:chars", "attune:group", "g:speed", "pvp", "pvpshop", "g:pvp", "craftsum", "fullset", "books", "g:overview", "settings", "settings:1" }) do if not seen[k] then miss[#miss + 1] = k end end
check("chaque page, une seule fois", #miss == 0 and not twice and shots == #ns.db.pageShots and shots > 40, shots .. " " .. table.concat(miss, " ") .. " " .. tostring(twice))
check("de retour à l'accueil", WFOHubFrame.page == "home", WFOHubFrame.page)
local before = shots
ns.PageShots(); FireEvent("PLAYER_REGEN_DISABLED"); for _ = 1, 5 do RunTimers() end
check("combat : arrêt, plus aucune capture", shots == before, shots - before)
stuck = true; ns.PageShots(); for _ = 1, 30 do RunTimers() end
check("le jeu ne répond pas : la visite continue", shots - before > 40, shots - before)
-- 5) Deux pages identiques : une seule capture (27/12/2026)
do
  stuck = false
  local hubF = WFOHubFrame
  local function fs(text, shown) return { GetObjectType = function() return "FontString" end, IsShown = function() return shown ~= false end, GetText = function() return text end } end
  local function tex() return { GetObjectType = function() return "Texture" end, IsShown = function() return true end } end
  local function frame(shown, regions, kids)
    return { IsShown = function() return shown end, GetRegions = function() return table.unpack(regions or {}) end, GetChildren = function() return table.unpack(kids or {}) end }
  end
  check("simulateur : rien de lisible, pas de signature (la page est photographiée)", ns._ShotSign() == nil)
  local hidden = frame(false, { fs("caché") })
  local body = frame(true, { fs("Chasseur"), tex(), fs("pas montré", false), fs("") }, { hidden, frame(true, { fs("Tête"), fs("Cou"), fs("Épaules") }) })
  rawset(hubF, "GetRegions", function() return fs("Titre"), fs("Sous-titre") end)
  rawset(hubF, "GetChildren", function() return body end)
  local one = ns._ShotSign()
  check("signature : les textes montrés, dans l'ordre, sans le caché ni le vide", one == "Titre\nSous-titre\nChasseur\nTête\nCou\nÉpaules", one)
  check("même page : même signature", ns._ShotSign() == one)
  rawset(hubF, "GetRegions", function() return fs("Titre"), fs("Autre sous-titre") end)
  check("un seul texte change : autre signature", ns._ShotSign() ~= one and ns._ShotSign() ~= nil)
  rawset(hubF, "GetRegions", function() return fs("Titre") end)
  rawset(hubF, "GetChildren", function() return frame(true, { fs("a"), fs("b") }) end)
  check("presque rien d'écrit : pas de signature", ns._ShotSign() == nil)
  local keep = issecretvalue
  issecretvalue = function(v) return v == "Cou" end
  rawset(hubF, "GetRegions", function() return fs("Titre"), fs("Sous-titre") end)
  rawset(hubF, "GetChildren", function() return body end)
  check("texte protégé : pas de signature", ns._ShotSign() == nil)
  issecretvalue = keep
  local loop = frame(true, { fs("1"), fs("2"), fs("3"), fs("4"), fs("5") })
  loop.GetChildren = function() return loop, hubF end
  rawset(hubF, "GetChildren", function() return loop end)
  check("cadres qui se contiennent : la lecture s'arrête", ns._ShotSign() ~= nil)
  rawset(hubF, "GetRegions", nil); rawset(hubF, "GetChildren", nil)

  -- La visite : deux pages à la même signature, la seconde est sautée et notée
  local keepSign, all = ns._ShotSign, 0
  ns._ShotSign = function() return nil end
  local at = shots
  ns.PageShots(); for _ = 1, 30 do RunTimers() end
  all = shots - at
  check("aucune signature : tout est photographié, rien de sauté", all > 40 and #ns.db.pageShotsSame == 0, all)
  ns._ShotSign = function() local p = hubF.page; return (p == "talents" or p == "transmog") and "pareil" or ("page " .. tostring(#ns.db.pageShots)) end
  local said
  local keepPrint = ns.Print
  ns.Print = function(t) said = t end
  at = shots
  ns.PageShots(); for _ = 1, 30 do RunTimers() end
  ns.Print = keepPrint
  local got, sameN = shots - at, #ns.db.pageShotsSame
  check("pages identiques : une capture de moins par page sautée", sameN >= 1 and got + sameN == all and got == #ns.db.pageShots, got .. " + " .. sameN .. " / " .. all)
  check("la page sautée dit laquelle la montre déjà", ns.db.pageShotsSame[1] and ns.isStr(ns.db.pageShotsSame[1][2]) and ns.db.pageShotsSame[1][1] ~= ns.db.pageShotsSame[1][2])
  local skippedKey = {}
  for _, x in ipairs(ns.db.pageShotsSame) do skippedKey[x[1]] = true end
  local both = false
  for _, x in ipairs(ns.db.pageShots) do if skippedKey[x[1]] then both = true end end
  check("une page sautée n'est pas aussi photographiée", not both)
  check("le message final compte les pages sautées", ns.isStr(said) and said:find("identique", 1, true) ~= nil and said:find(got .. " captures", 1, true) ~= nil, said)
  ns._ShotSign = keepSign
  at = shots
  ns.PageShots(); for _ = 1, 30 do RunTimers() end
  check("nouvelle visite : le compte des pages sautées repart de zéro", #ns.db.pageShotsSame == 0 and shots - at == all)
end
print(fails == 0 and "OK" or "")
if fails > 0 then error(fails .. " échec(s)") end
