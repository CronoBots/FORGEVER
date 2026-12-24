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
ns.Notice = realNotice
print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
os.exit(fails == 0 and 0 or 1)
