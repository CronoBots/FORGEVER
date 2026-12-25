local _, ns = ...

-- Petites aides : invocation, résurrection, champ de bataille et invitations de guilde (coupées au départ : elles
-- répondent à ta place, seulement si tu le demandes), alerte de respiration, bouton de l'objet de quête.

ns.ConfortDefine("social", "Répondre à ta place", {
  { key = "autoSummon", label = "Accepter les invocations", desc = "Dès que tu es hors combat. Maj maintenu : la fenêtre habituelle.", def = false },
})
ns.ConfortDefine("combat", "Survie", {
  { key = "autoRes", label = "Accepter les résurrections", desc = "Sauf si celui qui te ressuscite est en combat. Maj maintenu : la fenêtre habituelle.", def = false },
  { key = "autoRelease", label = "Libérer ton esprit en champ de bataille", desc = "Sauf si tu peux te ressusciter toi-même. Maj maintenu : à la main.", def = false },
  { key = "breathAlert", label = "Bientôt plus d'air", desc = "Le bord de l'écran rougit et un son te prévient à 20 puis à 10 secondes de la noyade.", def = false },
})
ns.ConfortDefine("quetes", "À l'écran", {
  { key = "questItem", label = "Bouton de l'objet de quête", desc = "L'objet à utiliser pour ta quête, seulement une fois sur place. Glisse-le où tu veux ; sa touche se choisit dans les raccourcis du jeu.", def = false },
}, 60)

local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function now() return GetTime and GetTime() or 0 end
local function calm() return not (InCombatLockdown and InCombatLockdown()) end
local function secret(v) return issecretvalue and issecretvalue(v) or false end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
end
local function yes(v) return v ~= nil and not secret(v) and v and true or false end

---------------------------------------------------------------------------
-- Invocation : acceptée hors combat ; si tu te bats, elle attend la fin du combat tant qu'elle est valable
---------------------------------------------------------------------------
local summonTick
local function stopSummon() if summonTick then summonTick:Cancel(); summonTick = nil end end
local function trySummon()
  local S = C_SummonInfo
  local left = num(ask(S and S.GetSummonConfirmTimeLeft)) or 0
  if left <= 0 or ns.ConfortPaused() or not ns:ConfortOn("autoSummon") then stopSummon() return true end
  if yes(ask(UnitAffectingCombat, "player")) or (PlayerCanTeleport and not yes(ask(PlayerCanTeleport))) then return false end
  local who, where = str(ask(S.GetSummonConfirmSummoner)), str(ask(S.GetSummonConfirmAreaName))
  S.ConfirmSummon()
  stopSummon()
  ns.NoticeAuto("summonSay", ns.FrEn("Invocation" .. (who and " de " .. who or "") .. " acceptée" .. (where and " : " .. where or ""), "Summon" .. (who and " from " .. who or "") .. " accepted" .. (where and ": " .. where or "")))
  return true
end
ns.ConfortEvent("autoSummon", "CONFIRM_SUMMON", function(_, _, starting)
  stopSummon()
  if yes(starting) or not (C_SummonInfo and C_SummonInfo.ConfirmSummon) then return end -- (quitter la zone de départ : à toi de voir)
  C_Timer.After(0.3, function()
    if not trySummon() then summonTick = C_Timer.NewTicker(1, trySummon) end
  end)
end)
ns.ConfortEvent("autoSummon", "CANCEL_SUMMON", stopSummon)

---------------------------------------------------------------------------
-- Résurrection
---------------------------------------------------------------------------
ns.ConfortEvent("autoRes", "RESURRECT_REQUEST", function(_, who)
  if ns.ConfortPaused() or not AcceptResurrect then return end
  if (num(ask(GetCorpseRecoveryDelay)) or 0) > 0 then return end
  who = str(who)
  -- En plein combat, c'est à toi de choisir le moment
  local busy = who and ask(UnitAffectingCombat, who)
  if secret(busy) or busy or yes(ask(C_InstanceEncounter and C_InstanceEncounter.IsEncounterInProgress)) then return end
  AcceptResurrect()
  ns.NoticeAuto("resSay", who and ns.FrEn("Résurrection de " .. who .. " acceptée", "Resurrection from " .. who .. " accepted") or ns.FrEn("Résurrection acceptée", "Resurrection accepted"))
end)

