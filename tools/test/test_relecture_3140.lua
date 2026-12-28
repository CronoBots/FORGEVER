-- Relecture avant la 3.14.0 (25/12/2026) : les défauts trouvés dans les ajouts du jour, un contrôle par défaut corrigé.
-- 1. Banque : la vue triée n'écrase plus « ns._BankView », la fonction de la page Banque de guilde
dofile("tools/test/wowmock.lua")
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info ~= nil) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
do
  PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
  NUM_TOTAL_EQUIPPED_BAG_SLOTS = 1
  local ITEMS = { [6] = { { 2589, 1, 7, 20 }, { 13963, 3, 4 } }, [7] = { { 2589, 1, 7, 12 } } }
  local CLASS = {}
  for _, l in pairs(ITEMS) do for _, x in pairs(l) do CLASS[x[1]] = x[3] end end
  C_Container.GetContainerNumSlots = function(b) return (b == 6 or b == 7) and 4 or 0 end
  C_Container.GetContainerNumFreeSlots = function() return 1, 0 end
  C_Container.GetContainerItemInfo = function(b, s)
    local x = ITEMS[b] and ITEMS[b][s]
    return x and { itemID = x[1], quality = x[2], iconFileID = 1, stackCount = x[4] or 1, hyperlink = LINK(x[1]) } or nil
  end
  C_Container.GetContainerItemQuestInfo = function() return {} end
  C_Item = C_Item or {}
  C_Item.GetItemInfoInstant = function(id) return id, "", "", "", 1, CLASS[id] end
  C_Bank = { FetchPurchasedBankTabData = function() return { { ID = 6 }, { ID = 7 } } end }
  BankFrame = CreateFrame("Frame", "BankFrame", UIParent)
  BankPanel = CreateFrame("Frame", "BankPanel", BankFrame)
  BankFrame.BankPanel = BankPanel; BankFrame.GetActiveBankType = function() return 0 end
  BankPanel.EnumerateValidItems = function() return function() end end
  BankPanel.GenerateItemSlotsForSelectedTab = function() end
  BankFrame:Hide(); BankPanel:Hide()
  ns = LoadAddon("FORGEVER")
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  ns:SetConfort("bagView", true); RunTimers()
  BankFrame:Show(); BankPanel:Hide(); BankPanel:Show(); RunTimers()
  check("banque triée ouverte", ns.BankViewShown and ns.BankViewShown() and true)
  check("ns._BankView reste la fonction de la banque de guilde", type(ns._BankView) == "function", type(ns._BankView))
  local ok, err = pcall(function() ns:ShowHub("g:bank"); RunTimers() end)
  check("page Banque de guilde après la banque triée : pas d'erreur", ok, err)
end

