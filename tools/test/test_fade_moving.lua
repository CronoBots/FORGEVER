-- Fenêtre transparente quand ton personnage se déplace (demandé le 10/12/2026) : à pied ou à monture, elle s'efface
-- pour suivre le jeu, même la souris dessus ; pleine à l'arrêt, en vol de taxi et sur un zeppelin ou un bateau (le
-- personnage ne bouge pas lui-même : IsPlayerMoving reste faux), et réglage pour la couper.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

local moving, taxi, mouse = false, false, false
IsPlayerMoving = function() return moving end
UnitOnTaxi = function(u) return u == "player" and taxi end

ns:ShowHub("home")
local f = WFOHubFrame
rawset(f, "SetAlpha", function(s, a) rawset(s, "_alpha", a) end)
rawset(f, "IsMouseOver", function() return mouse end)
local m = rawget(f, "moveFader")
-- Images du jeu : 20 par seconde, tant que le cadre de suivi a un OnUpdate
local function run(sec)
  for _ = 1, math.floor(sec * 20 + 0.5) do
    local u = m and m._scripts.OnUpdate
    if not u then break end
    u(m, 0.05)
  end
end
local function alpha() return rawget(f, "_alpha") or 1 end
local function near(a, b) return math.abs(a - b) < 0.01 end

check("réglage coupé au départ, gardé pour qui avait l'addon", ns.DEFAULT_OPTS and ns.DEFAULT_OPTS.fadeMoving == false and ns.opts.fadeMoving == true)
check("cadre de suivi créé avec la fenêtre", m ~= nil and m._events.PLAYER_STARTED_MOVING and m._events.PLAYER_STOPPED_MOVING)

-- À l'arrêt : pleine, et plus rien ne tourne
run(1)
check("à l'arrêt : fenêtre pleine, aucun calcul à chaque image", near(alpha(), 1) and m._scripts.OnUpdate == nil)

-- Le personnage marche (ou court à monture) : la fenêtre s'efface en un quart de seconde
moving = true; FireEvent("PLAYER_STARTED_MOVING")
run(0.1)
local mid = alpha()
run(0.4)
check("en déplacement : fenêtre transparente (" .. string.format("%.2f", alpha()) .. ")", near(alpha(), 0.35))
check("fondu progressif, pas un saut", mid < 1 and mid > 0.35)

-- Souris sur la fenêtre pendant le déplacement : elle reste transparente (demandé le 10/12/2026)
mouse = true; run(0.5)
check("souris dessus en déplacement : toujours transparente", near(alpha(), 0.35))
mouse = false; run(0.5)
check("souris partie : toujours transparente", near(alpha(), 0.35))
-- Arrêt avec la souris dessus : pleine
mouse = true; moving = false; FireEvent("PLAYER_STOPPED_MOVING"); run(1)
check("arrêt, souris dessus : pleine", near(alpha(), 1))
mouse = false; moving = true; FireEvent("PLAYER_STARTED_MOVING"); run(0.5)
check("reprise du déplacement : de nouveau transparente", near(alpha(), 0.35))

-- Arrêt : pleine, puis le suivi s'arrête
moving = false; FireEvent("PLAYER_STOPPED_MOVING")
run(1)
check("arrêt : pleine, suivi terminé", near(alpha(), 1) and m._scripts.OnUpdate == nil)

-- Vol de taxi (griffon, chauve-souris) : le jeu peut te compter en mouvement, la fenêtre reste pleine
moving, taxi = true, true; FireEvent("PLAYER_STARTED_MOVING")
run(1)
check("en vol de taxi : pleine", near(alpha(), 1))
moving, taxi = false, false; FireEvent("PLAYER_STOPPED_MOVING"); run(1)

-- Zeppelin ou bateau : le transport avance, pas ton personnage (aucun événement, IsPlayerMoving faux)
run(1)
check("en zeppelin ou en bateau : pleine", near(alpha(), 1))

