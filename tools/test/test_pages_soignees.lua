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
for _, k in ipairs({ "home", "gear", "transmog", "talents", "pets", "instances", "g:speed", "pvp", "pvpshop", "g:pvp", "craftsum", "best3", "books", "g:overview", "settings", "settings:1" }) do if not seen[k] then miss[#miss + 1] = k end end
check("chaque page, une seule fois", #miss == 0 and not twice and shots == #ns.db.pageShots and shots > 40, shots .. " " .. table.concat(miss, " ") .. " " .. tostring(twice))
check("de retour à l'accueil", WFOHubFrame.page == "home", WFOHubFrame.page)
local before = shots
ns.PageShots(); FireEvent("PLAYER_REGEN_DISABLED"); for _ = 1, 5 do RunTimers() end
check("combat : arrêt, plus aucune capture", shots == before, shots - before)
stuck = true; ns.PageShots(); for _ = 1, 30 do RunTimers() end
check("le jeu ne répond pas : la visite continue", shots - before > 40, shots - before)
print(fails == 0 and "OK" or "")
if fails > 0 then error(fails .. " échec(s)") end
