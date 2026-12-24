local _, ns = ...

-- Confort, « au comptoir » : deux petits gestes devant un PNJ, toujours à ton clic.
--   * marchand : racheter un objet vendu par erreur. La carte ne vient que si l'objet t'améliorait, si une quête ou un de tes
--     ensembles en a besoin, s'il était marqué « à garder », ou s'il vaut bien plus à l'hôtel des ventes ;
--   * maître de classe ou de métier : tout apprendre d'un coup, après avoir vu le prix.
-- Liste de rachat : celle du jeu (MerchantFrame.lua de Blizzard) ; sorts : Blizzard_TrainerUI.lua.
-- Les deux options sont rangées avec les autres : « Marchands » (ConfortBase.lua), « Sorts et métiers » (ConfortFamilier.lua).

local function num(v) return ns.isNum(v) and v or nil end
local function str(v) return ns.isStr(v) and v ~= "" and v or nil end

---------------------------------------------------------------------------
-- Racheter
---------------------------------------------------------------------------
local ROW, W, MAX = 38, 330, 3
local open, known, wrong, card = false, {}, {}, nil
local paint

-- Ventes encore rachetables : { key, i, link, name, icon, price, n, bound }, la plus récente en dernier
local function sold()
  local out = {}
  for i = 1, GetNumBuybackItems and num(GetNumBuybackItems()) or 0 do
    local name, icon, price, n, _, _, bound = GetBuybackItemInfo(i)
    local link = str(GetBuybackItemLink(i))
    if link and num(price) then out[#out + 1] = { key = link .. ":" .. (num(n) or 1) .. ":" .. price .. (bound == true and "L" or ""), i = i, link = link, name = str(name), icon = icon, price = price, n = num(n) or 1, bound = bound == true } end
  end
  return out
end
-- Pourquoi cette vente ressemble à une erreur ; rien : elle est normale
local function regret(s)
  local id = tonumber(s.link:match("item:(%d+)"))
  if not id or ns.ConfortIsJunk(id) then return nil end
  local kept = ns.KeptItem(id)
  if kept == "garder" then return "Tu l'avais marqué « à garder »" elseif kept == "quest" then return "Une de tes quêtes en a besoin" elseif kept then return "Il fait partie d'un de tes ensembles" end
  -- Composant de tes sorts, quête à prendre, caisse que tu portes (les matériaux de métier se vendent souvent exprès :
  -- pas d'alerte pour eux)
  if ns.ClassItem and ns.ClassItem(id) then return "C'est un composant de tes sorts" end
  local q = ns.ItemQuests and ns.ItemQuests(id)[1]
  if q and q.state ~= "later" and ns._QuestLib and ns.isStr(ns._QuestLib.questName(q.id)) then return string.format(ns.Tr("Pour la quête « %s »"), ns._QuestLib.questName(q.id)) end
  local crate = ns.CratesWanting and ns.CratesWanting(id)
  if crate then return string.format(ns.Tr("Remplit ta caisse : %s"), ns.CrateName(crate.crate)) end
  -- Au choix (24/12/2026) : un matériau qui fait encore monter un de tes métiers, un outil de ton métier
  if ns:ConfortOn("buyBackSkill") then
    for _, t in ipairs(ns.ToolProfessions and ns.ToolProfessions(id) or {}) do
      if t.you then return string.format(ns.Tr("Outil de ton métier : %s"), ns.RecipeLineLabel(t.line)) end
    end
    for _, p in ipairs(ns.ItemProfessions and ns.ItemProfessions(id) or {}) do
      local u = p.you and ns.ItemSkillUse(id, p.line)
      if u and (u.up > 0 or u.learn > 0) then return string.format(ns.FrEn("Fait encore monter ton métier : %s", "Still raises your profession: %s"), ns.RecipeLineLabel(p.line)) end
    end
  end
  local i = ns.ItemInfo and ns.ItemInfo(s.link)
  if i and i.loc and (ns.LOC_SLOTS[i.loc] or ns.MH_LOCS[i.loc] or ns.OH_LOCS[i.loc] or ns.TWOH_LOCS[i.loc]) and not (i.db and not ns:CanWear(i.db)) then
    local ok, gain = pcall(ns.UpgradeGain, ns, s.link)
    if ok and num(gain) and gain > 0.05 then return string.format(ns.FrEn("Il t'améliorait : +%.1f pour ta spé", "It was an upgrade: +%.1f for your spec"), gain) end
  end
  if not s.bound then
    local ok, v = pcall(ns.AHValue, ns, id, s.link)
    v = ok and num(v) and v * s.n or 0
    if v >= 5000 and v >= s.price * 4 then return ns.FrEn("Vaut environ ", "Worth about ") .. ns.MoneyShort(v) .. ns.FrEn(" à l'HV", " at the AH") end
  end
end
local function count(list) local c = {}; for _, s in ipairs(list) do c[s.key] = (c[s.key] or 0) + 1 end return c end
local function look()
  if not open then return end
  local list = sold()
  local have = count(list)
  for i = #list, 1, -1 do -- (la dernière vente est en fin de liste)
    local s = list[i]
    if have[s.key] > (known[s.key] or 0) then
      known[s.key] = (known[s.key] or 0) + 1
      local why = regret(s)
      if why then s.why = why; table.insert(wrong, 1, s) end
    end
  end
  known = count(list)
  -- Racheté, ou sorti de la liste du jeu : la ligne s'en va
  local left = {}
  for _, s in ipairs(wrong) do if (have[s.key] or 0) > 0 then have[s.key] = have[s.key] - 1; left[#left + 1] = s end end
  wrong = left
  paint()
end
local function buyBack(s)
  if not (s and BuybackItem) then return end
  for _, x in ipairs(sold()) do if x.key == s.key then BuybackItem(x.i) return end end
end
local function build()
  local f = ns.ConfortWindow("rachat", W, 80, 0, function() wrong = {}; paint() end)
  f.title:SetText("Vendu par erreur ?"); f.rows = {}
  for i = 1, MAX do
    local r = CreateFrame("Frame", nil, f)
    r:SetSize(W - 16, ROW); r:SetPoint("TOPLEFT", 8, -30 - (i - 1) * ROW); r:EnableMouse(true); r.s = false
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(30, 30); r.icon:SetPoint("LEFT", 3, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.btn = ns.TrFS(CreateFrame("Button", nil, r, "UIPanelButtonTemplate")); r.btn:SetSize(86, 24); r.btn:SetPoint("RIGHT", -2, 0); r.btn:SetText("Racheter")
    r.btn:SetScript("OnClick", function() buyBack(r.s) end)
    r.name = ns.ConfortText(r, "medium", 13); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 0); r.name:SetPoint("RIGHT", r.btn, "LEFT", -8, 0); r.name:SetJustifyH("LEFT")
    r.why = ns.ConfortText(r, "regular", 12); r.why:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 0); r.why:SetPoint("RIGHT", r.btn, "LEFT", -8, 0); r.why:SetJustifyH("LEFT")
    r:SetScript("OnEnter", function(self)
      if not self.s then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT", 6, 0)
      if not pcall(GameTooltip.SetHyperlink, GameTooltip, self.s.link) then GameTooltip:SetText(self.s.link) end
      ns.TrAdd(GameTooltip, self.s.why, 1, 0.82, 0, true)
      GameTooltip:AddLine(ns.Tr("Prix du rachat :") .. " " .. ns.MoneyText(self.s.price), 1, 1, 1)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.rows[i] = r
  end
  return f
end
function paint()
  if #wrong == 0 then if card then card:Hide() end return end
  card = card or build()
  for i, r in ipairs(card.rows) do
    local s = wrong[i]
    r.s = s or false; r:SetShown(s ~= nil)
    if s then
      r.icon:SetTexture(s.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      r.name:SetText((s.n > 1 and s.n .. " × " or "") .. (s.link:gsub("[%[%]]", ""))); ns.SetShownText(r.why, s.why)
    end
  end
  card:SetHeight(36 + math.min(#wrong, MAX) * ROW)
  if not card:IsShown() then
    card:Paint()
    if not (ns.db.confortPos and ns.db.confortPos.rachat) and MerchantFrame and MerchantFrame:IsShown() then
      card:ClearAllPoints(); card:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 10, -30) -- (à côté du marchand, jusqu'à ce que tu la déplaces)
    end
    card:Show()
  end
end
ns.ConfortEvent("buyBack", { "MERCHANT_SHOW", "MERCHANT_UPDATE", "MERCHANT_CLOSED" }, function(event)
  if event == "MERCHANT_CLOSED" then open, wrong = false, {}; paint() return end
  if event == "MERCHANT_SHOW" then open, wrong, known = true, {}, count(sold()) return end
  look()
end)
ns.ConfortWhen({ "buyBack" }, function(on) if not on then wrong = {}; paint() end end)
ns._BuyBack = function() return card, wrong end -- (tests)

---------------------------------------------------------------------------
-- Tout apprendre
---------------------------------------------------------------------------
local trainer, button, run = false, nil, nil
-- Sort que tu as ignoré sur la page « Sorts à apprendre » (clic droit) : le bouton le laisse de côté
local function ignored(i)
  if not (ns.TrainerIgnored and C_TooltipInfo and C_TooltipInfo.GetTrainerService) then return false end
  local ok, tip = pcall(C_TooltipInfo.GetTrainerService, i)
  local id = ok and type(tip) == "table" and tonumber(tip.id)
  return id and ns.TrainerIgnored(id) or false
end
-- Ce que le maître t'apprend maintenant : { i, key, name, cost }, prix total. Un nouveau métier reste à choisir à la main.
local function services()
  local out, total = {}, 0
  if not (GetNumTrainerServices and GetTrainerServiceInfo and GetTrainerServiceCost and BuyTrainerService) then return out, 0 end
  local C = C_Trainer
  local ok, kind = pcall(C and C.GetTrainerType or function() end)
  if ok and kind and Enum and Enum.TrainerType and kind == Enum.TrainerType.Pet then return out, 0 end -- (points de dressage : à choisir)
  for i = 1, num(GetNumTrainerServices()) or 0 do
    local name, state, _, _, sub = GetTrainerServiceInfo(i)
    if str(name) and state == "available" and not ignored(i) then
      local cost, prof = GetTrainerServiceCost(i)
      if not prof then
        cost = num(cost) or 0
        out[#out + 1] = { i = i, key = name .. "|" .. (str(sub) or ""), name = str(sub) and name .. " (" .. sub .. ")" or name, cost = cost }
        total = total + cost
      end
    end
  end
  return out, total
end
ns._TrainList = services -- (tests)
local function finish()
  local r = run
  run = nil
  if r and r.n > 0 then ns.Notice(ns.FrEn(r.n .. (r.n > 1 and " techniques apprises" or " technique apprise") .. " pour " .. ns.MoneyText(r.spent), r.n .. (r.n > 1 and " skills" or " skill") .. " learned for " .. ns.MoneyText(r.spent))) end
end
-- Un passage apprend tout ce qui est proposé ; un rang appris en débloque parfois un autre : on regarde à nouveau
local function pass()
  if not run then return end
  if not trainer then return finish() end
  run.turn = run.turn + 1
  local cash, bought, waiting = num(GetMoney and GetMoney()) or 0, false, false
  for _, s in ipairs((services())) do
    if run.asked[s.key] then waiting = true
    elseif s.cost <= cash then
      run.asked[s.key], bought = true, true
      run.n, run.spent, cash = run.n + 1, run.spent + s.cost, cash - s.cost
      BuyTrainerService(s.i)
    end
  end
  if (bought or waiting) and run.turn < 12 then C_Timer.After(0.6, pass) else finish() end
end
function ns:TrainAll()
  if run or not trainer then return end
  run = { n = 0, spent = 0, turn = 0, asked = {} }
  pass()
end
local function refresh()
  local f = ClassTrainerFrame
  if not (trainer and f and f.TrainButton) then return end
  local list, total = {}, 0
  if ns:ConfortOn("trainAll") then list, total = services() end
  if #list < 2 then if button then button:Hide() end return end
  if not button then
    button = ns.TrFS(CreateFrame("Button", "FORGEVERTrainAll", f, "UIPanelButtonTemplate"))
    button:SetSize(104, 22); button:SetPoint("RIGHT", f.TrainButton, "LEFT", -2, 0); button:SetText("Tout apprendre")
    button:SetScript("OnClick", function()
      local l, cost = services()
      if #l == 0 then return end
      local cash = num(GetMoney and GetMoney()) or 0
      ns.Ask({ onAccept = function() if trainer then ns:TrainAll() end end, text = ns.FrEn("Apprendre " .. ns.N(#l, "technique", "techniques") .. " pour " .. ns.MoneyText(cost) .. " ?", "Learn " .. #l .. (#l > 1 and " skills" or " skill") .. " for " .. ns.MoneyText(cost) .. "?")
        .. (cost > cash and "\n\n" .. ns.Tr("Ton or ne suffit pas : les premières de la liste seulement.") or "") })
    end)
    button:SetScript("OnEnter", function(self)
      local l, cost = services()
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(ns.Tr("Tout apprendre") .. " · " .. ns.MoneyText(cost), 1, 0.82, 0)
      for k, s in ipairs(l) do
        if k > 15 then GameTooltip:AddLine("+ " .. (#l - 15), 0.7, 0.72, 0.78) break end
        GameTooltip:AddDoubleLine(s.name, ns.MoneyText(s.cost), 1, 1, 1, 1, 1, 1)
      end
      GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  button:Show()
end
ns._TrainButton = function() return button end -- (tests)
ns.ConfortEvent("trainAll", { "TRAINER_SHOW", "TRAINER_UPDATE", "TRAINER_CLOSED" }, function(event)
  if event == "TRAINER_CLOSED" then
    trainer = false
    if ns.AskClose then ns.AskClose() end
    return
  end
  trainer = true
  C_Timer.After(0.1, refresh) -- (la fenêtre du jeu se charge à la première ouverture)
end)
ns.ConfortWhen({ "trainAll" }, function(on) if not on and button then button:Hide() end end)
