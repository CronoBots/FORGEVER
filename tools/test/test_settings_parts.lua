-- Une seule page de réglages (19/12/2026) : les sujets du personnage et ceux de la guilde ensemble, chacun seulement si
-- sa partie est utilisée. Clic droit sur le bouton de la minimap ou petite roue d'une page : ces réglages.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info ~= nil) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- Ce que montre la page : ses sujets, et chaque réglage par sa clé
local function shown() return SettingsShown(ns) end

ns:InitMinimap()
local P = WFOMinimapButton
local hub

-- 1) Clic droit sur le bouton FORGEVER : une seule page Réglages, personnage et guilde ensemble (19/12/2026)
P._scripts.OnClick(P, "RightButton")
hub = WFOHubFrame
local heads, keys = shown()
print("  réglages :", heads)
check("page Réglages", hub.page == "settings")
check("titre « Réglages », sans côté", clean(hub.pageTitle._text) == "Réglages")
check("options du personnage", keys.tooltip and keys.bagArrows and keys.minimap)
check("options de la guilde : recettes, temps de recharge", keys.autoRecipes and keys.cdAlert)
check("communs : parties utilisées, langue, envoi des erreurs", keys["module:guild"] and keys.lang and keys.shareErrors ~= nil)
check("pages des deux menus", keys["page:g:bank"] and keys["page:g:events"] and keys["page:upgrades"] and keys["page:g:overview"] and not keys["page:settings"])

-- 2) Page de la guilde masquée : retirée du menu de la guilde
ns:ShowHub("guild")
ns:ShowHub("settings")
ns:SetConfort("page:g:bank", false)
hub = WFOHubFrame
check("« Banque de guilde » éteinte", not ns.PageOn("g:bank") and ns.PageOn("g:gear"))
heads, keys = shown()
check("toujours les réglages, page à réafficher", hub.page == "settings" and keys["page:g:bank"] and ns:Confort("page:g:bank") == false)
ns:SetConfort("page:g:bank", true)
check("rallumée", ns.PageOn("g:bank"))

-- 3) Anciennes adresses (« settings:guild », « settings:perso ») : la même page
ns:ShowHub("settings:guild")
check("réglages depuis la guilde : la même page", clean(WFOHubFrame.pageTitle._text) == "Réglages")
ns:ShowHub("settings:perso")
check("réglages depuis Mon personnage : la même page", clean(WFOHubFrame.pageTitle._text) == "Réglages")

-- 4) Une seule roue, en haut : les réglages de la page ouverte ; dans les Réglages, retour à cette page
ns:ShowHub("bags")
local g = WFOHubFrame.gearButton
check("roue en haut, plus de roue après le titre", type(g) == "table" and rawget(WFOHubFrame, "pageGear") == nil)
g._scripts.OnClick(g, "LeftButton")
check("clic sur la roue : le sujet des réglages", WFOHubFrame.page == "settings" and ns._ConfortPage.cat == "sacs" and g.active, ns._ConfortPage.cat)
g._scripts.OnClick(g, "LeftButton")
check("un autre clic : retour à la page", WFOHubFrame.page == "bags" and not g.active, WFOHubFrame.page)
ns:ShowHub("settings")