---------------------------------------------------------------------------
-- Champ de bataille : l'esprit libéré tout de suite
---------------------------------------------------------------------------
local function release(tries)
  local inside, kind = ask(IsInInstance)
  if not (yes(inside) and kind == "pvp") or ns.ConfortPaused() or not ns:ConfortOn("autoRelease") then return end
  if not yes(ask(UnitIsDead, "player")) or yes(ask(UnitIsGhost, "player")) then return end
  local own = ask(C_DeathInfo and C_DeathInfo.GetSelfResurrectOptions)
  if type(own) == "table" and #own > 0 then return end
  -- (en pleine chute, le jeu refuse : on attend le sol)
  if yes(ask(IsFalling)) then if tries > 0 then C_Timer.After(0.5, function() release(tries - 1) end) end return end
  if RepopMe then RepopMe() end
end
ns.ConfortEvent("autoRelease", "PLAYER_DEAD", function() C_Timer.After(0.6, function() release(20) end) end)

---------------------------------------------------------------------------
-- Invitations de guilde : réglage retiré le 20/12/2026, le jeu le fait (Échap › Options › Social : « Bloquer les
-- invitations de guilde »). Qui l'avait allumé ici a ce réglage du jeu allumé à sa place, une fois.
---------------------------------------------------------------------------
ns.ConfortAtStart(function()
  local st = ns.db and ns.db.confort
  if not (st and st.guildDecline) then return end
  st.guildDecline, st.guildDeclineSay = nil, nil
  if SetAutoDeclineGuildInvites then pcall(SetAutoDeclineGuildInvites, true) end
end)

---------------------------------------------------------------------------
-- Respiration : la barre du jeu suivie seulement tant que l'air baisse
---------------------------------------------------------------------------
local breath = {} -- { value, at, falling, told }
local breathTick, red
local function glow(on)
  if on and not red then
    red = CreateFrame("Frame", nil, UIParent)
    red:SetAllPoints(); red:SetFrameStrata("FULLSCREEN_DIALOG"); red:EnableMouse(false)
    local t = red:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints(); t:SetTexture("Interface\\FullScreenTextures\\LowHealth"); t:SetBlendMode("ADD")
    red:SetScript("OnUpdate", function(self)
      local fast = (breath.left or 20) <= 10
      self:SetAlpha(0.35 + 0.35 * math.abs(math.sin(now() * (fast and 5 or 2.5))))
    end)
  end
  if red then red:SetShown(on and true or false) end
end
local function stopBreath()
  if breathTick then breathTick:Cancel(); breathTick = nil end
  wipe(breath); glow(false)
end
local function readBreath()
  local ms = num(ask(GetMirrorTimerProgress, "BREATH")) or (breath.value - (now() - breath.at) * 1000)
  local left = ms / 1000
  breath.left = left
  if left > 20 or left <= 0 then if left > 22 then breath.told = nil end glow(false) return end
  glow(true)
  local step = left <= 10 and 10 or 20
  if breath.told and breath.told <= step then return end
  breath.told = step
  ns.Notice(ns.FrEn("Plus que " .. step .. " secondes d'air", "Only " .. step .. " seconds of air left"))
  if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master") end
end
local function startBreath(timer, value, _, scale, paused)
  if timer ~= "BREATH" then return end
  -- (échelle positive : tu reprends ton souffle)
  if (num(scale) or -1) >= 0 or paused == true or (num(paused) or 0) > 0 then stopBreath() return end
  breath.value, breath.at = num(value) or 60000, now()
  if not breathTick then breathTick = C_Timer.NewTicker(0.5, readBreath) end
  readBreath()
end
ns.ConfortEvent("breathAlert", "MIRROR_TIMER_START", function(_, ...) startBreath(...) end)
ns.ConfortEvent("breathAlert", "MIRROR_TIMER_STOP", function(_, timer) if timer == "BREATH" then stopBreath() end end)
ns.ConfortEvent("breathAlert", { "PLAYER_DEAD", "PLAYER_ENTERING_WORLD" }, stopBreath)
ns.ConfortWhen("breathAlert", function(on) if not on then stopBreath() end end)

