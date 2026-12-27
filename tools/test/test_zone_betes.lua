-- Contour de la zone d'une bête sur la carte (20/12/2026, relecture de OneForAll : « Oui ») : posé avec le repère de
-- la page Familiers, seulement sur la carte de la bête
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, c, why) print((c and "OK     " or "ÉCHEC  ") .. label .. ((not c and why ~= nil) and (" · " .. tostring(why)) or "")); if not c then fails = fails + 1 end end
local n = 0
for _ in pairs(ns.PET_AREAS or {}) do n = n + 1 end
check("plus de 400 bêtes avec leur zone", n >= 400, n)
check("ns.ShowPetArea existe", type(ns.ShowPetArea) == "function")
local ok, shown = pcall(ns.ShowPetArea, 30, 1429, 30.0, 60.0)
check("bête 30 (Forêt d'Elwynn) : contour montré", ok and shown == true, tostring(shown))
local a = ns._PetArea()
check("… un contour d'au moins 3 points", a and a.polys[1] and #a.polys[1] >= 6)
local _, two = pcall(ns.ShowPetArea, 118, 1429, 70, 64)
check("bête 118 : deux zones", two and #ns._PetArea().polys == 2)
local _, wrong = pcall(ns.ShowPetArea, 30, 1411, 30, 60)
check("autre carte : pas de contour", wrong == false and ns._PetArea() == nil)
check("bête inconnue : pas de contour", ns.ShowPetArea(1, 1429, 1, 1) == false)

-- Le dessin sur la carte, puis sur la carte d'un seul tenant (27/12/2026, « tout autre élément aussi sur la carte ? »)
do
  local MAP = 1429
  local canvas = MockFrame.new()
  canvas.GetWidth = function() return 1000 end; canvas.GetHeight = function() return 668 end
  local made = {}
  local realCreate = CreateFrame
  CreateFrame = function(kind, name, parent, ...)
    local f = realCreate(kind, name, parent, ...)
    if parent == canvas then
      f.CreateLine = function()
        local l = { _shown = true }
        function l:SetColorTexture() end
        function l:SetThickness() end
        function l:SetStartPoint(_, _, x, y) self.sx, self.sy = x, y end
        function l:SetEndPoint(_, _, x, y) self.ex, self.ey = x, y end
        function l:Show() self._shown = true end
        function l:Hide() self._shown = false end
        function l:IsShown() return self._shown end
        made[#made + 1] = l
        return l
      end
    end
    return f
  end
  WorldMapFrame = MockFrame.new("WorldMapFrame"); WorldMapFrame._shown = true
  WorldMapFrame.ScrollContainer = MockFrame.new(); WorldMapFrame.ScrollContainer.Child = canvas
  WorldMapFrame.GetMapID = function() return MAP end
  WorldMapFrame.GetCanvasScale = function() return 1 end
  WorldMapFrame.OnMapChanged = function() end
  hooksecurefunc = hooksecurefunc or function(a, b, c) local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
  -- (le repère du jeu posé sur la bête : le contour reste tant qu'il est là)
  C_Map.GetUserWaypoint = function() return { uiMapID = 1429, position = { x = 0.30, y = 0.60 } } end
  ns.ShowPetArea(30, 1429, 30.0, 60.0)
  CreateFrame = realCreate
  local plain = #ns._PetAreaLines()
  local first = ns._PetAreaLines()[1]
  local x0, y0 = first and first.sx, first and first.sy
  check("carte de la bête : le contour est tracé", plain >= 3, plain)
  MAP = 99999; WorldMapFrame:OnMapChanged()
  check("autre carte : rien de tracé", #ns._PetAreaLines() == 0)
  local heard = {}
  OpenMapAPI = {
    IsStitched = function() return true end,
    GetView = function() return 0.5, 0.5, 4 end,
    MapAt = function() return 1429 end,
    WorldFromMap = function(m, x, y) if m == 1429 then return x / 2, y / 2 end end,
    MapFromWorld = function(m, u, v) return u + 1, v end,
    ArtTopLevel = function() return 5000 end,
    RegisterCallback = function(owner, event, fn) heard[#heard + 1] = { event, fn } end,
  }
  WorldMapFrame:OnMapChanged()
  local l = ns._PetAreaLines()
  check("carte d'un seul tenant : le contour entier, tracé", #l == plain, #l)
  check("… à la place convertie", l[1] and math.abs(l[1].sx - (x0 / 2 + 1000)) < 1e-6 and math.abs(l[1].sy - y0 / 2) < 1e-6, l[1] and l[1].sx)
  OpenMapAPI.WorldFromMap = function() error("changé") end
  check("interface de cette carte qui échoue : pas d'erreur, rien de mal placé", pcall(function() WorldMapFrame:OnMapChanged() end) and #ns._PetAreaLines() == 0)
  OpenMapAPI = nil
  MAP = 1429; WorldMapFrame:OnMapChanged()
  check("sans elle : comme avant", #ns._PetAreaLines() == plain and math.abs(ns._PetAreaLines()[1].sx - x0) < 1e-6)
end
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
