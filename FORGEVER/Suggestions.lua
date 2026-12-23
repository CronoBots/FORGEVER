-- FORGEVER — Suggestions au bon moment : la première fois qu'une aide servirait (entrée en champ de bataille, en
-- donjon, chez un marchand, une quête prise…), une petite carte la propose : « Activer » ou « Non merci ». Une seule
-- fois par aide, jamais en combat, au plus une toutes les dix minutes ; rien n'est allumé sans ton clic. Demandé le
-- 19/12/2026 : « les options sont trop cachées, il faut le savoir pour s'imaginer les possibilités ». Coupées d'un
-- interrupteur (Réglages › À découvrir).
local _, ns = ...

ns.ConfortDefine("general", "Découvrir FORGEVER", {
  { key = "discoverTips", label = "Suggestions d'aides au bon moment", def = true,
    desc = "La première fois qu'une aide te servirait, une petite carte te la propose. Une seule fois par aide." },
}, 5)

-- Moment → aide proposée, avec sa phrase
local TIPS = {
  pvp = { key = "bgHelper", text = "Une aide pendant la partie : score, fin estimée, bases et drapeaux." },
  queue = { key = "queueCard", text = "Un cadre pour ta recherche en cours, à la place de l'œil : temps passé et attente estimée." },
  dungeon = { key = "dungeonWindow", text = "Une petite fenêtre du donjon : boss, butin et quêtes d'ici." },
  merchant = { key = "sellJunk", text = "Vendre tes objets gris tout seul chez le marchand." },
  loot = { key = "quickLoot", text = "Ramasser le butin plus vite, sans fenêtre à cliquer." },
  quest = { key = "questTarget", text = "Un bouton qui cible le monstre de ta quête, avec sa chance de butin." },
}
ns._SUGGEST_TIPS = TIPS -- (tests)

local function seen() ns.db.suggested = type(ns.db.suggested) == "table" and ns.db.suggested or {}; return ns.db.suggested end
local function isOn(v) return v ~= nil and v ~= false and v ~= 0 and v ~= "off" end
local lastShown = -math.huge
local card

local function enable(key)
  -- (l'aide et celles dont elle dépend)
  local r, n = ns.ConfortRow(key), 0
  while r and n < 5 do
    if not isOn(ns:Confort(r.key)) then ns:SetConfort(r.key, true) end
    r, n = r.parent and ns.ConfortRow(r.parent), n + 1
  end
end
local function build()
  local f = ns.ConfortWindow("suggest", 330, 96, -200, function() card:Hide() end, { "TOP", 0, -200 })
  f.text = ns.ConfortText(f, "regular", 12); f.text:SetPoint("TOPLEFT", 12, -32); f.text:SetPoint("TOPRIGHT", -12, -32)
  f.text:SetJustifyH("LEFT"); f.text:SetWordWrap(true)
  f.yes = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); f.yes:SetSize(96, 22); f.yes:SetPoint("BOTTOMRIGHT", -10, 10)
  f.no = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); f.no:SetSize(96, 22); f.no:SetPoint("RIGHT", f.yes, "LEFT", -6, 0)
  f.more = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); f.more:SetSize(80, 22); f.more:SetPoint("BOTTOMLEFT", 10, 10)
  f.yes:SetText(ns.Tr("Activer")); f.no:SetText(ns.Tr("Non merci")); f.more:SetText(ns.Tr("Réglages"))
  if ns.Theme and ns.Theme.button then ns.Theme.button(f.yes, true); ns.Theme.button(f.no); ns.Theme.button(f.more) end
  return f
end
local function show(moment)
  local t = TIPS[moment]
  if not (t and ns.db and ns:ConfortOn("discoverTips")) then return false end
  if InCombatLockdown and InCombatLockdown() then return false end
  local now = GetTime and GetTime() or 0
  if now - lastShown < 600 or (card and card:IsShown()) then return false end
  local s = seen()
  if s[t.key] then return false end
  local r = ns.ConfortRow and ns.ConfortRow(t.key)
  if not (r and r.label) or (r.hide and r.hide()) or isOn(ns:Confort(t.key)) then return false end
  s[t.key], lastShown = true, now
  card = card or build()
  card:Paint()
  card.title:SetText(ns.Tr("À découvrir") .. " · " .. ns.Tr(r.label))
  card.text:SetText(ns.Tr(t.text))
  card.yes:SetScript("OnClick", function()
    enable(t.key); card:Hide()
    ns.Notice(ns.Tr("Aide allumée :") .. " " .. ns.Tr(r.label))
  end)
  card.no:SetScript("OnClick", function() card:Hide() end)
  card.more:SetScript("OnClick", function() card:Hide(); if ns.ShowSettings then ns:ShowSettings(t.key) end end)
  local h = card.text:GetStringHeight()
  card:SetHeight(32 + (ns.isNum(h) and h or 28) + 44)
  card:Show()
  -- (sans réponse, elle s'en va ; elle ne revient pas)
  C_Timer.After(30, function() if card and card:IsShown() and card.title:GetText():find(ns.Tr(r.label), 1, true) then card:Hide() end end)
  return true
end
ns._Suggest = show -- (tests)
ns._SuggestCard = function() return card end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_BATTLEFIELD_STATUS", "MERCHANT_SHOW", "LOOT_OPENED", "QUEST_ACCEPTED" }) do ev:RegisterEvent(e) end
ev:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_ENTERING_WORLD" then
    local ok, inside, kind = pcall(IsInInstance)
    if not (ok and inside) then return end
    local m = kind == "pvp" and "pvp" or (kind == "party" or kind == "raid") and "dungeon"
    if m and C_Timer then C_Timer.After(8, function() show(m) end) end
  elseif event == "UPDATE_BATTLEFIELD_STATUS" then
    for i = 1, (GetMaxBattlefieldID and GetMaxBattlefieldID() or 0) do
      local ok, st = pcall(GetBattlefieldStatus, i)
      if ok and st == "queued" then show("queue") return end
    end
  elseif event == "MERCHANT_SHOW" then show("merchant")
  elseif event == "LOOT_OPENED" then show("loot")
  elseif event == "QUEST_ACCEPTED" then show("quest")
  end
end)
