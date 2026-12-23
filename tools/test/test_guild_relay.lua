-- Fiches des membres hors ligne transmises à celui qui arrive : un joueur qui vient d'installer l'addon voit les
-- mêmes métiers (et fiches) que les autres, sans attendre d'être connecté en même temps que chaque membre.
-- Un seul membre transmet ; seulement les fiches changées depuis la dernière synchronisation de l'arrivant ;
-- la fiche envoyée par le membre lui-même l'emporte toujours sur une copie transmise.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
table.insert(GUILD_ROSTER, { "Garrosh-Hurlesang", "Officier", 1, 60, "", "", "", "", true, 0, "WARRIOR" })
table.insert(GUILD_ROSTER, { "Orizine-Hurlesang", "Membre", 3, 60, "", "", "", "", false, 0, "MAGE" })
-- Beaucoup de membres hors ligne (envoi limité à 60 fiches par arrivée)
for i = 1, 70 do table.insert(GUILD_ROSTER, { "Membre" .. i .. "-Hurlesang", "Membre", 3, 60, "", "", "", "", false, 0, "ROGUE" }) end
function GetTime() return NOW end
ns = LoadAddon("FORGEVER")
local firstQ
do
  -- Demande envoyée à la connexion (avant de vider SENT)
  FireEvent("ADDON_LOADED", "FORGEVER"); ns:SetConfort("worldRank", false); --[[ (ses messages : test_classement_joueurs) ]] FireEvent("PLAYER_LOGIN"); RunTimers()
  for _, m in ipairs(SENT) do local p = m[2]:match("^%d+~Q~(.*)$"); if p then firstQ = p end end
