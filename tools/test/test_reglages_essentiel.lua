-- Réglages, « L'essentiel d'abord » (21/12/2026 : « tout doit être facile à trouver et comprendre ») : les aides
-- principales de chaque sujet, le reste derrière « Plus de réglages », les réglages fins d'une aide derrière « Options ».
-- Rien n'est perdu : tout se retrouve une fois ouvert, par la recherche ou par un lien.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
WFO_DB = { optsV = 14, opts = {}, usageMode = "all" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
ns:ShowHub("settings:perso"); RunTimers()
local P = ns._ConfortPage
local function keys(rows) local t, n = {}, 0 for _, r in ipairs(rows) do if r.key then t[r.key] = r; n = n + 1 end end return t, n end

local bad = {}
for cat, list in pairs(ns._ESSENTIAL) do for _, k in ipairs(list) do
  local ok = false
  for _, g in ipairs(ns.CONFORT_ROWS) do if g.cat == cat then for _, r in ipairs(g.rows) do if r.key == k and (not r.parent) then ok = true end end end end
  if not ok then bad[#bad + 1] = cat .. "." .. k end
end end
check("chaque réglage essentiel existe, dans son sujet", #bad == 0, table.concat(bad, " "))
for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do if r.key and not r.kind and not r.set and not r.opt and not r.cvar then ns:SetConfort(r.key, true) end end end

-- (26/12/2026, « toutes les options d'une catégorie doivent être visibles sans devoir être dépliées » : l'essentiel reste
-- en tête, le reste suit sans rien à ouvrir)
check("l'ordre : le rappel des buffs en premier", ns._SettingsShort("combat")[1].key == "buffReminder")

-- Ouvert, plus rien ne manque
local lost = {}
for _, c in ipairs(ns.CONFORT_CATS) do
  if c.key ~= "decouvrir" then
    P.all[c.key] = true
    local full = keys((ns._ConfortRows(c.key, "")))
    for k in pairs(full) do P.opts[k] = true end
    local short = keys(ns._SettingsShort(c.key))
    for k in pairs(full) do if not short[k] then lost[#lost + 1] = k end end
    wipe(P.opts); P.all[c.key] = nil
  end
end
check("tout ouvert : aucun réglage perdu", #lost == 0, table.concat(lost, " "))

-- « Options » et « Plus de réglages » sur la page
ns:ShowSettings("combat"); RunTimers()
local function row(key) for _, r in ipairs(WFOHubFrame.settingsView.rows) do if r.x and r.x.key == key then return r end end end
check("options d'une aide allumée : montrées sous elle, sans clic", row("buffReminder") and row("buffItems") ~= nil)
local opts
for _, w in ipairs(row("buffReminder").ctl) do if w.r and w.r.key == "opts:buffReminder" then opts = w end end
check("… plus de bouton « Options »", opts == nil)
check("plus de ligne « Plus de réglages » : le reste du sujet suit", keys(ns._SettingsShort("combat"))["more:combat"] == nil and keys(ns._SettingsShort("combat")).lowRank ~= nil)
ns:SetConfort("buffReminder", false); ns:ShowSettings("combat"); RunTimers()
check("aide coupée : ses options ne s'affichent pas", row("buffReminder") and not row("buffItems"))
ns:SetConfort("buffReminder", true)

-- Un lien ou la recherche mène à un réglage rangé
ns:ShowSettings("lowRank"); check("lien vers un réglage moins courant : montré", row("lowRank") ~= nil)
ns:ShowSettings("buffItems"); check("lien vers une option : montrée", row("buffItems") ~= nil)
check("recherche : toutes les lignes, options comprises", keys((ns._ConfortRows(nil, "huiles"))).buffItems ~= nil)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
print("RÉGLAGES ESSENTIELS OK")
