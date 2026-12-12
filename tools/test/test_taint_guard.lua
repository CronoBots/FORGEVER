-- Garde : l'addon ne lance jamais lui-même le code du jeu qui écrit dans ses fenêtres. Une valeur écrite par l'addon
-- (même par une fonction de Blizzard qu'il appelle) bloque ensuite une action protégée qui la relit, au nom de FORGEVER
-- (rapports de la guilde du 08, 10 et 12/12/2026 : clic droit dans les sacs bloqué, UseContainerItem, après « Chercher à
-- l'HV »). Seuls hooksecurefunc et HookScript peuvent les nommer (ils passent après le jeu, sans rien écrire).
-- Complète tools/forever_api/check_api.py (appels par leur nom, liste taint_ok.txt) : ici, les appels par une variable.
local fails = 0
local function check(c, m, why) print((c and "OK     " or "ÉCHEC  ") .. m .. ((not c and why) and (" · " .. why) or "")); if not c then fails = fails + 1 end end
-- Fonctions et méthodes de Blizzard qui écrivent dans ses fenêtres, appelées (nom suivi de « ( ») ou passées à pcall
local NAMES = {
  -- hôtel des ventes, marchand, sacs, banque
  "SetDisplayMode", "StartSearch", "SetSearchText", "SendBrowseQuery", "AuctionFrameTab_OnClick", "AuctionFrameBrowse_Search",
  "PanelTemplates_SetTab", "MerchantFrame_Update", "MerchantFrame_SetFilter", "OpenAllBags", "CloseAllBags", "ToggleAllBags",
  "ToggleBackpack", "OpenBag", "CloseBag", "ToggleBag", "UpdateContainerFrameAnchors", "ContainerFrame_Update",
  -- questions du jeu (« Détruire l'objet ? », invitations…) : jamais montrées ni fermées par l'addon (Core.lua)
  "StaticPopup_Show", "StaticPopup_Hide", "StaticPopup_HideAll", "StaticPopupSpecial_Show", "StaticPopupSpecial_Hide",
  -- carte du monde : rien d'inscrit dedans (GuildMap.lua), ni carte changée
  "AddDataProvider", "RemoveDataProvider", "AcquirePin", "SetMapID",
  -- minicarte et œil de la recherche de groupe (ConfortMinicarte.lua)
  "UpdateMinimapConfig", "UpdateDefaultAnchor",
  -- fenêtres de discussion (ConfortBase.lua)
  "FCF_[%w_]+",
}
local FORBIDDEN = {}
for _, n in ipairs(NAMES) do
  FORBIDDEN[#FORBIDDEN + 1] = "%f[%w_]" .. n .. "%s*%("
  FORBIDDEN[#FORBIDDEN + 1] = "pcall%(%s*[%w_.:]*%f[%w_]" .. n .. "%s*[,)]"
  FORBIDDEN[#FORBIDDEN + 1] = "[^=~<>]=%s*[%w_.]*%f[%w_]" .. n .. "%f[^%w_(]" -- (rangée dans une variable)
end
-- (C_AuctionHouse.SendBrowseQuery, AH dans Auction.lua : fonction du client, permise ; seule la méthode de la fenêtre est visée)
local ALLOWED = { "hooksecurefunc", "HookScript", "C_AuctionHouse%.SendBrowseQuery", "pcall%(AH%.SendBrowseQuery" }
-- (fichiers listés par le TOC de l'addon : ceux que le jeu charge)
local found, seen = {}, 0
for f in io.lines("FORGEVER/FORGEVER.toc") do
  f = f:gsub("\r", ""):gsub("\\", "/")
  if not f:find("^#") and f:find("%.lua$") then f = "FORGEVER/" .. f; seen = seen + 1 else f = "" end
  if f ~= "" and not f:find("Data%.lua$") and not f:find("ApiList%.lua$") and not f:find("GuildErrors%.lua$") then
    local n = 0
    for line in io.lines(f) do
      n = n + 1
      local code = line:gsub("%-%-.*$", "")
      for _, pat in ipairs(FORBIDDEN) do
        if code:find(pat) then
          local ok = false
          for _, a in ipairs(ALLOWED) do if code:find(a) then ok = true end end
          if not ok then found[#found + 1] = f .. ":" .. n .. " " .. pat end
        end
      end
    end
  end
end
check(seen > 80, "tous les fichiers de l'addon lus (" .. seen .. ")")
check(#found == 0, "aucune fonction de Blizzard qui écrit dans ses fenêtres (hôtel des ventes, sacs, questions, carte, minicarte, discussion)", table.concat(found, " | "))
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("GARDE OK") end
