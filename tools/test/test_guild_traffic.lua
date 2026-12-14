-- Canal de la guilde : une arrivée ne fait plus tout renvoyer par tout le monde.
-- Recettes : seulement aux arrivants d'avant 3.9.3, sinon sur demande (« W ») d'après les empreintes des fiches.
-- Sorties, tâches, banque : pas renvoyées si un autre membre vient de le faire.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
table.insert(GUILD_ROSTER, { "Garrosh-Hurlesang", "Officier", 1, 60, "", "", "", "", true, 0, "WARRIOR" })
function GetTime() return NOW end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
-- Messages envoyés, comptés par type (un envoi en plusieurs morceaux compte une fois)
local function kinds()
  local k, txt, parts = {}, {}, {}
  local function add(kind, body) k[kind] = (k[kind] or 0) + 1; txt[#txt + 1] = kind .. "~" .. body end
  for _, m in ipairs(SENT) do
    local kind, body = m[2]:match("^%d+~(%a)~(.*)$")
    if kind == "M" then
      -- Envoi en plusieurs morceaux : recollé
      local id, i, n, chunk = body:match("^(%d+)~(%d+)~(%d+)~(.*)$")
      i, n = tonumber(i), tonumber(n)
      parts[id] = parts[id] or {}
      parts[id][i] = chunk
      if i == n then
        local whole = table.concat(parts[id], "", 1, n)
        parts[id] = nil
        add(whole:match("^(%a)~(.*)$"))
      end
    elseif kind then add(kind, body) end
  end
  return k, table.concat(txt, "\n")
end
local function from(who, kind, payload) ns:OnGuildMessage("WFOG", "1~" .. kind .. "~" .. payload, "GUILD", who) end

-- Mes recettes
local myName, mine
for name, rec in pairs(ns:MyChars()) do if rec.guild then myName, mine = name, rec end end
check("personnage de la guilde trouvé", mine ~= nil)
mine.recipes = { ["Travail du cuir"] = "i15001,i15002,i15003" }
SENT = {}
ns:GuildBroadcastMe(0); RunTimers()
local k, txt = kinds()
check("fiche publiée avec l'empreinte des recettes (25e champ)",
  txt:find("Travail du cuir=" .. ns.RecipeSig("i15001,i15002,i15003"), 1, true) ~= nil)
check("recettes changées : envoyées", (k.R or 0) == 1)

-- Arrivant récent (« Q » avec « 2 ») : fiche renvoyée, recettes non
NOW = NOW + 40; SENT = {}
from("Thrallia-Hurlesang", "Q", "2"); RunTimers()
k = kinds()
check("arrivant récent : fiche renvoyée", (k.P or 0) >= 1)
check("arrivant récent : recettes pas renvoyées", (k.R or 0) == 0)

-- Arrivant d'une ancienne version (« Q » vide) : toutes les recettes, comme avant
NOW = NOW + 40; SENT = {}
from("Thrallia-Hurlesang", "Q", ""); RunTimers()
k = kinds()
check("ancienne version : recettes renvoyées", (k.R or 0) == 1)

-- Demande « W » adressée à moi : la liste part une fois, pas deux fois dans les 20 s
-- (RunTimers fait avancer l'horloge virtuelle : les deux demandes arrivent avant)
NOW = NOW + 40; SENT = {}
from("Thrallia-Hurlesang", "W", myName .. "^" .. myName .. "=Travail du cuir")
from("Petithrall-Hurlesang", "W", myName .. "^" .. myName .. "=Travail du cuir"); RunTimers()
k = kinds()
check("demande W : liste renvoyée une seule fois", (k.R or 0) == 1)
NOW = NOW + 25; SENT = {}
from("Thrallia-Hurlesang", "W", myName .. "^" .. myName .. "=Travail du cuir"); RunTimers()
check("nouvelle demande 25 s plus tard : renvoyée", (kinds().R or 0) == 1)
SENT = {}
from("Thrallia-Hurlesang", "W", "Garrosh-Hurlesang^" .. myName .. "=Travail du cuir"); RunTimers()
check("demande adressée à un autre : pas de réponse", (kinds().R or 0) == 0)

-- Côté arrivant : fiche avec une empreinte qu'on n'a pas → demande W ; à jour → rien
local function record(sig)
  local f = { "Thrallia-Hurlesang", "PRIEST", "Troll", "60", "Sacré", "H", "60.0", "0", "", "000000000", "", "",
    tostring(os.time()), "3.9.3", "Couture:300:300" }
  for i = 16, 24 do f[i] = "" end
  f[25] = "Couture=" .. sig
  return table.concat(f, "^")
end
NOW = NOW + 40; SENT = {}
from("Thrallia-Hurlesang", "P", record(ns.RecipeSig("i100,i200"))); RunTimers()
k, txt = kinds()
check("empreinte inconnue : liste demandée", txt:find("W~Thrallia-Hurlesang^Thrallia-Hurlesang=Couture", 1, true) ~= nil)
from("Thrallia-Hurlesang", "R", "Thrallia-Hurlesang^Couture^i100,i200"); RunTimers()
check("liste reçue", ns:GuildDB().members["Thrallia-Hurlesang"].recipes.Couture == "i100,i200")
SENT = {}
from("Thrallia-Hurlesang", "P", record(ns.RecipeSig("i100,i200"))); RunTimers()
check("empreinte déjà à jour : rien demandé", (kinds().W or 0) == 0)
check("empreinte non gardée dans la sauvegarde", ns:GuildDB().members["Thrallia-Hurlesang"].rsig == nil)
SENT = {}
from("Thrallia-Hurlesang", "P", record(ns.RecipeSig("i100,i200,i300")))
from("Thrallia-Hurlesang", "R", "Thrallia-Hurlesang^Couture^i100,i200,i300"); RunTimers()
check("liste arrivée juste après la fiche : rien demandé", (kinds().W or 0) == 0)
SENT = {}
from("Thrallia-Hurlesang", "P", record(ns.RecipeSig("i1,i2")))
from("Petithrall-Hurlesang", "W", "Thrallia-Hurlesang^Thrallia-Hurlesang=Couture"); RunTimers()
check("déjà demandée par un autre membre : pas redemandée", (kinds().W or 0) == 0)
SENT = {}
from("Thrallia-Hurlesang", "P", record("zz"))
RunTimers()
check("empreinte mal formée : ignorée", (kinds().W or 0) == 0)

-- Métier qui n'a plus de recettes chez le joueur (15/12/2026 : un chasseur montré enchanteur, liste lue par une ancienne
-- version dans la fenêtre d'un autre) : sa fiche, envoyée par lui, la fait sortir ; une liste vide aussi
local th = ns:GuildDB().members["Thrallia-Hurlesang"]
th.recipes = { Couture = "i1,i2", Enchantement = "i16207,i12810" }
from("Thrallia-Hurlesang", "P", record(ns.RecipeSig("i1,i2"))); RunTimers()
th = ns:GuildDB().members["Thrallia-Hurlesang"]
check("métier absent de ses empreintes : sa vieille liste sort de la fiche", th.recipes.Enchantement == nil and th.recipes.Couture == "i1,i2")
local function knows(item) for _, n in ipairs(ns:GuildRecipeIndex()["i" .. item] or {}) do if n == "Thrallia-Hurlesang" then return true end end return false end
check("… elle n'est plus comptée parmi ceux qui la font", not knows(12810) and knows(1))
from("Thrallia-Hurlesang", "R", "Thrallia-Hurlesang^Couture^"); RunTimers()
check("liste vide envoyée par le joueur : acceptée, plus comptée", ns:GuildDB().members["Thrallia-Hurlesang"].recipes.Couture == "" and not knows(1))
local f0 = { strsplit("^", record("x")) }
f0[25] = ""
th.recipes = { Couture = "i1" }
from("Thrallia-Hurlesang", "P", table.concat(f0, "^")); RunTimers()
check("plus aucune empreinte : plus aucune liste", next(ns:GuildDB().members["Thrallia-Hurlesang"].recipes) == nil)
local f1 = { strsplit("^", record("x")) }
for i = 25, #f1 do f1[i] = nil end
ns:GuildDB().members["Thrallia-Hurlesang"].recipes = { Couture = "i1" }
from("Thrallia-Hurlesang", "P", table.concat(f1, "^")); RunTimers()
check("ancienne version sans empreintes : rien retiré", ns:GuildDB().members["Thrallia-Hurlesang"].recipes.Couture == "i1")

-- Côté expéditeur : un métier déjà partagé, sans recettes aujourd'hui, part en liste vide (une fois)
mine.recipesT = { ["Travail du cuir"] = 1, ["Enchantement"] = 1 }
NOW = NOW + 40; SENT = {}
ns:GuildBroadcastMe(0); RunTimers()
k, txt = kinds()
check("métier sans recettes aujourd'hui : liste vide envoyée", txt:find("R~" .. myName .. "^Enchantement^", 1, true) ~= nil)
NOW = NOW + 40; SENT = {}
ns:GuildBroadcastMe(0); RunTimers()
k, txt = kinds()
check("… une seule fois", txt:find("Enchantement", 1, true) == nil)
mine.recipesT = nil

-- Sorties : pas renvoyées si un autre officier vient de le faire pour l'arrivant
ns:GuildCreateEvent("MC samedi 21h"); RunTimers()
local id, e = next(ns:GuildDB().events)
check("sortie créée", e ~= nil)
NOW = NOW + 40; SENT = {}
from("Thrallia-Hurlesang", "Q", "2"); RunTimers()
check("arrivant : sortie renvoyée", (kinds().E or 0) == 1)
NOW = NOW + 40; SENT = {}
from("Thrallia-Hurlesang", "Q", "2")
from("Garrosh-Hurlesang", "E", table.concat({ e.id, e.raid, e.date, e.by, e.note, e.t, 0 }, "^"))
RunTimers()
check("déjà renvoyée par un autre officier : pas renvoyée", (kinds().E or 0) == 0)
NOW = NOW + 40; SENT = {}
from("Thrallia-Hurlesang", "Q", "2")
from("Sansaddon-Hurlesang", "E", table.concat({ e.id, e.raid, e.date, e.by, e.note, e.t, 0 }, "^"))
RunTimers()
check("renvoi par un non-officier : ne compte pas", (kinds().E or 0) == 1)

-- Banque : même règle
ns.GuildHeard("K", "bank", 100)
check("banque entendue depuis l'arrivée, même version", ns.GuildHeardSince("K", "bank", 100, NOW - 1))
check("banque entendue, version plus ancienne que la nôtre", not ns.GuildHeardSince("K", "bank", 101, NOW - 1))
check("banque entendue avant l'arrivée", not ns.GuildHeardSince("K", "bank", 100, NOW + 1))

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") else print("TRAFIC OK") end
