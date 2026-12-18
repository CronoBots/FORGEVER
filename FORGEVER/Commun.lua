-- FORGEVER — Trois règles communes à toute l'addon : les objets à ne jamais vendre, les messages de butin du jeu, et
-- « aller quelque part » sur la carte.
local _, ns = ...

---------------------------------------------------------------------------
-- Objets à garder
---------------------------------------------------------------------------
-- Objet à ne pas vendre : « garder » (marqué par le joueur), « quest » (une quête de ton journal le demande), « ensemble » (pièce d'un de tes ensembles
-- d'équipement), sinon false
function ns.KeptItem(id)
  id = tonumber(id)
  if not id then return false end
  if ns.ConfortIsKept and ns.ConfortIsKept(id) then return "garder" end
  if ns.InGearSet and ns:InGearSet(id) then return "ensemble" end
  local quests, Q = (ns.QUEST_ITEMS or {})[id], C_QuestLog
  if quests and Q and Q.IsOnQuest then
    for q in quests:gmatch("%d+") do
      local ok, on = pcall(Q.IsOnQuest, tonumber(q))
      if ok and on and not (issecretvalue and issecretvalue(on)) then return "quest" end
    end
  end
  return false
end

---------------------------------------------------------------------------
-- Objets reçus, d'après le message du jeu (butin à l'écran, compteur de farm)
---------------------------------------------------------------------------
-- Début des messages du jeu pour tes propres objets (formats du client, sinon français et anglais).
-- Les objets des autres joueurs (« X reçoit le butin : … ») et les jets de dés ne commencent pas ainsi.
-- « loot » : monstre, coffre, minerai, plante, peau ; « item » : achat, courrier, récompense de quête ; « craft » : créé.
local FORMATS = {
  { "LOOT_ITEM_SELF", "loot" }, { "LOOT_ITEM_SELF_MULTIPLE", "loot" }, { "LOOT_ITEM_PUSHED_SELF", "item" },
  { "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "item" }, { "LOOT_ITEM_CREATED_SELF", "craft" }, { "LOOT_ITEM_CREATED_SELF_MULTIPLE", "craft" },
}
local FALLBACK = {
  { "Vous recevez le butin : %s.", "loot" }, { "Vous recevez l'objet : %s.", "item" }, { "Vous créez : %s.", "craft" },
  { "You receive loot: %s.", "loot" }, { "You receive item: %s.", "item" }, { "You create: %s.", "craft" },
}
local prefixes
local function selfPrefixes()
  if prefixes then return prefixes end
  prefixes = {}
  local seen = {}
  local function add(fmt, kind)
    local pre = ns.isStr(fmt) and fmt:match("^(.-)%%s")
    if pre and #pre >= 4 and not seen[pre] then seen[pre] = true; prefixes[#prefixes + 1] = { pre, kind } end
  end
  for _, k in ipairs(FORMATS) do add(rawget(_G, k[1]), k[2]) end
  for _, f in ipairs(FALLBACK) do add(f[1], f[2]) end
  return prefixes
end
-- id, lien, nombre, couleur, sorte ; nil si le message ne parle pas d'un objet à toi
function ns.LootMessage(msg)
  if not ns.isStr(msg) then return nil end -- valeur secrète (combat) : ignorée
  local kind
  for _, pre in ipairs(selfPrefixes()) do
    if msg:sub(1, #pre[1]) == pre[1] then kind = pre[2]; break end
  end
  if not kind then return nil end
  local id = tonumber(msg:match("|Hitem:(%d+)"))
  if not id then return nil end
  local s, e = msg:find("|Hitem:.-|h.-|h")
  local link = msg:sub(s, e)
  local color = msg:sub(1, s - 1):match("(|c%x%x%x%x%x%x%x%x)$")
  local tail = msg:sub(e + 1)
  local count = tonumber(tail:match("x(%d+)")) or 1
  return id, (color or "") .. link .. (color and "|r" or ""), count, color, kind
end

---------------------------------------------------------------------------
-- Cibler un PNJ d'un clic, et lui mettre le signe choisi (Réglages › Donjons, « targetMark » : crâne au départ) : un seul
-- bouton sécurisé du jeu (cibler et marquer sont des actions protégées), posé hors combat sur ce que la souris survole,
-- sans y être accroché. Tout se fait dans la macro du bouton, sur le clic du joueur : l'addon n'appelle pas lui-même la
-- fonction qui pose un signe. En combat, rien : le jeu l'interdit, le clic garde son effet ordinaire.
-- mod = "alt" : seulement Alt + clic, le clic simple reste celui dessous.
-- noMark : cibler sans poser de signe (une bête à apprivoiser ou qui enseigne une technique).
---------------------------------------------------------------------------
-- Signes du jeu : 1 étoile … 8 crâne ; 0 : aucun
local MARK_TEX = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
ns.MARK_NAMES = { [0] = "Aucun", "Étoile", "Cercle", "Losange", "Triangle", "Lune", "Carré", "Croix", "Crâne" }
function ns.TargetMark()
  local m = tonumber(ns.db and ns:Confort("targetMark"))
  return (m and m >= 0 and m <= 8) and math.floor(m) or 8
end
function ns.MarkIcon(m, size)
  m = tonumber(m) or 0
  return m > 0 and string.format("|T%s%d:%d|t", MARK_TEX, m, size or 14) or ""
end
-- La commande du jeu qui pose un signe (« /targetmarker » ; « /tm » est souvent pris par un autre addon)
local markCmd
local function markCommand()
  if markCmd then return markCmd end
  for i = 1, 9 do
    local c = rawget(_G, "SLASH_TARGET_MARKER" .. i)
    if ns.isStr(c) and c ~= "" and c:lower() ~= "/tm" then markCmd = c; return c end
  end
  markCmd = "/targetmarker"
  return markCmd
end
-- Macro du bouton : la cible d'abord vidée (PNJ trop loin : rien n'est ciblé, le signe ne tombe pas sur un autre), puis
-- « ~ » : pas de signe sur un PNJ qui en a déjà un
function ns.TargetMacro(name, mark)
  mark = mark or ns.TargetMark()
  if mark <= 0 then return "/targetexact " .. name end
  return "/cleartarget\n/targetexact " .. name .. "\n" .. markCommand() .. " ~" .. mark
end
local targetBtn
local function targetButton()
  if targetBtn then return targetBtn end
  local b = CreateFrame("Button", "FORGEVERTargetButton", UIParent, "SecureActionButtonTemplate")
  b:SetFrameStrata("TOOLTIP"); b:RegisterForClicks("AnyUp"); b:Hide()
  b:SetAttribute("useOnKeyDown", false)
  b.owner, b.mod, b.who = false, false, false
  local function hide(self) if not InCombatLockdown() then self:Hide(); self.owner = false end end
  b:SetScript("OnEnter", function(self)
    local o, f = self.owner, self.owner and self.owner:GetScript("OnEnter")
    if f then f(o) end
  end)
  b:SetScript("OnLeave", function(self)
    local o, f = self.owner, self.owner and self.owner:GetScript("OnLeave")
    if f then f(o) end
    hide(self)
  end)
  b:SetScript("PostClick", function(self, button)
    local o = self.owner
    if self.mod and not (IsAltKeyDown and IsAltKeyDown()) then
      -- Clic gauche sans Alt : celui du cadre dessous (les autres boutons de la souris n'y faisaient rien)
      local f = button == "LeftButton" and o and o:GetScript("OnClick")
      if f then f(o, button) end
      return
    end
  end)
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_REGEN_ENABLED")
  ev:SetScript("OnEvent", function() if b:IsShown() and not b:IsMouseOver() then hide(b) end end)
  targetBtn = b
  return b
end
function ns.TargetOver(owner, name, mod, noMark)
  if InCombatLockdown() or not (owner and ns.isStr(name) and name ~= "") then return false end
  local l, bt, w, h = owner:GetLeft(), owner:GetBottom(), owner:GetWidth(), owner:GetHeight()
  if not (ns.isNum(l) and ns.isNum(bt) and ns.isNum(w) and ns.isNum(h)) then return false end
  local b = targetButton()
  local macro = ns.TargetMacro(name, noMark and 0 or nil)
  b:SetAttribute("type1", (not mod) and "macro" or nil); b:SetAttribute("macrotext1", (not mod) and macro or nil)
  b:SetAttribute("alt-type1", mod == "alt" and "macro" or nil); b:SetAttribute("alt-macrotext1", mod == "alt" and macro or nil)
  b.owner, b.mod, b.who, b.noMark = owner, mod or false, name, noMark and true or false
  -- Même place et même taille que le cadre survolé, mais posé sur l'écran lui-même
  local s = (owner:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  b:ClearAllPoints()
  b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l * s, bt * s)
  b:SetSize(w * s, h * s)
  b:Show()
  return true
end
ns._TargetButton = function() return targetBtn end -- (tests)

---------------------------------------------------------------------------
-- Aller quelque part : repère du jeu, et la carte si on la demande
---------------------------------------------------------------------------
-- map : numéro de la carte ; x, y : de 0 à 100. Renvoie true si un repère a été posé.
function ns.GoTo(map, x, y, label, open)
  map, x, y = tonumber(map), tonumber(x), tonumber(y)
  if not (map and x and y) then return false end
  ns.GoLabel = { map = map, x = x, y = y, label = ns.isStr(label) and label ~= "" and label or ns.FrEn("Ton repère", "Your pin") } -- (nom sous la flèche)
  local done = false
  if C_Map and C_Map.SetUserWaypoint and UiMapPoint then
    done = pcall(function()
      C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100))
      if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    end)
  end
  if open then
    if ns.Restricted() then ns.Notice("En combat, l'addon ne peut pas changer la carte.")
    elseif C_Map and C_Map.OpenWorldMap then pcall(C_Map.OpenWorldMap, map) end
  end
  return done
