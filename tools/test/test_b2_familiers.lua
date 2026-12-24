-- Lot B2 : familiers du chasseur. Carte de la bête qui enseigne : « Cibler » (bouton sécurisé du jeu, ton clic, hors
-- combat, sans crâne) et « Ignorer cette technique » ; fenêtre « Dressage des bêtes » lue (rangs connus) ; écurie lue
-- avec le niveau de chaque familier ; page Familiers : tes familiers, recherche d'une bête par nom ou par zone, repère
-- et carte d'un clic.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 40, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
function MockFrame:SetAttribute(k, v) rawset(self, "_attr", rawget(self, "_attr") or {}); self._attr[k] = v end
function MockFrame:IsMouseOver() return MOUSE or false end
function MockFrame:GetLeft() return 100 end
function MockFrame:GetBottom() return 100 end
function MockFrame:GetWidth() return 80 end
function MockFrame:GetHeight() return 20 end
function MockFrame:GetEffectiveScale() return 1 end
local SPELLS = { [17254] = "Morsure", [17262] = "Morsure", [17263] = "Morsure", [1853] = "Grondement", [14922] = "Grondement", [5149] = "Dressage des bêtes" }
C_Spell = C_Spell or {}
C_Spell.GetSpellName = function(id) return SPELLS[id] end
UNITS = { player = { level = 40 } }
UnitLevel = function(u) return UNITS[u] and UNITS[u].level or 0 end
UnitGUID = function(u) return UNITS[u] and UNITS[u].guid end
UnitName = function(u) if u == "player" then return PLAYER.name end return UNITS[u] and UNITS[u].name end
UnitExists = function(u) return UNITS[u] ~= nil end
UnitIsDead = function() return false end
UnitCreatureFamily = function(u) return UNITS[u] and UNITS[u].family end
IsInInstance = function() return false end
local MARKS = 0
SetRaidTarget = function() MARKS = MARKS + 1 end
GetRaidTargetIndex = function() return nil end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local notices = {}
ns.Notice = function(t) notices[#notices + 1] = tostring(t) end
ns.TrainerKnown = function() return false end
ns:SetConfort("petTeach", true); RunTimers()

-- Carte : Cibler et Ignorer
ns.PET_TEACHERS[999001] = "1:2"
UNITS.pet = { family = "Loup", name = "Croc", level = 38 }
UNITS.target = { guid = "Creature-0-4440-1-30-999001-0000123456", level = 20, name = "Loup gris" }
-- Morsure 2 alors qu'un meilleur rang est possible à ce niveau : pas d'alerte (23/12/2026)
FireEvent("PLAYER_TARGET_CHANGED")
check("rang dépassé à ton niveau : pas d'alerte", not (ns._PetTeachCard() and ns._PetTeachCard():IsShown()))
ns.PetTopRank = function() return 2 end
FireEvent("PLAYER_TARGET_CHANGED")
local card = ns._PetTeachCard()
check("carte : la bête et sa technique", card and card:IsShown() and card.title:GetText() == "Loup gris enseigne Morsure (rang 2)", card and card.title:GetText())
check("carte : boutons Cibler et Ignorer", card.target and card.ignore and card.target:GetText() == "Cibler" and card.ignore:GetText() == "Ignorer cette technique")
card.target._scripts.OnEnter(card.target)
local sb = ns._TargetButton()
check("Cibler : bouton sécurisé du jeu posé dessus, macro /targetexact", sb and sb:IsShown() and sb._attr and sb._attr.macrotext1 == "/targetexact Loup gris\n/cleartarget [dead]", sb and sb._attr and sb._attr.macrotext1)
sb._scripts.PostClick(sb, "LeftButton")
check("Cibler : pas de crâne sur la bête", MARKS == 0, MARKS)
-- La carte reste tant que la souris est dessus
MOUSE = true; NOW = NOW + 11; RunTimers()
check("souris sur la carte : elle reste", card:IsShown())
MOUSE = false; RunTimers()
check("souris partie : la carte s'en va", not card:IsShown())
-- En combat, le bouton du jeu n'est pas posé : un mot à l'écran
card:Show(); notices = {}
InCombatLockdown = function() return true end
card.target._scripts.OnEnter(card.target)
card.target._scripts.OnClick(card.target)
check("Cibler en combat : un mot à l'écran", #notices == 1)
InCombatLockdown = function() return false end
card:Show(); notices = {}
card.ignore._scripts.OnClick(card.ignore)
check("Ignorer : Morsure sans alerte", ns.PetAlertIgnored("Bite") == true and not card:IsShown())
check("Ignorer : un mot à l'écran qui dit où la remettre", notices[1] and notices[1]:find("Familiers", 1, true), notices[1])
NOW = NOW + 2000; ns:SetConfort("petTeachLower", true)
FireEvent("PLAYER_TARGET_CHANGED")
check("technique ignorée par toi : plus d'alerte, même avec tous les rangs", not card:IsShown())
ns.SetPetAlertIgnored("Bite", false); ns:SetConfort("petTeachLower", false)
NOW = NOW + 2000; FireEvent("PLAYER_TARGET_CHANGED")
check("remise depuis la page : l'alerte revient", card:IsShown())
card:Hide()

-- Fenêtre « Dressage des bêtes » ouverte par le joueur : rangs connus
local CRAFTS = { { "Techniques", "", "header" }, { "Morsure", "Rang 3", "used" }, { "Grondement", "Rang 2", "used" } }
GetCraftDisplaySkillLine = function() return "Dressage des bêtes", 0, 0 end
GetNumCrafts = function() return #CRAFTS end
GetCraftInfo = function(i) local c = CRAFTS[i]; return c[1], c[2], c[3] end
check("avant : Morsure 3 inconnue", not ns.PetSpellKnown(17263))
FireEvent("CRAFT_SHOW")
check("dressage lu : Morsure rang 3 connue", ns.PetSpellKnown(17263) == true)
check("dressage lu : Grondement rang 2 connu", ns.PetSpellKnown(14922) == true)
check("rang absent de la fenêtre : pas noté", not ns.PetSpellKnown(17262))
GetCraftDisplaySkillLine = function() return "Enchantement", 1, 300 end
CRAFTS[4] = { "Morsure", "Rang 2", "used" }
FireEvent("CRAFT_UPDATE")
check("autre fenêtre (enchantement) : rien lu", not ns.PetSpellKnown(17262))
GetCraftDisplaySkillLine = function() error("absente") end
FireEvent("CRAFT_SHOW")
check("fonction absente du jeu : rien ne casse", true)

-- Écurie : familiers et niveau
C_StableInfo = { GetActivePetList = function() return { { name = "Croc", level = 38, familyName = "Loup" } } end,
  GetStabledPetList = function() return { { name = "Griffe", level = 32, familyName = "Félin" } } end }
FireEvent("PET_STABLE_SHOW")
local pets = ns.PetStableList()
check("écurie lue : deux familiers", #pets == 2, #pets)
UNITS.pet.level = 39
pets = ns.PetStableList()
check("familier présent : son niveau du moment", pets[1].name == "Croc" and pets[1].level == 39 and pets[1].out, pets[1].level)
check("à l'écurie : Griffe, niveau 32", pets[2].name == "Griffe" and pets[2].level == 32 and pets[2].family == "Cat")

-- Page Familiers
C_Map.GetMapInfo = function(m) return { name = m == 1411 and "Durotar" or ("Carte " .. m) } end
local pins = {}
ns.GoTo = function(map, x, y, name, open) pins[#pins + 1] = { map = map, name = name, open = open }; return true end
local hub
local function find(pred) for _, d in ipairs(WFOHubFrame.list) do if pred(d) then return d end end end
ns._PetsView.view = "fam"; ns:ShowHub("pets"); hub = WFOHubFrame
check("page : tes familiers en tête", hub.list[1] and hub.list[1].header == "Tes familiers", hub.list[1] and hub.list[1].header)
local griffe = find(function(d) return d.title == "Griffe" end)
check("Griffe : famille et niveau", griffe and griffe.sub:find("niveau 32", 1, true) and griffe.right == "à l'écurie", griffe and griffe.sub)
local croc = find(function(d) return d.title == "Croc" end)
check("Croc : avec toi, niveau 39", croc and croc.sub:find("niveau 39", 1, true) and croc.right == "avec toi", croc and croc.right)
-- Recherche par zone : les familles qui ont une bête à Durotar, ouvertes sur elles seules
hub.query = "durotar"; ns:ShowHub("pets")
local boar = find(function(d) return d.key == "pf:Boar" end)
local mottled = find(function(d) return d.indent == 24 and d.sub and d.sub:find("Durotar", 1, true) end)
check("zone : la famille du sanglier s'ouvre", boar and boar.title:find("▼", 1, true), boar and boar.title)
check("zone : ses bêtes de Durotar", mottled ~= nil)
check("zone : pas les familles sans bête à Durotar", find(function(d) return d.key == "pf:Bat" end) == nil)
local other = find(function(d) return d.indent == 24 and d.sub and d.sub:find("Niveau", 1, true) and not d.sub:find("Durotar", 1, true) end)
check("zone : seulement les bêtes de Durotar", other == nil, other and other.title)
mottled.onClick()
check("clic sur une bête : repère et carte ouverte", pins[1] and pins[1].map == 1411 and pins[1].open == true)
-- Recherche par nom de bête (anglais ou français)
hub.query = "plaguebat"; ns:ShowHub("pets")
local bat = find(function(d) return d.key == "pf:Bat" end)
check("nom de bête : sa famille ouverte", bat and bat.title:find("▼", 1, true))
local n = 0
for _, d in ipairs(hub.list) do if d.indent == 24 then n = n + 1 end end
check("nom de bête : elle seule", n == 1, n)
-- Techniques : une bête qui enseigne, trouvée par son nom
local abi, beast
for _, a in ipairs(ns.PET_ABILITIES) do
  for _, r in ipairs(a.r) do if r.f and r.f[1] and not abi then abi, beast = a, r.f[1] end end
end
ns._PetsView.view = "abi"; hub.query = beast[7]:lower(); ns:ShowHub("pets")
local arow = find(function(d) return d.key == "pa:" .. abi[1] end)
check("techniques : trouvée par une bête qui l'enseigne", arow and arow.title:find("▼", 1, true), beast[7])
check("techniques : la bête sous son rang", find(function(d) return d.indent == 48 and d.title == ns.PetNpcName(beast[1], beast[7]) end) ~= nil)
-- Galerie : bêtes rares par zone
ns._PetsView.view = "beast"; ns._PetsView.kind = "rare"; hub.query = "durotar"; ns:ShowHub("pets")
local n2, bad = 0, nil
for _, d in ipairs(hub.list) do
  n2 = n2 + 1
  local there = false
  for _, p in ipairs(d.beast.places) do if p.map == 1411 then there = true end end
  if not (there and d.beast.rare) then bad = d.title end
end
check("rares : par zone", n2 > 0 and not bad, bad or n2)
ns._PetsView.kind = "all"
hub.query = nil; ns._PetsView.view = "fam"

print(fails == 0 and "FAMILIERS B2 OK" or (fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
