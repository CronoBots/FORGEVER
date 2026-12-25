-- Audit du 25/12/2026, sacs et objets : bouton « Vendre » sans marchand, métiers pas encore lus, bouton du jeu détaché de
-- la fenêtre, fenêtre qui suit les sacs, regroupement en plusieurs clics, pièces à suffixe, infobulles et fiche.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "MAGE", level = 40, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
SHIFT, COMBAT = false, false
IsShiftKeyDown = function() return SHIFT end
InCombatLockdown = function() return COMBAT end
hooksecurefunc = function(a, b, c)
  if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = old(...); b(...); return r end
  else local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
end
function MockFrame:UnregisterEvent(e) self._events[e] = nil end
function MockFrame:UnregisterAllEvents() self._events = {} end
function MockFrame:GetLeft() return 100 end
function MockFrame:SetAttribute(k, v) rawset(self, "_attr", rawget(self, "_attr") or {}); self._attr[k] = v end
function MockFrame:GetAttribute(k) local a = rawget(self, "_attr"); return a and a[k] end
function MockFrame:GetTop() return 500 end
function MockFrame:GetWidth() return 236 end
function MockFrame:GetHeight() return 48 end
function MockFrame:SetAllPoints(o) rawset(self, "_all", o) end
function MockFrame:IsMouseOver() return false end
function MockFrame:HasFocus() return false end
-- (les accroches d'un cadre, que le faux jeu ne lance pas de lui-même)
local function hooks(f, n) for _, fn in ipairs(f._hooks[n] or {}) do fn(f) end end
local REAL_AFTER = C_Timer.After
C_Timer.NewTimer = function(d, fn) local t = {}; function t:Cancel() self.off = true end; REAL_AFTER(d, function() if not t.off then fn() end end); return t end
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
ChatFrame1, ChatFrame2 = CreateFrame("Frame"), CreateFrame("Frame")
for _, f in ipairs({ ChatFrame1, ChatFrame2 }) do f.AddMessage = function() end end
ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function plain(x) return (tostring(x):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); pass(20)
local function click(b, btn) b._scripts.OnClick(b, btn or "LeftButton") end
local function rows(w) local out = {}; for _, r in ipairs(w.rows) do if r:IsShown() then out[#out + 1] = r end end return out end

local MAX, SOLD, PROFS = {}, {}, {}
C_Item.GetItemMaxStackSizeByID = function(id) return MAX[id] or 1 end
C_Container.UseContainerItem = function(b, s) if BAGS[b][s] then SOLD[#SOLD + 1] = BAGS[b][s].itemID; BAGS[b][s] = nil end end
ns.MyProfessions = function() return PROFS end
ns.MyProfessionRanks = function() local t = {}; for _, p in ipairs(PROFS) do t[p.skillLine] = p.rank end return t end
local function find(w, id) for _, r in ipairs(rows(w)) do if r.x and r.x.id == id then return r end end end
local function listed(id) for _, x in ipairs(ns._BagCandidates()) do if x.id == id then return true end end return false end

-- Métiers pas encore lus : un composant n'est pas proposé, et la fenêtre se complète d'elle-même
ITEMS[2592] = { "Étoffe de laine", 1, 33, 7, 5, 0 }
BAGS = { [0] = {} }
put(1, 100, 2); put(2, 2592, 20); put(3, 101, 10)
PROFS = { { name = "Couture", rank = 200, max = 225, skillLine = 197 } }
check("métiers pas encore lus", ns.ItemUsesReady() == false)
ns:SetConfort("sellJunk", false)
check("bagsFull éteint au départ", ns:ConfortOn("bagsFull") == false)
ns:ShowMakeRoom()
local w = ns._BagsFull()
check("en attendant : seul l'objet gris est proposé", w:IsShown() and listed(100) and not listed(2592) and not listed(101))
check("le plan dit pourquoi", ns.BagPlan().kept[2592] == "métiers en cours de lecture", ns.BagPlan().kept[2592])
ITEMS[109] = { "Babiole", 1, 7, 15, 0, 0 }; put(4, 109)
pass(12)
check("métiers lus : la fenêtre ouverte s'est complétée", ns.ItemUsesReady() and find(w, 109) ~= nil and not find(w, 2592))
check("la laine sert à ton métier", tostring(ns.BagPlan().kept[2592]):find("Couture", 1, true) ~= nil, ns.BagPlan().kept[2592])
check("« Tes objets » : rangée tout de suite dans ton métier", ns.ItemPurpose(2592) == "prof")
PROFS = {}

-- La fenêtre suit les sacs même quand « Sacs pleins » est éteint ; mouvements rapprochés regroupés
put(5, 108); FireEvent("BAG_UPDATE_DELAYED")
check("option éteinte : la liste suit les sacs", find(w, 108) ~= nil)
do
  local n, old = 0, w.List
  w.List = function(...) n = n + 1; return old(...) end
  pass(1)
  for _ = 1, 10 do FireEvent("BAG_UPDATE_DELAYED") end
  pass(1)
  check("dix mouvements d'affilée : deux redessins", n == 2, n)
  MerchantFrame = CreateFrame("Frame"); MerchantFrame:Show(); FireEvent("MERCHANT_SHOW"); pass(1)
  check("marchand ouvert : « Vendre »", find(w, 109).btn.text:GetText() == "Vendre")
  put(6, 100, 3); put(7, 100, 4); put(8, 100, 5); FireEvent("BAG_UPDATE_DELAYED"); pass(1); n = 0
  local k = ns._BagSellEasy()
  for _ = 1, 10 do FireEvent("BAG_UPDATE_DELAYED"); pass(0.05) end
  pass(3)
  check("vente groupée : redessinée à la fin seulement", k >= 4 and #SOLD == k and n == 1, k .. " " .. n)
  w.List = old
end

-- Marchand parti : un bouton « Vendre » ne jette jamais
put(1, 100, 2); FireEvent("BAG_UPDATE_DELAYED"); pass(1)
do
  local r = find(w, 100)
  check("ligne « Vendre » affichée", r and r.btn.text:GetText() == "Vendre")
  MerchantFrame:Hide()
  click(r.btn)
  check("marchand parti : le clic ne détruit rien", #DELETED == 0 and BAGS[0][1] ~= nil)
  check("le bouton dit maintenant « Jeter »", find(w, 100).btn.text:GetText() == "Jeter")
  MerchantFrame:Show(); FireEvent("MERCHANT_SHOW"); pass(1); MerchantFrame:Hide(); FireEvent("MERCHANT_CLOSED"); pass(1)
  check("marchand fermé : la fenêtre s'est redessinée seule", find(w, 100).btn.text:GetText() == "Jeter")
end

-- Regrouper : une paire qui tient d'abord ; sinon plusieurs clics, dits
MAX[101] = 20
BAGS = { [0] = {} }; put(1, 101, 12); put(2, 101, 12); put(3, 101, 12)
local m = ns._BagLossless()[1]
check("trois piles de 12 : plusieurs clics, annoncés", m and m.kind == "merge" and m.more == true)
FireEvent("BAG_UPDATE_DELAYED"); pass(1)
check("la ligne le dit", plain(find(w, 101).info and find(w, 101).info:GetText() or ""):find("plusieurs clics", 1, true) ~= nil, find(w, 101).info and find(w, 101).info:GetText())
BAGS[0][3].stackCount = 4
m = ns._BagLossless()[1]
check("12, 12 et 4 : la petite pile entre d'un clic", m and m.n == 4 and not m.more)

-- « Place faite » : la fermeture automatique ne touche pas la fenêtre rouverte à la main
w:Hide(); ns:SetConfort("bagsFull", true); ERR_INV_FULL = "Les sacs sont pleins."; pass(1)
BAGS = { [0] = {} }; for s = 1, 16 do put(s, 100, s) end
FireEvent("UI_ERROR_MESSAGE", 1, ERR_INV_FULL); pass(1)
check("sacs pleins : fenêtre ouverte", w:IsShown())
BAGS[0][16] = nil; FireEvent("BAG_UPDATE_DELAYED"); pass(1)
ns:ShowMakeRoom(); pass(7)
check("rouverte à la main : elle reste", w:IsShown())
w:Hide()

-- Bouton du jeu : posé à l'écran, jamais attaché à la ligne
RING = {}
GetInventoryItemID = function(_, slot) return slot == 16 and 1 or RING[slot] end
ITEMS[322] = { "Anneau", 1, 25, 4, 0, 0 }
local oldInfo = C_Item.GetItemInfo
C_Item.GetItemInfo = function(x) local r = { oldInfo(x) }; if tostring(x):find("322") then r[9] = "INVTYPE_FINGER" end return table.unpack(r, 1, 16) end
C_Item.IsUsableItem = function() return true end
put(16, 322, 1, true)
ns:ShowMakeRoom(); pass(1)
local ub = ns._BagUseButton()
check("« Équiper » : bouton du jeu montré", ub and ub:IsShown() and ub.x and ub.x.id == 322)
check("bouton du jeu : pas attaché à la fenêtre", ub and rawget(ub, "_all") == nil)
hooks(w, "OnDragStart")
check("fenêtre qu'on glisse : bouton rangé", not ub:IsShown())
hooks(w, "OnDragStop")
check("fenêtre posée : bouton reposé", ub:IsShown())
FireEvent("PLAYER_REGEN_DISABLED"); check("combat : bouton rangé", not ub:IsShown())
FireEvent("PLAYER_REGEN_ENABLED"); check("retour au calme : bouton reposé", ub:IsShown())
w:Hide(); hooks(w, "OnHide"); check("fenêtre fermée : bouton rangé", not ub:IsShown())

-- Module Quêtes décoché : le journal du jeu suffit pour garder l'objet
do
  local lib = ns._QuestLib; ns._QuestLib = nil
  C_QuestLog.IsOnQuest = function(q) return q == 7813 end
  local q = ns.ItemQuests(2592)[1]
  check("sans le module : la quête du journal est vue", q and q.id == 7813 and q.state == "on")
  local why = ns.ItemReasons(2592)
  check("et c'est une raison forte de garder", why[1] and why[1][2] and why[1][1]:find("journal", 1, true) ~= nil, why[1] and why[1][1])
  C_QuestLog.IsOnQuest = function() return false end
  check("quête absente du journal : rien", #ns.ItemQuests(2592) == 0)
  ns._QuestLib = lib
end

-- Druide sous forme animale : sa réserve de mana compte toujours
UnitHealthMax = function() return 4000 end; UnitPowerMax = function() return 5000 end; UnitPowerType = function() return 1 end
ns.FoodOf = function(id) return id == 900 and { hp = 0, mp = 2934 } or nil end
check("eau d'un druide en ours : pas dépassée", ns.ItemOutgrown(900) == false)
UnitPowerMax = function() return 0 end
check("eau d'un guerrier : dépassée", ns.ItemOutgrown(900) == true)

-- Objet de quête finie qui sert aussi à une recette
C_QuestLog.IsQuestFlaggedCompleted = function() return true end
check("rat fouisseur : composant de cuisine, jamais « à jeter »", ns.IsReagent(5051) and ns.QuestLeftover(5051) == false)
do
  local other
  for id in pairs(ns.QUEST_ITEMS) do if ns.QuestLeftover(id) then other = id break end end
  check("les autres objets de quête finie : toujours signalés", other ~= nil)
end

-- Monture dans la collection du jeu, absente du grimoire
C_MountJournal = { GetMountFromSpell = function(s) return s == 578 and 6 or nil end, GetMountInfoByID = function(id) return "Loup", 578, 1, false, true, 1, false, false, nil, false, id == 6 end }
check("monture de ta collection : apprise", ns._KnownSpell(578) == true and ns._KnownSpell(579) == false)

-- Désenchantement : l'origine des chances est toujours dite
check("chances de Classic : dit", ns.DisenchantNoteText({}) == "Chances de WoW Classic", ns.DisenchantNoteText({}))
check("corrigées par toi : dit, avec le compte", tostring(ns.DisenchantNoteText({ learned = "blend", own = 12 })):find("tes 12 désenchantements", 1, true) ~= nil)
check("tes seuls résultats : sans Classic", not ns.DisenchantNoteText({ learned = "own", own = 40 }):find("Classic", 1, true))

-- Réglages des infobulles : les lignes gardées sont refaites
for _, k in ipairs({ "tipShort", "tipMode" }) do
  local g = ns.valGen; ns.ConfortRow(k).changed()
  check(k .. " : les infobulles déjà vues sont refaites", ns.valGen > g)
end

-- Fiche d'objet
check("numéro d'objet : un entier seulement", ns.FindItem("2592") == 2592 and ns.FindItem("-5") == nil and ns.FindItem("2.5") == nil and ns.FindItem("1e3") == nil and ns.FindItem("0x10") == nil)
do
  local id, kills
  for npc, raw in pairs(ns.DROP_RATES) do
    for it in raw:gmatch("[|,](%d+):") do
      it = tonumber(it)
      local row = ns.ITEMS_DB[it]
      if type(row) == "string" and row:find("|d:%d+:" .. npc .. "[^%d]") then id = it; kills = ns.ItemDropKills(it) end
      if kills then break end
    end
    if kills then break end
  end
  check("chance de butin : le nombre de victoires relevées", kills and kills >= 20, tostring(id) .. " " .. tostring(kills))
  local said = 0
  for _, l in ipairs(ns.ItemSheetLines(id or 0)) do if l[1]:find("victoires relevées", 1, true) then said = said + 1 end end
  check("la fiche le dit une fois", said == 1, said)
  check("objet sans relevé : rien", ns.ItemDropKills(2592) == nil)
end

-- « Tes objets » : le sac 5 est lu ; pas de relevé en combat
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
C_Container.GetContainerNumSlots = function(b) return (b == 0 or b == 5) and 16 or 0 end
BAGS = { [0] = {}, [5] = { { itemID = 109, stackCount = 3, quality = 1, hyperlink = "|Hitem:109|h[x]|h" } } }
do
  local seen; for _, r in ipairs(ns.ItemReviewRows(false, "")) do if r.id == 109 then seen = r.n end end
  check("sac de composants : son contenu est listé", seen == 3, seen)
  local reads, old = 0, C_Container.GetContainerItemID
  C_Container.GetContainerItemID = function(b, s) reads = reads + 1; return BAGS[b] and BAGS[b][s] and BAGS[b][s].itemID end
  ns._ReviewNoteBags(); reads = 0
  COMBAT = true; FireEvent("BAG_UPDATE_DELAYED"); FireEvent("BAG_UPDATE_DELAYED"); pass(3)
  check("en combat, fenêtre fermée : aucun relevé", reads == 0, reads)
  COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); pass(3)
  check("fin du combat : un seul relevé", reads == 32, reads)
  C_Container.GetContainerItemID = old
end

-- Discussion masquée après un délai : une seule minuterie, et le journal de combat ne compte pas
do
  local made, old = 0, C_Timer.NewTimer
  C_Timer.NewTimer = function(...) made = made + 1; return old(...) end
  ns:SetConfort("chatAutoHide", 10); pass(0.1)
  made = 0
  for _ = 1, 50 do ChatFrame1:AddMessage("x"); pass(0.1) end
  check("cinquante lignes : aucune minuterie de plus", made == 0, made)
  pass(6); check("la dernière ligne compte : encore visible", not ns.ChatHidden())
  pass(4.5); check("dix secondes de silence : masquée", ns.ChatHidden())
  ChatFrame2:AddMessage("coup"); check("journal de combat : elle reste masquée", ns.ChatHidden())
  ChatFrame1:AddMessage("salut"); check("une vraie ligne : elle revient", not ns.ChatHidden())
  C_Timer.NewTimer = old
end

-- « À découvrir » : les nouvelles lignes existent
for _, k in ipairs({ "useQuest", "useProf", "useSpecial", "bagsFull" }) do
  local n = 0; for _, g in ipairs(ns.DISCOVER) do for _, x in ipairs(g.keys) do if x == k then n = n + 1 end end end
  check("à découvrir : " .. k, n == 1 and ns.ConfortRow(k) ~= nil, n)
end

-- Sacs rangés : deux pièces du même numéro, suffixes différents, ne se cachent plus ; ce qui s'empile se réunit
C_Container.GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end
C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, ITEMS[id] and ITEMS[id][4] end
ITEMS[9801] = { "Bottes", 2, 50, 4, 1, 0 }
BAGS = { [0] = {} }
put(1, 9801); put(2, 9801); put(3, 101, 5); put(4, 101, 6); put(5, 9801)
BAGS[0][1].hyperlink = LINK(9801, "", 587); BAGS[0][2].hyperlink = LINK(9801, "", 850); BAGS[0][5].hyperlink = LINK(9801, "", 587)
ns:SetConfort("bagStack", true); ns:SetConfort("bagView", true); pass(1)
ns.BagViewOpen(); pass(1)
do
  local shown = {}
  for _, l in pairs(ns._BagViewGroups or {}) do for _, x in ipairs(l) do if x.b:IsShown() and x.id ~= 0 then shown[x.id] = (shown[x.id] or 0) + 1 end end end
  check("deux suffixes : deux cases ; deux pièces identiques et deux piles : une case", shown[9801] == 2 and shown[101] == 1, tostring(shown[9801]) .. " " .. tostring(shown[101]))
end

print(fails == 0 and "AUDIT SACS OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
