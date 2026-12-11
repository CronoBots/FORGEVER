local _, ns = ...

-- Le sort d'un buff qui manque brille dans tes barres d'action. La liste vient du rappel de buffs (ConfortBuffs.lua), avec
-- les mêmes choix. La lueur est un cadre à part, posé par-dessus le bouton du jeu : rien n'est changé sur le bouton.

local BARS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarLeftButton", "MultiBarRightButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }
local num = function(v) return ns.isNum(v) and v or nil end
local glows, used, wanted = {}, 0, {}

-- Sort posé dans une case, ou lancé par la macro de la case
local function nameOf(slot)
  if not (num(slot) and GetActionInfo) then return nil end
  local ok, kind, id, sub = pcall(GetActionInfo, slot)
  if not (ok and num(id)) then return nil end
  if kind == "spell" or (kind == "macro" and sub == "spell") then return ns.SpellNameOf(id) end
end
local function glow(i)
  local g = glows[i]
  if g then return g end
  g = CreateFrame("Frame", nil, UIParent)
  g:SetFrameStrata("HIGH"); g:EnableMouse(false)
  g.t = g:CreateTexture(nil, "OVERLAY"); g.t:SetAllPoints()
  g.t:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); g.t:SetBlendMode("ADD"); g.t:SetVertexColor(1, 0.82, 0.2)
  g.pulse = g.t:CreateAnimationGroup(); g.pulse:SetLooping("BOUNCE")
  local a = g.pulse:CreateAnimation("Alpha"); a:SetFromAlpha(0.25); a:SetToAlpha(1); a:SetDuration(0.8); a:SetSmoothing("IN_OUT")
  -- La barre s'efface ou se cache : sa lueur la suit
  g.b = false
  g:SetScript("OnUpdate", function(self) local b = self.b; self:SetAlpha(b and b:IsVisible() and num(b:GetEffectiveAlpha()) or 0) end)
  glows[i] = g
  return g
end
local function draw()
  used = 0
  if next(wanted) then
    local once = {}
    for _, bar in ipairs(BARS) do
      for i = 1, 12 do
        local b = rawget(_G, bar .. i)
        local name = type(b) == "table" and b.IsVisible and b:IsVisible() and nameOf(b.action)
        if name and wanted[name] and not once[name] then -- (le même sort sur deux barres : une seule lueur)
          once[name] = true; used = used + 1
          local g = glow(used)
          g.b = b
          local w = num(b:GetWidth()) or 36
          g:SetScale((num(b:GetEffectiveScale()) or 1) / (num(UIParent:GetEffectiveScale()) or 1))
          g:SetSize(w * 1.72, w * 1.72); g:ClearAllPoints(); g:SetPoint("CENTER", b, "CENTER", 0, 0)
          g:Show(); g.pulse:Play()
        end
      end
    end
  end
  for i = used + 1, #glows do glows[i].pulse:Stop(); glows[i]:Hide() end
end
-- names : { [nom du sort] = vrai }, donné à chaque regard du rappel de buffs
function ns.BuffGlow(names)
  wanted = names
  draw()
end
local soon = false
local function later()
  if soon or not next(wanted) then return end
  soon = true
  C_Timer.After(0.1, function() soon = false; draw() end)
end
ns.ConfortEvent("buffBar", { "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID" }, later)
ns.ConfortWhen("buffBar", function(on) if not on then wanted = {}; draw() end end)
ns._Glows = function() return glows, used end -- (tests)
