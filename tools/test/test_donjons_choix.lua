-- Page Donjons et raids (23/12/2026) : le plus utile d'abord, « Par où commencer », et où tu en es sur chaque carte
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
WFO_DB = { optsV = 10, usageMode = "all" }
local ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
ns:ShowHub("home"); local hub = WFOHubFrame
-- Un souhait de Scholomance, le Sommet d'Hyjal déjà fait, l'accès à Onyxia pas encore
local wish
for _, g in ipairs(ns:InstanceContent(2057)) do for _, x in ipairs(g.items) do wish = wish or x.d.id end end
ns:Wishlist()[wish] = true
ns.SaveOf = function(_, _, r) if r.map == 2981 then return { at = ns.ServerNow() + 3 * 86400 + 60, d = 10, k = 10 } end return nil, false end
ns.AttOf = function(_, k) return k ~= "ony" end
ns:MyChars()[ns.charKey] = ns:MyChars()[ns.charKey] or { class = "HUNTER", level = 60 }
hub.instFilter, hub.instSort, hub.instOff = "level", false, 0
ns:ShowHub("instances"); RunTimers()
local v = hub.instView
local cards = {}
for _, z in ipairs(hub.instOrder) do for _, x in ipairs(ns:InstanceList()) do if x.zid == z then cards[#cards + 1] = x end end end
local mixed, raid = false, false
for _, x in ipairs(cards) do if x.raid then raid = true elseif raid then mixed = true end end
check("les donjons, puis les raids", raid and not mixed, #cards)
check("le souhait passe devant", cards[1].zid == 2057, cards[1].name)
local r0; for _, x in ipairs(cards) do if x.raid then r0 = r0 or x end end
check("un raid faisable avant celui déjà fait", r0.zid ~= 16597 and r0.zid ~= 2159, r0.name)
-- Le panneau
check("« Par où commencer » à droite de l'affiche", v.hero:IsShown() and v.pick and v.pick:IsShown() and v.pick.rows[1]:IsShown())
local seen = {}
for i, r in ipairs(v.pick.rows) do
  if r:IsShown() then
    seen[#seen + 1] = r.x.title .. " (" .. r.x.sub .. ")"
    local ok, e = pcall(r._scripts.OnClick, r); RunTimers()
    if not ok then check("clic " .. i, false, e) end
    hub.instSel = false; ns:ShowHub("instances"); RunTimers()
  end
end
seen = table.concat(seen, " / ")
check("raid de la semaine, souhait, accès", seen:find("pas encore fait", 1, true) and seen:find("souhaits", 1, true) and seen:find("manque l'accès", 1, true) and true, seen)
-- Les cartes : où tu en es
local st = {}
for off = 0, 12 do
  hub.instOff = off; ns:ShowHub("instances")
  for _, c in ipairs(v.cards) do if c:IsShown() then st[c.zid] = tostring(c.new:GetText()) .. " | " .. tostring(c.ups:GetText()) end end
end
check("Sommet d'Hyjal : fait, libre dans 3 jours", st[16597] and st[16597]:find("Fait · libre dans 3 j", 1, true) ~= nil, st[16597])
check("Onyxia : accès à faire", st[2159] and st[2159]:find("Accès à faire", 1, true) ~= nil, st[2159])
check("gain en pourcentage", st[r0.zid] and st[r0.zid]:find("jusqu'à %+%d+ %%") ~= nil, st[r0.zid])
hub.instOff = 0
ns:ShowHub("reals"); ns:ShowHub("instances"); hub.instFilter = "all"; ns:ShowHub("instances"); RunTimers()
check("« Tous » : par niveau, sans panneau", not v.pick:IsShown() and v.bandHeads[1].key == "b10", v.bandHeads[1].key)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
