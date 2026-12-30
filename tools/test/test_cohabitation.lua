-- Cohabitation avec les autres addons (30/12/2026, grand chantier, point 7) : un autre addon chargé qui fait la même
-- chose → le sujet « Cohabitation » propose, partie par partie : les deux, FORGEVER, l'autre addon. « L'autre addon »
-- met seulement notre partie en retrait, sans changer nos réglages ni rien chez l'autre.
dofile("tools/test/wowmock.lua")
EN = os.getenv("COHAB_EN")
if EN then GetLocale = function() return "enUS" end end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NEW_PLAYER = true
LOADED_ADDONS = LOADED_ADDONS or {}
LOADED_ADDONS["Questie"] = true
LOADED_ADDONS["OneForAll"] = true
LOADED_ADDONS["TomTom"] = true
local meta = C_AddOns.GetAddOnMetadata
C_AddOns.GetAddOnMetadata = function(dir, field)
  if field == "Title" and dir == "Questie" then return "|cff00ff00Questie|r  " end
  if field == "Title" and dir == "TomTom" then return nil end
  return meta and meta(dir, field)
end
OneForAllDB = { qol = { autoRepair = true } }
local frozen = {}
for k, v in pairs(OneForAllDB.qol) do frozen[k] = v end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end

-- La liste : chaque réglage nommé existe, est un interrupteur à nous, et chaque voisin a au moins une partie
do
  local bad = {}
  for _, n in ipairs(ns.COHAB_NEIGHBOURS) do
    for _, k in ipairs(n.keys or {}) do
      local r = ns.ConfortRow(k)
      if not (r and r.kind == nil and not r.parent) then bad[#bad + 1] = n.dir .. ":" .. k end
    end
    if #ns._CohabParts(n) == 0 then bad[#bad + 1] = n.dir .. " (aucune partie)" end
  end
  check("chaque réglage de la liste existe et chaque voisin a une partie", #bad == 0, table.concat(bad, " "))
end

-- Seuls les voisins chargés ont un groupe ; le titre est celui que le jeu donne, sans couleurs
local by = {}
for _, n in ipairs(ns.CohabNeighbours()) do by[n.dir] = n end
check("voisins chargés reconnus, les autres ignorés", by.Questie and by.OneForAll and by.TomTom and not by.Bagnon and #ns.CohabNeighbours() == 3, #ns.CohabNeighbours())
check("titre du jeu, couleurs retirées ; à défaut le nom du dossier", by.Questie.title == "Questie" and by.TomTom.title == "TomTom", by.Questie.title)
local groups = {}
for _, g in ipairs(ns.CONFORT_ROWS) do if g.cat == "cohab" then groups[g.title] = g end end
check("un groupe de réglages par voisin", groups.Questie and groups.TomTom and groups[by.OneForAll.title] ~= nil)
check("une seule partie : pas de ligne « Tout d'un coup »", #groups.TomTom.rows == 1 and groups.TomTom.rows[1].key:find("^cohab:TomTom:"), #groups.TomTom.rows)
check("plusieurs parties : « Tout d'un coup » en tête", groups.Questie.rows[1].key == "cohab:Questie" and #groups.Questie.rows == #by.Questie.parts + 1)
-- Toutes les options : chaque interrupteur qui a son équivalent chez le premier voisin est dans une de ses parties
do
  local inPart, missing, n = {}, {}, 0
  for _, p in ipairs(by.OneForAll.parts) do for _, k in ipairs(p.keys) do inPart[k] = true; n = n + 1 end end
  for _, g in ipairs(ns.CONFORT_ROWS) do
    for _, r in ipairs(g.rows) do
      if r.key and r.ofa and r.kind == nil and not r.cvar and not r.parent and not inPart[r.key] then missing[#missing + 1] = r.key end
    end
  end
  check("toutes les options équivalentes sont couvertes", #missing == 0 and n >= 40, n .. " · " .. table.concat(missing, " "))
end

-- Sans choix : les deux travaillent, rien ne change
ns:SetConfort("questDropTip", true); ns:SetConfort("arrow", true); ns:SetConfort("autoRepair", true); RunTimers()
check("sans choix : nos aides travaillent", ns:ConfortOn("questDropTip") and ns:ConfortOn("arrow") and not ns.Yielded("questDropTip"))
check("rien n'est gardé tant que rien n'est choisi", ns.db.cohab == nil or next(ns.db.cohab) == nil)

-- « L'autre addon » pour une partie : notre aide en retrait, son réglage intact, les réactions préviennent
local seen = {}
ns.ConfortWhen("questDropTip", function(on) seen[#seen + 1] = on end)
local part
for _, p in ipairs(by.Questie.parts) do for _, k in ipairs(p.keys) do if k == "questDropTip" then part = p end end end
local row = ns.ConfortRow("cohab:Questie:" .. part.id)
check("la ligne de la partie : trois choix, « les deux » au départ", row and row.kind == "choice" and #row.options == 3 and ns:Confort(row.key) == "both", row and ns:Confort(row.key))
check("la ligne dit quels réglages à nous sont concernés", row.desc:find(ns.Tr(ns.ConfortRow("questDropTip").label), 1, true) ~= nil, row.desc)
ns:SetConfort(row.key, "other"); RunTimers()
check("l'autre addon : notre aide ne travaille plus", ns:ConfortOn("questDropTip") == false and ns.Yielded("questDropTip"))
check("notre réglage garde sa valeur", ns:Confort("questDropTip") == true)
check("la réaction au réglage est prévenue", seen[#seen] == false, tostring(seen[#seen]))
check("les autres parties ne bougent pas", ns:ConfortOn("arrow") == true)
check("une remarque dit que nos réglages gardent leur valeur", type(row.note()) == "string" and row.note() ~= "")
check("« Tout d'un coup » : au cas par cas", ns:Confort("cohab:Questie") == "mix", ns:Confort("cohab:Questie"))
-- FORGEVER : notre aide reprend, la remarque renvoie aux réglages de l'autre
ns:SetConfort(row.key, "ours"); RunTimers()
check("FORGEVER : notre aide reprend", ns:ConfortOn("questDropTip") == true and seen[#seen] == true)
check("la remarque : à couper chez l'autre, on n'y touche pas", row.note():find(EN and "does not touch" or "n'y touche pas", 1, true) ~= nil, row.note())
ns:SetConfort(row.key, "both"); RunTimers()
check("les deux : plus rien de gardé pour ce voisin", ns.db.cohab.Questie == nil and row.note() == nil)

-- Tout d'un coup
ns:SetConfort("cohab:Questie", "other"); RunTimers()
local allOff = true
for _, p in ipairs(by.Questie.parts) do for _, k in ipairs(p.keys) do if ns:ConfortOn(k) then allOff = false end end end
check("tout d'un coup, l'autre addon : toutes ses parties en retrait", allOff and ns:Confort("cohab:Questie") == "other")
ns:SetConfort("cohab:Questie", "mix"); RunTimers()
check("« au cas par cas » ne change rien", ns:Confort("cohab:Questie") == "other")
ns:SetConfort("cohab:Questie", "both"); RunTimers()
check("tout d'un coup, les deux : tout reprend", ns:ConfortOn("questDropTip") == true and ns.db.cohab.Questie == nil)

-- Deux voisins pour la même aide : en retrait dès que l'un des deux choix le dit
ns:SetConfort("cohab:TomTom:" .. by.TomTom.parts[1].id, "other"); RunTimers()
check("l'aide partagée par deux voisins : un seul « l'autre » suffit", ns:ConfortOn("arrow") == false)
ns:SetConfort("cohab:TomTom:" .. by.TomTom.parts[1].id, "both"); RunTimers()
check("et elle reprend", ns:ConfortOn("arrow") == true)

-- On ne touche jamais aux réglages de l'autre
ns:SetConfort("cohab:" .. "OneForAll", "other"); RunTimers()
local same = true
for k, v in pairs(frozen) do if OneForAllDB.qol[k] ~= v then same = false end end
for k in pairs(OneForAllDB.qol) do if frozen[k] == nil then same = false end end
check("les réglages de l'autre addon ne sont jamais changés", same)
check("notre réparation automatique en retrait, réglage intact", ns:ConfortOn("autoRepair") == false and ns:Confort("autoRepair") == true)
check("lue par ns:Opt aussi : en retrait, valeur gardée", ns:Opt("autoRepair") == false and ns.opts.autoRepair == true)
ns:SetConfort("cohab:OneForAll", "both"); RunTimers()
check("les deux : ns:Opt rend la valeur", ns:Opt("autoRepair") == true)

-- Réglage lu ailleurs que par les aides : l'onglet de l'hôtel des ventes et le score des infobulles suivent aussi
check("ns.Yielded sans choix : faux", ns.Yielded("ahTab") == false and ns.Yielded("tooltip") == false)

-- La page Réglages : le sujet existe, dans l'onglet Général, et s'affiche sans erreur
local inTab = false
for _, k in ipairs(ns.CONFORT_TABS[1].cats) do if k == "cohab" then inTab = true end end
check("sujet « Cohabitation » dans l'onglet Général", inTab)
ns:ShowHub("confort"); RunTimers()
local hub = WFOHubFrame
check("la page Réglages s'ouvre", hub and hub:IsShown() and not tostring(hub.free._text):find("pas pu", 1, true), hub and hub.free._text)

-- (30/12/2026) la page se propose seule, une fois par addon, quand le joueur ouvre la fenêtre
do
  local said = {}
  local oldNotice = ns.Notice
  ns.Notice = function(t) said[#said + 1] = tostring(t) end
  ns.db.startNew, ns.db.tourDone, ns.db.cohabSeen = nil, true, nil
  ns:SetConfort("arrow", true); RunTimers()
  local new = table.concat(ns.CohabNew(), ",")
  check("addons en doublon pas encore montrés, aide concernée allumée", new:find("TomTom", 1, true) ~= nil, new)
  hub:Hide(); ns:ToggleHub(); RunTimers()
  check("ouverture de la fenêtre : la page Cohabitation, avec un mot", hub:IsShown() and hub.page == "settings" and ns._ConfortPage.cat == "cohab" and #said == 1 and said[1]:find("TomTom", 1, true) ~= nil, tostring(hub.page) .. " " .. tostring(ns._ConfortPage.cat) .. " " .. #said)
  hub:Hide(); ns:ShowHub("home"); hub:Hide(); ns:ToggleHub(); RunTimers()
  check("deuxième ouverture : plus rien, la page habituelle", #said == 1 and not (hub.page == "settings" and ns._ConfortPage.cat == "cohab"), hub.page)
  check("retenu pour chaque addon", ns.db.cohabSeen.TomTom == true and #ns.CohabNew() == 0)
  -- réglage coupé : rien ne s'ouvre, et l'addon est quand même compté comme vu
  ns.db.cohabSeen = nil; ns:SetConfort("cohabFirst", false)
  hub:Hide(); ns:ShowHub("home"); hub:Hide(); ns:ToggleHub(); RunTimers()
  check("réglage coupé : rien ne s'ouvre", #said == 1 and hub.page ~= "settings", hub.page)
  ns:SetConfort("cohabFirst", true)
  hub:Hide(); ns:ToggleHub(); RunTimers()
  check("… rallumé : un addon déjà là ne surgit pas après coup", #said == 1)
  -- petite visite pas finie : elle passe d'abord
  ns.db.cohabSeen = nil; ns.db.startNew, ns.db.tourDone = true, nil
  check("nouveau joueur en pleine visite : pas maintenant", ns.CohabFirstVisit() == false and ns.db.cohabSeen == nil)
  ns.db.startNew, ns.db.tourDone = nil, true
  ns.Notice = oldNotice
end

print(fails == 0 and "COHABITATION OK" or ("ÉCHEC : " .. fails))
if fails > 0 then os.exit(1) end
