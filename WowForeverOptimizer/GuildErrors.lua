local ADDON, ns = ...

-- Rapports d'erreurs : une erreur de l'addon (ou une action bloquée par le jeu à cause de lui) rencontrée par un
-- membre part, une fois par version, en un court message technique sur le canal caché de la guilde. Chaque addon
-- de la guilde garde les derniers rapports reçus (WFO_DB.errReports) : le développeur les lit dans sa sauvegarde.
-- Rien n'est visible en jeu, rien de personnel n'est envoyé (texte de l'erreur, fichier et ligne, version).
-- Réglage « Envoyer les erreurs au développeur » (shareErrors), activé par défaut.

local MAX_PER_SESSION, MAX_KEPT = 8, 80
local sentSession, sentCount = {}, 0

local function clean(s, n) return (tostring(s or ""):gsub("[|%^~%c]", " "):gsub("%s+", " "):sub(1, n)) end
local function version()
  local f = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ok, v = pcall(f or function() end, ADDON, "Version")
  return ok and type(v) == "string" and v or "?"
end
ns.WFOVersion = version

-- kind : « E » erreur Lua, « B » action bloquée ; key : identifiant de l'erreur (le même texte n'est envoyé qu'une fois par version)
function ns:ReportError(kind, key, msg, where)
  if not (self.db and self.opts and self.opts.shareErrors ~= false) then return end
  if not (ns._guildSend and IsInGuild and IsInGuild()) then return end
  local v = version()
  self.db.errSent = self.db.errSent or {}
  local sk = clean(key, 200)
  if sentSession[sk] or self.db.errSent[sk] == v or sentCount >= MAX_PER_SESSION then return end
  sentSession[sk], sentCount = true, sentCount + 1
  self.db.errSent[sk] = v
  ns._guildSend("X", table.concat({ kind == "B" and "B" or "E", clean(v, 12), clean(msg, 180), clean(where, 100) }, "^"))
end

-- À la connexion : erreurs notées récemment (avant que la guilde soit prête, ou avant cette version) et pas encore envoyées
function ns:ReportPendingErrors()
  if not self.db then return end
  local cut = (time and time() or 0) - 7 * 86400
  for msg, e in pairs(self.db.errLog or {}) do
    if type(e) == "table" and (e.t or 0) > cut then
      local where = type(e.stack) == "string" and e.stack:match("(WowForeverOptimizer[^%]\n]*%.lua%]?:%d+)") or ""
      self:ReportError("E", msg, msg, where)
    end
  end
  for k in pairs(self.db.blockedOurs or {}) do self:ReportError("B", k, "Action bloquée : " .. k, "") end
end

-- Réception (appelée par Guild.lua) : gardée, sans jamais rien afficher
function ns:GuildErrorMessage(sender, payload)
  if not self.db then return end
  local kind, v, msg, where = strsplit("^", payload)
  if (kind ~= "E" and kind ~= "B") or not msg or msg == "" then return end
  v, msg, where = clean(v, 12), clean(msg, 180), clean(where, 100)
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

-- Liste des rapports reçus, les plus récents d'abord (commande /wfo erreurs guilde)
function ns:GuildErrorReports()
  local out = {}
  for _, r in pairs(self.db and self.db.errReports or {}) do out[#out + 1] = r end
  table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
  return out
end
