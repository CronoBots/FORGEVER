-- La banque rangée comme le sac (23/12/2026) : tous les onglets réunis, mêmes rubriques, piles réunies, une case de places
-- libres ; retirée si l'option est coupée, si la banque se ferme ou s'il n'y a pas d'onglet
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
NEW_PLAYER = true
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 1
local ITEMS = {
  [6] = { { 2589, 1, 7, 20 }, { 13963, 3, 4 }, nil, { 858, 1, 0, 5 } },
  [7] = { { 2589, 1, 7, 12 }, nil, { 12345, 4, 2 }, nil },
}
local CLASS = {}
for _, l in pairs(ITEMS) do for _, x in pairs(l) do CLASS[x[1]] = x[3] end end
C_Container.GetContainerNumSlots = function(b) return (b == 6 or b == 7) and 4 or 0 end
C_Container.GetContainerNumFreeSlots = function(b) return 1, b == 6 and 64 or 0 end -- (onglet 6 : sac d'herbes)
C_Container.GetContainerItemInfo = function(b, s)
  local x = ITEMS[b] and ITEMS[b][s]
  return x and { itemID = x[1], quality = x[2], iconFileID = 1, stackCount = x[4] or 1, hyperlink = LINK(x[1]) } or nil
end
C_Container.GetContainerItemQuestInfo = function() return {} end
C_Item = C_Item or {}
C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, CLASS[id] end
local TABS = { { ID = 6 }, { ID = 7 } }
C_Bank = { FetchPurchasedBankTabData = function() return TABS end }
BankFrame = CreateFrame("Frame", "BankFrame", UIParent)
BankPanel = CreateFrame("Frame", "BankPanel", BankFrame)
BankFrame.BankPanel = BankPanel; BankFrame.GetActiveBankType = function() return 0 end
BankPanel.PurchasePrompt, BankPanel.LockPrompt = nil, nil
BankPanel.EnumerateValidItems = function() return function() end end
BankPanel.GenerateItemSlotsForSelectedTab = function() end
BankFrame:Hide(); BankPanel:Hide()
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

local function open() BankFrame:Show(); BankPanel:Hide(); BankPanel:Show(); RunTimers() end
open()
check("sacs du jeu : la banque reste celle du jeu", not ns.BankViewShown())
ns:SetConfort("bagView", true); RunTimers()
open()
check("sac rangé par usage : la banque aussi", ns.BankViewShown())
local G = ns._BankViewGroups or {}
local function ids(k) local t = {} for _, x in ipairs(G[k] or {}) do t[#t + 1] = x.id end return table.concat(t, ",") end
check("équipement des deux onglets, la meilleure qualité d'abord", ids("equip") == "12345,13963", ids("equip"))
check("consommables", ids("cons") == "858")
local n, free = 0, nil
ns.BankViewEach(function(b, bag, slot) n = n + 1; if not (ITEMS[bag] and ITEMS[bag][slot]) then free = bag end end)
check("piles réunies et une seule case de places libres : 5 cases", n == 5, n)
check("la place libre d'un onglet ordinaire, pas celle du sac d'herbes", free == 7, free)
-- Objet rangé à la main dans le sac : au même endroit à la banque
ns:SetConfort("bagSectionsEdit", true)
ns.ConfortChar().bagSections = { items = { [858] = "craft" } }
ns._BankViewLayout(); G = ns._BankViewGroups
check("rangé à la main dans le sac : pareil à la banque", ids("craft"):find("858", 1, true) ~= nil and ids("cons") == "", ids("craft"))
-- Aucun onglet, option coupée, banque fermée
local T = TABS; TABS = {}; ns._BankViewLayout()
check("aucun onglet : la fenêtre du jeu", not ns.BankViewShown())
TABS = T; ns._BankViewLayout()
ns:SetConfort("bankView", false); RunTimers()
check("option coupée : la banque du jeu revient", not ns.BankViewShown())
ns:SetConfort("bankView", true); RunTimers()
check("rallumée banque ouverte : de nouveau rangée", ns.BankViewShown())
BankPanel:Hide(); for _, h in ipairs(BankPanel._hooks.OnHide or {}) do h(BankPanel) end
check("banque fermée : cachée", not ns.BankViewShown())
print(fails == 0 and "TOUT EST OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