---------------------------------------------------------------------------
-- Objet de quête : un bouton que tu cliques toi-même. Sécurisé : créé, réglé, montré et caché hors combat.
-- Il n'apparaît que sur place (signalé le 11/12/2026, capture à l'appui : il restait affiché partout, sans raison).
---------------------------------------------------------------------------
local button, near
local HERE, AWAY = 150, 220 -- mètres de l'objectif : il apparaît, puis disparaît
-- Toutes les quêtes qui ont un objet à utiliser : { index, quest, link, icon, charges }
local function usable()
  local out, Q = {}, C_QuestLog
  for i = 1, num(ask(Q and Q.GetNumQuestLogEntries)) or 0 do
    local link, icon, charges, late = ask(GetQuestLogSpecialItemInfo, i)
    local quest = str(link) and num(ask(Q.GetQuestIDForLogIndex, i))
    if quest and quest > 0 and (yes(late) or not yes(ask(Q.IsComplete, quest))) then
      out[#out + 1] = { index = i, quest = quest, link = link, icon = icon, charges = num(charges) or 0, id = tonumber(link:match("item:(%d+)")) }
    end
  end
  return out
end
-- Distance de l'objectif si tu es sur place : 0 dans la zone que la minicarte dessine pour la quête ; nil ailleurs
local function onSite(quest)
  if yes(ask(C_Minimap and C_Minimap.IsInsideQuestBlob, quest)) then return 0 end
  local sq, here = ask(C_QuestLog.GetDistanceSqToQuest, quest)
  if not (num(sq) and yes(here)) then return nil end
  local m = math.sqrt(math.max(0, sq))
  return m <= (button and button.e and button.e.quest == quest and AWAY or HERE) and m or nil
end
local function choose()
  local list = usable()
  near = #list > 0
  local tracked = num(ask(C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID))
  local best, d
  for _, e in ipairs(list) do
    local m = onSite(e.quest)
    if m and e.quest == tracked then return e end
    if m and (not best or m < d) then best, d = e, m end
  end
  return best
end
-- (le journal bouge pendant un combat, où le bouton ne peut pas changer : sa place est relue)
local function index(e) return num(ask(C_QuestLog.GetLogIndexForQuestID, e.quest)) or e.index end
local function cooldown()
  local e = button and button.e
  if not e then return end
  local start, duration, enable = ask(GetQuestLogSpecialItemCooldown, index(e))
  if num(start) and num(duration) and button.cd.SetCooldown then
    button.cd:SetCooldown(start, duration)
    button.icon:SetDesaturated(duration > 0 and num(enable) == 0)
  end
end
-- Posé sur la fenêtre du donjon (signalé le 11/12/2026 : il en cachait un coin) ? Renvoie son bord gauche et sa hauteur
local function onDungeon()
  local w = rawget(_G, "WFODungeonFrame")
  if not (w and w:IsShown()) then return nil end
  local l, r, t, b = w:GetLeft(), w:GetRight(), w:GetTop(), w:GetBottom()
  local x, y = button:GetCenter()
  if not (num(l) and num(r) and num(t) and num(b) and num(x) and num(y)) then return nil end
  if x + 26 < l or x - 26 > r or y - 60 > t or y + 26 < b then return nil end -- (60 : le nom de la quête est dessous)
  return l, r, y
end
local function place()
  local p = ns.db.confortPos and ns.db.confortPos.objetQuete
  button:ClearAllPoints()
  if type(p) == "table" and p[1] then button:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0) else button:SetPoint("CENTER", UIParent, "CENTER", 260, -190) end
  -- À côté de la fenêtre du donjon, jamais dessus ; ta place à toi reste gardée pour la suite
  local l, r, y = onDungeon()
  if l then button:ClearAllPoints(); button:SetPoint("CENTER", UIParent, "BOTTOMLEFT", l > 200 and l - 95 or r + 95, y) end
end
local function dropButton()
  if not (button and button.moving) then return end
  button.moving = false
  button:StopMovingOrSizing()
  local p, _, rp, x, y = button:GetPoint()
  ns.db.confortPos = ns.db.confortPos or {}
  ns.db.confortPos.objetQuete = { p, rp, x, y }
