local ADDON, ns = ...

-- Cadre de recherche en cours (23/12/2026 : « remplacer l'œil de recherche par un cadre plus professionnel avec la
-- recherche en cours »). Tout ce que l'œil de la minicarte surveille, dans un seul cadre : file d'un champ de bataille,
-- recherche de donjon, groupe annoncé, candidatures ; le temps passé, l'attente estimée, la place prête et le temps qui
-- reste pour l'accepter. Remplace aussi l'ancien compteur de file du JcJ.
-- L'œil n'est pas supprimé : tant que le cadre est là, le bouton du jeu, rendu invisible, est posé sur « Gérer ». Ton
-- clic tombe donc sur le vrai bouton du jeu, et son menu (quitter la file, entrer) marche comme d'habitude. Cadre fermé,
-- Mode Édition ou champ de bataille en cours : l'œil est rendu à sa place.
-- Sources : Blizzard_QueueStatusFrame/Mainline/QueueStatusFrame.lua (branche forever). Lecture seule.

ns.ConfortDefine("donjons", "Recherche de groupe", {
  { key = "queueCard", label = "Cadre de recherche en cours", desc = "À la place de l'œil de la minicarte : ce que tu cherches, le temps passé et l'attente estimée. « Gérer » ouvre le menu du jeu.", def = false },
}, 40)

local PAD, ROW, TOP, LINE = 10, 42, 32, 17
local GREEN, GOLD, GREY = { 0.62, 0.86, 0.38 }, { 1, 0.82, 0 }, { 0.72, 0.72, 0.72 }
local win, tick, closed
local since = {} -- [recherche] = heure où elle a été vue (le jeu ne donne pas toujours le temps passé)

local function num(v) return ns.isNum(v) and v or nil end
local function str(v) return ns.isStr(v) and v ~= "" and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local r = { pcall(f, ...) }
  if r[1] then return unpack(r, 2, 20) end
end
local function now() return GetTime and GetTime() or 0 end
local function clock(s)
  s = math.max(0, math.floor(s))
  local h, m = math.floor(s / 3600), math.floor(s % 3600 / 60)
  return h > 0 and string.format("%d:%02d:%02d", h, m, s % 60) or string.format("%d:%02d", m, s % 60)
end
local function minutes(s) return math.max(1, math.floor(s / 60 + 0.5)) .. " min" end

