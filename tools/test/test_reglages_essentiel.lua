-- Réglages, un sujet ouvert (01/01/2027, « toutes les options… bien triées et affichées intuitivement ») : toutes ses aides,
-- sous leurs titres et dans l'ordre du plan (ns.CONFORT_PLAN), les options d'une aide allumée juste sous elle. Plus de
-- liste « essentiel d'abord » : la même aide n'est plus à deux endroits selon qu'on ouvre ou qu'on cherche.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
WFO_DB = { optsV = 14, opts = {}, usageMode = "all" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
ns:ShowHub("settings:perso"); RunTimers()
local function keys(rows) local t, n = {}, 0 for _, r in ipairs(rows) do if r.key then t[r.key] = r; n = n + 1 end end return t, n end
for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do if r.key and not r.kind and not r.set and not r.opt and not r.cvar then ns:SetConfort(r.key, true) end end end

ns:ShowSettings("combat"); RunTimers()
local function row(key) for _, r in ipairs(WFOHubFrame.settingsView.rows) do if r.x and r.x.key == key then return r end end end
local heads, last, order = {}, 0, true
for _, r in ipairs((ns._ConfortRows("combat", ""))) do if r.header then heads[#heads + 1] = r.header end end
for i, g in ipairs(ns.CONFORT_PLAN.combat) do if heads[i] ~= g[1] then order = false end end
check("Combat : les titres, dans l'ordre du plan", order, table.concat(heads, " / "))
check("options d'une aide allumée : montrées sous elle, sans clic", row("buffReminder") and row("buffItems") ~= nil)
ns:SetConfort("buffReminder", false); ns:ShowSettings("combat"); RunTimers()
check("aide coupée : ses options ne s'affichent pas", row("buffReminder") and not row("buffItems"))
ns:SetConfort("buffReminder", true)

-- Un lien ou la recherche mène à un réglage rangé
ns:ShowSettings("lowRank"); check("lien vers un réglage moins courant : montré", row("lowRank") ~= nil)
ns:ShowSettings("buffItems"); check("lien vers une option : montrée", row("buffItems") ~= nil)
check("recherche : toutes les lignes, options comprises", keys((ns._ConfortRows(nil, "huiles"))).buffItems ~= nil)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
print("RÉGLAGES ESSENTIELS OK")
