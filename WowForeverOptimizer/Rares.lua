local ADDON, ns = ...

-- Monstres rares : repérés sur les barres de nom, au survol, en cible ou sur la minimap (vignettes du jeu).
-- Alerte à l'écran + son + crâne (si tu peux marquer), butin utile pour ta spé, journal des rares vus,
-- et partage avec la guilde (les membres avec l'addon reçoivent l'alerte avec la position).

local PREFIX = "WFOR"
local CLASSES = { rare = "Rare", rareelite = "Rare élite", worldboss = "Boss mondial" }
local QUIET = 300 -- même rare : une alerte toutes les 5 minutes au plus

local lastAlert = {}

local function npcIdFromGUID(guid)
  if not ns.isStr(guid) then return nil end
  local kind, _, _, _, _, id = strsplit("-", guid)
  if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
  return nil
end

local function zoneAndPos(unit)
  local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local x, y
  if mapID and C_Map.GetPlayerMapPosition then
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
    if ok and pos and pos.GetXY then x, y = pos:GetXY() end
  end
  local zone = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or ""
  return mapID, zone, x and math.floor(x * 1000) / 10 or nil, y and math.floor(y * 1000) / 10 or nil
end

local function posText(x, y)
  if not (x and y) then return "" end
  return string.format(" (%.1f, %.1f)", x, y)
end