---------------------------------------------------------------------------
-- Ce qui est en cours : { key, name, icon, waited, est, left, status, hot, bg }
---------------------------------------------------------------------------
local function battlegrounds(out)
  for i = 1, num(ask(rawget(_G, "GetMaxBattlefieldID"))) or 0 do
    local status, name, _, _, pause = ask(GetBattlefieldStatus, i)
    if str(name) and (status == "queued" or status == "confirm") then
      local info = ns.BGQueueInfo and ns.BGQueueInfo(name) or {}
      local e = { key = "bg" .. i .. name, name = name, bg = info, icon = info.icon or "Interface\\Icons\\INV_BannerPVP_02" }
      if status == "confirm" then
        e.hot, e.left, e.status = true, num(ask(rawget(_G, "GetBattlefieldPortExpiration"), i)), ns.Tr("Ta place est prête")
      else
        local w, est = num(ask(GetBattlefieldTimeWaited, i)), num(ask(GetBattlefieldEstimatedWaitTime, i))
        e.waited = w and w / 1000 or nil
        e.est = est and est > 0 and est / 1000 or info.wait
        if pause == true then e.status = ns.Tr("En pause") end
      end
      out[#out + 1] = e
    end
  end
end
local LFG_STATUS = { proposal = "Groupe trouvé", rolecheck = "Vérification des rôles", suspended = "En pause", listed = "Groupe annoncé" }
local function dungeons(out)
  local mode = rawget(_G, "GetLFGMode")
  if not mode then return end
  for i = 1, num(rawget(_G, "NUM_LE_LFG_CATEGORYS")) or 0 do
    local m, sub = ask(mode, i)
    if (m == "queued" or LFG_STATUS[m or ""]) and sub ~= "noteleport" then
      local q = { ask(rawget(_G, "GetLFGQueueStats"), i) }
      local names = rawget(_G, "LFG_CATEGORY_NAMES")
      local e = { key = "lfg" .. i, name = str(q[11]) or (type(names) == "table" and str(names[i])) or ns.Tr("Recherche de groupe"),
        icon = "Interface\\Icons\\INV_Misc_GroupLooking" }
      if m == "queued" then
        if num(q[17]) and q[17] > 0 then e.waited = now() - q[17] end
        e.est = num(q[16]) and q[16] > 0 and q[16] or nil
      else e.status, e.hot = ns.Tr(LFG_STATUS[m]), m == "proposal" end
      out[#out + 1] = e
    end
  end
end
-- Nom de l'activité (le titre écrit par les joueurs peut être caché aux addons : jamais lu)
local function activity(ids)
  local L = C_LFGList
  local name = type(ids) == "table" and num(ids[1]) and str(ask(L.GetActivityFullName, ids[1]))
  if name and #ids > 1 then name = name .. " +" .. (#ids - 1) end
  return name
end
local function groups(out)
  local L = C_LFGList
  if type(L) ~= "table" then return end
  if ask(L.HasActiveEntryInfo) == true then
    local info = ask(L.GetActiveEntryInfo)
    local _, n = ask(L.GetNumApplicants)
    out[#out + 1] = { key = "entry", name = activity(type(info) == "table" and info.activityIDs) or ns.Tr("Ton groupe"),
      icon = "Interface\\Icons\\INV_Misc_GroupNeedMore", hot = num(n) and n > 0,
      status = ns.Tr("Groupe annoncé") .. (num(n) and n > 0 and (" · " .. ns.N(n, ns.Tr("candidat"), ns.Tr("candidats"))) or "") }
  end
  local apps = ask(L.GetApplications)
  for _, id in ipairs(type(apps) == "table" and apps or {}) do
    local _, st = ask(L.GetApplicationInfo, id)
    if st == "applied" or st == "invited" then
      local info = ask(L.GetSearchResultInfo, id)
      out[#out + 1] = { key = "app" .. tostring(id), name = activity(type(info) == "table" and info.activityIDs) or ns.Tr("Groupe"),
        icon = "Interface\\Icons\\INV_Letter_15", hot = st == "invited", status = ns.Tr(st == "invited" and "Invitation reçue" or "Candidature envoyée") }
    end
  end
end
local function searches()
  local out, seen = {}, {}
  local _, kind = ask(IsInInstance)
  if kind == "pvp" or kind == "arena" then return out end -- (en partie, l'œil ouvre le tableau des scores)
  battlegrounds(out); dungeons(out); groups(out)
  for _, e in ipairs(out) do
    seen[e.key] = true
    since[e.key] = since[e.key] or now()
    if not e.hot or not e.left then e.waited = e.waited or now() - since[e.key] end
  end
  for k in pairs(since) do if not seen[k] then since[k] = nil end end
  -- (ce qui attend une réponse de toi d'abord)
  local list = {}
  for _, hot in ipairs({ true, false }) do for _, e in ipairs(out) do if (e.hot or false) == hot then list[#list + 1] = e end end end
  return list
end

---------------------------------------------------------------------------
-- L'œil du jeu, invisible, sur « Gérer »
---------------------------------------------------------------------------
local dock = { on = false }
local function eyeButton() local b = rawget(_G, "QueueStatusButton"); return type(b) == "table" and b.SetAllPoints and b or nil end
local function place(b)
  dock.busy = true
  b:ClearAllPoints(); b:SetAllPoints(win.manage)
  dock.busy = false
end
local function home(b)
  dock.points = {}
  for i = 1, (b.GetNumPoints and num(b:GetNumPoints())) or 1 do dock.points[i] = { b:GetPoint(i) } end
end
local function release()
  local b = eyeButton()
  if not (dock.on and b) then return end
  dock.on = false
  b:ClearAllPoints()
  for _, p in ipairs(dock.points or {}) do if p[1] then b:SetPoint(unpack(p, 1, 5)) end end
  b:SetAlpha(1); b:SetFrameStrata(dock.strata or "MEDIUM"); b:SetFrameLevel(dock.level or 1)
  local tip = rawget(_G, "QueueStatusFrame"); if type(tip) == "table" and tip.SetAlpha then tip:SetAlpha(1) end
  if ns._PlaceEye then ns._PlaceEye() end -- (minicarte carrée : au coin)
end
local function attach()
  local b = eyeButton()
  local edit = rawget(_G, "EditModeManagerFrame")
  if not b or not b:IsVisible() or (type(edit) == "table" and edit.IsShown and edit:IsShown() == true) then release(); win.manage:Hide(); return end
  win.manage:Show()
  if dock.on then return end
  home(b)
  dock.on, dock.strata, dock.level = true, b:GetFrameStrata(), b:GetFrameLevel()
  place(b)
  b:SetAlpha(0); b:SetFrameStrata(win:GetFrameStrata() or "MEDIUM"); b:SetFrameLevel((num(win:GetFrameLevel()) or 1) + 10)
  -- (la bulle du jeu répétait le cadre, juste par-dessus)
  local tip = rawget(_G, "QueueStatusFrame"); if type(tip) == "table" and tip.SetAlpha then tip:SetAlpha(0) end
  if not dock.hooked and hooksecurefunc then
    dock.hooked = true
    -- (le jeu replace l'œil quand la minicarte change de taille : sa nouvelle place est retenue pour plus tard)
    if type(b.UpdateDefaultAnchor) == "function" then
      hooksecurefunc(b, "UpdateDefaultAnchor", function() if dock.on and not dock.busy then home(b); place(b) end end)
    end
    b:HookScript("OnEnter", function() if dock.on then win.manage.over(true) end end)
    b:HookScript("OnLeave", function() if win then win.manage.over(false) end end)
  end
end

---------------------------------------------------------------------------
-- Le cadre
---------------------------------------------------------------------------
local function draw() end
local function build()
  local pos = ns.db.confortPos
  if pos and pos.jcj and not pos.recherche then pos.recherche = pos.jcj end -- (là où tu avais mis le compteur de file)
  local w = ns.ConfortWindow("recherche", 320, 90, 0, function() closed = true; release(); win:Hide() end, { "TOP", 0, -150 })
  w.rows, w.lines = {}, {}
  local m = CreateFrame("Frame", nil, w); m:SetSize(64, 18); m:SetPoint("TOPRIGHT", -32, -7)
  local bg = m:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints()
  local t = ns.ConfortText(m, "medium", 12); t:SetPoint("CENTER"); t:SetText(ns.Tr("Gérer"))
  m.text = t
  m.over = function(on) bg:SetColorTexture(1, 1, 1, on and 0.2 or 0.09); if on then t:SetTextColor(1, 1, 1) else t:SetTextColor(1, 0.82, 0) end end
  m.over(false)
  w.manage = m
  return w
end
local function row(i)
  local r = win.rows[i]
  if r then return r end
  local y = -TOP - (i - 1) * ROW
  r = CreateFrame("Frame", nil, win); r:SetHeight(ROW); r:SetPoint("TOPLEFT", PAD, y); r:SetPoint("TOPRIGHT", -PAD, y)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(32, 32); r.icon:SetPoint("TOPLEFT", 0, -1); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.name = ns.ConfortText(r, "bold", 14); r.name:SetPoint("TOPLEFT", 42, -1)
  r.time = ns.ConfortText(r, "bold", 15); r.time:SetPoint("TOPRIGHT", 0, -1); r.time:SetJustifyH("RIGHT")
  r.status = ns.ConfortText(r, "regular", 12); r.status:SetPoint("TOPLEFT", 42, -18)
  r.track = r:CreateTexture(nil, "ARTWORK"); r.track:SetColorTexture(0, 0, 0, 0.5); r.track:SetHeight(2)
  r.track:SetPoint("BOTTOMLEFT", 42, 5); r.track:SetPoint("BOTTOMRIGHT", 0, 5)
  r.fill = r:CreateTexture(nil, "ARTWORK", nil, 1); r.fill:SetHeight(2); r.fill:SetPoint("LEFT", r.track, "LEFT")
  win.rows[i] = r
  return r
end
local function line(i, y)
  local l = win.lines[i]
  if not l then
    l = ns.ConfortText(win, "regular", 12); l:SetJustifyH("LEFT"); l:SetTextColor(GREY[1], GREY[2], GREY[3])
    l.v = ns.ConfortText(win, "medium", 12); l.v:SetJustifyH("RIGHT")
    win.lines[i] = l
  end
  l:ClearAllPoints(); l:SetPoint("TOPLEFT", PAD, y); l.v:ClearAllPoints(); l.v:SetPoint("TOPRIGHT", -PAD, y)
  return l
end
local function wide(t) local v = t:GetStringWidth(); return num(v) or 0 end
local function stop()
  if tick then tick:Cancel(); tick = nil end
  release()
  if win then win:Hide() end
end
draw = function()
  local list = ns:ConfortOn("queueCard") and searches() or {}
  if #list == 0 then closed = false; stop() return end
  if closed then return end
  win = win or build()
  win:Paint()
  win.title:SetText(#list > 1 and string.format(ns.Tr("%d recherches en cours"), #list) or ns.Tr("Recherche en cours"))
  win.right:SetText("")
  local need = math.max(300, wide(win.title) + 130)
  for i, e in ipairs(list) do
    local r = row(i)
    r.icon:SetTexture(e.icon)
    if ns.SetShownText then ns.SetShownText(r.name, e.name) else r.name:SetText(e.name) end
    r.time:SetText(e.left and clock(e.left) or e.waited and clock(e.waited) or "")
    local over = e.est and e.waited and e.waited > e.est
    r.status:SetText(e.status or (e.est and string.format(ns.Tr(over and "Plus long que prévu (%s)" or "Attente estimée : %s"), minutes(e.est))) or ns.Tr("Attente estimée inconnue"))
    local c = e.hot and GOLD or GREY
    r.status:SetTextColor(c[1], c[2], c[3])
    if e.hot then r.time:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) else r.time:SetTextColor(1, 1, 1) end
    r.part = e.hot and 1 or (not e.status and e.est and e.waited and math.min(1, e.waited / e.est)) or false
    local f = e.hot and GOLD or GREEN
    r.fill:SetColorTexture(f[1], f[2], f[3], 0.9)
    r:Show()
    need = math.max(need, 42 + wide(r.name) + wide(r.time) + 20 + PAD * 2, 42 + wide(r.status) + PAD * 2)
  end
  for i = #list + 1, #win.rows do win.rows[i]:Hide() end
  -- Un seul champ de bataille : tes chiffres dessus
  local n, bg, y = 0, #list == 1 and list[1].bg or nil, -TOP - #list * ROW
  for _, x in ipairs(bg and { { bg.record, bg.length }, { bg.gains and ns.Tr("Par partie"), bg.gains } } or {}) do
    if x[1] then
      n = n + 1
      local l = line(n, y - (n - 1) * LINE)
      l:SetText(x[1]); l.v:SetText(x[2] or ""); l:Show(); l.v:Show()
      need = math.max(need, wide(l) + wide(l.v) + 24 + PAD * 2)
    end
  end
  for i = n + 1, #win.lines do win.lines[i]:Hide(); win.lines[i].v:Hide() end
  local W = math.min(520, math.ceil(need))
  win:SetSize(W, TOP + #list * ROW + n * LINE + (n > 0 and 8 or 4))
  for i = 1, #list do
    local r = win.rows[i]
    r.track:SetShown(r.part and true or false); r.fill:SetShown(r.part and true or false)
    if r.part then r.fill:SetWidth(math.max(1, (W - PAD * 2 - 42) * r.part)) end
  end
  if ns.BGPaint then ns.BGPaint(win, bg and bg.map or nil) end
  win:Show()
  attach()
  if not tick then tick = C_Timer.NewTicker(1, function() draw() end) end
end
ns._QueueCard = function() draw(); return win, dock end -- (tests)

local function soon() draw(); if C_Timer then C_Timer.After(0.3, draw) end end -- (l'œil du jeu peut s'afficher juste après nous)
ns.ConfortEvent({ "queueCard" }, { "PLAYER_ENTERING_WORLD", "UPDATE_BATTLEFIELD_STATUS", "LFG_UPDATE", "LFG_QUEUE_STATUS_UPDATE", "LFG_PROPOSAL_SHOW",
  "LFG_PROPOSAL_FAILED", "LFG_ROLE_CHECK_UPDATE", "LFG_LIST_ACTIVE_ENTRY_UPDATE", "LFG_LIST_APPLICANT_UPDATED", "LFG_LIST_APPLICATION_STATUS_UPDATED" }, soon)
ns.ConfortWhen("queueCard", function() draw() end)
