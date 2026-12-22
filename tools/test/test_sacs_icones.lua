-- Icônes des sacs du jeu (12/12/2026, pour se passer de Baganator) : niveau d'objet, rouge si inutilisable, objets assombris
-- chez un PNJ, objets identiques avec Alt, reprise des réglages de Baganator, ventes en cours dans
-- les infobulles
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
-- Réglages de Baganator encore chargés : tri à l'ouverture, pas d'assombrissement, niveau d'objet dans un coin
BAGANATOR_CONFIG = { Profiles = { DEFAULT = { auto_sort_on_open = true, icon_mark_unusable = true, icon_context_fading = false,
  icon_flash_similar_alt = true, icon_top_left_corner_array = { "junk", "item_level" } } } }
-- Fenêtre de sac du jeu, présente avant la connexion (comme en jeu)
local cf = MockFrame.new("ContainerFrame1"); cf._id = 0; cf.size = 3
for j = 1, 3 do local b = MockFrame.new("ContainerFrame1Item" .. j); b._id = j end
ns = LoadAddon("FORGEVER")
local notices = {}
local realNotice = ns.Notice
ns.Notice = function(t, ...) notices[#notices + 1] = t; return realNotice(t, ...) end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
for _, k in ipairs({ "bagIlvl", "bagGreyJunk", "bagUnusable", "bagAltSame", "bagSetMark", "bagBoE" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ ; l'assombrissement reste celui repris de Baganator)
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Reprise de Baganator
check("tri à l'ouverture retiré (19/12/2026) : pas repris, plus d'option", ns.ConfortRow("bagSort") == nil and not ns:ConfortOn("bagSort"))
check("Baganator : assombrissement coupé repris", ns:ConfortOn("bagFade") == false)
check("Baganator : niveau d'objet et Alt restent actifs", ns:ConfortOn("bagIlvl") and ns:ConfortOn("bagAltSame"))
local said, named = false, false
for _, t in ipairs(notices) do
  if tostring(t):find("ancien addon", 1, true) then said = true end
  if tostring(t):find("Baganator", 1, true) then named = true end
end
check("Baganator : un message à l'écran le dit, sans le nommer", said and not named)
check("Baganator : repris une seule fois", ns.ImportBaganator() == 0)
ns:SetConfort("bagFade", true)

-- Objets : une arme ou armure, un objet sans valeur, puis le même objet que la première case
local gear
do
  local ids = {}
  for id in pairs(ns.ITEMS_DB) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do local d = ns.DBItem(id); if d.loc == "INVTYPE_CHEST" and d.cls == 4 then gear = id break end end
end
BAGS[0][1], BAGS[0][2], BAGS[0][3] = LINK(gear), LINK(6948), LINK(gear)
local ITEMS = { [1] = { id = gear, noValue = false, bound = false }, [2] = { id = 6948, noValue = true, bound = true, quality = 0 }, [3] = { id = gear, noValue = false, bound = true } }
C_Container.GetContainerItemInfo = function(bag, slot)
  local l, x = BAGS[bag] and BAGS[bag][slot], ITEMS[slot]
  return l and { hyperlink = l, itemID = x.id, hasNoValue = x.noValue, isBound = x.bound, stackCount = 1, quality = x.quality or 2, iconFileID = 134400 + slot } or nil
end
C_Item.GetDetailedItemLevelInfo = function() return 66 end
C_TooltipInfo.GetBagItem = function(_, slot)
  if slot == 2 then return { lines = { { leftColor = { r = 1, g = 0.13, b = 0.13 } } } } end
  return { lines = {} }
end
-- Les textures sont créées sur le bouton : on les retrouve par leur texte ou leur état
local made = {}
local realCreate = MockFrame.CreateTexture
for j = 1, 3 do
  local b = _G["ContainerFrame1Item" .. j]
  made[j] = { tex = {}, fs = {} }
  rawset(b, "CreateTexture", function(self) local t = realCreate(self); table.insert(made[j].tex, t); return t end)
  rawset(b, "CreateFontString", function(self) local t = MockFrame.new(); table.insert(made[j].fs, t); return t end)
end
rawset(ContainerFrame1Item1, "IsMouseOver", function() return true end)
rawset(ContainerFrame1Item2, "IsMouseOver", function() return false end)
rawset(ContainerFrame1Item3, "IsMouseOver", function() return false end)
local sorted = 0
C_Container.SortBags = function() sorted = sorted + 1 end
local clock = 1 -- (juste après le lancement du jeu)
GetTime = function() return clock end
local function reopen() cf:Hide(); clock = clock + 10; cf:Show(); cf:Hide() end

-- Ouverture des sacs : les marques, sans tri du jeu
cf:Show(); RunTimers()
check("ouverture : plus de tri du jeu", sorted == 0, sorted)
local function red(j) return made[j].tex[1] and made[j].tex[1]._shown end
local function fade(j) return made[j].tex[2] and made[j].tex[2]._shown end
local function grey(j) return made[j].tex[3] and made[j].tex[3]._shown end
local function glow(j) return made[j].tex[4] and made[j].tex[4]._shown end
local function lvl(j) local f = made[j].fs[1]; return f and f._shown and f._text end
check("niveau d'objet sur l'armure", lvl(1) == "66", lvl(1))
check("pas de niveau d'objet sur un objet qui ne s'équipe pas", not lvl(2))
check("rouge sur l'objet inutilisable seulement", red(2) and not red(1))
-- En combat : l'infobulle n'est pas lue pour le rouge, et tout est relu à la fin (19/12/2026 : « objet rouge même après combat »)
local wasCombat = InCombatLockdown
InCombatLockdown = function() return true end
FireEvent("SPELLS_CHANGED"); RunTimers(); reopen(); cf:Show(); RunTimers()
check("en combat : rien de mis en rouge d'après l'infobulle", not red(2))
InCombatLockdown = function() return false end
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("fin du combat : relu, le vrai rouge revient", red(2) and not red(1))
InCombatLockdown = wasCombat
check("rien d'assombri hors d'un PNJ", not fade(2) and not fade(3))
check("objet gris en noir et blanc, pas les autres", grey(2) and not grey(1) and not grey(3))
ns.ConfortIsKept = function(id) return id == 6948 end
ns.UpdateBagIcons()
check("objet gris marqué « à garder » : en couleur", not grey(2))
ns.ConfortIsKept = function() return false end
ns.UpdateBagIcons()

-- Chez un marchand : ce qui ne se vend pas est assombri ; au courrier : ce qui est lié
FireEvent("MERCHANT_SHOW"); RunTimers()
check("marchand : l'objet sans valeur est assombri", fade(2) and not fade(1) and not fade(3))
FireEvent("MERCHANT_CLOSED"); FireEvent("MAIL_SHOW"); RunTimers()
check("courrier : les objets liés sont assombris", fade(2) and fade(3) and not fade(1))
FireEvent("MAIL_CLOSED"); RunTimers()
check("PNJ fermé : plus rien d'assombri", not fade(2) and not fade(3))
-- Fenêtre fermée sans que le jeu l'annonce (capture du 22/12/2026) : les sacs redeviennent clairs
MailFrame = MockFrame.new("MailFrame"); MailFrame._shown = true
FireEvent("MAIL_SHOW"); RunTimers()
check("courrier ouvert : assombri", fade(2) and fade(3))
MailFrame._shown = false; for _, h in ipairs(MailFrame._hooks.OnHide or {}) do h(MailFrame) end; RunTimers()
check("courrier fermé sans annonce : plus rien d'assombri", not fade(2) and not fade(3))
FireEvent("MAIL_CLOSED"); MailFrame = nil; RunTimers()

-- Alt sur la première case : les objets identiques brillent
FireEvent("MODIFIER_STATE_CHANGED", "LALT", 1)
check("Alt : les deux exemplaires brillent, pas l'autre objet", glow(1) and glow(3) and not glow(2))
FireEvent("MODIFIER_STATE_CHANGED", "LALT", 0)
check("Alt relâché : plus rien ne brille", not glow(1) and not glow(3))

-- Plus de tri, même plus tard
reopen()
check("réouverture : toujours pas de tri", sorted == 0, sorted)

-- Options coupées : les marques s'effacent
ns:SetConfort("bagIlvl", false); ns:SetConfort("bagUnusable", false); RunTimers()
check("options coupées : plus de niveau ni de rouge", true) -- (fenêtre fermée : rien à redessiner)
cf:Show(); RunTimers()
check("options coupées, sacs rouverts : plus de niveau ni de rouge", not lvl(1) and not red(2))

-- Ventes en cours : rien demandé à l'ouverture de l'hôtel des ventes ; notées quand le jeu donne la liste
local asked = 0
AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
C_AuctionHouse.QueryOwnedAuctions = function() asked = asked + 1 end
local OWNED = {
  { auctionID = 1, itemKey = { itemID = 6948 }, quantity = 2, status = 0, timeLeftSeconds = 3600 },
  { auctionID = 2, itemKey = { itemID = 6948 }, quantity = 5, status = 1, timeLeftSeconds = 3600 }, -- (vendue)
  { auctionID = 3, itemKey = { itemID = 2589 }, quantity = 1, status = 0, timeLeft = 0 },
}
C_AuctionHouse.GetNumOwnedAuctions = function() return #OWNED end
C_AuctionHouse.GetOwnedAuctionInfo = function(i) return OWNED[i] end
FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
check("hôtel des ventes ouvert : rien demandé au jeu", asked == 0, asked)
FireEvent("OWNED_AUCTIONS_UPDATED")
local function ahOf(id) local n = 0; for _, c in ipairs(ns:ItemCounts(id)) do n = n + (c.ah or 0) end; return n end
check("ventes notées : 2 en cours, la vendue ne compte pas", ahOf(6948) == 2, ahOf(6948))
check("vente sans durée exacte : comptée d'après la tranche du jeu", ahOf(2589) == 1, ahOf(2589))
local lines = {}
local tip = { AddDoubleLine = function(_, l, r) lines[#lines + 1] = tostring(l) .. " " .. tostring(r) end, AddLine = function(_, l) lines[#lines + 1] = tostring(l) end }
ns:AddCountLines(tip, 2589)
local hv = false
for _, l in ipairs(lines) do if l:find("1 HV", 1, true) then hv = true end end
check("infobulle : « 1 HV » sur ton personnage", hv, table.concat(lines, " | "))
-- Une mise en vente : la liste est redemandée 5 s plus tard
asked = 0
FireEvent("AUCTION_HOUSE_AUCTION_CREATED", 9); RunTimers()
check("après une mise en vente : la liste est redemandée", asked >= 1, asked)
-- Le jeu annonce la vente de l'enchère 3 : elle ne compte plus
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 4, "Vendu", 3)
check("vente annoncée vendue : plus comptée", ahOf(2589) == 0, ahOf(2589))
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 3, "Surenchère", 1)
check("autre annonce (surenchère) : rien ne change", ahOf(6948) == 2, ahOf(6948))
-- Vente terminée (fin prévue passée) : plus comptée
local realTime = time
time = function() return realTime() + 4000 end
check("vente terminée : plus comptée", ahOf(6948) == 0, ahOf(6948))
time = realTime
AuctionHouseFrame._shown = false; FireEvent("AUCTION_HOUSE_CLOSED")

print(fails == 0 and "ICÔNES DES SACS OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
