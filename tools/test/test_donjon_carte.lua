-- Fiche d'un donjon › Carte (22/12/2026) : plan, boss à leur place, clic vers la page du boss, zoom, donjon sans plan
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Données : chaque boss posé existe dans la fiche du donjon et tombe dans le cadre ; chaque image citée est dans l'addon
local n, bad, files = 0, {}, {}
local listed = {}
for _, x in ipairs(ns:InstanceList()) do listed[x.zid] = true end
for zid, c in pairs(ns.DONJON_CARTES) do
  n = n + 1
  local p = ns.DungeonPlan(zid)
  if not listed[zid] then bad[#bad + 1] = zid .. " absent de la liste" end
  if not p or #p.tiles + #p.ground == 0 then bad[#bad + 1] = zid .. " plan vide" else
    local has = {}
    for _, g in ipairs(ns:InstanceContent(zid)) do if g.kind == "boss" then has[g.npc] = true end end
    -- (les cinq donjons propres à Forever tirés des fichiers du jeu : aucune source ne donne la place de leurs boss)
    local NEW = { [16550] = true, [16554] = true, [16620] = true, [16667] = true, [16842] = true }
    if (#p.boss == 0) ~= (NEW[zid] == true) then bad[#bad + 1] = zid .. " sans boss" end
    for _, b in ipairs(p.boss) do
      if not has[b[1]] then bad[#bad + 1] = zid .. " boss " .. b[1] .. " inconnu" end
      if b[2] < p.b[1] or b[2] > p.b[3] or b[3] < p.b[2] or b[3] > p.b[4] then bad[#bad + 1] = zid .. " boss " .. b[1] .. " hors du plan" end
    end
    for _, l in ipairs({ p.tiles, p.art }) do for _, t in ipairs(l) do if type(t[1]) == "string" then files[t[1]] = true end end end
    if p.mask then files["Interface\\AddOns\\FORGEVER\\Media\\Cartes\\" .. p.mask[1]] = true end
  end
end
check("38 donjons et raids ont leur plan, boss connus et dans le cadre", n == 38 and #bad == 0, n .. " · " .. table.concat(bad, " ; "))
-- (28/12/2026, « ça doit être 100 % ») tout donjon ou raid ouvert aujourd'hui a son plan
local noPlan = {}
for _, x in ipairs(ns:InstanceList()) do if ns:InstanceOpen(x.zid) and not ns.DungeonPlan(x.zid) then noPlan[#noPlan + 1] = x.zid end end
check("chaque donjon ou raid ouvert a son plan", #noPlan == 0, table.concat(noPlan, " "))
-- Boss placés d'après le serveur : les Mortemines et Zul'Farrak au complet, les Profondeurs de Brassenoire avec leur entrée
local function placed(zid) local c, t = 0, 0; local at = {} for _, b in ipairs(ns.DungeonPlan(zid).boss) do at[b[1]] = true end
  for _, g in ipairs(ns:InstanceContent(zid)) do if g.kind == "boss" and g.npc > 0 then t = t + 1; if at[g.npc] then c = c + 1 end end end return c, t end
for _, zid in ipairs({ 1581, 1176, 719, 209, 717, 1337, 2100 }) do local c, t = placed(zid); check("donjon " .. zid .. " : tous ses boss sont placés", c == t and t > 0, c .. "/" .. t) end
local bfd = ns.DungeonPlan(719)
check("Profondeurs de Brassenoire : plan fait des images du jeu, entrée connue", #bfd.tiles >= 40 and bfd.e ~= nil and #bfd.ground == 0)
local kd = ns.DungeonPlan(16842)
check("Bastion Krol'dok : plan fait du terrain du jeu, sans masque", #kd.ground == 12 and kd.sol == true and kd.mask == nil and #kd.tiles == 0)
local lost = {}
for f in pairs(files) do
  local path = f:gsub("^Interface\\AddOns\\", ""):gsub("\\", "/")
  local h = io.open(path .. ".blp", "rb") or io.open(path .. ".tga", "rb")
  if h then h:close() else lost[#lost + 1] = path end
end
check("images et masques présents dans l'addon", #lost == 0 and next(files) ~= nil, table.concat(lost, " "))

-- Page
ns:ShowHub("instances")
local hub = WFOHubFrame
local function tab(label) for _, b in ipairs(hub.tools or {}) do if b:IsShown() and b.label and tostring(b.label:GetText()):find(label, 1, true) == 1 then return b end end end
-- (ce donjon a un trajet, test_donjon_trajet.lua : éteint ici, le plan montre les numéros d'ordre des boss)
ns.db.instMap = { route = false }
hub.instSel, hub.instTab, hub.instBoss = 9020172, "map", false; ns:ShowHub("instances")
local m = hub.instView.carte
local function shown() local t = {} for _, p in ipairs(m.pins) do if p:IsShown() and p.npc then t[p.npc] = p end end return t end
check("Stratholme, côté des morts : la carte est affichée", m and m:IsShown() and hub.instTab == "map")
local pins = shown()
check("le baron Vaillefendre y est, avec son nom", pins[10440] and pins[10440].title == ns.NpcName(10440), pins[10440] and pins[10440].title)
local close = {}
for a, p in pairs(pins) do for b, q in pairs(pins) do if a < b and math.sqrt((p.sx - q.sx) ^ 2 + (p.sy - q.sy) ^ 2) < 34 then close[#close + 1] = a .. "/" .. b end end end
check("aucun portrait n'en couvre un autre", #close == 0, table.concat(close, " "))
-- Zoom borné, retour au plan entier
local wheel = m.vp:GetScript("OnMouseWheel")
for _ = 1, 30 do wheel(m.vp, 1) end
check("zoom borné à 6", m.zoom == 6, m.zoom)
for _ = 1, 40 do wheel(m.vp, -1) end
check("dézoom : le plan entier, centré", m.zoom == 1 and m.ox == 0 and m.oy == 0, m.zoom)
-- Boss vaincu
ns._InstMapKill(10440)
check("boss vaincu : barré tout de suite", pins[10440].dead:IsShown() and pins[10440].killed == true)
-- Clic : la page du boss et son butin
pins[10440]:GetScript("OnClick")(pins[10440])
check("clic sur un boss : sa page de butin", hub.instTab == "boss" and hub.instBoss == 10440 and hub.instSel == 9020172, tostring(hub.instTab) .. " " .. tostring(hub.instBoss))
check("la carte n'est plus derrière", not m:IsShown())
-- (28/12/2026, « la carte du donjon avec un maximum d'infos et d'options ») numéros d'ordre, réglages du plan, infobulle
-- plus complète, boss survolé en 3D
hub.instSel, hub.instTab, hub.instBoss = 9020172, "map", false; ns.db.instMap = { route = false }; ns:ShowHub("instances")
pins = shown()
local ranks, seen, okRank = {}, {}, true
for _, p in pairs(pins) do ranks[#ranks + 1] = p.rank; if seen[p.rank] or p.rank < 1 or not p.num._shown or tostring(p.num._text) ~= tostring(p.rank) then okRank = false end; seen[p.rank] = true end
check("chaque boss porte son numéro d'ordre, tous différents", okRank and #ranks >= 5, #ranks)
local function chip(k) for _, c in ipairs(m.chips) do if c.key == k then return c end end end
check("trois réglages : noms et ordre allumés, « pour moi » éteint", #m.chips == 4 and chip("names").active and chip("order").active and not chip("mine").active)
check("« Trajet » éteint : pas de barre d'étape", chip("route"):IsShown() and not chip("route").active and not m.bar:IsShown() and m.route == false)
chip("order")._scripts.OnClick(chip("order"))
check("« Ordre » éteint : plus de numéros, gardé pour le compte", ns.db.instMap.order == false and not pins[10440].num._shown and not chip("order").active)
chip("names")._scripts.OnClick(chip("names"))
local named = 0
for _, p in pairs(pins) do if p.name._shown then named = named + 1 end end
check("« Noms » éteint : aucun nom écrit", named == 0, named)
pins[10440]._scripts.OnEnter(pins[10440])
check("… le nom revient au survol, et le boss paraît en 3D", pins[10440].name._shown and m.stage._shown and m.stage.npc == 10440)
pins[10440]._scripts.OnLeave(pins[10440])
check("… survol fini : la 3D et le nom s'effacent", not m.stage._shown and not pins[10440].name._shown)
for _, p in ipairs(m.pins) do p.SetAlpha = function(self, a) rawset(self, "_alpha", a) end end -- (le faux jeu ne garde pas la transparence)
chip("mine")._scripts.OnClick(chip("mine"))
local dim, full = 0, 0
for _, p in pairs(pins) do if p.ups == 0 then dim = dim + ((rawget(p, "_alpha") or 1) < 0.5 and 1 or 0) else full = full + 1 end end
local noUps = 0
for _, p in pairs(pins) do if p.ups == 0 then noUps = noUps + 1 end end
check("« Pour moi » : les boss sans amélioration sont estompés", ns.db.instMap.mine == true and dim == noUps, dim .. " / " .. noUps)
ns.db.boss3d = false
pins[10440]._scripts.OnEnter(pins[10440])
check("3D coupée : pas de modèle au survol", not m.stage._shown)
pins[10440]._scripts.OnLeave(pins[10440])
ns.db.boss3d, ns.db.instMap = nil, nil
-- Donjon suivant : autre plan ; donjon sans plan : pas d'onglet, les boss à la place
hub.instSel, hub.instTab = 2437, "map"; ns:ShowHub("instances")
check("Gouffre de Ragefeu : ses 4 boss seulement", (function() local c = 0 for _ in pairs(shown()) do c = c + 1 end return c == 4 end)())
hub.instSel, hub.instTab = 16842, "map"; ns:ShowHub("instances")
local grounds = 0
for _, r in ipairs(m.tex) do if r.t._shown then grounds = grounds + 1 end end
check("Bastion Krol'dok : ses 12 carrés de terrain dessinés, les boss sans place annoncés", m:IsShown() and grounds == 12 and #m.far >= 5 and next(shown()) == nil, grounds .. " " .. #m.far)
hub.instSel, hub.instTab = 2717, "map"; ns:ShowHub("instances")
check("raid sans plan : ses boss, sans carte", hub.instTab == "boss" and not m:IsShown() and ns.DungeonPlan(2717) == nil)
for zid in pairs(ns.DONJON_CARTES) do hub.instSel, hub.instTab = zid, "map"; local ok, e = pcall(ns.ShowHub, ns, "instances"); if not ok then check("carte de " .. zid, false, e) end end
print(fails == 0 and "CARTE DES DONJONS OK" or ("ÉCHEC : " .. fails)); if fails > 0 then os.exit(1) end