local function lootText(npc)
  local loot = npc and ns.NPC_LOOT and ns.NPC_LOOT[npc]
  if not loot then return nil end
  local ok, ups = pcall(ns.UpgradesAmong, ns, loot, 2)
  if not ok or #ups == 0 then return nil end
  local parts = {}
  for _, x in ipairs(ups) do parts[#parts + 1] = ns:ItemLinkOrName(x.d.id) .. string.format(" |cff00ff00+%.0f %%|r", x.pct or 0) end
  return table.concat(parts, ", ")
end

local function alert(msg)
  if RaidNotice_AddMessage and RaidWarningFrame then
    pcall(RaidNotice_AddMessage, RaidWarningFrame, msg, ChatTypeInfo and ChatTypeInfo.RAID_WARNING or { r = 1, g = 0.5, b = 0 })
  end
  if ns:Opt("rareSound") and PlaySound then
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
  end
  if FlashClientIcon then pcall(FlashClientIcon) end
end

-- Journal : un enregistrement par rare (dernière fois vu, zone, position, nombre de fois)
function ns:RareLog()
  self.db.rares = self.db.rares or {}
  return self.db.rares
end

local function record(npc, name, cls, zone, x, y, by)
  local log = ns:RareLog()
  local key = npc or name
  local r = log[key] or { name = name, n = 0 }
  r.name, r.cls, r.zone, r.x, r.y, r.t, r.by = name, cls, zone, x, y, time(), by
  r.n = (r.n or 0) + 1
  log[key] = r
end

local function shareGuild(npc, name, cls, mapID, x, y)
  if not (ns:Opt("rareShare") and IsInGuild and IsInGuild()) then return end
  local fn = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
  if not fn then return end
  local msg = table.concat({ 1, npc or 0, (name or ""):gsub("%^", ""), cls or "", mapID or 0, x or "", y or "" }, "^")
  pcall(fn, PREFIX, msg, "GUILD")
end

-- Noms des PNJ dans la langue du jeu, appris en les croisant (les fichiers du jeu ne donnent que l'anglais)
local function learnName(unit)
  if not (ns.db and ns.ITEMS_NPC) then return end
  local npc = npcIdFromGUID(UnitGUID and UnitGUID(unit))
  if npc and ns.ITEMS_NPC[npc] then
    local name = UnitName(unit)
    if ns.isStr(name) and name ~= "" and name ~= UNKNOWNOBJECT then
      ns.db.npcNames = ns.db.npcNames or {}
      ns.db.npcNames[npc] = name
    end
  end
end

-- Unité visible : un rare vivant ?
function ns:CheckRareUnit(unit)
  if unit and UnitExists and UnitExists(unit) then pcall(learnName, unit) end
  if not (self.db and self:Opt("rareAlert")) or not unit or not UnitExists or not UnitExists(unit) then return end
  local cls = UnitClassification and UnitClassification(unit)
  if not CLASSES[cls] then return end
  if UnitIsDead(unit) or (UnitIsPlayer and UnitIsPlayer(unit)) then return end
  local npc = npcIdFromGUID(UnitGUID and UnitGUID(unit))
  local name = UnitName(unit)
  local key = npc or name
  if not key then return end
  local now = GetTime()
  -- Crâne dès que possible, même si l'alerte a déjà été donnée
  if ns:Opt("rareMark") and SetRaidTarget and GetRaidTargetIndex and not GetRaidTargetIndex(unit) then
    local can = not (IsInGroup and IsInGroup()) or (UnitIsGroupLeader and UnitIsGroupLeader("player"))
      or (UnitIsGroupAssistant and UnitIsGroupAssistant("player"))
    if can then pcall(SetRaidTarget, unit, 8) end
  end
  if lastAlert[key] and now - lastAlert[key] < QUIET then return end
  lastAlert[key] = now
  local mapID, zone, x, y = zoneAndPos(unit)
  record(npc, name, cls, zone, x, y)
  local lvl = UnitLevel(unit)
  local head = string.format("%s repéré : %s%s", CLASSES[cls], name or "?", (lvl and lvl > 0) and (" (niv. " .. lvl .. ")") or "")
  alert("|cffff8000" .. head .. "|r")
  ns.Print("|cffff8000" .. head .. "|r — " .. zone .. posText(x, y))
  local loot = lootText(npc)
  if loot then ns.Print("  Butin utile pour toi : " .. loot) end
  shareGuild(npc, name, cls, mapID, x, y)
end

-- Vignettes (icônes de la minimap) : rares annoncés par le jeu, même hors de vue
local seenVignette = {}
function ns:CheckVignettes()
  if not (self.db and self:Opt("rareAlert")) or not (C_VignetteInfo and C_VignetteInfo.GetVignettes) then return end
  local ok, list = pcall(C_VignetteInfo.GetVignettes)
  if not ok or type(list) ~= "table" then return end
  for _, guid in ipairs(list) do
    if not seenVignette[guid] then
      local okI, v = pcall(C_VignetteInfo.GetVignetteInfo, guid)
      -- Trésors et coffres (icône « Loot » ou objet du décor) : alerte à part, option « Trésors »
      local atlas = okI and v and v.atlasName or ""
      local isTreasure = okI and v and v.name and (atlas:find("Loot") or atlas:find("Treasure")
        or (ns.isStr(v.objectGUID) and v.objectGUID:find("^GameObject")))
      if isTreasure and not seenVignette[guid] then
        seenVignette[guid] = true
        if ns:Opt("treasureAlert") then
          local mapID, zone, x, y = zoneAndPos()
          local vx, vy
          if mapID and C_VignetteInfo.GetVignettePosition then
            local okP, pp = pcall(C_VignetteInfo.GetVignettePosition, guid, mapID)
            if okP and pp and pp.GetXY then vx, vy = pp:GetXY(); vx, vy = math.floor(vx * 1000) / 10, math.floor(vy * 1000) / 10 end
          end
          ns.db.treasures = ns.db.treasures or {}
          local key = v.name .. "@" .. (zone or "")
          local r = ns.db.treasures[key] or { name = v.name, n = 0 }
          r.zone, r.x, r.y, r.t, r.n = zone, vx or x, vy or y, time(), (r.n or 0) + 1
          ns.db.treasures[key] = r
          if ns:Opt("rareSound") and PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.UI_EPICLOOT_TOAST) or 31578, "Master") end
          ns.Print("|cffffd100Trésor sur la carte :|r " .. v.name .. " — " .. (zone or "") .. posText(vx, vy))
          if mapID and vx and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
            pcall(function() C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, vx / 100, vy / 100)) end)
          end
        end
      end
      if okI and v and v.name and not v.isDead and not isTreasure and (v.objectGUID == nil or npcIdFromGUID(v.objectGUID)) then
        seenVignette[guid] = true
        local npc = npcIdFromGUID(v.objectGUID)
        local key = npc or v.name
        local now = GetTime()
        if not (lastAlert[key] and now - lastAlert[key] < QUIET) then
          lastAlert[key] = now
          local mapID, zone, x, y = zoneAndPos()
          local vx, vy
          if mapID and C_VignetteInfo.GetVignettePosition then
            local okP, p = pcall(C_VignetteInfo.GetVignettePosition, guid, mapID)
            if okP and p and p.GetXY then vx, vy = p:GetXY(); vx, vy = math.floor(vx * 1000) / 10, math.floor(vy * 1000) / 10 end
          end
          record(npc, v.name, "rare", zone, vx or x, vy or y)
          alert("|cffff8000Rare sur la carte : " .. v.name .. "|r")
          ns.Print("|cffff8000Rare sur la carte :|r " .. v.name .. " — " .. zone .. posText(vx, vy))
          local loot = lootText(npc)
          if loot then ns.Print("  Butin utile pour toi : " .. loot) end
          shareGuild(npc, v.name, "rare", mapID, vx, vy)
        end
      end
    end
  end
