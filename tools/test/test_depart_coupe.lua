-- Tout est coupé au départ (3.10) : un nouveau joueur n'a que les boutons de la minicarte et le partage de sa fiche ;
-- celui qui avait déjà l'addon garde ses réglages ; « Tout allumer » ; textes de réglages d'avant
dofile("tools/test/wowmock.lua")
NEW_PLAYER = true
ns = LoadAddon("FORGEVER")
-- (aides des quêtes coupées pour tout le monde depuis la 3.10.2, Confort.lua : testées telles qu'elles reviendront)
for k in pairs(ns.CONFORT_PAUSED) do ns.CONFORT_PAUSED[k] = nil end
local SAID = {}
local setText = MockFrame.SetText
MockFrame.SetText = function(self, t) SAID[#SAID + 1] = tostring(t); return setText(self, t) end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Nouveau joueur
check("nouveau joueur : sauvegarde à jour, pas l'ancien départ", ns.db.optsV == 13 and ns.db.startOn == nil, ns.db.optsV)
check("rien de vendu ni réparé tout seul (anciennes reprises sautées)", ns.opts.sellJunk == false and ns.opts.autoRepair == false)
local on = {}
for _, k in ipairs(ns.ON_BEFORE_3_10) do if ns.ConfortRow(k) and ns:Confort(k) == true then on[#on + 1] = k end end
check("les " .. #ns.ON_BEFORE_3_10 .. " fonctions d'avant : coupées", #on == 0, table.concat(on, " "))
local nf = {}
for _, k in ipairs(ns.NEW_FEATURES) do if ns.ConfortRow(k) and ns:Confort(k) == true then nf[#nf + 1] = k end end
check("les nouveautés : coupées", #nf == 0, table.concat(nf, " "))
check("boutons de la minicarte et partage de la fiche : allumés", ns:Confort("minimapPerso") == true and ns.opts.minimap == true
  and ns.opts.minimapGuild == true and ns.opts.recordShare == true and ns:Confort("recordShare") == true)
-- Garde-fou : une fonction ajoutée plus tard doit partir coupée (sauf une sous-option, qui suit sa fonction, ou un
-- réglage du jeu)
local ALLOWED = { minimapPerso = true, minimapGuilde = true, minimapGuildeSeule = true, recordShare = true,
  ["module:perso"] = true, ["module:guild"] = true, manaAdjust = true, -- (calcul du score, rien à l'écran)
  bagBankToo = true, -- (les repères des sacs aussi dans la banque : rien tant qu'ils sont coupés)
  discoverTips = true } -- (proposer une aide au bon moment, une fois : rien n'est allumé sans clic ; demandé le 19/12/2026)
local extra = {}
for _, g in ipairs(ns.CONFORT_ROWS) do
  for _, r in ipairs(g.rows) do
    if r.key and not r.parent and not r.cvar and r.kind ~= "action" and r.kind ~= "choice" and r.key:sub(1, 5) ~= "page:"
        and not ALLOWED[r.key] and ns:Confort(r.key) == true then
      extra[#extra + 1] = r.key
    end
  end
end
check("aucune autre fonction allumée au départ", #extra == 0, table.concat(extra, " "))
check("« Réglages de départ » : coupé", select(2, ns.ConfortDefault(ns.ConfortRow("mapFog"))) == false
  and select(2, ns.ConfortDefault(ns.ConfortRow("tooltip"))) == false)
check("la bienvenue le dit", (function()
  for _, t in ipairs(SAID) do if t:find("Tout est coupé au départ", 1, true) then return true end end
end)())

-- « Tout allumer » : les nouveautés (avec la fonction dont elles dépendent), puis les fonctions conseillées
ns.ConfortRow("newFeatures").run()
check("nouveautés allumées, la flèche avec la tournée de quêtes", ns:Confort("questTour") == true and ns:Confort("arrow") == true
  and ns:ConfortOn("questTour") == true and ns:Confort("bagIlvl") == true)
ns:SetConfort("quickLoot", false)
ns.ConfortRow("suggestedAll").run()
local off = {}
for _, k in ipairs(ns.ON_BEFORE_3_10) do if ns.ConfortRow(k) and ns:Confort(k) ~= true then off[#off + 1] = k end end
check("fonctions conseillées : toutes allumées", #off == 0 and ns.opts.tooltip == true and ns:Confort("mapFog") == true, table.concat(off, " "))
check("chacune se coupe ensuite à part", ns:SetConfort("mapFog", false) and ns:Confort("mapFog") == false and ns:Confort("mapQuests") == true)

-- Joueur qui avait l'addon (3.9.10) : ce qu'il avait reste, ce qu'il avait coupé aussi
WFO_DB = { optsV = 10, opts = { sellJunk = false, tooltip = true }, confort = { quickLoot = false } }
ns:InitDB()
check("ancien joueur : ce qui était allumé le reste", ns.opts.tooltip == true and ns.opts.bossAlert == true
  and ns:Confort("mapFog") == true and ns:Confort("arrow") == true and ns:Confort("restock") == true)
check("… et ce qu'il avait coupé reste coupé", ns.opts.sellJunk == false and ns:Confort("quickLoot") == false)
check("… les nouveautés restent coupées", ns:Confort("bagIlvl") == false and ns:Confort("questTour") == false)
check("… « Réglages de départ » : son ancien départ", select(2, ns.ConfortDefault(ns.ConfortRow("mapFog"))) == true
  and select(2, ns.ConfortDefault(ns.ConfortRow("tooltip"))) == true and select(2, ns.ConfortDefault(ns.ConfortRow("bagIlvl"))) == false)
check("… une seule fois : couper ensuite tient", (function()
  ns:SetConfort("mapFog", false); ns:InitDB(); return ns:Confort("mapFog") == false and ns.db.optsV == 13 and ns.db.startOn == true end)())
-- Ancien joueur qui avait OneForAll : ses choix là-bas passent encore devant ce qui a été gardé allumé
WFO_DB = { optsV = 10, opts = {} }
ns:InitDB()
check("gardé allumé : noté comme pas choisi", ns.db.frozen310 and ns.db.frozen310.cameraZoom == true and ns.db.frozen310.quickLoot == true)
ns:SetConfort("quickLoot", false)
check("changé par le joueur : devient son choix", ns.db.frozen310.quickLoot == nil and ns:Confort("quickLoot") == false)
-- Très ancien joueur : les reprises des anciennes versions passent encore (thème, vente des objets gris)
WFO_DB = { optsV = 1, opts = {} }
ns:InitDB()
check("très ancien joueur : anciennes reprises gardées", ns.db.skin == "polar" and ns.opts.sellJunk == true and ns.db.optsV == 13)
-- Changer d'utilisation : en revenant de « Guilde seulement », l'ancien joueur retrouve ses infobulles
ReloadUI = function() end
ns:SetUsageMode("guild")
check("guilde seulement : infobulles coupées", ns.opts.tooltip == false)
ns:SetUsageMode("all")
check("retour à tout : l'ancien joueur les retrouve", ns.opts.tooltip == true)

-- Textes de réglages : « FORGEVER2 » maintenant ; un texte d'avant garde le départ de l'ami
local text = ns.SettingsText()
check("texte des réglages : FORGEVER2", text:sub(1, 10) == "FORGEVER2;", text:sub(1, 12))
local old = ns.ParseSettings("FORGEVER1;c.quickLoot=b0")
check("texte d'avant : reconnu, un réglage", old and #old == 1 and old.before310 == true)
ns.ApplySettings(old)
check("… ce qu'il ne dit pas était allumé chez l'ami", ns:Confort("quickLoot") == false and ns:Confort("mapFog") == true and ns.opts.tooltip == true)
ns.ApplySettings(ns.ParseSettings("FORGEVER2;"))
check("texte d'aujourd'hui vide : tout coupé", ns:Confort("mapFog") == false and ns.opts.tooltip == false and ns.opts.recordShare == true)

if fails > 0 then print(fails .. " ÉCHEC(S)") else print("DÉPART COUPÉ OK") end
