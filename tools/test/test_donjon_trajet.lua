-- Donjon étape par étape (30/12/2026) : données du trajet, étape en cours, plan (passages, barre, boutons, boss vaincu)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Données : chaque passage tient à un boss de la fiche et du trajet relevé, tombe dans le plan, a ses deux langues
local bad, count = {}, 0
for zid, steps in pairs(ns.DUNGEON_STEPS) do
  local plan, has, path = ns.DungeonPlan(zid), {}, {}
  for _, g in ipairs(ns:InstanceContent(zid)) do if g.kind == "boss" then has[g.npc] = true end end
  for _, npc in ipairs(ns.BOSS_PATH[zid] or {}) do path[npc] = true end
  if not plan then bad[#bad + 1] = zid .. " sans plan" end
  for i, s in ipairs(steps) do
    count = count + 1
    local where = zid .. "#" .. i
    local anchor = s.before or s.after
    if (s.before and s.after) or not anchor then bad[#bad + 1] = where .. " : before ou after, un seul" end
    if anchor and not (has[anchor] and (path[anchor] or not ns.BOSS_PATH[zid])) then bad[#bad + 1] = where .. " : boss " .. tostring(anchor) .. " absent de la fiche ou du trajet" end
    if not ns.DUNGEON_STEP_KINDS[s.kind] then bad[#bad + 1] = where .. " : sorte inconnue" end
    if plan and not (s.x >= plan.b[1] and s.x <= plan.b[3] and s.y >= plan.b[2] and s.y <= plan.b[4]) then bad[#bad + 1] = where .. " : hors du plan" end
    for _, k in ipairs({ "fr", "en", "dfr", "den" }) do if type(s[k]) ~= "string" or s[k] == "" then bad[#bad + 1] = where .. " : texte " .. k end end
    if s.item and not (ns.ITEM_NAMES_ALL and true or true) then bad[#bad + 1] = where end
  end
end
check("quinze donjons, chaque passage ancré, placé et écrit en deux langues", count == 33 and #bad == 0, count .. " · " .. table.concat(bad, " ; "))
-- Aucun autre addon cité dans ce que lit le joueur
local named = false
for _, steps in pairs(ns.DUNGEON_STEPS) do for _, s in ipairs(steps) do
  for _, k in ipairs({ "fr", "en", "dfr", "den" }) do if s[k]:lower():find("easywow") or s[k]:lower():find("atlas") then named = true end end
end end
check("aucun autre addon cité", not named)

-- Le trajet des Mortemines : boss dans l'ordre de la fiche, passages à leur place
local function bossesOf(zid) local t = {} for _, g in ipairs(ns:InstanceContent(zid)) do if g.kind == "boss" and g.npc > 0 then t[#t + 1] = g end end return t end
local dm = bossesOf(1581)
local route = ns.DungeonRoute(1581, dm)
local function at(route, pred) for i, r in ipairs(route) do if pred(r) then return i end end end
local iRhahk, iSneed, iGilnid = at(route, function(r) return r.boss == 644 end), at(route, function(r) return r.boss == 643 end), at(route, function(r) return r.boss == 1763 end)
check("Mortemines : autant d'étapes que de boss et de passages", #route == #dm + 5, #route .. " / " .. #dm)
check("la porte de l'usine suit Rhahk'Zor", route[iRhahk + 1].step and route[iRhahk + 1].step.en == "Factory door")
check("la porte du mât suit Sneed", route[iSneed + 1].step and route[iSneed + 1].step.en == "Mast room door")
check("après Gilnid : la porte, la poudre, puis le canon", route[iGilnid + 1].step.en == "Foundry door" and route[iGilnid + 2].step.item == 5397 and route[iGilnid + 3].step.en == "Cannon")
local zf = ns.DungeonRoute(1176, bossesOf(1176))
local iGong, iGahz = at(zf, function(r) return r.step and r.step.item == 9240 end), at(zf, function(r) return r.boss == 7273 end)
check("Zul'Farrak : le gong juste avant Gahz'rilla", iGong and iGahz == iGong + 1)
local iDoor, iChief, iBly = at(zf, function(r) return r.step and r.step.en == "The chief's door" end), at(zf, function(r) return r.boss == 7267 end), at(zf, function(r) return r.boss == 7604 end)
check("Zul'Farrak : la porte du chef après le sergent Bly, juste avant le chef", iDoor and iChief == iDoor + 1 and iBly < iDoor)
local ul = ns.DungeonRoute(1337, bossesOf(1337))
local iKeep, iArch, iVault = at(ul, function(r) return r.boss == 4857 end), at(ul, function(r) return r.boss == 2748 end), at(ul, function(r) return r.step and r.step.en == "The vault" end)
check("Uldaman : les gardiens de pierre avant Archaedas, la chambre forte après", iKeep and iArch and iKeep < iArch and iVault == iArch + 1, tostring(iKeep) .. " " .. tostring(iArch))
check("donjon sans trajet relevé : rien", ns.DungeonRoute(721, bossesOf(721)) == nil and not ns.DungeonHasRoute(721) and ns.DungeonHasRoute(1581))
-- Un passage dont le boss n'est pas dans la liste n'est pas montré
local few = {}
for _, g in ipairs(dm) do if g.npc ~= 1763 then few[#few + 1] = g end end
check("boss absent de la fiche : ses passages ne sont pas montrés", #ns.DungeonRoute(1581, few) == #few + 2)

-- L'étape en cours
local dead = {}
local killed = function(npc) return dead[npc] == true end
check("rien de tombé : étape 1", ns.RouteStepAfterKills(route, killed) == 1 and ns.RouteStep(1581, route, killed) == 1)
dead[644] = true
check("Rhahk'Zor tombé : l'étape en cours est la porte de l'usine", ns.RouteStep(1581, route, killed) == iRhahk + 1)
check("« Étape suivante » puis « Étape d'avant »", ns.RouteStep(1581, route, killed, 1) == iRhahk + 2 and ns.RouteStep(1581, route, killed, -1) == iRhahk + 1)
check("« Étape d'avant » : jamais avant la première", (function() local v for _ = 1, 40 do v = ns.RouteStep(1581, route, killed, -1) end return v end)() == 1)
dead[643] = true
check("un boss plus loin tombe : l'étape repart de lui", ns.RouteStep(1581, route, killed) == iSneed + 1)
check("revenu en arrière à la main, sans nouveau boss : on y reste", ns.RouteStep(1581, route, killed, -1) == iSneed and ns.RouteStep(1581, route, killed) == iSneed)
check("« Étape suivante » : jamais après la fin", (function() local v for _ = 1, 60 do v = ns.RouteStep(1581, route, killed, 1) end return v end)() == #route + 1)
dead = {}
check("nouvelle course (plus aucun boss tombé) : retour au début", ns.RouteStep(1581, route, killed) == 1)
check("clic sur une étape : elle devient l'étape en cours", ns.RouteStep(1581, route, killed, nil, 7) == 7)
ns.RouteStep(1581, route, killed, nil, 1)

-- Le plan
ns._DungeonKilled = function(npc) return dead[npc] == true end
ns:ShowHub("instances")
local hub = WFOHubFrame
hub.instSel, hub.instTab, hub.instBoss = 1581, "map", false; ns:ShowHub("instances")
local m = hub.instView.carte
local function pinsNow() local boss, step = {}, {} for _, p in ipairs(m.pins) do if p:IsShown() then if p.npc then boss[p.npc] = p elseif p.step then step[p.step.en] = p end end end return boss, step end
local function chip(k) for _, c in ipairs(m.chips) do if c.key == k then return c end end end
local boss, step = pinsNow()
check("Mortemines : le réglage « Trajet » est là, allumé, et la barre d'étape aussi", chip("route"):IsShown() and chip("route").active and m.bar:IsShown())
check("les cinq passages sont sur le plan", step["Factory door"] and step["Mast room door"] and step["Foundry door"] and step["Gunpowder"] and step["Cannon"] and true)
check("chaque étape porte son rang dans le trajet", tostring(boss[644].num._text) == tostring(iRhahk) and tostring(step["Factory door"].num._text) == tostring(iRhahk + 1) and tostring(boss[639].num._text) == tostring(#route))
local first = route[1]
check("barre : étape 1, le premier boss", tostring(m.bar.title._text):find("Étape 1 / " .. #route, 1, true) ~= nil and tostring(m.bar.title._text):find(first.name, 1, true) ~= nil, m.bar.title._text)
check("l'étape en cours est mise en avant, elle seule", boss[first.boss].current and boss[first.boss].glow:IsShown() and not boss[644].glow:IsShown() == (first.boss ~= 644))
-- Un boss tombe : le plan avance tout seul
dead[644] = true; ns._InstMapKill(644)
boss, step = pinsNow()
check("Rhahk'Zor tombe : la porte de l'usine devient l'étape en cours", m.curAt == iRhahk + 1 and step["Factory door"].current and step["Factory door"].glow:IsShown() and not boss[644].current)
check("barre : le passage et quoi faire", tostring(m.bar.title._text):find("Porte de l'usine", 1, true) ~= nil and tostring(m.bar.detail._text) == "Elle s'ouvre à la mort de Rhahk'Zor.", m.bar.detail._text)
check("un trait relie l'étape d'avant à l'étape en cours", m.line and m.line:IsShown())
-- Boutons
for _, p in ipairs(m.pins) do p.SetAlpha = function(s, v) s._alpha = v end end -- (le faux jeu ne retient pas la transparence)
m.bar.next._scripts.OnClick(m.bar.next); boss, step = pinsNow()
check("« Étape suivante » : le passage d'avant est estompé", m.curAt == iRhahk + 2 and step["Factory door"]._alpha == 0.5 and step["Cannon"]._alpha == 1, m.curAt)
m.bar.prev._scripts.OnClick(m.bar.prev); m.bar.prev._scripts.OnClick(m.bar.prev); boss, step = pinsNow()
check("« Étape d'avant », deux fois : de retour sur Rhahk'Zor", m.curAt == iRhahk and boss[644].current, m.curAt)
-- Clic sur un passage : il devient l'étape en cours
step["Cannon"]:GetScript("OnClick")(step["Cannon"]); boss, step = pinsNow()
check("clic sur le canon : étape en cours", step["Cannon"].current and tostring(m.bar.title._text):find("Canon", 1, true) ~= nil)
-- Survol d'un passage : sa sorte, quoi faire, son rang
local tip = ""
GameTooltip.AddLine = function(_, t) tip = tip .. " | " .. tostring(t) end
step["Cannon"]:GetScript("OnEnter")(step["Cannon"])
GameTooltip.AddLine = nil
check("survol : « À utiliser », quoi faire, « Étape n sur m »", tip:find("À utiliser", 1, true) and tip:find("la porte des quais saute", 1, true) and tip:find("Étape " .. (iGilnid + 3) .. " sur " .. #route, 1, true) and true, tip)
step["Cannon"]:GetScript("OnLeave")(step["Cannon"])
-- Réglage « Trajet » éteint : le plan d'avant (numéros d'ordre des boss, pas de passages, pas de barre)
chip("route")._scripts.OnClick(chip("route")); boss, step = pinsNow()
check("« Trajet » éteint : ni passages, ni barre, ni trait ; les boss gardent leur numéro d'ordre", next(step) == nil and not m.bar:IsShown() and not m.line:IsShown() and tostring(boss[644].num._text) == tostring(boss[644].rank) and ns.db.instMap.route == false)
chip("route")._scripts.OnClick(chip("route")); boss, step = pinsNow()
check("rallumé : tout revient", step["Cannon"] ~= nil and m.bar:IsShown())
-- Fin du trajet
for _ = 1, 40 do m.bar.next._scripts.OnClick(m.bar.next) end
check("fin du trajet : dit, sans erreur", m.curAt == #route + 1 and tostring(m.bar.title._text) == "Fin du trajet", m.bar.title._text)
-- En anglais
ns.LANG = "en"; ns.RouteStep(1581, route, ns._DungeonKilled, nil, iRhahk + 1); m.again(); boss, step = pinsNow()
check("en anglais : la barre et le passage", tostring(m.bar.title._text):find("Step " .. (iRhahk + 1) .. " / " .. #route .. " · Factory door", 1, true) ~= nil and step["Factory door"].title == "Factory door", m.bar.title._text)
ns.LANG = "fr"
-- Un donjon sans trajet après un donjon qui en a : la barre et le trait s'en vont
hub.instSel = 721; ns:ShowHub("instances")
check("donjon sans trajet : plus de barre ni de trait", not m.bar:IsShown() and not (m.line and m.line:IsShown()) and not chip("route"):IsShown())
print(fails == 0 and "DONJON ÉTAPE PAR ÉTAPE OK" or ("ÉCHEC : " .. fails))
