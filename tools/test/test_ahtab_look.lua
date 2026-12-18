-- Onglet de l'hôtel des ventes dessiné comme celui du jeu (demandé le 15/12/2026) : cadre, fonds, lignes, onglets et
-- boutons des modèles de Blizzard ; réglage pour garder le style de FORGEVER.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local MADE = {}
local create = CreateFrame
function CreateFrame(kind, name, parent, t, ...) local f = create(kind, name, parent, t, ...); if t then MADE[t] = (MADE[t] or 0) + 1; f._tmpl = t end return f end
local ART = {}
C_Texture = C_Texture or {}
C_Texture.GetAtlasInfo = function(n) if n:find("^auctionhouse%-") then ART[n] = true return { width = 10, height = 10 } end end
local function session(look)
  for k in pairs(MADE) do MADE[k] = nil end
  WFOAuctionPanel, WFOAuctionTab = nil, nil
  WFO_DB = nil
  ns = LoadAddon("FORGEVER")
  FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
  if look == false then ns:SetConfort("ahGameLook", false) end
  AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
  FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
  return WFOAuctionPanel
end
local P = session()
check("cadre du jeu autour du panneau", P and P.frame and P.frame._tmpl == "PortraitFrameTemplate")
check("zones creusées avec les fonds de l'hôtel des ventes", P.left.inset and P.right.inset and ART["auctionhouse-background-index"] and ART["auctionhouse-background-sell-right"])
check("vues en onglets du haut", P.tabs[1]._tmpl == "PanelTopTabButtonTemplate" and P.tabs[5]._tmpl == "PanelTopTabButtonTemplate")
check("boutons rouges du jeu", (MADE.UIPanelButtonTemplate or 0) >= 3, MADE.UIPanelButtonTemplate)
check("lignes rayées, survol et choix du jeu", ART["auctionhouse-rowstripe-1"] and ART["auctionhouse-ui-row-highlight"] and ART["auctionhouse-ui-row-select"])
P.tabs[2]._scripts.OnClick(P.tabs[2]); RunTimers()
check("onglet : change de vue", ns._AHPanelState.view == "buy", ns._AHPanelState.view)
local okLook = pcall(function() for _, r in ipairs(P.left.rows) do r:Look() end end)
check("lignes redessinées sans erreur", okLook)
-- Réglage coupé : le style de FORGEVER
P = session(false)
check("réglage coupé : ni cadre ni onglets du jeu", P and type(P.frame) ~= "table" and not MADE.PortraitFrameTemplate and not MADE.PanelTopTabButtonTemplate)
print(fails == 0 and "OK" or "")
if fails > 0 then error(fails .. " échec(s)") end