-- 5) La page : cinq onglets, leurs sujets l'un sous l'autre, un clic en ouvre un (21/12/2026, « Sujets regroupés ») ; recherche, options qui en dépendent, réglages de départ
local v = WFOHubFrame.settingsView
local tabs = {}
for _, b in ipairs(v.nav) do if b:IsShown() then tabs[#tabs + 1] = clean(b.text._text) end end
check("cinq onglets", table.concat(tabs, ",") == "Général,Combat,Objets,Monde,Social", table.concat(tabs, ","))
local function topics() local t = {}; for _, r in ipairs(v.rows) do if r:IsShown() and r.x and r.x.topic then t[#t + 1] = r end end return t end
local function cat(label)
  for _, b in ipairs(v.nav) do
    if b:IsShown() then
      b._scripts.OnClick(b)
      for _, r in ipairs(topics()) do if clean(r.name._text) == label then return r end end
    end
  end
end
local function line(key) for _, r in ipairs(v.rows) do if r:IsShown() and r.x and r.x.key == key then return r end end end
check("chaque sujet dans son onglet, la guilde comprise", cat("Général") and cat("Infobulles") and cat("Donjons et raids") and cat("Menu") and cat("Aide") and cat("Guilde"))
local top = cat("Infobulles")
check("onglet ouvert : ses sujets, tous fermés", #topics() == 6 and line("tooltip") == nil, #topics())
local on, all = ns._ConfortCounts("infobulles")
check("combien d'allumés", all > 3 and clean(top.count._text) == on .. " sur " .. all .. " allumés", top.count._text)
top._scripts.OnClick(top)
check("clic : ses réglages", ns._ConfortPage.cat == "infobulles" and line("tooltip") ~= nil)
local was = ns:Confort("tooltip")
line("tooltip")._scripts.OnClick(line("tooltip"))
check("un clic sur la ligne la change", ns:Confort("tooltip") == not was)
for _, r in ipairs(topics()) do if r.x.open then top = r end end
check("le compte suit", clean(top.count._text) ~= on .. " sur " .. all .. " allumés", top.count._text)
top._scripts.OnClick(top); check("second clic sur le sujet : refermé", line("tooltip") == nil and #topics() == 6)
for _, r in ipairs(topics()) do if r.x.topic.key == "infobulles" then r._scripts.OnClick(r) break end end
check("« Réglages de départ » apparaît", clean(WFOHubFrame.toolButtons[1].text._text) == "Réglages de départ" and WFOHubFrame.toolButtons[1]:IsShown())
ns._SettingsReset("infobulles")
local function toolShown(name) for _, b in ipairs(WFOHubFrame.toolButtons) do if b:IsShown() and clean(b.text._text) == name then return true end end return false end
check("réglages de départ : tout revient", ns:Confort("tooltip") == was and not toolShown("Réglages de départ"))
-- (30/12/2026) « Tout couper » : les aides allumées du sujet ouvert d'un coup, leurs options gardées
do
  ns:SetConfort("tooltip", true); ns:ShowHub("settings")
  local onBefore = ns._ConfortCounts("infobulles")
  local btn
  for _, b in ipairs(WFOHubFrame.toolButtons) do if b:IsShown() and clean(b.text._text) == "Tout couper" then btn = b end end
  check("« Tout couper » apparaît quand une aide du sujet est allumée", onBefore > 0 and btn ~= nil, onBefore)
  local asked
  local oldAsk = ns.Ask
  ns.Ask = function(o) asked = o end
  btn._scripts.OnClick(btn)
  check("… il demande d'abord", asked ~= nil and asked.text:find("Infobulles", 1, true) ~= nil and ns._ConfortCounts("infobulles") == onBefore, asked and asked.text)
  asked.onAccept(); ns.Ask = oldAsk
  check("accepté : plus aucune aide allumée dans ce sujet", ns._ConfortCounts("infobulles") == 0 and ns:Confort("tooltip") == false)
  btn = nil
  for _, b in ipairs(WFOHubFrame.toolButtons) do if b:IsShown() and clean(b.text._text) == "Tout couper" then btn = b end end
  check("… le bouton s'en va, « Réglages de départ » reste pour revenir", btn == nil and clean(WFOHubFrame.toolButtons[1].text._text) == "Réglages de départ" and WFOHubFrame.toolButtons[1]:IsShown())
  ns._SettingsReset("infobulles")
  check("réglages de départ : les aides du premier jour reviennent", ns:Confort("tooltip") == was)
end
-- (31/12/2026) … mais jamais une partie de l'addon, un module ni une page : on ne perd pas un onglet en deux clics
for _, c in ipairs(ns.CONFORT_CATS) do
  local kept, offs = {}, {}
  ns._EachSetting(function(r) if r.key and (r.key:find("^module:") or r.key:find("^addon:") or r.key:find("^page:")) then kept[r.key] = ns:Confort(r.key) end end)
  local mode, oD = WFO_DB.usageMode, C_AddOns and C_AddOns.DisableAddOn
  if C_AddOns then C_AddOns.DisableAddOn = function(n) offs[#offs + 1] = n end end
  ns._SettingsAllOff(c.key)
  if C_AddOns then C_AddOns.DisableAddOn = oD end
  local lost
  for k, v2 in pairs(kept) do if ns:Confort(k) ~= v2 then lost = k end end
  check("« Tout couper » (" .. c.key .. ") : modules et pages gardés", lost == nil and #offs == 0 and WFO_DB.usageMode == mode, lost or offs[1])
  ns._SettingsReset(c.key)
end
-- … ni ce que « Réglages de départ » ne rend pas (réglages par classe, classement des joueurs)
do
  local kept, n = {}, 0
  ns._EachSetting(function(r) if r.noReset and r.key and not r.kind and ns:Confort(r.key) == false then pcall(ns.SetConfort, ns, r.key, true) end end)
  ns._EachSetting(function(r) if r.noReset and r.key and ns:Confort(r.key) == true then kept[r.key] = true; n = n + 1 end end)
  for _, c in ipairs(ns.CONFORT_CATS) do ns._SettingsAllOff(c.key) end
  local lost
  for k in pairs(kept) do if ns:Confort(k) ~= true then lost = k end end
  check("« Tout couper » : ce qui ne revient pas tout seul est gardé (" .. n .. ")", n >= 2 and kept.profileByClass and kept.worldRank and lost == nil, lost or n)
  for _, c in ipairs(ns.CONFORT_CATS) do ns._SettingsReset(c.key) end
end
WFOHubFrame.query = "minimap"; ns:ShowHub("settings")
local found = 0
for _, r in ipairs(v.rows) do if r:IsShown() and r.x and r.x.key then found = found + 1 end end
check("recherche « minimap » : dans tous les sujets (" .. found .. ")", found > 0 and clean(WFOHubFrame.pageSub._text) == "Résultats dans tous les réglages.")
WFOHubFrame.query = "zzzqqq"; ns:ShowHub("settings")
check("rien trouvé : dit", clean(v.none._text):find("Aucun réglage ne correspond", 1, true) ~= nil)
WFOHubFrame.query = nil
-- Une option qui dépend d'une autre ne se montre qu'avec elle
local child, parent
for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do if not child and r.parent and g.side ~= "guild" and not r.hide and not ns.ConfortRow(r.parent).parent then child, parent = r, ns.ConfortRow(r.parent) end end end
check("une option en dépend d'une autre", child ~= nil)
if child then
  local catKey = child.cat
  for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do if r == child then catKey = g.cat end end end
  local function has(k) for _, x in ipairs((ns._ConfortRows(catKey))) do if x.key == k then return true end end return false end
  local before = ns:Confort(parent.key)
  ns:SetConfort(parent.key, false)
  check("« " .. child.label .. " » caché quand « " .. parent.label .. " » est coupé", has(parent.key) and not has(child.key))
  ns:ShowSettings(child.key)
  check("lien vers l'option cachée : montre celle dont elle dépend", ns._ConfortPage.focus == parent.key, ns._ConfortPage.focus)
  ns:SetConfort(parent.key, true)
  check("montré quand il est activé", has(child.key))
  ns:SetConfort(parent.key, before)
end
-- Chaque sujet est dans un onglet, un seul
local times = {}
for _, t in ipairs(ns.CONFORT_TABS) do for _, k in ipairs(t.cats) do times[k] = (times[k] or 0) + 1 end end
local lost = {}
for _, c in ipairs(ns.CONFORT_CATS) do if times[c.key] ~= 1 then lost[#lost + 1] = c.key end end
check("chaque sujet dans un seul onglet", #lost == 0, table.concat(lost, " "))
-- Lien direct (/wfo confort carte, clic dans la recherche)
ns:ShowSettings("carte")
check("lien vers un sujet", WFOHubFrame.page == "settings" and ns._ConfortPage.cat == "carte")
ns:ShowSettings("recordShare")
check("lien vers un réglage de la guilde : encadré", ns._ConfortPage.cat == "guilde" and ns._ConfortPage.focus == "recordShare")

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("RÉGLAGES PAR PARTIE OK") end