end
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
-- File d'envoi vidée entièrement (le simulateur exécute 100 minuteries par appel)
local function drain() for _ = 1, 50 do if #TIMERS == 0 then return end RunTimers() end end
local function from(who, kind, payload) ns:OnGuildMessage("WFOG", "1~" .. kind .. "~" .. payload, "GUILD", who) end
-- Messages envoyés, recollés quand ils partent en plusieurs morceaux
local function sent()
  local out, parts = {}, {}
  for _, m in ipairs(SENT) do
    local kind, body = m[2]:match("^%d+~(%a)~(.*)$")
    if kind == "M" then
      local id, i, n, chunk = body:match("^(%d+)~(%d+)~(%d+)~(.*)$")
      i, n = tonumber(i), tonumber(n)
      parts[id] = parts[id] or {}
      parts[id][i] = chunk
      if i == n then
        local k, b = table.concat(parts[id], "", 1, n):match("^(%a)~(.*)$")
        out[#out + 1] = { k, b }; parts[id] = nil
      end
    elseif kind then out[#out + 1] = { kind, body } end
  end
  return out
end
local function count(kind) local n = 0; for _, m in ipairs(sent()) do if m[1] == kind then n = n + 1 end end return n end
local function find(kind, pat) for _, m in ipairs(sent()) do if m[1] == kind and m[2]:find(pat, 1, true) then return m[2] end end end
local function record(name, class, t, profs, sig)
  local f = { name, class, "Troll", "60", "", "D", "60.0", "0", "", "000000000", "", "", tostring(t), "3.9.3", profs or "" }
  for i = 16, 24 do f[i] = "" end
  f[25] = sig or ""
  return table.concat(f, "^")
end
local me = ns.GuildMe()
local d = ns:GuildDB()
local T = os.time()

check("demande à la connexion : « depuis » envoyé (3e champ, 0 = tout)", firstQ and firstQ:match("^2%^%d+%^0%^") ~= nil)

---------------------------------------------------------------------------
-- Côté membre connecté : transmettre les fiches des absents
---------------------------------------------------------------------------
-- Orizine (hors ligne maintenant) avait envoyé sa fiche : enchanteuse, avec ses recettes
from("Orizine-Hurlesang", "P", record("Orizine-Hurlesang", "MAGE", T - 3600, "Enchantement:250:300",
  "Enchantement=" .. ns.RecipeSig("i7418,i7420")))
from("Orizine-Hurlesang", "R", "Orizine-Hurlesang^Enchantement^i7418,i7420"); RunTimers()
check("fiche d'Orizine reçue d'elle-même", d.members["Orizine-Hurlesang"] and d.members["Orizine-Hurlesang"].recipes.Enchantement == "i7418,i7420")
-- Garrosh (en ligne) avait aussi une fiche : il l'envoie lui-même, pas à transmettre
from("Garrosh-Hurlesang", "P", record("Garrosh-Hurlesang", "WARRIOR", T - 60, "Forge:300:300")); RunTimers()

NOW = NOW + 60; SENT = {}
from("Thrallia-Hurlesang", "Q", "2^0^0"); RunTimers()
local ann = find("N", "Thrallia-Hurlesang^")
check("arrivant : transmission annoncée", ann ~= nil)
local v = find("V", "Orizine-Hurlesang^Orizine-Hurlesang^MAGE")
check("arrivant : fiche d'Orizine (hors ligne) transmise", v ~= nil)
check("fiche transmise : métiers et empreinte des recettes", v and v:find("Enchantement:250:300", 1, true) and v:find(ns.RecipeSig("i7418,i7420"), 1, true))
check("fiche transmise : version de l'addon du membre, pas la nôtre", v and v:find("^3.9.3^", 1, true) ~= nil)
check("membre en ligne : pas transmis (il envoie sa fiche lui-même)", find("V", "Garrosh-Hurlesang^Garrosh") == nil)
check("ses propres personnages : pas transmis par ce biais", find("V", "^" .. me .. "^") == nil and find("V", me .. "^HUNTER") == nil)
check("ancienne version (sans « depuis ») : rien de transmis", (function()
  NOW = NOW + 60; SENT = {}; from("Petithrall-Hurlesang", "Q", "2^0"); RunTimers(); return count("V") == 0 and count("N") == 0 end)())

-- Déjà à jour depuis après la fiche d'Orizine : annonce vide, aucune fiche
NOW = NOW + 60; SENT = {}
from("Thrallia-Hurlesang", "Q", "2^0^" .. (T + 7200)); RunTimers()
check("arrivant à jour : annonce « 0 », aucune fiche", find("N", "Thrallia-Hurlesang^0^0") ~= nil and count("V") == 0)

-- Un autre membre a déjà annoncé la transmission : on n'envoie rien
NOW = NOW + 60; SENT = {}
from("Thrallia-Hurlesang", "Q", "2^0^0")
from("Garrosh-Hurlesang", "N", "Thrallia-Hurlesang^1^0"); RunTimers()
check("déjà transmise par un autre membre : rien envoyé", count("V") == 0 and count("N") == 0)

-- Recettes demandées au membre qui a transmis : il les renvoie
NOW = NOW + 60; SENT = {}
from("Thrallia-Hurlesang", "W", me .. "^Orizine-Hurlesang=Enchantement"); RunTimers()
check("recettes d'un absent demandées : renvoyées", find("R", "Orizine-Hurlesang^Enchantement^i7418,i7420") ~= nil)

-- Beaucoup de fiches : 60 au plus, les plus anciennes d'abord, avec la date où reprendre
for i = 1, 70 do from("Membre" .. i .. "-Hurlesang", "P", record("Membre" .. i .. "-Hurlesang", "ROGUE", T - 100000 + i * 10)) end
drain()
NOW = NOW + 60; SENT = {}
from("Thrallia-Hurlesang", "Q", "2^0^0"); drain()
local n, upto = (find("N", "Thrallia-Hurlesang^") or ""):match("%^(%d+)%^(%d+)$")
check("70 absents : 60 fiches transmises", count("V") == 60 and tonumber(n) == 60)
check("envoi partiel : date où reprendre = la plus récente envoyée", tonumber(upto) == T - 100000 + 600)
check("les plus anciennes d'abord", find("V", "Membre1-Hurlesang^") ~= nil and find("V", "Membre61-Hurlesang^") == nil)
NOW = NOW + 60; SENT = {}
from("Thrallia-Hurlesang", "Q", "2^0^" .. upto); drain()
check("connexion suivante : la suite", find("V", "Membre61-Hurlesang^") ~= nil and find("V", "Membre60-Hurlesang^") == nil)

---------------------------------------------------------------------------
-- Côté arrivant : recevoir les fiches transmises
---------------------------------------------------------------------------
NOW = NOW + 60; SENT = {}
local SIG = ns.RecipeSig("i100,i200")
from("Garrosh-Hurlesang", "N", me .. "^3^0")
from("Garrosh-Hurlesang", "V", "Sansaddon-Hurlesang^" .. record("Sansaddon-Hurlesang", "MAGE", T - 500, "Enchantement:300:300", "Enchantement=" .. SIG))
RunTimers()
local s = d.members["Sansaddon-Hurlesang"]
check("fiche transmise reçue : membre hors ligne et ses métiers", s and s.profs[1] and s.profs[1].n == "Enchantement" and s.profs[1].r == 300)
check("fiche transmise : auteur et membre qui l'a transmise notés", s and s.by == "Sansaddon-Hurlesang" and s.relayed == "Garrosh-Hurlesang")
check("visible dans la guilde (page Métiers)", ns:GuildMembers()["Sansaddon-Hurlesang"] ~= nil)
check("recettes demandées au membre qui a transmis", find("W", "Garrosh-Hurlesang^Sansaddon-Hurlesang=Enchantement") ~= nil)
from("Garrosh-Hurlesang", "R", "Sansaddon-Hurlesang^Enchantement^i999")
check("liste qui ne correspond pas à l'empreinte : refusée", s.recipes.Enchantement == nil)
from("Garrosh-Hurlesang", "R", "Sansaddon-Hurlesang^Enchantement^i100,i200")
check("liste conforme à l'empreinte : gardée", s.recipes.Enchantement == "i100,i200")
from("Thrallia-Hurlesang", "R", "Sansaddon-Hurlesang^Enchantement^i1")
check("liste envoyée par un tiers : refusée", s.recipes.Enchantement == "i100,i200")

-- Membre en ligne, plus ancienne que notre copie, ou ses propres personnages : ignorés
from("Garrosh-Hurlesang", "V", "Thrallia-Hurlesang^" .. record("Thrallia-Hurlesang", "PRIEST", T, "Couture:300:300"))
check("membre en ligne : copie transmise ignorée", not (d.members["Thrallia-Hurlesang"] and d.members["Thrallia-Hurlesang"].relayed))
from("Garrosh-Hurlesang", "V", "Orizine-Hurlesang^" .. record("Orizine-Hurlesang", "MAGE", T - 7200, "Couture:1:75"))
check("copie plus ancienne que la nôtre : ignorée", d.members["Orizine-Hurlesang"].profs[1].n == "Enchantement" and not d.members["Orizine-Hurlesang"].relayed)
from("Garrosh-Hurlesang", "V", me .. "^" .. record(me, "HUNTER", T + 100, "Couture:1:75"))
RunTimers()
check("3 fiches annoncées, reçues : synchronisation notée", (d.relaySince or 0) > 0 and (d.relaySince or 0) <= os.time())

-- Copie transmise plus récente qu'une fiche reçue du membre : prise ; puis le membre lui-même l'emporte
from("Garrosh-Hurlesang", "V", "Orizine-Hurlesang^" .. record("Orizine-Hurlesang", "MAGE", T - 10, "Enchantement:300:300,Couture:75:75"))
check("copie transmise plus récente : prise", d.members["Orizine-Hurlesang"].relayed == "Garrosh-Hurlesang" and #d.members["Orizine-Hurlesang"].profs == 2)
check("recettes gardées", d.members["Orizine-Hurlesang"].recipes.Enchantement == "i7418,i7420")
from("Orizine-Hurlesang", "P", record("Orizine-Hurlesang", "MAGE", T - 20, "Enchantement:299:300"))
check("fiche du membre lui-même (même plus ancienne) : remplace la copie transmise",
  not d.members["Orizine-Hurlesang"].relayed and d.members["Orizine-Hurlesang"].profs[1].r == 299)

-- Envoi partiel annoncé : on reprendra à la date donnée
d.relaySince = 0
from("Garrosh-Hurlesang", "N", me .. "^0^" .. (T - 5000))
check("envoi partiel : reprise notée", d.relaySince == T - 5000)
-- Déconnexion après une synchronisation complète : la prochaine demande part de maintenant (marge d'une heure)
FireEvent("PLAYER_LOGOUT")
check("déconnexion : à jour jusqu'à maintenant", (d.relaySince or 0) >= os.time() - 3700)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("FICHES TRANSMISES OK") end
