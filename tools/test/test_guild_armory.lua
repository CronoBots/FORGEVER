-- Guilde façon armurerie : vue d'ensemble (toute la liste du jeu), filtres et tri des membres, fiche d'un membre
-- (équipement et enchantements, JcJ, harmonisations) partagée dans les fiches de guilde (champs 17 et 18)
dofile("tools/test/test_drakotan.lua")
function GetPVPLifetimeStats() return 3074, 12, 8 end
-- Rang de Forever : faction des points de rang n° 2800 (comme le panneau JcJ du jeu)
C_MajorFactions = { GetMajorFactionProgressionInfo = function(id) if id == 2800 then return { renownLevel = 8, renownReputationEarned = 0, renownLevelThreshold = 1950 } end end }
function GetPVPRankInfo(r) return "Légionnaire", r - 4 end
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function shown()
  local t = {}
  for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not (WFOHubFrame.gtab == "members" and not WFOHubFrame.gMember and r.isHead) then t[#t + 1] = r end end
  return t
end
FireEvent("PLAYER_LOGIN"); RunTimers()

-- Ma fiche : équipement (objet.enchantement par emplacement) et JcJ
local rec = ns:UpdateMyRecord()
local gear = ns.ParseGear(rec.gear)
check("équipement : arme (16) avec son enchantement 2646", gear[16] and gear[16].id == 279910 and gear[16].ench == 2646)
check("équipement : main gauche (17) vide", gear[17] == nil)
check("PvP : « 3074.8 »", rec.pvp == "3074.8")

-- Publication, puis lecture par un autre membre (Thrallia)
SENT = {}
ns:GuildBroadcastMe(0); RunTimers()
local out, maxLen = {}, 0
for _, m in ipairs(SENT) do out[#out + 1] = m[2]; maxLen = math.max(maxLen, #m[2]) end
check("messages de 255 octets au plus (" .. maxLen .. ")", maxLen <= 255)
local realName = UnitName
UnitName = function(u) if u == "player" then return "Thrallia" end return realName(u) end
-- (mêmes sauvegardes pour les deux joueurs simulés : Thrallia ne doit voir que ce qu'elle a reçu)
ns.db.guild, ns.db.gchars = nil, {}
for _, m in ipairs(out) do ns:OnGuildMessage("WFOG", m, "GUILD", "Drakotan-Hurlesang") end
RunTimers()
local m = ns:GuildDB().members["Drakotan-Hurlesang"]
check("fiche reçue : équipement et PvP identiques", m and m.gear == rec.gear and m.pvp == "3074.8")

-- Vue d'ensemble : les 4 membres de la liste du jeu (2 au niveau 60), avec ou sans l'addon
ns:ShowHub("guild")
check("onglet par défaut : vue d'ensemble", WFOHubFrame.gtab == "overview")
print("   " .. clean(WFOHubFrame.pageSub._text))
check("cases : 4 membres, 1 avec l'addon", WFOHubFrame.cards[1].value._text == "4" and WFOHubFrame.cards[4].value._text == "1")
local classes, heads = 0, {}
for _, r in ipairs(shown()) do
  if r.isHead then heads[#heads + 1] = clean(r.data.header or r.head._text) end
  if r.data.key and r.data.key:match("^ov:class:") then classes = classes + 1 end
end
check("sections (" .. table.concat(heads, " / ") .. ")", #heads == 3 and heads[1]:find("Personnages") and ns._BoardFrame and ns._BoardFrame:IsShown() and ns._ContactsFrame and ns._ContactsFrame:IsShown()) -- (« Membres en ligne » : la colonne de droite, Contacts.lua)
check("composition niveau max par défaut : 2 classes", classes == 2)
WFOHubFrame.gAllLevels = true; ns:ShowHub("guild")
classes = 0
for _, r in ipairs(shown()) do if r.data.key and r.data.key:match("^ov:class:") then classes = classes + 1 end end
check("tous niveaux : 4 classes", classes == 4)
-- Clic sur « Prêtre » : membres filtrés
for _, r in ipairs(shown()) do if r.data.key == "ov:class:PRIEST" then r._scripts.OnClick(r, "LeftButton") end end
local rows = shown()
check("filtre Prêtre : onglet Membres, 1 personnage (Thrallia)", WFOHubFrame.gtab == "members" and #rows == 1 and clean(rows[1].name._text) == "Thrallia")
WFOHubFrame.gFilter = false
WFOHubFrame.gSort = "name"; ns:ShowHub("guild")
rows = shown()
check("tri par nom : Drakotan en premier", clean(rows[1].name._text) == "Drakotan")
WFOHubFrame.gSort = "rank"; ns:ShowHub("guild")
check("tri par rang : l'officier (rang 1) en premier", clean(shown()[1].name._text) == "Drakotan")

-- Fiche de Drakotan
for _, r in ipairs(shown()) do if clean(r.name._text) == "Drakotan" then r._scripts.OnClick(r, "LeftButton") break end end
check("fiche ouverte", WFOHubFrame.gMember == "Drakotan-Hurlesang")
local items, sheetHeads, weapon, hk, rank = 0, {}, nil, nil, nil
for _, r in ipairs(shown()) do
  if r.isHead then sheetHeads[#sheetHeads + 1] = clean(r.data.header or r.head._text) end
  if r.data.hyper then items = items + 1; if r.data.id == 279910 then weapon = r end end
  if clean(r.name._text) == "Victoires honorables" then hk = clean(r.right._text) end
  if clean(r.name._text) == "Rang" then rank = clean(r.right._text) .. " / " .. clean(r.right2._text) end
end
print("   sections : " .. table.concat(sheetHeads, " / "))
check("16 objets portés affichés", items == 16)
print("   arme : " .. clean(weapon and weapon.sub._text))
check("arme : emplacement et enchantement", weapon and clean(weapon.sub._text):find("Main droite", 1, true) and not clean(weapon.sub._text):find("sans enchantement", 1, true)
  and weapon.data.hyper == "item:279910:2646")
check("PvP : 3 074 victoires, Légionnaire rang 8 (majuscule en début de ligne)", hk == "3 074" and rank == "Légionnaire / Rang 8")
check("sections Équipement, Métiers, PvP, Harmonisations", table.concat(sheetHeads, ","):find("Équipement,Métiers,PvP,Harmonisations", 1, true) ~= nil)
-- Membre sans l'addon : fiche réduite
WFOHubFrame.gMember = "Sansaddon-Hurlesang"; ns:ShowHub("guild")
check("fiche sans l'addon : réduite", #shown() == 3 and clean(shown()[3].name._text) == "N'a pas encore l'addon")

-- Fiches malformées : équipement et JcJ ignorés ; fiche à 16 champs (étapes, sans équipement) : lue
local bad = "1~P~Drakotan-Hurlesang^HUNTER^Orc^60^x^D^60.0^70^^000000000^" .. string.rep("0", 21) .. "^^" .. (os.time() + 5) .. "^3.5.0^^0,0,0,0,0,0,0,0,0^abc,<x>^99999999999999999.1"
ns:OnGuildMessage("WFOG", bad, "GUILD", "Drakotan-Hurlesang")
m = ns:GuildDB().members["Drakotan-Hurlesang"]
check("équipement et PvP malformés ignorés", m.gear == nil and m.pvp == nil and m.level == 60)
local v16 = "1~P~Drakotan-Hurlesang^HUNTER^Orc^60^x^D^60.0^70^^000000000^" .. string.rep("0", 21) .. "^^" .. (os.time() + 9) .. "^3.5.0^^0,0,0,0,0,1,9,0,0"
ns:OnGuildMessage("WFOG", v16, "GUILD", "Drakotan-Hurlesang")
m = ns:GuildDB().members["Drakotan-Hurlesang"]
check("fiche à 16 champs (sans équipement) : lue", m.attStep and m.attStep.ony == 9 and m.gear == nil)
WFOHubFrame.gMember = "Drakotan-Hurlesang"; ns:ShowHub("guild")
local notShared = false
for _, r in ipairs(shown()) do if clean(r.name._text) == "Pas encore partagé" then notShared = true end end
check("fiche sans équipement : « pas encore partagé »", notShared)
UnitName = realName
print(fails == 0 and "GUILDE ARMURERIE OK" or ("ÉCHEC : " .. fails .. " contrôle(s)"))
