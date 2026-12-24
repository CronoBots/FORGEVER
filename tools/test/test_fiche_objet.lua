-- Fiche d'un objet et notes (24/12/2026) : tout objet par son nom, son lien ou son numéro ; les lignes de l'infobulle,
-- toutes options comprises ; une note par objet rappelée dans l'infobulle ; marques « à garder » et « à vendre ».
dofile("tools/test/test_drakotan.lua")
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local ns = FORGEVER_NS
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local NOTES = {}
local realNotice = ns.Notice
ns.Notice = function(t) NOTES[#NOTES + 1] = tostring(t) end

-- Trouver un objet
check("par son numéro", ns.FindItem("2592") == 2592)
check("par son lien", ns.FindItem("|cffffffff|Hitem:2592:0:0|h[x]|h|r") == 2592)
local id, n = ns.FindItem("étoffe de laine")
check("par son nom français, sans tenir compte des majuscules : le nom exact d'abord", id == 2592, id)
check("dit combien d'objets contiennent ce nom", (n or 0) >= 1, n)
check("majuscules accentuées comprises", ns.FindItem("ÉTOFFE DE LAINE") == 2592 and ns._FoldName("ÉÀÇ×Œ’") == "eac×oe'", ns._FoldName("ÉÀÇ×Œ’"))
check("par son nom anglais", ns.FindItem("Wool Cloth") == 2592, (ns.FindItem("Wool Cloth")))
check("un équipement aussi", ns.FindItem("Destin") ~= nil)
check("moins de trois lettres : rien", ns.FindItem("ab") == nil)
check("nom inconnu : rien", ns.FindItem("zzzqqqxxx") == nil)

-- Lignes de la fiche : les options éteintes y sont quand même
ns:SetConfort("useProf", false); ns:SetConfort("useQuest", false); RunTimers(); RunTimers()
if ns.ItemUsesWarm then ns.ItemUsesWarm() end
for _ = 1, 40 do RunTimers() end
local function text(lines) local t = {}; for i, l in ipairs(lines) do t[i] = l[1] .. (l[2] and (" > " .. l[2]) or "") end return (table.concat(t, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local sheet = text(ns.ItemSheetLines(2592))
check("fiche de l'étoffe de laine : ses métiers, un par ligne", sheet:find("Couture", 1, true) ~= nil, sheet)
check("ni ligne vide ni titre « FORGEVER »", not sheet:find("^%s*\n") and not sheet:find("FORGEVER", 1, true), sheet)
check("la fiche n'a rien changé à tes réglages", ns:ConfortOn("useProf") == false and ns._sheetAll == false)
check("numéro absurde : aucune ligne, sans erreur", #ns.ItemSheetLines(nil) == 0)

-- Notes
check("pas de note au départ", ns.ItemNote(2592) == nil)
check("rappel dans l'infobulle éteint au départ", not ns:ConfortOn("noteTip"))
ns.SetItemNote(2592, "  pour Thalya  ")
check("note écrite, sans les espaces autour", ns.ItemNote(2592) == "pour Thalya", ns.ItemNote(2592))
ns.SetItemNote(2592, "a|cffff0000b")
check("pas de code de couleur dans une note", ns.ItemNote(2592) == "acffff0000b", ns.ItemNote(2592))
ns.SetItemNote(2592, string.rep("x", 300))
check("200 lettres au plus", #ns.ItemNote(2592) == 200)
ns.SetItemNote(2592, "pour Thalya")
local function tip(id2)
  local t = {}
  local X = { AddLine = function(_, s) t[#t + 1] = s end, AddDoubleLine = function(_, a, b) t[#t + 1] = a .. " > " .. b end }
  for _, fn in ipairs(ns.TOOLTIP_EXTRA) do pcall(fn, X, id2, "item:" .. id2, function() end, false) end
  return (table.concat(t, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
check("ta première note a allumé son rappel", ns:ConfortOn("noteTip") == true)
check("la note est rappelée dans l'infobulle", tip(2592):find("Note : pour Thalya", 1, true) ~= nil, tip(2592))
ns:SetConfort("noteTip", false)
check("option éteinte : plus dans l'infobulle", tip(2592):find("Note", 1, true) == nil)
ns.SetItemNote(765, "autre"); check("éteint par toi : une nouvelle note ne le rallume pas", not ns:ConfortOn("noteTip")); ns.SetItemNote(765, "")
ns:SetConfort("noteTip", true)
check("la fiche ne répète pas la note dans ses lignes (elle a sa case)", text(ns.ItemSheetLines(2592)):find("Note :", 1, true) == nil)
ns.SetItemNote(2592, "")
check("note vidée : effacée", ns.ItemNote(2592) == nil)

-- Fenêtre
GameTooltip.GetItem = function() return nil end
NOTES = {}
ns:ShowItemSheet()
check("sans objet survolé : un mot à l'écran, pas de fenêtre", #NOTES == 1 and ns._ItemSheet() == nil, NOTES[1])
local got = ns:ShowItemSheet("étoffe de laine")
local w, shown = ns._ItemSheet()
check("par son nom : la fiche s'ouvre sur le bon objet", got == 2592 and w and w:IsShown() and shown == 2592, shown)
GameTooltip.GetItem = function() return "x", "|Hitem:765:0|h[x]|h" end
FORGEVER_Key("item")
check("la touche : fiche de l'objet survolé", select(2, ns._ItemSheet()) == 765)
FORGEVER_Key("item")
check("même touche, même objet : fermée", not w:IsShown())
ns:ShowItemSheet(2592 .. "")
w.keep._scripts.OnClick(w.keep)
check("« À garder » : marque posée", ns.ConfortIsKept(2592) == true)
w.sell._scripts.OnClick(w.sell)
check("« À vendre » : la marque change", ns.ConfortIsJunk(2592) == true and not ns.ConfortIsKept(2592))
w.sell._scripts.OnClick(w.sell)
check("second clic : plus de marque", not ns.ConfortIsJunk(2592) and not ns.ConfortIsKept(2592))
NOTES = {}
ns:ShowItemSheet("zzzqqqxxx")
check("nom inconnu : un mot à l'écran", #NOTES == 1 and NOTES[1]:find("Aucun objet", 1, true) ~= nil, NOTES[1])

-- Listes personnelles (24/12/2026)
check("aucune liste au départ", #ns.ItemLists() == 0)
check("premier objet : la liste naît", ns.ItemListSet(2592, "  Pour  Thalya ", true) == true and #ns.ItemLists() == 1 and ns.ItemLists()[1].name == "Pour Thalya", ns.ItemLists()[1] and ns.ItemLists()[1].name)
check("même nom sans majuscules ni accents : la même liste", ns.ItemListSet(765, "pour thalya", true) and #ns.ItemLists() == 1)
ns.ItemListSet(2592, "À poster", true)
check("un objet sur deux listes", #ns.ItemListsOf(2592) == 2 and #ns.ItemListsOf(765) == 1 and #ns.ItemListsOf(1) == 0)
check("nom vide ou fait de barres : refusé", ns.ItemListSet(2592, " | ", true) == false and #ns.ItemLists() == 2)
check("nom trop long : coupé sans casser une lettre", ns._CutText("ééé", 3) == "é" and ns._CutText("abc", 3) == "abc")
ns:SetConfort("noteTip", true); RunTimers()
do
  local seen = {}
  local T = { AddLine = function(_, t) seen[#seen + 1] = t end, AddDoubleLine = function(_, a2, b2) seen[#seen + 1] = a2 .. " " .. b2 end,
    GetItem = function() return "x", "|Hitem:2592:0|h[x]|h" end, NumLines = function() return #seen end }
  ns._OnTooltipItem(T)
  check("infobulle : « Listes : Pour Thalya, À poster »", text((function() local o = {}; for i, t in ipairs(seen) do o[i] = { t } end return o end)()):find("Listes : Pour Thalya, À poster", 1, true) ~= nil, table.concat(seen, " / "))
end
check("renommer vers un nom déjà pris : refusé", ns.ItemListRename("À poster", "pour thalya") == false)
check("renommer", ns.ItemListRename("à poster", "Courrier") == true and ns.ItemListsOf(2592)[2] == "Courrier")
-- (la fiche : bouton et volet)
ns:ShowItemSheet("2592")
w = ns._ItemSheet()
check("bouton « Listes (2) »", w.lists.text:GetText():find("(2)", 1, true) ~= nil, w.lists.text:GetText())
w.lists._scripts.OnClick(w.lists)
check("volet ouvert : une ligne par liste, cochée", w.panel:IsShown() and w.panel.rows[1]:IsShown() and w.panel.rows[1].text:GetText():find("✓", 1, true) ~= nil and not w.panel.rows[3]:IsShown())
w.panel.rows[2]._scripts.OnClick(w.panel.rows[2])
check("clic sur une liste : l'objet en sort ; liste vide : elle s'en va", #ns.ItemListsOf(2592) == 1 and #ns.ItemLists() == 1)
w.panel.new:SetText("Enchères"); w.panel.new._scripts.OnEnterPressed(w.panel.new)
check("nouvelle liste écrite dans le volet", #ns.ItemLists() == 2 and ns.ItemListsOf(2592)[2] == "Enchères" and w.panel.new:GetText() == "")
for i = 1, 20 do ns.ItemListSet(2592, "L" .. i, true) end
check("douze listes au plus", #ns.ItemLists() == 12 and select(2, ns.ItemListSet(2592, "Encore", true)) == "full")
for i = 1, 20 do ns.ItemListDelete("L" .. i) end
check("effacer une liste", #ns.ItemLists() == 2)

-- « Tes objets », par ce qu'il y a à en faire
do
  local BAG = { { 2592, 20, 1 }, { 765, 3, 1 }, { 5758, 1, 2 }, { 4865, 4, 0 }, { 4866, 1, 2 }, { 4867, 2, 1 }, { 4868, 1, 1 }, { 4869, 1, 1 }, { 4870, 1, 1 } }
  local n0, i0, inst, purp = C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo, C_Item.GetItemInfoInstant, ns.ItemPurpose
  C_Container.GetContainerNumSlots = function(bag) return bag == 0 and #BAG or 0 end
  C_Container.GetContainerItemInfo = function(bag, slot) local x = bag == 0 and BAG[slot]; return x and { itemID = x[1], stackCount = x[2], quality = x[3] } or nil end
  C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, id == 4866 and 2 or 15, 0 end
  ns.ItemPurpose = function(id) return ({ [5758] = "open", [4867] = "quest", [4868] = "none" })[id] end
  ns.ConfortMark(4869, "keep")
  ns.SetItemNote(9999, "à racheter")
  local rows = ns.ItemReviewRows(false)
  local at, heads = {}, {}
  local cur
  for _, r in ipairs(rows) do if r.head then cur = r.key; heads[#heads + 1] = r.key else at[r.id] = cur end end
  check("tes listes d'abord, puis les groupes dans l'ordre, puis les notés", table.concat(heads, " ") == "list:Pour Thalya list:Enchères quest open gear keep rest none sell noted", table.concat(heads, " "))
  check("chaque objet à sa place", at[2592] == "list:Enchères" and at[4867] == "quest" and at[5758] == "open" and at[4866] == "gear" and at[4868] == "none" and at[4865] == "sell" and at[9999] == "noted" and at[4869] == "keep" and at[4870] == "rest", tostring(at[765]))
  check("ce qui est dans une liste n'est pas redit plus bas", at[765] == "list:Pour Thalya")
  ns:ShowItemReview()
  local rw = ns._ItemReview()
  check("fenêtre ouverte, premier titre : ta liste", rw:IsShown() and rw.rows[1].row.head and rw.rows[1].name:GetText():find("Pour Thalya", 1, true) ~= nil, rw.rows[1].name:GetText())
  local before = #rw.data
  rw.rows[1]._scripts.OnClick(rw.rows[1])
  check("clic sur un titre : le groupe se replie, et c'est retenu", #rw.data == before - 2 and ns.db.review.fold["list:Pour Thalya"] == true, #rw.data .. " " .. before .. " " .. tostring(ns.db.review.fold["list:Pour Thalya"]))
  rw.rows[1]._scripts.OnClick(rw.rows[1])
  check("second clic : déplié", #rw.data == before)
  rw.rows[1]._scripts.OnClick(rw.rows[1], "RightButton")
  check("clic droit sur le titre d'une liste : son nom s'écrit sur place", rw.rename:IsShown() and rw.rename:GetText() == "Pour Thalya")
  rw.rename:SetText("Enchères"); rw.rename._scripts.OnEnterPressed(rw.rename)
  check("nom déjà pris : rien ne change", ns.ItemLists()[1].name == "Pour Thalya" and not rw.rename:IsShown())
  rw.rows[1]._scripts.OnClick(rw.rows[1], "RightButton"); rw.rename:SetText("Pour mon alt"); rw.rename._scripts.OnEnterPressed(rw.rename)
  check("renommée", ns.ItemLists()[1].name == "Pour mon alt" and rw.rows[1].name:GetText():find("Pour mon alt", 1, true) ~= nil)
  rw.rows[1]._scripts.OnClick(rw.rows[1], "RightButton"); rw.rename._scripts.OnEscapePressed(rw.rename)
  check("Échap : rien ne change", ns.ItemLists()[1].name == "Pour mon alt")
  local quest
  for i = 1, 18 do local r = rw.rows[i].row; if type(r) == "table" and r.head and r.key == "quest" then quest = rw.rows[i] end end
  quest._scripts.OnClick(quest, "RightButton")
  check("clic droit sur un autre titre : rien", not rw.rename:IsShown())
  ns:ShowItemSheet("765"); local sw = ns._ItemSheet(); sw:Hide()
  local line
  for i = 1, 18 do local r = rw.rows[i].row; if type(r) == "table" and r.id == 4867 then line = rw.rows[i] end end
  line._scripts.OnClick(line)
  check("clic sur un objet : sa fiche", sw:IsShown() and select(2, ns._ItemSheet()) == 4867)
  ns:MyInventory().bank = { [11111] = 5, [2592] = 10 }
  rw.bank._scripts.OnClick(rw.bank)
  local n, bank
  for _, r in ipairs(rw.data) do if r.id == 2592 then n = r.n end; if r.id == 11111 then bank = r.bank end end
  check("« Avec la banque » : ce qui y est s'ajoute", n == 30 and bank == 5 and ns.db.review.bank == true, n)
  rw.bank._scripts.OnClick(rw.bank)
  FORGEVER_Key("review")
  check("la touche : fermée, puis rouverte", not rw:IsShown())
  FORGEVER_Key("review"); check("rouverte", rw:IsShown())
  -- Recherche et tris
  do
    local function ids(q, sort) local t = {}; for _, r in ipairs(ns.ItemReviewRows(false, q, sort)) do if not r.head then t[#t + 1] = r.id end end return table.concat(t, ",") end
    check("recherche par le nom, sans majuscules ni accents", ids("ETOFFE de laine"):find("2592", 1, true) ~= nil and ids("etoffe de laine"):find("4867", 1, true) == nil, ids("ETOFFE de laine"))
    check("recherche par ta note", ids("racheter") == "9999", ids("racheter"))
    check("recherche par le nom d'une liste : toute la liste", ids("pour mon alt"):find("765", 1, true) ~= nil and ids("pour mon alt"):find("2592", 1, true) ~= nil, ids("pour mon alt"))
    check("rien ne correspond : aucune ligne, pas même un titre", #ns.ItemReviewRows(false, "zzzqqq") == 0)
    ns.db.review.fold["quest"] = true
    local function has(q) for _, r in ipairs(ns.ItemReviewRows(false, q)) do if r.id == 4867 then return true end end return false end
    local n4867 = ns._FoldName((C_Item.GetItemInfo(4867)) or "#4867")
    check("groupe replié : caché sans recherche, montré pendant une recherche", not has("") and has(n4867), n4867)
    ns.db.review.fold["quest"] = nil
    local function order(sort) local t = {}; for _, r in ipairs(ns.ItemReviewRows(false, "", sort)) do if r.id == 2592 or r.id == 765 then t[#t + 1] = r.id end end return t[1] end
    check("tri par nombre : la plus grosse pile d'abord", order("count") == 2592, order("count"))
    rw.sort._scripts.OnClick(rw.sort)
    check("bouton « Tri » : passe au suivant, et c'est retenu", ns.db.review.sort == "name" and rw.sort.text:GetText():find("Nom", 1, true) ~= nil, rw.sort.text:GetText())
    rw.sort._scripts.OnClick(rw.sort)
    local priced
    for _, r in ipairs(rw.data) do if not r.head and r.price then priced = true end end
    check("tri par prix : chaque ligne porte son prix", ns.db.review.sort == "price" and priced == true)
    rw.sort._scripts.OnClick(rw.sort); rw.sort._scripts.OnClick(rw.sort)
    check("après le dernier tri, on revient au premier", ns.db.review.sort == "quality")
    rw.search:SetText("racheter"); rw.search._scripts.OnTextChanged(rw.search)
    check("écrire dans la case : la liste se réduit", #rw.data == 2 and rw.data[2].id == 9999, #rw.data)
    rw.search._scripts.OnEscapePressed(rw.search)
    check("Échap : la recherche s'efface", rw.search:GetText() == "" and #rw.data > 2)
  end
  rw.rows[1]._scripts.OnClick(rw.rows[1], "RightButton"); rw.rename:SetText("  "); rw.rename._scripts.OnEnterPressed(rw.rename)
  check("nom vidé : la liste est supprimée, ses objets retrouvent leur groupe", #ns.ItemLists() == 1 and ns.ItemLists()[1].name == "Enchères")
  C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo, C_Item.GetItemInfoInstant, ns.ItemPurpose = n0, i0, inst, purp
end
ns.Notice = realNotice
print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