end

-- Alerte reçue d'un membre de la guilde
function ns:OnRareMessage(prefix, msg, channel, sender)
  if prefix ~= PREFIX or channel ~= "GUILD" or not ns:Opt("rareShare") then return end
  local who = ns.ShortName and ns.ShortName(sender) or sender
  if who == UnitName("player") then return end
  local v, npc, name, cls, mapID, x, y = strsplit("^", msg)
  if v ~= "1" or not ns.isStr(name) or name == "" then return end
  npc = tonumber(npc)
  local key = (npc and npc > 0) and npc or name
  local now = GetTime()
  if lastAlert[key] and now - lastAlert[key] < QUIET then return end
  lastAlert[key] = now
  local zone
  mapID = tonumber(mapID)
  if mapID and mapID > 0 and C_Map and C_Map.GetMapInfo then
    local ok, info = pcall(C_Map.GetMapInfo, mapID)
    zone = ok and info and info.name
  end
  x, y = tonumber(x), tonumber(y)
  record(npc and npc > 0 and npc or nil, name, cls, zone or "?", x, y, who)
  alert("|cff40c0ffGuilde : " .. who .. " a repéré " .. name .. "|r")
  ns.Print(string.format("|cff40c0ffGuilde|r : %s a repéré |cffff8000%s|r — %s%s", who, name, zone or "?", posText(x, y)))
  -- Point sur la carte du monde, si le jeu le permet
  if mapID and x and y and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
    pcall(function() C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x / 100, y / 100)) end)
  end
end

function ns:InitRares()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
  elseif RegisterAddonMessagePrefix then pcall(RegisterAddonMessagePrefix, PREFIX) end
  local f = CreateFrame("Frame")
  for _, ev in ipairs({ "NAME_PLATE_UNIT_ADDED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_TARGET_CHANGED", "VIGNETTE_MINIMAP_UPDATED",
    "VIGNETTES_UPDATED", "CHAT_MSG_ADDON", "ZONE_CHANGED_NEW_AREA" }) do pcall(f.RegisterEvent, f, ev) end
  f:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
    if event == "NAME_PLATE_UNIT_ADDED" then pcall(ns.CheckRareUnit, ns, a1)
    elseif event == "UPDATE_MOUSEOVER_UNIT" then pcall(ns.CheckRareUnit, ns, "mouseover")
    elseif event == "PLAYER_TARGET_CHANGED" then pcall(ns.CheckRareUnit, ns, "target")
    elseif event == "CHAT_MSG_ADDON" then pcall(ns.OnRareMessage, ns, a1, a2, a3, a4)
    elseif event == "ZONE_CHANGED_NEW_AREA" then seenVignette = {}
    else pcall(ns.CheckVignettes, ns) end
  end)
end
