-- Barre d'infos (12/12/2026) : pierre de foyer et fenêtres du jeu par boutons sécurisés (jamais en combat), ordre par
-- glisser, spécialisation, guilde au survol, usure pièce par pièce, expéditeurs du courrier, horloge 12 h, détail de
-- l'or et personnages retirés du total, recharges suivies, remise à zéro de l'expérience par heure
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 40, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
SHIFT, COMBAT = false, false
IsShiftKeyDown = function() return SHIFT end
InCombatLockdown = function() return COMBAT end
MILITARY = true
C_CVar = { GetCVar = function() return "0" end, GetCVarBool = function(k) if k == "timeMgrUseMilitaryTime" then return MILITARY end return false end, SetCVar = function() return true end }
function MockFrame:UnregisterEvent(e) self._events[e] = nil end
function MockFrame:UnregisterAllEvents() self._events = {} end
function MockFrame:SetAttribute(k, v) rawset(self, "_attr", rawget(self, "_attr") or {}); self._attr[k] = v end
function MockFrame:IsMouseOver() return false end
-- Places : chaque info de la barre à sa place (gauche, largeur) ; le reste au même endroit
function MockFrame:SetPoint(p, a, b, c, d) rawset(self, "_x", type(a) == "number" and a or (type(c) == "number" and c) or 0); return self end
function MockFrame:SetSize(w, h) rawset(self, "_w", w); rawset(self, "_h", h) end
function MockFrame:GetLeft() return rawget(self, "_x") or 0 end
function MockFrame:GetBottom() return 0 end
function MockFrame:GetWidth() return rawget(self, "_w") or 50 end
function MockFrame:GetHeight() return rawget(self, "_h") or 24 end
function MockFrame:GetEffectiveScale() return 1 end
function MockFrame:GetStringWidth() return 40 end
CURSOR_X = 0
GetCursorPosition = function() return CURSOR_X, 0 end
local TICKS = {}
C_Timer.NewTicker = function(d, fn) local t = { on = true, fn = fn }; function t:Cancel() self.on = false end; TICKS[#TICKS + 1] = t; return t end
local function pass(s)
  local stop = NOW + s
  while true do
    local best
    for i, t in ipairs(TIMERS) do if t.t <= stop and (not best or t.t < TIMERS[best].t) then best = i end end
    if not best then break end
    local t = table.remove(TIMERS, best)
    NOW = math.max(NOW, t.t); t.fn()
  end
  NOW = stop
end
-- Jeu : or, usure, guilde, courrier, recharges, pierre de foyer
MONEY = 12345
GetMoney = function() return MONEY end
UnitXP, UnitXPMax, GetXPExhaustion = function() return XP or 250 end, function() return 1000 end, function() return 500 end
GetMaxPlayerLevel = function() return 60 end
GetGameTime = function() return 21, 5 end
GetMinimapZoneText, GetZoneText = function() return "La Croisée" end, function() return "Les Tarides" end
GetNetStats = function() return 0, 0, 30, 45 end
GetFramerate = function() return 60 end
DURA = { [1] = { 80, 100 }, [5] = { 30, 100 }, [16] = { 10, 100 } }
GetInventoryItemDurability = function(s) local d = DURA[s]; if d then return d[1], d[2] end end
GetInventoryItemLink = function(_, s) return "|Hitem:" .. s .. "|h[Pièce " .. s .. "]|h" end
GetNumGuildMembers = function() return #GUILD_ROSTER, 2 end
HasNewMail = function() return true end
GetLatestThreeSenders = function() return "Thrall", "Jaina" end
GetBindLocation = function() return "Orgrimmar" end
C_Container.GetItemCooldown = function() return 0, 0 end
CharacterMicroButton = CreateFrame("Button", "CharacterMicroButton"); CharacterMicroButton.Click = function() end
QuestLogMicroButton = CreateFrame("Button", "QuestLogMicroButton"); QuestLogMicroButton.Click = function() end
RAID_CLASS_COLORS = { HUNTER = { r = 0.67, g = 0.83, b = 0.45 }, PRIEST = { r = 1, g = 1, b = 1 }, MAGE = { r = 0.25, g = 0.78, b = 0.92 } }

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); pass(20)
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function plain(x) return (tostring(x):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local items = {}
for _, d in ipairs(ns._InfoBarItems) do items[d.key] = d end
-- Infobulle lue ligne à ligne
local LINES
GameTooltip.AddLine = function(_, t) LINES[#LINES + 1] = plain(t) end
GameTooltip.AddDoubleLine = function(_, a, b) LINES[#LINES + 1] = plain(a) .. " | " .. plain(b) end
local function tip(key) LINES = {}; items[key].tip(GameTooltip); return LINES end
local function has(lines, s) for _, l in ipairs(lines) do if l:find(s, 1, true) then return true end end return false end

-- Nouvelles infos : coupées au départ, montrées seulement si on les coche
for _, k in ipairs({ "spec", "w_char", "w_spells", "w_talents", "w_quests", "w_lfd", "w_social", "w_calendar" }) do
  check("info « " .. k .. " » : à cocher", items[k] ~= nil and not items[k].on)
end
check("fenêtres du jeu : seulement si leur bouton existe", items.w_char.text() == "Personnage" and items.w_spells.text() == nil)

-- Barre allumée, pierre de foyer et fiche du personnage cochées
for _, k in ipairs({ "hearth", "w_char", "w_quests", "spec", "xph" }) do ns.db.toolBar = ns.db.toolBar or { items = {} }; ns.db.toolBar.items = ns.db.toolBar.items or {}; ns.db.toolBar.items[k] = true end
ns.ConfortItemCount = function(id) return id == 6948 and 1 or 0 end
ns:SetConfort("infoBar", true); pass(1)
local bar, folded, texts = ns._InfoBar()
check("pierre de foyer prête", texts.hearth == "Prête", texts.hearth)
local sec = ns._InfoBarSecure()
local h = sec.hearth
check("pierre de foyer : bouton sécurisé qui utilise la pierre", h and h:IsShown() and h._attr and h._attr.type1 == "item" and h._attr.item1 == "item:6948")
check("… posé sur l'écran, pas sur la barre, à la place de l'info", h and h:GetParent() == UIParent and h:GetLeft() == bar.btn.hearth:GetLeft())
check("fiche du personnage : clic du bouton du jeu", sec.w_char and sec.w_char._attr.type1 == "click" and sec.w_char._attr.clickbutton1 == CharacterMicroButton)
check("usure : la fiche du personnage au clic", sec.durability and sec.durability._attr.clickbutton1 == CharacterMicroButton)
check("le clic droit reste celui de la barre", sec.hearth._attr.type2 == nil and type(sec.hearth._scripts.PostClick) == "function")
-- En combat : rien ne bouge ni ne se crée
COMBAT = true
ns.db.toolBar.items.w_quests = false; ns.db.toolBar.items.hearth = false
ns:SetConfort("infoBarScale", 110); pass(1)
check("en combat : les boutons sécurisés restent", sec.hearth:IsShown() and sec.w_quests:IsShown())
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED")
check("après le combat : ceux qui ne servent plus partent", not sec.hearth:IsShown() and not sec.w_quests:IsShown() and sec.w_char:IsShown())
ns.db.toolBar.items.hearth = true; ns:SetConfort("infoBarScale", 100); pass(1)

-- Ordre par glisser (Maj + glisser une info)
local order = ns._InfoBarOrder()
check("ordre de départ : celui de la liste", order[1] == "gold" and order[2] == "bags")
check("déplacer « lieu » avant « or »", ns._InfoBarMove("zone", "gold") and ns._InfoBarOrder()[1] == "zone" and ns._InfoBarOrder()[2] == "gold")
check("ordre gardé dans la sauvegarde", ns.db.toolBar.order[1] == "zone")
local zx, gx = bar.btn.zone:GetLeft(), bar.btn.gold:GetLeft()
check("la barre suit l'ordre", zx < gx, zx .. " " .. gx)
-- Glisser avec la souris : le curseur après la dernière info
local cell = bar.btn.zone
SHIFT = true
cell._scripts.OnDragStart(cell)
check("trait doré pendant le glisser", bar.marker:IsShown())
CURSOR_X = 5000
cell._scripts.OnUpdate(cell)
cell._scripts.OnDragStop(cell)
SHIFT = false
order = ns._InfoBarOrder()
local last
for _, k in ipairs(order) do if bar.btn[k] and bar.btn[k]:IsShown() then last = k end end
check("déposée à la fin", last == "zone" and not bar.marker:IsShown(), last)
-- Sans Maj : la barre se déplace, l'ordre ne change pas
local before = table.concat(ns._InfoBarOrder(), ",")
cell._scripts.OnDragStart(cell); cell._scripts.OnDragStop(cell)
check("sans Maj : l'ordre ne change pas", table.concat(ns._InfoBarOrder(), ",") == before)
-- Une info ajoutée plus tard prend place après sa voisine
ns.db.toolBar.order = { "bags", "gold" }; ns._InfoBarMove("bags", "gold");
order = ns._InfoBarOrder()
check("infos absentes de l'ordre gardé : rangées après leur voisine", order[1] == "bags" and order[2] == "gold" and order[3] == "durability", table.concat(order, ","))

-- Ordre dans la fenêtre de choix : flèches monter / descendre (demandé le 18/12/2026 : « barre personnalisable »)
ns:ShowInfoBarChoice()
local cw = FORGEVERInfoBarChoice
local function rowOf(key) for _, r in ipairs(cw.rows) do if r:IsShown() and r.x and r.x.key == key then return r end end end
local o = ns._InfoBarOrder()
local r1, r2 = rowOf(o[1]), rowOf(o[2])
check("flèches dans la liste : la première ne monte pas, les autres oui", r1 and r1.up:IsShown() and r1.up.disabled and not r2.up.disabled)
r2.up._scripts.OnClick(r2.up)
local o2 = ns._InfoBarOrder()
local b1, b2 = bar.btn[o2[1]], bar.btn[o2[2]]
check("monter : la deuxième info passe en tête, la barre suit", o2[1] == o[2] and o2[2] == o[1] and (not (b1 and b2 and b1:IsShown() and b2:IsShown()) or b1:GetLeft() < b2:GetLeft()), table.concat(o2, ","))
rowOf(o2[1]).down._scripts.OnClick(rowOf(o2[1]).down)
check("descendre : elle reprend sa place", ns._InfoBarOrder()[1] == o[1] and ns._InfoBarOrder()[2] == o[2])
local n = #ns._InfoBarOrder(); local lastKey = ns._InfoBarOrder()[n]
check("la dernière ne descend pas", ns._InfoBarStep(lastKey, 1) == nil and ns._InfoBarOrder()[n] == lastKey)
cw:Hide()

-- Spécialisation
ns.SpecState = function() return { short = "Givre", auto = true, split = "0 / 0 / 31" } end
local menu
ns.OpenSpecMenu = function(_, anchor) menu = anchor end
check("spécialisation montrée", items.spec.text() == "Givre")
check("… ses points au survol", has(tip("spec"), "0 / 0 / 31"))
items.spec.click("ancre")
check("… clic : le menu des spés", menu == "ancre")

-- Guilde au survol : les membres en ligne
local g = tip("guild")
check("guilde : membres en ligne, niveau et zone", has(g, "Drakotan (60) | Orgrimmar") and has(g, "Thrallia (60)") and not has(g, "Petithrall"))

-- Usure pièce par pièce, la plus usée d'abord
local u = tip("durability")
check("usure : chaque pièce, la plus usée d'abord", u[1]:find("[Pièce 16]|h | 10 %", 1, true) and u[2]:find("[Pièce 5]|h | 30 %", 1, true) and u[3]:find("[Pièce 1]|h | 80 %", 1, true), table.concat(u, " ; "))

-- Courrier : ses expéditeurs
local m = tip("mail")
check("courrier : les derniers expéditeurs", has(m, "Thrall") and has(m, "Jaina"))

-- Horloge 12 h
local t = tip("time")
check("heure du royaume sur 24 h au départ", has(t, "21:05"))
ns:SetConfort("infoBarClock", "12")
t = tip("time")
check("12 h : 9:05 PM", has(t, "9:05 PM"), table.concat(t, " ; "))
check("12 h : l'heure de la barre aussi", items.time.text():match("^%d+:%d%d [AP]M$") ~= nil, items.time.text())
ns:SetConfort("infoBarClock", "game"); MILITARY = false
check("comme l'horloge du jeu (12 h)", tip("time")[1]:find("PM", 1, true) ~= nil)
MILITARY = true
check("comme l'horloge du jeu (24 h)", has(tip("time"), "21:05"))
ns:SetConfort("infoBarClock", "24")

-- Or : détail au clic, personnage retiré du total
ns.db.inv = { [ns.charKey] = { money = MONEY, class = "MAGE" }, ["Thrallia Fleur-Hurlesang"] = { money = 50000, class = "PRIEST" }, ["Reroll-Hurlesang"] = { money = 100, class = "HUNTER" } }
local gt = tip("gold")
check("or : total de tes personnages", has(gt, "Tous tes personnages | " .. ns.MoneyText(62445)), table.concat(gt, " ; "))
items.gold.click()
local w = FORGEVERGoldDetail
check("clic sur l'or : le détail par personnage", w and w:IsShown() and w.rows[1]:IsShown() and w.rows[1].x.name == "Thrallia Fleur")
w.rows[1]._scripts.OnClick(w.rows[1])
check("décocher : retiré du total", ns.db.goldSkip["Thrallia Fleur-Hurlesang"] == true and has(tip("gold"), "Tous tes personnages | " .. ns.MoneyText(12445)))
check("… et de la liste de l'infobulle", not has(tip("gold"), "Thrallia Fleur"))
w.rows[1]._scripts.OnClick(w.rows[1])
check("recocher : de nouveau compté", ns.db.goldSkip["Thrallia Fleur-Hurlesang"] == nil)

-- Recharges suivies
ns.AllCooldowns = function() return { { mine = true, who = "Drakotan", key = "arcanite", label = "Transmutation", e = time() - 10 },
  { mine = true, who = "Drakotan", key = "cloth", label = "Étoffe lunaire", e = time() + 3600 } } end
check("recharges : 1 prête", plain(items.cooldowns.text()) == "1 prête", items.cooldowns.text())
check("recharges : un bouton « Choisir… » dans le choix des infos", type(items.cooldowns.setup) == "function")
items.cooldowns.setup()
local cw = FORGEVERInfoBarCooldowns
check("fenêtre des recharges suivies", cw and cw:IsShown() and cw.rows[2] and cw.rows[2]:IsShown())
for _, r in ipairs(cw.rows) do if r:IsShown() and r.x.key == "arcanite" then r._scripts.OnClick(r) end end
check("transmutation décochée : plus comptée", ns.db.cdOff and ns.db.cdOff.arcanite == true and not ns.CooldownAnnounced("arcanite") and items.cooldowns.text() ~= nil and not plain(items.cooldowns.text()):find("prête"))

-- Expérience par heure : remise à zéro
XP = 250; NOW = NOW + 10; FireEvent("PLAYER_XP_UPDATE")
XP = 650; NOW = NOW + 120; FireEvent("PLAYER_XP_UPDATE")
check("expérience par heure comptée", items.xph.text() ~= nil)
SCREEN = {}
items.xph.click()
check("clic : le compte repart de zéro", items.xph.text() == nil and SCREEN[1] and SCREEN[1]:find("zéro", 1, true))
NOW = NOW + 120; XP = 700; FireEvent("PLAYER_XP_UPDATE")
check("… puis compte de nouveau", items.xph.text() ~= nil and items.xph.text():find("1 500", 1, true) ~= nil or items.xph.text():find("1500", 1, true) ~= nil, items.xph.text())

-- Infobulles de toutes les infos sans erreur, même sur le bouton sécurisé
for _, b in pairs(bar.btn) do b._scripts.OnEnter(b); b._scripts.OnLeave(b) end
for _, o in pairs(sec) do o._scripts.OnEnter(o); o._scripts.OnLeave(o) end
check("infobulles sans erreur", true)
-- Barre coupée : les boutons sécurisés partent (hors combat)
ns:SetConfort("infoBar", false); pass(1)
local any = false
for _, o in pairs(sec) do if o:IsShown() then any = true end end
check("barre coupée : plus de bouton sécurisé", not any)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
print("BARRE D'INFOS OK")
