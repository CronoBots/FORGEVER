-- Garde : l'addon ne change jamais lui-même l'état des fenêtres du jeu que relit un clic dans les sacs. Une valeur écrite
-- par l'addon (même par une fonction de Blizzard qu'il appelle) bloque ensuite le clic droit sur un objet, au nom de
-- FORGEVER (rapports de la guilde du 08, 10 et 12/12/2026 : UseContainerItem, onglet de l'hôtel des ventes changé par
-- « Chercher à l'HV »). Seuls hooksecurefunc et HookScript peuvent les nommer (ils passent après le jeu, sans rien écrire).
local fails = 0
local function check(c, m, why) print((c and "OK     " or "ÉCHEC  ") .. m .. ((not c and why) and (" · " .. why) or "")); if not c then fails = fails + 1 end end
-- Fonctions de Blizzard qui écrivent dans l'hôtel des ventes, le marchand, la banque ou les sacs
local FORBIDDEN = { "SetDisplayMode", "StartSearch", "SetSearchText", "SendBrowseQuery%(", "AuctionFrameTab_OnClick", "AuctionFrameBrowse_Search",
  "PanelTemplates_SetTab", "MerchantFrame_Update", "MerchantFrame_SetFilter", "OpenAllBags", "CloseAllBags", "ToggleAllBags",
  "ToggleBackpack", "UpdateContainerFrameAnchors%(", "ContainerFrame_Update", "HideUIPanel%(%s*parent", "HideUIPanel%(%s*AuctionHouseFrame",
  "HideUIPanel%(%s*MerchantFrame", "HideUIPanel%(%s*BankFrame" }
-- (C_AuctionHouse.SendBrowseQuery : fonction du client, permise ; seule la méthode de la fenêtre est visée)
local ALLOWED = { "hooksecurefunc", "HookScript", "C_AuctionHouse%.SendBrowseQuery" }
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
check(#found == 0, "aucune fonction de Blizzard qui écrit dans l'hôtel des ventes, le marchand, la banque ou les sacs", table.concat(found, " | "))
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("GARDE OK") end
