local ADDON, ns = ...

-- Rapports d'erreurs : une erreur de l'addon (ou une action bloquée par le jeu à cause de lui) rencontrée par un
-- membre part, une fois par version, en un court message technique sur le canal caché de la guilde. Chaque addon
-- de la guilde garde les derniers rapports reçus (WFO_DB.errReports) : le développeur les lit dans sa sauvegarde.
-- Rien n'est visible en jeu. Envoyés : texte de l'erreur, fichier et ligne, version ; pour une action bloquée, aussi le nom
-- des autres addons qui ont touché aux mêmes valeurs du jeu. Seulement si le développeur est dans la guilde.
-- Réglage « Envoyer les erreurs au développeur » (shareErrors), coupé au départ.

local MAX_PER_SESSION, MAX_KEPT = 8, 80
local sentSession, sentCount = {}, 0

local function clean(s, n) return (tostring(s or ""):gsub("[|%^~%c]", " "):gsub("%s+", " "):sub(1, n)) end
local version = ns.WFOVersion -- (Core.lua)

-- kind : « E » erreur Lua, « B » action bloquée ; key : identifiant de l'erreur (le même texte n'est envoyé qu'une fois par version)
function ns:ReportError(kind, key, msg, where)
  if not (self.db and self.opts and self.opts.shareErrors ~= false) then return end
  if not (ns._guildSend and IsInGuild and IsInGuild()) then return end
  -- Développeur absent de cette guilde : personne ne lirait ce rapport (l'erreur reste notée chez toi). Liste de la guilde
  -- pas encore reçue : on ne sait pas, il part
  local okN, members = pcall(GetNumGuildMembers or function() end)
  if okN and (tonumber(members) or 0) > 0 and ns.CreatorInGuild and not ns.CreatorInGuild() then return end
  local v = version()
  self.db.errSent = self.db.errSent or {}
  local sk = clean(key, 200)
  if sentSession[sk] or self.db.errSent[sk] == v or sentCount >= MAX_PER_SESSION then return end
  sentSession[sk], sentCount = true, sentCount + 1
  self.db.errSent[sk] = v
  ns._guildSend("X", table.concat({ kind == "B" and "B" or "E", clean(v, 12), clean(msg, 180), clean(where, kind == "B" and 400 or 100) }, "^"))
end

-- À la connexion : erreurs notées récemment avec cette version, avant que la guilde soit prête, et pas encore envoyées
-- (celles d'une version précédente, peut-être déjà corrigées, ne repartent pas)
function ns:ReportPendingErrors()
  if not self.db then return end
  local cut, v = (time and time() or 0) - 7 * 86400, version()
  for msg, e in pairs(self.db.errLog or {}) do
    if type(e) == "table" and (e.t or 0) > cut and e.v == v then
      local where = ns.OurFileLine and ns.OurFileLine(e.stack) or ""
      self:ReportError("E", msg, msg, where)
    end
  end
  for k, b in pairs(self.db.blockedOurs or {}) do
    if type(b) == "table" and b.v == v then self:ReportError("B", k, "Action bloquée : " .. k, b.taint and ("touché : " .. b.taint) or "") end
  end
end

-- Réception (appelée par Guild.lua) : gardée, sans jamais rien afficher
function ns:GuildErrorMessage(sender, payload)
  if not self.db then return end
  if payload:sub(1, 2) == "I^" then ns:IdeaMessage(sender, payload) return end -- (idée d'un membre : Idees.lua)
  local kind, v, msg, where = strsplit("^", payload)
  if (kind ~= "E" and kind ~= "B") or not msg or msg == "" then return end
  v, msg, where = clean(v, 12), clean(msg, 180), clean(where, kind == "B" and 400 or 100)
  local list = self.db.errReports or {}
  self.db.errReports = list
  local key = clean(sender, 60) .. " · " .. msg
  local r = list[key]
  if r then r.n, r.t, r.v = (r.n or 1) + 1, time(), v
  else
    list[key] = { who = clean(sender, 60), kind = kind, v = v, msg = msg, where = where, n = 1, t = time() }
    -- Au plus MAX_KEPT rapports : les plus anciens partent
    local all = {}
    for k2, x in pairs(list) do all[#all + 1] = { k = k2, t = x.t or 0 } end
    if #all > MAX_KEPT then
      table.sort(all, function(a, b) return a.t < b.t end)
      for i = 1, #all - MAX_KEPT do list[all[i].k] = nil end
    end
  end
end

-- Action bloquée : quelles valeurs du jeu ont été touchées par un addon juste avant ? Le jeu bloque son propre code (clic droit
-- dans les sacs, par exemple) quand il vient de lire une valeur écrite par un addon ; issecurevariable le dit, valeur par
-- valeur. On regarde ce que lisent les clics sur les objets des sacs (marchand, banque, fenêtres ouvertes, fonctions
-- appelées) : le rapport dit alors « MerchantFrame.selectedTab » au lieu de rien. Ce qu'un autre addon a touché est
-- noté avec son nom entre crochets. Lecture seule : rien n'est modifié.
-- Gestionnaire de fenêtres du jeu (UIPanelWindows) et carte du monde aussi : marchand, banque et courrier ouverts au nom
-- de FORGEVER (rapport d'Aswald Balthazar, 3.10.2) font penser à lui ; la carte, l'addon la ferme (HideUIPanel).
local WATCH = { "MerchantFrame", "BankFrame", "StackSplitFrame", "ContainerFrameCombinedBags", "AuctionHouseFrame", "TradeFrame",
  "MailFrame", "GuildBankFrame", "StaticPopupDialogs", "StaticPopup1", "UIPanelWindows", "WorldMapFrame" }
local FUNCS = { "MerchantFrame_ResetRefundItem", "ContainerFrame_GetExtendedPriceString", "BankUtil_IsAccountBankDepositRefundable",
  "ContainerFrameItemButton_OnClick", "ContainerFrameItemButton_OnModifiedClick", "HandleModifiedItemClick", "StaticPopup_Show",
  "UseContainerItem", "C_Container", "ShowUIPanel", "HideUIPanel", "UpdateUIPanelPositions", "UpdateContainerFrameAnchors",
  "SpellIsTargeting", "CursorHasItem", "GetMouseButtonClicked", "IsModifiedClick", "_" }
function ns.TaintSuspects()
  if type(issecurevariable) ~= "function" then return "" end
  local ours, others, rank = {}, {}, {}
  local function note(label, by, r)
    rank[label] = r
    if by == ADDON or (type(by) == "string" and by:find("^WowForeverOptimizer")) then ours[#ours + 1] = label
    else others[#others + 1] = label .. "[" .. tostring(by or "?") .. "]"; rank[others[#others]] = r end
  end
  local function check(t, k, label, r)
    local ok, secure, by
    if t then ok, secure, by = pcall(issecurevariable, t, k) else ok, secure, by = pcall(issecurevariable, k) end
    if ok and secure == false then note(label, by, r) end
  end
  -- Ordre du rapport (il est coupé à 400 caractères) : d'abord ce qui dit la cause (fonctions du jeu, fenêtres entières,
  -- gestionnaire de fenêtres, carte), puis les champs des fenêtres, qui n'en sont que la conséquence. Rangés par ordre
  -- alphabétique seulement, UIPanelWindows et WorldMapFrame tombaient toujours après la coupure (rapport de Vincent, 3.10.3).
  local FIRST = { UIPanelWindows = true, WorldMapFrame = true }
  for _, n in ipairs(FUNCS) do check(nil, n, n, 1) end
  for _, n in ipairs(WATCH) do
    local t = _G[n]
    if type(t) == "table" then
      check(nil, n, n, 2)
      local r = FIRST[n] and 3 or 4
      for k, v in pairs(t) do
        if type(k) == "string" then
          check(t, k, n .. "." .. k, r)
          if type(v) == "table" and k:find("^%u") then -- (sous-cadres : BankFrame.BankPanel…)
            for k2 in pairs(v) do if type(k2) == "string" then check(v, k2, n .. "." .. k .. "." .. k2, r) end end
          end
        end
      end
    end
  end
  local function byRank(a, b)
    local ra, rb = rank[a] or 9, rank[b] or 9
    if ra ~= rb then return ra < rb end
    return a < b
  end
  table.sort(ours, byRank); table.sort(others, byRank)
  local s = table.concat(ours, ",")
  if #others > 0 then s = s .. (s ~= "" and " " or "") .. table.concat(others, ",") end
  return s
end

-- Liste des rapports reçus, les plus récents d'abord (commande /wfo erreurs guilde)
function ns:GuildErrorReports()
  local out = {}
  for _, r in pairs(self.db and self.db.errReports or {}) do out[#out + 1] = r end
  table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
  return out
end