end
---------------------------------------------------------------------------
-- Petits outils partagés par FORGEVER et ses modules (une seule copie : 18/12/2026)
---------------------------------------------------------------------------
-- Nom d'une carte du jeu (C_Map) : nil s'il ne la connaît pas (MapNameOrNil), « carte n » sinon (UiMapName)
function ns.MapNameOrNil(map)
  if not (map and map > 0 and C_Map and C_Map.GetMapInfo) then return nil end
  local ok, i = pcall(C_Map.GetMapInfo, map)
  return ok and type(i) == "table" and ns.isStr(i.name) and i.name or nil
end
function ns.UiMapName(map) return ns.MapNameOrNil(map) or ("carte " .. tostring(map)) end
-- Nombre lisible (« 12 500 »), « — » s'il manque
function ns.NumOrDash(n) return ns.isNum(n) and ns.BigNum(n) or "—" end
-- Place : « 1er, 2e… » ; « 1st, 2nd, 3rd, 4th… 11th, 12th, 13th… 21st »
function ns.Ordinal(n)
  local en = (n % 100 >= 11 and n % 100 <= 13) and "th" or ({ "st", "nd", "rd" })[n % 10] or "th"
  return n .. ns.FrEn(n == 1 and "er" or "e", en)
end
-- Nom sans le royaume ; withClass : avec la classe entre parenthèses. x = { name, class (« HUNTER »…) }
function ns.ShortName(name) return (tostring(name or "?"):match("^[^%-]+")) end
function ns.ClassColoredName(x, withClass)
  local nm = ns.ShortName(x.name)
  local col = x.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[x.class]
  local cls = withClass and x.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[x.class]
  return ((col and col.colorStr) and ("|c" .. col.colorStr .. nm .. "|r") or nm) .. (cls and (" (" .. cls .. ")") or "")
end
-- Monnaie « points d'honneur » (pas les marques) d'après son nom, en français ou en anglais
function ns.IsHonorName(name)
  local low = tostring(name or ""):lower()
  return (low:find("honneur", 1, true) or low:find("honor", 1, true)) and not low:find("marque", 1, true) and not low:find("mark", 1, true) and true or false
end
-- Canal des messages d'addon du groupe : instance, raid ou groupe ; nil hors groupe
function ns.GroupChannel()
  if not (IsInGroup and IsInGroup()) then return nil end
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  return IsInRaid and IsInRaid() and "RAID" or "PARTY"
end
