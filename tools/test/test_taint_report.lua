-- Action bloquée par le jeu : le rapport envoyé au développeur nomme les valeurs du jeu touchées par un addon
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
-- (depuis le 25/12/2026, un rapport ne part que si le développeur est dans la guilde)
table.insert(GUILD_ROSTER, { "Drakotan Hurlesang-", "Membre", 3, 60, "", "", "", "", false, 0, "MAGE" })
ns = LoadAddon("FORGEVER")
local fails = 0
local function check(c, m) print((c and "OK     " or "ÉCHEC  ") .. m); if not c then fails = fails + 1 end end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()

check(ns.TaintSuspects() == "", "sans issecurevariable (vieux client, essais) : rien, sans erreur")
-- Jeu simulé : MerchantFrame.selectedTab touché par FORGEVER, BankFrame.x par un autre addon
MerchantFrame = { selectedTab = 1, price = 0 }
BankFrame = { activeTabIndex = 1, BankPanel = { bankType = 0 } }
local tainted = { [MerchantFrame] = { selectedTab = "FORGEVER" }, [BankFrame.BankPanel] = { bankType = "Bagnon" } }
issecurevariable = function(t, k)
  if k == nil then return true end
  local by = tainted[t] and tainted[t][k]
  if by then return false, by end
  return true
end
local s = ns.TaintSuspects()
check(s:find("MerchantFrame.selectedTab", 1, true) == 1, "valeur touchée par nous nommée en premier : " .. s)
check(s:find("BankFrame.BankPanel.bankType[Bagnon]", 1, true) ~= nil, "valeur touchée par un autre addon, avec son nom")
check(not s:find("price", 1, true), "valeurs intactes non citées")
-- Gestionnaire de fenêtres du jeu et carte du monde surveillés aussi
local oldUP, oldWM = UIPanelWindows, WorldMapFrame
UIPanelWindows = { MerchantFrame = { area = "left" } }
WorldMapFrame = { isMaximized = false }
tainted[UIPanelWindows.MerchantFrame] = { area = "FORGEVER" }
tainted[WorldMapFrame] = { isMaximized = "FORGEVER" }
s = ns.TaintSuspects()
check(s:find("UIPanelWindows.MerchantFrame.area", 1, true) ~= nil, "gestionnaire de fenêtres du jeu touché : nommé")
check(s:find("WorldMapFrame.isMaximized", 1, true) ~= nil, "carte du monde touchée : nommée")
-- Rapport coupé à 400 caractères : gestionnaire de fenêtres et carte avant les champs des fenêtres (« MerchantFrame… »)
check(s:find("UIPanelWindows.MerchantFrame.area", 1, true) < s:find("MerchantFrame.selectedTab", 1, true)
  and s:find("WorldMapFrame.isMaximized", 1, true) < s:find("MerchantFrame.selectedTab", 1, true),
  "gestionnaire de fenêtres et carte nommés en premier : " .. s)
-- Une fonction du jeu remplacée par un addon passe avant tout
local oldHide = HideUIPanel
HideUIPanel = function() end
tainted[_G] = { HideUIPanel = "FORGEVER" }
local oldIsv = issecurevariable
issecurevariable = function(t, k)
  if k == nil then local by = tainted[_G][t]; if by then return false, by end return true end
  return oldIsv(t, k)
end
s = ns.TaintSuspects()
check(s:find("HideUIPanel", 1, true) == 1, "fonction du jeu touchée nommée tout en premier : " .. s)
issecurevariable, HideUIPanel = oldIsv, oldHide
UIPanelWindows, WorldMapFrame = oldUP, oldWM

-- Bout à bout : l'événement du jeu → sauvegarde → message de guilde
local sent
ns._guildSend = function(kind, payload) sent = payload end
IsInGuild = function() return true end
ns.opts.shareErrors = true
FireEvent("ADDON_ACTION_FORBIDDEN", "FORGEVER", "UseContainerItem()")
local b = ns.db.blockedOurs and ns.db.blockedOurs["UseContainerItem()"]
check(b and b.taint and b.taint:find("MerchantFrame.selectedTab", 1, true), "cause gardée dans la sauvegarde")
check(sent and sent:find("touché : MerchantFrame.selectedTab", 1, true), "cause envoyée au développeur : " .. tostring(sent))
-- Réception chez le développeur
ns.db.errReports = {}
ns:GuildErrorMessage("Membre-Hurlesang", sent)
local r = ns:GuildErrorReports()[1]
check(r and r.where:find("MerchantFrame.selectedTab", 1, true), "cause reçue et gardée chez le développeur")
issecurevariable = nil; MerchantFrame = nil; BankFrame = nil
if fails > 0 then print("ÉCHEC : " .. fails) end
