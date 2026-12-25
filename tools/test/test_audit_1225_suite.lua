-- Corrections du 25/12/2026, deuxième série (décisions et points laissés de côté par l'audit)
local fails = 0
local function check(n, ok, i) print((ok and "OK     " or "ÉCHEC  ") .. n .. ((not ok and i ~= nil) and " · " .. tostring(i) or "")); if not ok then fails = fails + 1 end end
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
table.insert(GUILD_ROSTER, { "Absent-Hurlesang", "Membre", 3, 60, "", "", "Note", "", false, 0, "MAGE" })
table.insert(GUILD_ROSTER, { "Orizine-Hurlesang", "Membre", 3, 60, "", "", "Note", "", true, 0, "MAGE" })
local CLOCK = 1000
function GetTime() return CLOCK end
local PROFS = { 165 }
function GetProfessions() return PROFS[1] and 1 or nil, PROFS[2] and 2 or nil end
function GetProfessionInfo(i) return "Métier", "", 300, 300, 0, 0, PROFS[i] end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

-- Lunettes d'ingénieur : seulement pour un ingénieur
local goggles = ns.DBItem(10502) or ns.DBItem(10500)
check("table des métiers exigés chargée", ns.WEAR_SKILL and ns.WEAR_SKILL[10502][1] == 202)
check("lunettes d'ingénieur : refusées sans le métier", not ns.WearSkillOk(10502))
PROFS = { 165, 202 }; FireEvent("SKILL_LINES_CHANGED")
check("métier appris : acceptées, sans recharger", ns.WearSkillOk(10502))
check("objet sans métier exigé : jamais refusé", ns.WearSkillOk(11925))
local n = 0
for id in pairs(ns.WEAR_SKILL) do local d = ns.DBItem(id); if d and ns:CanWear(d) then n = n + 1 end end
PROFS = { 165 }; FireEvent("SKILL_LINES_CHANGED")
local m, idx = 0, ns.RankIndex and ns:RankIndex()
for id in pairs(ns.WEAR_SKILL) do local d = ns.DBItem(id); if d and ns:CanWear(d) then m = m + 1 end end
check("filtre des listes : des objets portables pour l'ingénieur, aucun sans lui", n > 0 and m == 0, n .. " " .. m)
local real = GetProfessions; GetProfessions = nil; FireEvent("SKILL_LINES_CHANGED")
check("métiers illisibles : rien n'est refusé", ns.WearSkillOk(10502))
GetProfessions = real; FireEvent("SKILL_LINES_CHANGED")

-- Fiche retirée par son joueur : le retrait rapporté arrête la transmission sans rien effacer
local d = ns:GuildDB()
local function from(who, kind, p) ns:OnGuildMessage("WFOG", "1~" .. kind .. "~" .. p, "GUILD", who) end
local t0 = time()
d.members["Absent-Hurlesang"] = { class = "MAGE", t = t0 - 5000 }
from("Orizine-Hurlesang", "D", "Absent-Hurlesang=" .. (t0 - 1000) .. ",Orizine-Hurlesang=" .. t0 .. ",Inconnu-Hurlesang=" .. t0)
check("retrait rapporté : noté pour l'absent, la fiche reste chez toi", d.hushed and d.hushed["Absent-Hurlesang"] == t0 - 1000 and d.members["Absent-Hurlesang"] ~= nil)
check("membre en ligne ou hors guilde : ignoré", d.hushed["Orizine-Hurlesang"] == nil and d.hushed["Inconnu-Hurlesang"] == nil)
from("Orizine-Hurlesang", "D", "Absent-Hurlesang=" .. (t0 + 99999))
check("heure dans le futur : refusée", d.hushed["Absent-Hurlesang"] == t0 - 1000)
from("Orizine-Hurlesang", "D", "n'importe quoi^^=,,=12")
check("message abîmé : sans effet", d.hushed["Absent-Hurlesang"] == t0 - 1000)

-- Banque de guilde : onglet que l'expéditeur ne voit pas, onglet qu'il ne partage pas
local b = ns:GBank()
b.contents["Banque de guilde"] = nil
local t1 = t0 - 3000
from("Orizine-Hurlesang", "K", t1 .. "^500^2589:20,13444:5")
from("Orizine-Hurlesang", "G", "1^2^" .. t1 .. "^Tissus^1^1.2589.20"); from("Orizine-Hurlesang", "G", "2^2^" .. t1 .. "^Officiers^1^1.13444.5")
local t2 = t0 - 2000
from("Orizine-Hurlesang", "K", t2 .. "^500^2589:30")
from("Orizine-Hurlesang", "G", "1^2^" .. t2 .. "^Tissus^1^1.2589.30"); from("Orizine-Hurlesang", "G", "2^2^" .. t2 .. "^Officiers^1^x")
from("Orizine-Hurlesang", "G", "2^2^" .. t2 .. "^Officiers^1^x")
local c = b.contents["Banque de guilde"]
check("onglet que l'expéditeur ne voit pas : contenu connu gardé, compté une seule fois", c.layout[2].kept and c.layout[2].slots[1] == "13444:5" and c.items[13444] == 5 and c.items[2589] == 30, c.items[13444])
local t3 = t0 - 1000
from("Orizine-Hurlesang", "K", t3 .. "^500^2589:30")
from("Orizine-Hurlesang", "G", "1^2^" .. t3 .. "^Tissus^1^1.2589.30"); from("Orizine-Hurlesang", "G", "2^2^" .. t3 .. "^Officiers^1^-")
c = b.contents["Banque de guilde"]
check("onglet que l'expéditeur ne partage pas : oublié", c.layout[2].hidden and not next(c.layout[2].slots) and c.items[13444] == nil)
-- Envoi : l'onglet décoché n'apparaît ni dans le total ni dans le rangement
b.contents["Banque de guilde"] = { items = { [2589] = 20, [13444] = 5, [14047] = 3 }, money = 5, t = t0 - 10,
  layout = { { name = "Tissus", slots = { [1] = "2589:20" } }, { name = "Officiers", slots = { [1] = "13444:5" } }, { name = "Gardé", kept = true, slots = { [1] = "14047:3" } } } }
b.noShare = { [2] = true }
local out, oSend = {}, ns._guildSend
ns._guildSend = function(k, p) out[#out + 1] = k .. "~" .. p end
ns:GuildBankResend()
ns._guildSend = oSend
local all = table.concat(out, "\n")
check("envoi : total sans l'onglet décoché ni celui qu'on ne voit pas", out[1] and out[1]:find("2589:20", 1, true) and not all:find("13444", 1, true) and not all:find("14047", 1, true), all)
check("envoi : « - » pour l'onglet décoché, « x » pour celui qu'on ne voit pas", out[3] and out[3]:match("%^%-$") and out[4] and out[4]:match("%^x$"), all)
b.noShare = nil
ns:ShowGuildTabChoice()
check("fenêtre du choix des onglets : trois lignes", FORGEVERGuildTabs and FORGEVERGuildTabs:IsShown() and FORGEVERGuildTabs.rows[3]:IsShown())
ns:ShowGuildTabChoice()

-- Deuxième choix des guides : un objet écarté laisse sa place au suivant
if ns.HeadRank or ns.IsHead or ns.RankIndex then
  local rank = ns:RankIndex()
  check("index des rangs : lisible", rank ~= nil)
  rank.heads, rank.headHands = { faux = true }, { faux = true }
  ns:SetBlocked(11925, true)
  check("objet écarté : choix des guides à refaire", not (rank.heads and rank.heads.faux) and not (rank.headHands and rank.headHands.faux))
  ns:SetBlocked(11925, false)
end

-- … sans changer l'avancement partagé avec la guilde
do
  local function sum(all)
    local t = {}
    for _, r in ipairs(ns:BestInGame(1, nil, all)) do local x = r.list[1]; t[#t + 1] = x and (x.d.id .. ":" .. string.format("%.3f", x.gain)) or "-" end
    return table.concat(t, " ")
  end
  local before, share, ids = sum(true), ns:Progress(nil, true).pct, {}
  for _, r in ipairs(ns:BestInGame(1)) do if r.list[1] then ids[#ids + 1] = r.list[1].d.id end end
  for _, id in ipairs(ids) do ns:SetBlocked(id, true) end
  check("objets écartés : avancement partagé inchangé", sum(true) == before and ns:Progress(nil, true).pct == share)
  -- (les deux mesures à la suite, dans un sens puis dans l'autre : l'une ne doit pas resservir les scores de l'autre)
  ns:InvalidateCaches("equip"); local mine = sum(false); sum(true)
  local after = sum(false)
  ns:InvalidateCaches("equip"); sum(true)
  check("tes conseils ne reprennent pas les scores de la mesure commune", sum(false) == mine and after == mine)
  ns:InvalidateCaches("equip"); sum(false)
  check("ni l'inverse", sum(true) == before)
  local again = false
  for _, r in ipairs(ns:BestInGame(1)) do for _, id in ipairs(ids) do if r.list[1] and r.list[1].d.id == id then again = true end end end
  check("objets écartés : plus jamais conseillés", #ids > 5 and not again)
  for _, id in ipairs(ids) do ns:SetBlocked(id, false) end
end

-- Infobulle : mêmes lignes rejouées, puis oubliées
local fn, calls, tip = ns.TOOLTIP_EXTRA[#ns.TOOLTIP_EXTRA], 0, {}
local lines = {}
function tip:AddLine(...) lines[#lines + 1] = "1:" .. table.concat({ tostring((...)) }) end
function tip:AddDoubleLine(a, z) lines[#lines + 1] = "2:" .. tostring(a) .. "|" .. tostring(z) end
local same
for _, f in ipairs(ns.TOOLTIP_EXTRA) do
  lines = {}; f(tip, 14047, nil, function() lines[#lines + 1] = "titre" end, false); local a = table.concat(lines, "\n")
  lines = {}; f(tip, 14047, nil, function() lines[#lines + 1] = "titre" end, false); local z = table.concat(lines, "\n")
  if a ~= "" then same = (same ~= false) and a == z end
end
check("infobulle refaite tout de suite : exactement les mêmes lignes", same ~= false, same)

-- Points de pêche et coffres : un seul point par endroit
local loaded = pcall(function() LoadAddon("FORGEVER_Rares") end)
if ns.FishPools then
  local seen, double, many = {}, 0, 0
  for map in pairs(ns.FISH_POOLS or {}) do
    seen = {}
    for _, p in ipairs(ns.FishPools(map)) do
      local k = p.x .. "," .. p.y
      if seen[k] then double = double + 1 end
      seen[k] = true
      if #p.kinds > 1 then many = many + 1 end
    end
  end
  check("bancs : plus deux points l'un sur l'autre, et les sortes réunies sont dites", double == 0 and many > 0, double .. " " .. many)
end

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
print("SUITE DU 25/12 OK")