end
ns.ConfortEvent("questItem", "PLAYER_REGEN_DISABLED", dropButton) -- (en combat, le jeu ne laisse plus le lâcher)
local function build()
  local b = CreateFrame("Button", "FORGEVERObjetQuete", UIParent, "SecureActionButtonTemplate")
  b.e, b.moving = false, false
  b:SetSize(44, 44); b:SetFrameStrata("MEDIUM"); b:SetClampedToScreen(true); b:Hide()
  b:RegisterForClicks("LeftButtonUp"); b:SetAttribute("useOnKeyDown", false) -- (au relâchement : le glisser n'utilise rien)
  b:SetAttribute("type1", "item")
  -- (l'allure d'un bouton de tes barres d'action, et le nom de la quête dessous)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetPoint("BOTTOMRIGHT", -2, 2); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.frame = b:CreateTexture(nil, "OVERLAY"); b.frame:SetPoint("TOPLEFT", 0, 0); b.frame:SetPoint("BOTTOMRIGHT", 1, -1); b.frame:SetAtlas("UI-HUD-ActionBar-IconFrame")
  b.hover = b:CreateTexture(nil, "HIGHLIGHT"); b.hover:SetAllPoints(b.frame); b.hover:SetAtlas("UI-HUD-ActionBar-IconFrame-Mouseover")
  b.name = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); b.name:SetPoint("TOP", b, "BOTTOM", 0, -4); b.name:SetWidth(170); b.name:SetJustifyH("CENTER")
  if b.name.SetMaxLines then b.name:SetMaxLines(2) end
  b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate"); b.cd:SetAllPoints(b.icon)
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal"); b.count:SetPoint("BOTTOMRIGHT", -5, 5)
  b:SetMovable(true); b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function(self) if calm() then self:StartMoving(); self.moving = true end end)
  b:SetScript("OnDragStop", dropButton)
  b:SetScript("OnEnter", function(self)
    if not self.e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if not (GameTooltip.SetQuestLogSpecialItem and pcall(GameTooltip.SetQuestLogSpecialItem, GameTooltip, index(self.e))) then GameTooltip:SetHyperlink(self.e.link) end
    local name = str(ask(C_QuestLog.GetTitleForQuestID, self.e.quest))
    if name then GameTooltip:AddLine(name, 1, 0.82, 0) end
    ns.TrAdd(GameTooltip, "Clic : utiliser. Glisser : déplacer.", 0.7, 0.72, 0.78)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end
local function draw()
  local e = ns:ConfortOn("questItem") and choose() or nil
  if not e then if button then button.e = false; button:Hide() end return end
  if not button then button = build() end
  if not button.moving and (not button:IsShown() or onDungeon()) then place() end
  button.e = e
  local quest = str(ask(C_QuestLog.GetTitleForQuestID, e.quest)) or ""
  if ns.SetShownText then ns.SetShownText(button.name, quest) else button.name:SetText(quest) end
  button:SetAttribute("item", "item:" .. (e.id or 0))
  button.icon:SetTexture(e.icon)
  button.count:SetText(e.charges > 1 and tostring(e.charges) or "")
  button:Show(); cooldown()
end
local soon = false
local function refresh()
  if soon then return end
  soon = true
  C_Timer.After(0.3, function() soon = false; ns.ConfortCalm("questItem", draw) end)
end
ns.ConfortEvent("questItem", { "QUEST_LOG_UPDATE", "SUPER_TRACKING_CHANGED", "BAG_UPDATE_DELAYED", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }, refresh)
ns.ConfortEvent("questItem", "BAG_UPDATE_COOLDOWN", cooldown)
local walk
-- Noms des touches dans les options du jeu : toujours donnés, même quand l'aide est coupée (la touche y figure quand même)
ns.ConfortAtStart(function()
  _G["BINDING_NAME_CLICK FORGEVERObjetQuete:LeftButton"] = ns.FrEn("Utiliser l'objet de quête", "Use the quest item")
  -- (la barre de bijoux, ConfortBijoux.lua, ne les donne qu'une fois allumée)
  _G["BINDING_NAME_CLICK FORGEVERBijou1:LeftButton"] = ns.FrEn("Utiliser le bijou de gauche", "Use the left trinket")
  _G["BINDING_NAME_CLICK FORGEVERBijou2:LeftButton"] = ns.FrEn("Utiliser le bijou de droite", "Use the right trinket")
end)
ns.ConfortWhen("questItem", function(on)
  if on and not walk then walk = C_Timer.NewTicker(3, function() if near then refresh() end end) -- (tu approches d'un objectif, ou tu t'en vas)
  elseif not on and walk then walk:Cancel(); walk = nil end
  refresh()
end)

ns._Aides = { button = function() return button end, breath = breath, red = function() return red end } -- (tests)
