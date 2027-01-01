-- « Optimisé pour la classe du joueur connecté » (22/12/2026) : accueil, réglages montrés et réglages gardés selon la classe
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan", surname = "Hurlesang" }
WFO_DB = { optsV = 10, usageMode = "all" }
local COUNT, PET, ENCH = {}, true, {}
ns = LoadAddon("FORGEVER")
local realCount = C_Item.GetItemCount
C_Item.GetItemCount = function(id, ...) return COUNT[id] or 0 end
C_Item.GetItemNameByID = function(id) return "Objet" .. id end
UnitClass = function() return ({ HUNTER = "Chasseur", WARLOCK = "Démoniste", MAGE = "Mage", ROGUE = "Voleur", WARRIOR = "Guerrier", SHAMAN = "Chaman" })[PLAYER.class], PLAYER.class end
local wasExists, wasName = UnitExists, UnitName
UnitExists = function(u) if u == "pet" then return PET end return wasExists and wasExists(u) end
UnitName = function(u) if u == "pet" then return "Croc" end return wasName(u) end
GetInventoryItemID = function(_, slot) return slot == 0 and 2512 or 100 + slot end
GetInventoryItemCount = function() return 150 end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
local function cells() local t = {}; for _, c in ipairs(ns._HomeClass()) do t[#t + 1] = c.title .. "=" .. tostring(c.value) end return table.concat(t, " | ") end
local function has(s) local t = cells(); return t:find(s, 1, true) ~= nil, t end
local function be(class) PLAYER.class = class end

-- 1. Accueil
check("coupé au départ, parmi les nouveautés", not ns:ConfortOn("homeClass") and table.concat(ns.NEW_FEATURES, ","):find("homeClass", 1, true) ~= nil)
ns:ShowHub("home"); RunTimers()
local v = WFOHubFrame.homeView
check("coupé : aucune case", v.class[1] == nil)
ns:SetConfort("homeClass", true); RunTimers(); ns:ShowHub("home"); RunTimers()
check("allumé : des cases, quatre au plus, sans répéter le familier ni les munitions montrés à gauche", #ns._HomeClass() <= 4 and (v.class[1] == nil or (function() for _, b in ipairs(v.class) do if type(b.d) == "table" and (b.d.key == "pet" or b.d.key == "ammo") then return false end end return true end)()), cells())
ns._PetHappiness = function() return 1 end
check("chasseur : l'humeur du familier", has("Croc=Mécontent"))
check("chasseur : ses munitions", has("Munitions=150"))
PET = false; check("chasseur sans familier", has("Ton familier=Pas avec toi")); PET = true
be("WARLOCK"); COUNT = { [6265] = 7 }
check("démoniste : son démon et ses fragments, pas de munitions", has("Ton démon=Croc") and has("Objet6265=7") and not has("Munitions"), cells())
be("MAGE"); COUNT = { [17020] = 12, [17031] = 2 }
check("mage : poudres et runes, pas de familier", has("Objet17020=12") and has("Objet17031=2") and not has("Croc") and not has("démon"), cells())
COUNT = {}; check("mage sans rien : la première à zéro seulement", has("Objet17020=0") and not has("Objet17031"), cells())
be("ROGUE"); ns._WeaponLeft = function(slot) return slot == 16 and 900 or nil end
check("voleur : un poison manque", has("Poisons=Il manque une arme"))
ns._WeaponLeft = function() return math.huge end
check("poison illisible : pas de case", not has("Poisons"), cells())
be("WARRIOR"); check("guerrier : ni familier, ni composant, ni poison", not has("Croc") and not has("Objet") and not has("Poisons") and #ns._HomeClass() <= 4, cells())
PLAYER.level = 20; check("niveau 20 : le prochain sort", has("Sort "), cells()); PLAYER.level = 60
be("MAGE"); COUNT = { [17020] = 12 }; ns:ShowHub("home"); RunTimers()
check("mage : ses cases à l'écran", v.class[1] and v.class[1]:IsShown())
v.class[1]._scripts.OnEnter(v.class[1]); v.class[1]._scripts.OnLeave(v.class[1])
be("WARRIOR")

-- 2. Réglages inutiles cachés, valeur gardée
local function hidden(k) local r = ns.ConfortRow(k); return r.hide and r.hide() and true or false end
be("MAGE"); check("mage : ni carquois, ni écurie, ni mana « physique », ni grimoires", hidden("quiverAmmo") and hidden("lmHunter") and hidden("manaAdjust") and hidden("tomeTip"))
be("HUNTER"); check("chasseur : les siens", not hidden("quiverAmmo") and not hidden("lmHunter") and not hidden("manaAdjust") and hidden("tomeTip"))
be("WARLOCK"); check("démoniste : ses grimoires", not hidden("tomeTip") and hidden("quiverAmmo"))
ns:SetConfort("quiverAmmo", true); check("caché : la valeur reste", ns:Confort("quiverAmmo") == true)

-- 3. Un profil par classe
be("HUNTER"); local me = ns.charKey
ns:SetConfort("quickLoot", true); ns:SetConfort("bagStack", false)
check("coupé au départ", ns:Confort("profileByClass") == false and ns.CurrentProfile() == "default")
ns:SetConfort("profileByClass", true)
check("allumé : le profil de sa classe, rien ne change", ns.CurrentProfile() == "Chasseur" and ns:Confort("quickLoot") == true and ns:Confort("bagStack") == false and ns:Confort("profileByClass") == true, ns.CurrentProfile())
check("même profil au rechargement", ns:ApplyCharProfile() == false)
ns:SetConfort("quickLoot", false)
be("MAGE"); ns.charKey = "Autre-Hurlesang"
UnitGUID = function() return "Player-2" end
check("un mage se connecte : son profil, copie du départ (« coupé » compris)", ns:ApplyCharProfile() and ns.CurrentProfile() == "Mage" and ns:Confort("quickLoot") == true and ns:Confort("bagStack") == false, ns.CurrentProfile())
be("HUNTER"); ns.charKey = me; UnitGUID = function() return "Player-1" end
check("retour au chasseur : les siens", ns:ApplyCharProfile() and ns.CurrentProfile() == "Chasseur" and ns:Confort("quickLoot") == false)
check("renommer : la classe suit", ns.RenameProfile("Chasseur", "Arc") == "Arc" and ns.db.profileClass.HUNTER == "Arc" and ns:ApplyCharProfile() == false)
LAST_ASK = nil; ReloadUI = function() end
ns.UseProfile("default"); LAST_ASK.onAccept()
check("« Par défaut » choisi exprès : retenu", ns.CurrentProfile() == "default" and ns:ApplyCharProfile() == false)
ns.db.profileOf, ns.db.profileGuid = nil, nil
local c = UnitClass; UnitClass = function() return nil end
check("classe pas encore connue : rien ne bouge", ns:ApplyCharProfile() == false); UnitClass = c
ns:ApplyCharProfile(); ns:SetConfort("profileByClass", false)
check("recoupé : retour au profil par défaut au rechargement", ns:ApplyCharProfile() and ns.CurrentProfile() == "default" and ns:Confort("quickLoot") == true)
check("les profils de classe restent", ns.db.profiles.Arc ~= nil and ns.db.profiles.Mage ~= nil)

if fails > 0 then print("LUA ERROR " .. fails) os.exit(1) end
print("PAR CLASSE OK")
