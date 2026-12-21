-- Guilde › Vue d'ensemble : on parle de membres (une personne : principal + rerolls), pas de personnages.
--  - « Membres », « Membres en ligne », « Membres au niveau 60 », « Membres avec l'addon » : un membre et ses rerolls
--    comptent une fois ;
--  - « Membres en ligne » : le personnage joué, avec « Reroll de … » ou « Sans l'addon » au survol ;
--  - plus aucun « joueur » dans les libellés de la guilde.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
-- Glaras joue son reroll Mox ; Ana est hors ligne ; Zed (sans l'addon) est en ligne ; Petithrall n'est relié à personne
table.insert(GUILD_ROSTER, { "Glaras-Hurlesang", "Raiders", 3, 60, "", "", "", "", false, 0, "PALADIN" })
table.insert(GUILD_ROSTER, { "Mox-Hurlesang", "Reroll", 4, 20, "", "Tisse-Brume", "", "", true, 0, "WARRIOR" })
table.insert(GUILD_ROSTER, { "Ana-Hurlesang", "Raiders", 3, 60, "", "", "", "", false, 0, "MAGE" })
table.insert(GUILD_ROSTER, { "Zed-Hurlesang", "Membre", 3, 60, "", "Orgrimmar", "", "", true, 0, "ROGUE" })
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local now = time()
local function P(name, class, lvl, main)
  return "1~P~" .. table.concat({ name, class, "Orc", lvl, "Spé", "D", "60.0", "80", main or "", "000000000",
    string.rep("0", 21), "", now, "3.9.4", "" }, "^")
end
ns:OnGuildMessage("WFOG", P("Glaras-Hurlesang", "PALADIN", 60, nil), "GUILD", "Glaras-Hurlesang")
ns:OnGuildMessage("WFOG", P("Mox-Hurlesang", "WARRIOR", 20, "Glaras-Hurlesang"), "GUILD", "Mox-Hurlesang")
ns:OnGuildMessage("WFOG", P("Ana-Hurlesang", "MAGE", 60, nil), "GUILD", "Ana-Hurlesang")
CLOCK = CLOCK + 30
ns:UpdateMyRecord()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

ns:ShowHub("guild")
local cards = WFOHubFrame.cards
local function card(i) return cards[i].value._text, cards[i].label._text end
-- 8 personnages dans la liste du jeu : Drakotan, Thrallia, Petithrall, Sansaddon, Glaras, Mox, Ana, Zed ;
-- Mox est le reroll de Glaras → 7 membres
local v1, l1 = card(1)
check("« Membres » : 7 (Glaras et son reroll Mox comptent une fois) — " .. v1 .. " " .. l1, v1 == "7" and l1 == "Membres")
-- En ligne : Drakotan, Thrallia, Glaras (sur Mox), Zed
local v2, l2 = card(2)
check("« Membres en ligne » : 4 (Glaras connecté sur son reroll compte pour lui) — " .. v2, v2 == "4" and l2 == "Membres en ligne")
-- Niveau 60 : Drakotan, Thrallia, Glaras, Ana, Zed (Sansaddon 58, Petithrall 42)
local v3, l3 = card(3)
check("« Membres au niveau 60 » : 5 — " .. v3, v3 == "5" and l3 == "Membres au niveau 60")
-- Avec l'addon : Drakotan (ma fiche), Glaras (+ Mox), Ana
local v4, l4 = card(4)
check("« Membres avec l'addon » : 3 — " .. v4 .. " " .. l4, v4 == "3" and l4 == "Membres avec l'addon")

-- Colonne de droite (Contacts.lua) : le personnage joué ; au survol, reroll et addon dits
WFOHubFrame.page = false; ns:ShowHub("g:overview"); RunTimers()
local function tip(who)
  for _, b in ipairs(ns._ContactsFrame.rows) do
    if b.x and b.x.name and ns.ShortName(b.x.name) == who then
      local out, add, tr = {}, GameTooltip.AddLine, ns.TrAdd
      GameTooltip.AddLine = function(_, l) out[#out + 1] = tostring(l) end; ns.TrAdd = function(_, l) out[#out + 1] = tostring(l) end
      b._scripts.OnEnter(b); GameTooltip.AddLine, ns.TrAdd = add, tr
      return clean(table.concat(out, " | "))
    end
  end
  return "absent"
end
check("Mox : « Reroll de Glaras »", tip("Mox"):find("Reroll de Glaras", 1, true) and not tip("Mox"):find("Sans l'addon", 1, true), tip("Mox"))
check("Zed : « Sans l'addon »", tip("Zed"):find("Sans l'addon", 1, true), tip("Zed"))

-- Plus de « joueur » dans les libellés visibles de la guilde (commentaires exclus)
local bad = {}
for line in io.lines("FORGEVER_Guilde/HubGuilde.lua") do
  local code = line:gsub("%-%-.*$", "")
  for s in code:gmatch('"([^"]*)"') do if s:lower():find("joueur", 1, true) then bad[#bad + 1] = s end end
end
check("aucun « joueur » dans les libellés de la guilde" .. (#bad > 0 and (" : " .. table.concat(bad, " | ")) or ""), #bad == 0)

if fails > 0 then os.exit(1) end
print("MEMBRES OK")
