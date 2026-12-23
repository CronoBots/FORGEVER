-- Deuxième lecture des captures du 23/12/2026 : titres qui manquaient, ta vraie zone, gains, chiffres et mots des pages
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- 1) Titre et boutons trop larges : le choix le plus large passe en liste, l'autre reste en boutons
do
  ns:ShowHub("bags")
  local env = ns.HubEnv
  local HX, hub = env.HX, env.hub
  local picked
  local a = HX.segChoice(1, "Afficher", { { 1, "Un" }, { 2, "Deux" } }, 1, function(v) picked = v end)
  local b = HX.segChoice(2, "Rangement", { { 1, "Un" }, { 2, "Deux" } }, 2, function() end)
  a.segW, b.segW, a.tip = 700, 300, "aide"
  local fits = HX.titleFits
  HX.titleFits = function(l) local w = 0 for _, x in ipairs(l) do w = w + (rawget(x, "segW") or 100) end return w <= 500 end
  HX.shrinkChoices({ a, b }, 2)
  HX.titleFits = fits
  check("le plus large devient une liste", not rawget(a, "segW") and a.text:GetText() == "Afficher : Un" and a.segArgs[2] == "Afficher", a.text:GetText())
  check("l'autre garde ses boutons, l'aide reste", rawget(b, "segW") == 300 and a.tip == "aide")
end
-- 2) Ta zone : la vraie, pas celle de la liste de guilde
do
  local z = GetRealZoneText
  GetRealZoneText = function() return "Cratère d'Un'Goro" end
  local G, N, I = GetGuildRosterInfo, GetNumGuildMembers, IsInGuild
  IsInGuild = function() return true end
  GetNumGuildMembers = function() return 2 end
  local me = ns.GuildMe()
  GetGuildRosterInfo = function(i)
    if i == 1 then return me, "Membre", 3, 60, "Chasseur", "Orgrimmar", "", "", true, 0, "HUNTER" end
    return "Aube-X", "Membre", 3, 60, "Mage", "Orgrimmar", "", "", true, 0, "MAGE"
  end
  local T = GetTime; GetTime = function() return T() + 1000 end
  local r = ns:GuildRoster()
  check("ta zone", r[me] and r[me].zone == "Cratère d'Un'Goro", r[me] and r[me].zone)
  check("celle des autres : la liste du jeu", r["Aube-X"] and r["Aube-X"].zone == "Orgrimmar")
  GetTime, GetRealZoneText, GetGuildRosterInfo, GetNumGuildMembers, IsInGuild = T, z, G, N, I
end
-- 3) Gain d'un objet sans rien de compté à sa place : plus « +100 % »
do
  local C, P = ns.CompareToEquipped, ns.GainPct
  ns.CompareToEquipped = function() return 10, 0, "bijou" end
  ns.GainPct = function(_, g, o) return o == 0 and g == 10 and 25 or -1 end
  check("liste des donjons", select(2, ns:UpgradeGain("x")) == 25)
  ns.CompareToEquipped, ns.GainPct = C, P
end
-- 4) Petits mots
check("nom sans crochets ni lien", ns.PlainItemName("|cffa335ee|Hitem:1::|h[Sac douillet]|h|r") == "Sac douillet" and ns.PlainItemName("Sac") == "Sac")
check("ensemble : source connue par une pièce", ns._SetSourceKnown({ i = { 1, 19491 } }) and not ns._SetSourceKnown({ i = { 1 } }))
-- 5) Hauts faits : un de tes personnages gardé sous une ancienne écriture ne compte pas deux fois
if ns.AchievementRanking then
  local me = ns.GuildMe()
  ns.db.achSeen = { [(me:gsub("%-.*$", "")) .. "-Ancien"] = { p = 700, n = 80, class = "HUNTER" }, ["Croc-"] = { p = 10, n = 1, class = "WARRIOR" } }
  local n, croc = 0, false
  for _, x in ipairs(ns:AchievementRanking()) do if x.name:find("^" .. (me:gsub("%-.*$", ""))) then n = n + 1 end; croc = croc or x.name == "Croc-" end
  check("toi une seule fois, les autres restent", n == 1 and croc, n)
end
print(fails == 0 and "TOUT EST OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