-- Réglage coupé : jamais transparente
ns.opts.fadeMoving = false
moving = true; FireEvent("PLAYER_STARTED_MOVING")
run(1)
check("réglage coupé : pleine même en courant", near(alpha(), 1))
ns.opts.fadeMoving = true
run(1)
check("réglage remis : transparente en courant", near(alpha(), 0.35))

-- Personnages en 3D : le jeu ne leur passe pas la transparence de la fenêtre (capture du 11/12/2026), ils la reçoivent
-- un par un ; un personnage hors de la fenêtre n'est pas touché
moving = false; FireEvent("PLAYER_STOPPED_MOVING"); run(1)
local scene = CreateFrame("Frame", nil, f)
local armoryBg = f.armory.bg
rawset(armoryBg, "SetAlpha", function(s, a) rawset(s, "_alpha", a) end)
local actor = { SetAlpha = function(self, a) self.alpha = a end }
local model = CreateFrame("Frame", nil, f)
rawset(model, "SetModelAlpha", function(self, a) rawset(self, "_ma", a) end)
local outside = { SetAlpha = function(self, a) self.alpha = a end }
check("personnage de scène suivi", ns.Fade3D(actor, scene) == actor and ns.Fade3D(model) == model)
ns.Fade3D(outside, CreateFrame("Frame", nil, UIParent))
moving = true; FireEvent("PLAYER_STARTED_MOVING"); run(0.5)
check("en déplacement : personnages 3D transparents comme la fenêtre", near(actor.alpha or 1, 0.35) and near(rawget(model, "_ma") or 1, 0.35 ^ 1.5))
for _, h in ipairs(model._hooks.OnModelLoaded or {}) do rawset(model, "_ma", 1); h(model) end
check("modèle rechargé en déplacement : toujours transparent", near(rawget(model, "_ma"), 0.35 ^ 1.5))
rawset(model, "_ma", 1); run(0.3)
check("remis plein par le jeu sans le dire : de nouveau transparent", near(rawget(model, "_ma"), 0.35 ^ 1.5), rawget(model, "_ma"))
check("décor derrière le personnage : effacé", near(rawget(armoryBg, "_alpha") or 1, 0))
check("personnage hors de la fenêtre : pas touché", outside.alpha == nil)
local late = { SetAlpha = function(self, a) self.alpha = a end }
ns.Fade3D(late, scene)
check("personnage chargé pendant la course : transparent tout de suite", near(late.alpha or 1, 0.35))
moving = false; FireEvent("PLAYER_STOPPED_MOVING"); run(1)
check("à l'arrêt : décor plein", near(rawget(armoryBg, "_alpha"), 1))
check("à l'arrêt : personnages 3D pleins", near(actor.alpha, 1) and near(rawget(model, "_ma"), 1))
moving = true; FireEvent("PLAYER_STARTED_MOVING"); run(0.5)

-- Fenêtre fermée en pleine course : rouverte pleine
f:Hide(); for _, h in ipairs(f._hooks.OnHide or {}) do h(f) end
check("fermée : opacité remise, suivi arrêté", near(alpha(), 1) and m._scripts.OnUpdate == nil)
check("fermée : personnages 3D pleins", near(actor.alpha, 1))
moving = false

-- Réglage visible des deux côtés (Mon personnage et Guilde), avec son texte
local function settingShown(page)
  ns:ShowHub(page)
  local _, keys = SettingsShown(ns)
  return keys.fadeMoving
end
check("réglage dans Général (Mon personnage)", settingShown("settings:perso") ~= nil)
local row = settingShown("settings:guild")
check("réglage dans Général (Guilde)", row ~= nil)
check("libellé et explication", row and row.label == "Fenêtre transparente en déplacement" and row.tip:find("zeppelin", 1, true) ~= nil)

print(fails == 0 and "FENÊTRE EN DÉPLACEMENT OK" or ("LUA ERROR " .. fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
