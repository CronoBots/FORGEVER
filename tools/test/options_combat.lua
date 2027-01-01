-- Options changées en plein combat (01/01/2027) : les boutons protégés (cible, repas, bijoux, barre d'infos…) n'y sont jamais
-- touchés, le jeu le refuserait. T : un test qui crée ces boutons pour de vrai ; à sa fin, chaque option est changée puis
-- remise pendant un combat. Le combat commence juste APRÈS PLAYER_REGEN_DISABLED, comme en jeu. Lancé par test_options_combat_*.
VIOL, PROT, TOUCH = {}, 0, 0
local real_dofile = dofile
local function fight() return InCombatLockdown and InCombatLockdown() == true end
local function arm()
  local cf = CreateFrame
  CreateFrame = function(t, n, p, tpl, ...) local f = cf(t, n, p, tpl, ...); if type(tpl) == "string" and tpl:find("Secure") and type(f) == "table" then PROT = PROT + 1; rawset(f, "_prot", true); local a = type(p) == "table" and p; while a and a ~= UIParent do rawset(a, "_prot", true); a = rawget(a, "_parent") end end return f end
  for _, m in ipairs({ "Show", "Hide", "SetAttribute", "SetPoint", "ClearAllPoints", "SetSize", "SetWidth", "SetHeight", "SetScale", "SetParent", "SetShown", "EnableMouse", "SetFrameStrata", "SetFrameLevel", "SetAllPoints", "StartMoving", "RegisterForClicks" }) do
    local real = MockFrame[m]
    if type(real) == "function" then MockFrame[m] = function(self, ...) if rawget(self, "_prot") then TOUCH = TOUCH + 1; if fight() then local i, lv = debug.getinfo(2, "Sl"), 2; VIOL[m .. " " .. i.short_src:gsub("^.*FORGEVER", "FORGEVER") .. ":" .. i.currentline] = true end end return real(self, ...) end end
  end
end
dofile = function(p) local r = table.pack(real_dofile(p)); if p:find("wowmock") then arm(); local la = LoadAddon; if la then LoadAddon = function(...) local r = la(...); if type(r) == "table" and r.CONFORT_ROWS then NSX = r end return r end end end return table.unpack(r, 1, r.n) end
local function toggle()
  ns = ns or NSX
  if not (ns and ns.CONFORT_ROWS and PROT > 0) then print("ÉCHEC  aucun bouton protégé créé"); return 1 end
  VIOL = {}; local F = false; InCombatLockdown = function() return F end
  local function drain() local n = 0; while TIMERS and #TIMERS > 0 and n < 60 do local t = table.remove(TIMERS, 1); n = n + 1; pcall(t.fn) end end
  for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do
    if r.key and not r.key:find(":") and not r.run and r.kind ~= "button" and not r.cvar and not r.key:find("^profile") and r.key ~= "lang" and r.key ~= "resetAll" then
      local was = pcall(ns.Confort, ns, r.key) and ns:Confort(r.key); local v
      if type(was) == "boolean" then v = not was elseif type(r.options) == "table" and r.options[1] then v = r.options[1][1] == was and r.options[2] and r.options[2][1] or r.options[1][1] end
      if v ~= nil then NB = (NB or 0) + 1; pcall(FireEvent, "PLAYER_REGEN_DISABLED"); F = true; pcall(ns.SetConfort, ns, r.key, v); drain(); pcall(ns.SetConfort, ns, r.key, was); drain(); F = false; pcall(FireEvent, "PLAYER_REGEN_ENABLED"); drain() end
    end end end
  -- témoin
  local n0 = 0; for _ in pairs(VIOL) do n0 = n0 + 1 end
  F = true
  local fails = 0
  for k in pairs(VIOL) do fails = fails + 1; print("ÉCHEC  bouton protégé touché en combat : " .. k) end
  -- (témoin : une vraie faute serait vue)
  VIOL = {}; CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate"):Hide()
  if not next(VIOL) then fails = fails + 1; print("ÉCHEC  le détecteur ne voit plus rien") end
  if NB < 400 then fails = fails + 1; print("ÉCHEC  trop peu d'options essayées") end
  print((fails == 0 and "OK     " or "ÉCHEC  ") .. NB .. " options changées en combat, " .. PROT .. " boutons protégés, " .. fails .. " défaut(s)")
  return fails
end
local ex = os.exit
local function out(code) if code and code ~= 0 and code ~= true then ex(1) end OUTED = true; local f = toggle(); ex(f == 0 and 0 or 1) end
os.exit = function(code) if OUTED then return ex(code) end return out(code) end
local ok, e = pcall(real_dofile, T); if not ok then print("ÉCHEC  " .. tostring(e)); ex(1) end
out(0)
