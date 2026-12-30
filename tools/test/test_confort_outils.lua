-- Confort, lot « outils » : barre d'infos, rappel de buffs, rangs dépassés, sacs pleins, objets de quête oubliés, butin à
-- l'écran, techniques de familier. Chaque aide fait ce qu'elle dit, ne fait rien coupée, ne lance aucun sort et ne jette
-- rien sans clic ; combat, valeurs secrètes et données absentes compris.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 40, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
SHIFT, COMBAT = false, false
IsShiftKeyDown = function() return SHIFT end
InCombatLockdown = function() return COMBAT end
C_CVar = { GetCVar = function() return "0" end, GetCVarBool = function() return false end, SetCVar = function() return true end }
hooksecurefunc = function(a, b, c)
  if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = old(...); b(...); return r end
  else local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
end
-- Valeur « secrète » du jeu
local SECRET = setmetatable({}, { __eq = function() error("secret comparé") end, __concat = function() error("secret collé") end })
issecretvalue = function(v) return rawequal(v, SECRET) end
-- Cadres : place et événements réellement retirés, comme en jeu
function MockFrame:UnregisterEvent(e) self._events[e] = nil end
function MockFrame:UnregisterAllEvents() self._events = {} end
function MockFrame:GetLeft() return 100 end
function MockFrame:SetAttribute(k, v) self._attr = self._attr or {}; self._attr[k] = v end
function MockFrame:GetAttribute(k) return self._attr and self._attr[k] end
function MockFrame:GetTop() return 500 end
function MockFrame:GetWidth() return 236 end
function MockFrame:GetHeight() return 48 end
function MockFrame:GetScale() return 1 end
function MockFrame:GetCenter() return 300, 400 end
function MockFrame:IsMouseOver() return MOUSE or false end
function MockFrame:SetAttribute(k, v) rawset(self, "_attr", rawget(self, "_attr") or {}); self._attr[k] = v end
local REAL_AFTER, TICKS = C_Timer.After, {}
C_Timer.NewTicker = function(d, fn)
  local t = { on = true, fn = fn, d = d }
  function t:Cancel() self.on = false end
  TICKS[#TICKS + 1] = t
  return t
end
C_Timer.NewTimer = function(d, fn) local t = {}; function t:Cancel() self.off = true end; REAL_AFTER(d, function() if not t.off then fn() end end); return t end
local function tickers() local n = 0; for _, t in ipairs(TICKS) do if t.on then n = n + 1 end end return n end
-- Temps qui passe sans dépasser la date voulue : seulement les minuteries échues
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

-- Sorts du jeu : nom, rang
local SPELLS = { [168] = { "Armure de givre", "Rang 1" }, [7301] = { "Armure de givre", "Rang 3" }, [7302] = { "Armure de glace", "Rang 1" }, [1459] = { "Intelligence des Arcanes", "Rang 1" },
  [1460] = { "Intelligence des Arcanes", "Rang 2" }, [1461] = { "Intelligence des Arcanes", "Rang 3" }, [23028] = { "Illumination des Arcanes", "Rang 1" },
  [6117] = { "Armure de mage", "Rang 1" }, [133] = { "Boule de feu", "Rang 1" }, [145] = { "Boule de feu", "Rang 3" }, [2383] = { "Découverte d'herbes" },
  [17254] = { "Morsure", "Rang 1" }, [17262] = { "Morsure", "Rang 2" }, [17263] = { "Morsure", "Rang 3" }, [2982] = { "Griffe", "Rang 3" } }
C_Spell = { GetSpellName = function(id) return SPELLS[id] and SPELLS[id][1] end, GetSpellSubtext = function(id) return SPELLS[id] and SPELLS[id][2] end,
  GetSpellTexture = function() return 1 end, PickupSpell = function(id) CURSOR = { "spell", id } end }
Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
Enum.TooltipDataType.Spell = 1
BOOK = { 168, 1461, 145, 2383 }
PETBOOK = {}
C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end, GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #BOOK } end,
  GetSpellBookItemInfo = function(i, bank)
    local id = (bank == 1 and PETBOOK or BOOK)[i]
    return id and { name = SPELLS[id][1], subName = SPELLS[id][2], spellID = id } or nil
  end,
  HasPetSpells = function() return #PETBOOK end, IsSpellKnown = function() return false end }
KNOWN = {}
IsPlayerSpell = function(id) return KNOWN[id] or false end
IsSpellKnown = IsPlayerSpell
AURAS = {}
C_UnitAuras = { GetAuraDataByIndex = function(_, i) return AURAS[i] end }
TRACK = false
C_Minimap = { GetNumTrackingTypes = function() return 1 end, GetTrackingInfo = function() return { name = "Découverte d'herbes", active = TRACK, spellID = 2383 } end }
UnitIsDeadOrGhost = function() return DEAD or false end
UnitOnTaxi = function() return false end
MAP = 1411
C_Map.GetBestMapForUnit = function() return MAP end
C_Map.GetMapInfo = function() return { parentMapID = 0 } end
C_Map.GetPlayerMapPosition = function() return POS end
IsInInstance = function() return INSIDE or false end

-- Sacs et curseur
local ITEMS = { -- nom, qualité, prix, classe, sous-classe, set
  [100] = { "Patte de loup", 0, 5, 15, 0 }, [101] = { "Lin", 1, 13, 7, 5 }, [102] = { "Cape verte", 2, 50, 4, 1 }, [103] = { "Épée bleue", 3, 900, 2, 7 },
  [104] = { "Tête de loup", 1, 2, 12, 0 }, [105] = { "Pièce d'ensemble", 1, 3, 4, 1, 77 }, [106] = { "Recette", 1, 4, 9, 1 }, [107] = { "Sans prix", 1, 0, 15, 0 },
  [108] = { "Étoffe chère", 1, 1, 7, 5 }, [7005] = { "Couteau à dépecer", 1, 2, 2, 14 }, [182] = { "Tête de Garrick", 1, 0, 12, 0 }, [200] = { "Beau butin", 2, 400, 4, 1 }, [17020] = { "Poudre des arcanes", 1, 2, 15, 0 }, [17030] = { "Ankh", 1, 2, 15, 0 } }
C_Item.GetItemInfo = function(x)
  local id = tonumber(x) or tonumber(tostring(x):match("item:(%d+)"))
  local i = ITEMS[id]
  if not i then return nil end
  return i[1], "|Hitem:" .. id .. "|h[" .. i[1] .. "]|h", i[2], 1, 1, "", "", 20, "", 134400, i[3], i[4], i[5], 0, 0, i[6]
end
C_Item.GetItemCount = function(id)
  local n = 0
  for _, b in pairs(BAGS) do for _, s in pairs(b) do if s.itemID == id then n = n + s.stackCount end end end
  return n
end
C_Item.GetWeaponEnchantInfo = function() return WEAPON or {} end
GetInventoryItemID = function(_, slot) return slot == 16 and 1 or nil end
local function put(slot, id, n, bound) BAGS[0][slot] = { itemID = id, stackCount = n or 1, quality = ITEMS[id][2], hyperlink = "|Hitem:" .. id .. "|h[x]|h", isBound = bound or false, isLocked = false } end
C_Container.GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end
C_Container.GetContainerNumFreeSlots = function(b) if b > 0 then return 0, 0 end local n = 16; for _ in pairs(BAGS[0]) do n = n - 1 end return n, 0 end
C_Container.GetContainerItemInfo = function(b, s) return BAGS[b] and BAGS[b][s] end
C_Container.GetContainerItemQuestInfo = function(b, s) local i = BAGS[b][s]; return { isQuestItem = i and ITEMS[i.itemID][4] == 12, questID = i and STARTS == i.itemID and 9 or nil } end
CURSOR = nil
GetCursorInfo = function() if CURSOR then return CURSOR[1], CURSOR[2] end end
ClearCursor = function() CURSOR = nil end
C_Container.PickupContainerItem = function(b, s) local i = BAGS[b][s]; if i then CURSOR = { "item", i.itemID, b, s } end end
DELETED = {}
DeleteCursorItem = function() DELETED[#DELETED + 1] = CURSOR[2]; BAGS[CURSOR[3]][CURSOR[4]] = nil; CURSOR = nil end
BARS = {}
GetActionInfo = function(s) if BARS[s] then return "spell", 133 end end -- (le jeu donne le premier rang)
C_TooltipInfo.GetAction = function(s) return { type = 1, id = BARS[s] } end
PlaceAction = function(s) assert(not COMBAT, "case changée en combat"); local old = BARS[s]; BARS[s] = CURSOR[2]; CURSOR = { "spell", old } end
CASTS = 0
CastSpellByName = function() CASTS = CASTS + 1 end
CastSpell, UseContainerItem = CastSpellByName, CastSpellByName

MONEY = 12345
GetMoney = function() return MONEY end
UnitXP, UnitXPMax, GetXPExhaustion = function() return 250 end, function() return 1000 end, function() return 500 end
GetMaxPlayerLevel = function() return 60 end
GetMinimapZoneText, GetZoneText = function() return "La Croisée" end, function() return "Les Tarides" end
GetGameTime = function() return 21, 5 end
GetFramerate = function() return 59.7 end
GetNetStats = function() return 0, 0, 30, 45 end
GetInventoryItemDurability = function(s) if s == 5 then return 30, 100 end end
HasNewMail = function() return MAIL or false end
GetBindLocation = function() return "Orgrimmar" end
C_Container.GetItemCooldown = function() return HEARTH_AT or 0, HEARTH_AT and 3600 or 0 end
UIErrorsFrame = CreateFrame("Frame")

ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function plain(x) return (tostring(x):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); pass(20)
for _, k in ipairs({ "buffItems" }) do ns:SetConfort(k, true) end; pass(1) -- (nouveautés, coupées au départ)
local function click(b, btn) b._scripts.OnClick(b, btn or "LeftButton") end
local function rows(w) local out = {}; for _, r in ipairs(w.rows) do if r:IsShown() then out[#out + 1] = r end end return out end

---------------------------------------------------------------------------
-- Barre d'infos
---------------------------------------------------------------------------
check("barre coupée au départ : aucune fenêtre", ns._InfoBar() == nil)
local before = tickers()
POS = { GetXY = function() return 0.452, 0.631 end }
ns:SetConfort("infoBar", true); pass(1)
local bar, folded, texts = ns._InfoBar()
check("barre affichée", bar and bar:IsShown() and not folded)
check("une seule minuterie", tickers() == before + 1, tickers() - before)
check("or", plain(texts.gold):find("1") ~= nil, texts.gold)
check("usure : la pièce la plus usée", plain(texts.durability) == "30 %", texts.durability)
check("expérience", texts.xp == "Niv. 40 · 25 %", texts.xp)
check("lieu", texts.zone == "La Croisée")
check("coordonnées", texts.coords == "45, 63", texts.coords)
check("images par seconde et latence", texts.fps == "60 i/s · 45 ms", texts.fps)
check("pas de courrier : l'info laisse sa place", not texts.mail and not (bar.btn.mail and bar.btn.mail:IsShown()))
MAIL = true; FireEvent("UPDATE_PENDING_MAIL"); pass(0.3)
check("courrier arrivé : montré", texts.mail == "Courrier" and bar.btn.mail:IsShown())
MONEY = 22345; FireEvent("PLAYER_MONEY"); pass(0.3)
check("or suivi", plain(texts.gold):find("^2") ~= nil, texts.gold)
POS = nil; ns._InfoBarTick()
check("donjon : pas de coordonnées, pas d'erreur", not texts.coords and not bar.btn.coords:IsShown())
for _, b in pairs(bar.btn) do b._scripts.OnEnter(b); b._scripts.OnLeave(b) end
check("infobulles sans erreur", true)
-- Choix des infos
click(bar, "RightButton")
local w = FORGEVERInfoBarChoice
check("clic droit : choix des infos (14 à la fois, la molette pour les autres)", w and w:IsShown() and #rows(w) == math.min(14, #ns._InfoBarItems))
for _, r in ipairs(rows(w)) do if r.x.key == "gold" or r.x.key == "hearth" then click(r) end end
check("or retiré, pierre de foyer non montrée sans la pierre", not bar.btn.gold:IsShown() and not texts.hearth)
put(1, 101); BAGS[0][2] = { itemID = 6948, stackCount = 1, hyperlink = "|Hitem:6948|h[Pierre de foyer]|h" }
HEARTH_AT = NOW - 600; ns._InfoBarTick()
check("pierre de foyer : temps restant", texts.hearth == "50 min", texts.hearth)
HEARTH_AT = SECRET; ns._InfoBarTick(); check("recharge secrète : info tue", not texts.hearth); HEARTH_AT = nil
w:Hide()
-- Repli
ns:SetConfort("infoBarPinned", false); pass(0.1)
for _ = 1, 5 do NOW = NOW + 1; ns._InfoBarTick() end
bar, folded = ns._InfoBar()
check("souris partie : repliée, plus de minuterie", folded and tickers() == before)
bar._scripts.OnEnter(bar); bar, folded = ns._InfoBar()
check("souris dessus : dépliée", not folded and tickers() == before + 1)
MOUSE = true; for _ = 1, 9 do NOW = NOW + 1; ns._InfoBarTick() end
bar, folded = ns._InfoBar(); check("reste ouverte sous la souris", not folded); MOUSE = false
bar._scripts.OnDragStop(bar)
check("place gardée", type(ns.db.toolBar.pos) == "table")
local fill
local oldColors = bar.box.SetColors
bar.box.SetColors = function(self, f, ...) fill = f; return oldColors(self, f, ...) end
ns:SetConfort("infoBarColor", "wine")
check("couleur du fond choisie : bordeaux", fill and math.abs(fill[1] - 0.18) < 0.01 and fill[3] < 0.1, fill and fill[1])
ns:SetConfort("infoBarColor", "theme")
check("couleur du thème : celle des fenêtres", fill == ns.Theme.skin().bg)
bar.box.SetColors = oldColors
local pt
local oldPoint = bar.SetPoint
bar.SetPoint = function(self, ...) pt = { ... }; return oldPoint(self, ...) end
ns.ConfortRow("infoBarReset").run()
bar.SetPoint = oldPoint
check("« Remettre » : de nouveau en haut, au milieu", ns.db.toolBar.pos == nil and pt and pt[1] == "TOP" and pt[4] == 0, pt and pt[4])
ns:SetConfort("infoBar", false)
check("coupée : cachée, plus rien ne tourne", not bar:IsShown() and tickers() == before)

---------------------------------------------------------------------------
-- Rappel de buffs
---------------------------------------------------------------------------
local cards, secures = ns._BuffCards()
check("rappel coupé : aucune carte", #cards == 0)
local keys = {}
for _, e in ipairs(ns._BuffEntries()) do keys[e.key] = true end
check("buffs proposés : seulement ceux que le mage connaît", keys[7302] and keys[1459] and keys[2383] and not keys[11426] and not keys[6117])
ns:SetConfort("buffReminder", true); pass(2)
local function shown() local n = 0; for _, c in ipairs(cards) do if c:IsShown() then n = n + 1 end end return n end
check("dehors, au calme : aucune carte", shown() == 0, shown())
-- (en instance, elles se montrent aussi au calme ; le lieu « dans le monde » des filtres reste celui du jeu : aucun type)
INSIDE = true; FireEvent("ZONE_CHANGED_NEW_AREA"); pass(1)
check("armure et intelligence manquent : deux cartes", shown() == 2, shown())
check("bouton sécurisé : son sort, sur soi, au relâchement", secures[1] and secures[1]._attr.type1 == "spell" and secures[1]._attr.unit == "player"
  and secures[1]._attr.useOnKeyDown == false and (secures[1]._attr.spell == "Armure de givre" or secures[1]._attr.spell == "Intelligence des Arcanes"), secures[1] and secures[1]._attr.spell)
AURAS = { { name = "Illumination des Arcanes", expirationTime = NOW + 600, duration = 3600 }, { name = "Armure de givre", expirationTime = NOW + 1800, duration = 1800 } }
FireEvent("UNIT_AURA", "player"); pass(0.5)
check("version de groupe : compte aussi, plus de carte", shown() == 0 and not secures[1]:IsShown())
pass(541)
check("une minute avant la fin : la carte revient toute seule", shown() == 1, shown())
check("compte à rebours", plain(cards[1].sub:GetText()):find("Temps restant") ~= nil, cards[1].sub:GetText())
-- Combat : le bouton préparé avant reste cliquable (21/12/2026), cartes toujours là ; noms secrets : on ne devine rien
local armedSpell = secures[1]._attr.spell
FireEvent("PLAYER_REGEN_DISABLED"); COMBAT = true
check("combat : un clic relance encore le sort", secures[1]:IsShown() and secures[1]._attr.spell == armedSpell and shown() == 1)
AURAS = { { name = SECRET, expirationTime = SECRET, duration = SECRET } }
FireEvent("UNIT_AURA", "player"); pass(1)
check("noms secrets : l'armure n'est pas dite absente", shown() == 1, shown())
C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end
FireEvent("UNIT_AURA", "player"); pass(1)
check("le jeu dit l'armure absente alors qu'elle dure encore : on ne le croit pas", shown() == 1 and ns._BuffLookup.lies(), shown())
C_UnitAuras.GetPlayerAuraBySpellID = nil
-- (en jeu, un nom secret se présente comme un texte : 18/12/2026, « buff manquant » alors qu'il était là)
local SECRET_NAME = "Armure de givre (secret)"
local isSecret = issecretvalue
issecretvalue = function(v) return v == SECRET_NAME or isSecret(v) end
AURAS = { { name = SECRET_NAME, expirationTime = NOW + 600, duration = 1800 } }
FireEvent("UNIT_AURA", "player"); pass(1)
check("nom secret qui ressemble à un texte : rien dit absent non plus", shown() == 1, shown())
issecretvalue = isSecret; AURAS = { { name = SECRET, expirationTime = SECRET, duration = SECRET } }; FireEvent("UNIT_AURA", "player"); pass(1)
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 1461); pass(1.1)
check("relancé en combat : la carte s'en va", shown() == 0, shown())
check("en combat, le bouton n'est plus touché", secures[1]:IsShown() and secures[1]._attr.spell == armedSpell)
COMBAT = false; AURAS = {}; FireEvent("PLAYER_REGEN_ENABLED"); pass(0.5)
check("après le combat : les vrais buffs reprennent", shown() == 2 and secures[1]:IsShown() and secures[2]:IsShown())
-- Noms cachés (champ de bataille, combat) mais le jeu dit encore, sort par sort, si tu l'as : un buff absent reste
-- visible (18/12/2026 : « il faut qu'il soit visible si pas actif »)
ns._BuffLookup.lies(false)
local HAVE = {}
C_UnitAuras.GetPlayerAuraBySpellID = function(id) return HAVE[id] and { spellId = SECRET } or nil end
COMBAT = true; FireEvent("PLAYER_REGEN_DISABLED")
AURAS = { { name = SECRET, expirationTime = SECRET, duration = SECRET } }
FireEvent("UNIT_AURA", "player"); pass(1)
check("noms cachés : les deux buffs absents restent visibles", shown() == 2, shown())
HAVE[168] = true; FireEvent("UNIT_AURA", "player"); pass(1)
check("noms cachés : l'armure remise est reconnue par son sort", shown() == 1, shown())
-- Rang plus haut que le premier (18/12/2026 : Aura de précision rang 3 dite manquante en champ de bataille)
HAVE = { [7301] = true }; FireEvent("UNIT_AURA", "player"); pass(1)
check("noms cachés : armure de rang 3 reconnue aussi", shown() == 1, shown())
check("rangs du même sort réunis", table.concat(ns._BuffRanks({ 168 }), ","):find("7301") ~= nil, table.concat(ns._BuffRanks({ 168 }), ","))
HAVE = { [168] = true }
-- Numéro du sort lisible dans la liste des buffs : reconnu aussi
HAVE = {}; AURAS = { { name = SECRET, expirationTime = SECRET, duration = SECRET, spellId = 168 } }
FireEvent("UNIT_AURA", "player"); pass(1)
check("noms cachés : armure reconnue par le numéro de la liste", shown() == 1, shown())
C_UnitAuras.GetPlayerAuraBySpellID = nil
COMBAT = false; AURAS = {}; FireEvent("PLAYER_REGEN_ENABLED"); pass(0.5)
check("après : deux cartes de nouveau", shown() == 2, shown())
-- Clic droit : ignorer ; ville ; mort
secures[1]._scripts.PostClick(secures[1], "RightButton"); check("clic droit : ignoré jusqu'au retour du buff", shown() == 1)
MAP = 1454; FireEvent("ZONE_CHANGED_NEW_AREA"); pass(0.5); check("capitale : pas de carte", shown() == 0)
ns:SetConfort("buffSleepCities", false); pass(1.5); check("option coupée : cartes en ville aussi", shown() == 1)
DEAD = true; FireEvent("PLAYER_DEAD"); pass(0.5); check("mort : pas de carte", shown() == 0)
DEAD, MAP = false, 1411; FireEvent("PLAYER_ALIVE"); pass(0.5)
-- Dehors : buffs lus au calme (aucune carte), puis combat aux noms cachés où le jeu les dit absents (19/12/2026 : Aura
-- de précision montrée en combat alors qu'active)
INSIDE = false; FireEvent("ZONE_CHANGED_NEW_AREA"); ns._BuffLookup.lies(false)
AURAS = { { name = "Intelligence des Arcanes", expirationTime = NOW + 1500, duration = 1800 }, { name = "Armure de givre", expirationTime = 0, duration = 0 } }
FireEvent("UNIT_AURA", "player"); pass(0.5)
check("dehors au calme : aucune carte", shown() == 0, shown())
C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end
COMBAT = true; FireEvent("PLAYER_REGEN_DISABLED")
AURAS = { { name = SECRET, expirationTime = SECRET, duration = SECRET } }
FireEvent("UNIT_AURA", "player"); pass(1.1)
check("combat aux noms cachés : les buffs vus juste avant ne sont pas dits manquants", shown() == 0, shown())
C_UnitAuras.GetPlayerAuraBySpellID = nil
COMBAT = false; AURAS = {}; FireEvent("PLAYER_REGEN_ENABLED"); pass(2.5)
-- Buffs absents avant le combat, combat où le jeu ne dit plus rien : la carte se montre (19/12/2026 : seulement les
-- deux secondes d'après combat)
ns._BuffLookup.lies(true)
FireEvent("UNIT_AURA", "player"); pass(0.5)
COMBAT = true; FireEvent("PLAYER_REGEN_DISABLED")
AURAS = { { name = SECRET, expirationTime = SECRET, duration = SECRET } }
FireEvent("UNIT_AURA", "player"); pass(1.1)
check("combat : un buff absent juste avant reste dit manquant", shown() >= 1, shown())
COMBAT = false; AURAS = {}; FireEvent("PLAYER_REGEN_ENABLED"); pass(2.5); ns._BuffLookup.lies(false)
INSIDE = true; FireEvent("ZONE_CHANGED_NEW_AREA"); pass(0.5)
secures[1]._scripts.PostClick(secures[1], "RightButton"); pass(0.5) -- (comme avant : l'un des deux ignoré)
check("de retour en instance : la carte de nouveau", shown() == 1, shown())
-- Champ de bataille, au calme : noms cachés et le jeu répond « absent » pour tout (19/12/2026 : Aura de précision dite
-- manquante, active depuis 30 minutes)
ns._BuffLookup.lies(false); ns._BuffLookup.works(false)
AURAS = { { name = "Intelligence des Arcanes", expirationTime = NOW + 100, duration = 1800 }, { name = "Armure de givre", expirationTime = 0, duration = 0 } }
FireEvent("UNIT_AURA", "player"); pass(0.5)
check("champ de bataille, buffs lisibles et posés : aucune carte", shown() == 0, shown())
C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end
AURAS = { { name = SECRET, expirationTime = SECRET, duration = SECRET } }
FireEvent("UNIT_AURA", "player"); pass(1)
check("noms cachés, le jeu dit tout absent : pas cru, aucune carte", shown() == 0, shown())
FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 1459); pass(0.5)
pass(150); FireEvent("UNIT_AURA", "player"); pass(1)
check("relancé au calme : pas dit manquant à l'ancienne heure de fin", shown() == 0, shown())
local HAVE2 = { [168] = true }
C_UnitAuras.GetPlayerAuraBySpellID = function(id) return HAVE2[id] and { spellId = SECRET } or nil end
pass(2000); FireEvent("UNIT_AURA", "player"); pass(1)
check("le jeu reconnaît un buff présent : ses « absent » valent, l'intelligence finie est montrée", shown() == 1, shown())
C_UnitAuras.GetPlayerAuraBySpellID = nil
AURAS = {}; FireEvent("UNIT_AURA", "player"); pass(1); ns._BuffLookup.works(false)
secures[1]._scripts.PostClick(secures[1], "RightButton"); pass(0.5) -- (comme avant : l'un des deux ignoré)
-- Choix
ns:ShowBuffChoice()
w = FORGEVERBuffChoice
local herb
for _, r in ipairs(rows(w)) do if r.x.e.key == 2383 then herb = r end end
check("une ligne par buff connu, puis une par buff à demander aux autres (dix lignes à l'écran, le reste à la molette)", herb and #ns._BuffAskEntries() > 0 and #rows(w) == math.min(10, #ns._BuffEntries() + #ns._BuffAskEntries()), #rows(w))
click(herb); pass(0.5)
check("pistage coché et éteint : une carte", shown() == 2, shown())
local oldTrack = C_Minimap.GetTrackingInfo
C_Minimap.GetTrackingInfo = function() return { name = "Pistage des bêtes", active = true, spellID = 1494, type = "spell" } end
FireEvent("MINIMAP_UPDATE_TRACKING"); pass(0.5); check("un autre pistage choisi (bêtes) : pas de « pistage éteint »", shown() == 1, shown())
C_Minimap.GetTrackingInfo = oldTrack
TRACK = true; FireEvent("MINIMAP_UPDATE_TRACKING"); pass(0.5); check("pistage allumé : plus de carte", shown() == 1)
local was = herb.btn.text:GetText(); click(herb.btn); check("délai changé au clic", was == "1 min avant" and herb.btn.text:GetText() == "2 min avant", herb.btn.text:GetText())
w:Hide()
ns:SetConfort("buffIconOnly", true); pass(1.5); check("icônes seules", not cards[1].name:IsShown() and shown() == 1)
-- Nourriture, élixirs et huiles des sacs
ns:SetConfort("buffIconOnly", false)
INSIDE = false
AURAS = { { name = "Illumination des Arcanes", expirationTime = NOW + 3600, duration = 3600 }, { name = "Armure de givre", expirationTime = NOW + 3600, duration = 3600 } }
local bag = BAGS[0]
local function have(...) BAGS[0] = {}; for i, x in ipairs({ ... }) do BAGS[0][i] = { itemID = x[1], stackCount = x[2], hyperlink = "|Hitem:" .. x[1] .. "|h[x]|h" } end FireEvent("BAG_UPDATE_DELAYED"); pass(2) end
C_Container.GetContainerItemID = function(b, s) local i = BAGS[b] and BAGS[b][s]; return i and i.itemID end
C_Item.GetItemNameByID = function(id) return "Objet " .. id end
C_Item.GetItemIconByID = function(id) return 900000 + id end
local INSTANT = C_Item.GetItemInfoInstant
C_Item.GetItemInfoInstant = function(id) if id == 1 then return 1, "", "", "", 1, 2, 10 end return INSTANT(id) end
local WARM = { [1249520] = "Bien nourri", [1248406] = "Bien nourri", [11390] = "Élixir des arcanes" }
for id, n in pairs(WARM) do SPELLS[id] = { n, "" } end
local function card(id) for i, c in ipairs(cards) do if c:IsShown() and c.e and c.e.item and c.e.item.id == id then return c, secures[i] end end end
local FOOD, FOOD2, ARCANE, OIL, BIGOIL, FLASK = 13931, 12218, 9155, 20744, 20750, 13512
have({ FOOD, 3 }, { FOOD2, 5 }, { ARCANE, 2 }, { OIL, 1 }, { BIGOIL, 4 }, { FLASK, 1 })
check("hors donjon : pas de consommable", shown() == 0, shown())
INSIDE = true; IsInInstance = function() return INSIDE, INSIDE and "party" or "none" end
FireEvent("ZONE_CHANGED_NEW_AREA"); pass(1)
check("en donjon : le plat, l'élixir et l'huile du mage", card(FOOD) and card(ARCANE) and card(BIGOIL) and shown() == 3, shown())
check("le plat d'Endurance et le flacon d'un autre niveau restent de côté", not card(FOOD2) and not card(FLASK) and not card(OIL))
local c, b = card(FOOD)
check("ce qu'il reste dans les sacs", plain(c.sub:GetText()):find("3") ~= nil, c.sub:GetText())
check("bouton du jeu : utilise le plat", b._attr.type1 == "item" and b._attr.item == "item:" .. FOOD and b._attr.spell == nil and b._attr["target-slot"] == nil)
local _, oil = card(BIGOIL)
check("l'huile va droit sur l'arme principale", oil._attr.type1 == "item" and oil._attr["target-slot"] == 16)
b._scripts.PostClick(b, "LeftButton")
check("repas commencé : la carte s'efface", not card(FOOD) and shown() == 2, shown())
pass(16); check("repas interrompu : elle revient", card(FOOD) ~= nil)
AURAS[3] = { name = "Bien nourri", expirationTime = NOW + 900, duration = 900 }; AURAS[4] = { name = "Élixir des arcanes", expirationTime = NOW + 1800, duration = 1800 }
WEAPON = { { hasEnchant = true, enchantType = 2, timeLeft = 1800000 } }
FireEvent("UNIT_AURA", "player"); pass(1)
check("buffs posés : plus de carte", shown() == 0, shown())
AURAS[3], AURAS[4] = nil, nil; FireEvent("UNIT_AURA", "player"); pass(1)
ns:ShowBuffChoice(); w = FORGEVERBuffChoice
local dish
w._scripts.OnMouseWheel(w, -9)
for _, r in ipairs(rows(w)) do if r.x.x and r.x.x.c.id == FOOD2 then dish = r end end
check("l'autre plat est proposé, décoché", dish and plain(dish.name:GetText()) == "Objet " .. FOOD2 and plain(dish.info:GetText()):find("Endurance") ~= nil, dish and dish.info:GetText())
click(dish); pass(1)
check("plat choisi à la main : c'est lui qu'on mange", card(FOOD2) and not card(FOOD))
w:Hide()
COMBAT = true; FireEvent("PLAYER_REGEN_DISABLED"); have(); check("en combat : rien n'est touché", card(FOOD2) ~= nil)
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); pass(1); check("sacs vides : plus rien à proposer", not card(FOOD2) and not card(ARCANE))
have({ FOOD, 1 }); ns:SetConfort("buffItems", false); pass(1.5); check("option coupée : seulement les sorts", shown() == 0, shown())
ns:SetConfort("buffItems", true); INSIDE = false; ns:SetConfort("buffInst", false); pass(6); check("dehors, au calme : rien", card(FOOD) == nil)
COMBAT = true; FireEvent("PLAYER_REGEN_DISABLED"); pass(1.5); check("partout si tu préfères : en combat dehors aussi", card(FOOD) ~= nil)
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); pass(1); check("juste après le combat : encore là", card(FOOD) ~= nil)
pass(5.5); check("six secondes de calme dehors : rangée", card(FOOD) == nil)
BAGS[0] = bag; INSIDE, WEAPON = nil, nil; AURAS = {}; FireEvent("BAG_UPDATE_DELAYED"); pass(1)
ns:SetConfort("buffReminder", false)
check("coupé : plus de carte ni de bouton", shown() == 0 and not secures[1]:IsShown())
check("aucun sort lancé par l'addon", CASTS == 0)

---------------------------------------------------------------------------
-- Rangs dépassés
---------------------------------------------------------------------------
BARS = { [3] = 133, [61] = 133, [125] = 133 }
FireEvent("TRAINER_SHOW"); FireEvent("LEARNED_SPELL_IN_SKILL_LINE", 145); pass(3)
check("chez le maître : la fenêtre attend", FORGEVERLowRanks == nil)
FireEvent("TRAINER_CLOSED"); pass(2)
w = FORGEVERLowRanks
check("en partant : le sort de rang 1 est signalé", w and w:IsShown() and #rows(w) == 1 and plain(rows(w)[1].info:GetText()) == "Rang 1 → 3", w and rows(w)[1] and rows(w)[1].info:GetText())
COMBAT = true; click(rows(w)[1].btn); check("en combat : rien n'est changé", BARS[3] == 133); COMBAT = false
click(rows(w)[1].btn)
check("clic : nouveau rang dans les deux cases, curseur vide", BARS[3] == 145 and BARS[61] == 145 and CURSOR == nil)
check("barre spéciale du jeu laissée", BARS[125] == 133)
check("fenêtre refermée", not w:IsShown())
BARS[4] = 133; ns:CheckLowRanks(true); rows(w)[1].del._scripts.OnClick(rows(w)[1].del)
check("« garder ce rang » : plus signalé", #ns._LowRanks() == 0 and BARS[4] == 133)

---------------------------------------------------------------------------
-- Sacs pleins
---------------------------------------------------------------------------
BAGS = { [0] = {} }
put(1, 101, 10); put(2, 100, 2); put(3, 102); put(4, 103, 1, true); put(5, 104); put(6, 105); put(7, 106); put(8, 107); put(9, 108); put(10, 7005)
ns.AHPrice = function(_, id) return id == 108 and 5000 or nil end
ERR_INV_FULL = "Les sacs sont pleins."
GetNumLootItems = function() return LOOT and 1 or 0 end
GetLootSlotLink = function() return LOOT and "|Hitem:200|h[Beau butin]|h" end
GetLootSlotInfo = function() return 1, "Beau butin", 1 end
local looted = 0
LootSlot = function() looted = looted + 1; LOOT = false end
LootFrame = CreateFrame("Frame"); LootFrame:Show()
LOOT = true
FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
check("option coupée : pas de fenêtre", ns._BagsFull() == nil)
ns:SetConfort("bagsFull", true)
FireEvent("UI_ERROR_MESSAGE", 1, "Hors de portée."); pass(1); check("autre message : rien", ns._BagsFull() == nil)
FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
local win, items = ns._BagsFull()
local ids = {}
for _, x in ipairs(items or {}) do ids[#ids + 1] = x.id end
check("le moins cher d'abord ; quête, ensemble, recette, outil, sans prix, rare et vert jamais", table.concat(ids, ",") == "100,101,108", table.concat(ids, ","))
check("prix de l'hôtel des ventes compté", items[3].value == 5000)
check("rien de jeté sans clic", #DELETED == 0)
-- « Laisser le butin » : seulement quand le butin ne vaut pas mieux que ce que tu jetterais
do
  local lb = ns._BagLeaveButton()
  check("butin qui vaut plus que ton objet le moins cher : pas de bouton", not (lb and lb:IsShown()))
  local oldInfo = C_Item.GetItemInfo
  C_Item.GetItemInfo = function(x)
    local t = { oldInfo(x) }
    local id = tonumber(x) or tonumber(tostring(x):match("item:(%d+)"))
    if id == 200 then t[11] = 1 end
    return table.unpack(t, 1, 17)
  end
  FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  lb = ns._BagLeaveButton()
  check("butin qui vaut moins que tes objets : bouton « Laisser le butin »", lb and lb:IsShown() and lb.text:GetText() == "Laisser le butin", win.hint:GetText())
  local closed = 0
  CloseLoot = function() closed = closed + 1 end
  click(lb)
  check("clic : le butin est laissé, la fenêtre se ferme, rien n'est jeté", closed == 1 and not win:IsShown() and #DELETED == 0)
  FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("butin laissé : la fenêtre ne revient pas pour cette fouille", not win:IsShown())
  FireEvent("LOOT_CLOSED")
  C_Item.GetItemInfo = oldInfo
  FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("butin de nouveau précieux : le bouton s'en va", win:IsShown() and not lb:IsShown())
end
click(rows(win)[2].btn); check("objet blanc : un premier clic demande confirmation", #DELETED == 0 and rows(win)[2].btn.text:GetText() == "Sûr ?")
pass(6); check("sans réponse : la question s'en va", rows(win)[2].btn.text:GetText() == "Jeter")
click(rows(win)[1].btn); check("objet gris : jeté au clic", #DELETED == 1 and DELETED[1] == 100)
FireEvent("BAG_UPDATE_DELAYED"); pass(1)
check("la place libre reprend le butin, la fenêtre se ferme", looted == 1 and not win:IsShown())
-- La case a changé entre-temps : rien n'est jeté
LOOT = true; FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
local r1 = rows(win)[1]
put(1, 103, 1, true)
click(r1.btn); click(r1.btn)
check("case changée : objet précieux pas touché", #DELETED == 1 and BAGS[0][1].itemID == 103, #DELETED)
-- Objets verts quand le joueur l'accepte ; jamais un objet rare lié
ns:SetConfort("bagsLowOnly", false); ns:SetConfort("bagsAH", false)
local c = {}
for _, x in ipairs(ns._BagCandidates()) do c[x.id] = x.value end
check("sans « gris et blancs » : le vert aussi, le bleu lié jamais", c[102] and not c[103] and not c[104] and not c[7005])
check("sans l'hôtel des ventes : prix du marchand", c[108] == 1)
ns.CONFORT_LISTS.keep.add(102)
c = {}; for _, x in ipairs(ns._BagCandidates()) do c[x.id] = true end
check("marqué « à garder » : jamais proposé", not c[102] and c[108])
-- Encore utile (Keep or Toss) : composant de tes sorts jamais proposé ; celui d'une autre classe, avec sa raison
put(11, 17020); put(12, 17030)
local cx = {}
for _, x in ipairs(ns._BagCandidates()) do cx[x.id] = x end
check("mage : sa poudre des arcanes n'est jamais proposée", not cx[17020])
check("ankh d'un chaman : proposé, avec la raison", cx[17030] and tostring(cx[17030].why):find("chaman", 1, true) ~= nil, cx[17030] and cx[17030].why)
BAGS[0][11], BAGS[0][12] = nil, nil
-- Jamais proposés (24/12/2026) : munitions, objet qui s'ouvre, pièce enchantée, achat encore remboursable
ITEMS[300] = { "Flèche", 1, 2, 6, 2, 0 }; ITEMS[301] = { "Coffret", 1, 5, 15, 0, 0 }; ITEMS[302] = { "Gants", 1, 7, 4, 1, 0 }; ITEMS[303] = { "Achat", 1, 9, 15, 0, 0 }
put(11, 300, 50); put(12, 301); BAGS[0][12].hasLoot = true
put(13, 302); BAGS[0][13].hyperlink = "|Hitem:302:1887:0:0|h[Gants]|h"; put(14, 303)
C_Container.GetContainerItemPurchaseInfo = function(_, s2) return s2 == 14 and { refundSeconds = 3000 } or nil end
cx = {}; for _, x in ipairs(ns._BagCandidates()) do cx[x.id] = x end
check("munitions, coffret à ouvrir, pièce enchantée, achat remboursable : jamais proposés", not cx[300] and not cx[301] and not cx[302] and not cx[303])
BAGS[0][13].hyperlink = "|Hitem:302:0:0:0|h[Gants]|h"; C_Container.GetContainerItemPurchaseInfo = function() return nil end
cx = {}; for _, x in ipairs(ns._BagCandidates()) do cx[x.id] = x end
check("la même pièce sans enchantement, l'achat qui n'est plus remboursable : proposés", cx[302] and cx[303])
BAGS[0][11], BAGS[0][12], BAGS[0][13], BAGS[0][14] = nil, nil, nil, nil
-- Faire de la place sans rien perdre : regrouper deux piles, ranger dans le sac fait pour l'objet
do
  local keep = BAGS
  ITEMS[310] = { "Tissu", 1, 3, 7, 5, 0 }; ITEMS[311] = { "Herbe", 1, 4, 7, 9, 0 }
  local MAXS = { [310] = 20, [311] = 20 }
  C_Item.GetItemMaxStackSizeByID = function(id) return MAXS[id] or 1 end
  C_Item.GetItemFamily = function(id) return id == 311 and 32 or 0 end
  bit = bit or { band = function(a2, b2) return a2 & b2 end }
  BAGS = { [0] = {}, [1] = {} }
  local function put2(bag, slot, id, n) BAGS[bag][slot] = { itemID = id, stackCount = n, hyperlink = "|Hitem:" .. id .. "|h[x]|h", isBound = false, isLocked = false } end
  local oldSlots, oldFree, oldPick = C_Container.GetContainerNumSlots, C_Container.GetContainerNumFreeSlots, C_Container.PickupContainerItem
  C_Container.GetContainerNumSlots = function(bg) return bg == 0 and 16 or bg == 1 and 4 or 0 end
  C_Container.GetContainerNumFreeSlots = function(bg)
    if bg > 1 then return 0, 0 end
    local n = bg == 0 and 16 or 4; for _ in pairs(BAGS[bg]) do n = n - 1 end
    return n, bg == 1 and 32 or 0
  end
  C_Container.GetContainerFreeSlots = function(bg) local t = {}; for s2 = 1, 4 do if not BAGS[bg][s2] then t[#t + 1] = s2 end end return t end
  -- (poser la pile tenue : sur une case vide elle y va, sur la même sorte elle s'ajoute, le reste revient)
  C_Container.PickupContainerItem = function(bg, s2)
    if not CURSOR then local i = BAGS[bg][s2]; if i then CURSOR = { "item", i.itemID, bg, s2 } end return end
    local src = BAGS[CURSOR[3]][CURSOR[4]]; local dst = BAGS[bg][s2]
    if not dst then BAGS[bg][s2] = src; BAGS[CURSOR[3]][CURSOR[4]] = nil
    elseif dst.itemID == src.itemID then
      local room = MAXS[src.itemID] - dst.stackCount; local mv = math.min(room, src.stackCount)
      dst.stackCount = dst.stackCount + mv; src.stackCount = src.stackCount - mv
      if src.stackCount == 0 then BAGS[CURSOR[3]][CURSOR[4]] = nil end
    end
    CURSOR = nil
  end
  put2(0, 1, 310, 5); put2(0, 2, 310, 12); put2(0, 3, 310, 20); put2(0, 4, 311, 7)
  local l = ns._BagLossless()
  local kinds = {}; for _, x in ipairs(l) do kinds[x.kind] = x end
  check("deux piles entamées : proposé de les regrouper, la petite sur la grande", kinds.merge and kinds.merge.n == 5 and kinds.merge.to.slot == 2, kinds.merge and kinds.merge.n)
  check("herbe dans un sac ordinaire, sac d'herbes libre : proposé de la ranger", kinds.move and kinds.move.id == 311 and kinds.move.toBag == 1)
  for s2 = 5, 16 do put2(0, s2, 101, 1) end
  check("sacs ordinaires pleins", ns._BagNormalFree() == 0)
  LOOT = true; FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  local w2, it = ns._BagsFull()
  check("fenêtre : ce qui ne fait rien perdre vient d'abord", it[1].kind and it[2].kind and not it[3].kind, it[1].kind)
  local before = #DELETED
  for _, r in ipairs(rows(w2)) do if r.x.kind == "merge" then click(r.btn) break end end
  check("regrouper : une pile de 17, une case libérée, rien de jeté", BAGS[0][1] == nil and BAGS[0][2].stackCount == 17 and #DELETED == before and CURSOR == nil)
  FireEvent("BAG_UPDATE_DELAYED"); pass(1)
  LOOT = true; FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  for _, r in ipairs(rows(w2)) do if r.x.kind == "move" then click(r.btn) break end end
  check("ranger : l'herbe est dans le sac d'herbes", BAGS[0][4] == nil and BAGS[1][1] and BAGS[1][1].itemID == 311)
  check("12 + 15 sur 20 : pas de regroupement proposé (aucune case gagnée)", (function()
    BAGS[0][1] = nil; put2(0, 2, 310, 12); put2(0, 3, 310, 15)
    for _, x in ipairs(ns._BagLossless()) do if x.kind == "merge" then return false end end
    return true end)())
  COMBAT = true; put2(0, 1, 310, 3)
  local m; for _, x in ipairs(ns._BagLossless()) do if x.kind == "merge" then m = x end end
  check("12 + 15 + 3 : regroupement proposé", m ~= nil)
  COMBAT = false
  LOOT = false; FireEvent("LOOT_CLOSED"); pass(1)
  -- Le plan (24/12/2026) : ce qui part « en premier » passe devant, même plus cher
  do
    local keepB = BAGS
    BAGS = { [0] = {} }
    put(1, 101, 10); put(2, 100, 2); ITEMS[990] = { "Vieille cuirasse", 3, 5000, 4, 4, 0 }; ITEMS[991] = { "Cuirasse épique", 4, 5000, 4, 4, 0 }; ITEMS[992] = { "Babiole", 1, 50, 15, 0, 0 }
    put(3, 992, 1)
    local function order() local t = {}; for _, x in ipairs(ns._BagCandidates()) do t[#t + 1] = x.id .. (x.first and "*" or "") end return table.concat(t, ",") end
    local base = order()
    check("objet gris : « en premier », dit sur la ligne", base:find("100*", 1, true) == 1, base)
    ns.ConfortMark(101, "junk")
    check("marqué « à vendre », sans marchand : il a une valeur, il ne passe plus devant ce qui vaut moins", order() == "100*,992,101", order())
    ns.ConfortMark(101)
    local oldNo = ns.ItemNoUse
    ns.ItemNoUse = function(id) return id == 992 end
    check("règle « aucun usage trouvé » éteinte : rien ne change", order() == base, order())
    ns:SetConfort("planNoUse", true)
    check("règle allumée : l'objet sans usage passe en premier", order():find("992*", 1, true) ~= nil, order())
    ns:SetConfort("planNoUse", false); ns.ItemNoUse = oldNo
    -- (équipement lié qui ne sert pas : une pièce bleue liée, jamais proposée sans la règle)
    local oldCan, oldUp = ns.CanUseBagItem, ns.IsUpgrade
    put(4, 990, 1, true); put(5, 991, 1, true)
    local CAN, UP = true, false
    ns.CanUseBagItem = function() return CAN end
    ns.IsUpgrade = function() return UP end
    check("pièce bleue liée, règle éteinte : jamais proposée", order():find("990", 1, true) == nil, order())
    ns:SetConfort("planGear", true)
    check("règle allumée : elle part en premier ; l'épique jamais", order():find("990*", 1, true) ~= nil and order():find("991", 1, true) == nil, order())
    UP = true; check("elle t'améliore : pas proposée", order():find("990", 1, true) == nil, order())
    UP, CAN = false, false
    local why
    for _, x in ipairs(ns._BagCandidates()) do if x.id == 990 then why = x.first end end
    check("tu ne peux pas la porter : dit ainsi", why == "tu ne peux pas le porter", why)
    ns:SetConfort("planGear", false)
    ns.CanUseBagItem, ns.IsUpgrade = oldCan, oldUp
    BAGS = keepB
  end
  -- Hors butin : récompense de quête, courrier, banque, achat
  for s2 = 1, 16 do if not BAGS[0][s2] then put2(0, s2, 101, 1) end end
  check("fenêtre fermée avec le butin", not w2:IsShown())
  COMBAT = true; FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("hors butin, en combat : la fenêtre reste fermée", not w2:IsShown())
  COMBAT = false; FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("hors butin, sacs pleins : la fenêtre s'ouvre et le dit", w2:IsShown() and tostring(w2.hint:GetText()):find("pas pu entrer", 1, true) ~= nil, w2.hint:GetText())
  local grey; for _, r in ipairs(rows(w2)) do if not r.x.kind and r.x.d.quality == 0 then grey = r end end
  if not grey then for _, r in ipairs(rows(w2)) do if not r.x.kind then grey = r; break end end; click(grey.btn); pass(1) end
  click(grey.btn)
  FireEvent("BAG_UPDATE_DELAYED"); pass(1)
  check("place faite : la fenêtre le dit", ns._BagNormalFree() > 0 and tostring(w2.hint:GetText()):find("Place faite", 1, true) ~= nil, w2.hint:GetText())
  pass(7); check("puis elle se range seule", not w2:IsShown())
  BAGS[0][16] = nil; put2(0, 16, 101, 1); BAGS[0][15] = nil
  FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("hors butin avec une place libre : rien (c'est un autre sac qui est plein)", not w2:IsShown())
  check("hors butin : un seul objet jeté, par ton clic", #DELETED == before + 1, #DELETED - before)
  while #DELETED > before do DELETED[#DELETED] = nil end
  BAGS = keep
  C_Container.GetContainerNumSlots, C_Container.GetContainerNumFreeSlots, C_Container.PickupContainerItem = oldSlots, oldFree, oldPick
end
-- Se servir de l'objet pour libérer la case : apprendre, commencer une quête, équiper ; jouets ; vente chez le marchand
do
  local keep = BAGS
  BAGS = { [0] = {} }
  ITEMS[320] = { "Patron appris", 1, 30, 9, 2, 0 }; ITEMS[321] = { "Lettre", 1, 0, 12, 0, 0 }; ITEMS[322] = { "Anneau", 1, 40, 4, 0, 0 }; ITEMS[323] = { "Jouet", 1, 60, 15, 0, 0 }
  put(1, 320); put(2, 321); put(3, 322, 1, true); put(4, 323); put(5, 100, 2)
  local oldInfo, oldQ, oldInv = C_Item.GetItemInfo, C_Container.GetContainerItemQuestInfo, GetInventoryItemID
  C_Item.GetItemInfo = function(x)
    local a, b2, c2, d2, e2, f2, g2, h2 = oldInfo(x)
    local id = tonumber(x) or tonumber(tostring(x):match("item:(%d+)"))
    return a, b2, c2, d2, e2, f2, g2, h2, id == 322 and "INVTYPE_FINGER" or "", select(10, oldInfo(x))
  end
  C_Container.GetContainerItemQuestInfo = function(_, s2) return { isQuestItem = s2 == 2, questID = s2 == 2 and 4321 or nil, isActive = false } end
  local RING = { [11] = 1 }
  GetInventoryItemID = function(_, slot) return RING[slot] end
  local oldTaught, oldBy, oldRanks, oldKnown = ns.RecipeTaughtBy, ns.RecipeBySpell, ns.MyProfessionRanks, ns.RecipeKnown
  local KNOWN = false
  ns.RecipeTaughtBy = function(id) return id == 320 and 9001 or nil end
  ns.RecipeBySpell = function(_, sp) return sp == 9001 and { line = 197, skill = 100, spell = 9001 } or nil end
  ns.MyProfessionRanks = function() return { [197] = 150 } end
  ns.RecipeKnown = function() return KNOWN end
  C_TooltipInfo.GetBagItem = function(_, s2) return { lines = { { leftText = "x" }, { leftText = s2 == 4 and TOY or "y" } } } end
  TOY = "Jouet"
  local u = ns._BagUsable()
  local by = {}; for _, x in ipairs(u) do by[x.id] = x.verb end
  check("recette apprenable : « Apprendre » ; objet qui lance une quête : « Commencer » ; anneau lié, un doigt vide : « Équiper »",
    by[320] == "Apprendre" and by[321] == "Commencer" and by[322] == "Équiper", tostring(by[320]) .. " " .. tostring(by[321]) .. " " .. tostring(by[322]))
  ns.ConfortMark(320, "keep")
  check("recette marquée « à garder » (pour un autre personnage) : pas proposée à apprendre", (function() for _, x in ipairs(ns._BagUsable()) do if x.id == 320 then return false end end return true end)())
  ns.ConfortMark(320)
  KNOWN = true; RING[12] = 1
  check("recette déjà connue, les deux doigts pris : plus proposés", (function() for _, x in ipairs(ns._BagUsable()) do if x.id ~= 321 then return false end end return true end)())
  KNOWN = false
  -- Un parchemin seul dont l'effet dure : s'en servir plutôt que le détruire
  do
    ITEMS[324] = { "Parchemin long", 1, 25, 0, 4, 0 }; ITEMS[325] = { "Parchemin court", 1, 25, 0, 4, 0 }
    put(6, 324); put(7, 325); put(8, 324, 3)
    local oldConso = ns.ItemConso
    ns.ItemConso = function(id) if id == 324 then return "S", {}, 30 elseif id == 325 then return "S", {}, 10 end end
    local use, n324 = {}, 0
    for _, x in ipairs(ns._BagUsable()) do use[x.id] = x; if x.id == 324 then n324 = n324 + 1 end end
    check("parchemin seul, effet d'une demi-heure : « Utiliser », et la durée est dite", use[324] and use[324].verb == "Utiliser" and use[324].why:find("30 min", 1, true) ~= nil and n324 == 1, tostring(use[324] and use[324].verb) .. " " .. tostring(use[324] and use[324].why) .. " " .. n324 .. " " .. tostring((select(12, C_Item.GetItemInfo(324)))))
    check("effet trop court : pas proposé", use[325] == nil)
    ns.ItemConso = oldConso
    BAGS[0][6], BAGS[0][7], BAGS[0][8] = nil, nil, nil
  end
  GuildBankFrame = CreateFrame("Frame"); GuildBankFrame:Show()
  check("banque de guilde ouverte : un comptoir, aucune ligne « se servir »", #ns._BagUsable() == 0)
  GuildBankFrame:Hide(); GuildBankFrame = nil
  COMBAT = true; check("en combat : aucune ligne « se servir »", #ns._BagUsable() == 0); COMBAT = false
  MerchantFrame = CreateFrame("Frame"); MerchantFrame:Show()
  check("devant un marchand : aucune ligne « se servir » (le clic vendrait)", #ns._BagUsable() == 0)
  local c = {}; for _, x in ipairs(ns._BagCandidates()) do c[x.id] = true end
  check("un jouet n'est jamais proposé à jeter", not c[323] and c[100])
  -- Le plan en entier : ce qui partirait, et pourquoi le reste n'est jamais proposé
  do
    local plan = ns.BagPlan()
    local go = {}
    for _, g in ipairs(plan.go) do go[g.id] = g end
    check("le plan dit pourquoi un objet n'est jamais proposé", plan.kept[323] == "un jouet" and plan.kept[320] == "une recette" and plan.kept[321] ~= nil, tostring(plan.kept[323]) .. " / " .. tostring(plan.kept[320]) .. " / " .. tostring(plan.kept[321]))
    check("ce qui partirait : une ligne par objet, piles comptées ensemble, avec son niveau", go[100] and go[100].n == 2 and go[100].level >= 1 and go[100].level <= 3 and plan.kept[100] == nil, go[100] and go[100].n)
    local rows = ns.ItemReviewRows(false, "", nil, "plan")
    local heads, at, cur = {}, {}, nil
    for _, r in ipairs(rows) do if r.head then cur = r.key; heads[#heads + 1] = r.key else at[r.id] = { cur, r.extra } end end
    check("« Tes objets », vue plan : les niveaux puis « Jamais proposé »", heads[#heads] == "plan0" and heads[1]:find("^plan[123]$") ~= nil, table.concat(heads, " "))
    check("chaque objet gardé porte sa raison", at[323] and at[323][1] == "plan0" and at[323][2] == "un jouet" and at[100] and at[100][1] ~= "plan0", at[323] and at[323][2])
    local found = ns.ItemReviewRows(false, "jouet", nil, "plan")
    check("la recherche trouve par le nom ou par la raison", #found == 2 and found[2].id == 323, #found)
  end
  -- Devant le marchand, « Vendre » au lieu de « Jeter »
  local SOLD = {}
  C_Container.UseContainerItem = function(bg, s2) if BAGS[bg][s2] then SOLD[#SOLD + 1] = BAGS[bg][s2].itemID; BAGS[bg][s2] = nil end end
  for s2 = 6, 16 do put(s2, 101, 1) end
  LOOT = true; FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  local w3 = ns._BagsFull()
  local sellRow; for _, r in ipairs(rows(w3)) do if not r.x.kind and r.x.id == 100 then sellRow = r end end
  local before = #DELETED
  check("marchand ouvert : le bouton dit « Vendre »", sellRow and sellRow.btn.text:GetText() == "Vendre", sellRow and sellRow.btn.text:GetText())
  if sellRow then click(sellRow.btn) end
  check("clic : vendu, pas détruit", SOLD[1] == 100 and #DELETED == before)
  MerchantFrame:Hide()
  FireEvent("BAG_UPDATE_DELAYED"); pass(1)
  LOOT = true; put(5, 100, 2); FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  local first = rows(w3)[1]
  check("hors marchand : la ligne « se servir » vient en premier, avec le bouton du jeu posé dessus", first and first.x.kind == "use"
    and ns._BagUseButton() and ns._BagUseButton():IsShown() and ns._BagUseButton().x == first.x, first and first.x.kind)
  check("le bouton du jeu utilise cet objet-là", ns._BagUseButton():GetAttribute("item") == "item:" .. first.x.id and ns._BagUseButton():GetAttribute("type1") == "item")
  LOOT = false; FireEvent("LOOT_CLOSED"); pass(1)
  for _, fn in ipairs(w3._hooks.OnHide or {}) do fn(w3) end -- (le banc d'essai ne prévient pas quand une fenêtre se cache)
  check("fenêtre fermée : le bouton du jeu aussi", not ns._BagUseButton():IsShown())
  -- Faire de la place chez le marchand (24/12/2026)
  check("option éteinte : rien ne s'ouvre chez le marchand", (function() MerchantFrame:Show(); FireEvent("MERCHANT_SHOW"); pass(1); local o = w3:IsShown(); MerchantFrame:Hide(); return not o end)())
  local hadJunk = ns:ConfortOn("sellJunk"); ns:SetConfort("sellJunk", false); ns:SetConfort("roomShop", true); RunTimers(); pass(1)
  BAGS[0][16] = nil; BAGS[0][15] = nil; BAGS[0][14] = nil
  MerchantFrame:Show(); FireEvent("MERCHANT_SHOW"); pass(1)
  check("trois places libres : rien", not w3:IsShown())
  for s2 = 1, 14 do if not BAGS[0][s2] then put(s2, s2 == 5 and 100 or 101, s2 == 5 and 2 or 1) end end; FireEvent("MERCHANT_SHOW"); pass(1)
  check("deux places ou moins : la liste s'ouvre, titre « Faire de la place »", w3:IsShown() and w3.title:GetText() == "Faire de la place", w3.title:GetText())
  check("elle dit que tout reste rachetable", tostring(w3.hint:GetText()):find("rachetable", 1, true) ~= nil, w3.hint:GetText())
  SOLD = {}
  local n = ns._BagSellEasy()
  pass(4)
  check("« Vendre ce qui ne sert à rien » : les gris, 12 au plus, rien d'autre", n >= 1 and n <= 12 and #SOLD == n and (function() for _, id in ipairs(SOLD) do if id ~= 100 then return false end end return true end)(), n)
  -- Suite du 24/12/2026 : bouton sur le marchand, seuil, lignes cochées, confirmation
  do
    local sb = ns._RoomShopButton()
    put(5, 100, 2); put(14, 101, 3); FireEvent("BAG_UPDATE_DELAYED")
    check("un bouton sur la fenêtre du marchand, avec les places libres", sb and sb:IsShown() and sb.free == ns._BagNormalFree(), sb and sb.free)
    local function rowOf(id) for _, r in ipairs(rows(w3)) do if type(r) == "table" and r.x and not r.x.kind and r.x.id == id then return r end end end
    local lin = rowOf(101)
    check("chez le marchand : chaque ligne a sa case à cocher", lin ~= nil and lin.check:IsShown())
    SOLD = {}
    lin._scripts.OnClick(lin)
    local sell = ns._BagSellButton()
    check("une ligne cochée : le bouton devient « Vendre la sélection (1) » avec ce que le marchand en donne", sell ~= nil and tostring(sell.text:GetText()):find("Vendre la sélection (1) · ", 1, true) ~= nil, sell and sell.text:GetText())
    ns:SetConfort("roomAsk", true); RunTimers()
    if sell then click(sell) end
    check("option « confirmer » : un premier clic ne vend rien et demande « Sûr ? »", #SOLD == 0 and sell and tostring(sell.text:GetText()):find("^Sûr %? ") ~= nil, sell and sell.text:GetText())
    if sell then click(sell) end
    check("double-clic : toujours rien", #SOLD == 0)
    pass(1); if sell then click(sell) end; pass(2)
    check("second clic : seule la ligne cochée est vendue, pas l'objet gris", #SOLD == 1 and SOLD[1] == 101, table.concat(SOLD, ","))
    ns:SetConfort("roomAsk", false); RunTimers()
    -- Seuil
    FireEvent("MERCHANT_CLOSED"); MerchantFrame:Hide(); pass(1)
    for s2 = 1, 16 do BAGS[0][s2] = nil end
    for s2 = 1, 11 do put(s2, s2 == 5 and 100 or 101, 1) end
    MerchantFrame:Show(); FireEvent("MERCHANT_SHOW"); pass(1)
    check("cinq places libres, seuil à deux : rien", not w3:IsShown())
    FireEvent("MERCHANT_CLOSED"); ns:SetConfort("roomShopAt", 5); RunTimers()
    FireEvent("MERCHANT_SHOW"); pass(1)
    check("seuil réglé à cinq places : la liste s'ouvre", w3:IsShown())
    FireEvent("MERCHANT_CLOSED"); pass(1)
    ns:SetConfort("sellJunk", true); RunTimers()
    FireEvent("MERCHANT_SHOW"); pass(0.3)
    check("vente des gris allumée : la liste attend qu'elle soit passée", not w3:IsShown())
    pass(1); check("l'objet gris vendu a fait la place : la liste ne s'ouvre pas pour rien", ns._BagNormalFree() == 6 and not w3:IsShown(), ns._BagNormalFree())
    ns:SetConfort("sellJunk", false); ns:SetConfort("roomShopAt", 2); RunTimers()
    click(sb); check("clic sur le bouton du marchand : la liste s'ouvre", w3:IsShown())
    ns:SetConfort("roomShopBtn", false); RunTimers()
    check("bouton éteint dans les réglages : caché", not sb:IsShown())
    ns:SetConfort("roomShopBtn", true); RunTimers()
    for s2 = 12, 14 do put(s2, 101, 1) end
  end
  FireEvent("MERCHANT_CLOSED"); MerchantFrame:Hide(); pass(1)
  check("marchand quitté : la liste se ferme", not w3:IsShown())
  ns:ShowMakeRoom(); pass(1)
  check("« Faire de la place maintenant » : s'ouvre où que tu sois, sans rien à ramasser", w3:IsShown() and tostring(w3.hint:GetText()):find("sans rien perdre", 1, true) ~= nil, w3.hint:GetText())
  check("hors marchand : rien n'est vendu d'un coup", ns._BagSellEasy() == 0)
  w3:Hide(); ns:SetConfort("roomShop", false); ns:SetConfort("sellJunk", hadJunk)
  ns:SetConfort("bagsUse", false); check("option éteinte : aucune ligne « se servir »", #ns._BagUsable() == 0); ns:SetConfort("bagsUse", true)
  BAGS = keep
  C_Item.GetItemInfo, C_Container.GetContainerItemQuestInfo, GetInventoryItemID = oldInfo, oldQ, oldInv
  ns.RecipeTaughtBy, ns.RecipeBySpell, ns.MyProfessionRanks, ns.RecipeKnown = oldTaught, oldBy, oldRanks, oldKnown
  C_TooltipInfo.GetBagItem = function() return { lines = {} } end
end
-- Avant de détruire : une note sous la fenêtre du jeu dit à quoi l'objet sert encore
ns:SetConfort("destroyWarn", true)
StaticPopup1 = CreateFrame("Frame"); StaticPopup1.which = "DELETE_ITEM"; StaticPopup1:Show()
local oldCursor = GetCursorInfo
GetCursorInfo = function() return "item", 17020 end
FireEvent("DELETE_ITEM_CONFIRM", "Poudre des arcanes", 1, 0, 0); pass(0.1)
local dn, dfor = ns._DestroyNote()
check("détruire la poudre des arcanes : la note le dit composant de tes sorts", dn and dn:IsShown() and dfor == 17020 and tostring(dn.body:GetText()):find("Composant de tes sorts", 1, true) ~= nil, dn and dn.body:GetText())
StaticPopup1:Hide(); dn._scripts.OnUpdate(dn, 0.3) -- (le test ne fait pas tourner les images : on avance à la main)
check("fenêtre du jeu fermée : la note s'en va", not dn:IsShown())
GetCursorInfo = function() return "item", 101 end
StaticPopup1:Show(); FireEvent("DELETE_ITEM_CONFIRM", "Lin", 1, 0, 0); pass(0.1)
check("objet sans usage connu : pas de note", not dn:IsShown())
StaticPopup1:Hide(); GetCursorInfo = oldCursor; ns:SetConfort("destroyWarn", false)
FireEvent("LOOT_CLOSED"); check("butin fermé : fenêtre fermée", not win:IsShown())

-- Objets de quête oubliés (objet 182 : quête 6)
DONE, LOG = {}, {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] or false end
C_QuestLog.IsOnQuest = function(q) return LOG[q] or false end
BAGS = { [0] = {} }; put(1, 182); put(2, 104)
check("quête pas faite : objet gardé", #ns._QuestLeftovers() == 0)
DONE[6] = true
check("quête rendue : proposé ; objet de quête inconnu : jamais", #ns._QuestLeftovers() == 1 and ns._QuestLeftovers()[1].id == 182)
LOG[6] = true; check("quête de nouveau dans le journal : gardé", #ns._QuestLeftovers() == 0); LOG[6] = nil
STARTS = 182; check("objet qui donne une quête : gardé", #ns._QuestLeftovers() == 0); STARTS = nil
ns:ShowQuestLeftovers()
w = FORGEVERQuestLeftovers
click(rows(w)[1].btn); check("premier clic : confirmation", #DELETED == 1)
click(rows(w)[1].btn); check("double-clic : rien n'est jeté (le second clic ne compte qu'après une demi-seconde)", #DELETED == 1)
pass(1); click(rows(w)[1].btn); pass(1); check("deuxième clic : jeté", #DELETED == 2 and DELETED[2] == 182 and #rows(w) == 0)
w:Hide()

---------------------------------------------------------------------------
-- Butin à l'écran
---------------------------------------------------------------------------
local LIN = "|cffffffff|Hitem:101::::::::60:::::|h[Lin]|h|r"
check("butin à l'écran : coupé pour tous depuis le 25/12/2026", ns:Confort("lootToast") == false)
ns:SetConfort("lootToast", true)
local n0 = #ns._LootToasts()
FireEvent("CHAT_MSG_LOOT", "Vous recevez le butin : " .. LIN .. ".")
check("objet blanc montré au départ", #ns._LootToasts() == n0 + 1)
ns:SetConfort("lootFeedQuality", 2)
FireEvent("CHAT_MSG_LOOT", "Vous recevez le butin : " .. LIN .. ".")
check("« verts et mieux » : l'objet blanc est passé", #ns._LootToasts() == n0 + 1)
ns:SetConfort("lootFeedQuality", 0)
local function last() local t = ns._LootToasts(); return t[#t] and plain(t[#t].name:GetText()) or "" end
NOW = NOW + 10; MONEY = MONEY + 250; FireEvent("PLAYER_MONEY")
local n1 = #ns._LootToasts()
check("gain sans message de butin (vente) : rien", not last():find("+ 2", 1, true))
NOW = NOW + 5; FireEvent("CHAT_MSG_MONEY", "Vous ramassez 5 pièces d'argent."); MONEY = MONEY + 500; NOW = NOW + 0.2; FireEvent("PLAYER_MONEY")
check("or ramassé : la somme", last():find("^%+ 5") ~= nil, last())
SKILL_RANK_UP = "Votre compétence en %1$s est passée à %2$d."
local name, rank = ns._SkillGain("Votre compétence en Épées est passée à 134.")
check("progrès lu", name == "Épées" and rank == 134)
check("autre message : ignoré", ns._SkillGain("Vous avez appris : Épées.") == nil)
FireEvent("CHAT_MSG_SKILL", "Votre compétence en Épées est passée à 135."); check("arme : montrée", last() == "Épées 135", last())
FireEvent("CHAT_MSG_SKILL", "Votre compétence en Dépeçage est passée à 281."); check("métier : montré", last() == "Dépeçage 281", last())
ns:SetConfort("lootFeedSkillProf", false)
FireEvent("CHAT_MSG_SKILL", "Votre compétence en Dépeçage est passée à 282."); check("métier coupé : rien", last() == "Dépeçage 281")
FireEvent("CHAT_MSG_SKILL", SECRET); check("message secret : ignoré", last() == "Dépeçage 281")
OneForAllDB = { qol = { lootFeed = true } }
local old = C_AddOns.IsAddOnLoaded
C_AddOns.IsAddOnLoaded = function(x) return x == "OneForAll" or old(x) end
FireEvent("CHAT_MSG_SKILL", "Votre compétence en Épées est passée à 136."); check("OneForAll installé : montré quand même", last() == "Épées 136", last())
C_AddOns.IsAddOnLoaded = old
ns:MoveLootToasts(); ns:TestLootToasts(); ns:MoveLootToasts(true)
check("place et essai sans erreur", true)
ns:SetConfort("lootToast", false); local t0 = #ns._LootToasts()
FireEvent("CHAT_MSG_SKILL", "Votre compétence en Épées est passée à 137."); FireEvent("CHAT_MSG_LOOT", "Vous recevez le butin : " .. LIN .. ".")
check("option coupée : plus rien", #ns._LootToasts() == t0)

---------------------------------------------------------------------------
-- Techniques de familier (bête 1933 imaginaire : Morsure 2 ; données réelles contrôlées à part)
---------------------------------------------------------------------------
local ok = true
for npc, s in pairs(ns.PET_TEACHERS) do
  for n, r in s:gmatch("(%d+):(%d+)") do
    local d = ns.PET_TEACH[tonumber(n)]
    local top = d and select(2, d[4]:gsub("%d+", "")) or 0
    if tonumber(r) > top then ok = false end
  end
end
check("données : chaque bête enseigne un rang connu", ok and #ns.PET_TEACH > 15)
UNITS = { player = { level = 40 } }
UnitLevel = function(u) return UNITS[u] and UNITS[u].level or 0 end
UnitGUID = function(u) return UNITS[u] and UNITS[u].guid end
UnitName = function(u) return UNITS[u] and UNITS[u].name end
UnitExists = function(u) return UNITS[u] ~= nil end
UnitIsDead = function(u) return UNITS[u] and UNITS[u].dead or false end
UnitCreatureFamily = function(u) return UNITS[u] and UNITS[u].family end
ns.PET_TEACHERS[999001], ns.PET_TEACHERS[999002], ns.PET_TEACHERS[999003] = "1:2", "4:2", "1:3"
local function beast(npc, level) return { guid = "Creature-0-4440-1-30-" .. npc .. "-0000123456", level = level or 20, name = "Loup gris" } end
UNITS.nameplate1 = beast(999001)
local TOP = 2; ns.PetTopRank = function() return TOP end -- (le plus haut rang possible à ce niveau)
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); check("un mage n'écoute rien", ns._PetTeachCard() == nil)
PLAYER.class = "HUNTER"; ns:SetConfort("petTeach", false); ns:SetConfort("petTeach", true); pass(6)
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); check("chasseur sans familier : rien", ns._PetTeachCard() == nil)
UNITS.pet = { family = "Loup", name = "Croc", level = 40 }
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
local card = ns._PetTeachCard()
check("bête qui enseigne un rang inconnu : carte", card and card:IsShown() and card.title:GetText() == "Loup gris enseigne Morsure (rang 2)", card and card.title:GetText())
check("pour quel familier", card and card.sub:GetText():find("Croc", 1, true) ~= nil)
pass(11); check("partie après dix secondes", not card:IsShown())
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); check("même sorte de bête : pas deux fois de suite", not card:IsShown())
NOW = NOW + 1000; KNOWN[17262] = true; TOP = 3
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); check("rang déjà connu : rien", not card:IsShown())
UNITS.target = beast(999002); FireEvent("PLAYER_TARGET_CHANGED"); check("technique peu utile : rien", not card:IsShown())
UNITS.target = beast(999003, 55); FireEvent("PLAYER_TARGET_CHANGED"); check("bête de plus haut niveau : rien", not card:IsShown())
UNITS.target = beast(999003); UNITS.target.guid = SECRET; FireEvent("PLAYER_TARGET_CHANGED"); check("identifiant secret : rien", not card:IsShown())
INSIDE = true; UNITS.target = beast(999003); FireEvent("PLAYER_TARGET_CHANGED"); check("en donjon : rien", not card:IsShown()); INSIDE = false
PETBOOK = { 17263 }; FireEvent("PLAYER_TARGET_CHANGED"); check("le familier l'utilise déjà : rien", not card:IsShown()); PETBOOK = {}
FireEvent("CHAT_MSG_SYSTEM", "Vous avez appris : |Hspell:17263|h[Morsure]|h."); FireEvent("PLAYER_TARGET_CHANGED")
check("apprise à l'instant : rien", not card:IsShown())
KNOWN[17262] = nil; UNITS.target = beast(999001); FireEvent("PLAYER_TARGET_CHANGED"); check("rang inférieur : rien au départ", not card:IsShown())
ns:SetConfort("petTeachLower", true); FireEvent("PLAYER_TARGET_CHANGED"); check("« tous les rangs » : signalé", card:IsShown())
click(card, "RightButton"); NOW = NOW + 901 - 2; UNITS.target = beast(999002); FireEvent("PLAYER_TARGET_CHANGED"); check("pause de 15 minutes", not card:IsShown())
ns:SetConfort("petTeach", false); NOW = NOW + 5000; FireEvent("PLAYER_TARGET_CHANGED"); check("option coupée : rien", not card:IsShown())

-- Lignes vers les options déjà présentes
for _, k in ipairs({ "cdAlert", "trainerAlert", "petAlert", "dungeonWindow", "bossAlert", "lootToast" }) do
  local r = ns.ConfortRow(k)
  ns:SetConfort(k, false); local off = ns.opts[k] == false; ns:SetConfort(k, true)
  check("même réglage que dans les Options : " .. k, r and r.opt == k and off and ns.opts[k] == true)
end

---------------------------------------------------------------------------
-- Sacs pleins, suite (24/12/2026) : ce qui n'est pas entré, butin de quête, un seul butin laissé, échange qui vaut la peine
---------------------------------------------------------------------------
do
  local w = ns._BagsFull()
  for _, k in ipairs({ "bagsFull", "bagsLowOnly" }) do ns:SetConfort(k, true) end
  ns:SetConfort("bagsUse", false); ns:SetConfort("bagsWorth", false); RunTimers()
  ITEMS[400] = { "Lettre", 1, 30, 15, 0, 0 }; ITEMS[401] = { "Étoffe de quête", 1, 1, 7, 5, 0 }; ITEMS[402] = { "Babiole", 1, 3, 15, 0, 0 }; ITEMS[403] = { "Bijou", 2, 900, 15, 0, 0 }
  local oldNoUse = ns.ItemNoUse; ns.ItemNoUse = function() return false end
  BAGS = { [0] = {} }
  for s2 = 1, 16 do put(s2, 101, 20) end
  LOOT = false; FireEvent("LOOT_CLOSED"); w:Hide()
  -- Les messages du jeu
  ERR_QUEST_FAILED_BAG_FULL = "%s a échoué : l'inventaire est plein."
  ERR_BAG_FULL = "Ce sac est plein."
  check("message de quête qui porte le nom de la quête : reconnu", ns._BagFullMessage("Les loups (fin) a échoué : l'inventaire est plein.") == true)
  check("autre message : non", ns._BagFullMessage("Les loups a échoué.") == false)
  check("« ce sac est plein » sans rien prendre : non (tu ranges tes sacs)", ns._BagFullMessage(ERR_BAG_FULL) == false)
  -- Courrier : l'objet est nommé, avec sa provenance
  GetInboxItem = function(i, a) if i == 2 and a == 1 then return "Lettre", 400, 1, 3 end end
  ns._BagTaking.TakeInboxItem(2, 1)
  check("« ce sac est plein » juste après une prise : oui", ns._BagFullMessage(ERR_BAG_FULL) == true)
  FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  local h = tostring(w.hint:GetText())
  check("courrier qui n'entre pas : la fenêtre nomme l'objet et dit d'où il vient", w:IsShown() and h:find("Lettre", 1, true) and h:find("x3", 1, true) and h:find("(courrier)", 1, true) ~= nil, h)
  BAGS[0][16] = nil; FireEvent("BAG_UPDATE_DELAYED")
  h = tostring(w.hint:GetText())
  check("place faite : elle dit de reprendre cet objet-là", h:find("Place faite", 1, true) and h:find("Lettre", 1, true) ~= nil, h)
  pass(7); check("puis elle se range", not w:IsShown())
  -- Tout un courrier d'un coup : la première pièce jointe entre, la seconde non
  put(16, 101, 20)
  local MAIL = { { "Lettre", 400, 1, 1 }, { "Babiole", 402, 1, 4 } }
  GetInboxItem = function(i, a) if i == 3 and MAIL[a] then return table.unpack(MAIL[a]) end end
  ns._BagTaking.AutoLootMailItem(3); MAIL[1] = nil
  FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("courrier pris d'un coup : c'est la pièce restée dans le courrier qui est nommée", tostring(w.hint:GetText()):find("Babiole|r x4 (courrier)", 1, true) ~= nil, w.hint:GetText())
  w:Hide(); BAGS[0][16] = nil
  -- Une prise ancienne ne sert plus
  put(16, 101, 20); pass(5)
  FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("prise trop ancienne : message sans nom", w:IsShown() and tostring(w.hint:GetText()):find("Un objet n'a pas pu entrer", 1, true) ~= nil, w.hint:GetText())
  w:Hide()
  -- Récompense de quête : deux objets, une seule case libre
  BAGS[0][16] = nil
  GetQuestItemLink = function(kind, i) return kind == "choice" and i == 2 and "|Hitem:403|h[Bijou]|h" or "|Hitem:400|h[Lettre]|h" end
  GetNumQuestRewards = function() return 1 end
  ns._BagTaking.GetQuestReward(2)
  FireEvent("UI_ERROR_MESSAGE", 1, "Les loups a échoué : l'inventaire est plein."); pass(1)
  h = tostring(w.hint:GetText())
  check("récompense à deux objets, une case libre : la fenêtre s'ouvre quand même", w:IsShown() and h:find("Bijou", 1, true) and h:find("(récompense de quête)", 1, true) ~= nil, h)
  put(16, 101, 20); FireEvent("BAG_UPDATE_DELAYED")
  check("sacs pleins : elle dit qu'il faut deux cases", tostring(w.hint:GetText()):find("Il te faut 2 cases", 1, true) ~= nil, w.hint:GetText())
  BAGS[0][16] = nil; FireEvent("BAG_UPDATE_DELAYED")
  check("une case libre sur deux : pas encore « place faite »", tostring(w.hint:GetText()):find("Place faite", 1, true) == nil, w.hint:GetText())
  BAGS[0][15] = nil; FireEvent("BAG_UPDATE_DELAYED"); pass(1) -- (mouvements trop proches : regroupés, 25/12/2026)
  check("deux cases libres : place faite", tostring(w.hint:GetText()):find("Place faite", 1, true) ~= nil, w.hint:GetText())
  w:Hide(); put(15, 101, 20); put(16, 101, 20)
  -- Achat, rachat, banque, jet gagné
  GetMerchantItemLink = function() return "|Hitem:402|h[Babiole]|h" end
  ns._BagTaking.BuyMerchantItem(1, 5)
  FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("achat qui n'entre pas : nommé", tostring(w.hint:GetText()):find("Babiole|r x5 (achat)", 1, true) ~= nil, w.hint:GetText())
  w:Hide()
  BankFrame = CreateFrame("Frame"); BankFrame:Show()
  BAGS[-1] = { [3] = { itemID = 403, stackCount = 1, hyperlink = "|Hitem:403|h[x]|h" } }
  ns._BagTaking.UseContainerItem(0, 1); pass(3)
  ns._BagTaking.UseContainerItem(-1, 3)
  FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("banque : seul l'objet sorti de la banque est nommé", tostring(w.hint:GetText()):find("Bijou", 1, true) and tostring(w.hint:GetText()):find("(banque)", 1, true) ~= nil, w.hint:GetText())
  w:Hide(); BankFrame:Hide(); BankFrame = nil; BAGS[-1] = nil
  FireEvent("LOOT_ITEM_ROLL_WON", "|Hitem:403|h[Bijou]|h", 1); pass(4)
  FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("jet gagné, l'objet arrive quatre secondes après et n'entre pas : nommé", w:IsShown() and tostring(w.hint:GetText()):find("(jet gagné)", 1, true) ~= nil, w.hint:GetText())
  w:Hide(); pass(8)

  -- Devant un butin : deux objets par terre
  local SLOTS = { { 402, 1 }, { 401, 1 } }
  GetNumLootItems = function() return LOOT and #SLOTS or 0 end
  GetLootSlotLink = function(i) return LOOT and SLOTS[i] and "|Hitem:" .. SLOTS[i][1] .. "|h[x]|h" end
  local FLAG = {}
  GetLootSlotInfo = function(i) return 1, "x", SLOTS[i] and SLOTS[i][2] or 1, nil, 1, false, FLAG[i] or false, nil, false end
  local closed = 0; CloseLoot = function() closed = closed + 1 end
  LOOT = true; FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  local lb = ns._BagLeaveButton()
  check("deux butins qui valent moins que tes objets : « Laisser ce butin »", w:IsShown() and lb:IsShown() and lb.text:GetText() == "Laisser ce butin" and tostring(w.hint:GetText()):find("Babiole", 1, true) ~= nil, w.hint:GetText())
  click(lb)
  check("clic : seul celui-ci est laissé, le suivant est pesé, le butin reste ouvert", closed == 0 and w:IsShown() and tostring(w.hint:GetText()):find("Étoffe de quête", 1, true) ~= nil and lb.text:GetText() == "Laisser le butin", w.hint:GetText())
  -- Le jeu dit que la case est un objet de quête : jamais « à laisser »
  FLAG[2] = true; FireEvent("BAG_UPDATE_DELAYED")
  check("butin que le jeu dit « de quête » (une étoffe) : plus de bouton pour le laisser, et la fenêtre le dit", not lb:IsShown() and tostring(w.hint:GetText()):find("Une quête le demande", 1, true) ~= nil, w.hint:GetText())
  FLAG[2] = nil
  local oldQuests = ns.ItemQuests
  ns.ItemQuests = function(id) return id == 401 and { { state = "on" } } or {} end
  FireEvent("BAG_UPDATE_DELAYED")
  check("butin demandé par une quête de ton journal : pareil", not lb:IsShown())
  ns.ItemQuests = oldQuests
  -- Fermée par toi : elle ne revient pas pour ce butin
  w:Hide(); for _, fn in ipairs(w._hooks.OnHide or {}) do fn(w) end
  FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("fermée par toi devant le butin : elle ne revient pas", not w:IsShown())
  LOOT = false; FireEvent("LOOT_CLOSED")
  LOOT = true; FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("butin suivant : elle revient, et le butin laissé avant est de nouveau pesé", w:IsShown() and tostring(w.hint:GetText()):find("Babiole", 1, true) ~= nil, w.hint:GetText())
  LOOT = false; FireEvent("LOOT_CLOSED")
  -- Option : seulement quand l'échange en vaut la peine
  ns:SetConfort("bagsWorth", true); RunTimers()
  SLOTS = { { 402, 1 } }
  LOOT = true; FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("option « en vaut la peine », butin qui vaut moins que tout : la fenêtre reste fermée", not w:IsShown())
  SLOTS = { { 403, 1 } }
  FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("butin qui vaut plus : elle s'ouvre et dit ce que tu y gagnes", w:IsShown() and tostring(w.hint:GetText()):find("de plus que le premier objet", 1, true) ~= nil, w.hint:GetText())
  LOOT = false; FireEvent("LOOT_CLOSED")
  SLOTS = { { 402, 1 } }; FLAG[1] = true
  LOOT = true; FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("butin de quête sans valeur : elle s'ouvre", w:IsShown())
  LOOT = false; FireEvent("LOOT_CLOSED"); FLAG[1] = nil
  put(15, 101, 5); put(16, 101, 5)
  local oldMax = C_Item.GetItemMaxStackSizeByID; C_Item.GetItemMaxStackSizeByID = function() return 20 end
  LOOT = true; FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
  check("deux piles à regrouper : elle s'ouvre et dit « sans rien perdre »", w:IsShown() and tostring(w.hint:GetText()):find("sans rien perdre", 1, true) ~= nil, w.hint:GetText())
  LOOT = false; FireEvent("LOOT_CLOSED")
  C_Item.GetItemMaxStackSizeByID = oldMax
  ns:SetConfort("bagsWorth", false); RunTimers(); ns.ItemNoUse = oldNoUse
end

---------------------------------------------------------------------------
-- Faire de la place, suite (24/12/2026) : « à vendre » toujours listé, objets sans valeur, dernier recours, clic sur la ligne
---------------------------------------------------------------------------
do
  local w = ns._BagsFull()
  ITEMS[410] = { "Épée bleue marquée", 3, 900, 2, 7, 0 }; ITEMS[411] = { "Caillou", 1, 0, 15, 0, 0 }; ITEMS[412] = { "Gemme utile", 1, 0, 15, 0, 0 }
  ITEMS[413] = { "Minerai", 1, 20, 7, 7, 0 }; ITEMS[414] = { "Griffe demandée", 1, 20, 7, 7, 0 }; ITEMS[415] = { "Recette marquée", 1, 0, 9, 1, 0 }
  local oldNoUse, oldReasons = ns.ItemNoUse, ns.ItemReasons
  ns.ItemNoUse = function(id) return id == 411 end
  ns.ItemReasons = function(id)
    if id == 413 then return { { "Sert à ton métier : Forge", true, "prof" } } end
    if id == 414 then return { { "Pour ta quête « Griffes »", true } } end
    return {}
  end
  BAGS = { [0] = {} }
  put(1, 101, 20); put(2, 410, 1, true); put(3, 411); put(4, 412); put(5, 413, 5); put(6, 414); put(7, 415)
  ns.ConfortMark(410, "junk"); ns.ConfortMark(415, "junk")
  ns:SetConfort("planLast", false); RunTimers()
  local function ids() local t = {}; for _, x in ipairs(ns._BagCandidates()) do t[#t + 1] = x.id end return table.concat(t, ",") end
  local function cand(id) for _, x in ipairs(ns._BagCandidates()) do if x.id == id then return x end end end
  check("hors marchand : la recette marquée et le caillou, sans valeur, en premier ; l'épée bleue marquée « à vendre » à sa place selon son prix ; jamais la gemme utile, le minerai de ton métier ni l'objet de quête",
    ids() == "415,411,101,410", ids())
  check("l'objet sans prix est dit « sans valeur » et compte pour zéro", cand(411).free == true and cand(411).value == 0)
  MerchantFrame:Show()
  check("chez le marchand : ce qui n'a pas de prix n'est pas proposé (il n'en veut pas)", ids() == "410,101", ids())
  MerchantFrame:Hide()
  ns:SetConfort("planLast", true); RunTimers()
  check("option « en dernier recours » : le minerai de ton métier vient tout à la fin, jamais l'objet de quête", ids() == "415,411,101,410,413", ids())
  check("avec son usage", cand(413).last == true and cand(413).why == "Sert à ton métier : Forge" and cand(413).first == nil)
  ns:ShowMakeRoom(); pass(1)
  local function rowOf(id) for off = 0, 3 do w.off = off; FireEvent("BAG_UPDATE_DELAYED"); for _, r in ipairs(rows(w)) do if type(r) == "table" and r.x and r.x.id == id then return r end end end end
  local r = rowOf(411)
  check("dans la fenêtre : « sans valeur » sur la ligne", r ~= nil and tostring(r.info:GetText()):find("sans valeur", 1, true) ~= nil, r and r.info:GetText())
  r._scripts.OnClick(r)
  check("clic sur la ligne hors marchand : l'objet clignote dans tes sacs", ns._BagShown() == 411)
  pass(7); check("six secondes plus tard : plus rien ne clignote", ns._BagShown() == nil)
  r = rowOf(413)
  local before = #DELETED
  check("dernier recours : usage écrit sur la ligne", r ~= nil and tostring(r.info:GetText()):find("Sert à ton métier", 1, true) ~= nil, r and r.info:GetText())
  click(r.btn)
  check("le jeter demande deux clics", #DELETED == before and r.btn.text:GetText() == "Sûr ?")
  pass(6); w:Hide()
  -- Un repas ou une potion dépassés partent « en premier », avec la règle « aucun usage trouvé »
  local oldOut = ns.ItemOutgrown
  ns.ItemOutgrown = function(id) return id == 101 end
  check("règle éteinte : un repas dépassé reste « si besoin »", cand(101).first == nil)
  ns:SetConfort("planNoUse", true); RunTimers()
  check("règle allumée : il part en premier, et la ligne dit « dépassé pour toi »", cand(101).first == "dépassé pour toi", cand(101).first)
  ns:SetConfort("planNoUse", false); RunTimers(); ns.ItemOutgrown = oldOut
  ns.ConfortMark(410); ns.ConfortMark(415)
  ns:SetConfort("planLast", false); RunTimers(); ns.ItemNoUse, ns.ItemReasons = oldNoUse, oldReasons
end
check("aucun sort lancé, aucun objet jeté sans clic", CASTS == 0 and #DELETED == 2)
print(fails == 0 and "CONFORT OUTILS OK" or fails .. " ÉCHEC(S)")
if fails > 0 then os.exit(1) end
