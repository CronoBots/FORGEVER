-- Profils de réglages (12/12/2026) : texte avec thème, menu et places des fenêtres ; profils nommés choisis par
-- personnage ; réglages envoyés à un joueur (chuchotement d'addon), qui accepte ou refuse
dofile("tools/test/wowmock.lua")
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); ns:SetConfort("worldRank", false); --[[ (ses messages : test_classement_joueurs) ]] FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local RELOADED = 0
ReloadUI = function() RELOADED = RELOADED + 1 end
GetTime = function() return NOW end
local OUT = {}
C_ChatInfo.SendAddonMessage = function(prefix, msg, chan, target)
  assert(#msg <= 255, "message trop long " .. #msg)
  OUT[#OUT + 1] = { prefix = prefix, msg = msg, chan = chan, target = target }
end
local function said(s) for _, t in ipairs(SCREEN) do if t:find(s, 1, true) then return true end end return false end

-- 1. Tables écrites dans le texte, et relues telles quelles
local T = { 1.5, -3, "a;b=c,d:e{f}%g", true, { x = false, y = { "z" } }, [10] = "dix", ["clé spéciale"] = 0.125 }
local back = ns._SettingsDeser(ns._SettingsSer(T))
check("table écrite puis relue à l'identique", back and back[1] == 1.5 and back[2] == -3 and back[3] == "a;b=c,d:e{f}%g" and back[4] == true
  and back[5].x == false and back[5].y[1] == "z" and back[10] == "dix" and back["clé spéciale"] == 0.125, ns._SettingsSer(T))
check("texte abîmé : rien", ns._SettingsDeser("{s1:") == nil and ns._SettingsDeser("{n1:b1,}") == nil and ns._SettingsDeser("x") == nil)
check("pas de « ; » ni de « = » dans une table écrite", not ns._SettingsSer(T):find("[;=]"))

-- 2. Le texte des réglages porte aussi la disposition
ns.db.skin = "gold"; ns.db.accent = "class"
ns.db.hiddenPages = { pvp = true }
ns.db.navOrder = { perso = { "gear", "bags" } }
ns.db.hubPos = { "CENTER", "CENTER", 12.5, -40 }
ns.db.hubScale = 0.9
ns.db.confortPos = { fleche = { "TOP", "TOP", 0, -120 } }
ns:SetConfort("quickLoot", true)
local text = ns.SettingsText()
check("texte : thème, menu et places des fenêtres", text:find("l.skin=sgold", 1, true) and text:find("l.hiddenPages=t{", 1, true)
  and text:find("l.navOrder=", 1, true) and text:find("l.hubPos=", 1, true) and text:find("l.confortPos=", 1, true) and text:find("c.quickLoot=b1", 1, true), text)
local list = ns.ParseSettings(text)
check("texte relu : disposition comprise", list and list.layout and list.layout.skin == "gold" and list.layout.hubPos[3] == 12.5
  and list.layout.navOrder.perso[2] == "bags" and list.layout.confortPos.fleche[4] == -120)
-- Chez l'ami : sa disposition remplacée
ns.db.skin, ns.db.hiddenPages, ns.db.hubPos, ns.db.confortPos, ns.db.mmOrder = "polar", nil, nil, nil, { "x" }
ns:SetConfort("quickLoot", false)
ns.ApplySettings(list)
check("reprise : thème, pages cachées, place de la fenêtre", ns.db.skin == "gold" and ns.db.hiddenPages.pvp == true and ns.db.hubPos[4] == -40
  and ns.db.confortPos.fleche[1] == "TOP" and ns:Confort("quickLoot") == true)
check("reprise : ce que le texte ne dit pas revient au départ", ns.db.mmOrder == nil)
-- Un texte d'avant (sans disposition) laisse la tienne
ns.ApplySettings(ns.ParseSettings("FORGEVER2;c.quickLoot=b0"))
check("ancien texte : disposition gardée", ns.db.skin == "gold" and ns.db.hubPos ~= nil and ns:Confort("quickLoot") == false)
check("disposition douteuse ignorée", (function()
  local l = ns.ParseSettings("FORGEVER2;l.hubScale=n50;l.skin=t{};l.inconnu=sx;l.hubPos=t{n1:")
  return l and l.layout == nil
end)())

-- 3. Profils
check("au départ : profil par défaut", ns.CurrentProfile() == "default" and ns.ProfileNames()[1] == "default")
local row = ns.ConfortRow("profile")
check("Réglages › Général › Profils", row and row.kind == "choice" and ns:Confort("profile") == "default" and row.options[1][2] == "Par défaut")
ns:SetConfort("quickLoot", true); ns.db.skin = "gold"
check("nouveau profil : copie des réglages en place", ns.NewProfile("Tank") == "Tank" and ns.CurrentProfile() == "Tank"
  and ns:Confort("quickLoot") == true and ns.db.profileOf[ns.charKey] == "Tank")
check("nom déjà pris ou vide : refusé", ns.NewProfile("Tank") == nil and ns.NewProfile("  ") == nil and ns.NewProfile("Par défaut") == nil)
check("deux profils dans la liste", #ns.ProfileNames() == 2 and ns.ProfileNames()[2] == "Tank")
-- Réglages du profil Tank changés, puis retour au profil par défaut : demandé, puis rechargement
ns:SetConfort("quickLoot", false); ns.db.skin = "dark"; ns.db.hubPos = { "TOP", "TOP", 1, 2 }
LAST_ASK = nil
ns:SetConfort("profile", "default")
check("changer de profil : demandé avant", LAST_ASK and LAST_ASK.text:find("Par défaut", 1, true) and RELOADED == 0 and ns.CurrentProfile() == "Tank")
LAST_ASK.onAccept()
check("… puis l'interface se recharge", RELOADED == 1 and ns.CurrentProfile() == "default" and ns.db.profileOf[ns.charKey] == nil)
check("les réglages du profil par défaut reviennent", ns:Confort("quickLoot") == true and ns.db.skin == "gold" and ns.db.hubPos[1] == "CENTER")
check("ceux de Tank sont gardés", ns.db.profiles.Tank and ns.db.profiles.Tank.c.quickLoot == false and ns.db.profiles.Tank.l.skin == "dark")
-- Chaque personnage le sien : connexion d'un autre personnage qui a choisi Tank
local me = ns.charKey
ns.db.profileOf["Thrallia-Hurlesang"] = "Tank"
ns.charKey = "Thrallia-Hurlesang"
check("autre personnage : son profil prend la place", ns:ApplyCharProfile() == true and ns.CurrentProfile() == "Tank"
  and ns:Confort("quickLoot") == false and ns.db.skin == "dark" and ns.db.hubPos[1] == "TOP")
ns.charKey = me
check("retour au premier : le sien revient", ns:ApplyCharProfile() == true and ns.CurrentProfile() == "default"
  and ns:Confort("quickLoot") == true and ns.db.skin == "gold")
check("même profil : rien ne bouge", ns:ApplyCharProfile() == false)
check("le profil est mis en place au chargement", io.open("FORGEVER/Main.lua"):read("a"):find("ApplyCharProfile", 1, true) ~= nil)
-- Profil supprimé ailleurs : retour au profil par défaut
ns.db.profileOf["Sansprofil-Hurlesang"] = "Disparu"
ns.charKey = "Sansprofil-Hurlesang"
check("profil disparu : par défaut", ns:ApplyCharProfile() == false and ns.db.profileOf["Sansprofil-Hurlesang"] == nil)
ns.charKey = me
-- Renommer, supprimer
check("renommer Tank en Soins (le choix des personnages suit)", ns.RenameProfile("Tank", "Soins") == "Soins" and ns.db.profiles.Soins
  and ns.db.profiles.Tank == nil and ns.db.profileOf["Thrallia-Hurlesang"] == "Soins")
check("« Par défaut » garde son nom", ns.RenameProfile("default", "X") == nil)
check("on ne supprime ni « Par défaut » ni le profil en place", ns.DeleteProfile("default") == false and ns.DeleteProfile(ns.CurrentProfile()) == false)
check("supprimer Soins : ses personnages reviennent au profil par défaut", ns.DeleteProfile("Soins") == true and ns.db.profiles.Soins == nil
  and ns.db.profileOf["Thrallia-Hurlesang"] == nil)

-- 4. Envoyer ses réglages à un joueur
check("réception : option coupée au départ, dans les nouveautés", ns.ConfortRow("profileReceive").def == false and (function()
  for _, k in ipairs(ns.NEW_FEATURES) do if k == "profileReceive" then return true end end end)())
OUT = {}; SCREEN = {}
check("envoi : une proposition en chuchotement", ns.SendSettings("Thrallia Fleur") == true and #OUT == 1 and OUT[1].prefix == "WFOProfil"
  and OUT[1].chan == "WHISPER" and OUT[1].target == "Thrallia" and OUT[1].msg:match("^Q~%d+~%d+~Par défaut$") ~= nil, OUT[1] and OUT[1].msg)
local id = OUT[1].msg:match("^Q~(%d+)")
check("un seul envoi à la fois", ns.SendSettings("Autre") == false)
FireEvent("CHAT_MSG_ADDON", "WFOProfil", "A~" .. id, "WHISPER", "Intrus-Hurlesang"); RunTimers()
check("réponse d'un autre joueur : ignorée", #OUT == 1 or not OUT[2].msg:find("^D~"))
ns._ProfileReset(); OUT = {}; SCREEN = {}
ns.SendSettings("Thrallia"); id = OUT[1].msg:match("^Q~(%d+)")
FireEvent("CHAT_MSG_ADDON", "WFOProfil", "A~" .. id, "WHISPER", "Thrallia-Hurlesang"); RunTimers()
local parts, n = {}, 0
for _, o in ipairs(OUT) do
  local i, k, p = o.msg:match("^D~" .. id .. "~(%d+)~(%d+)~(.*)$")
  if i then parts[tonumber(i)] = p; n = tonumber(k) end
end
check("accepté : le texte part en morceaux, au même joueur", n > 0 and #parts == n and table.concat(parts) == ns.SettingsText() and OUT[2].target == "Thrallia", n)
check("… puis « envoyés »", said("Réglages envoyés à Thrallia"))
ns._ProfileReset(); OUT = {}; SCREEN = {}
ns.SendSettings("Thrallia"); id = OUT[1].msg:match("^Q~(%d+)")
FireEvent("CHAT_MSG_ADDON", "WFOProfil", "N~" .. id, "WHISPER", "Thrallia-Hurlesang"); RunTimers()
check("refusé : rien n'est envoyé, un mot à l'écran", #OUT == 1 and said("ne veut pas de tes réglages"))
ns._ProfileReset(); OUT = {}; SCREEN = {}
ns.SendSettings("Thrallia"); RunTimers()
check("sans réponse : abandon au bout d'une minute", said("Pas de réponse de Thrallia"))

-- Réception
ns._ProfileReset(); OUT = {}; LAST_ASK = nil
FireEvent("CHAT_MSG_ADDON", "WFOProfil", "Q~424242~2~Raid", "WHISPER", "Ami-Hurlesang")
check("réception coupée : aucune question, aucune réponse", LAST_ASK == nil and #OUT == 0)
ns:SetConfort("profileReceive", true)
FireEvent("CHAT_MSG_ADDON", "WFOProfil", "Q~424242~2~Raid", "WHISPER", "Ami-Hurlesang")
check("réception allumée : on te demande", LAST_ASK and LAST_ASK.text:find("Ami", 1, true) and LAST_ASK.text:find("Raid", 1, true) and #OUT == 0)
LAST_ASK.onCancel()
check("refuser : il le sait", #OUT == 1 and OUT[1].msg == "N~424242" and OUT[1].target == "Ami-Hurlesang")
OUT = {}; SCREEN = {}
local friend = "FORGEVER2;c.quickLoot=b0;l.skin=sdark;o.tooltip=b1" .. string.rep(";c.zzz=b1", 25)
local a, b = friend:sub(1, 200), friend:sub(201)
FireEvent("CHAT_MSG_ADDON", "WFOProfil", "Q~515151~2~Raid", "WHISPER", "Ami-Hurlesang")
LAST_ASK.onAccept()
check("accepter : il le sait", #OUT == 1 and OUT[1].msg == "A~515151")
FireEvent("CHAT_MSG_ADDON", "WFOProfil", "D~515151~1~2~" .. a, "WHISPER", "Intrus-Hurlesang")
FireEvent("CHAT_MSG_ADDON", "WFOProfil", "D~515151~2~2~" .. b, "WHISPER", "Ami-Hurlesang")
check("morceau d'un autre joueur : ignoré", ns.db.profiles.Ami == nil)
FireEvent("CHAT_MSG_ADDON", "WFOProfil", "D~515151~1~2~" .. a, "WHISPER", "Ami-Hurlesang")
local p = ns.db.profiles.Ami
check("reçus : un profil à part, nommé d'après lui", p and p.c.quickLoot == false and p.l.skin == "dark" and p.o.tooltip == true, p and p.l.skin)
check("rien ne change chez toi", ns.CurrentProfile() == "default" and ns:Confort("quickLoot") == true and ns.db.skin == "gold")
check("un mot à l'écran dit où le trouver", said("Tu as reçu les réglages de Ami") and said("Profils"))
RunTimers()
check("pas d'« interrompue » après une réception complète", not said("interrompue"))
-- Un deuxième envoi du même joueur : un autre nom
FireEvent("CHAT_MSG_ADDON", "WFOProfil", "Q~616161~1~Raid", "WHISPER", "Ami-Hurlesang")
LAST_ASK.onAccept()
FireEvent("CHAT_MSG_ADDON", "WFOProfil", "D~616161~1~1~FORGEVER2;c.quickLoot=b1", "WHISPER", "Ami-Hurlesang")
check("deuxième envoi : « Ami 2 »", ns.db.profiles["Ami 2"] ~= nil and ns.db.profiles.Ami ~= nil)
-- Texte illisible
FireEvent("CHAT_MSG_ADDON", "WFOProfil", "Q~717171~1~Raid", "WHISPER", "Ami-Hurlesang")
LAST_ASK.onAccept(); SCREEN = {}
FireEvent("CHAT_MSG_ADDON", "WFOProfil", "D~717171~1~1~n'importe quoi", "WHISPER", "Ami-Hurlesang")
check("texte illisible : un mot, pas de profil", said("illisibles") and ns.db.profiles["Ami 3"] == nil)
-- Le profil reçu se choisit ensuite comme un autre
ns:SetConfort("profile", "Ami"); LAST_ASK.onAccept()
check("profil reçu choisi : ses réglages en place", ns.CurrentProfile() == "Ami" and ns:Confort("quickLoot") == false and ns.db.skin == "dark")

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
print("PROFILS OK")