-- 2. Module Sacs décoché : ses réglages ne décident plus du rangement, et les interrupteurs restés en base ont un effet
for _, off in ipairs({ false, true }) do
  MODULES_OFF = off and { FORGEVER_Sacs = true } or nil
  PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
  WFO_DB, EVENT_FRAMES, WFOHubFrame = nil, {}, nil
  local ns = LoadAddon("FORGEVER")
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  local tag = off and "Sacs décoché : " or "Sacs coché : "
  ns:SetConfort("bagView", false); ns:SetConfort("bagSets", true)
  check(tag .. "ensembles éteints tant que les sacs rangés le sont", #ns._BagSections() == 14, #ns._BagSections()) -- (14 : « À supprimer » et « Vendre à l'HV » en plus, 28/12/2026)
  check(tag .. "« À quoi sert l'objet » a son interrupteur", ns.ConfortRow("bagPurpose") ~= nil)
  local r = ns.ConfortRow("questLeftTip")
  check(tag .. "« Objet de quête à jeter » " .. (off and "caché" or "montré"), r and r.hide and (r.hide() == off))
  if off then
    local said
    local real = ns.Notice; ns.Notice = function(t) said = t end
    FORGEVER_Key("review")
    ns.Notice = real
    check("Sacs décoché : la touche « Tes objets » dit pourquoi rien ne s'ouvre", ns.isStr(said) and said:find("Sacs", 1, true) ~= nil, said)
  end
end
MODULES_OFF = nil

-- 3. Enchantements : conseil, courses, message à l'artisan
dofile("tools/test/test_drakotan.lua")
ns:ShowHub("home")
local hub = WFOHubFrame
local best = ns.EnchantByEffect(1891)
local spell = ns:EnchantRecipeSpell(best)
local code = "s" .. spell
ns.MemberHasProf = function() return true end
local members = {}
for _, n in ipairs({ "Zed Loin-", "Alba Lune-", "Cid Or-", "Dan Fer-", "Eve Bois-", "Fay Mer-" }) do members[n] = { recipes = { ench = code } } end
ns.GuildMembers = function() return members end
ns.GuildRoster = function() return { ["Zed Loin-"] = { raw = "Zed Loin", online = true } } end
check("la guilde sait le poser : six artisans", #ns:EnchantMakers(best) == 6)
local realTK = ns.TrainerKnown
ns.TrainerKnown = function() return true end
check("tu sais le poser toi-même : pas d'artisan de guilde proposé", #ns:EnchantMakers(best) == 0)
ns.TrainerKnown = realTK

-- (une recette déjà en courses dont il en faut une de plus : comptée comme ajoutée ; un conseil sans recette : compté à part)
local noRecipe = { name = "Arcanum", item = 11645 }
ns.EnchantAdvice = function() return { { slot = 5, status = "missing", best = best }, { slot = 10, status = "better", best = best }, { slot = 1, status = "missing", best = noRecipe } } end
ns.EnchantPick = function(_, x) return x.best end
ns:CraftListClear(); ns:CraftListSet(spell, 1)
local added, total, skipped = ns:EnchantsToCraftList()
check("une recette qui passe de 1 à 2 : ajoutée", added == 1 and total == 1 and ns:CraftListGet(spell) == 2, tostring(added) .. " " .. tostring(total))
check("conseil sans recette (arcanum) : compté à part", skipped == 1, skipped)
added, total, skipped = ns:EnchantsToCraftList()
check("une deuxième fois : rien de plus", added == 0 and total == 1)
ns:CraftListClear()

-- (le message à l'artisan se fait au clic ; un nom d'objet pas encore chargé n'y est jamais écrit)
ns.EnchantAdvice = function() return { { slot = 5, status = "missing", best = best } } end
GetItemCount = function() return 0 end
C_Item.GetItemCount = nil
hub.selKey = nil; ns:ShowHub("gear"); hub.selKey, hub.planTab = "slot:5", "detail"; ns:ShowHub("gear")
local p = hub.detail
local told
ns.WhisperReady = function(to, text) told = { to, text } return true end
check("artisans affichés sur la pièce", p.whoRows[1] and p.whoRows[1]:IsShown())
if p.whoRows[1] then p.whoRows[1]:GetScript("OnClick")(p.whoRows[1]) end
check("message préparé pour l'artisan", told and told[1] == "Zed Loin" and ns.isStr(told[2]) and #told[2] > 10, told and told[2])
check("jamais « Objet en chargement » dans le message", told and not told[2]:find("chargement", 1, true), told and told[2])
local shown = 0
for _, r in ipairs(p.whoRows) do if r:IsShown() then shown = shown + 1 end end
local hint = p.whoHint:GetText() or ""
check("« et N autres » compte ceux qui ne sont pas affichés", shown == 6 or hint:find(tostring(6 - shown), 1, true) ~= nil, shown .. " · " .. hint)

-- (hôtel des ventes ouvert, onglet de l'addon éteint : le bouton d'achat ouvre quand même la liste, dans la fenêtre)
ns:CraftListSet(spell, 1)
local realOpen, realAH, realShow = ns.OpenCraftList, ns.IsAHOpen, ns.AHShowCraftList
local opened = 0
ns.OpenCraftList = function() opened = opened + 1 end
ns.IsAHOpen = function() return true end
ns.AHShowCraftList = function() return false end
hub.selKey = nil; ns:ShowHub("gear"); hub.selKey, hub.planTab = "slot:5", "detail"; ns:ShowHub("gear")
p = hub.detail
if p.third and p.third:IsShown() then p.third:GetScript("OnClick")(p.third) end
check("achat à l'HV impossible : la liste s'ouvre dans la fenêtre", opened == 1, opened)
ns.OpenCraftList, ns.IsAHOpen, ns.AHShowCraftList = realOpen, realAH, realShow
ns:CraftListClear()

-- 4. Fenêtre des nouveautés : pas d'interrupteur sur un réglage qui n'en est pas un, pas de conseil en double
check("liste de choix ou texte : pas d'interrupteur", (function()
  for _, k in ipairs({ "spellbookTrainerIcon", "profLearnTabIcon" }) do
    local r = ns.ConfortRow(k)
    if r and r.kind ~= nil and ns._NotesSwitchOf({ k = k }) ~= nil then return false end
  end
  return true
end)())
ns:SetConfort("updateNotes", false); ns:SetConfort("fishPools", false)
local adv = ns._NotesAdvised({ fishPools = true })
local has = {}
for _, a in ipairs(adv) do has[a.k] = true end
check("aides conseillées : pas la fenêtre des nouveautés elle-même", not has.updateNotes)
check("aides conseillées : pas un réglage déjà montré plus haut", not has.fishPools)
ns:SetConfort("updateNotes", true)

print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
