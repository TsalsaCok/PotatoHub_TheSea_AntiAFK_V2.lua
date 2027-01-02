pcall(function()
if typeof(getgenv) ~= "function" then return end
local g = getgenv()
if g and g.__POTATO_SEA then pcall(g.__POTATO_SEA.u) end
end)
local Players   = game:GetService("Players")
local RunS      = game:GetService("RunService")
local UIS       = game:GetService("UserInputService")
local CS        = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local LP        = Players.LocalPlayer
local AUX = {}
AUX.tr = function(t) return t end
AUX.rakit = function(t) return t end
local WADAH = { nama = "belum dicoba", calon = 0 }
local function tempel(gui)
local calon = {}
if typeof(gethui) == "function" then
local ok, h = pcall(gethui)
if ok and typeof(h) == "Instance" then
calon[#calon+1] = { "gethui", h }
end
end
local okc, cg = pcall(game.GetService, game, "CoreGui")
if okc and typeof(cg) == "Instance" then
calon[#calon+1] = { "CoreGui", cg }
end
local pg = nil
pcall(function()
pg = LP and (LP:FindFirstChildOfClass("PlayerGui")
or LP:WaitForChild("PlayerGui", 5))
end)
if typeof(pg) == "Instance" then
calon[#calon+1] = { "PlayerGui", pg }
end
for _, c in ipairs(calon) do
local ok = pcall(function() gui.Parent = c[2] end)
if ok and gui.Parent == c[2] then
WADAH.nama = c[1]
return c[1]
end
end
WADAH.nama = "gagal"
WADAH.calon = #calon
return nil
end
local VERSI = "2.40.1"
local UBAHAN = {
"Titik galeon dicatat per seed peta, termasuk saat Anda main dengan tangan",
"Perbaikan: kapal yang hilang dari panel karena jauh tidak lagi dikira tenggelam",
"Galeon memakai pengumuman hijau game sebagai penanda muncul dan tenggelam",
}
local W  = Color3.fromRGB(255,255,255)
local G  = Color3.fromRGB(120,220,120)
local R  = Color3.fromRGB(255,90,90)
AUX.GD = Color3.fromRGB(120,190,230)
local alive = true
local conns = {}
local function bind(sig, fn) local c = sig:Connect(fn); conns[#conns+1] = c; return c end
AUX.KERJA = {}
AUX.kerjaNama = {}
function AUX.catat(nama, err)
local r = AUX.kerjaNama[nama]
if not r then
r = { nama = nama, n = 0 }
AUX.kerjaNama[nama] = r
AUX.kerjaUrut = AUX.kerjaUrut or {}
AUX.kerjaUrut[#AUX.kerjaUrut + 1] = nama
end
if err == nil then
r.galat = nil
return
end
r.galat = tostring(err)
r.n = r.n + 1
r.kapan = os.clock()
end
function AUX.jadwal(nama, irama, fn)
AUX.catat(nama, nil)
local j = { nama = nama, irama = irama, fn = fn, due = 0 }
AUX.KERJA[#AUX.KERJA + 1] = j
return j
end
function AUX.awasi(nama, fn)
AUX.catat(nama, nil)
local ok, err = pcall(fn)
if ok then AUX.catat(nama, nil) else AUX.catat(nama, err) end
return ok
end
function AUX.sakit()
local out = {}
for _, nama in ipairs(AUX.kerjaUrut or {}) do
local r = AUX.kerjaNama[nama]
if r and r.galat then out[#out + 1] = r end
end
return out
end
local S = { Chest=false, Fly=false, ESP=false, NoFog=false, NoShadow=false, AutoShot=false,
ExploitWeapon=false, AutoHeal=false, AutoFish=false,
AutoEat=false, Speed=false,
PlayerESP=false, FishESP=false, ReefESP=false,
AutoCollect=false, ChestLewat=false,
EspLoot=true, EspPeti=true, EspMakhluk=true, EspBoss=true,
ColAmmo=true, ColSenjata=true, ColBahan=true, ColArmor=true,
ColLain=false, ColPrompt=true,
ColArmorUp=true, ArenaESP=false,
AutoCorrupt=false, CorruptESP=false,
CorruptRun=false,
AntiLag=false, BoostFPS=false, GalleonRun=false,
AntiAFK=true,
AutoSack=false, AutoScrap=false, AutoBakar=false,
LadangGoo=false, NoClip=false }
local ALAG = { el = nil, elT = 0, antre = {}, utas = 8, antreMaks = 80,
jatuh = 0, suaraMaks = 6 }
bind(UIS.InputBegan, function(i, gp)
if gp then return end
if i.KeyCode == Enum.KeyCode.C then S.Fly = not S.Fly end
if i.KeyCode == Enum.KeyCode.V then S.NoClip = not S.NoClip end
end)
local RANGE      = 900     -- chest / ESP search radius
local SETTLE     = 0.45    -- pause after warping so the server sees us arrive
local ACT_WAIT   = 0.25
AUX.O2_FLOOR   = 25      -- surface below this: chests can sit underwater
local FLY_SPEED  = 90      -- studs/sec, Shift doubles it
local WALK_SPEED = 16      -- WalkSpeed saat fitur Movement Speed menyala
local function char() return LP.Character end
local function hrp() local c=char(); return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() local c=char(); return c and c:FindFirstChildOfClass("Humanoid") end
local function att(n) return LP:GetAttribute(n) end
local function warp(cf)
local hp = hrp(); if not hp then return false end
hp.AssemblyLinearVelocity = Vector3.zero
hp.CFrame = cf
return true
end
function AUX.pivotOf(inst)
local ok, p = pcall(function() return inst:GetPivot().Position end)
return ok and p or nil
end
function AUX.partOf(inst)
if inst:IsA("BasePart") then return inst end
return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
end
function AUX.itemName(inst, kind)
if kind == "creature" or kind == "chest" or kind == "boss"
or kind == "player" or kind == "ikan" then
return (inst.Name:gsub("_CLIENT$", ""))
end
local n = inst:GetAttribute("Item")
if type(n) == "string" and n ~= "" then return n end
local sackKind = inst:GetAttribute("Sack")
if type(sackKind) == "string" and sackKind ~= "" then return sackKind end
local p = AUX.partOf(inst)
if p and not tonumber(p.Name) and p.Name ~= "HumanoidRootPart" then return p.Name end
return inst.Name
end
local Net = nil
local function network()
if Net and rawget(Net, "RE") then return Net end
Net = nil
if typeof(getgc) == "function" then
pcall(function()
for _, v in pairs(getgc(true)) do
if type(v) == "table" and rawget(v, "FireServer") and rawget(v, "RE") then
Net = v
return
end
end
end)
end
return Net
end
local function invoke(name, ...)
local n = network(); if not n then return false, nil end
return pcall(function(...) return n:InvokeServer(name, ...) end, ...)
end
local function fire(name, ...)
local n = network(); if not n then return false end
return (pcall(function(...) n:FireServer(name, ...) end, ...))
end
local stats = { chests=0, shots=0, kills=0, heals=0, casts=0, loot=0, eats=0 }
local mode, logLine = "idle", ""
AUX.lepas = function(part, dx, dy, dz)
fire("GiveUpOwnership", part,
string.format("~v%.4f,%.4f,%.4f", dx or 0, dy or 0, dz or 0))
end
local function say(fmt, ...)
fmt = AUX.tr(fmt)
local ok, s = pcall(string.format, fmt, ...)
logLine = ok and s or tostring(fmt)
stats.logT = os.clock()
end
local baseCF = nil
local function returnToBase()
if not baseCF then return false end
mode = "base tp"
warp(baseCF)
say("back at base %d, %d, %d",
math.floor(baseCF.Position.X), math.floor(baseCF.Position.Y), math.floor(baseCF.Position.Z))
return true
end
function AUX.o2Guard()
local o2, hp = att("O2"), hrp()
if not hp or type(o2) ~= "number" or o2 > AUX.O2_FLOOR then return false end
mode = "surfacing"
warp(CFrame.new(hp.Position + Vector3.new(0, 18, 0)))
task.wait(0.6)
return true
end
local chestDone = {}
AUX.chestCoba = {}
AUX.petiTunggu = {}
function AUX.chestTargets()
local hp = hrp(); if not hp then return {} end
local out = {}
local folder = Workspace:FindFirstChild("Chests")
if not folder then return out end
for _, c in ipairs(folder:GetChildren()) do
if c:IsA("Model") and not chestDone[c] then
local p = AUX.pivotOf(c)
if p then
local d = (p - hp.Position).Magnitude
if d <= RANGE then out[#out+1] = { inst=c, pos=p, d=d } end
end
end
end
table.sort(out, function(a,b) return a.d < b.d end)
return out
end
function AUX.petiDekat()
local hp = hrp()
if not hp then return nil end
local folder = Workspace:FindFirstChild("Chests")
if not folder then return nil end
local kini = os.clock()
local pilih, pilihD = nil, nil
for _, c in ipairs(folder:GetChildren()) do
if c:IsA("Model") and not chestDone[c]
and (AUX.petiTunggu[c] or 0) < kini then
local okp, pr = pcall(function()
return c:FindFirstChildWhichIsA("ProximityPrompt", true)
end)
pr = okp and pr or nil
if pr and pr.Enabled ~= false then
local p = AUX.pivotOf(c)
local maks = pr.MaxActivationDistance
if type(maks) ~= "number" or maks <= 0 then maks = 10 end
local d = p and (p - hp.Position).Magnitude or nil
if d and d <= (maks * 0.6) and (not pilihD or d < pilihD) then
pilih, pilihD = { inst = c, pos = p, pr = pr, d = d }, d
end
end
end
end
return pilih
end
function AUX.openOne(t)
warp(CFrame.new(t.pos + Vector3.new(0, 5, 0)))
task.wait(SETTLE)
return AUX.petiPicu(t)
end
function AUX.petiPicu(t)
local okp, pr = pcall(function()
return t.inst:FindFirstChildWhichIsA("ProximityPrompt", true)
end)
pr = okp and pr or nil
local berhasil = false
if pr and type(fireproximityprompt) == "function" then
pcall(fireproximityprompt, pr)
task.wait(math.max(ACT_WAIT, 0.45))
berhasil = (pr.Parent == nil) or (t.inst.Parent == nil)
else
local ok, res = invoke("OpenChest", t.inst)
task.wait(ACT_WAIT)
berhasil = (ok and res) == true
end
if berhasil then
chestDone[t.inst] = true
stats.chests = stats.chests + 1
say("opened %s", t.inst.Name)
return true
end
AUX.chestCoba[t.inst] = (AUX.chestCoba[t.inst] or 0) + 1
if AUX.chestCoba[t.inst] >= 3 then
chestDone[t.inst] = true
say("%s tidak mau terbuka setelah 3 kali, dilewati", t.inst.Name)
end
return false
end
local flyBV, flyGyro
local function stopFly()
if flyBV then pcall(function() flyBV:Destroy() end); flyBV = nil end
if flyGyro then pcall(function() flyGyro:Destroy() end); flyGyro = nil end
end
local function startFly()
local hp = hrp(); if not hp then return end
stopFly()
flyBV = Instance.new("BodyVelocity")
flyBV.Name = "PotatoFly"
flyBV.MaxForce = Vector3.new(1e6, 1e6, 1e6)
flyBV.Velocity = Vector3.zero
flyBV.Parent = hp
flyGyro = Instance.new("BodyGyro")
flyGyro.Name = "PotatoFlyGyro"
flyGyro.MaxTorque = Vector3.new(4e5, 4e5, 4e5)
flyGyro.P = 1e4
flyGyro.CFrame = hp.CFrame
flyGyro.Parent = hp
end
bind(RunS.Heartbeat, function()
if not alive then return end
if not S.Fly then
if flyBV then stopFly() end
return
end
local hp = hrp(); if not hp then return end
if not flyBV or flyBV.Parent ~= hp then startFly() end
if not flyBV then return end
local cam = Workspace.CurrentCamera
if not cam then return end
local cf = cam.CFrame
local dir = Vector3.zero
if UIS:IsKeyDown(Enum.KeyCode.W) then dir = dir + cf.LookVector end
if UIS:IsKeyDown(Enum.KeyCode.S) then dir = dir - cf.LookVector end
if UIS:IsKeyDown(Enum.KeyCode.D) then dir = dir + cf.RightVector end
if UIS:IsKeyDown(Enum.KeyCode.A) then dir = dir - cf.RightVector end
if UIS:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
if UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.LeftAlt) then
dir = dir - Vector3.new(0, 1, 0)
end
local h = hum()
local md = h and h.MoveDirection or Vector3.zero
if md.Magnitude > 0.05 then
local datar = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
if datar.Magnitude > 1e-4 then
datar = datar.Unit
local kanan = Vector3.new(cf.RightVector.X, 0, cf.RightVector.Z)
kanan = (kanan.Magnitude > 1e-4) and kanan.Unit or Vector3.zero
dir = dir + cf.LookVector * md:Dot(datar)
+ cf.RightVector * md:Dot(kanan)
else
dir = dir + md
end
end
local speed = FLY_SPEED * (UIS:IsKeyDown(Enum.KeyCode.LeftShift) and 2 or 1)
flyBV.Velocity = (dir.Magnitude > 0) and (dir.Unit * speed) or Vector3.zero
if flyGyro then flyGyro.CFrame = cf end
end)
do
local nyala = false
bind(RunS.Heartbeat, function()
if not alive then return end
local h = hum(); if not h then return end
if S.Speed then
nyala = true
if h.WalkSpeed ~= WALK_SPEED then h.WalkSpeed = WALK_SPEED end
elseif nyala then
nyala = false
h.WalkSpeed = 16
end
end)
end
do
local asli = {}
local lalu = 0
local function padatkanLagi()
for d in pairs(asli) do
pcall(function() d.CanCollide = true end)
end
asli = {}
end
bind(RunS.Heartbeat, function()
if not alive then return end
if S.NoClip then
if os.clock() - lalu < 0.5 then return end
lalu = os.clock()
local c = char(); if not c then return end
for _, d in ipairs(c:GetDescendants()) do
if d:IsA("BasePart") and d.CanCollide then
asli[d] = true
d.CanCollide = false
end
end
elseif next(asli) ~= nil then
padatkanLagi()
end
end)
bind(LP.CharacterAdded, function()
asli = {}
end)
end
local tanganManual = false  -- true kalau pemain sendiri yang mengatur isi tangan
local equipKita = 0         -- kapan terakhir script yang memegang sesuatu
local toolKita = nil        -- tool apa yang terakhir dipegang atas perintah script
local pantauTangan
bind(LP.CharacterAdded, function(c)
task.wait(1)
tanganManual = false
pantauTangan(c)
if alive and S.Fly then startFly() end
end)
AUX.ESP_MAX  = 300     -- dinaikkan, pemain dan boss tetap didahulukan
AUX.ESP_OPSI = { gaya = "aura" }
AUX.ESP_TICK = 0.25    -- pemindaian target baru, bukan pembaruan posisi
local espBoard = nil
AUX.espMarks = {}
AUX.ESP_COLOR = {
loot     = Color3.fromRGB(120, 200, 255),
chest    = Color3.fromRGB(255, 205, 90),
creature = Color3.fromRGB(255, 105, 105),
player   = Color3.fromRGB(170, 160, 255),
boss     = Color3.fromRGB(255, 160, 60),
ikan     = Color3.fromRGB(110, 240, 190),
terumbu  = Color3.fromRGB(255, 215, 120),
}
function AUX.espClear()
for inst, mark in pairs(AUX.espMarks) do
pcall(function() if mark.hl then mark.hl:Destroy() end end)
pcall(function() if mark.gui then mark.gui:Destroy() end end)
pcall(function() if mark.box then mark.box:Destroy() end end)
AUX.espMarks[inst] = nil
end
end
function AUX.espMark(inst, kind, dist)
local mark = AUX.espMarks[inst]
if not mark then
local hl = Instance.new("Highlight")
hl.FillColor = AUX.ESP_COLOR[kind]
hl.FillTransparency = 0.25
hl.OutlineColor = AUX.ESP_COLOR[kind]
hl.OutlineTransparency = 0
hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
hl.Adornee = inst
hl.Parent = espBoard
local gui = Instance.new("BillboardGui")
gui.Size = UDim2.fromOffset(170, 36)
gui.StudsOffset = Vector3.new(0, 2.6, 0)
gui.AlwaysOnTop = true
gui.MaxDistance = math.huge
gui.Adornee = AUX.partOf(inst)
gui.Parent = espBoard
local lbl = Instance.new("TextLabel")
lbl.Size = UDim2.new(1, 0, 0, 18)
lbl.BackgroundTransparency = 1
lbl.Font = Enum.Font.GothamBold
lbl.TextSize = 13
lbl.TextColor3 = AUX.ESP_COLOR[kind]
lbl.TextXAlignment = Enum.TextXAlignment.Center
lbl.TextStrokeTransparency = 0
lbl.Parent = gui
local lbl2 = Instance.new("TextLabel")
lbl2.Size = UDim2.new(1, 0, 0, 14)
lbl2.Position = UDim2.fromOffset(0, 18)
lbl2.BackgroundTransparency = 1
lbl2.Font = Enum.Font.GothamBold
lbl2.TextSize = 12
lbl2.TextColor3 = AUX.ESP_COLOR[kind]
lbl2.TextXAlignment = Enum.TextXAlignment.Center
lbl2.TextStrokeTransparency = 0
lbl2.Parent = gui
mark = { hl = hl, gui = gui, lbl = lbl, lbl2 = lbl2, kind = kind }
AUX.espMarks[inst] = mark
elseif mark.kind ~= kind then
mark.kind = kind
pcall(function()
mark.hl.FillColor = AUX.ESP_COLOR[kind]
mark.hl.OutlineColor = AUX.ESP_COLOR[kind]
mark.lbl.TextColor3 = AUX.ESP_COLOR[kind]
if mark.lbl2 then mark.lbl2.TextColor3 = AUX.ESP_COLOR[kind] end
end)
end
do
local kotak = (AUX.ESP_OPSI.gaya == "kotak")
if mark.hl then mark.hl.Enabled = not kotak end
if kotak then
if not mark.box or not mark.box.Parent then
local bx = Instance.new("SelectionBox")
bx.LineThickness = 0.06
bx.SurfaceTransparency = 0.85
bx.Parent = espBoard
mark.box = bx
end
local sasaran = AUX.partOf(inst) or inst
if mark.box.Adornee ~= sasaran then mark.box.Adornee = sasaran end
mark.box.Color3 = AUX.ESP_COLOR[kind]
mark.box.SurfaceColor3 = AUX.ESP_COLOR[kind]
elseif mark.box then
pcall(function() mark.box:Destroy() end)
mark.box = nil
end
end
if mark.lbl then
local ekor = ""
if kind == "player" or kind == "boss" or kind == "creature" then
local h = inst:FindFirstChildOfClass("Humanoid")
local hv = inst:FindFirstChild("Health")
if h then
ekor = string.format("  %d hp", math.floor(h.Health))
elseif hv and hv:IsA("NumberValue") then
ekor = string.format("  %d hp", math.floor(hv.Value))
end
end
mark.lbl.Text = AUX.itemName(inst, kind)
if mark.lbl2 then
mark.lbl2.Text = string.format("[%d studs]%s", math.floor(dist), ekor)
end
end
mark.seen = true
end
task.spawn(function()
while alive do
pcall(function()
if not (S.ESP or S.PlayerESP) then
if next(AUX.espMarks) then AUX.espClear() end
return
end
if not espBoard or not espBoard.Parent then
espBoard = Instance.new("Folder")
espBoard.Name = "PotatoESP"
tempel(espBoard)
end
local hp = hrp(); if not hp then return end
for _, mark in pairs(AUX.espMarks) do mark.seen = false end
local pool = {}
if S.ESP and S.EspLoot then
for _, v in ipairs(CS:GetTagged("Interactable")) do
if v.Parent then
local p = AUX.pivotOf(v)
if p then
local d = (p - hp.Position).Magnitude
if d <= RANGE then pool[#pool+1] = { inst=v, kind="loot", d=d } end
end
end
end
end
local chests = (S.ESP and S.EspPeti) and Workspace:FindFirstChild("Chests") or nil
if chests then
for _, c in ipairs(chests:GetChildren()) do
if c:IsA("Model") and not chestDone[c] then
local p = AUX.pivotOf(c)
if p then
local d = (p - hp.Position).Magnitude
if d <= RANGE then pool[#pool+1] = { inst=c, kind="chest", d=d } end
end
end
end
end
local cc = S.ESP and Workspace:FindFirstChild("CreatureContainer") or nil
if cc then
for _, m in ipairs(cc:GetChildren()) do
if m:IsA("Model") and not string.match(m.Name, "_CLIENT$") then
local h = m:FindFirstChildOfClass("Humanoid")
if (not h) or h.Health > 0 then
local p = AUX.pivotOf(m)
if p then
local d = (p - hp.Position).Magnitude
local jenis = "creature"
if string.sub(m.Name, 1, 4) == "King"
or string.match(m.Name, "Boss$")
or string.find(m.Name, "Rare", 1, true)
or m:FindFirstChild("CrownUI", true)
or m.Name == "Krampus" or m.Name == "Kraken"
or m.Name == "Juggernaut" then
jenis = "boss"
end
local mau = (jenis == "boss") and S.EspBoss or S.EspMakhluk
if mau then pool[#pool+1] = { inst=m, kind=jenis, d=d } end
end
end
end
end
end
if S.PlayerESP then
for _, pl in ipairs(Players:GetPlayers()) do
if pl ~= LP and pl.Character then
local pp = pl.Character:FindFirstChild("HumanoidRootPart")
or AUX.partOf(pl.Character)
if pp then
local d = (pp.Position - hp.Position).Magnitude
pool[#pool+1] = { inst = pl.Character, kind = "player", d = d }
end
end
end
end
local function pri(k)
return (k == "player" or k == "boss") and 0 or 1
end
table.sort(pool, function(a, b)
local pa, pb = pri(a.kind), pri(b.kind)
if pa ~= pb then return pa < pb end
return a.d < b.d
end)
local batasEsp = AUX.ESP_MAX
if S.AntiLag and S.AutoShot then batasEsp = math.min(AUX.ESP_MAX, 12) end
for i = 1, math.min(#pool, batasEsp) do
AUX.espMark(pool[i].inst, pool[i].kind, pool[i].d)
end
for inst, mark in pairs(AUX.espMarks) do
if mark.seen then mark.t = os.clock() end
if (not inst.Parent) or (os.clock() - (mark.t or 0)) > 2 then
pcall(function() if mark.hl then mark.hl:Destroy() end end)
pcall(function() if mark.gui then mark.gui:Destroy() end end)
pcall(function() if mark.box then mark.box:Destroy() end end)
AUX.espMarks[inst] = nil
end
end
end)
task.wait((S.AntiLag and S.AutoShot) and 0.4 or AUX.ESP_TICK)
end
end)
local IKAN = {
board = nil, marks = {}, ping = {}, rare = {}, modul = nil, lbl = nil,
mode = "langka",     -- langka | boss | semua
range = 8000,
pingPasang = false,
ringkas = AUX.tr("finder mati"),
}
IKAN.umum = {
Shark = true, Crab = true, Seagull = true, Snorfler = true, Sniffler = true,
Macawbre = true, Crow = true, Snail = true, Penguin = true, IceCrab = true,
TreasureCrab = true, KillerWhale = true, Salamander = true, Meglabone = true,
Jellyfish = true, GhostPirate = true, GhostPirateGunner = true,
GhostBombardier = true, RivalSurvivor = true, CorruptCrewman = true,
CorruptOfficer = true, CorruptScientist = true, CorruptMinigunner = true,
CorruptJellyfish = true, SmallAlien = true, MeleeAlien = true,
IceWolf = true, PolarBear = true, Mimic = true,
["Buku Buku"] = true, ["Buku Boku"] = true, ["Buku Poku"] = true,
["Buku Toku"] = true, ["Arctic Tern"] = true,
}
IKAN.ikan = {
Eel = true, Koi = true, Lobster = true, Redfish = true, ["Sea Bass"] = true,
Squid = true, Swordfish = true, Tilapia = true, Tuna = true,
}
IKAN.alias = {
KingKillerWhale = "King Orca",
KingTreasureCrab = "King Treasure Crab",
KingSalamander = "King Salamander",
KingShark = "King Shark",
KingCrab = "King Crab",
}
IKAN.bossEkstra = {
Krampus = true, Kraken = true, Juggernaut = true, Greenbeard = true,
GhostPirateCaptain = true, SquidBoss = true,
}
function IKAN.mahkota(inst)
if typeof(inst) ~= "Instance" then return false end
local ok, hasil = pcall(function()
return inst:FindFirstChild("CrownUI", true) ~= nil
end)
return ok and hasil == true
end
function IKAN.peran(nama, inst)
if string.sub(nama, 1, 4) == "King" or string.match(nama, "Boss$")
or IKAN.bossEkstra[nama] then
return "boss"
end
if string.find(nama, "Rare", 1, true) then return "ikan" end
if IKAN.mahkota(inst) then return "ikan" end
local dasar = (nama:gsub("^Rare%s*", ""))
if IKAN.umum[dasar] then return "lain" end
if IKAN.ikan[dasar] then return "ikan" end
return "lain"
end
function IKAN.cari()
if type(IKAN.modul) == "table" and type(rawget(IKAN.modul, "ById")) == "table" then
return IKAN.modul
end
IKAN.modul = nil
pcall(function()
local rs = game:GetService("ReplicatedStorage")
local mo = rs:FindFirstChild("Modules")
local sy = mo and mo:FindFirstChild("Systems")
local cl = sy and sy:FindFirstChild("CreatureClient")
if cl and cl:IsA("ModuleScript") then
local t = require(cl)
if type(t) == "table" and type(rawget(t, "ById")) == "table" then
IKAN.modul = t
end
end
end)
if not IKAN.modul and typeof(getgc) == "function" then
pcall(function()
for _, v in pairs(getgc(true)) do
if type(v) == "table" and rawget(v, "ById") and rawget(v, "Blink") then
IKAN.modul = v
return
end
end
end)
end
return IKAN.modul
end
function IKAN.buangPing(nama)
local n = 0
for i = #IKAN.ping, 1, -1 do
local g = IKAN.ping[i]
if (not nama) or nama == "" or g.nama == nama
or string.find(string.lower(g.nama), string.lower(nama), 1, true) then
table.remove(IKAN.ping, i)
n = n + 1
end
end
if n > 0 then say("%d penanda ikan dibuang, ikannya sudah selesai", n) end
return n
end
function IKAN.buangPingTerdekat()
local hp = hrp()
if not hp or #IKAN.ping == 0 then return 0 end
local idx, best = nil, nil
for i, g in ipairs(IKAN.ping) do
local d = (g.pos - hp.Position).Magnitude
if not best or d < best then idx, best = i, d end
end
if idx then
local g = IKAN.ping[idx]
table.remove(IKAN.ping, idx)
say("penanda %s dibuang, ikannya sudah selesai", g.nama)
return 1
end
return 0
end
function IKAN.pasangPing()
if IKAN.pingPasang then return end
local n = network()
if not (n and typeof(rawget(n, "RE")) == "Instance") then return end
bind(n.RE.OnClientEvent, function(...)
local paket = table.pack(...)
local aksi = (type(paket[1]) == "string") and paket[1] or ""
if aksi == "SetRareFishBossHealthbar" then
local id = type(paket[2]) == "string" and (paket[2]:gsub("^~s", "")) or nil
local nm = type(paket[3]) == "string" and (paket[3]:gsub("^~s", "")) or nil
if id and id ~= "" then
IKAN.rare[id] = { nama = (nm and nm ~= "") and nm or "Rare Fish",
t = os.clock() }
end
end
for i = 1, paket.n do
local v = paket[i]
if type(v) == "string" and string.find(v, "RareFish", 1, true) then
local rendah = string.lower(v)
local selesai = string.find(rendah, "remove", 1, true)
or string.find(rendah, "clear", 1, true)
or string.find(rendah, "caught", 1, true)
or string.find(rendah, "catch", 1, true)
or string.find(rendah, "killed", 1, true)
or string.find(rendah, "complete", 1, true)
or string.find(rendah, "found", 1, true)
if selesai then
IKAN.buangPing(string.match(v, "RareFishFinder_([^;}]+)"))
end
local nama = string.match(v, "RareFishFinder_([^;}]+)")
local x, y, z = string.match(v,
"pos=~v(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)")
if x then
IKAN.ping[#IKAN.ping+1] = {
nama = nama or "Rare Fish",
pos = Vector3.new(tonumber(x), tonumber(y), tonumber(z)),
t = os.clock(),
}
say("penanda ikan langka: %s", nama or "tidak bernama")
end
end
end
end)
IKAN.sisaCari = tonumber(LP:GetAttribute("RareFishToFind"))
bind(LP:GetAttributeChangedSignal("RareFishToFind"), function()
local baru = tonumber(LP:GetAttribute("RareFishToFind"))
local lama = IKAN.sisaCari
IKAN.sisaCari = baru
if baru and lama and baru < lama then
IKAN.buangPingTerdekat()
end
end)
IKAN.pingPasang = true
end
function IKAN.bersih(pre)
for k, mk in pairs(IKAN.marks) do
local nk = tostring(k)
local kena
if pre then
kena = string.sub(nk, 1, #pre) == pre
else
kena = string.sub(nk, 1, 5) ~= "reef:"
end
if kena then
pcall(function() if mk.part then mk.part:Destroy() end end)
pcall(function() if mk.gui then mk.gui:Destroy() end end)
pcall(function() if mk.hl then mk.hl:Destroy() end end)
IKAN.marks[k] = nil
end
end
end
function IKAN.tanda(key, nama, pos, d, peran, inst)
local mk = IKAN.marks[key]
if not mk then
local part = Instance.new("Part")
part.Name = "IkanTanda"
part.Anchored = true
part.CanCollide = false
part.CanQuery = false
part.CanTouch = false
part.Size = Vector3.new(1, 1, 1)
part.Transparency = 1
part.Parent = IKAN.board
local gui = Instance.new("BillboardGui")
gui.Size = UDim2.fromOffset(210, 36)
gui.AlwaysOnTop = true
gui.MaxDistance = math.huge
gui.Adornee = part
gui.Parent = IKAN.board
local lbl = Instance.new("TextLabel")
lbl.Size = UDim2.new(1, 0, 0, 18)
lbl.BackgroundTransparency = 1
lbl.Font = Enum.Font.GothamBold
lbl.TextSize = 13
lbl.TextXAlignment = Enum.TextXAlignment.Center
lbl.TextStrokeTransparency = 0
lbl.Parent = gui
local lbl2 = Instance.new("TextLabel")
lbl2.Size = UDim2.new(1, 0, 0, 14)
lbl2.Position = UDim2.fromOffset(0, 18)
lbl2.BackgroundTransparency = 1
lbl2.Font = Enum.Font.GothamBold
lbl2.TextSize = 12
lbl2.TextXAlignment = Enum.TextXAlignment.Center
lbl2.TextStrokeTransparency = 0
lbl2.Parent = gui
mk = { part = part, gui = gui, lbl = lbl, lbl2 = lbl2 }
IKAN.marks[key] = mk
end
pcall(function() mk.part.Position = pos end)
local warna = AUX.ESP_COLOR.ikan
if peran == "boss" then warna = AUX.ESP_COLOR.boss
elseif peran == "terumbu" then warna = AUX.ESP_COLOR.terumbu end
mk.lbl.TextColor3 = warna
mk.lbl.Text = nama
if mk.lbl2 then
mk.lbl2.TextColor3 = warna
mk.lbl2.Text = string.format("[%d studs]", math.floor(d))
end
if typeof(inst) == "Instance" and inst.Parent then
local liveP = AUX.partOf(inst)
if liveP then
if mk.gui.Adornee ~= liveP then mk.gui.Adornee = liveP end
elseif mk.gui.Adornee ~= mk.part then
mk.gui.Adornee = mk.part
end
if not mk.hl or not mk.hl.Parent then
local hl = Instance.new("Highlight")
hl.FillTransparency = 0.25
hl.OutlineTransparency = 0
hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
hl.Parent = IKAN.board
mk.hl = hl
end
mk.hl.FillColor = warna
mk.hl.OutlineColor = warna
if mk.hl.Adornee ~= inst then mk.hl.Adornee = inst end
else
if mk.gui.Adornee ~= mk.part then mk.gui.Adornee = mk.part end
if mk.hl then
pcall(function() mk.hl:Destroy() end)
mk.hl = nil
end
end
mk.seen = true
end
IKAN.hasil = {}
task.spawn(function()
while alive do
pcall(function()
if not S.FishESP then
if next(IKAN.marks) then IKAN.bersih() end
IKAN.ringkas = AUX.tr("finder mati")
return
end
if not IKAN.board or not IKAN.board.Parent then
IKAN.board = Instance.new("Folder")
IKAN.board.Name = "PotatoIkan"
tempel(IKAN.board)
end
IKAN.pasangPing()
local hp = hrp(); if not hp then return end
for k, mk in pairs(IKAN.marks) do
if string.sub(tostring(k), 1, 5) ~= "reef:" then mk.seen = false end
end
local out = {}
local mod = IKAN.cari()
if mod then
for id, e in pairs(mod.ById) do
if type(e) == "table" and type(e.name) == "string" then
local mdl = (typeof(e.model) == "Instance") and e.model or nil
if not mdl and typeof(e.rootAttach) == "Instance" then
mdl = e.rootAttach.Parent
end
local peran = IKAN.peran(e.name, mdl)
local tandaRare = IKAN.rare[id]
if tandaRare and (os.clock() - tandaRare.t) < 120 then
peran = "boss"
else
tandaRare = nil
end
local tampil = (IKAN.mode == "semua")
or (IKAN.mode == "boss" and peran == "boss")
or (IKAN.mode == "langka" and peran ~= "lain")
if tampil then
local pos = nil
local ra = e.rootAttach
if typeof(ra) == "Instance" and ra:IsA("BasePart") and ra.Parent then
pos = ra.Position
elseif typeof(e.targetCF) == "CFrame" then
pos = e.targetCF.Position
elseif typeof(e.model) == "Instance" and e.model.Parent then
pos = AUX.pivotOf(e.model)
end
if pos then
local d = (pos - hp.Position).Magnitude
if d <= IKAN.range then
out[#out+1] = { key = id,
nama = (tandaRare and tandaRare.nama)
or IKAN.alias[e.name] or e.name,
pos = pos, d = d, peran = peran,
inst = (mdl and mdl.Parent) and mdl or nil }
end
end
end
end
end
end
local lewati = {
Terrain = true, IslandContainer = true, IslandBases = true,
InlaidFloors = true, TiledWalls = true, Chests = true,
SimDots = true, BaubleBunches = true, ChristmasRegion = true,
CHRISTMAS = true, WorldBoundary = true, IslandsBuilding = true,
ChristmasArenas = true, Camera = true, WaterBricks = true,
WaterRenderExtend = true, SpawnIsland = true, Crafted = true,
["Light Prefabs"] = true, ["Accessory Storage"] = true,
}
local function periksaMahkota(m, wadah)
if not m:IsA("Model") then return end
if string.match(m.Name, "_CLIENT$") then return end
local mahkota = m:FindFirstChild("CrownUI", true)
local nama = nil
if mahkota then
local t = mahkota:FindFirstChildWhichIsA("TextLabel", true)
if t and t.Text ~= "" then nama = t.Text end
end
if not mahkota then return end
local p3 = AUX.pivotOf(m)
if not p3 then return end
local d3 = (p3 - hp.Position).Magnitude
if d3 > IKAN.range then return end
out[#out+1] = { key = m, nama = nama or IKAN.alias[m.Name] or m.Name,
pos = p3, d = d3, peran = "boss", inst = m }
return wadah
end
do
local sudahM = {}
for _, t in ipairs(out) do
if typeof(t.key) == "Instance" then sudahM[t.key] = true end
end
local wadah = { Workspace:FindFirstChild("CreatureContainer"),
Workspace:FindFirstChild("Creatures") }
for _, w in ipairs(wadah) do
if w then
for _, m in ipairs(w:GetChildren()) do
if not sudahM[m] then periksaMahkota(m, w.Name) end
end
end
end
for _, m in ipairs(Workspace:GetChildren()) do
if m:IsA("Model") and not lewati[m.Name] and not sudahM[m]
and #m:GetChildren() < 60
and not CS:HasTag(m, "Character") and not CS:HasTag(m, "Boat") then
periksaMahkota(m, "Workspace")
end
end
end
local cc2 = Workspace:FindFirstChild("CreatureContainer")
if cc2 then
local sudah = {}
for _, t in ipairs(out) do sudah[t.nama] = true end
for _, m in ipairs(cc2:GetChildren()) do
if m:IsA("Model") and not string.match(m.Name, "_CLIENT$") then
local peran2 = IKAN.peran(m.Name, m)
local tampil2 = (IKAN.mode == "semua")
or (IKAN.mode == "boss" and peran2 == "boss")
or (IKAN.mode == "langka" and peran2 ~= "lain")
if tampil2 and not sudah[m.Name] then
local p2 = AUX.pivotOf(m)
if p2 then
local d2 = (p2 - hp.Position).Magnitude
if d2 <= IKAN.range then
out[#out+1] = { key = m,
nama = IKAN.alias[m.Name] or m.Name,
pos = p2, d = d2, peran = peran2, inst = m }
end
end
end
end
end
end
for i = #IKAN.ping, 1, -1 do
local g = IKAN.ping[i]
local dPing = (g.pos - hp.Position).Magnitude
if dPing <= 150 then
local ada = false
for _, c in ipairs(out) do
if c.peran == "boss" and c.inst
and (c.pos - g.pos).Magnitude <= 250 then
ada = true
break
end
end
if ada then
g.kosong = nil
else
g.kosong = g.kosong or os.clock()
end
else
g.kosong = nil
end
if (os.clock() - g.t) > 900
or (g.kosong and (os.clock() - g.kosong) > 6) then
if g.kosong then
say("penanda %s dibuang, ikannya sudah tidak ada", g.nama)
end
table.remove(IKAN.ping, i)
else
out[#out+1] = { key = "ping" .. i, nama = "PING " .. g.nama,
pos = g.pos, d = (g.pos - hp.Position).Magnitude,
peran = "boss" }
end
end
table.sort(out, function(a, b) return a.d < b.d end)
IKAN.hasil = out
for i = 1, math.min(#out, 60) do
local t = out[i]
IKAN.tanda(t.key, t.nama, t.pos, t.d, t.peran, t.inst)
end
for k, mk in pairs(IKAN.marks) do
if string.sub(tostring(k), 1, 5) ~= "reef:" then
if mk.seen then mk.t = os.clock() end
if (os.clock() - (mk.t or 0)) > 2 then
pcall(function() if mk.part then mk.part:Destroy() end end)
pcall(function() if mk.gui then mk.gui:Destroy() end end)
pcall(function() if mk.hl then mk.hl:Destroy() end end)
IKAN.marks[k] = nil
end
end
end
if #out == 0 then
IKAN.ringkas = mod and AUX.tr("tidak ada yang cocok dalam jangkauan")
or "tabel CreatureClient tidak ketemu"
else
local bits = {}
for i = 1, math.min(#out, 6) do
bits[#bits+1] = string.format("  %s  %dm",
out[i].nama, math.floor(out[i].d))
end
IKAN.ringkas = string.format(AUX.tr("%d terlihat\n%s"), #out,
table.concat(bits, "\n"))
end
end)
task.wait(0.3)
end
end)
IKAN.reefRingkas = AUX.tr("esp terumbu mati")
IKAN.reefHasil = {}
AUX.jadwal("esp terumbu", 0.5, function()
if not S.ReefESP then
if next(IKAN.marks) then IKAN.bersih("reef:") end
IKAN.reefRingkas = AUX.tr("esp terumbu mati")
IKAN.reefHasil = {}
return
end
if not IKAN.board or not IKAN.board.Parent then
IKAN.board = Instance.new("Folder")
IKAN.board.Name = "PotatoIkan"
tempel(IKAN.board)
end
local hp = hrp()
if not hp then return end
local temu, ada = {}, {}
local okt, tagged = pcall(function() return CS:GetTagged("SwimHalo") end)
if okt and type(tagged) == "table" then
for _, m in ipairs(tagged) do
if m.Parent and not ada[m] then
ada[m] = true
temu[#temu+1] = m
end
end
end
local ic = Workspace:FindFirstChild("IslandContainer")
if ic then
for _, m in ipairs(ic:GetChildren()) do
if not ada[m] and m:IsA("Model") then
local oka, tipe = pcall(function() return m:GetAttribute("IslandType") end)
if oka and tipe == "Underwater" then
ada[m] = true
temu[#temu+1] = m
end
end
end
end
local p0 = hp.Position
local out = {}
for _, m in ipairs(temu) do
local okp, cf = pcall(function() return m:GetPivot() end)
if okp and cf then
local pos = cf.Position
local nama = m:GetAttribute("Template")
if type(nama) ~= "string" or #nama == 0 then nama = m.Name end
out[#out+1] = { nama = nama, pos = pos,
d = (pos - p0).Magnitude, inst = m }
end
end
table.sort(out, function(a, b) return a.d < b.d end)
local pakai = {}
for _, t in ipairs(out) do
local key = string.format("reef:%d,%d", math.floor(t.pos.X), math.floor(t.pos.Z))
pakai[key] = true
IKAN.tanda(key, "Terumbu " .. t.nama, t.pos, t.d, "terumbu", nil)
end
for k in pairs(IKAN.marks) do
local nk = tostring(k)
if string.sub(nk, 1, 5) == "reef:" and not pakai[nk] then
local mk = IKAN.marks[k]
pcall(function() if mk.part then mk.part:Destroy() end end)
pcall(function() if mk.gui then mk.gui:Destroy() end end)
pcall(function() if mk.hl then mk.hl:Destroy() end end)
IKAN.marks[k] = nil
end
end
IKAN.reefHasil = out
if #out == 0 then
IKAN.reefRingkas = AUX.tr("tidak ada terumbu yang terbaca")
else
local bits = {}
for i = 1, math.min(#out, 5) do
bits[#bits+1] = string.format("  %s  %dm",
out[i].nama, math.floor(out[i].d))
end
IKAN.reefRingkas = string.format(AUX.tr("%d terumbu\n%s"), #out,
table.concat(bits, "\n"))
end
end)
local Lighting = game:GetService("Lighting")
AUX.fogRestore = nil
do
local FOG_FAR = 1e6
local SISIR = 2        -- detik antar sisir ulang sasaran
local fogSaved = nil
local objSaved = {}    -- [instance] = { nama medan = nilai asli }
local guiSaved = {}    -- [instance] = Visible asli
local dibersih = {}    -- ParticleEmitter yang sudah di-Clear
local streamTold = false
local nextSisir = 0
local KATA = { "snow", "weather", "storm", "blizzard", "mist", "fog",
"rain", "ash", "wraith", "static", "vignette", "whiteout" }
local function cuacaish(o)
local ok, nama = pcall(function() return o:GetFullName() end)
if not ok then return false end
nama = string.lower(nama)
for _, k in ipairs(KATA) do
if string.find(nama, k, 1, true) then return true end
end
return false
end
local function ingat(o, medan)
if objSaved[o] then return false end
local s = {}
for _, k in ipairs(medan) do
local ok, v = pcall(function() return o[k] end)
if ok then s[k] = v end
end
objSaved[o] = s
return true
end
local MATI = { Atmosphere = { Density = 0, Haze = 0, Glare = 0 },
Clouds = { Cover = 0, Density = 0, Enabled = false },
Efek = { Enabled = false } }
local function medanOf(o)
if o:IsA("Atmosphere") then return { "Density", "Haze", "Glare" }, MATI.Atmosphere end
if o:IsA("Clouds") then return { "Cover", "Density", "Enabled" }, MATI.Clouds end
if o:IsA("ColorCorrectionEffect") or o:IsA("BlurEffect") or o:IsA("SunRaysEffect")
or o:IsA("DepthOfFieldEffect") or o:IsA("BloomEffect") then
return { "Enabled" }, MATI.Efek
end
if o:IsA("ParticleEmitter") or o:IsA("Smoke") then return { "Enabled" }, MATI.Efek end
return nil, nil
end
local function tambah(o)
if o == AUX.ccTerang then return end
local nama = nil
pcall(function() nama = o.Name end)
if nama == "ArchHubKecerahan" then return end
local medan = medanOf(o)
if medan then ingat(o, medan) end
end
local function fogCollect()
if not fogSaved then
fogSaved = { FogEnd = Lighting.FogEnd, FogStart = Lighting.FogStart }
end
for _, v in ipairs(Lighting:GetDescendants()) do tambah(v) end
local tr = Workspace:FindFirstChildOfClass("Terrain")
if tr then
for _, v in ipairs(tr:GetChildren()) do
if v:IsA("Clouds") then tambah(v) end
end
end
local cam = Workspace.CurrentCamera
if cam then
for _, v in ipairs(cam:GetDescendants()) do tambah(v) end
end
local hp = hrp()
if hp then
local p0 = hp.Position
for _, v in ipairs(Workspace:GetDescendants()) do
if (v:IsA("ParticleEmitter") or v:IsA("Smoke")) and not objSaved[v] then
local par = v.Parent
local pos = (par and par:IsA("BasePart")) and par.Position or nil
if pos and (pos - p0).Magnitude <= 500 and cuacaish(v) then
tambah(v)
end
end
end
end
local pg = LP:FindFirstChildOfClass("PlayerGui")
if pg then
for _, v in ipairs(pg:GetDescendants()) do
if (v:IsA("ImageLabel") or v:IsA("Frame")) and guiSaved[v] == nil then
local ok, sz = pcall(function() return v.Size end)
if ok and sz.X.Scale >= 0.9 and sz.Y.Scale >= 0.9 and cuacaish(v) then
local vis = true
pcall(function() vis = v.Visible end)
guiSaved[v] = vis
end
end
end
end
end
local function streamCheck()
if streamTold then return end
streamTold = true
local ok, on = pcall(function() return Workspace.StreamingEnabled end)
if ok and on then
local okr, r = pcall(function() return Workspace.StreamingTargetRadius end)
say("no fog aktif. game pakai streaming (radius %s), benda sangat jauh tetap belum dimuat",
okr and tostring(r) or "?")
else
say("no fog aktif")
end
end
local function fogApply()
if Lighting.FogStart ~= 0 then Lighting.FogStart = 0 end
if Lighting.FogEnd < FOG_FAR then Lighting.FogEnd = FOG_FAR end
for o in pairs(objSaved) do
if o.Parent then
local _, mati = medanOf(o)
if mati then
for k, v in pairs(mati) do
local ok, now = pcall(function() return o[k] end)
if ok and now ~= v then pcall(function() o[k] = v end) end
end
end
if not dibersih[o] and (o:IsA("ParticleEmitter") or o:IsA("Smoke")) then
dibersih[o] = true
pcall(function() o:Clear() end)
end
end
end
for o in pairs(guiSaved) do
if o.Parent then
local ok, vis = pcall(function() return o.Visible end)
if ok and vis then pcall(function() o.Visible = false end) end
end
end
end
AUX.fogRestore = function()
if fogSaved then
pcall(function()
Lighting.FogEnd = fogSaved.FogEnd
Lighting.FogStart = fogSaved.FogStart
end)
fogSaved = nil
end
for o, s in pairs(objSaved) do
pcall(function()
if o.Parent then
for k, v in pairs(s) do o[k] = v end
end
end)
objSaved[o] = nil
dibersih[o] = nil
end
for o, vis in pairs(guiSaved) do
pcall(function() if o.Parent then o.Visible = vis end end)
guiSaved[o] = nil
end
streamTold = false
nextSisir = 0
end
local wasOn = false
bind(RunS.Heartbeat, function()
if not alive then return end
if S.NoFog then
if not wasOn then streamCheck() end
wasOn = true
local t = os.clock()
if t >= nextSisir then
nextSisir = t + SISIR
pcall(fogCollect)
end
pcall(fogApply)
elseif wasOn then
wasOn = false
pcall(AUX.fogRestore)
end
end)
end
AUX.KECERAHAN = 1
AUX.ccTerang = nil
AUX.pajanAsli = nil
function AUX.terapKecerahan()
local v = tonumber(AUX.KECERAHAN) or 1
if v ~= v then v = 1 end
v = math.clamp(v, 0.2, 1.2)
AUX.KECERAHAN = v
if math.abs(v - 1) < 0.001 then
if AUX.ccTerang then
pcall(function() AUX.ccTerang:Destroy() end)
AUX.ccTerang = nil
end
if AUX.pajanAsli ~= nil then
pcall(function() Lighting.ExposureCompensation = AUX.pajanAsli end)
AUX.pajanAsli = nil
end
return
end
if AUX.pajanAsli == nil then
pcall(function() AUX.pajanAsli = Lighting.ExposureCompensation end)
end
pcall(function()
local mau = (AUX.pajanAsli or 0) + (v - 1) * 1.0
if Lighting.ExposureCompensation ~= mau then
Lighting.ExposureCompensation = mau
end
end)
if not AUX.ccTerang or AUX.ccTerang.Parent ~= Lighting then
local ok, cc = pcall(function()
local c = Instance.new("ColorCorrectionEffect")
c.Name = "ArchHubKecerahan"
c.Parent = Lighting
return c
end)
if not ok or not cc then return end
AUX.ccTerang = cc
end
local cc = AUX.ccTerang
pcall(function()
cc.Enabled = true
cc.Saturation = 0
if v < 1 then
cc.TintColor = Color3.new(v, v, v)
cc.Brightness = 0
else
cc.TintColor = Color3.new(1, 1, 1)
cc.Brightness = (v - 1) * 0.5
end
end)
end
function AUX.lepasKecerahan()
if AUX.ccTerang then
pcall(function() AUX.ccTerang:Destroy() end)
AUX.ccTerang = nil
end
if AUX.pajanAsli ~= nil then
pcall(function() Lighting.ExposureCompensation = AUX.pajanAsli end)
AUX.pajanAsli = nil
end
end
function AUX.kecerahanSehat()
local v = tonumber(AUX.KECERAHAN) or 1
if math.abs(v - 1) < 0.001 then
return AUX.ccTerang == nil
end
local cc = AUX.ccTerang
if not cc then return false end
local ok, sehat = pcall(function()
if cc.Parent ~= Lighting then return false end
if cc.Enabled ~= true then return false end
if v < 1 then
return math.abs(cc.TintColor.R - v) < 0.01 and cc.Brightness == 0
end
return math.abs(cc.Brightness - (v - 1) * 0.5) < 0.01
end)
if not (ok and sehat == true) then return false end
if AUX.pajanAsli ~= nil then
local okp, sama = pcall(function()
return math.abs(Lighting.ExposureCompensation
- (AUX.pajanAsli + (v - 1))) < 0.01
end)
if not okp or sama ~= true then return false end
end
return true
end
AUX.jadwal("kecerahan", 0.25, function()
if not AUX.kecerahanSehat() then AUX.terapKecerahan() end
end)
AUX.AMB_LIFT = Color3.fromRGB(150, 150, 150)
AUX.shadowSaved = nil
function AUX.ambLift()
local v = tonumber(AUX.KECERAHAN) or 1
if v ~= v then v = 1 end
v = math.clamp(v, 0.2, 1.2)
v = math.min(v, 1)
local a = math.clamp(math.floor(150 * v + 0.5), 0, 255)
return Color3.fromRGB(a, a, a), v
end
function AUX.shadowApply()
if not AUX.shadowSaved then
AUX.shadowSaved = {
GlobalShadows          = Lighting.GlobalShadows,
Ambient                = Lighting.Ambient,
OutdoorAmbient         = Lighting.OutdoorAmbient,
Brightness             = Lighting.Brightness,
EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
}
end
local amb, v = AUX.ambLift()
if Lighting.GlobalShadows then Lighting.GlobalShadows = false end
if Lighting.Ambient ~= amb then Lighting.Ambient = amb end
if Lighting.OutdoorAmbient ~= amb then Lighting.OutdoorAmbient = amb end
if Lighting.Brightness < 2 * v then Lighting.Brightness = 2 * v end
if Lighting.EnvironmentDiffuseScale < 1 then Lighting.EnvironmentDiffuseScale = 1 end
end
function AUX.shadowRestore()
if not AUX.shadowSaved then return end
local old = AUX.shadowSaved
AUX.shadowSaved = nil
pcall(function()
Lighting.GlobalShadows           = old.GlobalShadows
Lighting.Ambient                 = old.Ambient
Lighting.OutdoorAmbient          = old.OutdoorAmbient
Lighting.Brightness              = old.Brightness
Lighting.EnvironmentDiffuseScale = old.EnvironmentDiffuseScale
end)
end
task.spawn(function()
local wasOn = false
while alive do
pcall(function()
if S.NoShadow or (S.AntiLag and S.AutoShot) then
wasOn = true
AUX.shadowApply()
elseif wasOn then
wasOn = false
AUX.shadowRestore()
end
end)
task.wait(0.5)
end
end)
local SHOOT_RANGE = 250     -- jarak maksimum pencarian musuh
local SHOOT_GAP   = 0.1     -- jeda antar siklus; tick server sekitar 0,1 detik
local AUTO_EQUIP  = false   -- kalau true, senjata di Backpack dipegang otomatis
local MAX_TARGETS = 1       -- berapa musuh ditembak dalam satu siklus
local SHOTS_PER   = 1       -- berapa paket dikirim ke tiap musuh per siklus
local SHOT_MODE   = "serbu" -- serbu | pintar | sapu
local ROTASI_GUN  = true    -- jatah dihitung per senjata, jadi senjata diganti
local LAST_HIT    = true    -- musuh sekarat hanya boleh ditutup senjata pamungkas
local FINISH_NAMA = "Sniper"
local SNIPE_HP    = 0       -- persen HP penyerahan ke sniper, 0 berarti sekali tembak mati
local gunIdx      = 0       -- penunjuk rotasi senjata, berputar tiap siklus -- nama senjata pamungkas, dicocokkan sebagian
local dmgMaksLain = 0       -- damage terbesar yang pernah terukur dari senjata
local dmgPamungkas = 0      -- damage terbesar satu paket senjata pamungkas. Kalau
local killPamungkas = 0     -- musuh yang mati saat senjata pamungkas dipegang
local lajuOk = 0            -- paket lolos per detik, dari jendela laporan terakhir
local dmgAwal = nil         -- attribute Damage senjata pamungkas saat script mulai.
local ROT_AMBANG  = 1       -- berapa penolakan beruntun sebelum senjata diganti.
local DMG_EST     = 70      -- perkiraan damage per paket, dikoreksi sendiri
local AMMO_PATOK  = 999     -- stok peluru yang dipatok saat Exploit Weapon menyala
local rotasi      = 0       -- penggeser urutan target antar siklus
local tolakRun = 0          -- penolakan beruntun, pemicu ganti senjata
local tembakAkhir = 0       -- kapan terakhir kali benar-benar menembak
local dmgAkum  = 0          -- total penurunan HP musuh dalam jendela laporan
local pktAkum  = 0          -- paket yang lolos dalam jendela yang sama
local hpLalu   = {}         -- HP musuh pada pengukuran sebelumnya
local function gunOf(parent)
if not parent then return nil end
for _, t in ipairs(parent:GetChildren()) do
if t:IsA("Tool") and t:GetAttribute("IsGun") == true and t:FindFirstChild("Handle") then
return t
end
end
return nil
end
local function pickGun()
local c = char(); if not c then return nil end
local g = gunOf(c)
if g then return g end
if not AUTO_EQUIP then
if not AUX.gunDiTas then
local bpc = LP:FindFirstChildOfClass("Backpack")
if gunOf(bpc) then
AUX.gunDiTas = true
say("senjata ada di Backpack, pegang dulu supaya auto shot jalan")
end
end
return nil
end
local bp = LP:FindFirstChildOfClass("Backpack")
local b = gunOf(bp)
if b then
local h = hum()
if h then
equipKita, toolKita = os.clock(), b
pcall(function() h:EquipTool(b) end)
end
task.wait(0.25)
return gunOf(char())
end
return nil
end
local function daftarGun()
local out = {}
local c = char()
if c then
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") and t:GetAttribute("IsGun") == true and t:FindFirstChild("Handle") then
out[#out+1] = t
end
end
end
local bp = LP:FindFirstChildOfClass("Backpack")
if bp then
for _, t in ipairs(bp:GetChildren()) do
if t:IsA("Tool") and t:GetAttribute("IsGun") == true and t:FindFirstChild("Handle") then
out[#out+1] = t
end
end
end
table.sort(out, function(a, b)
return (tonumber(a:GetAttribute("Damage")) or 0) > (tonumber(b:GetAttribute("Damage")) or 0)
end)
return out
end
function AUX.gantiGun(sekarang, hindari)
local list = daftarGun()
if #list < 2 then return nil end
local h = hum(); if not h then return nil end
for _, t in ipairs(list) do
if t ~= sekarang and t ~= hindari then
equipKita, toolKita = os.clock(), t
pcall(function() h:EquipTool(t) end)
return t
end
end
return nil
end
local function finishGun()
local list = daftarGun()
local cari = string.lower(FINISH_NAMA)
for _, t in ipairs(list) do
if string.find(string.lower(t.Name), cari, 1, true) then return t end
end
return list[1]
end
function AUX.dmgOf(t)
return (tonumber(t and t:GetAttribute("Damage")) or 0) * 0.78
end
local function pakaiTool(t)
if not t then return nil end
if t.Parent == char() then return t end
local h = hum(); if not h then return nil end
equipKita, toolKita = os.clock(), t
pcall(function() h:EquipTool(t) end)
return t
end
function pantauTangan(c)
if not c then return end
bind(c.ChildAdded, function(t)
if not t:IsA("Tool") then return end
if t == toolKita and (os.clock() - equipKita) < 1 then return end
local f = finishGun()
tanganManual = not (f and t == f)
end)
bind(c.ChildRemoved, function(t)
if not t:IsA("Tool") then return end
if (os.clock() - equipKita) < 0.15 then return end
tanganManual = true
end)
end
bind(UIS.InputBegan, function(i)
if i.UserInputType ~= Enum.UserInputType.Keyboard then return end
local k = i.KeyCode
if k == Enum.KeyCode.One or k == Enum.KeyCode.Two or k == Enum.KeyCode.Three
or k == Enum.KeyCode.Four or k == Enum.KeyCode.Five or k == Enum.KeyCode.Six
or k == Enum.KeyCode.Seven or k == Enum.KeyCode.Eight or k == Enum.KeyCode.Nine
or k == Enum.KeyCode.Zero or k == Enum.KeyCode.Backquote then
tanganManual = true
end
end)
pantauTangan(char())
function AUX.gunBusy(tool)
return tool:GetAttribute("Reloading") == true or tool:GetAttribute("Firing") == true
end
function AUX.muzzlePos(tool)
if not tool then return nil, nil end
local h = tool:FindFirstChild("Handle"); if not h then return nil, nil end
local m = h:FindFirstChild("Muzzle")
if m then
if m:IsA("Attachment") then return h, m.WorldPosition end
if m:IsA("BasePart") then return h, m.Position end
end
return h, h.Position
end
local function aimPart(m)
return m:FindFirstChild("Hitbox")
or m:FindFirstChild("Root")
or m:FindFirstChild("HumanoidRootPart")
or m:FindFirstChild("Torso")
or AUX.partOf(m)
end
local function hpOf(m)
local h = m:FindFirstChildOfClass("Humanoid")
if h then return h.Health, h.MaxHealth end
local hv = m:FindFirstChild("Health")
if hv and (hv:IsA("NumberValue") or hv:IsA("IntValue")) then
return hv.Value, (tonumber(hv:GetAttribute("Max")) or hv.Value)
end
return nil, nil
end
local function hidupkah(m)
if not (m and m.Parent) then return false end
local h = hpOf(m)
return h ~= nil and h > 0
end
local function hitungMusuh()
local out = {}
local hp = hrp(); if not hp then return out end
local cc = Workspace:FindFirstChild("CreatureContainer"); if not cc then return out end
local asal = hp.Position
local batas2 = SHOOT_RANGE * SHOOT_RANGE
local pokok, calon = {}, {}
for _, m in ipairs(cc:GetChildren()) do
if m:IsA("Model") then
local h, hmax = hpOf(m)
local p = aimPart(m)
if h and h > 0 and p then
local dasar = string.match(m.Name, "^(.-)_CLIENT$")
local pos = p.Position
calon[#calon+1] = { inst = m, pos = pos, hp = h, mx = hmax,
kembar = (dasar ~= nil), dasar = dasar or m.Name }
if not dasar then
local daftar = pokok[m.Name]
if not daftar then daftar = {}; pokok[m.Name] = daftar end
daftar[#daftar+1] = pos
end
end
end
end
for _, e in ipairs(calon) do
local lewati = false
if e.kembar then
local daftar = pokok[e.dasar]
if daftar then
local ep = e.pos
for _, pos in ipairs(daftar) do
local dx, dy, dz = pos.X - ep.X, pos.Y - ep.Y, pos.Z - ep.Z
if dx * dx + dy * dy + dz * dz <= 196 then lewati = true break end
end
end
end
if not lewati then
local dx, dy, dz = e.pos.X - asal.X, e.pos.Y - asal.Y, e.pos.Z - asal.Z
local d2 = dx * dx + dy * dy + dz * dz
if d2 <= batas2 then
out[#out+1] = { inst = e.inst, d2 = d2, d = 0, hp = e.hp, mx = e.mx }
end
end
end
table.sort(out, function(a, b) return a.d2 < b.d2 end)
for _, e in ipairs(out) do e.d = math.sqrt(e.d2) end
return out
end
local function enemyList()
if not S.AntiLag then return hitungMusuh() end
local now = os.clock()
if ALAG.el and (now - ALAG.elT) < 0.08 then return ALAG.el end
ALAG.elT = now
ALAG.el = hitungMusuh()
return ALAG.el
end
function AUX.pilihTarget(list, paket)
local batas = math.max(1, math.floor(MAX_TARGETS))
paket = math.max(1, paket or 1)
if SHOT_MODE == "serbu" then
return { list[1].inst }, 1
end
if SHOT_MODE == "sapu" then
local out = {}
for i = 1, math.min(batas, #list) do out[#out+1] = list[i].inst end
return out, #out
end
local lemah = {}
for _, e in ipairs(list) do lemah[#lemah+1] = e end
table.sort(lemah, function(a, b) return a.hp < b.hp end)
local jatah = DMG_EST * paket
local terbaik = 1
for n = 1, math.min(batas, #lemah) do
if lemah[n].hp <= (jatah / n) then terbaik = n end
end
local out = {}
for i = 1, terbaik do out[#out+1] = lemah[i].inst end
return out, terbaik
end
function AUX.nearestEnemy()
local list = enemyList()
local first = list[1]
if not first then return nil end
return first.inst, first.d
end
local AIM_MODE = "target"
local function shootMany(tool, targets)
local handle, from = AUX.muzzlePos(tool)
if not handle or not from then return false, nil, 0 end
local cfs = {}
for _, target in ipairs(targets) do
local p = aimPart(target)
if p then
local to = p.Position
local delta = to - from
if delta.Magnitude >= 0.1 then
if AIM_MODE == "moncong" then
cfs[#cfs+1] = CFrame.lookAt(from, to)
else
cfs[#cfs+1] = CFrame.lookAt(to, to + delta.Unit)
end
end
end
end
if #cfs == 0 then return false, nil, 0 end
local ok, res = invoke("ToolReplicator", "Gun", "Shoot", handle, cfs)
return ok, res, #cfs
end
local function shootAt(tool, target)
if not (tool and target) then return false, nil end
local ok, res = shootMany(tool, { target })
return ok, res
end
local function bacaBalasan(res)
if res == false then return "tolak" end
return "terima"
end
local function ammoInfo(tool)
tool = tool or gunOf(char())
if not tool then return "-", nil end
local mag, ammo
local cg = tool:GetAttribute("ClassGrant")
if type(cg) == "string" then mag = LP:GetAttribute(cg .. "Mag") end
local at = tool:GetAttribute("AmmoType")
if type(at) == "string" then ammo = LP:GetAttribute(at .. "Ammo") end
return string.format("%s/%s",
tonumber(mag) and tostring(math.floor(mag)) or "?",
tonumber(ammo) and tostring(math.floor(ammo)) or "?"), tonumber(mag)
end
local function testShot()
local tool = pickGun()
if not tool then return "pegang dulu senjata ber-IsGun" end
if not network() then return "network tidak ketemu" end
local target, d = AUX.nearestEnemy()
if not target then return "tidak ada musuh dalam " .. SHOOT_RANGE .. " studs" end
local before = hpOf(target) or 0
local ok, res = shootAt(tool, target)
if not ok then return "gagal kirim" end
local jenis = bacaBalasan(res)
stats.shots = stats.shots + 1
if jenis == "tolak" then
return string.format(AUX.tr("DITOLAK server, magasin %s"), (select(1, ammoInfo(tool))))
end
if type(res) == "string" then
return string.format(AUX.tr("server membalas %q, bukan konfirmasi kena"), res)
end
task.wait(0.5)
local after = (target.Parent and hpOf(target)) or 0
if after < before then
return string.format(AUX.tr("KENA %s, HP %.1f -> %.1f (jarak %.0f)"), target.Name, before, after, d)
end
return string.format("diterima tapi HP %s tidak turun (jarak %.0f)", target.Name, d)
end
AUX.jadwal("exploit weapon", 0.1, function()
if not S.ExploitWeapon then return end
local c = char(); if not c then return end
local daftar = {}
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") then daftar[#daftar+1] = t end
end
local bp = LP:FindFirstChildOfClass("Backpack")
if bp then
for _, t in ipairs(bp:GetChildren()) do
if t:IsA("Tool") then daftar[#daftar+1] = t end
end
end
for _, t in ipairs(daftar) do
if t:GetAttribute("Reloading") == true then t:SetAttribute("Reloading", false) end
if t:GetAttribute("Firing") == true then t:SetAttribute("Firing", false) end
if t:GetAttribute("CanFire") == false then t:SetAttribute("CanFire", true) end
local at = t:GetAttribute("AmmoType")
if type(at) == "string" then
local kunci = at .. "Ammo"
if (tonumber(LP:GetAttribute(kunci)) or 0) < AMMO_PATOK then
LP:SetAttribute(kunci, AMMO_PATOK)
end
end
end
if (tonumber(LP:GetAttribute("Energy")) or 100) < 100 then
LP:SetAttribute("Energy", 100)
end
end)
do
local EQ_JEDA = 0.1     -- tunggu sebentar supaya server melihat tool terpasang
local EQ_MIN  = 0.15    -- jarak minimum antar tembakan pegangan
local terakhir = 0
local function picu(t)
if not (alive and S.AutoShot) then return end
if typeof(t) ~= "Instance" or not t:IsA("Tool") then return end
if t:GetAttribute("IsGun") ~= true then return end
local now = os.clock()
if now - terakhir < EQ_MIN then return end
terakhir = now
task.delay(EQ_JEDA, function()
if not (alive and S.AutoShot) then return end
if t.Parent ~= char() then return end
if not network() then return end
local list = enemyList()
if #list == 0 then return end
local inst = list[1].inst
if not hidupkah(inst) then return end
local ok2 = shootMany(t, { inst })
if ok2 then
stats.shots = stats.shots + 1
say("tembak saat pegang %s", t.Name)
end
end)
end
local function pasang(c)
if typeof(c) == "Instance" then bind(c.ChildAdded, picu) end
end
pasang(char())
bind(LP.CharacterAdded, function(c)
task.wait(0.3)
pasang(c)
end)
end
local DUNG = {}
local HID = {
healAt   = 60,
fishGap  = 0.7,     -- jeda antar lemparan
fishRange = 2,      -- permintaan 29 Desember: umpan jatuh dekat pemain
fishAcak = 0.2,     -- sebaran umpan, 0 sampai 1, dikali fishRange
eatMode  = "ambang",-- ambang | brutal
eatAt    = 80,      -- Food di bawah ini baru makan, untuk mode ambang
eatRange = 300,     -- permintaan pengguna, batas terukur sebelumnya 60
colRange = 15,      -- jangkauan Auto Collect
colArmorMin = "diamond",
boostLevel = "sedang",
tasRange = 2000,
tasJauhOk = nil,
antarKe = "mati",
antarJauh = true,
sackWood = true, sackMetal = true, sackGoo = true, sackFuel = false,
pintasan = true,
corruptTahap = "1",   -- tahap awal Corrupt Jalur Penuh -- ambang armor: auto, wooden, bronze, iron, warrior, diamond
airY     = 153.666, -- tinggi permukaan air, dipakai kalau tidak terdeteksi
}
local hidup = { lootDone = {}, eatBukan = {} }  -- lootDone dipakai barangDekat
local mouse = LP:GetMouse()
function AUX.heldNamed(nama)
local c = char(); if not c then return nil end
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") and string.find(string.lower(t.Name), string.lower(nama), 1, true) then
return t
end
end
return nil
end
local function toolNamed(nama)
local c = char()
if c then
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") and t.Name == nama then return t end
end
end
local bp = LP:FindFirstChildOfClass("Backpack")
if bp then
for _, t in ipairs(bp:GetChildren()) do
if t:IsA("Tool") and t.Name == nama then return t end
end
end
return nil
end
local function partUtama(m)
if m:IsA("BasePart") then return m end
for _, d in ipairs(m:GetDescendants()) do
if d:IsA("BasePart") then return d end
end
return nil
end
local function barangDekat(jarak, saring)
local hp = hrp(); if not hp then return {} end
local out = {}
local wadah = {}
local df = Workspace:FindFirstChild("DebrisField")
if df then wadah[#wadah+1] = df end
wadah[#wadah+1] = Workspace
for _, w in ipairs(wadah) do
if w then
for _, m in ipairs(w:GetChildren()) do
if string.match(m.Name, "^%d+$") and not hidup.lootDone[m] then
local part = partUtama(m)
if part then
local d = (part.Position - hp.Position).Magnitude
if d <= jarak and (not saring or saring(m, part)) then
out[#out+1] = { m = m, part = part, d = d }
end
end
end
end
end
if #out > 0 then break end
end
table.sort(out, function(a, b) return a.d < b.d end)
return out
end
local function titikAntar(pilih)
local hp = hrp()
if pilih == "pemain" then
if not hp then return nil end
return hp.Position + hp.CFrame.LookVector * 4
end
local si = Workspace:FindFirstChild("SpawnIsland")
if not si then return nil end
local b = nil
if pilih == "terdekat" then
local jarak = math.huge
for _, n in ipairs({ "Bonfire", "Grinder", "Campfire" }) do
local c = si:FindFirstChild(n)
local part = c and partUtama(c)
if part and hp then
local d = (part.Position - hp.Position).Magnitude
if d < jarak then b, jarak = c, d end
end
end
else
b = si:FindFirstChild((pilih == "grinder") and "Grinder" or "Bonfire")
end
b = b or si:FindFirstChild("Bonfire") or si:FindFirstChild("Grinder")
local part = b and partUtama(b)
if not part then return nil end
return part.Position + Vector3.new(0, part.Size.Y * 0.5 + 2, 0)
end
local function antarKe(part, sasaran)
if not (part and part.Parent and sasaran) then return false end
local ok, boleh = invoke("AttemptDrag", part)
if not (ok and boleh == true) then return false end
pcall(function()
part.CFrame = CFrame.new(sasaran)
part.AssemblyLinearVelocity = Vector3.new()
end)
task.wait(0.05)
AUX.lepas(part)
return true
end
task.spawn(function()
while alive do
AUX.awasi("auto heal", function()
if not S.AutoHeal then task.wait(0.4) return end
if not network() then task.wait(1) return end
local h = hum()
if not h or h.Health <= 0 then task.wait(0.5) return end
local persen = h.Health / math.max(h.MaxHealth, 1) * 100
if persen > HID.healAt then task.wait(0.2) return end
local bandage = toolNamed("Bandage")
if not bandage then
mode = "tidak ada Bandage"
say("auto heal: Bandage habis, HP %.0f persen", persen)
task.wait(1)
return
end
local semula = nil
local c = char()
if c then
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") and t ~= bandage then semula = t break end
end
end
pakaiTool(bandage)
task.wait(0.05)
mode = "heal"
for _ = 1, 6 do
if not S.AutoHeal then break end
if not (bandage and bandage.Parent) then break end
invoke("ToolReplicator", "Bandage", "Heal")
stats.heals = stats.heals + 1
task.wait(0.1)
local hh = hum()
if not hh or hh.Health <= 0 then break end
if (hh.Health / math.max(hh.MaxHealth, 1) * 100) > HID.healAt then
break
end
end
task.wait(0.1)
if semula and semula.Parent then pakaiTool(semula) end
task.wait(0.15)
end)
task.wait(0.1)
end
end)
function AUX.airLevel()
for _, n in ipairs({ "Ocean", "Water", "Sea", "WaterPlane" }) do
local v = Workspace:FindFirstChild(n, true)
if v and v:IsA("BasePart") then
return v.Position.Y + v.Size.Y * 0.5
end
end
return HID.airY
end
task.spawn(function()
while alive do
AUX.awasi("auto fishing", function()
if not S.AutoFish then task.wait(0.4) return end
if not network() then task.wait(1) return end
local hp = hrp(); if not hp then task.wait(0.5) return end
if not AUX.heldNamed("Fishing Rod") then
mode = "pegang Fishing Rod dulu"
task.wait(0.5)
return
end
local titik = mouse.Hit and mouse.Hit.Position or nil
if not titik then
local arah = hp.CFrame.LookVector
titik = hp.Position + Vector3.new(arah.X, 0, arah.Z).Unit * 6
end
titik = Vector3.new(titik.X, AUX.airLevel(), titik.Z)
local beda = titik - hp.Position
if beda.Magnitude > HID.fishRange then
titik = hp.Position + beda.Unit * HID.fishRange
beda = titik - hp.Position
end
if HID.fishAcak > 0 then
local r = HID.fishAcak * HID.fishRange
titik = titik + Vector3.new(
(math.random() * 2 - 1) * r, 0, (math.random() * 2 - 1) * r)
end
invoke("ToolReplicator", "Fishing Rod", "Cast")
task.wait(0.05)
local sudut = math.random() * math.pi * 2
local hadap = Vector3.new(math.cos(sudut), 0, math.sin(sudut))
invoke("ToolReplicator", "Fishing Rod", "FishPoof",
CFrame.lookAt(titik, titik + hadap))
stats.casts = stats.casts + 1
mode = "mancing"
task.wait(HID.fishGap)
end)
task.wait(0.05)
end
end)
task.spawn(function()
while alive do
AUX.awasi("auto eat", function()
if not S.AutoEat then task.wait(0.4) return end
if not network() then task.wait(1) return end
if not hrp() then task.wait(0.5) return end
local food = tonumber(att("Food")) or 100
if HID.eatMode == "ambang" and food >= HID.eatAt then task.wait(0.4) return end
local daftar = barangDekat(HID.eatRange, function(m)
return not hidup.eatBukan[m.Name]
end)
local n = 0
for _, b in ipairs(daftar) do
if not (alive and S.AutoEat) then break end
local sebelum = tonumber(att("Food")) or 0
fire("Eat", b.m.Name)
task.wait(0.25)
local sesudah = tonumber(att("Food")) or 0
if sesudah > sebelum + 0.5 then
stats.eats = stats.eats + 1
n = n + 1
elseif sebelum < 99 then
hidup.eatBukan[b.m.Name] = true
end
if HID.eatMode == "ambang"
and (tonumber(att("Food")) or 0) >= HID.eatAt then break end
if n >= 8 then break end
end
if n > 0 then mode = "makan " .. n end
task.wait(HID.eatMode == "brutal" and 0.1 or 0.4)
end)
task.wait(0.1)
end
end)
do
local KOL = {
amunisi  = "ColAmmo",
senjata  = "ColSenjata",
bahan    = "ColBahan",
armor    = "ColArmor",
lain     = "ColLain",
}
local KATA_ARMOR = {
"armour", "armor", "vest", "kevlar", "shield",
"legs", "leg", "pants", "greaves", "helmet", "helm",
"kaki", "celana", "baju", "zirah", "perisai",
}
local TINGKAT = {
wooden = 1, kayu = 1,
bronze = 2, perunggu = 2,
iron = 3, besi = 3,
warrior = 4, prajurit = 4, ksatria = 4,
diamond = 5, berlian = 5,
}
local URUT_TINGKAT = { "wooden", "bronze", "iron", "warrior", "diamond" }
local SLOT_ARMOR = { "Armor_Chest", "Armor_Legs" }
local MESH_TINGKAT = {}
local WARNA_TINGKAT = {}
local function kunciWarna(c)
return string.format("%d,%d,%d",
math.floor(c.R * 255 + 0.5),
math.floor(c.G * 255 + 0.5),
math.floor(c.B * 255 + 0.5))
end
local tingkatDikenal = {}
local function belajarArmor(m, tk)
if not tk then return end
local ok, ds = pcall(function() return m:GetDescendants() end)
if not ok then return end
local baru = false
for _, d in ipairs(ds) do
if d:IsA("MeshPart") then
if d.MeshId ~= "" and MESH_TINGKAT[d.MeshId] == nil then
MESH_TINGKAT[d.MeshId] = tk
baru = true
end
WARNA_TINGKAT[kunciWarna(d.Color)] = tk
end
end
if baru and not tingkatDikenal[tk] then
tingkatDikenal[tk] = true
say("armor dikenali: %s", URUT_TINGKAT[tk] or tostring(tk))
end
end
local function tingkatNama(txt)
local t = string.lower(tostring(txt or ""))
local best = nil
for kata, nilai in pairs(TINGKAT) do
if string.find(t, kata, 1, true) and (not best or nilai > best) then
best = nilai
end
end
return best
end
local function tingkatSlot(mdl)
local best = tingkatNama(mdl.Name)
local ok, ds = pcall(function() return mdl:GetDescendants() end)
if ok then
for _, d in ipairs(ds) do
local v = tingkatNama(d.Name)
if not v and d:IsA("MeshPart") then
v = MESH_TINGKAT[d.MeshId] or WARNA_TINGKAT[kunciWarna(d.Color)]
end
if v and (not best or v > best) then best = v end
end
end
return best
end
local function armorTerendah()
local c = char(); if not c then return nil end
local low = nil
for _, nama in ipairs(SLOT_ARMOR) do
local mdl = c:FindFirstChild(nama)
if not mdl then return 0 end
local v = tingkatSlot(mdl)
if v == nil then return nil end
if not low or v < low then low = v end
end
return low
end
local function atribOf(inst)
local ok, a = pcall(function() return inst:GetAttributes() end)
return ok and a or nil
end
local function tingkatBarang(m)
local a = atribOf(m)
if not a then return nil end
return tingkatNama(tostring(a.Item or "")) or tingkatNama(m.Name)
end
local function ambangTetap()
local pilih = HID.colArmorMin or "auto"
if pilih == "auto" then return nil end
return TINGKAT[pilih]
end
local colGagal = {}
local colNyala = false
local colArmorPakai = nil
local colArmorPesan = false
local colArmorJml = {}
local function jenisBarang(m)
local ok, a = pcall(function() return m:GetAttributes() end)
if not ok or type(a) ~= "table" then return nil end
if a.Food ~= nil then return nil end
local it = tostring(a.Item or "")
local itl = string.lower(it)
if a.Armor ~= nil or a.Defense ~= nil or a.ArmorType ~= nil then
return "armor"
end
for _, kata in ipairs(KATA_ARMOR) do
if string.find(itl, kata, 1, true) then return "armor" end
end
if tingkatNama(itl) then return "armor" end
if a.Resource ~= nil then return nil end
if a.AmmoType ~= nil then return "senjata" end
if a.Fuel ~= nil or a.BonfireFuel ~= nil then return "bahan" end
if a.Consumable ~= nil and string.find(it, "Ammo", 1, true) then
return "amunisi"
end
if a.Item ~= nil then return "lain" end
return nil
end
local colPromptT = {}
local PROMPT_TOLAK = {
"craft", "kerajinan", "bench", "workbench", "meja",
"shop", "toko", "store", "mukubu", "buy", "beli", "sell", "jual",
"aquarium", "akuarium", "upgrade", "tingkatkan",
"portal", "grotto", "enter", "masuk", "exit", "keluar", "leave",
"teleport",
}
local function promptBoleh(p)
if p.Name == "GatePrompt" then return false end
do
local ind = p.Parent
for _ = 1, 8 do
if not ind then break end
local n = ind.Name
if n == "Chests" or string.find(n, "ChestPuzzle", 1, true) then
return false
end
ind = ind.Parent
end
end
do
local ind = p.Parent
for _ = 1, 5 do
if not ind then break end
if string.find(ind.Name, "ConsolePuzzle", 1, true) then
return false
end
ind = ind.Parent
end
end
local aksi = string.lower(tostring(p.ActionText or ""))
local obj  = string.lower(tostring(p.ObjectText or ""))
if aksi == "gate" then return false end
local mdl = p:FindFirstAncestorOfClass("Model")
if mdl and CS:HasTag(mdl, "Gate") then return false end
local induk = string.lower(mdl and mdl.Name or "")
for _, kata in ipairs(PROMPT_TOLAK) do
if string.find(aksi, kata, 1, true)
or string.find(obj, kata, 1, true)
or string.find(induk, kata, 1, true) then
return false
end
end
return true
end
pcall(function()
local PPS = game:GetService("ProximityPromptService")
bind(PPS.PromptShown, function(p)
if not (S.AutoCollect and S.ColPrompt) then return end
if type(fireproximityprompt) ~= "function" then return end
local okGer, boleh = pcall(promptBoleh, p)
if not (okGer and boleh) then return end
local t = os.clock()
local n = 0
for _ in pairs(colPromptT) do n = n + 1 end
if n > 250 then colPromptT = {} end
if (colPromptT[p] or 0) > t - 1.5 then return end
colPromptT[p] = t
if pcall(fireproximityprompt, p) then
stats.loot = stats.loot + 1
mode = "collect E"
end
end)
end)
bind(LP.CharacterAdded, function()
colArmorPakai = nil
colArmorPesan = false
colArmorJml = {}
end)
task.spawn(function()
while alive do
AUX.awasi("auto collect", function()
if not S.AutoCollect then
colNyala = false
task.wait(0.4)
return
end
if not colNyala then
colNyala = true
colGagal = {}
colArmorPesan = false
end
if not network() then task.wait(1) return end
if not hrp() then task.wait(0.5) return end
local minTetap = S.ColArmorUp and ambangTetap() or nil
local pakaiKini = nil
if S.ColArmorUp and not minTetap then
pakaiKini = armorTerendah()
if colArmorPakai and (not pakaiKini or colArmorPakai > pakaiKini) then
pakaiKini = colArmorPakai
end
end
local daftar = barangDekat(HID.colRange, function(m)
if colGagal[m.Name] == true then return false end
local j = jenisBarang(m)
if j == nil or S[KOL[j]] ~= true then return false end
if j == "armor" then
belajarArmor(m, tingkatBarang(m))
end
if j == "armor" and S.ColArmorUp then
local baru = tingkatBarang(m)
if not baru then
if not colArmorPesan then
colArmorPesan = true
say("armor dilewati, tingkat tidak terbaca")
end
return false
end
if (colArmorJml[baru] or 0) >= 2 then return false end
if minTetap then
if baru < minTetap then return false end
else
if not pakaiKini then
if not colArmorPesan then
colArmorPesan = true
say("armor dilewati, pilih Armor Minimum")
end
return false
end
if baru <= pakaiKini then return false end
end
end
return true
end)
local n = 0
local armorAmbil = false
for _, b in ipairs(daftar) do
if not (alive and S.AutoCollect) then break end
local nama = b.m.Name
local jauh = (b.d or 0) > 15
local nilaiBaru = nil
if jenisBarang(b.m) == "armor" then
if armorAmbil then
continue
end
armorAmbil = true
nilaiBaru = tingkatBarang(b.m)
end
fire("Collect", nama)
n = n + 1
task.delay(1.2, function()
if b.m and b.m.Parent then
if not jauh then
colGagal[nama] = (colGagal[nama] == 1) and true or 1
end
else
stats.loot = stats.loot + 1
colGagal[nama] = nil
if nilaiBaru and (not colArmorPakai
or nilaiBaru > colArmorPakai) then
colArmorPakai = nilaiBaru
say("armor terpakai: %s",
URUT_TINGKAT[nilaiBaru] or tostring(nilaiBaru))
end
if nilaiBaru then
colArmorJml[nilaiBaru] =
(colArmorJml[nilaiBaru] or 0) + 1
end
end
end)
if n >= 12 then break end
task.wait(0.08)
end
if n > 0 then mode = "collect " .. n end
task.wait(n > 0 and 0.15 or 0.25)
end)
task.wait(0.05)
end
end)
end
do
local AR_WARNA = {
belum   = Color3.fromRGB(255, 170,  70),
selesai = Color3.fromRGB(120, 230, 140),
bahan   = Color3.fromRGB(150, 210, 255),
}
local arTanda = {}
local arHitung = {}
local AR_BUKAN_TUGAS = { ["enter"] = true, ["exit"] = true, ["leave"] = true }
local function arPromptSisa(a)
local n = 0
local ok, ds = pcall(function() return a:GetDescendants() end)
if not ok then return 0 end
for _, d in ipairs(ds) do
if d:IsA("ProximityPrompt") and d.Enabled then
local aksi = string.lower(tostring(d.ActionText or ""))
if not AR_BUKAN_TUGAS[aksi] then n = n + 1 end
end
end
return n
end
local function arBuang(inst)
local m = arTanda[inst]
if not m then return end
pcall(function() if m.gui then m.gui:Destroy() end end)
arTanda[inst] = nil
end
local function arBersih()
for inst in pairs(arTanda) do arBuang(inst) end
end
local function arPasang(inst, nama, baris2, warna)
local m = arTanda[inst]
if not m then
local part = AUX.partOf(inst)
if not part then return end
local gui = Instance.new("BillboardGui")
gui.Size = UDim2.fromOffset(220, 36)
gui.StudsOffset = Vector3.new(0, 3, 0)
gui.AlwaysOnTop = true
gui.MaxDistance = math.huge
gui.Adornee = part
gui.Parent = espBoard
local a = Instance.new("TextLabel")
a.Size = UDim2.new(1, 0, 0, 18)
a.BackgroundTransparency = 1
a.Font = Enum.Font.GothamBold
a.TextSize = 13
a.TextXAlignment = Enum.TextXAlignment.Center
a.TextStrokeTransparency = 0
a.Parent = gui
local b = Instance.new("TextLabel")
b.Size = UDim2.new(1, 0, 0, 14)
b.Position = UDim2.fromOffset(0, 18)
b.BackgroundTransparency = 1
b.Font = Enum.Font.GothamBold
b.TextSize = 12
b.TextXAlignment = Enum.TextXAlignment.Center
b.TextStrokeTransparency = 0
b.Parent = gui
m = { gui = gui, lbl = a, lbl2 = b }
arTanda[inst] = m
end
m.seen = true
m.t = os.clock()
m.lbl.Text = nama
m.lbl.TextColor3 = warna
m.lbl2.Text = baris2
m.lbl2.TextColor3 = warna
end
task.spawn(function()
while alive do
AUX.awasi("esp arena", function()
if not S.ArenaESP then
if next(arTanda) then arBersih() end
task.wait(0.6)
return
end
local hp = hrp()
if not hp then task.wait(0.5) return end
for _, m in pairs(arTanda) do m.seen = false end
local kiniJam = os.clock()
local arena = {}
local folder = Workspace:FindFirstChild("ChristmasArenas")
if folder then
for _, a in ipairs(folder:GetChildren()) do
if a:IsA("Model") then
local pos = AUX.pivotOf(a)
if pos then arena[#arena+1] = { a = a, pos = pos } end
end
end
end
local bahanArena = {}
for _, v in ipairs(CS:GetTagged("Interactable")) do
if v:IsDescendantOf(Workspace)
and v:GetAttribute("ChristmasArenaItem") == true then
local pos = AUX.pivotOf(v)
if pos then
local d = (pos - hp.Position).Magnitude
if d <= 1500 then
arPasang(v,
tostring(v:GetAttribute("Item") or v.Name),
string.format("[%d studs]", math.floor(d)),
AR_WARNA.bahan)
end
local dekat, jd = nil, 500
for _, e in ipairs(arena) do
local dd = (pos - e.pos).Magnitude
if dd < jd then dekat, jd = e.a, dd end
end
if dekat then
bahanArena[dekat] = (bahanArena[dekat] or 0) + 1
end
end
end
end
for _, e in ipairs(arena) do
local a = e.a
local h = arHitung[a]
if not h or (kiniJam - h.t) > 2 then
h = { t = kiniJam, prompt = arPromptSisa(a) }
arHitung[a] = h
end
local sisa = h.prompt + (bahanArena[a] or 0)
local beres = (a:GetAttribute("Solved") == true) or (sisa == 0)
local d = (e.pos - hp.Position).Magnitude
arPasang(a,
tostring(a:GetAttribute("WinterRoom") or a.Name),
string.format("[%d studs]  %s", math.floor(d),
beres and "beres" or string.format("sisa %d", sisa)),
beres and AR_WARNA.selesai or AR_WARNA.belum)
end
local kini = os.clock()
for inst, m in pairs(arTanda) do
if not m.seen and (kini - (m.t or 0)) > 2 then
arBuang(inst)
end
end
end)
task.wait(0.5)
end
end)
end
do
local KOR_WARNA = {
[1] = Color3.fromRGB(255,  70,  70),
[2] = Color3.fromRGB(255, 225,  60),
[3] = Color3.fromRGB( 90, 255, 120),
[4] = Color3.fromRGB( 90, 150, 255),
}
local KOR_NAMA = { [1] = "merah", [2] = "kuning", [3] = "hijau", [4] = "biru" }
local korKonsol = {}
local korTanda = {}
local korPesan = ""
local korPapan = { konsol = "-", warna = "-", tekan = 0, total = 0,
gagal = "", ulang = 0, dobel = 0 }
local function korAkar()
local ic = Workspace:FindFirstChild("IslandContainer")
local cd = ic and ic:FindFirstChild("CorruptDungeon")
return cd
end
local function korMenu(p)
local scr = p:FindFirstChild("Screen")
local sg  = scr and scr:FindFirstChildWhichIsA("SurfaceGui")
return sg and sg:FindFirstChild("Menu")
end
local function korLihat(pr)
if not pr then return nil end
pcall(function()
if pr.RequiresLineOfSight then pr.RequiresLineOfSight = false end
end)
return pr
end
local function korGiliran(p)
local b = p:FindFirstChild("Buttons")
local b1 = b and b:FindFirstChild("1")
local pr = b1 and b1:FindFirstChildWhichIsA("ProximityPrompt", true)
return pr ~= nil and pr.Enabled == true
end
local function korPrompt(p, n)
local btns = p:FindFirstChild("Buttons")
local b = btns and btns:FindFirstChild(tostring(n))
return korLihat(b and b:FindFirstChildWhichIsA("ProximityPrompt", true))
end
local function korTekan(p, urut)
local jeda = math.clamp(3.5 / math.max(1, #urut), 0.18, 0.7)
korPapan.tekan = 0
korPapan.total = #urut
korPapan.ulang = 0
korPapan.dobel = 0
for _, n in ipairs(urut) do
if not S.AutoCorrupt then return false end
local pr = korPrompt(p, n)
if not pr then
korPesan = "prompt tombol " .. tostring(n)
.. " tidak ada, mendekatlah ke konsolnya"
return false
end
if type(fireproximityprompt) ~= "function" then
korPesan = "executor ini tidak punya fireproximityprompt"
return false
end
pcall(fireproximityprompt, pr)
korPapan.tekan = korPapan.tekan + 1
task.wait(jeda)
if not korGiliran(p) then return true end
end
return true
end
local function korDengar(p)
local k = korKonsol[p]
if not k then
k = { umpan = { 0, 0, 0, 0 }, urut = {}, benar = {}, akhir = 0,
sibuk = false, dengar = false, kirim = nil,
umum = false, umumAt = 0, hidup = os.clock(),
tebak = 0, pernahDekat = false,
mulai = {}, urutT = {} }
korKonsol[p] = k
end
if k.dengar then return k end
local menu = korMenu(p)
if not menu then return k end
for n = 1, 4 do
local sel = menu:FindFirstChild(tostring(n))
if sel and sel:IsA("GuiObject") then
bind(sel:GetPropertyChangedSignal("BackgroundTransparency"), function()
local tembus = sel.BackgroundTransparency
local kini = os.clock()
if tembus <= 0.2 then
if not k.mulai[n] then k.mulai[n] = kini end
return
end
if tembus <= 0.5 then return end
local mulaiNyala = k.mulai[n]
if not mulaiNyala then return end
k.mulai[n] = nil
local lama = kini - mulaiNyala
if k.umum then
if (kini - (k.umumAt or 0)) <= 4 then return end
k.umum = false
end
if lama < 0.3 and korGiliran(p) then
k.umpan[n] = (k.umpan[n] or 0) + 1
return
end
local og = sel:GetAttribute("OGColor")
if typeof(og) == "Color3" then
local c = sel.BackgroundColor3
local beda = math.abs(c.R - og.R) + math.abs(c.G - og.G)
+ math.abs(c.B - og.B)
if beda > 0.25 then return end
end
k.urut[#k.urut+1] = n
k.urutT[#k.urut] = kini
if #k.urut >= 4 then
local awalE = #k.urut - 3
local rentang = (k.urutT[#k.urut] or 0)
- (k.urutT[awalE] or 0)
local beda = {}
local unik = 0
for i = awalE, #k.urut do
local w = k.urut[i]
if not beda[w] then beda[w] = true unik = unik + 1 end
end
if rentang < 0.12 and unik == 4 then
for i = #k.urut, awalE, -1 do
k.urut[i] = nil
k.urutT[i] = nil
end
korPesan = "pengumuman babak, bukan peragaan"
return
end
end
k.akhir = kini
k.hidup = kini
korPesan = string.format("membaca urutan, %d warna", #k.urut)
local nama = {}
for _, j in ipairs(k.urut) do
nama[#nama+1] = KOR_NAMA[j] or j
end
korPapan.konsol = tostring(p.Name)
korPapan.warna = table.concat(nama, " ")
korPapan.total = #k.urut
korPapan.tekan = 0
end)
if n == 2 then
bind(sel:GetPropertyChangedSignal("BackgroundColor3"), function()
local c = sel.BackgroundColor3
local hijau = (c.G > 0.7 and c.R < 0.3)
local merah = (c.R > 0.7 and c.G < 0.3)
if not (hijau or merah) then
k.umum = false
return
end
k.umum = true
k.umumAt = os.clock()
k.urut = {}
k.urutT = {}
k.mulai = {}
k.akhir = 0
korPapan.warna = "-"
korPapan.total = 0
korPapan.tekan = 0
if hijau then
if k.kirim then
k.benar = k.kirim
k.kirim = nil
end
korPesan = string.format("benar, %d warna terkunci", #k.benar)
else
k.benar = {}
k.kirim = nil
korPesan = "salah, teka-tekinya mulai dari awal"
end
end)
end
end
end
k.dengar = true
return k
end
local function korPeriksa(p)
local k = korDengar(p)
if k.sibuk or #k.urut == 0 then return end
if not korGiliran(p) then return end
local urut = k.urut
k.urut = {}
k.urutT = {}
k.sibuk = true
local nama = {}
for _, n in ipairs(urut) do nama[#nama+1] = KOR_NAMA[n] or n end
korPesan = "menekan " .. table.concat(nama, ", ")
k.kirim = urut
k.hidup = os.clock()
task.spawn(function()
local ok = korTekan(p, urut)
if ok then
korPesan = "urutan dikirim, menunggu pengumuman"
end
k.urut = {}
k.akhir = 0
k.sibuk = false
end)
end
local KOR_DIAM = 14
task.spawn(function()
while alive do
task.wait(1)
if S.AutoCorrupt and korAkar() then
local hp = hrp()
for pk, k in pairs(korKonsol) do
if not pk:FindFirstChild("Buttons") then
korKonsol[pk] = nil
continue
end
local diam = os.clock() - (k.hidup or 0)
local nganggur = hp and pk and pk:IsDescendantOf(Workspace)
and not k.sibuk and #k.urut == 0
and k.pernahDekat == true
if nganggur and diam > 3 and diam <= KOR_DIAM then
korPesan = string.format(
"menunggu pengumuman, diam %d detik", math.floor(diam))
end
if nganggur and diam > KOR_DIAM then
local pv = AUX.pivotOf(pk)
if pv and (pv - hp.Position).Magnitude >= 55 then
korPesan = "peragaan diam, mendekati konsolnya dulu"
pcall(function()
warp(CFrame.new(pv + Vector3.new(0, 4, 6)))
end)
task.wait(0.8)
end
local pr = nil
for n = 1, 4 do
pr = korPrompt(pk, n)
if pr then break end
end
if pr and type(fireproximityprompt) == "function" then
korPesan = "peragaan diam " .. tostring(KOR_DIAM)
.. " detik, dipancing ulang"
pcall(fireproximityprompt, pr)
k.hidup = os.clock()
k.benar = {}
elseif not pr then
korKonsol[pk] = nil
end
end
end
elseif not korAkar() then
if next(korKonsol) then
for pk in pairs(korKonsol) do korKonsol[pk] = nil end
end
end
end
end)
local function korBuang(inst)
local m = korTanda[inst]
if not m then return end
pcall(function() if m.gui then m.gui:Destroy() end end)
korTanda[inst] = nil
end
local function korBersih()
for inst in pairs(korTanda) do korBuang(inst) end
end
local function korPasang(inst, baris1, baris2, warna)
local m = korTanda[inst]
if not m then
local part = AUX.partOf(inst)
if not part then return end
local gui = Instance.new("BillboardGui")
gui.Size = UDim2.fromOffset(240, 36)
gui.StudsOffset = Vector3.new(0, 3, 0)
gui.AlwaysOnTop = true
gui.MaxDistance = math.huge
gui.Adornee = part
gui.Parent = espBoard
local a = Instance.new("TextLabel")
a.Size = UDim2.new(1, 0, 0, 18)
a.BackgroundTransparency = 1
a.Font = Enum.Font.GothamBold
a.TextSize = 13
a.TextXAlignment = Enum.TextXAlignment.Center
a.TextStrokeTransparency = 0
a.Parent = gui
local b = Instance.new("TextLabel")
b.Size = UDim2.new(1, 0, 0, 14)
b.Position = UDim2.fromOffset(0, 18)
b.BackgroundTransparency = 1
b.Font = Enum.Font.GothamBold
b.TextSize = 12
b.TextXAlignment = Enum.TextXAlignment.Center
b.TextStrokeTransparency = 0
b.Parent = gui
m = { gui = gui, lbl = a, lbl2 = b }
korTanda[inst] = m
end
m.seen = true
m.t = os.clock()
m.lbl.Text = baris1
m.lbl.TextColor3 = warna
m.lbl2.Text = baris2
m.lbl2.TextColor3 = warna
end
local function korKg(lbl)
if not lbl then return nil end
local s = tostring(lbl.Text or "")
return tonumber(string.match(s, "(-?%d+)"))
end
local function korResep(sisa)
local berat = math.floor(sisa / 50); sisa = sisa - berat * 50
local sedang = math.floor(sisa / 10); sisa = sisa - sedang * 10
return berat, sedang, sisa
end
task.spawn(function()
while alive do
pcall(function()
if not (S.AutoCorrupt or S.CorruptESP) then
if next(korTanda) then korBersih() end
if korPesan ~= "" then korPesan = "" end
korPapan.konsol = "-"
korPapan.warna = "-"
korPapan.tekan = 0
korPapan.total = 0
task.wait(0.6)
return
end
local hp = hrp()
local cd = korAkar()
if not (hp and cd) then
if next(korTanda) then korBersih() end
korPesan = cd and "" or "belum di dungeon Corrupt"
task.wait(0.6)
return
end
local pz = cd:FindFirstChild("Puzzles")
if not pz then task.wait(0.6) return end
for _, m in pairs(korTanda) do m.seen = false end
if S.AutoCorrupt then
local adaDekat = false
for _, p in ipairs(pz:GetChildren()) do
if string.find(string.lower(p.Name), "console", 1, true) then
local menu = korMenu(p)
local part = menu
and p:FindFirstChildWhichIsA("BasePart", true)
if menu then korDengar(p) end
if part and (part.Position - hp.Position).Magnitude <= 60 then
adaDekat = true
local kk = korKonsol[p]
if kk then kk.pernahDekat = true end
korPeriksa(p)
end
end
end
if not adaDekat and korPesan == "" then
korPesan = "mendekatlah ke konsolnya"
end
end
if S.CorruptESP then
for _, p in ipairs(pz:GetChildren()) do
if string.find(string.lower(p.Name), "chest", 1, true) then
local ch = p:FindFirstChild("Chests")
for _, c in ipairs(ch and ch:GetChildren() or {}) do
if c:IsA("Model") then
local pos = AUX.pivotOf(c)
if pos and (pos - hp.Position).Magnitude <= 400 then
local isi = c:GetAttribute("ItemDrop")
local d = (pos - hp.Position).Magnitude
if isi then
korPasang(c, tostring(isi),
string.format("[%d studs]", math.floor(d)),
Color3.fromRGB(120, 230, 140))
else
korPasang(c, "kosong",
string.format("[%d studs]", math.floor(d)),
Color3.fromRGB(150, 150, 160))
end
end
end
end
end
end
local wp = pz:FindFirstChild("WeightPuzzle")
local disp = wp and wp:FindFirstChild("Display")
local sg = disp and disp:FindFirstChildWhichIsA("SurfaceGui")
if sg then
local minta = korKg(sg:FindFirstChild("Required"))
local kini2 = korKg(sg:FindFirstChild("Current")) or 0
if minta and minta > 0 then
local sisa = minta - kini2
local baris2
if sisa == 0 then
baris2 = "pas"
elseif sisa < 0 then
baris2 = string.format("kelebihan %d kg", -sisa)
else
local a, b, c = korResep(sisa)
baris2 = string.format("kurang %d kg = %d merah + %d hijau + %d biru",
sisa, a, b, c)
end
korPasang(disp, string.format("%d / %d kg", kini2, minta),
baris2,
(sisa == 0) and Color3.fromRGB(120, 230, 140)
or Color3.fromRGB(255, 170, 70))
end
end
end
local kini3 = os.clock()
for inst, m in pairs(korTanda) do
if not m.seen and (kini3 - (m.t or 0)) > 2 then korBuang(inst) end
end
end)
task.wait(S.AutoCorrupt and 0.06 or 0.4)
end
end)
DUNG.korPesan = function() return korPesan end
DUNG.korPapan = function() return korPapan end
end
do
local JA = {
batu = {
Vector3.new(3864.5, 1681.4, 1654.4),
Vector3.new(3948.6, 1680.7, 1614.4),
Vector3.new(4001.2, 1707.3, 1420.4),
Vector3.new(4019.7, 1732.6, 1264.1),
},
slot = {
Vector3.new(3332, 1712, 1507),
Vector3.new(3335, 1712, 1515),
Vector3.new(3338, 1711, 1521),
},
padBatre = Vector3.new(3336, 1702, 1512),
masuk   = Vector3.new(4107, 1682, 1907),
drum    = Vector3.new(3837, 1683, 1665),
jelly   = Vector3.new(3747, 1741, 1397),
kon1    = Vector3.new(3577, 1737, 1273),
peti    = Vector3.new(3403, 1705, 1492),
batre   = Vector3.new(3336, 1712, 1515),
kon2    = Vector3.new(3347, 1705, 1591),
minigun = Vector3.new(3534, 1682, 1944),
berat   = Vector3.new(3827, 1696, 2286),
kon3    = Vector3.new(3959, 1686, 1898),
boss    = Vector3.new(3536, 1696, 1587),
padBerat = Vector3.new(3827, 1698, 2285),
sisiBerat = Vector3.new(3841, 1698, 2284),
}
local jaTahap, jaPesan, jaLanjut, jaJalan = 0, "mati", false, false
local jaOn, jaSemiSelesai = false, false
local jaMatiSejak, jaPenuhSelesai = nil, false
local SIG = { warna = 0, puzzle = 0, ledak = 0, ledakPos = nil,
boss = 0, bossN = 0 }
local sigPasang = false
local function pesan(t)
jaPesan = t
say("corrupt: %s", t)
end
local function pasangSinyal()
if sigPasang then return true end
local n = network()
if not (n and typeof(rawget(n, "RE")) == "Instance") then return false end
sigPasang = true
bind(n.RE.OnClientEvent, function(...)
local p = table.pack(...)
local a = (type(p[1]) == "string") and p[1] or ""
local b = (type(p[2]) == "string") and (p[2]:gsub("^~s", "")) or ""
if a == "Audio" then
if b == "World_ColorPuzzleComplete" then
SIG.warna = os.clock()
elseif b == "UI_PuzzleComplete" then
SIG.puzzle = os.clock()
elseif b == "Object_GasIgnite" then
SIG.ledak = os.clock()
local s = (type(p[5]) == "string") and p[5] or ""
local x, y, z = string.match(s,
"~v(-?%d+%.?%d*),(-?%d+%.?%d*),(-?%d+%.?%d*)")
if x then
SIG.ledakPos = Vector3.new(tonumber(x), tonumber(y), tonumber(z))
end
end
elseif a == "SetBossHealthbar" then
SIG.boss = os.clock()
SIG.bossN = SIG.bossN + 1
elseif a == "ReplicateObject" and string.find(b, "Boss", 1, true) then
SIG.boss = os.clock()
end
end)
return true
end
local function akar()
local ic = Workspace:FindFirstChild("IslandContainer")
return ic and ic:FindFirstChild("CorruptDungeon")
end
local function pintuBuka(nama)
local cd = akar()
local d = cd and cd:FindFirstChild("Doors")
local pintu = d and d:FindFirstChild(nama)
if not pintu then return false end
local ok, nilai = pcall(function() return pintu:GetAttribute("Open") end)
return ok and nilai == true
end
local function keTitik(pos, tinggi)
return warp(CFrame.new(pos + Vector3.new(0, tinggi or 4, 0)))
end
local PINTU_REF = {
Console1Door = Vector3.new(3614, 1744, 1301),
MimicDoor    = Vector3.new(3558, 1745, 1342),
BatteryDoor  = Vector3.new(3388, 1713, 1566),
MinigunDoor  = Vector3.new(3382, 1713, 1648),
WeightDoor   = Vector3.new(3657, 1694, 2162),
Console2Door = Vector3.new(3912, 1694, 2078),
FinalDoor    = Vector3.new(3901, 1694, 1866),
BossDoor     = Vector3.new(3755, 1694, 1705),
}
local jaGeser, jaGeserT, jaDenahPesan = Vector3.new(), 0, false
local jaGeserAda = false
local jaPusatRef, jaPusatKini = Vector3.new(), Vector3.new()
local jaCos, jaSin = 1, 0
local function petakan(v)
local xr, zr = v.X - jaPusatRef.X, v.Z - jaPusatRef.Z
return Vector3.new(
jaPusatKini.X + (xr * jaCos + zr * jaSin),
jaPusatKini.Y + (v.Y - jaPusatRef.Y),
jaPusatKini.Z + (-xr * jaSin + zr * jaCos))
end
local function posOf(inst)
if not inst then return nil end
if inst:IsA("BasePart") then return inst.Position end
local ok, pv = pcall(function() return AUX.pivotOf(inst) end)
if ok and pv then return pv end
local b = inst:FindFirstChildWhichIsA("BasePart", true)
return b and b.Position or nil
end
local function hitungGeser()
if jaGeserAda and (os.clock() - jaGeserT) < 5 then return jaGeser end
local cd = akar()
local d = cd and cd:FindFirstChild("Doors")
if not d then return jaGeser end
local jml = 0
local pasang = {}
for nama, ref in pairs(PINTU_REF) do
local p = posOf(d:FindFirstChild(nama))
if p then
jml = jml + 1
pasang[#pasang+1] = { ref = ref, kini = p }
end
end
if jml == 0 then return jaGeser end
local pr, pk = Vector3.new(), Vector3.new()
for _, e in ipairs(pasang) do
pr = pr + e.ref
pk = pk + e.kini
end
pr = pr / jml
pk = pk / jml
local atas, bawah = 0, 0
for _, e in ipairs(pasang) do
local xr, zr = e.ref.X - pr.X, e.ref.Z - pr.Z
local xk, zk = e.kini.X - pk.X, e.kini.Z - pk.Z
atas = atas + (zr * xk - xr * zk)
bawah = bawah + (xr * xk + zr * zk)
end
local c, sn = 1, 0
if jml >= 2 and (atas * atas + bawah * bawah) > 1 then
local th = math.atan2(atas, bawah)
c, sn = math.cos(th), math.sin(th)
end
jaPusatRef, jaPusatKini, jaCos, jaSin = pr, pk, c, sn
jaGeser = pk - pr
jaGeserAda = true
jaGeserT = os.clock()
local jauh = 0
for _, e in ipairs(pasang) do
jauh = math.max(jauh, (petakan(e.ref) - e.kini).Magnitude)
end
if jauh > 30 and not jaDenahPesan then
jaDenahPesan = true
pesan(string.format(
"denah dungeon berbeda dari rekaman, selisih %d studs, titik tetap dipakai sebagai perkiraan",
math.floor(jauh)))
end
return jaGeser
end
local function TT(v)
hitungGeser()
if not jaGeserAda then return v end
return petakan(v)
end
local JANGKAR = {
masuk    = { "StartPoint", "EntrancePortal" },
drum     = { "GasDrumFloor", "Gas Dispenser", "GasButton" },
peti     = { "Containers" },
padBerat = { "WeightPad", "OGScaleSpot", "Platform_Weight" },
boss     = { "ArenaCenter", "WraithRing" },
}
local jangkarPos, jangkarT = {}, {}
local function titikJangkar(kunci)
local daftar = JANGKAR[kunci]
if not daftar then return nil end
local jam = os.clock()
if jangkarPos[kunci] and (jam - (jangkarT[kunci] or 0)) < 5 then
return jangkarPos[kunci]
end
local cd = akar()
if not cd then return jangkarPos[kunci] end
for _, nama in ipairs(daftar) do
local o = cd:FindFirstChild(nama, true)
local pos = posOf(o)
if pos then
jangkarPos[kunci] = pos
jangkarT[kunci] = jam
return pos
end
end
return jangkarPos[kunci]
end
local function TJ(kunci, v)
return titikJangkar(kunci) or TT(v)
end
local function titikMakhluk(kunci, cadangan, jauh)
local cc = Workspace:FindFirstChild("CreatureContainer")
local ketemu, jarak = nil, jauh or 1200
for _, c in ipairs(cc and cc:GetChildren() or {}) do
if string.find(string.lower(c.Name), kunci, 1, true) then
local h = c:FindFirstChildWhichIsA("Humanoid")
local pv = AUX.pivotOf(c)
if pv and (not h or h.Health > 0) then
local d = (pv - cadangan).Magnitude
if d < jarak then ketemu, jarak = pv, d end
end
end
end
return ketemu or cadangan
end
local function titikBatu()
local cd = akar()
local dw = cd and cd:FindFirstChild("DestructableWalls", true)
local out = {}
for _, d in ipairs(dw and dw:GetChildren() or {}) do
local pos = posOf(d)
if pos then out[#out+1] = pos end
end
if #out == 0 then return TTL(JA.batu) end
local asal = TJ("drum", JA.drum)
table.sort(out, function(a, b)
return (a - asal).Magnitude < (b - asal).Magnitude
end)
return out
end
local function TTL(list)
local out = {}
for i, v in ipairs(list) do out[i] = TT(v) end
return out
end
local function cariPuzzle(nama)
local cd = akar()
local pz = cd and cd:FindFirstChild("Puzzles")
return pz and pz:FindFirstChild(nama) or nil
end
local function titikKonsol(n)
local kon = cariPuzzle("ConsolePuzzle" .. n)
local cadangan = TT(n == 1 and JA.kon1 or (n == 2 and JA.kon2 or JA.kon3))
if not kon then return cadangan end
local btn = kon:FindFirstChild("Buttons")
if btn then
local t, jml = Vector3.new(), 0
for _, b in ipairs(btn:GetDescendants()) do
if b:IsA("BasePart") then
t = t + b.Position
jml = jml + 1
end
end
if jml > 0 then
return (t / jml) + Vector3.new(0, 2, 0)
end
end
local p = posOf(kon)
if not p then return cadangan end
return Vector3.new(p.X, p.Y - 2, p.Z)
end
local function slotBatre()
local cd = akar()
local out = {}
if cd then
for _, d in ipairs(cd:GetDescendants()) do
local nm = string.lower(d.Name)
if d:IsA("BasePart") and (string.find(nm, "slot", 1, true)
or string.find(nm, "batteryslot", 1, true)) then
out[#out+1] = d.Position
end
end
end
if #out >= 2 then
table.sort(out, function(a, b) return a.X < b.X end)
return out
end
return TTL(JA.slot)
end
local function titikPadBatre()
local sl = slotBatre()
if #sl == 0 then return TT(JA.padBatre) end  -- slotnya sendiri sudah benda
local t = Vector3.new()
for _, v in ipairs(sl) do t = t + v end
t = t / #sl
return Vector3.new(t.X, t.Y - 10, t.Z + 5)
end
local function titikPad()
local wp = cariPuzzle("WeightPuzzle")
if wp then
for _, d in ipairs(wp:GetDescendants()) do
if d:IsA("BasePart") and (d:GetAttribute("WeightRequired")
or string.lower(d.Name) == "pad") then
return d.Position + Vector3.new(0, 2, 0)
end
end
end
return TJ("padBerat", JA.padBerat)
end
local function titikSisi()
return titikPad() + Vector3.new(14, 0, -2)
end
local function titikBoss()
local cd = akar()
local p = posOf(cd and cd:FindFirstChild("BossPortalExit"))
if p then return p + Vector3.new(0, 4, 0) end
local hidup = titikMakhluk("corruptboss", TJ("boss", JA.boss), 400)
if hidup then return hidup + Vector3.new(0, 4, 0) end
return TJ("boss", JA.boss) + Vector3.new(0, 4, 0)
end
local function tunggu(batas, syarat)
local mulai = os.clock()
while jaOn and (os.clock() - mulai) < batas do
if jaLanjut then jaLanjut = false return "ditekan" end
local ok, jadi = pcall(syarat)
if ok and jadi then return "beres" end
task.wait(0.2)
end
if not jaOn then return "berhenti" end
return "waktu habis"
end
local function tungguTanda(kunci, batas, nama)
pasangSinyal()
local awal = SIG[kunci]
pesan(nama .. ", menunggu tanda dari server")
local sebab = tunggu(batas, function() return SIG[kunci] > awal end)
pesan(nama .. ": " .. sebab)
return sebab
end
local function tungguPintu(nama, kunci, batas, label)
pasangSinyal()
local awal = SIG[kunci] or 0
if pintuBuka(nama) then
pesan(label .. ": pintunya sudah terbuka")
return "beres"
end
pesan(label .. ", menunggu " .. nama .. " terbuka")
local sebab = tunggu(batas, function()
return pintuBuka(nama) or (SIG[kunci] or 0) > awal
end)
pesan(label .. ": " .. sebab)
return sebab
end
local function promptDi(inst)
if not inst then return nil end
local ok, pr = pcall(function()
return inst:FindFirstChildWhichIsA("ProximityPrompt", true)
end)
return (ok and pr) or nil
end
local function picu(pr)
if not (pr and type(fireproximityprompt) == "function") then return false end
return (pcall(fireproximityprompt, pr))
end
local function musuhSisa(pos, jangkauan)
local n = 0
local cc = Workspace:FindFirstChild("CreatureContainer")
for _, c in ipairs(cc and cc:GetChildren() or {}) do
local nm = string.lower(c.Name)
if string.find(nm, "corrupt", 1, true)
or string.find(nm, "jelly", 1, true) then
local p = AUX.pivotOf(c)
local h = c:FindFirstChildWhichIsA("Humanoid")
if p and (p - pos).Magnitude <= jangkauan
and (not h or h.Health > 0) then
n = n + 1
end
end
end
return n
end
local function musuhDekat(pos, jangkauan)
local out = {}
local cc = Workspace:FindFirstChild("CreatureContainer")
for _, c in ipairs(cc and cc:GetChildren() or {}) do
local h = c:FindFirstChildWhichIsA("Humanoid")
local pv = AUX.pivotOf(c)
local nm = string.lower(c.Name)
local samar = string.find(nm, "mimic", 1, true)
or string.find(nm, "chest", 1, true)
or string.find(nm, "peti", 1, true)
if pv and (not h or h.Health > 0) and not samar
and (pv - pos).Magnitude <= jangkauan then
out[#out+1] = { m = c, p = pv }
end
end
return out
end
local function pegangSenjata()
local daftar = daftarGun()
local pilihan = daftar[1]
if pilihan then
if pilihan.Parent ~= char() then
pakaiTool(pilihan)
task.wait(0.25)
end
return gunOf(char()) or pilihan
end
return gunOf(char())
end
local function bersihkan(pos, jangkauan, batas, sepi, label)
pegangSenjata()
local mulai = os.clock()
local kosongSejak = nil
while jaOn and (os.clock() - mulai) < batas do
if jaLanjut then jaLanjut = false return "ditekan" end
local m = musuhDekat(pos, jangkauan)
if #m == 0 then
kosongSejak = kosongSejak or os.clock()
if (os.clock() - kosongSejak) >= sepi then
pesan(label .. ": bersih")
return "beres"
end
else
kosongSejak = nil
local hp = hrp()
if hp and (hp.Position - m[1].p).Magnitude > 100 then
keTitik(m[1].p, 12)
end
end
task.wait(0.4)
end
if not jaOn then return "berhenti" end
return "waktu habis"
end
local function bendaDF(nama, dari, jangkauan)
local df = Workspace:FindFirstChild("DebrisField")
local out = {}
for _, m in ipairs(df and df:GetChildren() or {}) do
for _, d in ipairs(m:GetChildren()) do
if d:IsA("BasePart") and d.Name == nama then
if not dari or (d.Position - dari).Magnitude <= (jangkauan or 500) then
out[#out+1] = d
end
end
end
end
return out
end
local function terdekat(daftar, dari)
local pilih, jd = nil, math.huge
for _, d in ipairs(daftar) do
local dd = (d.Position - dari).Magnitude
if dd < jd then pilih, jd = d, dd end
end
return pilih
end
local function bawaKe(part, sasaran)
if not (part and part.Parent and sasaran) then return false end
keTitik(part.Position, 4)
task.wait(SETTLE)
local ok, boleh = invoke("AttemptDrag", part)
if not (ok and boleh == true) then return false end
keTitik(sasaran, 5)
task.wait(0.2)
pcall(function()
part.CFrame = CFrame.new(sasaran)
part.AssemblyLinearVelocity = Vector3.new()
end)
task.wait(0.15)
AUX.lepas(part)
return true
end
local function tahapPortal()
local cd = akar()
local hp = hrp()
if cd and hp and (hp.Position - TJ("masuk", JA.masuk)).Magnitude < 1500 then
pesan("sudah di dalam dungeon")
return true
end
local portal
local function cari()
local uid = LP and LP.UserId
local milikD, milik = math.huge, nil
local lainD, lain = math.huge, nil
for _, d in ipairs(Workspace:GetDescendants()) do
local nm = string.lower(d.Name)
if string.find(nm, "corruptedportal", 1, true)
or string.find(nm, "corruptportal", 1, true) then
local ow = nil
pcall(function() ow = d:GetAttribute("Owner") end)
local pv = AUX.pivotOf(d)
local jr = (hp and pv) and (pv - hp.Position).Magnitude or 0
if uid and ow ~= nil and tostring(ow) == tostring(uid) then
if jr < milikD then milikD, milik = jr, d end
elseif jr < lainD then
lainD, lain = jr, d
end
end
end
portal = milik or lain
return portal ~= nil
end
if not cari() then
pesan("portal corrupt belum ada, ditunggu sampai 60 detik")
tunggu(60, cari)
end
if not portal then
pesan("portal corrupt tidak ketemu, pasang dulu portalnya lalu nyalakan lagi")
return false
end
local akt = portal:FindFirstChild("ACTIVATOR", true)
if akt then
local pp = AUX.partOf(akt) or AUX.partOf(portal)
if pp then keTitik(pp.Position, 3) end
task.wait(SETTLE)
picu(promptDi(akt))
pesan("portal dinyalakan")
task.wait(2)
end
local pintu = portal:FindFirstChild("Portal", true) or portal
local pp2 = AUX.partOf(pintu)
if pp2 then keTitik(pp2.Position, 3) end
task.wait(SETTLE)
picu(promptDi(pintu))
pesan("masuk portal")
return tunggu(20, function() return akar() ~= nil end) ~= "waktu habis"
end
local function pegangTas()
local c = char()
local h = c and c:FindFirstChildWhichIsA("Humanoid")
if not (c and h) then return false end
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") and string.find(string.lower(t.Name), "sack", 1, true) then
return true
end
end
local bp = LP:FindFirstChildOfClass("Backpack")
for _, t in ipairs(bp and bp:GetChildren() or {}) do
if t:IsA("Tool") and string.find(string.lower(t.Name), "sack", 1, true) then
pakaiTool(t)
task.wait(0.25)
return true
end
end
return false
end
local function tahapAwalMusuh()
tunggu(10, function()
local h = hrp()
return h ~= nil and (h.Position - TJ("masuk", JA.masuk)).Magnitude < 400
end)
local m = {}
tunggu(8, function()
local h = hrp()
m = musuhDekat(h and h.Position or TJ("masuk", JA.masuk), 400)
return #m > 0
end)
if #m == 0 then
pesan("tidak ada musuh di pintu masuk")
return true
end
pesan(string.format("membereskan %d musuh di area tengah", #m))
keTitik(m[1].p, 12)
bersihkan(m[1].p, 100, 180, 4, "musuh pintu masuk")
return true
end
local function tahapBatu()
pasangSinyal()
local function isiTas(jml)
local hp = hrp()
local dari = hp and hp.Position or TJ("drum", JA.drum)
local tank = bendaDF("OilTank", dari, 600)
if #tank == 0 then
tank = bendaDF("OilTank", TJ("drum", JA.drum), 600)
end
table.sort(tank, function(x, y)
local g = TJ("drum", JA.drum)
return (x.Position - g).Magnitude
< (y.Position - g).Magnitude
end)
local n = 0
if HID.tasJauhOk ~= false and jaOn and pegangTas() then
local sasaran = {}
local jauh = HID.tasRange or 150
for _, t in ipairs(tank) do
if #sasaran >= jml then break end
if t.Parent and (t.Position - dari).Magnitude <= jauh then
sasaran[#sasaran+1] = t
end
end
for _, t in ipairs(sasaran) do
if not jaOn then break end
fire("StoreItem", t)
task.wait(0.25)
end
task.wait(0.8)
for _, t in ipairs(sasaran) do
if not t.Parent then n = n + 1 end
end
if n > 0 then
HID.tasJauhOk = true
pesan(string.format("%d drum masuk tas dari jarak %d stud",
n, math.floor(jauh)))
elseif #sasaran > 0 then
HID.tasJauhOk = false
pesan("tas jarak jauh ditolak server, mendatangi satu per satu")
end
end
for _, t in ipairs(tank) do
if n >= jml or not jaOn then break end
if t.Parent then
keTitik(t.Position, 4)
task.wait(SETTLE)
if not pegangTas() then
pesan("tas tidak ada di tangan maupun di ransel")
return n
end
fire("StoreItem", t)
task.wait(0.7)
if not t.Parent then n = n + 1 end
end
end
pesan(string.format("%d drum masuk tas", n))
return n
end
keTitik(TJ("drum", JA.drum), 5)
task.wait(SETTLE)
isiTas(4)
for i, titik in ipairs(titikBatu()) do
if not jaOn then return false end
local awal = SIG.ledak
keTitik(titik, 5)
task.wait(SETTLE)
local jatuh = nil
for coba = 1, 3 do
if not jaOn then return false end
pegangTas()
fire("DropItem")
task.wait(1)
jatuh = terdekat(bendaDF("OilTank", titik, 40), titik)
if jatuh then break end
pesan(string.format("tas kosong di pintu ke-%d, mengambil drum lagi", i))
isiTas(1)
keTitik(titik, 5)
task.wait(SETTLE)
if coba == 3 then
pesan(string.format("drum untuk pintu ke-%d tidak dapat", i))
end
end
if jatuh then
pesan(string.format("meledakkan pintu batu ke-%d", i))
for _ = 1, 16 do
if not jaOn then return false end
if SIG.ledak > awal then break end
local g = pegangSenjata()
if jatuh.Parent and g then shootAt(g, jatuh) end
task.wait(0.35)
end
end
if SIG.ledak > awal then
pesan(string.format("pintu batu ke-%d terbuka", i))
task.wait(1)
bersihkan(titik, 100, 120, 3,
string.format("musuh di balik pintu ke-%d", i))
else
pesan(string.format("pintu batu ke-%d belum meledak", i))
end
if jaLanjut then jaLanjut = false break end
task.wait(0.3)
end
return true
end
local function tahapMusuh(nama, pos, pintu)
pasangSinyal()
pegangSenjata()
keTitik(pos, 6)
pesan("menunggu " .. nama .. " habis, auto shot yang mengerjakan")
local awal = SIG.puzzle
local sebab = tunggu(600, function()
local m = musuhDekat(pos, 100)
if #m > 0 then
local hp = hrp()
if hp and (hp.Position - m[1].p).Magnitude > 100 then
keTitik(m[1].p, 12)
end
end
if pintu then return pintuBuka(pintu) or SIG.puzzle > awal end
return SIG.puzzle > awal or musuhSisa(pos, 220) == 0
end)
pesan(nama .. ": " .. sebab)
return true
end
local function tahapKonsol(nomor, pos, pintu)
local berdiri = CFrame.new(pos + Vector3.new(0, 4, 0))
pcall(function()
local kon = cariPuzzle("ConsolePuzzle" .. nomor)
local pv = kon and kon:GetPivot().Position
if not pv then return end
local keluar = pos - pv
keluar = Vector3.new(keluar.X, 0, keluar.Z)
if keluar.Magnitude < 0.5 then return end
keluar = keluar.Unit
local samping = Vector3.new(-keluar.Z, 0, keluar.X)
local titik = pos + keluar * 4 + samping * 4 + Vector3.new(0, 4, 0)
berdiri = CFrame.lookAt(titik,
Vector3.new(pos.X, titik.Y, pos.Z))
end)
warp(berdiri)
S.AutoCorrupt = true
pasangSinyal()
local awal = SIG.warna
pesan("peragaan " .. nomor .. ", menunggu urutannya beres")
local sebab = tunggu(900, function()
if pintu and pintuBuka(pintu) then return true end
return SIG.warna > awal
end)
pesan("peragaan " .. nomor .. ": " .. sebab)
return true
end
local function tahapPeti()
local pz = akar() and akar():FindFirstChild("Puzzles")
local daftar = {}
for _, f in ipairs(pz and pz:GetChildren() or {}) do
if string.find(string.lower(f.Name), "chest", 1, true) then
local ch = f:FindFirstChild("Chests")
for _, c in ipairs(ch and ch:GetChildren() or {}) do
if c:IsA("Model") then daftar[#daftar+1] = c end
end
end
end
if #daftar == 0 then
pesan("peti tidak ketemu")
keTitik(TJ("peti", JA.peti), 4)
return true
end
table.sort(daftar, function(a, b)
local x = a:GetAttribute("ItemDrop") and 1 or 0
local y = b:GetAttribute("ItemDrop") and 1 or 0
return x > y
end)
pesan(string.format("membuka %d peti", #daftar))
for i, c in ipairs(daftar) do
if not jaOn then return false end
local p = AUX.pivotOf(c)
if p then
keTitik(p, 4)
task.wait(SETTLE)
for _ = 1, 2 do
if not c.Parent then break end
invoke("OpenChest", c)
task.wait(0.3)
end
if c.Parent then
local pr = promptDi(c)
if pr then picu(pr) task.wait(0.15) end
end
end
if i % 4 == 0 then
pesan(string.format("peti %d dari %d", i, #daftar))
end
if jaLanjut then jaLanjut = false break end
end
pesan("semua peti dibuka")
return true
end
local function tahapBatre()
pasangSinyal()
local awal = SIG.puzzle
local function diSlot(b)
for _, s2 in ipairs(slotBatre()) do
if (b.Position - s2).Magnitude <= 4 then return true end
end
return false
end
local function pasang(b, slot)
if not (b and b.Parent) then return false end
keTitik(b.Position, 4)
task.wait(SETTLE)
local ok, boleh = invoke("AttemptDrag", b)
if not (ok and boleh == true) then return false end
keTitik(titikPadBatre(), 3)
task.wait(0.25)
pcall(function()
b.CFrame = CFrame.new(slot)
b.AssemblyLinearVelocity = Vector3.new()
end)
task.wait(0.15)
AUX.lepas(b)
task.wait(0.45)
for _ = 1, 3 do
if not (b.Parent and jaOn) then break end
if diSlot(b) then return true end
keTitik(titikPadBatre(), 3)
task.wait(0.2)
local ok2, boleh2 = invoke("AttemptDrag", b)
if not (ok2 and boleh2 == true) then break end
task.wait(0.15)
pcall(function()
b.CFrame = CFrame.new(slot)
b.AssemblyLinearVelocity = Vector3.new()
end)
task.wait(0.15)
AUX.lepas(b)
task.wait(0.5)
end
return diSlot(b)
end
local pernahAda = false
for putaran = 1, 6 do
if not jaOn then return false end
if SIG.puzzle > awal or pintuBuka("BatteryDoor") then break end
local semua = bendaDF("Battery", titikPadBatre(), 500)
if #semua == 0 then
pesan("baterai belum ada, buka petinya dulu")
break
end
pernahAda = true
local kosong = {}
for _, b in ipairs(semua) do
if not diSlot(b) then kosong[#kosong+1] = b end
end
local terpasang = #semua - #kosong
if terpasang >= #slotBatre() or #kosong == 0 then break end
pesan(string.format("baterai terpasang %d dari %d, putaran %d",
terpasang, #slotBatre(), putaran))
for i, slot in ipairs(slotBatre()) do
if not jaOn then return false end
local isi = false
for _, b in ipairs(semua) do
if (b.Position - slot).Magnitude <= 4 then isi = true break end
end
if not isi then
local b = terdekat(kosong, slot)
if b then
pesan(string.format("memasang baterai ke slot %d", i))
pasang(b, slot)
local sisa = {}
for _, x in ipairs(kosong) do
if x ~= b then sisa[#sisa+1] = x end
end
kosong = sisa
end
end
if jaLanjut then jaLanjut = false break end
end
task.wait(0.8)
end
if not pernahAda and SIG.puzzle <= awal and not pintuBuka("BatteryDoor") then
pesan("baterai tidak ketemu sama sekali, petinya belum terbuka")
return false
end
if SIG.puzzle <= awal and not pintuBuka("BatteryDoor") then
tungguPintu("BatteryDoor", "puzzle", 90, "pasang baterai")
else
pesan("baterai beres")
end
return true
end
local function tahapBerat()
pasangSinyal()
keTitik(titikPad(), 5)
task.wait(SETTLE)
local awal = SIG.puzzle
local pz = akar() and akar():FindFirstChild("Puzzles")
local wp = pz and pz:FindFirstChild("WeightPuzzle")
local disp = wp and wp:FindFirstChild("Display")
local sg = disp and disp:FindFirstChildWhichIsA("SurfaceGui")
if not sg then
pesan("layar timbangan tidak ketemu")
return true
end
local function kg(n)
local l = sg:FindFirstChild(n, true)
return l and tonumber(string.match(tostring(l.Text or ""), "(%d+)")) or 0
end
local function beratOf(d)
local w = d:GetAttribute("Weight")
if not w and d.Parent then w = d.Parent:GetAttribute("Weight") end
return tonumber(w)
end
local diabaikan = 0
local BATAS_BAWAH = 10
local function crate(diAtas)
local out, sudah = {}, {}
local pad = titikPad()
diabaikan = 0
local function sapu(wadah)
for _, m in ipairs(wadah and wadah:GetChildren() or {}) do
local kand = {}
if m:IsA("BasePart") then
kand[1] = m
elseif m:IsA("Model") then
kand[1] = m.PrimaryPart
if not kand[1] then
for _, d in ipairs(m:GetDescendants()) do
if d:IsA("BasePart") then kand[1] = d break end
end
end
for _, d in ipairs(m:GetChildren()) do
if d:IsA("BasePart") and beratOf(d) then
kand[#kand+1] = d
end
end
end
for _, d in ipairs(kand) do
if d and not sudah[d] and beratOf(d) then
local jd = (d.Position - pad).Magnitude
local turun = pad.Y - d.Position.Y
if turun > BATAS_BAWAH then
sudah[d] = true
diabaikan = diabaikan + 1
elseif (jd <= 8) == diAtas and jd < 450 then
sudah[d] = true
out[#out+1] = d
end
end
end
end
end
sapu(cariPuzzle("WeightPuzzle"))
sapu(Workspace:FindFirstChild("DebrisField"))
table.sort(out, function(x, y)
return (beratOf(x) or 0) > (beratOf(y) or 0)
end)
return out
end
local function naikkan(c, i)
local w = beratOf(c) or 0
for coba = 1, 3 do
if not (c.Parent and jaOn) then return false end
local sebelum = kg("Current")
local sudut = (i * 2.2) + (coba * 0.7)
bawaKe(c, titikPad() + Vector3.new(
math.cos(sudut) * 2.4, 1.4, math.sin(sudut) * 2.4))
task.wait(0.7)
if kg("Current") >= sebelum + w - 1 then return true end
pesan(string.format("crate %d kg meleset, diulang", w))
end
return false
end
for lintasan = 1, 6 do
if not jaOn then return false end
if SIG.puzzle > awal or pintuBuka("Console2Door") then break end
local minta, kini = kg("Required"), kg("Current")
if minta <= 0 then
pesan("layar timbangan belum terbaca")
task.wait(1.5)
elseif kini == minta then
pesan(string.format("timbangan pas di %d kg", minta))
break
elseif kini > minta then
local lebih = kini - minta
pesan(string.format("kelebihan %d kg, menurunkan crate", lebih))
local atas = crate(true)
local turun = 0
for i = #atas, 1, -1 do
local w = beratOf(atas[i]) or 0
if w <= lebih then
bawaKe(atas[i], titikSisi() + Vector3.new(
(i % 4) * 2 - 3, 2, (i % 3) * 2 - 2))
lebih = lebih - w
turun = turun + 1
task.wait(0.5)
end
if lebih <= 0 then break end
if not jaOn then return false end
end
if turun == 0 then
pesan("tidak ada crate yang bisa dikurangi, pad dikosongkan")
for i = #atas, 1, -1 do
if not jaOn then return false end
bawaKe(atas[i], titikSisi() + Vector3.new(
(i % 4) * 2 - 3, 2, (i % 3) * 2 - 2))
task.wait(0.4)
end
end
else
local kurang = minta - kini
local luar = crate(false)
local pilih = {}
for _, c in ipairs(luar) do
local w = beratOf(c) or 0
if w > 0 and w <= kurang then
pilih[#pilih+1] = c
kurang = kurang - w
end
if kurang <= 0 then break end
end
if #pilih == 0 then
if #luar == 0 and #crate(true) > 0 then
pesan(string.format("semua crate sudah di pad, masih kurang %d kg",
minta - kini))
break
elseif #luar == 0 then
if diabaikan > 0 then
pesan(string.format(
"kurang %d kg, crate tidak ketemu, %d box penanda di bawah lantai diabaikan",
minta - kini, diabaikan))
else
pesan(string.format(
"kurang %d kg, crate tidak ketemu di mana pun",
minta - kini))
end
else
pesan(string.format("kurang %d kg tapi tidak ada crate yang muat",
minta - kini))
end
task.wait(1.5)
else
pesan(string.format("kurang %d kg, mengumpulkan %d crate di samping pad",
minta - kini, #pilih))
for i, c in ipairs(pilih) do
if not jaOn then return false end
bawaKe(c, titikSisi() + Vector3.new(
(i % 4) * 2 - 3, 2, (i % 3) * 2 - 2))
task.wait(0.35)
if jaLanjut then jaLanjut = false break end
end
pesan("menaikkan ke pad, dari yang terberat")
for i, c in ipairs(pilih) do
if not jaOn then return false end
if SIG.puzzle > awal then break end
naikkan(c, i)
if jaLanjut then jaLanjut = false break end
end
if kurang > 0 then
pesan(string.format("masih kurang %d kg, dihitung ulang", kurang))
end
end
end
task.wait(0.6)
end
if SIG.puzzle <= awal and not pintuBuka("Console2Door") then
tungguPintu("Console2Door", "puzzle", 60, "timbangan")
else
pesan("timbangan beres")
end
return true
end
local function tahapBoss()
pasangSinyal()
pegangSenjata()
keTitik(titikBoss(), 6)
task.wait(SETTLE)
tungguTanda("boss", 120, "menunggu boss datang")
pesan("menunggu boss mati, auto shot yang mengerjakan")
local function bossHidup()
local cc = Workspace:FindFirstChild("CreatureContainer")
for _, c in ipairs(cc and cc:GetChildren() or {}) do
if string.find(string.lower(c.Name), "boss", 1, true)
or string.find(string.lower(c.Name), "corruptor", 1, true) then
local h = c:FindFirstChildWhichIsA("Humanoid")
if not h or h.Health > 0 then return true end
end
end
return false
end
local fase = 1
local awalN = SIG.bossN
local sebab = tunggu(1200, function()
if bossHidup() then
if SIG.bossN - awalN >= 2 and fase == 1 then
fase = 2
pesan("boss fase dua, yang berevolusi")
end
return false
end
if SIG.bossN - awalN >= 2 then
return (os.clock() - SIG.boss) > 2
end
return (os.clock() - SIG.boss) > 8
end)
pesan("boss: " .. sebab)
local api = titikAntar("bonfire")
if api then
keTitik(api, 2)
pesan("pulang ke api unggun")
end
return true
end
local URUT = {
{ "Portal",         function() return tahapPortal() end },
{ "Musuh tengah",   function() return tahapAwalMusuh() end },
{ "Pintu batu",     function() return tahapBatu() end },
{ "Musuh jelly",    function()
return tahapMusuh("jelly",
titikMakhluk("jelly", TT(JA.jelly)), "Console1Door") end },
{ "Peragaan 1",     function()
return tahapKonsol(1, titikKonsol(1), "MimicDoor") end },
{ "Peti baterai",   function() return tahapPeti() end },
{ "Pasang baterai", function() return tahapBatre() end },
{ "Peragaan 2",     function()
return tahapKonsol(2, titikKonsol(2), "MinigunDoor") end },
{ "Musuh minigun",  function()
return tahapMusuh("minigunner",
titikMakhluk("minigunner", TT(JA.minigun)), "WeightDoor") end },
{ "Timbangan",      function() return tahapBerat() end },
{ "Peragaan 3",     function()
return tahapKonsol(3, titikKonsol(3), "BossDoor") end },
{ "Boss",           function() return tahapBoss() end },
}
DUNG.jaKeadaan = function()
if not jaOn then
local ekor = (jaPesan ~= "mati" and jaPesan ~= "")
and (" . " .. AUX.tr(jaPesan)) or ""
if jaJalan then return "berhenti, menutup tahap" .. ekor end
if S.CorruptRun and jaPenuhSelesai then
return AUX.tr("larian selesai, menunggu portal siap lagi")
end
if jaPenuhSelesai or jaSemiSelesai then
if string.find(jaPesan, "larian selesai", 1, true) then
return AUX.tr(jaPesan)
end
return "selesai, matikan saklarnya" .. ekor
end
return "mati" .. ekor
end
local nm = URUT[jaTahap] and URUT[jaTahap][1] or "-"
return string.format("%d/%d %s . %s", jaTahap, #URUT,
AUX.tr(nm), AUX.tr(jaPesan))
end
DUNG.jaLanjut = function() jaLanjut = true end
DUNG.jaUlang = function() jaTahap = 0 end
DUNG.jaTahapKe = function(n) jaTahap = n end
DUNG.keTitik = keTitik
DUNG.musuhDekat = musuhDekat
DUNG.pegangSenjata = pegangSenjata
DUNG.jaStop = function()
jaOn = false
jaJalan = false
jaMatiSejak = nil
end
DUNG.jaDaftar = function()
local out = {}
for i, t in ipairs(URUT) do out[i] = t[1] end
return out
end
local SEMI_MULAI = 5
task.spawn(function()
while true do
if not alive then
jaOn = false
jaJalan = false
jaMatiSejak = nil
return
end
if jaOn and not (S.CorruptRun or S.AutoCorrupt) then
jaOn = false
jaMatiSejak = os.clock()
pesan("dihentikan")
end
if (not jaOn) and jaJalan and jaMatiSejak
and (os.clock() - jaMatiSejak) > 6 then
jaJalan = false
jaMatiSejak = nil
pesan("dilepaskan dari tahap yang tersangkut")
end
if not S.CorruptRun then jaPenuhSelesai = false end
task.wait(0.3)
end
end)
task.spawn(function()
while alive do
local semi = (not S.CorruptRun) and S.AutoCorrupt
and (akar() ~= nil) and not jaSemiSelesai
if not S.AutoCorrupt then jaSemiSelesai = false end
if semi and jaTahap <= SEMI_MULAI then
if jaLanjut then
jaLanjut = false
elseif not pintuBuka("Console1Door") then
semi = false
if jaPesan ~= "semi menunggu pintu peragaan 1 terbuka" then
pesan("semi menunggu pintu peragaan 1 terbuka")
end
end
end
if S.CorruptRun and jaPenuhSelesai then
local siap = false
if akar() == nil then
pcall(function()
local si = Workspace:FindFirstChild("SpawnIsland")
local cr = si and si:FindFirstChild("Crafted")
for _, d in ipairs(cr and cr:GetChildren() or {}) do
if string.find(string.lower(d.Name),
"corruptedportal", 1, true) then
local akt = d:FindFirstChild("ACTIVATOR", true)
local pr = akt and
akt:FindFirstChildWhichIsA("ProximityPrompt", true)
if pr and pr.Enabled then
siap = true
break
end
end
end
end)
end
if siap then
jaPenuhSelesai = false
jaTahap = 0
pesan("portal siap lagi, larian diulang")
task.wait(1)
elseif jaPesan ~= "menunggu portal siap lagi" then
pesan("menunggu portal siap lagi")
end
elseif (S.CorruptRun or semi) and not jaJalan then
local penuh = S.CorruptRun
jaJalan = true
jaOn = true
pasangSinyal()
jaTahap = math.max(jaTahap, penuh and 1 or SEMI_MULAI)
pesan("mulai dari tahap " .. jaTahap)
while jaOn and alive and jaTahap <= #URUT do
if penuh and not S.CorruptRun then break end
if (not penuh) and not S.AutoCorrupt then break end
if jaTahap >= 2 and not jaGeserAda then
pesan("menunggu pintu acuan dungeon terbaca")
tunggu(20, function()
hitungGeser()
return jaGeserAda
end)
if not jaGeserAda then
pesan("pintu acuan dungeon tidak terbaca, berhenti")
break
end
pesan("denah dungeon terukur")
end
local t = URUT[jaTahap]
pesan(t[1])
local jalanOk, hasil = pcall(t[2])
if not jaOn then break end
if not jalanOk then
pesan(t[1] .. " error: " .. tostring(hasil))
break
end
if hasil == false then
pesan(t[1] .. " gagal, berhenti di sini")
break
end
jaTahap = jaTahap + 1
task.wait(0.5)
end
if jaTahap > #URUT then
pesan(penuh and "larian selesai, menunggu portal siap lagi"
or "larian selesai, matikan saklarnya kalau sudah")
if penuh then jaPenuhSelesai = true end
if not penuh then jaSemiSelesai = true end
end
jaOn = false
jaMatiSejak = nil
jaJalan = false
if penuh and not jaPenuhSelesai then jaPenuhSelesai = true end
end
task.wait(0.4)
end
end)
end
local GAL = { on = false, jalan = false, tahap = 0, pesan = "mati",
sisa = "-", putaran = 0, warna = { "Red", "Green", "Blue" },
cocok = {}, dengarCP = nil, titikTunggu = nil, geserBoss = nil,
geserBossLokal = false }
function GAL.kata(t)
GAL.pesan = t
say("galeon: %s", t)
end
function GAL.luar()
local ic = Workspace:FindFirstChild("IslandContainer")
return ic and ic:FindFirstChild("GhostGalleon") or nil
end
function GAL.dalam()
return Workspace:FindFirstChild("GhostGalleonInterior")
end
function GAL.lonceng()
local si = Workspace:FindFirstChild("SpawnIsland")
local cr = si and si:FindFirstChild("Crafted")
for _, m in ipairs(cr and cr:GetChildren() or {}) do
if m:GetAttribute("BuildableType") == "Galleon Bell" then return m end
if string.find(m.Name, "Galleon Bell", 1, true) then return m end
end
return nil
end
function GAL.prompt(inst)
if not inst then return nil end
return inst:FindFirstChildWhichIsA("ProximityPrompt", true)
end
function GAL.tekan(pr)
if not pr then return false end
if type(fireproximityprompt) ~= "function" then return false end
return (pcall(fireproximityprompt, pr))
end
function GAL.titik(inst)
if not inst then return nil end
if inst:IsA("BasePart") then return inst.Position end
local ok, pv = pcall(function() return AUX.pivotOf(inst) end)
if ok and pv then return pv end
return nil
end
function GAL.titikKapal(g, prt, detik)
local batas = os.clock() + (detik or 0)
local calon = {}
if prt then calon[#calon+1] = prt end
if g then calon[#calon+1] = g end
repeat
for _, c in ipairs(calon) do
if c then
if c:IsA("BasePart") then return c.Position end
local bp = c:FindFirstChildWhichIsA("BasePart", true)
if bp then return bp.Position end
local pv = GAL.titik(c)
if pv then return pv end
end
end
if os.clock() >= batas then break end
task.wait(0.3)
until false
return nil
end
function GAL.ke(pos, tinggi)
if not (pos and DUNG.keTitik) then return false end
return DUNG.keTitik(pos, tinggi or 5)
end
function GAL.tunggu(cek, batas, label)
local mulai = os.clock()
while GAL.on do
local ok, hasil = pcall(cek)
if ok and hasil then return true end
if (os.clock() - mulai) > (batas or 120) then
GAL.kata((label or "penanda") .. " tidak datang, mencoba ulang")
return false
end
task.wait(0.1)
end
return false
end
function GAL.jam()
local g = GAL.luar()
local prt = g and g:FindFirstChild("Portal")
local bb = prt and prt:FindFirstChild("Timer")
local lb = bb and bb:FindFirstChildWhichIsA("TextLabel", true)
return lb and tostring(lb.Text) or "-"
end
function GAL.daftarKotak(warna)
local out = {}
local t = GAL.tempat(warna)
local tp = t and GAL.titik(t) or nil
local df = Workspace:FindFirstChild("DebrisField")
for _, f in ipairs(df and df:GetChildren() or {}) do
if f:GetAttribute("PuzzleCrate") == true
and tostring(f:GetAttribute("Color")) == warna then
local hc = f:FindFirstChild("HeavyCrate1")
or f:FindFirstChildWhichIsA("BasePart", true)
if hc then
out[#out+1] = { f = f, hc = hc,
jarak = tp and (hc.Position - tp).Magnitude or 1e9,
lama = f:GetAttribute("LastHolder") ~= nil }
end
end
end
table.sort(out, function(a, b) return a.jarak < b.jarak end)
return out
end
function GAL.kotak(warna)
local d = GAL.daftarKotak(warna)
local a = d[1]
if not a then return nil, nil end
return a.f, a.hc
end
function GAL.tempat(warna)
local d = GAL.dalam()
local cp = d and d:FindFirstChild("ColorPuzzle")
return cp and cp:FindFirstChild(warna) or nil
end
function GAL.pasangDengar()
local cp = GAL.dalam() and GAL.dalam():FindFirstChild("ColorPuzzle")
if not cp or GAL.dengarCP == cp then return end
GAL.dengarCP = cp
GAL.cocok = {}
for _, w in ipairs(GAL.warna) do
local t = cp:FindFirstChild(w)
if t then
bind(t.ChildAdded, function(c)
if string.find(tostring(c.Name), "BoxCorrect", 1, true) then
GAL.cocok[w] = true
end
end)
for _, c in ipairs(t:GetChildren()) do
if string.find(tostring(c.Name), "BoxCorrect", 1, true) then
GAL.cocok[w] = true
end
end
end
end
end
function GAL.beres(warna)
return GAL.cocok[warna] == true
end
function GAL.bossAda()
local d = GAL.dalam()
local r3 = d and d:FindFirstChild("Room3EnemySpawns")
local bos = r3 and r3:FindFirstChild("Boss")
local bp = bos and GAL.titik(bos)
if not bp then return false end
local cc = Workspace:FindFirstChild("CreatureContainer")
for _, m in ipairs(cc and cc:GetChildren() or {}) do
local hb = m:FindFirstChild("Hitbox") or m:FindFirstChild("HumanoidRootPart")
local mp = hb and hb:IsA("BasePart") and hb.Position or GAL.titik(m)
if mp and (mp - bp).Magnitude <= 30
and math.abs(mp.Y - bp.Y) <= 30 then
return true
end
end
return false
end
function GAL.semuaBeres()
if GAL.bossAda() then return true end
for _, w in ipairs(GAL.warna) do
if not GAL.beres(w) then return false end
end
return true
end
function GAL.diDalam()
local hp = hrp()
return hp ~= nil and hp.Position.Y > 1500
end
function GAL.hantuDekat(pos, jangkauan)
local out = {}
local d = GAL.dalam()
local r3 = d and d:FindFirstChild("Room3EnemySpawns")
local bos = r3 and r3:FindFirstChild("Boss")
local bp = bos and GAL.titik(bos) or nil
local semua = DUNG.musuhDekat and DUNG.musuhDekat(pos, jangkauan) or {}
for _, a in ipairs(semua) do
local nm = string.lower(tostring(a.m.Name))
local hantu = string.find(nm, "ghost", 1, true) ~= nil
if not hantu and bp and (a.p - bp).Magnitude <= 30 then
hantu = true
end
if hantu then out[#out+1] = a end
end
return out
end
function GAL.bersih(pos, jangkauan, sepi, label)
if DUNG.pegangSenjata then pcall(DUNG.pegangSenjata) end
local kosongSejak = nil
local mulai = os.clock()
while GAL.on do
local m = GAL.hantuDekat(pos, jangkauan)
if #m == 0 then
kosongSejak = kosongSejak or os.clock()
if (os.clock() - kosongSejak) >= (sepi or 4) then return true end
else
kosongSejak = nil
local hp = hrp()
if hp and (hp.Position - m[1].p).Magnitude > 90 then
GAL.ke(m[1].p, 14)
end
end
if (os.clock() - mulai) > 240 then
GAL.kata((label or "musuh") .. " tidak habis, lanjut saja")
return false
end
task.wait(0.4)
end
return false
end
function GAL.tahapLonceng()
if GAL.luar() then return true end
local b = GAL.lonceng()
if not b then
GAL.kata("lonceng galeon tidak ketemu di pulau, bangun dulu")
return false
end
local pr = GAL.prompt(b)
if not pr then
GAL.kata("lonceng ada tapi promptnya tidak ketemu")
return false
end
GAL.kata("menuju lonceng")
GAL.keLonceng()
task.wait(1)
GAL.kata("membunyikan lonceng")
GAL.tekan(pr)
task.wait(1)
if not GAL.luar() then GAL.tekan(pr) end
local sejak = os.clock()
if GAL.tunggu(function()
return GAL.luar() ~= nil or GAL.lahirAt > sejak
end, 40, "kapal") then
if GAL.luar() then return true end
GAL.kata("kapal sudah lahir tapi masih di luar jangkauan, mendekat")
else
if not GAL.on then return false end
GAL.kata("kapal belum terbaca dari sini, mendekat dulu")
end
if not GAL.on then return false end
return GAL.cariKapal()
end
function GAL.cariKapal()
local hp = hrp()
if not hp then return false end
local asal = GAL.titikDepan() or hp.Position
local calon = GAL.titikCalon and GAL.titikCalon() or {}
for i, ingat in ipairs(calon) do
if not GAL.on then return false end
GAL.kata(string.format("menengok titik kapal yang diingat, %d dari %d",
i, #calon))
GAL.ke(ingat + Vector3.new(0, 40, 0), 0)
pcall(function() LP:RequestStreamingAroundPosition(ingat) end)
task.wait(1.5)
if GAL.luar() then
GAL.kata("kapal terbaca di titik yang diingat, lanjut naik")
return true
end
end
local langkah = 900
pcall(function()
local v = Workspace.StreamingTargetRadius
if type(v) == "number" and v * 1.5 > langkah then
langkah = math.floor(v * 1.5)
end
end)
for lingkar = 1, 6 do
for arah = 1, 8 do
if not GAL.on then return false end
if GAL.luar() then return true end
local sudut = (arah - 1) * (math.pi / 4)
local jauh = langkah * lingkar
local t = asal + Vector3.new(math.cos(sudut) * jauh, 40,
math.sin(sudut) * jauh)
GAL.kata(string.format(
"mencari kapal, %d stud, penjuru %d dari 8, lingkar %d dari 6",
math.floor(jauh), arah, lingkar))
GAL.ke(t, 0)
pcall(function() LP:RequestStreamingAroundPosition(t) end)
task.wait(1.2)
if GAL.luar() then
GAL.kata("kapal terbaca, lanjut naik ke geladak")
return true
end
end
end
GAL.kata("kapal tidak ketemu sesudah sapuan penuh, kembali ke lonceng")
GAL.keLonceng()
return false
end
function GAL.tahapMasuk()
if GAL.diDalam() then return true end
local g = GAL.luar()
if not g then return false end
local prt = g:FindFirstChild("Portal")
local pos = GAL.titikKapal(g, prt, 8)
if not pos then
GAL.kata("kapalnya ada tapi titik geladaknya belum terbaca")
return false
end
if GAL.simpanKapal then pcall(GAL.simpanKapal, pos) end
GAL.kata("menuju geladak galeon")
GAL.ke(pos, 8)
task.wait(1.5)
do
local hp = hrp()
if hp and (hp.Position - pos).Magnitude > 120 then
GAL.ke(pos, 8)
task.wait(1.5)
hp = hrp()
if hp and (hp.Position - pos).Magnitude > 120 then
GAL.kata("teleport ke geladak tidak mendarat, mengulang")
return false
end
end
end
local pr = prt and prt:FindFirstChildWhichIsA("ProximityPrompt", true)
if not (pr and pr.Enabled) then
GAL.kata("membereskan musuh di geladak")
GAL.bersih(pos, 220, 4, "musuh geladak")
task.wait(1)
pr = prt and prt:FindFirstChildWhichIsA("ProximityPrompt", true)
end
do
local dlm = GAL.dalam()
local keluarP = dlm and dlm:FindFirstChild("ExitPortal")
local titikDalam = GAL.titik(keluarP) or GAL.titik(dlm)
if titikDalam then
GAL.kata("mencoba masuk langsung tanpa portal")
GAL.ke(titikDalam, 6)
task.wait(1.5)
if GAL.diDalam() then
GAL.kata("masuk langsung berhasil")
return true
end
GAL.kata("masuk langsung ditolak, memakai portal")
end
end
GAL.kata("masuk lewat portal")
for _ = 1, 6 do
if not GAL.on then return false end
if GAL.diDalam() then return true end
GAL.ke(pos, 6)
task.wait(0.6)
GAL.tekan(prt and prt:FindFirstChildWhichIsA("ProximityPrompt", true))
task.wait(1.2)
end
return GAL.diDalam()
end
function GAL.tahapPenjaga()
local hp = hrp()
if not hp then return false end
GAL.pasangDengar()
GAL.kata("membereskan penjaga di dalam")
GAL.bersih(hp.Position, 260, 4, "penjaga")
return true
end
function GAL.lepasTool()
local c = char()
local h = hum()
if h then pcall(function() h:UnequipTools() end) end
for _, t in ipairs(c and c:GetChildren() or {}) do
if t:IsA("Tool") then
pcall(function() t.Parent = LP:FindFirstChildOfClass("Backpack") end)
end
end
end
function GAL.bidik(cam, hc)
local sasaran = hc.Position
local prm = RaycastParams.new()
prm.FilterType = Enum.RaycastFilterType.Exclude
prm.FilterDescendantsInstances = {}
for _, jarak in ipairs({ 7, 11, 16 }) do
for sudut = 0, 315, 45 do
if not GAL.on then return nil end
local r = math.rad(sudut)
local dari = sasaran + Vector3.new(math.cos(r) * jarak, 4.5,
math.sin(r) * jarak)
pcall(function() cam.CFrame = CFrame.new(dari, sasaran) end)
task.wait(0.08)
local arah = sasaran - dari
local kena = Workspace:Raycast(dari, arah * 1.2, prm)
local inst = kena and kena.Instance or nil
if inst and (inst == hc or inst.Parent == hc.Parent
or inst:IsDescendantOf(hc.Parent)) then
local t, lihat = cam:WorldToViewportPoint(sasaran)
if lihat then return t end
end
end
end
return nil
end
function GAL.pendeteksi(hc)
local m = hc and hc.Parent
if not m then return nil end
local ada = nil
pcall(function()
for _, d in ipairs(m:GetDescendants()) do
if d:IsA("ClickDetector") or d:IsA("DragDetector")
or d:IsA("ProximityPrompt") then
ada = d
break
end
end
end)
return ada
end
function GAL.picu(hc)
local d = GAL.pendeteksi(hc)
if not d then
if GAL.deteksi ~= "tanpa pendeteksi" then
GAL.deteksi = "tanpa pendeteksi"
GAL.kata("kotak ini tidak punya pendeteksi, lewat kursor")
end
return false
end
local nama = tostring(d.ClassName) .. " di "
.. tostring(d.Parent and d.Parent.Name or "?")
pcall(function()
if d.MaxActivationDistance and d.MaxActivationDistance < 300 then
d.MaxActivationDistance = 300
end
end)
local f = nil
if d:IsA("ProximityPrompt") then
pcall(function() d.RequiresLineOfSight = false end)
f = rawget(getgenv(), "fireproximityprompt")
elseif d:IsA("DragDetector") then
f = rawget(getgenv(), "firedragdetector")
else
f = rawget(getgenv(), "fireclickdetector")
end
if typeof(f) ~= "function" then
if GAL.deteksi ~= nama then
GAL.deteksi = nama
GAL.kata(nama .. ", tapi executor ini tidak punya pemicunya")
end
return false
end
if GAL.deteksi ~= nama then
GAL.deteksi = nama
GAL.kata("memicu " .. nama)
end
local ok = pcall(f, d)
if not ok then ok = pcall(f, d, 0) end
return ok and true or false
end
function GAL.klikTahan(hc, lamanya)
local cam = Workspace.CurrentCamera
if not (cam and hc and hc.Parent) then return false end
local hp = hrp()
if not hp then return false end
local jenis = cam.CameraType
local simpan = cam.CFrame
pcall(function() cam.CameraType = Enum.CameraType.Scriptable end)
local titik = GAL.bidik(cam, hc)
if not titik then
pcall(function()
cam.CameraType = jenis
cam.CFrame = simpan
end)
return false
end
local ix, iy = 0, 0
pcall(function()
local gi = game:GetService("GuiService"):GetGuiInset()
ix, iy = gi.X, gi.Y
end)
local px, py = titik.X + ix, titik.Y + iy
local ok = pcall(function()
local vim = game:GetService("VirtualInputManager")
for i = 0, 7 do
local a = math.rad(i * 45)
vim:SendMouseMoveEvent(px + math.cos(a) * 10,
py + math.sin(a) * 10, game)
task.wait(0.03)
end
vim:SendMouseMoveEvent(px, py, game)
task.wait(0.12)
vim:SendMouseButtonEvent(px, py, 0, true, game, 1)
task.wait(lamanya or 0.5)
vim:SendMouseButtonEvent(px, py, 0, false, game, 1)
end)
pcall(function() cam.CameraType = jenis end)
return ok
end
function GAL.sentuh(warna, f, hc)
invoke("AttemptDrag", hc)
task.wait(0.1)
fire("GiveUpOwnership", hc, "~v-0.0001,-0.0001,0")
if GAL.tunggu(function() return GAL.beres(warna) end, 2,
"paket " .. warna) then
return true
end
GAL.lepasTool()
task.wait(0.1)
GAL.klikTahan(hc, 0.4)
return GAL.tunggu(function() return GAL.beres(warna) end, 2,
"sentuhan " .. warna)
end
function GAL.seret(warna, f, hc, tp)
GAL.kata("menyeret kotak " .. warna)
GAL.lepasTool()
task.wait(0.2)
invoke("AttemptDrag", hc)
task.wait(0.15)
GAL.ke(tp + Vector3.new(0, 0, 6), 4)
task.wait(0.25)
invoke("AttemptDrag", hc)
task.wait(0.15)
fire("GiveUpOwnership", hc, "~v-0.0001,-0.0001,0")
if GAL.tunggu(function() return GAL.beres(warna) end, 3,
"seretan paket " .. warna) then
return true
end
GAL.klikTahan(hc, 0.4)
GAL.ke(tp + Vector3.new(0, 0, 6), 4)
task.wait(0.5)
GAL.klikTahan(hc, 0.6)
if GAL.tunggu(function() return GAL.beres(warna) end, 3,
"seretan kursor " .. warna) then
return true
end
for _ = 1, 3 do
if not GAL.on then return false end
invoke("AttemptDrag", hc)
task.wait(0.25)
end
GAL.ke(tp + Vector3.new(0, 0, 6), 4)
task.wait(0.5)
invoke("AttemptDrag", hc)
task.wait(0.25)
pcall(function()
hc.CFrame = CFrame.new(tp + Vector3.new(0, 3, 0))
hc.AssemblyLinearVelocity = Vector3.new()
end)
task.wait(0.4)
invoke("AttemptDrag", hc)
task.wait(0.2)
local b = hc.Position - tp
fire("GiveUpOwnership", hc,
string.format("~v%.4f,%.4f,%.4f", b.X, b.Y, b.Z))
return GAL.tunggu(function() return GAL.beres(warna) end, 6,
"kotak " .. warna)
end
function GAL.titikAlas()
local titik = {}
for _, w in ipairs(GAL.warna) do
local p = GAL.titik(GAL.tempat(w))
if not p then return nil end
titik[w] = p
end
local pusat = titik.Green or titik[GAL.warna[1]]
if not pusat then return nil end
local jauh = 0
for _, p in pairs(titik) do
jauh = math.max(jauh, (p - pusat).Magnitude)
end
if jauh > 60 then return nil end
return pusat
end
function GAL.tarik(warna, hc, tp)
local ok, boleh = invoke("AttemptDrag", hc)
if not ok then
GAL.kata("tarikan " .. warna .. ": paketnya gagal terkirim")
return false
end
if boleh ~= true then
GAL.kata("tarikan " .. warna .. ": ditolak server, balasan "
.. tostring(boleh))
return false
end
GAL.kata("tarikan " .. warna .. ": izin diterima dari jarak ini")
pcall(function()
hc.CFrame = CFrame.new(tp + Vector3.new(0, 3, 0))
hc.AssemblyLinearVelocity = Vector3.new()
end)
task.wait(0.25)
local b = hc.Position - tp
fire("GiveUpOwnership", hc,
string.format("~v%.4f,%.4f,%.4f", b.X, b.Y, b.Z))
return GAL.tunggu(function() return GAL.beres(warna) end, 3,
"tarikan " .. warna)
end
function GAL.taruhDekat(warna)
if GAL.beres(warna) then return true end
local tp = GAL.titik(GAL.tempat(warna))
if not tp then return false end
for _, a in ipairs(GAL.daftarKotak(warna)) do
if not GAL.on then return false end
if GAL.beres(warna) then return true end
if a.hc.Parent then
if GAL.tarik(warna, a.hc, tp) then return true end
if GAL.sentuh(warna, a.f, a.hc) then return true end
end
end
return GAL.beres(warna)
end
function GAL.taruh(warna)
if GAL.beres(warna) then return true end
local t = GAL.tempat(warna)
local tp = GAL.titik(t)
if not tp then
GAL.kata("tempat " .. warna .. " belum ada")
return false
end
local daftar = GAL.daftarKotak(warna)
if #daftar == 0 then
GAL.kata("kotak " .. warna .. " belum ada")
return false
end
for i, a in ipairs(daftar) do
if not GAL.on then return false end
if GAL.beres(warna) then return true end
if a.hc.Parent then
GAL.kata(string.format("kotak %s nomor %d dari %d", warna, i,
#daftar))
GAL.ke(a.hc.Position + Vector3.new(0, 0, 5), 4)
task.wait(0.3)
if GAL.sentuh(warna, a.f, a.hc) then return true end
if GAL.seret(warna, a.f, a.hc, tp) then return true end
end
end
return GAL.beres(warna)
end
function GAL.tahapKotak()
GAL.pasangDengar()
local pusat = GAL.titikAlas()
if pusat then
GAL.kata("berdiri sekali di alas tengah, mengerjakan ketiga warna")
GAL.ke(pusat + Vector3.new(0, 0, 6), 4)
task.wait(0.4)
for _, w in ipairs(GAL.warna) do
if not GAL.on then return false end
if GAL.bossAda() then return true end
GAL.taruhDekat(w)
end
end
for _, w in ipairs(GAL.warna) do
if not GAL.on then return false end
if GAL.bossAda() then return true end
for coba = 1, 2 do
if GAL.taruh(w) then break end
if coba == 2 then
GAL.kata("kotak " .. w .. " belum masuk, warna berikutnya")
end
task.wait(0.4)
end
end
if GAL.bossAda() then return true end
for _, w in ipairs(GAL.warna) do
if not GAL.beres(w) then return false end
end
return true
end
GAL.BERKAS = "ArchHub/galeon_titik_boss.txt"
GAL.BERKAS_KAPAL = "ArchHub/galeon_titik_kapal.txt"
GAL.lahirAt = 0
GAL.tenggelamAt = 0
local function galPesan(t)
if type(t) ~= "string" or #t == 0 or #t > 200 then return end
local n = string.lower(t)
if not string.find(n, "galleon", 1, true) then return end
if string.find(n, "appear", 1, true) then
GAL.lahirAt = os.clock()
GAL.kata("pengumuman: kapal hantu sudah muncul")
elseif string.find(n, "sunk", 1, true) or string.find(n, "sank", 1, true) then
GAL.tenggelamAt = os.clock()
GAL.kata("pengumuman: kapal hantu sudah tenggelam")
end
end
local function galDengarLabel(d)
if not (d:IsA("TextLabel") or d:IsA("TextButton")) then return end
pcall(function() galPesan(d.Text) end)
bind(d:GetPropertyChangedSignal("Text"), function()
pcall(function() galPesan(d.Text) end)
end)
end
task.spawn(function()
local pg = LP:FindFirstChildOfClass("PlayerGui")
if not pg then
pg = LP:WaitForChild("PlayerGui", 20)
end
if not pg then return end
for _, d in ipairs(pg:GetDescendants()) do pcall(galDengarLabel, d) end
bind(pg.DescendantAdded, function(d) pcall(galDengarLabel, d) end)
end)
GAL.simpanKapalT = 0
GAL.titikSesi = nil
GAL.seedNilai = nil
function GAL.seed()
if GAL.seedNilai then return GAL.seedNilai end
for _, wadah in ipairs({ Workspace, game:GetService("ReplicatedStorage") }) do
local ok, daftar = pcall(function() return wadah:GetAttributes() end)
if ok and daftar then
for k, v in pairs(daftar) do
if string.find(string.lower(tostring(k)), "seed", 1, true) then
local n = tonumber(v)
if n then
GAL.seedNilai = tostring(math.floor(n))
return GAL.seedNilai
end
end
end
end
end
local pg = LP:FindFirstChildOfClass("PlayerGui")
for _, d in ipairs(pg and pg:GetDescendants() or {}) do
if d:IsA("TextLabel") or d:IsA("TextButton") then
local ok, t = pcall(function() return d.Text end)
if ok and type(t) == "string" and #t > 0 and #t < 80
and string.find(string.lower(t), "seed", 1, true) then
local n = string.match(t, "(%d+)")
if n then
GAL.seedNilai = n
return GAL.seedNilai
end
end
end
end
local ok, j = pcall(function() return game.JobId end)
if ok and type(j) == "string" and #j > 0 then
return "job:" .. string.sub(j, 1, 12)
end
return nil
end
GAL.BUKU_MAX = 10
function GAL.bukuBacaDari(berkas)
if not (typeof(readfile) == "function" and typeof(isfile) == "function") then
return {}
end
local ok, isi = pcall(function()
if isfile(berkas) then return readfile(berkas) end
return nil
end)
if not (ok and isi) then return {} end
local out = {}
for baris in string.gmatch(tostring(isi), "[^\n]+") do
local kunci, x, y, z = string.match(baris,
"^([^|]*)|(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)$")
if not x then
x, y, z = string.match(baris, "^(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)$")
kunci = ""
end
if x and tonumber(x) then
out[#out+1] = { kunci = kunci or "",
pos = Vector3.new(tonumber(x), tonumber(y), tonumber(z)) }
end
end
return out
end
function GAL.bukuBaca()
return GAL.bukuBacaDari(GAL.BERKAS_KAPAL)
end
function GAL.bukuTulisKe(berkas, daftar)
if typeof(writefile) ~= "function" then return false end
local baris = {}
for i, e in ipairs(daftar) do
if i > GAL.BUKU_MAX then break end
baris[#baris+1] = string.format("%s|%.1f,%.1f,%.1f",
e.kunci or "", e.pos.X, e.pos.Y, e.pos.Z)
end
pcall(function()
if typeof(isfolder) == "function" and typeof(makefolder) == "function"
and not isfolder("ArchHub") then
makefolder("ArchHub")
end
writefile(berkas, table.concat(baris, "\n"))
end)
return true
end
function GAL.bukuTulis(daftar)
return GAL.bukuTulisKe(GAL.BERKAS_KAPAL, daftar)
end
function GAL.kunciBoss(lokal)
return (lokal and "L:" or "") .. (GAL.seed() or "")
end
function GAL.simpanBoss()
if not GAL.geserBoss then return false end
local kunci = GAL.kunciBoss(GAL.geserBossLokal)
local lama = GAL.kunciBoss(not GAL.geserBossLokal)
local baru = { { kunci = kunci, pos = GAL.geserBoss } }
for _, e in ipairs(GAL.bukuBacaDari(GAL.BERKAS)) do
if e.kunci ~= kunci and e.kunci ~= lama then baru[#baru+1] = e end
end
return GAL.bukuTulisKe(GAL.BERKAS, baru) == true
end
function GAL.muatBoss()
local daftar = GAL.bukuBacaDari(GAL.BERKAS)
for _, cari in ipairs({ GAL.kunciBoss(true), GAL.kunciBoss(false), "L:" }) do
for _, e in ipairs(daftar) do
local cocok = (cari == "L:")
and (string.sub(e.kunci, 1, 2) == "L:")
or (e.kunci == cari)
if cocok then
GAL.geserBoss = e.pos
GAL.geserBossLokal = (string.sub(e.kunci, 1, 2) == "L:")
return e.pos
end
end
end
return nil
end
GAL.SAMA = 200
function GAL.simpanKapal(pos)
if not pos then return end
if pos.Y < 0 then return end
local lama = GAL.titikSesi
if lama == nil and GAL.bukuBaca then
local kunci = GAL.seed() or ""
for _, e in ipairs(GAL.bukuBaca()) do
if e.kunci == kunci then lama = e.pos break end
end
end
if lama then
local dx, dz = pos.X - lama.X, pos.Z - lama.Z
if math.sqrt(dx * dx + dz * dz) <= GAL.SAMA and pos.Y < lama.Y then
GAL.titikSesi = lama
return
end
end
GAL.titikSesi = pos
if typeof(writefile) ~= "function" then return end
if (os.clock() - GAL.simpanKapalT) < 10 then return end
GAL.simpanKapalT = os.clock()
local kunci = GAL.seed() or ""
local daftar = GAL.bukuBaca()
local baru = { { kunci = kunci, pos = pos } }
for _, e in ipairs(daftar) do
if e.kunci ~= kunci then baru[#baru+1] = e end
end
GAL.bukuTulis(baru)
end
function GAL.titikCalon()
local out = {}
local sudah = {}
local function tambah(p)
if not p then return end
local k = string.format("%.0f,%.0f", p.X, p.Z)
if sudah[k] then return end
sudah[k] = true
out[#out+1] = p
end
tambah(GAL.titikSesi)
local kunci = GAL.seed()
local daftar = GAL.bukuBaca()
for _, e in ipairs(daftar) do
if kunci and e.kunci == kunci then tambah(e.pos) end
end
local n = 0
for _, e in ipairs(daftar) do
if not (kunci and e.kunci == kunci) then
tambah(e.pos)
n = n + 1
if n >= 4 then break end
end
end
return out
end
task.spawn(function()
while alive do
task.wait(2)
local g = GAL.luar()
if g then
local pos = GAL.titik(g)
if pos then pcall(GAL.simpanKapal, pos) end
end
end
end)
function GAL.pivotDalam()
local d = GAL.dalam()
if not d then return nil end
local ok, cf = pcall(function() return d:GetPivot() end)
if ok and cf then return cf end
return nil
end
function GAL.rekamBoss()
local hp = hrp()
local d = GAL.dalam()
if not (hp and d) then
say("galeon: berdirilah di dalam galeon dulu")
return false
end
GAL.geserBoss, GAL.geserBossLokal = nil, false
local cf = GAL.pivotDalam()
if cf then
local ok, lok = pcall(function() return cf:PointToObjectSpace(hp.Position) end)
if ok and lok then
GAL.geserBoss = lok
GAL.geserBossLokal = true
end
end
if not GAL.geserBoss then
local pangkal = GAL.titik(d)
if not pangkal then
say("galeon: berdirilah di dalam galeon dulu")
return false
end
GAL.geserBoss = hp.Position - pangkal
end
if GAL.simpanBoss() then
say(GAL.geserBossLokal
and "galeon: petak pemicu boss direkam dan tersimpan"
or "galeon: petak pemicu boss tersimpan dalam bentuk lama, arah kapal tidak terbaca")
else
say("galeon: petak pemicu boss direkam untuk sesi ini, berkas tidak bisa ditulis")
end
return true
end
function GAL.titikBoss()
local g = GAL.geserBoss or GAL.muatBoss()
if not g then return nil end
if GAL.geserBossLokal then
local cf = GAL.pivotDalam()
if cf then
local ok, p = pcall(function() return cf:PointToWorldSpace(g) end)
if ok and p then return p end
end
return nil
end
local pangkal = GAL.titik(GAL.dalam())
if pangkal then return pangkal + g end
return nil
end
function GAL.tahapBoss()
local d = GAL.dalam()
local r3 = d and d:FindFirstChild("Room3EnemySpawns")
local bos = r3 and r3:FindFirstChild("Boss")
local pos = GAL.titik(bos)
if not pos then
local hp = hrp()
pos = hp and hp.Position or nil
end
if not pos then return false end
local sudah = function() return GAL.bossAda() end
local ex = d and d:FindFirstChild("ExitPortal")
local turun = GAL.titikBoss() or GAL.titik(ex) or pos
GAL.kata("teleport ke petak pemicu boss")
for _ = 1, 6 do
if not GAL.on then return false end
if GAL.bossAda() then break end
GAL.ke(turun, 4)
task.wait(1)
end
GAL.tunggu(sudah, 20, "boss lahir")
GAL.bersih(pos, 260, 5, "boss")
return true
end
function GAL.tahapHadiah()
local hp = hrp()
if not hp then return true end
local ef = Workspace:FindFirstChild("Effects")
for _, m in ipairs(ef and ef:GetChildren() or {}) do
for _, pr in ipairs(m:GetDescendants()) do
if pr:IsA("ProximityPrompt") and pr.ActionText == "Unlock" then
local prt = pr.Parent
local pos = prt and prt:IsA("BasePart") and prt.Position
or GAL.titik(m)
if pos and (pos - hp.Position).Magnitude < 600 then
GAL.kata("mengambil hadiah boss")
GAL.ke(pos, 5)
task.wait(0.8)
GAL.tekan(pr)
task.wait(0.8)
return true
end
end
end
end
return true
end
function GAL.titikKembali()
if GAL.titikPulang then return GAL.titikPulang, true end
return titikAntar("bonfire"), false
end
function GAL.keApi()
local titik, milikPemain = GAL.titikKembali()
if not titik then return false end
GAL.ke(titik, 2)
GAL.kata(milikPemain and "pulang ke titik awal Anda" or "pulang ke api unggun")
return true
end
function GAL.tahapKeluar()
if not GAL.diDalam() then
GAL.keApi()
return true
end
local api = GAL.titikKembali()
if api then
GAL.kata("mencoba keluar langsung tanpa portal")
GAL.ke(api, 2)
task.wait(1.5)
if not GAL.diDalam() then
GAL.kata("keluar langsung berhasil, sudah di titik pulang")
return true
end
GAL.kata("keluar langsung ditolak, memakai portal")
end
local d = GAL.dalam()
local ex = d and d:FindFirstChild("ExitPortal")
local pos = GAL.titik(ex)
if not pos then
GAL.kata("portal keluar tidak ketemu")
return false
end
GAL.kata("keluar lewat portal")
for _ = 1, 8 do
if not GAL.on then return false end
if not GAL.diDalam() then
GAL.keApi()
return true
end
GAL.ke(pos, 6)
task.wait(0.6)
GAL.tekan(ex:FindFirstChildWhichIsA("ProximityPrompt", true))
task.wait(1.2)
end
if GAL.diDalam() then return false end
GAL.keApi()
return true
end
function GAL.rekamTitik()
local b = GAL.lonceng()
local pos = GAL.titik(b)
local hp = hrp()
if not (pos and hp) then return end
if (hp.Position - pos).Magnitude <= 25 then
GAL.titikTunggu = hp.Position
end
end
function GAL.titikDepan()
if GAL.titikTunggu then return GAL.titikTunggu end
local b = GAL.lonceng()
local pos = GAL.titik(b)
if not pos then return nil end
local hp = hrp()
local arah = Vector3.new(0, 0, 6)
if hp then
local d = hp.Position - pos
d = Vector3.new(d.X, 0, d.Z)
if d.Magnitude > 1 then arah = d.Unit * 6 end
end
local calon = pos + arah
local prm = RaycastParams.new()
prm.FilterType = Enum.RaycastFilterType.Exclude
prm.FilterDescendantsInstances = { char() }
local kena = Workspace:Raycast(calon + Vector3.new(0, 20, 0),
Vector3.new(0, -60, 0), prm)
if kena then return kena.Position + Vector3.new(0, 3, 0) end
return calon
end
function GAL.keLonceng()
local t = GAL.titikDepan()
if not t then return false end
return GAL.ke(t, 0)
end
function GAL.tahapTenggelam()
GAL.kata("menunggu kabar galeon tenggelam")
local cek = 0
local sejak = os.clock()
local pernahTerbaca = (GAL.luar() ~= nil)
local titikKapal = pernahTerbaca and GAL.titik(GAL.luar()) or nil
while GAL.on do
if GAL.tenggelamAt > sejak then
GAL.kata("kapal tenggelam, siap membunyikan lonceng lagi")
return true
end
if GAL.luar() ~= nil then
pernahTerbaca = true
titikKapal = GAL.titik(GAL.luar()) or titikKapal
if GAL.simpanKapal then pcall(GAL.simpanKapal, titikKapal) end
elseif pernahTerbaca and titikKapal then
local hp = hrp()
if hp and (hp.Position - titikKapal).Magnitude <= 500 then
GAL.kata("kapal lenyap dari dekat, dihitung tenggelam")
return true
end
end
if GAL.diDalam() then
GAL.kata("masih di dalam galeon, keluar dulu")
GAL.keApi()
end
cek = cek + 1
if cek > 1200 then
GAL.kata("tenggelam tidak datang, mencoba ulang")
return false
end
task.wait(0.5)
end
return false
end
GAL.URUT = {
{ "1 Lonceng",      function() return GAL.tahapLonceng() end },
{ "2 Masuk galeon", function() return GAL.tahapMasuk() end },
{ "3 Penjaga",      function() return GAL.tahapPenjaga() end },
{ "4 Kotak warna",  function() return GAL.tahapKotak() end },
{ "5 Boss",         function() return GAL.tahapBoss() end },
{ "6 Hadiah",       function() return GAL.tahapHadiah() end },
{ "7 Keluar",       function() return GAL.tahapKeluar() end },
{ "8 Tenggelam",    function() return GAL.tahapTenggelam() end },
}
GAL.keadaan = function()
if not GAL.on then return AUX.tr("mati") end
local t = GAL.URUT[GAL.tahap]
return string.format("%s . %s", t and AUX.tr(t[1]) or AUX.tr("siap"),
AUX.tr(GAL.pesan))
end
GAL.jamTampil = function()
if not GAL.on then return "-" end
return GAL.jam()
end
GAL.diagnosa = function()
local ic = Workspace:FindFirstChild("IslandContainer")
local g = ic and ic:FindFirstChild("GhostGalleon") or nil
local kelas, anak, bagian = "-", "-", nil
if g then
pcall(function() kelas = g.ClassName end)
pcall(function() anak = tostring(#g:GetChildren()) end)
local bp = g:FindFirstChildWhichIsA("BasePart", true)
bagian = bp and bp.Name or nil
end
return string.format("%s . %s . %s %s . %s %s",
AUX.tr(ic and "wadah ada" or "wadah tidak ada"),
g and (AUX.tr("galeon ada") .. ", " .. tostring(kelas))
or AUX.tr("galeon tidak ada"),
tostring(anak), AUX.tr("anak"),
AUX.tr("bagian"), bagian and tostring(bagian) or AUX.tr("tidak ada"))
end
GAL.diagnosa2 = function()
local ic = Workspace:FindFirstChild("IslandContainer")
local g = ic and ic:FindFirstChild("GhostGalleon") or nil
local pv = g and GAL.titik(g) or nil
local pivot = pv and string.format("%d, %d, %d",
math.floor(pv.X), math.floor(pv.Y), math.floor(pv.Z))
or AUX.tr("gagal")
local jarak = "-"
local hp = hrp()
if hp and pv then
jarak = string.format("%d st", math.floor((pv - hp.Position).Magnitude))
end
local str, rad = "?", "?"
pcall(function()
str = AUX.tr(Workspace.StreamingEnabled and "hidup" or "mati")
end)
pcall(function() rad = tostring(Workspace.StreamingTargetRadius) end)
return string.format("%s %s . %s %s . %s %s r%s . seed %s",
AUX.tr("pivot"), pivot, AUX.tr("jarak"), jarak,
AUX.tr("streaming"), str, rad,
tostring(GAL.seed and GAL.seed() or "-"))
end
GAL.diagnosa3 = function()
local calon = GAL.titikCalon and GAL.titikCalon() or {}
local p = calon[1]
local buku = GAL.bukuBaca and GAL.bukuBaca() or {}
if not p then
return string.format("%s . %d %s",
AUX.tr("belum ada titik tersimpan"), #buku, AUX.tr("peta tercatat"))
end
return string.format("%s %d, %d, %d . %d %s",
AUX.tr("ingat"), math.floor(p.X), math.floor(p.Y), math.floor(p.Z),
#buku, AUX.tr("peta tercatat"))
end
GAL.stop = function()
GAL.on = false
GAL.jalan = false
GAL.tahap = 0
end
task.spawn(function()
while true do
if not alive then GAL.stop() return end
if GAL.on and not S.GalleonRun then GAL.on = false end
task.wait(0.3)
end
end)
task.spawn(function()
while alive do
AUX.awasi("galeon penjaga", function()
if S.GalleonRun and not GAL.jalan then
GAL.jalan, GAL.on = true, true
GAL.putaran = GAL.putaran + 1
local hpM = hrp()
GAL.titikPulang = hpM and hpM.Position or nil
GAL.rekamTitik()
GAL.kata("larian dimulai")
while GAL.on and S.GalleonRun and alive do
for i, t in ipairs(GAL.URUT) do
if not (GAL.on and S.GalleonRun and alive) then break end
GAL.tahap = i
local ok, hasil = pcall(t[2])
if not ok then
GAL.kata(t[1] .. " error: " .. tostring(hasil))
task.wait(2)
break
end
if hasil == false then
GAL.kata(t[1] .. " gagal, mengulang dari lonceng")
task.wait(2)
break
end
task.wait(0.5)
end
GAL.putaran = GAL.putaran + 1
task.wait(1)
end
GAL.on, GAL.jalan, GAL.tahap = false, false, 0
GAL.kata("mati")
elseif (not S.GalleonRun) and GAL.on then
GAL.on = false
end
end)
task.wait(0.4)
end
end)
local MAT = { NAIK = 2.5, toolLama = nil,
pesan = "mati", masuk = 0, olah = 0, bakar = 0,
golongan = { Wood = 0, Metal = 0, Goo = 0 },
jangan = {} }
MAT.SABAR = 12
function MAT.tandai(m)
MAT.jangan[m] = os.clock()
end
function MAT.terlarang(m)
local t = MAT.jangan[m]
if not t then return false end
if (os.clock() - t) > MAT.SABAR then
MAT.jangan[m] = nil
return false
end
return true
end
function MAT.kata(t)
MAT.pesan = t
say("bahan: %s", t)
return nil
end
function MAT.jenis(m)
local r = m:GetAttribute("Resource")
if type(r) == "string" and r ~= "" then return r end
return nil
end
function MAT.petiKah(m)
if m:GetAttribute("Resource") ~= nil then return false end
local f = m:GetAttribute("BonfireFuel")
if type(f) == "number" and f > 0 then return false end
local nm = string.lower(tostring(m:GetAttribute("Item") or m.Name))
return string.find(nm, "crate", 1, true) ~= nil
or string.find(nm, "chest", 1, true) ~= nil
end
function MAT.bakarBisa(m)
local f = m:GetAttribute("BonfireFuel")
return type(f) == "number" and f > 0
end
function MAT.lolos(m, mode)
if m:GetAttribute("PuzzleCrate") == true then return false end
local r = MAT.jenis(m)
if mode == "bakar" then return MAT.bakarBisa(m) end
if mode == "olah" then return r ~= nil or MAT.petiKah(m) end
if not r then return HID.sackFuel == true and MAT.bakarBisa(m) end
if r == "Wood" and HID.sackWood then return true end
if r == "Metal" and HID.sackMetal then return true end
if r == "Goo" and HID.sackGoo then return true end
if HID.sackFuel and MAT.bakarBisa(m) then return true end
return false
end
function MAT.daftar(mode, jangkauan)
local hp = hrp()
if not hp then return {} end
local df = Workspace:FindFirstChild("DebrisField")
local out = {}
for _, m in ipairs(df and df:GetChildren() or {}) do
if MAT.lolos(m, mode) and not MAT.terlarang(m) then
local p = nil
local ok = pcall(function() p = m:GetPivot().Position end)
if not ok or not p then
local b = m:FindFirstChildWhichIsA("BasePart", true)
p = b and b.Position or nil
end
if p and (p - hp.Position).Magnitude <= jangkauan then
out[#out+1] = { m = m, p = p,
d = (p - hp.Position).Magnitude }
end
end
end
table.sort(out, function(a, b) return a.d < b.d end)
return out
end
function MAT.bacaJumlah()
local pg = LP:FindFirstChildOfClass("PlayerGui")
local ui = pg and pg:FindFirstChild("JournalUI")
if not ui then return end
for _, nama in ipairs({ "Wood", "Metal", "Goo" }) do
local lbl = nil
pcall(function()
for _, d in ipairs(ui:GetDescendants()) do
if d:IsA("TextLabel") and d.Name == "Count"
and d.Parent and d.Parent.Name == nama then
lbl = d
break
end
end
end)
if lbl then
local n = tonumber(string.match(tostring(lbl.Text), "%d+"))
if n then MAT.golongan[nama] = n end
end
end
end
function MAT.mesin(nama)
local si = Workspace:FindFirstChild("SpawnIsland")
local b = si and si:FindFirstChild(nama)
if not b then return nil, nil end
local p = nil
pcall(function() p = b:GetPivot().Position end)
if not p then return b, nil end
local naik = MAT.NAIK_BAKAR
if nama == "Grinder" then naik = MAT.NAIK end
local mulut = b:FindFirstChild("Grinding")
if mulut then
local mp = nil
for _, d in ipairs(mulut:GetDescendants()) do
if d:IsA("BasePart") then mp = d.Position break end
end
if not mp then
local ok2, pv2 = pcall(function() return mulut:GetPivot().Position end)
if ok2 and pv2 and pv2.Magnitude > 1 then mp = pv2 end
end
if mp then return b, Vector3.new(mp.X, p.Y + naik, mp.Z) end
end
return b, p + Vector3.new(0, naik, 0)
end
function MAT.titikDepan(b, titik)
if not (b and titik) then return nil end
local hp = hrp()
local arah = nil
if hp then
local d = hp.Position - titik
d = Vector3.new(d.X, 0, d.Z)
if d.Magnitude > 1 then arah = d.Unit end
end
if not arah then arah = Vector3.new(0, 0, 1) end
local ok, ukur = pcall(function() return b:GetExtentsSize() end)
local lebar = (ok and ukur) and math.max(ukur.X, ukur.Z) * 0.5 or 4
return titik + arah * (lebar + 3) - Vector3.new(0, MAT.NAIK_BAKAR, 0)
end
function MAT.tasKeAtas(titik)
local c = char()
if not (c and titik) then return false end
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") and string.find(string.lower(t.Name), "sack", 1, true) then
local h = t:FindFirstChild("Handle")
or t:FindFirstChildWhichIsA("BasePart", true)
if h then
local ok = pcall(function()
h.CFrame = CFrame.new(titik)
h.AssemblyLinearVelocity = Vector3.new()
end)
return ok
end
end
end
return false
end
function MAT.bukaPeti(jangkauan)
local hp = hrp()
if not hp then return 0 end
local df = Workspace:FindFirstChild("DebrisField")
local n = 0
for _, m in ipairs(df and df:GetChildren() or {}) do
if not alive then break end
if MAT.petiKah(m) then
local b = m:FindFirstChildWhichIsA("BasePart", true)
if b and (b.Position - hp.Position).Magnitude <= (jangkauan or 30) then
local pr = m:FindFirstChildWhichIsA("ProximityPrompt", true)
if pr and type(fireproximityprompt) == "function" then
pcall(fireproximityprompt, pr)
else
pcall(function() invoke("OpenChest", m) end)
end
n = n + 1
task.wait(0.1)
end
end
end
if n > 0 then MAT.peti = (MAT.peti or 0) + n end
return n
end
function MAT.cariHarpoon()
local c = char()
for _, t in ipairs(c and c:GetChildren() or {}) do
if t:IsA("Tool") and t.Name == "Harpoon" then return t, true end
end
local bp = LP:FindFirstChildOfClass("Backpack")
for _, t in ipairs(bp and bp:GetChildren() or {}) do
if t:IsA("Tool") and t.Name == "Harpoon" then return t, false end
end
return nil, false
end
function MAT.pegangHarpoon()
return select(2, MAT.cariHarpoon()) == true
end
function MAT.kembalikanTool()
local nama = MAT.toolLama
MAT.toolLama = nil
if not nama then return end
local c = char()
local bp = LP:FindFirstChildOfClass("Backpack")
if not (c and bp) then return end
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") and t.Name == "Harpoon" then
pcall(function() t.Parent = bp end)
end
end
for _, t in ipairs(bp:GetChildren()) do
if t:IsA("Tool") and t.Name == nama then
pcall(function() t.Parent = c end)
return
end
end
end
function MAT.tarik(m)
local pos = nil
pcall(function() pos = m:GetPivot().Position end)
if not pos then return false end
local ok, hasil = invoke("ToolReplicator", "Harpoon", "Grab", m, pos)
return ok and hasil ~= false
end
function MAT.antarJauh(m, titik)
if not (m and m.Parent and titik) then return false end
MAT.tandai(m)
for coba = 1, 6 do
if not (alive and m.Parent) then break end
if coba == 1 or (coba % 2) == 1 then
MAT.tarik(m)
task.wait(0.6)
end
local part = partUtama(m)
if not part then break end
for _ = 1, 4 do
if not m.Parent then break end
pcall(function()
m:PivotTo(CFrame.new(titik))
part.AssemblyLinearVelocity = Vector3.new()
part.AssemblyAngularVelocity = Vector3.new()
end)
task.wait()
end
fire("GiveUpOwnership", part)
task.wait(0.12)
if not m.Parent then
MAT.antar = (MAT.antar or 0) + 1
return true
end
end
if not m.Parent then
MAT.antar = (MAT.antar or 0) + 1
return true
end
return false
end
function MAT.jauhTerus(nama, label, mode, hidup)
local _, titik = MAT.mesin(nama)
if not titik then
MAT.kata(nama .. " tidak ketemu di pulau")
task.wait(3)
return 0
end
if not MAT.pegangHarpoon() then
MAT.kata("pegang Harpoon dulu, selama tidak dipegang tidak ada yang terkirim")
task.wait(2)
return 0
end
local n = 0
local jalan = true
MAT.antre = {}
MAT.antreN = 0
local UMUR = 0.8
local BATAS = 150
task.spawn(function()
while alive and hidup() and jalan do
local daftar = MAT.daftar(mode, HID.tasRange or 2000)
if #daftar == 0 then
task.wait(1)
else
for _, it in ipairs(daftar) do
if not (alive and hidup() and jalan) then break end
if MAT.antreN < BATAS and not MAT.antre[it.m] then
MAT.tandai(it.m)
MAT.tarik(it.m)
MAT.antre[it.m] = os.clock()
MAT.antreN = MAT.antreN + 1
task.wait(0.06)
end
end
end
task.wait(0.05)
end
end)
while alive and hidup() do
local _, titikKini = MAT.mesin(nama)
titik = titikKini or titik
local sisa, muda = 0, 0
for m, t in pairs(MAT.antre) do
local umur = os.clock() - t
if not m.Parent then
MAT.antre[m] = nil
MAT.antreN = MAT.antreN - 1
n = n + 1
MAT.antar = (MAT.antar or 0) + 1
elseif umur >= UMUR then
sisa = sisa + 1
local part = partUtama(m)
if part then
pcall(function()
m:PivotTo(CFrame.new(titik))
part.AssemblyLinearVelocity = Vector3.new()
part.AssemblyAngularVelocity = Vector3.new()
end)
fire("GiveUpOwnership", part)
end
if umur > 20 then
MAT.antre[m] = nil
MAT.antreN = MAT.antreN - 1
elseif umur > 4 then
MAT.tarik(m)
MAT.antre[m] = os.clock() - UMUR * 0.5
end
else
muda = muda + 1
end
end
if nama == "Grinder" then MAT.bukaPeti(HID.tasRange or 2000) end
MAT.pesan = string.format(AUX.tr("%s jauh, %d ditarik, %d siap, %d terkirim"),
label, muda + sisa, sisa, n)
if (os.clock() - (MAT.lapor or 0)) > 2 then
MAT.lapor = os.clock()
say("bahan: %s", MAT.pesan)
end
if not MAT.pegangHarpoon() then
MAT.kata("harpoon tidak dipegang, pengiriman dijeda")
task.wait(1)
end
task.wait(0.1)
end
jalan = false
MAT.antre = {}
MAT.antreN = 0
MAT.kembalikanTool()
return n
end
MAT.MERAH = Color3.fromRGB(170, 0, 0)
function MAT.warnaSama(a, b)
if not (a and b) then return false end
return math.abs(a.R - b.R) < 0.12
and math.abs(a.G - b.G) < 0.12
and math.abs(a.B - b.B) < 0.12
end
function MAT.pulauTuas()
local ic = Workspace:FindFirstChild("IslandContainer")
if not ic then return nil end
local hp = hrp()
local baik, dekat = nil, math.huge
for _, pulau in ipairs(ic:GetChildren()) do
local aksi = nil
pcall(function() aksi = pulau:GetAttribute("Action") end)
if aksi == "Lever" and pulau:FindFirstChild("LeverSpawns") then
local pv = AUX.pivotOf(pulau)
local d = (hp and pv) and (pv - hp.Position).Magnitude or 0
if d < dekat then baik, dekat = pulau, d end
end
end
return baik
end
function MAT.tuasMerah(pulau)
local out = {}
local ls = pulau and pulau:FindFirstChild("LeverSpawns")
if not ls then return out end
for _, tuas in ipairs(ls:GetChildren()) do
local h = tuas:FindFirstChild("Handle")
local kain = h and h:FindFirstChild("Cloth")
local arm = h and h:FindFirstChild("Arm")
local pr = arm and arm:FindFirstChildWhichIsA("ProximityPrompt")
if kain and arm and pr then
local merah = false
for _, d in ipairs(kain:GetChildren()) do
if d:IsA("BasePart") and MAT.warnaSama(d.Color, MAT.MERAH) then
merah = true
break
end
end
if merah then
out[#out+1] = { m = tuas, pr = pr, p = arm.Position }
end
end
end
return out
end
function MAT.tarikTuas(t)
if not (t and t.pr and t.pr.Parent) then return false end
if DUNG.keTitik then DUNG.keTitik(t.p, 4) end
task.wait(0.25)
if type(fireproximityprompt) ~= "function" then
MAT.kata("executor ini tidak punya fireproximityprompt")
return false
end
pcall(function()
if t.pr.RequiresLineOfSight then t.pr.RequiresLineOfSight = false end
end)
local ok = pcall(fireproximityprompt, t.pr, 0.5)
if not ok then ok = pcall(fireproximityprompt, t.pr) end
return ok
end
function MAT.generator()
local si = Workspace:FindFirstChild("SpawnIsland")
local cr = si and si:FindFirstChild("Crafted")
local out = {}
for _, b in ipairs(cr and cr:GetChildren() or {}) do
if string.find(b.Name, "Goo Generator", 1, true) then
local body = b:FindFirstChild("Body")
local att = body and body:FindFirstChild("ACTIVATE")
local pr = att and att:FindFirstChildWhichIsA("ProximityPrompt")
if pr then out[#out+1] = { m = b, pr = pr, p = AUX.pivotOf(b) } end
end
end
return out
end
MAT.GENJEDA = 30
MAT.GENPUTARAN = 4
MAT.genLalu = {}
function MAT.genSiap()
local out = {}
for _, g in ipairs(MAT.generator()) do
local lalu = MAT.genLalu[g.m]
if not lalu or (os.clock() - lalu) >= MAT.GENJEDA then
out[#out+1] = g
end
end
return out
end
function MAT.pakaiGenerator()
local siap = MAT.genSiap()
if #siap == 0 then return 0 end
local n = 0
for _, g in ipairs(siap) do
if not (alive and S.LadangGoo) then break end
if g.p and DUNG.keTitik then DUNG.keTitik(g.p, 5) end
task.wait(0.3)
local ok = false
pcall(function()
if g.pr.RequiresLineOfSight then g.pr.RequiresLineOfSight = false end
end)
if type(fireproximityprompt) == "function" then
ok = pcall(fireproximityprompt, g.pr, 1)
if not ok then ok = pcall(fireproximityprompt, g.pr) end
end
fire("Interact", g.m)
MAT.genLalu[g.m] = os.clock()
if ok then n = n + 1 end
task.wait(0.4)
end
MAT.gen = (MAT.gen or 0) + n
return n
end
function MAT.ladangTerus(hidup)
local pulau = MAT.pulauTuas()
if not pulau then
MAT.kata("pulau tuas tidak ketemu, dekati dulu pulaunya")
task.wait(4)
return 0
end
local tuas = MAT.tuasMerah(pulau)
if #tuas == 0 then
MAT.kata("tidak ada tuas berkain merah di pulau ini")
task.wait(4)
return 0
end
local n = 0
local i = 0
local putaran = 0
while alive and hidup() do
i = i + 1
if i > #tuas then
i = 1
putaran = putaran + 1
local lagi = MAT.tuasMerah(pulau)
if #lagi > 0 then tuas = lagi end
end
local t = tuas[i]
if t and t.m and t.m.Parent then
if MAT.tarikTuas(t) then n = n + 1 end
end
MAT.ladang = n
MAT.pesan = string.format(AUX.tr("ladang goo, %d tuas merah, %d tarikan, %d generator"),
#tuas, n, MAT.gen or 0)
if (os.clock() - (MAT.lapor or 0)) > 2 then
MAT.lapor = os.clock()
say("bahan: %s", MAT.pesan)
end
task.wait(1.2)
if i == #tuas and putaran > 0
and (putaran % MAT.GENPUTARAN) == 0 then
MAT.pakaiGenerator()
end
end
return n
end
task.spawn(function()
while alive do
if S.LadangGoo then
MAT.ladangTerus(function() return S.LadangGoo end)
task.wait(0.5)
else
task.wait(0.4)
end
end
end)
function MAT.titikMesin()
local pilih = HID.antarKe or "mati"
if pilih == "mati" then return nil end
local nama = (pilih == "bonfire") and "Bonfire" or "Grinder"
local _, titik = MAT.mesin(nama)
return titik, nama
end
function MAT.antarSatu(m)
local titik, nama = MAT.titikMesin()
if not titik then return false end
if nama == "Bonfire" then
if not MAT.bakarBisa(m) then return false end
else
if MAT.jenis(m) == nil then return false end
end
if not MAT.pegangHarpoon() then return false end
return MAT.antarJauh(m, titik)
end
do
local df = Workspace:FindFirstChild("DebrisField")
local function pasang(f)
bind(f.ChildAdded, function(m)
if not alive then return end
local hpA = hrp()
local pA = partUtama(m)
if hpA and pA and (pA.Position - hpA.Position).Magnitude <= 25 then
MAT.tandai(m)
end
if HID.antarKe == "mati" then return end
task.delay(0.1, function()
if not (alive and m.Parent) then return end
if HID.antarKe == "mati" then return end
local hp = hrp()
local part = partUtama(m)
if not (hp and part) then return end
if (part.Position - hp.Position).Magnitude > 25 then return end
pcall(MAT.antarSatu, m)
end)
end)
end
if df then
pasang(df)
else
bind(Workspace.ChildAdded, function(c)
if c.Name == "DebrisField" then pasang(c) end
end)
end
end
MAT.tampil = function()
return string.format(AUX.tr("%s . kayu %d, logam %d, goo %d"), AUX.tr(MAT.pesan),
MAT.golongan.Wood or 0, MAT.golongan.Metal or 0,
MAT.golongan.Goo or 0)
end
function MAT.muat()
local c = char()
local bp = LP:FindFirstChildOfClass("Backpack")
local wadah = {}
if c then wadah[#wadah+1] = c end
if bp then wadah[#wadah+1] = bp end
for _, w in ipairs(wadah) do
for _, t in ipairs(w and w:GetChildren() or {}) do
if t:IsA("Tool") and string.find(string.lower(t.Name), "sack", 1, true) then
local m = t:GetAttribute("Max")
if type(m) == "number" and m > 0 then return math.floor(m) end
end
end
end
return 5
end
function MAT.sapu(mode, hidup, batas)
local jauh = HID.tasRange or 150
local d = MAT.daftar(mode, jauh)
local n = 0
for _, a in ipairs(d) do
if not (alive and hidup()) then break end
if batas and n >= batas then break end
if a.m.Parent then
fire("StoreItem", a.m)
n = n + 1
task.wait(0.06)
end
end
MAT.masuk = MAT.masuk + n
return n
end
task.spawn(function()
while alive do
if S.AutoSack then
local n = MAT.sapu("pilih", function() return S.AutoSack end,
MAT.muat())
if n == 0 then
MAT.kata("tidak ada bahan dalam jangkauan")
task.wait(3)
else
MAT.kata(string.format("%d bahan dikirim ke tas", n))
task.wait(1.5)
end
else
task.wait(0.5)
end
end
end)
MAT.NAIK = 6
MAT.NAIK_BAKAR = 8
function MAT.pegangTas()
local c = char()
for _, t in ipairs(c and c:GetChildren() or {}) do
if t:IsA("Tool") and string.find(string.lower(t.Name), "sack", 1, true) then
return true
end
end
local bp = LP:FindFirstChildOfClass("Backpack")
for _, t in ipairs(bp and bp:GetChildren() or {}) do
if t:IsA("Tool") and string.find(string.lower(t.Name), "sack", 1, true) then
pcall(function() t.Parent = c end)
return true
end
end
return false
end
function MAT.ujiDepan(b, titik, depan, mode, hidup)
if not (b and titik and depan) then return false end
local df = Workspace:FindFirstChild("DebrisField")
if not df then return nil end
if DUNG.keTitik then DUNG.keTitik(depan, 3) end
task.wait(0.8)
if not MAT.pegangTas() then return nil end
if MAT.sapu(mode, hidup, 1) == 0 then
MAT.kata("belum ada barang untuk menguji titik jatuh")
return nil
end
local jatuh = nil
local c = nil
local okc = pcall(function()
c = df.ChildAdded:Connect(function(m)
if jatuh then return end
task.wait(0.15)
local pp = partUtama(m)
if pp and not jatuh then jatuh = pp.Position end
end)
end)
if not okc then return nil end
MAT.tasKeAtas(titik)
fire("DropItem")
local habis = os.clock() + 2.5
while not jatuh and os.clock() < habis do task.wait(0.1) end
pcall(function() c:Disconnect() end)
if not jatuh then
MAT.kata("titik jatuh tidak terukur, berdiri di mulut mesin dulu")
return nil
end
local d = (jatuh - titik).Magnitude
MAT.kata(string.format(
"uji titik jatuh: barang mendarat %d stud dari mulut mesin", math.floor(d + 0.5)))
if d <= 8 then
MAT.kata("berdiri di depan mesin dipakai")
return true
end
MAT.kata("berdiri di depan meleset, kembali berdiri di mulut mesin")
return false
end
function MAT.jalanTerus(nama, label, mode, hidup)
if HID.antarJauh then
return MAT.jauhTerus(nama, label, mode, hidup)
end
local b, titik = MAT.mesin(nama)
if not titik then
MAT.kata(nama .. " tidak ketemu di pulau")
task.wait(3)
return 0
end
local depan = MAT.titikDepan(b, titik)
if MAT.depanOk == nil and depan then
MAT.depanOk = MAT.ujiDepan(b, titik, depan, mode, hidup)
end
local berdiri = (MAT.depanOk == true and depan) or titik
if DUNG.keTitik then DUNG.keTitik(berdiri, 3) end
task.wait(0.8)
if not MAT.pegangTas() then
MAT.kata("tas tidak ada di tangan maupun di ransel")
task.wait(3)
return 0
end
local n = 0
local hampa = 0
while alive and hidup() do
local muat = MAT.muat()
local masuk = MAT.sapu(mode, hidup, muat)
if masuk == 0 then
hampa = hampa + 1
else
hampa = 0
end
if MAT.jauhDariMesin then
MAT.pesan = AUX.tr("jauh dari mesin, isi tas ditahan dulu")
else
for _ = 1, masuk + 1 do
if not (alive and hidup()) then break end
if MAT.depanOk == true then MAT.tasKeAtas(titik) end
fire("DropItem")
n = n + 1
task.wait(0.25)
end
end
if nama == "Grinder" and not MAT.jauhDariMesin then
MAT.bukaPeti(30)
end
MAT.pesan = string.format(AUX.tr("%s, muat %d, %d masuk, %d keluar"), AUX.tr(label),
muat, masuk, n)
if (os.clock() - (MAT.lapor or 0)) > 2 then
MAT.lapor = os.clock()
say("bahan: %s", MAT.pesan)
end
if hampa >= 10 then
task.wait(3)
else
task.wait(0.05)
end
local hp = hrp()
MAT.jauhDariMesin = (hp ~= nil)
and ((hp.Position - titik).Magnitude > 25)
end
return n
end
task.spawn(function()
while alive do
if S.AutoScrap then
MAT.olah = MAT.olah + (MAT.jalanTerus("Grinder", "grinder",
"olah", function() return S.AutoScrap end) or 0)
task.wait(0.5)
else
task.wait(0.5)
end
end
end)
task.spawn(function()
while alive do
if S.AutoBakar then
MAT.bakar = MAT.bakar + (MAT.jalanTerus("Bonfire", "campfire",
"bakar", function() return S.AutoBakar end) or 0)
task.wait(0.5)
else
task.wait(0.5)
end
end
end)
AUX.jadwal("hitung bahan", 2, function()
MAT.bacaJumlah()
local kini = os.clock()
for m, t in pairs(MAT.jangan) do
if (kini - t) > MAT.SABAR or not m.Parent then
MAT.jangan[m] = nil
end
end
end)
local AFK = { jumlah = 0, akhir = 0, mati = {} }
function AFK.tutupBawaan()
local gc = rawget(getgenv(), "getconnections")
if typeof(gc) ~= "function" then return 0 end
local n = 0
pcall(function()
for _, c in ipairs(gc(LP.Idled)) do
if typeof(c) == "table" or typeof(c) == "userdata" then
local ok = pcall(function() c:Disable() end)
if ok then
AFK.mati[#AFK.mati+1] = c
n = n + 1
end
end
end
end)
return n
end
function AFK.bukaBawaan()
for _, c in ipairs(AFK.mati) do
pcall(function() c:Enable() end)
end
AFK.mati = {}
end
bind(LP.Idled, function()
if not S.AntiAFK then return end
pcall(function()
local vu = game:GetService("VirtualUser")
vu:CaptureController()
vu:ClickButton2(Vector2.new())
end)
AFK.jumlah = AFK.jumlah + 1
AFK.akhir = os.clock()
say("anti afk: sentuhan ke-%d", AFK.jumlah)
end)
task.spawn(function()
local lalu = false
while alive do
if S.AntiAFK ~= lalu then
lalu = S.AntiAFK
if S.AntiAFK then
local n = AFK.tutupBawaan()
if n > 0 then
say("anti afk: %d pemutus bawaan dimatikan", n)
else
say("anti afk: memakai sentuhan VirtualUser")
end
else
AFK.bukaBawaan()
end
end
task.wait(1)
end
end)
AFK.tampil = function()
if not S.AntiAFK then return "mati" end
if AFK.jumlah == 0 then return "siaga" end
return string.format(AUX.tr("%d sentuhan, %.0f menit lalu"), AFK.jumlah,
(os.clock() - AFK.akhir) / 60)
end
task.spawn(function()
while alive do
pcall(function()
if not S.AutoShot then hpLalu = {}; task.wait(0.4) return end
local cc = Workspace:FindFirstChild("CreatureContainer")
if not cc then hpLalu = {}; task.wait(0.3) return end
local hidup = {}
local pegang = gunOf(char())
local pamungkas = finishGun()
for _, m in ipairs(cc:GetChildren()) do
if m:IsA("Model") and not string.match(m.Name, "_CLIENT$") then
local nyawa = hpOf(m)
if nyawa then
hidup[m] = nyawa
local lalu = hpLalu[m]
if lalu then
if nyawa < lalu - 0.05 then
local turun = lalu - nyawa
dmgAkum = dmgAkum + turun
if pegang and pamungkas and pegang ~= pamungkas then
if turun > dmgMaksLain then dmgMaksLain = turun end
elseif pegang and pegang == pamungkas then
if turun > dmgPamungkas then dmgPamungkas = turun end
end
end
if lalu > 0 and nyawa <= 0 then
stats.kills = stats.kills + 1
if pegang and pegang == pamungkas then
killPamungkas = killPamungkas + 1
end
end
end
end
end
end
for m, lalu in pairs(hpLalu) do
if hidup[m] == nil and lalu > 0 then
stats.kills = stats.kills + 1
if pegang and pegang == pamungkas then
killPamungkas = killPamungkas + 1
end
end
end
hpLalu = hidup
end)
task.wait(S.AntiLag and 0.2 or 0.12)
end
end)
task.spawn(function()
local nextShot = 0
local lapor = 0
local okJendela, tolakJendela = 0, 0
local function kirim(tool, inst)
if not hidupkah(inst) then return nil end
local ok2, res = shootMany(tool, { inst })
if not ok2 then return nil end
stats.shots = stats.shots + 1
if bacaBalasan(res) == "tolak" then
tolakJendela = tolakJendela + 1
tolakRun = tolakRun + 1
return false
end
okJendela = okJendela + 1
pktAkum = pktAkum + 1
tolakRun = 0
return true
end
local function antar(tool, inst)
if not S.AntiLag then
task.spawn(kirim, tool, inst)
return
end
local q = ALAG.antre
if #q >= ALAG.antreMaks then
ALAG.jatuh = ALAG.jatuh + 1
return
end
q[#q+1] = { tool, inst }
end
for _ = 1, ALAG.utas do
task.spawn(function()
while alive do
local job = nil
if S.AntiLag then job = table.remove(ALAG.antre, 1) end
if job then
pcall(kirim, job[1], job[2])
else
task.wait(S.AntiLag and 0.03 or 0.25)
end
end
end)
end
while alive do
local ok, err = pcall(function()
if not S.AutoShot then task.wait(0.3) return end
if tanganManual and not gunOf(char()) then
mode = "tangan manual"
task.wait(0.3)
return
end
if not network() then mode = "no network"; task.wait(1) return end
local h = hum()
if not h or h.Health <= 0 then task.wait(0.5) return end
local tool = pickGun()
if not tool then mode = "tidak ada senjata"; task.wait(0.5) return end
if not S.ExploitWeapon and AUX.gunBusy(tool) then
mode = "senjata sibuk"; task.wait(0.1) return
end
local list = enemyList()
if #list == 0 then
if tembakAkhir > 0 then
local f = finishGun()
if f and f.Parent ~= char() then pakaiTool(f) end
end
mode = "tidak ada musuh"
task.wait(0.4)
return
end
if os.clock() < nextShot then
if S.AntiLag then
task.wait(math.max(0.01, nextShot - os.clock()))
else
task.wait(0.02)
end
return
end
nextShot = os.clock() + SHOOT_GAP
tembakAkhir = os.clock()
local paket = math.max(1, math.floor(SHOTS_PER))
if SHOT_MODE == "serbu" then
local n = math.min(#list, math.max(1, math.floor(MAX_TARGETS)))
local pamungkas = (LAST_HIT or #list <= 1) and finishGun() or nil
local tutup = {}
if pamungkas then
local satuPaket = AUX.dmgOf(pamungkas)
for _, e in ipairs(list) do
local persenOk = false
if SNIPE_HP > 0 and e.mx and e.mx > 0 then
persenOk = (e.hp / e.mx * 100) <= SNIPE_HP
end
if e.hp <= satuPaket or persenOk then tutup[#tutup+1] = e end
end
table.sort(tutup, function(a, b) return a.hp < b.hp end)
end
if #tutup > 0 then
local t2 = pakaiTool(pamungkas)
if t2 then tool = t2 end
local n2 = math.min(#tutup, n)
for k = 1, n2 do
if not (alive and S.AutoShot) then break end
antar(tool, tutup[k].inst)
end
mode = AUX.tr("tutup ") .. n2 .. AUX.tr(" dengan ") .. pamungkas.Name
else
if ROTASI_GUN then
local semua = daftarGun()
local guns = {}
for i = 1, math.min(2, #semua) do guns[i] = semua[i] end
if #guns > 0 then
gunIdx = (gunIdx % #guns) + 1
local pilih = guns[gunIdx]
if pilih then
if pilih.Parent ~= char() then
local t4 = pakaiTool(pilih)
if t4 then tool = t4 end
else
tool = pilih
end
end
end
end
tolakRun = 0
local sasaran = list
if #tutup > 0 and #tutup < #list then
local tandai = {}
for _, e in ipairs(tutup) do tandai[e.inst] = true end
sasaran = {}
for _, e in ipairs(list) do
if not tandai[e.inst] then sasaran[#sasaran+1] = e end
end
end
local ns = math.min(#sasaran, n)
for k = 1, ns * paket do
if not (alive and S.AutoShot) then break end
local idx = ((rotasi + k - 1) % #sasaran) + 1
antar(tool, sasaran[idx].inst)
end
rotasi = (rotasi + ns) % math.max(#sasaran, 1)
mode = AUX.tr("rotasi ") .. tostring(tool.Name)
end
else
local grup = select(1, AUX.pilihTarget(list, paket))
for _ = 1, paket do
if not (alive and S.AutoShot) then break end
local targets = {}
for _, inst in ipairs(grup) do
if hidupkah(inst) then targets[#targets+1] = inst end
end
if #targets == 0 then break end
task.spawn(function()
local ok2, res, titik = shootMany(tool, targets)
if not ok2 then return end
stats.shots = stats.shots + 1
if bacaBalasan(res) == "tolak" then
tolakJendela = tolakJendela + 1
tolakRun = tolakRun + 1
else
okJendela = okJendela + 1
pktAkum = pktAkum + titik
tolakRun = 0
end
end)
end
mode = AUX.tr("auto shot ") .. SHOT_MODE
end
if os.clock() - lapor >= 2 then
lapor = os.clock()
lajuOk = okJendela / 2
if pktAkum > 0 and dmgAkum > 0 then
DMG_EST = DMG_EST * 0.5 + (dmgAkum / pktAkum) * 0.5
end
if okJendela > 0 or tolakJendela > 0 then
say("%.1f paket/dtk lolos, %d ditolak, damage/paket ~%.0f, magasin %s",
okJendela / 2, tolakJendela, DMG_EST, (select(1, ammoInfo(tool))))
end
if ALAG.jatuh > 0 then
say("antrean penuh, %d paket dilewati", ALAG.jatuh)
ALAG.jatuh = 0
end
okJendela, tolakJendela = 0, 0
dmgAkum, pktAkum = 0, 0
end
end)
AUX.catat("auto shot", ok and nil or err)
if not ok then mode = "err"; say("%s", tostring(err)) end
task.wait(0.02)
end
end)
AUX.jadwal("senjata pamungkas", 0.4, function()
if S.AutoShot and LAST_HIT and not tanganManual
and tembakAkhir > 0
and (os.clock() - tembakAkhir) > 1.5 then
local f = finishGun()
if f and f.Parent ~= char() then pakaiTool(f) end
end
end)
local BOOST = { on = false, lvl = nil, lite = nil, efek = {}, lampu = {},
fps = 0, nF = 0, nT = 0 }
function BOOST.puzzle()
local ic = Workspace:FindFirstChild("IslandContainer")
local cd = ic and ic:FindFirstChild("CorruptDungeon")
return cd and cd:FindFirstChild("Puzzles") or nil
end
function BOOST.matikan(d, pz)
if pz and d:IsDescendantOf(pz) then return end
if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")
or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles") then
if d.Enabled then
BOOST.efek[#BOOST.efek+1] = d
pcall(function() d.Enabled = false end)
end
elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
if d.Enabled then
BOOST.lampu[#BOOST.lampu+1] = d
pcall(function() d.Enabled = false end)
end
end
end
function BOOST.ringan()
if BOOST.lite then return end
local L = { pasca = {}, udara = {} }
L.bayang = Lighting.GlobalShadows
pcall(function() Lighting.GlobalShadows = false end)
for _, e in ipairs(Lighting:GetChildren()) do
if e:IsA("PostEffect") and not e:IsA("ColorCorrectionEffect") then
if e.Enabled then
L.pasca[#L.pasca+1] = e
pcall(function() e.Enabled = false end)
end
elseif e:IsA("Atmosphere") then
L.udara[#L.udara+1] = { e = e, d = e.Density, g = e.Glare }
pcall(function() e.Density = 0; e.Glare = 0 end)
end
end
local tr = Workspace:FindFirstChildOfClass("Terrain")
if tr then
L.air = { gel = tr.WaterWaveSize, laju = tr.WaterWaveSpeed,
pantul = tr.WaterReflectance, hias = tr.Decoration }
pcall(function()
tr.WaterWaveSize = 0
tr.WaterWaveSpeed = 0
tr.WaterReflectance = 0
tr.Decoration = false
end)
end
pcall(function()
local st = settings()
local r = st and st.Rendering
if r then
L.mutu = r.QualityLevel
r.QualityLevel = Enum.QualityLevel.Level01
end
end)
BOOST.lite = L
end
function BOOST.pulihRingan()
local L = BOOST.lite
if not L then return end
BOOST.lite = nil
pcall(function() Lighting.GlobalShadows = L.bayang end)
for _, e in ipairs(L.pasca) do
pcall(function() e.Enabled = true end)
end
for _, u in ipairs(L.udara) do
pcall(function() u.e.Density = u.d; u.e.Glare = u.g end)
end
local tr = Workspace:FindFirstChildOfClass("Terrain")
if tr and L.air then
pcall(function()
tr.WaterWaveSize = L.air.gel
tr.WaterWaveSpeed = L.air.laju
tr.WaterReflectance = L.air.pantul
tr.Decoration = L.air.hias
end)
end
if L.mutu then
pcall(function()
local st = settings()
if st and st.Rendering then st.Rendering.QualityLevel = L.mutu end
end)
end
end
function BOOST.sapu()
local pz = BOOST.puzzle()
local semua = Workspace:GetDescendants()
for i = 1, #semua do
if not BOOST.on then return end
pcall(BOOST.matikan, semua[i], pz)
if i % 400 == 0 then task.wait() end
end
end
function BOOST.pulihSapu()
for _, d in ipairs(BOOST.efek) do
pcall(function() if d.Parent then d.Enabled = true end end)
end
for _, d in ipairs(BOOST.lampu) do
pcall(function() if d.Parent then d.Enabled = true end end)
end
BOOST.efek, BOOST.lampu = {}, {}
end
function BOOST.pulih()
BOOST.pulihRingan()
BOOST.pulihSapu()
end
bind(Workspace.DescendantAdded, function(d)
if not (BOOST.on and BOOST.lvl == "sedang") then return end
pcall(BOOST.matikan, d, BOOST.puzzle())
end)
bind(RunS.Heartbeat, function()
BOOST.nF = BOOST.nF + 1
local now = os.clock()
local lama = now - BOOST.nT
if lama >= 1 then
BOOST.fps = BOOST.nF / lama
BOOST.nF, BOOST.nT = 0, now
end
end)
AUX.jadwal("boost fps", 0.5, function()
local mau = S.BoostFPS
local lvl = tostring(HID.boostLevel or "sedang")
if mau and BOOST.on and lvl ~= BOOST.lvl then
BOOST.on = false
BOOST.pulih()
elseif mau and not BOOST.on then
BOOST.on, BOOST.lvl = true, lvl
BOOST.ringan()
if lvl == "sedang" then BOOST.sapu() end
elseif BOOST.on and not mau then
BOOST.on = false
BOOST.pulih()
end
end)
do
local suaraDtk, suaraN = 0, 0
bind(Workspace.DescendantAdded, function(d)
if not (S.AntiLag and S.AutoShot) then return end
if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")
or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles") then
pcall(function() d.Enabled = false end)
elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
pcall(function() d.Enabled = false end)
elseif d:IsA("Sound") then
local now = os.clock()
if now - suaraDtk >= 1 then suaraDtk, suaraN = now, 0 end
suaraN = suaraN + 1
if suaraN > ALAG.suaraMaks then pcall(function() d.Volume = 0 end) end
end
end)
task.spawn(function()
local on, air = false, nil
while alive do
pcall(function()
local mau = S.AntiLag and S.AutoShot
local tr = Workspace:FindFirstChildOfClass("Terrain")
if mau and not on and tr then
on = true
air = { gel = tr.WaterWaveSize, laju = tr.WaterWaveSpeed,
pantul = tr.WaterReflectance }
tr.WaterWaveSize = 0
tr.WaterWaveSpeed = 0
tr.WaterReflectance = 0
elseif on and not mau then
on = false
if tr and air then
tr.WaterWaveSize = air.gel
tr.WaterWaveSpeed = air.laju
tr.WaterReflectance = air.pantul
end
air = nil
end
end)
task.wait(0.5)
end
end)
end
task.spawn(function()
while alive do
local ok, err = pcall(function()
if not S.Chest then mode = "idle"; task.wait(0.4); return end
if not network() then mode = "no network"; task.wait(1); return end
if AUX.o2Guard() then return end
local targets = AUX.chestTargets()
if #targets == 0 then
mode = "no chests in range"
task.wait(1)
return
end
mode = "chests"
AUX.openOne(targets[1])
end)
AUX.catat("auto chests", ok and nil or err)
if not ok then mode = "err"; say("%s", tostring(err)) end
task.wait(0.15)
end
end)
task.spawn(function()
while alive do
AUX.awasi("peti saat lewat", function()
if not S.ChestLewat then task.wait(0.4) return end
if not network() then task.wait(1) return end
local t = AUX.petiDekat()
if not t then return end
local hp = hrp()
local maks = t.pr.MaxActivationDistance
if type(maks) ~= "number" or maks <= 0 then maks = 10 end
if not hp or (t.pos - hp.Position).Magnitude > (maks * 0.6) then
return
end
AUX.petiTunggu[t.inst] = os.clock() + 1.2
AUX.petiPicu(t)
end)
task.wait(0.15)
end
end)
AUX.promptAsli = setmetatable({}, { __mode = "k" })
AUX.promptCepat = function(pr)
local ok, lama = pcall(function() return pr.HoldDuration end)
if not ok or type(lama) ~= "number" or lama <= 0 then return end
AUX.promptAsli[pr] = lama
pcall(function() pr.HoldDuration = 0 end)
end
task.spawn(function()
local function sapu()
for _, d in ipairs(Workspace:GetDescendants()) do
if d:IsA("ProximityPrompt") then AUX.promptCepat(d) end
end
end
pcall(sapu)
bind(Workspace.DescendantAdded, function(d)
if d:IsA("ProximityPrompt") then AUX.promptCepat(d) end
end)
while alive do
task.wait(20)
pcall(sapu)
end
end)
AUX.KRJ = {
pilih = "Wooden Floor",
jumlah = 1,
jalan = false,
jadi = 0,
minta = 0,
pesan = "",
}
AUX.KRJ.CADANGAN = {
{ "Wooden Floor", 3, 0, 0, 0 },
{ "Torch", 3, 0, 0, 0 },
{ "Wooden Gate", 4, 0, 0, 0 },
{ "Wooden Fence", 4, 0, 0, 0 },
{ "Small Shelter", 5, 1, 0, 0 },
{ "Cooking Pot", 5, 3, 0, 0 },
{ "Dan's Bunker", 20, 20, 0, 5 },
{ "Stephen's Shelter", 40, 40, 0, 10 },
{ "Erik's Study", 10, 10, 0, 0 },
{ "Chuck Wagon", 30, 15, 0, 0 },
{ "Wooden Wall", 5, 0, 0, 0 },
{ "Wooden Stairs", 5, 0, 0, 0 },
{ "Wooden Window", 5, 0, 0, 0 },
{ "Corner Stairs", 5, 0, 0, 0 },
{ "Wooden Door", 6, 0, 0, 0 },
{ "Tree Plot", 7, 0, 0, 0 },
{ "Sundial", 10, 0, 0, 0 },
{ "Radio", 4, 4, 0, 0 },
{ "Wrench", 0, 3, 0, 0 },
{ "Storage Bin", 12, 0, 0, 0 },
{ "Watchtower", 12, 0, 0, 0 },
{ "Sawmill", 10, 2, 0, 0 },
{ "Decorations Table", 9, 3, 0, 0 },
{ "Map Radar", 9, 4, 0, 0 },
{ "Crab Trap", 12, 8, 0, 0 },
{ "Pump Jack", 10, 15, 0, 0 },
{ "Pizza Oven", 30, 10, 0, 0 },
{ "Santa's Grotto", 30, 20, 0, 10 },
{ "Ladder", 3, 0, 0, 0 },
{ "Metal Gate", 0, 5, 0, 0 },
{ "Metal Fence", 0, 5, 0, 0 },
{ "Potion Table", 10, 5, 0, 1 },
{ "Weather Vane", 10, 15, 0, 5 },
{ "Magnet", 10, 30, 0, 0 },
{ "Outpost", 40, 35, 0, 15 },
{ "Metal Floor", 0, 5, 0, 0 },
{ "Metal Door", 0, 5, 0, 0 },
{ "Metal Window", 0, 9, 0, 0 },
{ "Metal Wall", 0, 10, 0, 0 },
{ "Spike Trap", 5, 5, 0, 5 },
{ "Ammo Factory", 30, 20, 0, 4 },
{ "Oil Drill", 35, 20, 0, 5 },
{ "Cannon", 15, 30, 0, 4 },
{ "Galleon Bell", 20, 20, 0, 10 },
{ "Grenade Factory", 30, 20, 0, 4 },
{ "Lightning Rod", 15, 30, 0, 8 },
{ "Kraken Arm", 30, 30, 0, 12 },
{ "Autoturret", 15, 35, 0, 8 },
}
function AUX.krjMenu()
local pg = LP:FindFirstChildOfClass("PlayerGui")
if not pg then return nil end
return pg:FindFirstChild("Crafting")
end
local function krjAngka(lbl)
if not lbl then return nil end
local ok, t = pcall(function() return lbl.Text end)
if not ok then return nil end
return tonumber(string.match(tostring(t), "%d+"))
end
function AUX.krjResep()
local menu = AUX.krjMenu()
if not menu then return nil end
local out, lihat = {}, {}
local ok = pcall(function()
for _, d in ipairs(menu:GetDescendants()) do
if d:IsA("TextLabel") and d.Name == "item" then
local nama = tostring(d.Text or "")
if nama ~= "" and nama ~= "???" then
local kartu, naik = d.Parent, 0
while kartu and naik < 5 do
if kartu:FindFirstChild("Wood", true) then break end
kartu = kartu.Parent
naik = naik + 1
end
if kartu and not lihat[nama] then
lihat[nama] = true
out[#out + 1] = {
nama,
krjAngka(kartu:FindFirstChild("Wood", true)) or 0,
krjAngka(kartu:FindFirstChild("Metal", true)) or 0,
krjAngka(kartu:FindFirstChild("Cloth", true)) or 0,
krjAngka(kartu:FindFirstChild("Goo", true)) or 0,
stok = krjAngka(kartu:FindFirstChild("lbl", true)),
}
end
end
end
end
end)
if not ok or #out == 0 then return nil end
return out
end
function AUX.krjDaftar()
local hidup = AUX.krjResep()
if hidup then AUX.KRJ.terbaca = hidup end
return AUX.KRJ.terbaca or AUX.KRJ.CADANGAN
end
function AUX.krjCari(nama)
for _, r in ipairs(AUX.krjDaftar()) do
if r[1] == nama then return r end
end
return nil
end
function AUX.krjPunya()
return {
Wood = MAT.golongan.Wood,
Metal = MAT.golongan.Metal,
Goo = MAT.golongan.Goo,
Cloth = nil,
}
end
function AUX.krjSanggup(r)
if not r then return nil end
local punya = AUX.krjPunya()
local batas = nil
for i, nama in ipairs({ "Wood", "Metal", "Cloth", "Goo" }) do
local biaya = r[i + 1] or 0
if biaya > 0 then
local ada = punya[nama]
if ada == nil then return nil end
local bisa = math.floor(ada / biaya)
if not batas or bisa < batas then batas = bisa end
end
end
return batas
end
function AUX.krjJalan()
if AUX.KRJ.jalan then return end
local nama = AUX.KRJ.pilih
local n = math.max(1, math.floor(AUX.KRJ.jumlah or 1))
AUX.KRJ.jalan = true
AUX.KRJ.jadi = 0
AUX.KRJ.minta = n
AUX.KRJ.pesan = AUX.tr("mulai membuat")
task.spawn(function()
local tolak = 0
for i = 1, n do
if not alive or not AUX.KRJ.jalan then break end
if not network() then
AUX.KRJ.pesan = AUX.tr("jaringan game belum terbaca")
break
end
local ok, res = invoke("Craft", nama)
if ok and res == true then
tolak = 0
AUX.KRJ.jadi = AUX.KRJ.jadi + 1
AUX.KRJ.pesan = string.format(AUX.tr("jadi %d dari %d"),
AUX.KRJ.jadi, n)
else
tolak = tolak + 1
AUX.KRJ.pesan = string.format(
AUX.tr("ditolak server, sudah jadi %d dari %d"),
AUX.KRJ.jadi, n)
if tolak >= 2 then break end
end
task.wait(0.35)
end
AUX.KRJ.jalan = false
if AUX.KRJ.jadi >= n then
AUX.KRJ.pesan = string.format(AUX.tr("selesai, %d %s dibuat"),
AUX.KRJ.jadi, nama)
say("crafted %d %s", AUX.KRJ.jadi, nama)
end
end)
end
local T = {
bg    = Color3.fromRGB(10, 22, 30),
side  = Color3.fromRGB(7, 16, 22),
card  = Color3.fromRGB(18, 36, 46),
card2 = Color3.fromRGB(26, 50, 62),
text  = Color3.fromRGB(226, 240, 243),
dim   = Color3.fromRGB(186, 208, 216),
acc   = Color3.fromRGB(226, 170, 84),
ok    = Color3.fromRGB(94, 214, 170),
off   = Color3.fromRGB(92, 126, 142),
line  = Color3.fromRGB(32, 60, 74),
cool  = Color3.fromRGB(122, 196, 220),
}
local IKON_ID = "86251509063799"
local IKON = (IKON_ID ~= "") and ("rbxassetid://" .. IKON_ID) or ""
local IKON_SUMBER = {}
if IKON_ID ~= "" then
IKON_SUMBER[1] = "rbxassetid://" .. IKON_ID
IKON_SUMBER[2] = "rbxthumb://type=Asset&id=" .. IKON_ID .. "&w=150&h=150"
end
AUX.ikonUrl = "https://raw.githubusercontent.com/TsalsaCok/"
.. "PotatoHub_TheSea_AntiAFK_V2.lua/refs/heads/main/archhub_ikon.png"
AUX.ikonBerkas = "ArchHub/ikon.png"
AUX.ikonLama = "ArchHub/ikon_v1.png"
AUX.ikonCap = "ArchHub/ikon_cap.txt"
AUX.IKON_UMUR = 86400
AUX.ikonAlasan = "-"
AUX.ikonMasihSegar = function()
if typeof(isfile) ~= "function" or typeof(readfile) ~= "function" then
return false
end
local ok, isi = pcall(function()
if not isfile(AUX.ikonCap) then return nil end
return readfile(AUX.ikonCap)
end)
if not ok then return false end
local bersih = tostring(isi or ""):gsub("%s", "")
local cap = tonumber(bersih)
if type(cap) ~= "number" or cap ~= cap then return false end
return math.abs(os.time() - cap) < AUX.IKON_UMUR
end
AUX.ikonLokal = function()
local ambil = (typeof(getcustomasset) == "function" and getcustomasset)
or (typeof(getsynasset) == "function" and getsynasset)
if not ambil then
AUX.ikonAlasan = "executor tidak punya getcustomasset"
return nil
end
local punya = false
pcall(function()
punya = (typeof(isfile) == "function") and isfile(AUX.ikonBerkas)
end)
pcall(function()
if typeof(delfile) == "function" and typeof(isfile) == "function"
and isfile(AUX.ikonLama) then
delfile(AUX.ikonLama)
end
end)
if not punya or not AUX.ikonMasihSegar() then
if typeof(writefile) ~= "function" then
AUX.ikonAlasan = "executor tidak punya writefile"
return nil
end
pcall(function()
if typeof(isfolder) == "function"
and typeof(makefolder) == "function"
and not isfolder("ArchHub") then
makefolder("ArchHub")
end
end)
local ok, data = pcall(function()
return game:HttpGet(AUX.ikonUrl, true)
end)
local sah = ok and type(data) == "string" and #data >= 200
and string.byte(data, 1) == 137 and string.sub(data, 2, 4) == "PNG"
if not sah then
if not punya then
AUX.ikonAlasan = (ok and type(data) == "string")
and "yang diunduh bukan PNG" or "unduhan gagal"
return nil
end
else
local sama = false
if punya and typeof(readfile) == "function" then
pcall(function() sama = (readfile(AUX.ikonBerkas) == data) end)
end
if not sama and not pcall(writefile, AUX.ikonBerkas, data) then
if not punya then
AUX.ikonAlasan = "berkas gagal ditulis"
return nil
end
else
pcall(writefile, AUX.ikonCap, tostring(os.time()))
end
end
end
local okc, alamat = pcall(ambil, AUX.ikonBerkas)
if okc and type(alamat) == "string" and alamat ~= "" then
return alamat
end
AUX.ikonAlasan = "getcustomasset menolak berkasnya"
return nil
end
local IKONWARTA = { status = "belum dicoba", sumber = "-" }
local function pasangIkon(img, selesai)
task.spawn(function()
local CP = game:GetService("ContentProvider")
local lokal = AUX.ikonLokal()
if lokal then
img.Image = lokal
IKONWARTA.sumber = lokal
IKONWARTA.status = "Lokal"
if selesai then pcall(selesai) end
return
end
if #IKON_SUMBER == 0 then
IKONWARTA.status = AUX.ikonAlasan
return
end
for _, src in ipairs(IKON_SUMBER) do
img.Image = src
local hasil = "TimedOut"
pcall(function()
CP:PreloadAsync({ img }, function(_, st)
hasil = string.gsub(tostring(st),
"^Enum%.AssetFetchStatus%.", "")
end)
end)
IKONWARTA.sumber = src
if img.IsLoaded then
IKONWARTA.status = "Success"
if selesai then pcall(selesai) end
return
end
IKONWARTA.status = hasil
end
img.Visible = false
end)
end
local sg = Instance.new("ScreenGui")
sg.Name = "ArchHub"
sg.ResetOnSpawn = false
sg.IgnoreGuiInset = true
sg.DisplayOrder = 999
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
tempel(sg)
local m = Instance.new("Frame")
m.Size = UDim2.fromOffset(640, 524)
m.Position = UDim2.fromOffset(60, 60)
m.BackgroundColor3 = T.bg
m.BorderSizePixel = 0
m.Active = true
m.Parent = sg
local mSkala = Instance.new("UIScale", m)
mSkala.Scale = 1
Instance.new("UICorner", m).CornerRadius = UDim.new(0, 16)
local mstroke = Instance.new("UIStroke", m)
mstroke.Color = T.line
mstroke.Thickness = 1
sg:SetAttribute("Sentuh", UIS.TouchEnabled and not UIS.KeyboardEnabled)
m.BackgroundTransparency = 0.18
local function ukurPanel()
local cam = Workspace.CurrentCamera
local vp = cam and cam.ViewportSize or Vector2.new(1366, 768)
local sentuh = sg:GetAttribute("Sentuh") == true
local jauh = false
pcall(function()
jauh = game:GetService("GuiService"):IsTenFootInterface()
end)
local nisbah = 1.78
pcall(function()
local vx, vy = vp.X, vp.Y
if type(vx) == "number" and type(vy) == "number" and vy > 0 then
nisbah = vx / vy
if nisbah < 1 then nisbah = 1 / nisbah end
end
end)
local alat = "meja"
if jauh then
alat = "tv"
elseif sentuh then
alat = (nisbah >= 1.75) and "hp" or "tablet"
end
local paksa = sg:GetAttribute("PaksaAlat")
if paksa == "hp" or paksa == "tablet" or paksa == "meja"
or paksa == "tv" then
alat = paksa
end
sg:SetAttribute("Nisbah", math.floor(nisbah * 100 + 0.5) / 100)
pcall(function()
sg:SetAttribute("Layar",
math.floor(vp.X) .. " x " .. math.floor(vp.Y))
end)
local KANVAS_W, KANVAS_H = 883, 760
local muat = 1
pcall(function()
local vx, vy = vp.X, vp.Y
if type(vx) == "number" and type(vy) == "number"
and vx > 0 and vy > 0 then
muat = math.min(vx * 0.98 / KANVAS_W, vy * 0.94 / KANVAS_H)
end
end)
muat = math.clamp(muat, 0.35, 1.12)
sg:SetAttribute("Alat", alat)
sg:SetAttribute("Muat", math.floor(muat * 100 + 0.5) / 100)
sg:SetAttribute("Skala", 1.12)
sg:SetAttribute("Kartu", 1.05)
local lebar = sg:GetAttribute("LebarUser") or 1
if type(lebar) ~= "number" or lebar ~= lebar then lebar = 1 end
lebar = math.clamp(lebar, 0.6, 1)
local KW = math.floor(KANVAS_W * lebar)
local KH = math.floor(KANVAS_H * lebar)
sg:SetAttribute("Lebar", math.floor(lebar * 100 + 0.5) / 100)
sg:SetAttribute("KanvasW", KW)
local total = muat * (sg:GetAttribute("SkalaUser") or 1)
mSkala.Scale = total
if AUX.tataJudul then pcall(AUX.tataJudul, KW) end
if m:GetAttribute("Lipat") == true then return end
m.Size = UDim2.fromOffset(KW, KH)
local px, py = 8, 8
pcall(function()
px = math.floor((vp.X - KW * total) / 2)
py = math.floor((vp.Y - KH * total) / 2)
end)
if m:GetAttribute("Digeser") ~= true then
m.Position = UDim2.fromOffset(math.max(8, px), math.max(8, py))
end
if AUX.orbUkurUlang then pcall(AUX.orbUkurUlang) end
end
ukurPanel()
do
local cam = Workspace.CurrentCamera
if cam then
bind(cam:GetPropertyChangedSignal("ViewportSize"), ukurPanel)
end
bind(sg:GetAttributeChangedSignal("PaksaAlat"), ukurPanel)
bind(sg:GetAttributeChangedSignal("SkalaUser"), ukurPanel)
bind(sg:GetAttributeChangedSignal("LebarUser"), ukurPanel)
bind(Workspace:GetPropertyChangedSignal("CurrentCamera"), function()
local c = Workspace.CurrentCamera
if c then bind(c:GetPropertyChangedSignal("ViewportSize"), ukurPanel) end
ukurPanel()
end)
end
local function skalaHuruf(size)
local s = sg:GetAttribute("Skala") or 1.25
return math.max(9, math.floor(size * s + 0.5))
end
local nextHud = 0
bind(RunS.Heartbeat, function()
if not alive or os.clock() < nextHud then return end
nextHud = os.clock() + 0.25
if not AUX.lblTempur or not m.Visible then return end
local list = enemyList()
local pam = finishGun()
local dmgAttr = pam and tonumber(pam:GetAttribute("Damage")) or nil
if dmgAttr and not dmgAwal then dmgAwal = dmgAttr end
local streak = tonumber(LP:GetAttribute("Streak")) or 0
AUX.lblTempur.Text = string.format(
'<font color="#8A96A3">MUSUH</font>  %d  <font color="#8A96A3">dalam %d st, terdekat</font> %s\n'
.. '<font color="#8A96A3">%s</font>  tumpukan %s  <font color="#8A96A3">naik</font> %s\n'
.. '<font color="#8A96A3">STREAK</font>  %d  <font color="#8A96A3">kill</font> %d  <font color="#8A96A3">dmg nyata</font> %.0f\n'
.. '<font color="#8A96A3">LOLOS</font>  %.1f paket/dtk',
#list, math.floor(SHOOT_RANGE),
list[1] and string.format("%.0f st", list[1].d) or "-",
pam and string.upper(pam.Name) or "PAMUNGKAS",
dmgAttr and string.format("%.0f", dmgAttr) or "-",
(dmgAttr and dmgAwal) and string.format("+%.0f", dmgAttr - dmgAwal) or "-",
streak, killPamungkas, dmgPamungkas, lajuOk)
end)
local bar = Instance.new("Frame")
bar.Size = UDim2.new(1, 0, 0, 52)
bar.BackgroundColor3 = T.side
bar.BorderSizePixel = 0
bar.ClipsDescendants = true
bar.Parent = m
Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 16)
do
local kilau = Instance.new("Frame")
kilau.Name = "Kilau"
kilau.Size = UDim2.new(0, 90, 2, 0)
kilau.Position = UDim2.new(0, -120, -0.5, 0)
kilau.BackgroundColor3 = T.acc
kilau.BackgroundTransparency = 0.88
kilau.BorderSizePixel = 0
kilau.Rotation = 18
kilau.ZIndex = 2
kilau.Parent = bar
local kg = Instance.new("UIGradient", kilau)
kg.Transparency = NumberSequence.new({
NumberSequenceKeypoint.new(0, 1),
NumberSequenceKeypoint.new(0.5, 0),
NumberSequenceKeypoint.new(1, 1),
})
task.spawn(function()
local TSK = game:GetService("TweenService")
while alive do
task.wait(7)
if m.Visible then
kilau.Position = UDim2.new(0, -120, -0.5, 0)
TSK:Create(kilau,
TweenInfo.new(1.1, Enum.EasingStyle.Quad,
Enum.EasingDirection.Out),
{ Position = UDim2.new(1, 120, -0.5, 0) }):Play()
end
end
end)
end
do
local g = Instance.new("UIGradient", bar)
g.Color = ColorSequence.new(Color3.fromRGB(14, 34, 46), T.side)
g.Rotation = 90
end
local barFix = Instance.new("Frame")
barFix.Size = UDim2.new(1, 0, 0, 16)
barFix.Position = UDim2.new(0, 0, 1, -16)
barFix.BackgroundColor3 = T.side
barFix.BorderSizePixel = 0
barFix.Parent = bar
do
local garis = Instance.new("Frame")
garis.Size = UDim2.new(1, -28, 0, 1)
garis.Position = UDim2.new(0, 14, 1, -1)
garis.BackgroundColor3 = T.acc
garis.BackgroundTransparency = 0.55
garis.BorderSizePixel = 0
garis.ZIndex = 3
garis.Parent = bar
local g = Instance.new("UIGradient", garis)
g.Transparency = NumberSequence.new({
NumberSequenceKeypoint.new(0, 1),
NumberSequenceKeypoint.new(0.5, 0),
NumberSequenceKeypoint.new(1, 1),
})
end
local mark = Instance.new("TextLabel")
mark.Size = UDim2.fromOffset(32, 32)
mark.Position = UDim2.fromOffset(14, 10)
mark.BackgroundColor3 = T.acc
mark.Font = Enum.Font.GothamBlack
mark.TextSize = 19
mark.TextColor3 = Color3.fromRGB(255, 248, 238)
mark.Text = "A"
mark.Parent = bar
do
local w1 = Instance.new("Frame")
w1.Size = UDim2.new(0.74, 0, 0, 3)
w1.AnchorPoint = Vector2.new(0.5, 0.5)
w1.Position = UDim2.new(0.5, 0, 0.60, 0)
w1.BackgroundColor3 = T.cool
w1.BorderSizePixel = 0
w1.ZIndex = 3
w1.Parent = mark
Instance.new("UICorner", w1).CornerRadius = UDim.new(1, 0)
local w2 = w1:Clone()
w2.Size = UDim2.new(0.52, 0, 0, 2)
w2.Position = UDim2.new(0.5, 0, 0.74, 0)
w2.BackgroundTransparency = 0.45
w2.Parent = mark
if IKON ~= "" then
local g = Instance.new("ImageLabel")
g.Size = UDim2.fromScale(1, 1)
g.BackgroundTransparency = 1
g.Image = IKON
g.ZIndex = 2
g.Visible = false
g.Parent = mark
Instance.new("UICorner", g).CornerRadius = UDim.new(1, 0)
pasangIkon(g, function()
g.Visible = true
mark.Text = ""
mark.BackgroundTransparency = 1
w1.Visible = false
w2.Visible = false
end)
end
end
Instance.new("UICorner", mark).CornerRadius = UDim.new(1, 0)
do
local g = Instance.new("UIGradient", mark)
g.Color = ColorSequence.new(T.acc, Color3.fromRGB(255, 214, 140))
g.Rotation = 35
local st = Instance.new("UIStroke", mark)
st.Color = Color3.fromRGB(255, 226, 170)
st.Thickness = 1
st.Transparency = 0.4
local halo = Instance.new("Frame")
halo.Name = "Halo"
halo.Size = UDim2.fromOffset(46, 46)
halo.AnchorPoint = Vector2.new(0.5, 0.5)
halo.Position = UDim2.new(0.5, 0, 0.5, 0)
halo.BackgroundTransparency = 1
halo.BorderSizePixel = 0
halo.ZIndex = 0
halo.Parent = mark
Instance.new("UICorner", halo).CornerRadius = UDim.new(1, 0)
local hs = Instance.new("UIStroke", halo)
hs.Color = T.acc
hs.Thickness = 2
hs.Transparency = 0.75
task.spawn(function()
local TSH = game:GetService("TweenService")
local naik = TweenInfo.new(1.9, Enum.EasingStyle.Sine,
Enum.EasingDirection.InOut)
while alive do
TSH:Create(hs, naik, { Transparency = 0.45 }):Play()
task.wait(1.9)
TSH:Create(hs, naik, { Transparency = 0.85 }):Play()
task.wait(1.9)
end
end)
end
local tt = Instance.new("TextLabel")
tt.Size = UDim2.fromOffset(140, skalaHuruf(18) + 6)
tt.Position = UDim2.fromOffset(56, 5)
tt.BackgroundTransparency = 1
tt.Font = Enum.Font.GothamBold
tt.TextSize = skalaHuruf(18)
tt.TextColor3 = T.text
tt.TextXAlignment = Enum.TextXAlignment.Left
tt.Text = "ArchHub"
tt.Parent = bar
do
local g = Instance.new("UIGradient", tt)
g.Color = ColorSequence.new(T.acc, Color3.fromRGB(255, 244, 228))
g.Rotation = 8
end
local ver = Instance.new("TextLabel")
ver.Size = UDim2.fromOffset(160, skalaHuruf(13) + 4)
ver.Position = UDim2.fromOffset(56, 30)
ver.BackgroundTransparency = 1
ver.Font = Enum.Font.Gotham
ver.TextSize = skalaHuruf(13)
ver.TextColor3 = T.dim
ver.TextXAlignment = Enum.TextXAlignment.Left
ver.TextTruncate = Enum.TextTruncate.AtEnd
ver.Text = "v" .. VERSI .. "  .  100 Days at Sea"
ver.Parent = bar
local UIX = { kecil = false, penuh = m.Size, tembus = 0.25, kaca = {},
seksi = {}, denyut = {}, grup = {} }
UIX.tutupDd = function()
if UIX.ddBuka then UIX.ddBuka() end
end
UIX.diam = {
["idle"] = true, ["no network"] = true, ["tidak ada musuh"] = true,
["tidak ada senjata"] = true, ["senjata sibuk"] = true,
["tangan manual"] = true, ["pegang Old Sack dulu"] = true,
}
UIX.pin = {
AutoShot = true, Chest = true, AutoHeal = true, AutoEat = true,
AutoFish = true, AutoCollect = true, ESP = true, PlayerESP = true,
FishESP = true, ReefESP = true, NoFog = true,
}
UIX.nama = {
AutoShot = "Auto Shot", Chest = "Auto Chests", AutoHeal = "Auto Heal",
AutoEat = "Auto Eat", AutoFish = "Auto Fishing", Fly = "Fly",
AutoCollect = "Auto Collect", ArenaESP = "ESP Arena Natal",
AutoCorrupt = "Auto Corrupt", CorruptESP = "Petunjuk Corrupt",
CorruptRun = "Corrupt Jalur Penuh",
Speed = "Kecepatan Gerak", ESP = "Item ESP", PlayerESP = "Player ESP",
FishESP = "Fish Finder", ReefESP = "ESP Terumbu", NoFog = "No Fog",
NoShadow = "No Shadow", ExploitWeapon = "Exploit Weapon",
BoostFPS = "Boost FPS", GalleonRun = "Galeon Jalur Penuh",
AntiAFK = "Anti AFK", AutoSack = "Auto Sack Material",
AutoScrap = "Auto Scrap", AutoBakar = "Auto Bakar",
LadangGoo = "Ladang Goo", NoClip = "No Clip",
}
UIX.mode = {
{
id = "takterkalahkan",
nama = "Tak Terkalahkan",
ket = "satu sesi penuh, tempur dan mancing sekaligus",
lewat = {
BoostFPS = true, NoFog = true, NoShadow = true, skala = true,
lebar = true
},
data = {
versi = 2,
S = {
AntiAFK = true, AntiLag = true, ArenaESP = true,
AutoBakar = false, AutoCollect = true, AutoCorrupt = false,
AutoEat = true, AutoFish = true, AutoHeal = true,
AutoSack = false, AutoScrap = false, AutoShot = true,
Chest = false, ColAmmo = true, ColArmor = true,
ColArmorUp = true, ColBahan = true, ColLain = true,
ColPrompt = true, ColSenjata = true, CorruptESP = false,
CorruptRun = false, ESP = true, EspBoss = true,
EspLoot = false, EspMakhluk = false, EspPeti = false,
ExploitWeapon = true, FishESP = true, Fly = false,
GalleonRun = false, LadangGoo = false, NoClip = false,
PlayerESP = true, ReefESP = true, Speed = true
},
N = {
FLY_SPEED = 300, IKAN_RANGE = 10000, MAX_TARGETS = 5,
RANGE = 900, ROT_AMBANG = 1, SHOOT_GAP = 0.05,
SHOOT_RANGE = 400, SHOTS_PER = 5, SNIPE_HP = 0,
WALK_SPEED = 60, colRange = 15, fishAcak = 0, healAt = 85,
tembus = 0.25
},
B = {
LAST_HIT = false, ROTASI_GUN = true
},
P = {
AIM_MODE = "target", SHOT_MODE = "serbu", bahasa = "en",
colArmorMin = "diamond", eatMode = "ambang",
espGaya = "aura", fishMode = "langka"
},
pin = {
"AutoScrap", "AutoBakar", "AutoCorrupt", "GalleonRun",
"CorruptRun", "ExploitWeapon", "Fly", "AntiAFK", "AutoShot",
"Speed"
},
finish = "Sniper",
},
},
{
id = "borongloot",
nama = "Borong Loot",
ket = "sapu peti dan barang, tanpa berkelahi",
lewat = {
BoostFPS = true, NoFog = true, NoShadow = true, skala = true,
lebar = true
},
data = {
versi = 2,
S = {
AntiAFK = true, AntiLag = true, ArenaESP = false,
AutoBakar = false, AutoCollect = true, AutoCorrupt = false,
AutoEat = true, AutoFish = false, AutoHeal = true,
AutoSack = true, AutoScrap = true, AutoShot = false,
Chest = true, ColAmmo = true, ColArmor = true,
ColArmorUp = true, ColBahan = true, ColLain = true,
ColPrompt = true, ColSenjata = true, CorruptESP = false,
CorruptRun = false, ESP = true, EspBoss = false,
EspLoot = true, EspMakhluk = false, EspPeti = true,
ExploitWeapon = false, FishESP = false, Fly = false,
GalleonRun = false, LadangGoo = false, NoClip = false,
PlayerESP = false, ReefESP = false, Speed = true
},
N = {
RANGE = 1500, WALK_SPEED = 120, colRange = 15, healAt = 85
},
P = {
colArmorMin = "auto", eatMode = "ambang"
},
pin = {
"Chest", "AutoCollect", "AutoSack", "AutoScrap", "AutoBakar",
"ESP", "Speed", "AntiAFK"
},
},
},
}
UIX.modeAktif = nil
UIX.lepasMode = function()
if UIX.modeAktif ~= nil then
UIX.modeAktif = nil
if UIX.segarMode then pcall(UIX.segarMode) end
end
end
UIX.sebab = {
["tidak ada senjata"]    = { "AutoShot", "Auto Shot menunggu senjata di tangan" },
["senjata sibuk"]        = { "AutoShot", "Auto Shot menunggu senjata siap" },
["tidak ada musuh"]      = { "AutoShot", "Auto Shot tidak menemukan musuh dalam jarak" },
["tangan manual"]        = { "AutoShot", "Auto Shot berhenti, tangan dipakai manual" },
["pegang Old Sack dulu"] = { "AutoSack", "Auto Sack menunggu Old Sack di tangan" },
}
UIX.modeTampil = function()
local sb = UIX.sebab[mode]
if sb and S[sb[1]] == true then return AUX.tr(sb[2]) end
if UIX.diam[mode] then return AUX.tr("siap") end
return AUX.tr(mode)
end
UIX.pesanTampil = function()
if (os.clock() - (stats.logT or 0)) > 5 then return "" end
return logLine
end
do
local box = Instance.new("TextBox")
box.Size = UDim2.fromOffset(206, 34)
box.Position = UDim2.fromOffset(222, 12)
box.BackgroundColor3 = T.card
box.BorderSizePixel = 0
box.Font = Enum.Font.Gotham
box.TextSize = skalaHuruf(14)
box.TextColor3 = T.text
box:SetAttribute("AsliPetunjuk", "cari fitur, misal sniper")
box.PlaceholderText = AUX.tr("cari fitur, misal sniper")
box.PlaceholderColor3 = T.dim
box.TextXAlignment = Enum.TextXAlignment.Left
box.ClearTextOnFocus = false
box.Text = ""
box.Parent = bar
AUX.kotakCari = box
Instance.new("UICorner", box).CornerRadius = UDim.new(0, 9)
local pad = Instance.new("UIPadding", box)
pad.PaddingLeft = UDim.new(0, 10)
pad.PaddingRight = UDim.new(0, 10)
UIX.cari = box
box:GetPropertyChangedSignal("Text"):Connect(function()
if UIX.terapkan then UIX.terapkan() end
end)
end
local liveBadge = Instance.new("TextLabel")
liveBadge.Size = UDim2.fromOffset(80, 18)
liveBadge.AnchorPoint = Vector2.new(0, 0.5)
liveBadge.Position = UDim2.fromOffset(440, 29)
liveBadge.BackgroundColor3 = T.card
liveBadge.Font = Enum.Font.GothamBold
liveBadge.TextSize = skalaHuruf(11)
liveBadge.TextColor3 = T.ok
liveBadge.Text = AUX.tr("READY")
liveBadge.Parent = bar
AUX.TEPI_TOMBOL = 92
function AUX.tataJudul(KW)
KW = KW or (sg:GetAttribute("KanvasW") or 883)
local badgeX = math.min(440, KW - AUX.TEPI_TOMBOL - 80)
liveBadge.Position = UDim2.fromOffset(badgeX, 29)
if AUX.kotakCari then
local w = math.clamp(badgeX - 12 - 222, 110, 206)
AUX.kotakCari.Size = UDim2.fromOffset(w, 34)
end
end
pcall(AUX.tataJudul)
Instance.new("UICorner", liveBadge).CornerRadius = UDim.new(1, 0)
do
local TS = game:GetService("TweenService")
local orb = Instance.new("Frame")
orb.Name = "ArchHubOrb"
orb.Size = UDim2.fromOffset(0, 0)
orb.AnchorPoint = Vector2.new(0.5, 0.5)
orb.Position = UDim2.new(0, 90, 0.5, 0)
orb.BackgroundColor3 = T.side
orb.BackgroundTransparency = 0.1
orb.BorderSizePixel = 0
orb.Visible = true
orb.Active = true
orb.ZIndex = 100
orb.Parent = sg
Instance.new("UICorner", orb).CornerRadius = UDim.new(1, 0)
local tepi = Instance.new("UIStroke", orb)
tepi.Color = T.acc
tepi.Thickness = 2
tepi.Transparency = 0.15
local cincin = Instance.new("Frame")
cincin.Size = UDim2.fromScale(1.34, 1.34)
cincin.AnchorPoint = Vector2.new(0.5, 0.5)
cincin.Position = UDim2.fromScale(0.5, 0.5)
cincin.BackgroundTransparency = 1
cincin.ZIndex = 0
cincin.Parent = orb
local cStroke = Instance.new("UIStroke", cincin)
cStroke.Color = T.acc
cStroke.Thickness = 1
cStroke.Transparency = 0.65
Instance.new("UICorner", cincin).CornerRadius = UDim.new(1, 0)
local grad = Instance.new("UIGradient", cStroke)
grad.Transparency = NumberSequence.new({
NumberSequenceKeypoint.new(0, 0),
NumberSequenceKeypoint.new(0.5, 1),
NumberSequenceKeypoint.new(1, 0),
})
local titik = {}
for i = 1, 4 do
local d = Instance.new("Frame")
d.Name = "Lampu" .. i
d.AnchorPoint = Vector2.new(0.5, 0.5)
d.Size = UDim2.fromOffset(i == 4 and 7 or 5, i == 4 and 7 or 5)
d.BackgroundColor3 = T.acc
d.BorderSizePixel = 0
d.ZIndex = 3
d.Parent = orb
Instance.new("UICorner", d).CornerRadius = UDim.new(1, 0)
titik[i] = d
end
local inti = Instance.new("TextLabel")
inti.Size = UDim2.fromScale(1, 1)
inti.BackgroundTransparency = 1
inti.Font = Enum.Font.GothamBlack
inti.TextSize = 20
inti.TextColor3 = T.acc
inti.Text = "A"
inti.Parent = orb
do
local w1 = Instance.new("Frame")
w1.Size = UDim2.new(0.46, 0, 0, 3)
w1.AnchorPoint = Vector2.new(0.5, 0.5)
w1.Position = UDim2.new(0.5, 0, 0.58, 0)
w1.BackgroundColor3 = T.cool
w1.BorderSizePixel = 0
w1.ZIndex = 4
w1.Parent = orb
Instance.new("UICorner", w1).CornerRadius = UDim.new(1, 0)
local w2 = w1:Clone()
w2.Size = UDim2.new(0.32, 0, 0, 2)
w2.Position = UDim2.new(0.5, 0, 0.70, 0)
w2.BackgroundTransparency = 0.45
w2.Parent = orb
if IKON ~= "" then
local g = Instance.new("ImageLabel")
g.Size = UDim2.fromScale(0.94, 0.94)
g.AnchorPoint = Vector2.new(0.5, 0.5)
g.Position = UDim2.fromScale(0.5, 0.5)
g.BackgroundTransparency = 1
g.Image = IKON
g.ZIndex = 2
g.Visible = false
g.Parent = orb
Instance.new("UICorner", g).CornerRadius = UDim.new(1, 0)
pasangIkon(g, function()
g.Visible = true
inti.Visible = false
w1.Visible = false
w2.Visible = false
end)
end
end
local jml = Instance.new("TextLabel")
jml.Size = UDim2.new(1, 0, 0, 12)
jml.Position = UDim2.new(0, 0, 1, -16)
jml.BackgroundTransparency = 1
jml.Font = Enum.Font.GothamBold
jml.TextSize = 10
jml.TextColor3 = T.dim
jml.Text = ""
jml.Parent = orb
local hit = Instance.new("TextButton")
hit.Size = UDim2.fromScale(1, 1)
hit.BackgroundTransparency = 1
hit.Text = ""
hit.Parent = orb
local function ukurOrb()
local alat = sg:GetAttribute("Alat")
if alat ~= "hp" and alat ~= "tablet" then return 62 end
local pendek = 600
local cam = Workspace.CurrentCamera
local vp = cam and cam.ViewportSize or nil
if vp and type(vp.X) == "number" and type(vp.Y) == "number" then
local p = math.min(vp.X, vp.Y)
if p > 0 then pendek = p end
end
local porsi = (alat == "hp") and 0.085 or 0.078
local atas = (alat == "hp") and 56 or 64
return math.clamp(math.floor(pendek * porsi + 0.5), 40, atas)
end
local BESAR = ukurOrb()
local KECIL = math.floor(BESAR * 0.62)
orb.Size = UDim2.fromOffset(KECIL, KECIL)
local cepat = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local halus = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
UIX.keOrb = function()
if UIX.kecil then return end
UIX.kecil = true
m:SetAttribute("Lipat", true)
orb.Visible = true
TS:Create(orb, cepat, { Size = UDim2.fromOffset(BESAR, BESAR) }):Play()
TS:Create(m, halus, { BackgroundTransparency = 1 }):Play()
task.delay(0.16, function()
if UIX.kecil then m.Visible = false end
m.BackgroundTransparency = math.min(0.6, UIX.tembus or 0.25)
end)
end
UIX.dariOrb = function()
if not UIX.kecil then return end
UIX.kecil = false
m:SetAttribute("Lipat", false)
m.Visible = true
pcall(ukurPanel)
m.BackgroundTransparency = math.min(0.6, UIX.tembus or 0.25)
TS:Create(orb, halus, { Size = UDim2.fromOffset(KECIL, KECIL) }):Play()
end
bind(UIS.InputBegan, function(i, gp)
if gp then return end
if i.KeyCode == Enum.KeyCode.B then
if UIX.kecil then
UIX.dariOrb()
elseif m.Visible then
UIX.keOrb()
else
m.Visible = true
end
end
end)
hit.MouseButton1Click:Connect(function()
if orb:GetAttribute("Pindah") == true
or (os.clock() - (orb:GetAttribute("GeserT") or 0)) < 0.2 then
elseif UIX.kecil then
UIX.dariOrb()
else
UIX.keOrb()
end
end)
local function ukuranOrb()
return UIX.kecil and BESAR or KECIL
end
AUX.orbUkurUlang = function()
local b = ukurOrb()
if b == BESAR then return end
BESAR = b
KECIL = math.floor(BESAR * 0.62)
local u = ukuranOrb()
orb.Size = UDim2.fromOffset(u, u)
end
hit.MouseEnter:Connect(function()
local u = ukuranOrb() + 8
TS:Create(orb, halus, { Size = UDim2.fromOffset(u, u) }):Play()
TS:Create(tepi, halus, { Transparency = 0 }):Play()
end)
hit.MouseLeave:Connect(function()
local u = ukuranOrb()
TS:Create(orb, halus, { Size = UDim2.fromOffset(u, u) }):Play()
TS:Create(tepi, halus, { Transparency = 0.15 }):Play()
end)
do
local geser, awal, mula = false, nil, nil
local function jepit()
local cam = Workspace.CurrentCamera
local vp = cam and cam.ViewportSize or Vector2.new(1366, 768)
local r = orb.AbsoluteSize.X * 0.5 + 4
local x = math.clamp(orb.Position.X.Offset, r, math.floor(vp.X) - r)
local y = math.clamp(orb.Position.Y.Offset, r, math.floor(vp.Y) - r)
orb.Position = UDim2.fromOffset(x, y)
end
local function tengahKiri()
if orb:GetAttribute("Digeser") == true then return end
local ty = 220
pcall(function()
local cam = Workspace.CurrentCamera
local vp = cam and cam.ViewportSize
local y = vp and vp.Y
if type(y) == "number" and y > 0 then
ty = math.floor(y / 2)
end
end)
orb.Position = UDim2.fromOffset(90, ty)
jepit()
end
tengahKiri()
hit.InputBegan:Connect(function(i)
if i.UserInputType == Enum.UserInputType.MouseButton1
or i.UserInputType == Enum.UserInputType.Touch then
geser, awal, mula = true, i.Position, orb.Position
orb:SetAttribute("Pindah", false)
end
end)
hit.InputEnded:Connect(function(i)
if i.UserInputType == Enum.UserInputType.MouseButton1
or i.UserInputType == Enum.UserInputType.Touch then
geser = false
jepit()
end
end)
bind(UIS.InputChanged, function(i)
if not geser then return end
if i.UserInputType ~= Enum.UserInputType.MouseMovement
and i.UserInputType ~= Enum.UserInputType.Touch then return end
local d = i.Position - awal
if math.abs(d.X) + math.abs(d.Y) > 4 then
orb:SetAttribute("GeserT", os.clock())
orb:SetAttribute("Digeser", true)
orb:SetAttribute("Pindah", true)
end
orb.Position = UDim2.fromOffset(mula.X.Offset + d.X,
mula.Y.Offset + d.Y)
jepit()
end)
local cam = Workspace.CurrentCamera
if cam then
bind(cam:GetPropertyChangedSignal("ViewportSize"), tengahKiri)
end
end
task.spawn(function()
local sudut = 0
while alive do
pcall(function()
if orb.Visible then
sudut = (sudut + 4) % 360
grad.Rotation = sudut
cincin.Rotation = sudut * 0.25
local n = 0
for k, v in pairs(S) do
if v == true and UIX.nama[k] then n = n + 1 end
end
jml.Text = (n > 0) and (tostring(n) .. AUX.tr(" aktif")) or ""
local warna = (n > 0) and T.ok or T.off
cStroke.Color = warna
tepi.Color = warna
inti.TextColor3 = (n > 0) and T.ok or T.text
local napas = 0.5 + 0.35 * math.sin(os.clock() * 2)
cStroke.Transparency = napas
local jam = os.clock()
for i = 1, 4 do
local d = titik[i]
local sdt, jari
if i == 4 then
sdt = -jam * 2.6
jari = 0.60
else
sdt = jam * 1.5 + (i - 1) * (math.pi * 2 / 3)
jari = 0.67
end
d.Position = UDim2.fromScale(
0.5 + jari * math.cos(sdt),
0.5 + jari * math.sin(sdt))
d.BackgroundColor3 = warna
d.BackgroundTransparency = (i == 4) and 0
or (0.15 + 0.35 * (0.5 + 0.5 * math.sin(jam * 3 + i)))
end
end
end)
task.wait(0.05)
end
end)
end
local side = Instance.new("ScrollingFrame")
side.Size = UDim2.new(0, 150, 1, -110)
side.Position = UDim2.fromOffset(10, 60)
side.BackgroundColor3 = T.side
side.BorderSizePixel = 0
side.CanvasSize = UDim2.new()
side.AutomaticCanvasSize = Enum.AutomaticSize.Y
side.ScrollBarThickness = 2
side.ScrollBarImageColor3 = T.acc
side.ClipsDescendants = true
side.Parent = m
Instance.new("UICorner", side).CornerRadius = UDim.new(0, 10)
do
local g = Instance.new("UIGradient", side)
g.Color = ColorSequence.new(Color3.fromRGB(12, 28, 38), T.side)
g.Rotation = 90
end
local sideList = Instance.new("UIListLayout", side)
sideList.Padding = UDim.new(0, 6)
local sidePad = Instance.new("UIPadding", side)
sidePad.PaddingTop = UDim.new(0, 8)
sidePad.PaddingLeft = UDim.new(0, 8)
sidePad.PaddingRight = UDim.new(0, 8)
local body = Instance.new("Frame")
body.Size = UDim2.new(1, -178, 1, -110)
body.Position = UDim2.fromOffset(168, 60)
body.BackgroundTransparency = 1
body.Parent = m
do
local kaki = Instance.new("Frame")
kaki.Size = UDim2.new(1, -20, 0, 38)
kaki.Position = UDim2.new(0, 10, 1, -46)
kaki.BackgroundColor3 = T.side
kaki.BorderSizePixel = 0
kaki.Parent = m
Instance.new("UICorner", kaki).CornerRadius = UDim.new(0, 10)
local titik = Instance.new("Frame")
titik.Size = UDim2.fromOffset(8, 8)
titik.Position = UDim2.new(0, 14, 0.5, -4)
titik.BackgroundColor3 = T.off
titik.BorderSizePixel = 0
titik.Parent = kaki
Instance.new("UICorner", titik).CornerRadius = UDim.new(1, 0)
local txt = Instance.new("TextLabel")
txt.Size = UDim2.new(1, -40, 1, 0)
txt.Position = UDim2.fromOffset(30, 0)
txt.BackgroundTransparency = 1
txt.TextWrapped = true
txt.Font = Enum.Font.Gotham
txt.TextSize = skalaHuruf(12)
txt.TextColor3 = T.dim
txt.TextXAlignment = Enum.TextXAlignment.Left
txt.RichText = true
txt.Text = AUX.tr("siap")
txt.Parent = kaki
UIX.kaki, UIX.kakiTxt, UIX.kakiTitik = kaki, txt, titik
UIX.isi = { side, body, kaki }
local kosong = Instance.new("TextLabel")
kosong.Name = "Kosong"
kosong.Size = UDim2.new(1, -40, 0, 60)
kosong.Position = UDim2.fromOffset(20, 40)
kosong.BackgroundTransparency = 1
kosong.Font = Enum.Font.Gotham
kosong.TextSize = 13
kosong.TextColor3 = T.dim
kosong.TextWrapped = true
kosong.Visible = false
kosong.ZIndex = 4
kosong.Text = ""
kosong.Parent = body
UIX.kosong = kosong
UIX.tataIsi = function()
local lw = m.Size.X.Offset
if type(lw) ~= "number" or lw <= 0 then lw = 883 end
local sb = math.clamp(math.floor(lw * 0.24), 86, 180)
side.Size = UDim2.new(0, sb, 1, -110)
body.Position = UDim2.fromOffset(sb + 18, 60)
body.Size = UDim2.new(1, -(sb + 28), 1, -110)
tt.Visible = true
ver.Visible = true
liveBadge.Visible = true
if UIX.cari then
UIX.cari.Position = UDim2.fromOffset(272, 12)
UIX.cari.Size = UDim2.fromOffset(math.max(90, lw - 272 - 96), 34)
end
end
UIX.tataIsi()
bind(m:GetPropertyChangedSignal("AbsoluteSize"), UIX.tataIsi)
end
local pages, tabs = {}, {}
local aktif = nil
local function pilih(id)
aktif = id
if UIX.tutupDd then UIX.tutupDd() end
local TSP = game:GetService("TweenService")
local masuk = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
for k, p in pairs(pages) do
local on = (k == id)
p.Visible = on
if on then
p.Position = UDim2.fromOffset(16, 0)
TSP:Create(p, masuk, { Position = UDim2.fromOffset(0, 0) }):Play()
end
end
for k, b in pairs(tabs) do
local on = (k == id)
TSP:Create(b, masuk, {
BackgroundColor3 = on and T.card or T.side,
TextColor3 = on and T.text or T.dim,
}):Play()
local garis = b:FindFirstChild("Garis")
if garis then
TSP:Create(garis, masuk,
{ BackgroundTransparency = on and 0 or 1 }):Play()
end
local ik = b:FindFirstChild("Ikon")
if ik then
for _, bag in ipairs(ik:GetChildren()) do
if bag:IsA("Frame") then
local st = bag:FindFirstChildOfClass("UIStroke")
if st then
TSP:Create(st, masuk,
{ Transparency = on and 0 or 0.45 }):Play()
else
TSP:Create(bag, masuk,
{ BackgroundTransparency = on and 0 or 0.45 }):Play()
end
end
end
end
end
end
local IKONBENTUK = {
rumah = {
{ x = 0.5, y = 0.33, w = 0.52, h = 0.52, r = 0.12, rot = 45 },
{ x = 0.5, y = 0.72, w = 0.56, h = 0.34, r = 0.12 },
},
silang = {
{ x = 0.5, y = 0.5, w = 0.86, h = 0.18, r = 1, rot = 45 },
{ x = 0.5, y = 0.5, w = 0.86, h = 0.18, r = 1, rot = -45 },
},
tambah = {
{ x = 0.5, y = 0.5, w = 0.80, h = 0.24, r = 0.3 },
{ x = 0.5, y = 0.5, w = 0.24, h = 0.80, r = 0.3 },
},
panah = {
{ x = 0.5, y = 0.64, w = 0.20, h = 0.52, r = 0.3 },
{ x = 0.5, y = 0.30, w = 0.46, h = 0.46, r = 0.12, rot = 45 },
},
mata = {
{ x = 0.5, y = 0.5, w = 0.90, h = 0.90, r = 1, cincin = true },
{ x = 0.5, y = 0.5, w = 0.30, h = 0.30, r = 1 },
},
berlian = {
{ x = 0.5, y = 0.5, w = 0.64, h = 0.64, r = 0.14, rot = 45,
cincin = true },
{ x = 0.5, y = 0.5, w = 0.20, h = 0.20, r = 1 },
},
kotak = {
{ x = 0.5, y = 0.5, w = 0.88, h = 0.70, r = 0.18, cincin = true },
{ x = 0.5, y = 0.5, w = 0.88, h = 0.14 },
},
tetes = {
{ x = 0.5, y = 0.62, w = 0.62, h = 0.62, r = 1 },
{ x = 0.5, y = 0.26, w = 0.44, h = 0.44, r = 0.12, rot = 45 },
},
kilat = {
{ x = 0.40, y = 0.33, w = 0.20, h = 0.46, r = 0.1, rot = 22 },
{ x = 0.60, y = 0.67, w = 0.20, h = 0.46, r = 0.1, rot = 22 },
},
perisai = {
{ x = 0.5, y = 0.46, w = 0.72, h = 0.82, r = 0.3, cincin = true },
{ x = 0.5, y = 0.46, w = 0.22, h = 0.22, r = 1 },
},
gerigi = {
{ x = 0.5,  y = 0.5,  w = 0.48, h = 0.48, r = 1, cincin = true },
{ x = 0.5,  y = 0.09, w = 0.20, h = 0.20, r = 0.4 },
{ x = 0.5,  y = 0.91, w = 0.20, h = 0.20, r = 0.4 },
{ x = 0.09, y = 0.5,  w = 0.20, h = 0.20, r = 0.4 },
{ x = 0.91, y = 0.5,  w = 0.20, h = 0.20, r = 0.4 },
},
titik = { { x = 0.5, y = 0.5, w = 0.66, h = 0.66, r = 1 } },
}
local function gambarIkon(induk, nama, ukuran, warna, x)
local f = Instance.new("Frame")
f.Name = "Ikon"
f.Size = UDim2.fromOffset(ukuran, ukuran)
f.Position = UDim2.new(0, x, 0.5, -math.floor(ukuran / 2))
f.BackgroundTransparency = 1
f.BorderSizePixel = 0
f.ZIndex = 2
f.Parent = induk
for _, b in ipairs(IKONBENTUK[nama] or IKONBENTUK.titik) do
local g = Instance.new("Frame")
g.AnchorPoint = Vector2.new(0.5, 0.5)
g.Position = UDim2.fromScale(b.x, b.y)
g.Size = UDim2.fromScale(b.w, b.h)
g.Rotation = b.rot or 0
g.BackgroundColor3 = warna
g.BorderSizePixel = 0
g.ZIndex = 2
g.Parent = f
if (b.r or 0) > 0 then
Instance.new("UICorner", g).CornerRadius = UDim.new(b.r, 0)
end
if b.cincin then
g.BackgroundTransparency = 1
local st = Instance.new("UIStroke", g)
st.Color = warna
st.Thickness = math.max(1, math.floor(ukuran / 9))
end
end
return f
end
function AUX.warnaiIkon(f, warna)
if typeof(f) ~= "Instance" then return end
for _, g in ipairs(f:GetChildren()) do
if g:IsA("Frame") then
g.BackgroundColor3 = warna
local st = g:FindFirstChildOfClass("UIStroke")
if st then st.Color = warna end
end
end
end
local IKONWARNA = {
main     = Color3.fromRGB(226, 170, 84),
combat   = Color3.fromRGB(226, 110, 96),
hidup    = Color3.fromRGB(94, 214, 170),
player   = Color3.fromRGB(140, 176, 240),
dunia    = Color3.fromRGB(122, 196, 220),
corrupt  = Color3.fromRGB(182, 126, 226),
material = Color3.fromRGB(214, 190, 110),
craft    = Color3.fromRGB(196, 158, 120),
config   = Color3.fromRGB(170, 184, 196),
}
AUX.PINKAT = {
AutoShot      = { "combat",   "silang",  1 },
ExploitWeapon = { "combat",   "silang",  1 },
AutoHeal      = { "hidup",    "tambah",  2 },
AutoEat       = { "hidup",    "tambah",  2 },
AutoFish      = { "hidup",    "tetes",   3 },
FishESP       = { "hidup",    "tetes",   3 },
ReefESP       = { "hidup",    "tetes",   3 },
Fly           = { "player",   "panah",   4 },
NoClip        = { "player",   "panah",   4 },
Speed         = { "player",   "kilat",   4 },
ESP           = { "dunia",    "mata",    5 },
PlayerESP     = { "dunia",    "mata",    5 },
ArenaESP      = { "dunia",    "mata",    5 },
NoFog         = { "dunia",    "mata",    5 },
NoShadow      = { "dunia",    "mata",    5 },
BoostFPS      = { "dunia",    "kilat",   5 },
AutoCorrupt   = { "corrupt",  "berlian", 6 },
CorruptESP    = { "corrupt",  "berlian", 6 },
CorruptRun    = { "corrupt",  "berlian", 6 },
GalleonRun    = { "corrupt",  "berlian", 6 },
Chest         = { "material", "kotak",   7 },
AutoCollect   = { "material", "kotak",   7 },
AutoSack      = { "material", "kotak",   7 },
AutoScrap     = { "material", "kotak",   7 },
AutoBakar     = { "material", "kotak",   7 },
LadangGoo     = { "material", "kotak",   7 },
AntiAFK       = { "config",   "perisai", 8 },
}
AUX.IKONTAB = {
main = "rumah", combat = "silang", hidup = "tambah", player = "panah",
dunia = "mata", corrupt = "berlian", material = "kotak",
craft = "kotak", config = "gerigi",
}
AUX.IKONKATA = {
{ "mode", "rumah" },
{ "status", "mata" },
{ "pintasan", "panah" },
{ "akses", "panah" },
{ "gerak", "panah" },
{ "teleport", "panah" },
{ "shot", "silang" },
{ "senjata", "silang" },
{ "lanjutan", "silang" },
{ "heal", "tambah" },
{ "eat", "tambah" },
{ "fishing", "tambah" },
{ "ikan", "tambah" },
{ "terumbu", "tambah" },
{ "esp", "mata" },
{ "lighting", "mata" },
{ "fps", "mata" },
{ "corrupt", "berlian" },
{ "galeon", "berlian" },
{ "peti", "kotak" },
{ "tas", "kotak" },
{ "bahan", "kotak" },
{ "collect", "kotak" },
{ "goo", "kotak" },
{ "preset", "gerigi" },
{ "panel", "gerigi" },
{ "info", "gerigi" },
{ "sesi", "gerigi" },
}
function AUX.ikonSeksi(txt)
local t = string.lower(tostring(txt or ""))
for _, pasang in ipairs(AUX.IKONKATA) do
if string.find(t, pasang[1], 1, true) then return pasang[2] end
end
return "titik"
end
local LEKUK_TAB = "        "
AUX.LEKUK_SEKSI = "       "
AUX.BHS = "en"
AUX.EN = {
["Utama"] = "Main",
["Bahan"] = "Materials",
["Tempur"] = "Combat",
["Bertahan"] = "Survival",
["Gerak"] = "Movement",
["Tampilan"] = "Visuals",
["Pengaturan"] = "Settings",
["Akses Cepat"] = "Quick Access",
["Pintasan"] = "Shortcuts",
["Lanjutan"] = "Advanced",
["Senjata"] = "Weapons",
["Dungeon Corrupt"] = "Corrupt Dungeon",
["Galeon Hantu"] = "Ghost Galleon",
["Tas"] = "Bag",
["Ladang Goo"] = "Goo Farm",
["Peti"] = "Chests",
["Teleport"] = "Teleport",
["Sesi"] = "Session",
["Kerajinan"] = "Crafting",
["Meja Kerajinan"] = "Crafting Table",
["Cara Kerjanya"] = "How It Works",
["Berdasar rekaman 2 Januari: membuat barang memakai satu paket Craft dengan nama barangnya saja, tanpa jumlah."]
= "From the 2 January recording: crafting uses one Craft packet carrying only the item name, with no amount.",
["Jadi jumlah di bawah dikirim sebagai pengiriman berulang, satu per satu, berjeda sepertiga detik."]
= "So the amount below is sent as repeated packets, one at a time, a third of a second apart.",
["Barang yang jadi masuk ke stok, bukan langsung terpasang di pulau. Memasangnya tetap Anda sendiri."]
= "What you craft goes into stock, not straight onto your island. Placing it is still up to you.",
["Daftar barangnya dibaca dari menu meja begitu Anda pernah membukanya sekali di sesi ini."]
= "The item list is read from the table's own menu once you have opened it a single time this session.",
["Barang"] = "Item",
["pilih apa yang mau dibuat"] = "pick what to make",
["Jumlah"] = "Amount",
["berapa kali paket Craft dikirim"] = "how many Craft packets to send",
["Buat Sekarang"] = "Craft Now",
["kirim paket Craft sebanyak jumlah di atas"] = "send as many Craft packets as the amount above",
["pilih barangnya dulu"] = "pick an item first",
["resepnya belum terbaca, buka menu mejanya sekali"] = "recipe not read yet, open the table's menu once",
["biaya satuan"] = "cost each",
["tanpa bahan"] = "no materials",
["bahan cukup untuk"] = "materials enough for",
["mulai membuat"] = "starting",
["jaringan game belum terbaca"] = "game network not found yet",
["jadi %d dari %d"] = "made %d of %d",
["ditolak server, sudah jadi %d dari %d"] = "server refused, made %d of %d so far",
["selesai, %d %s dibuat"] = "done, %d %s made",
["dihentikan"] = "stopped",
["Buka Peti Saat Lewat"] = "Open Chests In Passing",
["peti terbuka sendiri begitu Anda cukup dekat, tanpa teleport ke mana pun"]
= "chests open by themselves once you are close enough, with no teleport anywhere",
["%s tidak mau terbuka setelah 3 kali, dilewati"] = "%s would not open after 3 tries, skipped",
["Kesehatan"] = "Health",
["semua pekerjaan berkala sehat"] = "every periodic job is healthy",
["berhenti karena galat:"] = "stopped by an error:",
["Pencari Ikan Langka"] = "Rare Fish Finder",
["Terumbu Bawah Air"] = "Underwater Reefs",
["Petunjuk Corrupt"] = "Corrupt Hints",
["Corrupt Jalur Penuh"] = "Corrupt Full Run",
["Galeon Jalur Penuh"] = "Galleon Full Run",
["Auto Bakar"] = "Auto Burn",
["Armor Lebih Baik Saja"] = "Better Armour Only",
["Kecepatan Gerak"] = "Movement Speed",
["ESP Arena Natal"] = "Christmas Arena ESP",
["ESP Terumbu Pusaran"] = "Whirlpool Reef ESP",
["Rotasi Senjata"] = "Weapon Rotation",
["Antar Jarak Jauh"] = "Long Range Delivery",
["Paket per Siklus"] = "Packets per Cycle",
["Jarak Tembak (Studs)"] = "Shot Range (Studs)",
["Jeda Siklus"] = "Cycle Delay",
["Serahkan di HP"] = "Hand Over at HP",
["Ambang Rotasi"] = "Rotation Threshold",
["Ambang Heal"] = "Heal Threshold",
["Sebaran Umpan"] = "Cast Spread",
["Jangkauan Tas"] = "Bag Range",
["Jangkauan Collect"] = "Collect Range",
["Kecepatan Terbang"] = "Fly Speed",
["Kecepatan Jalan"] = "Walk Speed",
["Jangkauan Finder"] = "Finder Range",
["Transparansi Panel"] = "Panel Transparency",
["Skala Panel"] = "Panel Scale",
["Lanjut Tahap"] = "Next Stage",
["Ulangi dari Tahap Satu"] = "Restart from Stage One",
["    Rekam Petak Pemicu Boss"] = "    Record Boss Trigger Tile",
["Reset Daftar Peti"] = "Reset Chest List",
["Teleport ke Ikan Terdekat"] = "Teleport to Nearest Fish",
["Teleport ke Terumbu Terdekat"] = "Teleport to Nearest Reef",
["Simpan Preset"] = "Save Preset",
["Muat Preset"] = "Load Preset",
["Hapus Preset"] = "Delete Preset",
["Auto Load Preset Ini"] = "Auto Load This Preset",
["Salin Preset ke Clipboard"] = "Copy Preset to Clipboard",
["Segarkan Daftar Preset"] = "Refresh Preset List",
["Matikan Semua Fitur  [Delete]"] = "Turn Off All Features  [Delete]",
["Sembunyikan Panel  [B]"] = "Hide Panel  [B]",
["Discord - Salin Undangan"] = "Discord - Copy Invite",
["Mode Tembak"] = "Shot Mode",
["Mode Bidik"] = "Aim Mode",
["Mode Makan"] = "Eat Mode",
["Mulai dari Tahap"] = "Start from Stage",
["Golongan Bahan"] = "Material Classes",
["Tujuan Jatuhan"] = "Drop Target",
["Isi Collect"] = "Collect Contents",
["Armor Minimum"] = "Minimum Armour",
["Gaya Penanda Badan"] = "Body Marker Style",
["Target ESP"] = "ESP Targets",
["Mode Finder"] = "Finder Mode",
["Level Boost"] = "Boost Level",
["Pintasan Layang"] = "Floating Shortcuts",
["tombol FLY dan TP BASE di pojok layar, fiturnya sendiri tetap jalan"] =
"the FLY and TP BASE buttons in the screen corner, the features themselves keep working",
["Isi Akses Cepat"] = "Quick Access Contents",
["Serbu"] = "Rush",
["Sapu"] = "Sweep",
["Pintar"] = "Smart",
["Titik Kena"] = "Hit Point",
["Moncong"] = "Muzzle",
["Ambang 80"] = "Threshold 80",
["Brutal"] = "Brutal",
["Auto, baca dari badan"] = "Auto, read from body",
["Wooden ke atas"] = "Wooden and up",
["Bronze ke atas"] = "Bronze and up",
["Iron ke atas"] = "Iron and up",
["Warrior ke atas"] = "Warrior and up",
["Diamond saja"] = "Diamond only",
["Langka"] = "Rare",
["Boss Saja"] = "Boss Only",
["Semua"] = "All",
["Aura"] = "Aura",
["Kotak Hitbox"] = "Hitbox Box",
["Ringan"] = "Light",
["Sedang"] = "Medium",
["Grinder"] = "Grinder",
["Campfire"] = "Campfire",
["Tidak diantar"] = "Not delivered",
["1 Portal"] = "1 Portal",
["2 Musuh tengah"] = "2 Middle enemies",
["3 Pintu batu"] = "3 Stone door",
["4 Musuh jelly"] = "4 Jelly enemies",
["5 Peragaan 1"] = "5 Display 1",
["6 Peti baterai"] = "6 Battery chest",
["7 Pasang baterai"] = "7 Fit battery",
["8 Peragaan 2"] = "8 Display 2",
["9 Musuh minigun"] = "9 Minigun enemies",
["10 Timbangan"] = "10 Scale",
["11 Peragaan 3"] = "11 Display 3",
["12 Boss"] = "12 Boss",
["Tak Terkalahkan"] = "Untouchable",
["Borong Loot"] = "Loot Sweep",
["%s dimatikan, tidak boleh jalan bersama %s"] =
"%s turned off, it cannot run together with %s",
["Kecerahan"] = "Brightness",
["meredupkan pemandangan saja, panel tidak ikut redup"] =
"dims the scene only, the panel stays as bright",
["WASD atau analog, Space naik, arahkan kamera untuk naik turun"] =
"WASD or thumbstick, Space to rise, aim the camera to climb or dive",
["sapu peti dan barang, tanpa berkelahi"] =
"sweep chests and items, no fighting",
["satu sesi penuh, tempur dan mancing sekaligus"] =
"one full session, combat and fishing at once",
["AFK Aman"] = "Safe AFK",
["bertahan hidup, tidak bergerak"] = "stay alive, never moves",
["Farming Bahan"] = "Material Farming",
["peti, bahan, ESP barang"] = "chests, materials, item ESP",
["auto shot, ESP makhluk"] = "auto shot, creature ESP",
["Mancing"] = "Fishing",
["umpan dan pencari ikan"] = "casting and fish finder",
["tembak musuh terdekat, senjata dipegang"] = "shoots the nearest enemy, weapon in hand",
["client tidak pernah menghalangi tembakan"] = "the client never blocks your shots",
["hemat beban, damage tidak berubah"] = "lighter load, damage unchanged",
["pakai Bandage sampai HP di atas ambang"] = "uses Bandage until HP clears the threshold",
["makan sendiri saat Food di bawah 80"] = "eats by itself when Food drops below 80",
["pegang Fishing Rod, lempar tiap 0,7 detik"] = "hold a Fishing Rod, casts every 0.7 s",
["portal, drum, dan jelly Anda sendiri"] = "portal, drums and jelly on your own",
["tandai peti baterai dan hitung timbangan"] = "marks battery chests, solves the scale",
["satu larian utuh, portal sampai pulang"] = "one whole run, portal to home",
["lonceng sampai hadiah, berputar sendiri"] = "bell to reward, loops by itself",
["sapu bahan ke tas tanpa mendekat, tas dipegang sendiri"] =
"sweeps materials into the sack from afar, holds it for you",
["sapu bahan ke tas tanpa perlu mendekat"] = "sweeps materials in without walking over",
["sapu bahan dan peti sepeta ke grinder"] = "sweeps map-wide loot into the grinder",
["sama, tapi ke campfire dan bukan logam"] = "same, but campfire and non-metal",
["ke grinder, tas dipegang sendiri, tidak bisa bareng Auto Bakar"] =
"to the grinder, holds the sack for you, cannot run with Auto Bakar",
["ke campfire dan bukan logam, tidak bisa bareng Auto Scrap"] =
"to the campfire, skips metal, cannot run with Auto Scrap",
["tarik tuas merah supaya ghost pirate muncul"] = "pulls the red lever to call the ghost pirate",
["buka peti yang belum dijarah di sekitar"] = "opens unlooted chests nearby",
["pungut barang di sekitar tanpa menekan E"] = "picks up nearby items without pressing E",
["armor langsung dipakai saat dipungut"] = "armour is worn the moment it is picked up",
["WASD, Space naik, Ctrl turun"] = "WASD, Space up, Ctrl down",
["WalkSpeed dipatok, kebal reset game"] = "WalkSpeed pinned, survives game resets",
["tembus dinding, lambung kapal, dan pintu"] = "through walls, hulls and doors",
["menahan tendangan menganggur 20 menit"] = "blocks the 20 minute idle kick",
["penanda untuk benda dan makhluk di dunia"] = "markers for world items and creatures",
["arena boss Natal, teka-teki, dan bahannya"] = "Christmas boss arena, puzzle and parts",
["pemain lain disorot beserta jarak dan HP"] = "other players, with distance and HP",
["baca tabel client, tanpa beli penanda"] = "reads client tables, no paid marker",
["tujuh terumbu, terbaca dari jauh"] = "seven reefs, readable from far away",
["kabut hilang, jarak pandang terbuka"] = "fog gone, the view opens up",
["bayangan mati, area gelap jadi terlihat"] = "shadows off, dark areas become visible",
["pangkas gambar, kembali saat dimatikan"] = "trims visuals, restored when switched off",
["senjata baru langsung dapat jatah penuh"] = "a new weapon gets its full quota at once",
["musuh sekarat ditutup sniper"] = "dying enemies finished by the sniper",
["ambil senjata dari tas kalau tangan kosong"] = "draws from the bag when hands are empty",
["Scrap dan Bakar bekerja dari seluruh peta"] = "Scrap and Burn work map-wide",
["WalkSpeed, bawaan game 16"] = "WalkSpeed, game default 16",
["dipakai fitur Fly, Shift dua kali lipat"] = "used by Fly, Shift doubles it",
["berapa kali menembak tiap putaran"] = "how many shots each round",
["musuh di luar jarak ini tidak dibidik"] = "enemies beyond this are not targeted",
["detik antar siklus, 0,1 ikut tick server"] = "seconds per cycle, 0.1 tracks server tick",
["batas musuh atau titik tiap putaran"] = "cap on enemies or points per round",
["persen darah, 0 berarti sekali tembak mati"] = "health percent, 0 means one shot kill",
["penolakan beruntun sebelum ganti senjata"] = "refusals in a row before switching weapon",
["HP di bawah persen ini mulai diobati"] = "HP under this percent starts healing",
["sebaran lemparan, 0 berarti satu titik"] = "cast spread, 0 means a single point",
["pengaman saja, 2000 stud sudah sepeta"] = "a guard only, 2000 studs is map-wide",
["server cuma menyambut sekitar 10 studs"] = "the server only accepts about 10 studs",
["terbaca walau ribuan studs jauhnya"] = "readable thousands of studs away",
["0 pekat, 0,9 nyaris tembus pandang"] = "0 solid, 0.9 nearly see through",
["perbesar atau perkecil seluruh isi panel"] = "grow or shrink the whole panel",
["uji satu paket, lapor HP sebelum dan sesudah"] = "one packet, reports HP before and after",
["baca ulang senjata di tangan dan tas"] = "re-reads weapons in hand and bag",
["paksa pindah ke tahap berikutnya kalau macet"] = "force the next stage when stuck",
["mulai larian dari portal lagi"] = "start the run from the portal again",
["berdiri di petak pemicu boss, lalu tekan"] = "stand on the boss trigger tile, then press",
["peti yang sudah ditandai dicoba lagi"] = "marked chests are tried again",
["kembali ke titik awal script"] = "back to where the script started",
["pindah ke target terdekat yang ditandai"] = "moves to the nearest marked target",
["lapor jalur ikan langka di sekitar"] = "reports rare fish paths nearby",
["buang penanda berbayar yang tersimpan"] = "drops the stored paid marker",
["pindah ke permukaan tepat di atas terumbu"] = "to the surface right above the reef",
["tulis semua setelan sekarang ke nama di atas"] = "writes current settings to the name above",
["pakai setelan dari preset yang dipilih"] = "apply settings from the chosen preset",
["tekan dua kali, berkasnya hilang"] = "press twice, the file is gone",
["muat preset otomatis saat dijalankan"] = "load it automatically on start",
["buat dipindah ke perangkat lain"] = "to move it to another device",
["baca ulang folder ArchHub"] = "re-read the ArchHub folder",
["tekan lagi dalam 4 detik untuk mengembalikan"] = "press again within 4 s to restore",
["panel disembunyikan, script tetap jalan"] = "panel hidden, the script keeps running",
["semua fitur dimatikan dan panel ditutup"] = "all features off and the panel closes",
["serbu tercepat, sapu serentak, pintar berhitung"] = "rush fastest, sweep at once, smart counts",
["titik kena dari jauh, moncong hanya dekat"] = "hit point from afar, muzzle only up close",
["ambang 80, brutal makan terus"] = "threshold 80, brutal keeps eating",
["pilih tahap lalu nyalakan Corrupt Jalur Penuh"] = "pick a stage then switch on Corrupt Full Run",
["boleh centang lebih dari satu jenis"] = "more than one kind can be ticked",
["barang yang dibuang diantar ke mesin ini"] = "dropped items are sent to this machine",
["jenis barang yang dipungut"] = "which kinds of items get picked up",
["tingkat terendah yang mau diambil"] = "the lowest tier worth taking",
["aura menyala atau kotak garis saja"] = "glowing aura or outline box only",
["apa saja yang ditandai Item ESP"] = "what Item ESP marks",
["langka paling bersih, semua paling ramai"] = "rare is cleanest, all is busiest",
["ringan hanya render, sedang plus partikel"] = "light is render only, medium adds particles",
["fitur yang dipin muncul di halaman Utama"] = "pinned features show on the Main page",
["Bahasa"] = "Language",
["%d dari %d"] = "%d of %d",
["siap"] = "ready",
["JALAN"] = "WALK",
["TERBANG"] = "FLY",
["LOMPAT"] = "JUMP",
["AKTIF"] = "ACTIVE",
["Auto Shot menunggu senjata di tangan"] =
"Auto Shot is waiting for a weapon in hand",
["Auto Shot menunggu senjata siap"] = "Auto Shot is waiting for the weapon",
["Auto Shot tidak menemukan musuh dalam jarak"] =
"Auto Shot found no enemy in range",
["Auto Shot berhenti, tangan dipakai manual"] =
"Auto Shot stopped, hands used manually",
["Auto Sack menunggu Old Sack di tangan"] =
"Auto Sack is waiting for the Old Sack in hand",
["bahasa tulisan di panel, tersimpan sendiri"] = "panel text language, saved automatically",
["Perangkat yang terbaca"] = "Device detected",
["Lambang"] = "Emblem",
["Ubahan terakhir"] = "Latest changes",
["Kotak Preset"] = "Preset Box",
["tempel teks preset ke sini, lalu tekan tombol di bawahnya"] = "paste preset text here, then press the button below",
["%.1f paket/dtk lolos, %d ditolak, damage/paket ~%.0f, magasin %s"] = "%.1f packets/s through, %d rejected, damage/packet ~%.0f, magazine %s",
["%d fitur dikembalikan"] = "%d features restored",
["%d fitur dimatikan, tekan Delete lagi dalam 4 detik"] = "%d features turned off, press Delete again within 4 seconds",
["%d penanda ikan dibuang, ikannya sudah selesai"] = "%d fish markers dropped, those fish are done",
["%s dimatikan lewat chip"] = "%s turned off from the chip",
["Mode %s dimatikan"] = "Mode %s turned off",
["Mode %s, %d fitur dinyalakan"] = "Mode %s, %d features turned on",
["anti afk: %d pemutus bawaan dimatikan"] = "anti afk: %d built-in disconnectors disabled",
["anti afk: memakai sentuhan VirtualUser"] = "anti afk: using VirtualUser taps",
["anti afk: sentuhan ke-%d"] = "anti afk: tap number %d",
["antrean penuh, %d paket dilewati"] = "queue full, %d packets skipped",
["armor dikenali: %s"] = "armour detected: %s",
["armor dilewati, pilih Armor Minimum"] = "armour skipped, pick Minimum Armour",
["armor dilewati, tingkat tidak terbaca"] = "armour skipped, tier unreadable",
["armor terpakai: %s"] = "armour equipped: %s",
["auto heal: Bandage habis, HP %.0f persen"] = "auto heal: out of Bandages, HP %.0f percent",
["auto load gagal: %s"] = "auto load failed: %s",
["bahan: %s"] = "material: %s",
["galeon: %s"] = "galleon: %s",
["galeon: berdirilah di dalam galeon dulu"] = "galleon: stand inside the galleon first",
["galeon: petak pemicu boss direkam"] = "galleon: boss trigger tile recorded",
["ikan langka terdekat: %s"] = "nearest rare fish: %s",
["lipat awal gagal: %s"] = "initial collapse failed: %s",
["no fog aktif"] = "no fog on",
["no fog aktif. game pakai streaming (radius %s), benda sangat jauh tetap belum dimuat"] = "no fog on. the game uses streaming (radius %s), very distant objects are still not loaded",
["penanda %s dibuang, ikannya sudah selesai"] = "marker %s dropped, that fish is done",
["penanda %s dibuang, ikannya sudah tidak ada"] = "marker %s dropped, that fish is gone",
["penanda ikan langka: %s"] = "rare fish marker: %s",
["senjata ada di Backpack, pegang dulu supaya auto shot jalan"] = "a gun is in your Backpack, hold it so auto shot can run",
["preset %s: auto shot %s, rotasi %s, last hit %s (%s)"] = "preset %s: auto shot %s, rotation %s, last hit %s (%s)",
["teleport ke %s"] = "teleport to %s",
["teleport ke terumbu %s"] = "teleport to reef %s",
["tembak saat pegang %s"] = "shoot while holding %s",
["tes tembak: %s"] = "shot test: %s",
["tidak ada fitur yang menyala"] = "no features are on",
["tidak ada mahkota atau label Rare dalam 2000 studs"] = "no crown or Rare label within 2000 studs",
[" aktif"] = " on",
["mati"] = "off",
["finder mati"] = "finder off",
["esp terumbu mati"] = "reef esp off",
["klik X lagi"] = "click X again",
["belum ada target"] = "no target yet",
["karakter belum siap"] = "character not ready yet",
["tidak ada yang ketemu"] = "nothing found",
["%d ketemu, lihat baris status"] = "%d found, see the status line",
["tekan lagi untuk hapus "] = "press again to delete ",
["tekan sekali lagi untuk unload"] = "press once more to unload",
["Tersalin!"] = "Copied!",
["Base belum tercatat"] = "Base not recorded yet",
["PULANG"] = "GO HOME",
["BELUM\nTERCATAT"] = "NOT\nRECORDED",
["Tekan : %d dari %d"] = "Hits : %d of %d",
["Warna : kurang (%s)"] = "Colour : short (%s)",
["tidak ada fitur yang cocok dengan \""] = "no feature matches \"",
["Mode aktif: %s  .  %d fitur menyala"] = "Active mode: %s  .  %d features on",
["ubahan sendiri"] = "your own changes",
["tidak ada"] = "none",
["Kayu"] = "Wood",
["Logam"] = "Metal",
["Lain-lain"] = "Others",
["Tombol E di sekitar"] = "E prompts nearby",
["Amunisi"] = "Ammo",
["Loot, biru"] = "Loot, blue",
["Lebar Panel"] = "Panel Width",
["besar jendelanya, isinya tidak ikut mengecil"] = "the window size, the contents do not shrink with it",
["besar huruf dan saklar, isinya saja"] = "text and switch size, the contents only",
["%s  .  %s  .  kanvas 883 x 760  .  diperkecil %s kali  .  wadah %s"] = "%s  .  %s  .  canvas 883 x 760  .  scaled down %s times  .  container %s",
["%d terlihat\n%s"] = "%d visible\n%s",
["%s . kayu %d, logam %d, goo %d"] = "%s . wood %d, metal %d, goo %d",
["%s, muat %d, %d masuk, %d keluar"] = "%s, fits %d, %d in, %d out",
["langka"] = "rare",
["mancing"] = "fishing",
["tangan manual"] = "manual hand",
["tutup "] = "closing ",
["rotasi "] = "rotation ",
["auto shot "] = "auto shot ",
["chests"] = "chests",
["heal"] = "heal",
[" . ulang %d, dobel %d"] = " . repeat %d, double %d",
["    Daftar Peti Direset"] = "    Chest List Reset",
["    Reset Daftar Peti"] = "    Reset Chest List",
["  .  wadah %s"] = "  .  container %s",
[" belum ada"] = " not there yet",
[" belum masuk, warna berikutnya"] = " not in yet, next colour",
[" dengan "] = " with ",
[" gagal, berhenti di sini"] = " failed, stopping here",
[" gagal, mengulang dari lonceng"] = " failed, restarting from the bell",
[" habis, auto shot yang mengerjakan"] = " gone, auto shot is handling it",
[" tidak ada, mendekatlah ke konsolnya"] = " not there, move closer to the console",
[" tidak datang, mencoba ulang"] = " did not come, retrying",
[" tidak habis, lanjut saja"] = " not finished, carrying on",
[" tidak ketemu di pulau"] = " not found on the island",
[" untuk 100 Days at Sea"] = " for 100 Days at Sea",
[" untuk mengembalikan"] = " to restore",
["%d bahan dikirim ke tas"] = "%d materials sent to the sack",
["%d drum masuk tas"] = "%d drums into the sack",
["%d drum masuk tas dari jarak %d stud"] = "%d drums into the sack from %d studs away",
["%d sentuhan, %.0f menit lalu"] = "%d taps, %.0f minutes ago",
["%d terumbu\n%s"] = "%d reefs\n%s",
[", menunggu tanda dari server"] = ", waiting for the server to confirm",
[", tapi executor ini tidak punya pemicunya"] = ", but this executor has no trigger for it",
["1 Lonceng"] = "1 Bell",
["4 Kotak warna"] = "4 Colour boxes",
["5 Boss"] = "5 Boss",
[": pintunya sudah terbuka"] = ": the door is already open",
["Bahan Bakar"] = "Fuel",
["Boss, oranye"] = "Boss, orange",
["DITOLAK server, magasin %s"] = "REJECTED by server, magazine %s",
["KENA %s, HP %.1f -> %.1f (jarak %.0f)"] = "HIT %s, HP %.1f -> %.1f (range %.0f)",
["Syarat Auto Corrupt"] = "Auto Corrupt Requirements",
["Syarat Galeon Jalur Penuh"] = "Full Galleon Run Requirements",
["Anda harus sudah berada di dalam dungeon. Dari luar, isi dungeon belum terkirim ke client dan larian tidak punya apa pun untuk dibaca."] = "You must already be inside the dungeon. From outside, its contents have not been sent to the client and the run has nothing to read.",
["Tahap Awal harus cocok dengan tahap yang sedang Anda hadapi. Jalur penuh mulai dari situ, bukan dari tahap yang tertinggal."] = "Starting Stage must match the stage you are actually facing. The full path begins there, not at whichever stage you skipped.",
["Mulai tahap kedua, larian menunggu delapan pintu acuan terbaca dulu. Itu yang dipakai mengukur denah seed ini, dan tanpanya semua teleport ke dalam ruangan akan meleset."] = "From the second stage on, the run waits until the eight reference doors are read. They are what measures this seed's layout, and without them every teleport into a room misses.",
["Teka-teki konsol menuntut executor yang punya fireproximityprompt. Tanpa itu, tombol warnanya tidak bisa ditekan sama sekali."] = "The console puzzle needs an executor with fireproximityprompt. Without it the colour buttons cannot be pressed at all.",
["Loncengnya harus sudah dibangun di pulau. Kalau belum ada, larian berhenti di tahap pertama dan mengatakannya."] = "The bell must already be built on the island. If it is not there, the run stops at the first stage and says so.",
["Rekam Petak Pemicu Boss sekali tiap seed peta, sambil berdiri di petaknya. Tanpa rekaman itu, teleport ke arena boss memakai perkiraan dan bisa meleset."] = "Record the boss trigger tile once per map seed, standing on the tile. Without that recording, the teleport to the boss arena is an estimate and can miss.",
["Tempat Anda berdiri saat saklarnya dinyalakan jadi titik pulang sesudah bossnya kalah. Jadi nyalakan di tempat yang Anda tuju untuk putaran berikutnya."] = "Where you stand when you switch it on becomes the return point after the boss dies. So switch it on where you want to be for the next round.",
["Selama menunggu kapal tenggelam, Anda bebas ke mana saja, asal tidak berada di dalam galeon. Selama masih ada orang di dalamnya, kapal itu tidak akan tenggelam."] = "While waiting for the ship to sink you may go anywhere, as long as you are not inside the galleon. It will not sink while anyone is still aboard.",
["Keadaan Anti AFK"] = "Anti AFK State",
["Keadaan Bahan"] = "Material State",
["Konsol : "] = "Console : ",
["Konsol : -"] = "Console : -",
["Makhluk, merah"] = "Creature, red",
["Mode aktif: tidak ada"] = "Active mode: none",
["Musuh jelly"] = "Jelly enemy",
["Musuh minigun"] = "Minigun enemy",
["Musuh tengah"] = "Middle enemy",
["Pasang baterai"] = "Fit the battery",
["Peragaan 1"] = "Display 1",
["Peragaan 2"] = "Display 2",
["Peragaan 3"] = "Display 3",
["Peti baterai"] = "Battery chest",
["Peti, emas"] = "Chest, gold",
["Pintu batu"] = "Stone door",
["Sisa waktu : "] = "Time left : ",
["Sisa waktu : -"] = "Time left : -",
["Tahap Larian"] = "Run Stage",
["Terumbu "] = "Reef ",
["Urutan Warna"] = "Colour Order",
["Warna : "] = "Colour : ",
["Warna : -"] = "Colour : -",
["[ArchHub] siap. C terbang, B sembunyikan panel, X atau End unload."] = "[ArchHub] ready. C fly, B hide panel, H hide HUD, X or End unload.",
["baterai belum ada, buka petinya dulu"] = "no battery yet, open the chest first",
["baterai beres"] = "battery done",
["baterai terpasang %d dari %d, putaran %d"] = "battery fitted %d of %d, round %d",
["belum ada preset tersimpan, isi namanya lalu tekan Simpan Preset"] = "no preset saved yet, type a name then press Save Preset",
["belum di dungeon Corrupt"] = "not in the Corrupt dungeon yet",
["belum diuji"] = "not tested yet",
["benar, %d warna terkunci"] = "correct, %d colours locked",
["berkas gagal ditulis"] = "the file could not be written",
["boss fase dua, yang berevolusi"] = "boss phase two, the evolved one",
["boss lahir"] = "boss spawned",
["boss: "] = "boss: ",
["cari fitur, misal sniper"] = "search a feature, e.g. sniper",
["crate %d kg meleset, diulang"] = "crate %d kg missed, retrying",
["denah dungeon berbeda dari rekaman, selisih %d studs, titik tetap dipakai sebagai perkiraan"] = "the dungeon layout differs from the recording, %d studs off, the points are still used as an estimate",
["diterima server"] = "accepted by the server",
["ditolak server, mendatangi satu per satu"] = "rejected by the server, going one by one",
["drum untuk pintu ke-%d tidak dapat"] = "could not get a drum for door %d",
["executor ini tidak punya fireproximityprompt"] = "this executor has no fireproximityprompt",
["executor ini tidak punya writefile, preset tidak bisa disimpan"] = "this executor has no writefile, presets cannot be saved",
["executor tidak punya getcustomasset"] = "executor has no getcustomasset",
["gagal kirim"] = "send failed",
["huruf, angka, strip, dan garis bawah saja"] = "letters, digits, hyphen and underscore only",
["tidak ada crate yang bisa dikurangi, pad dikosongkan"] = "no crate on the pad can be removed, clearing the pad",
["kelebihan %d kg, menurunkan crate"] = "%d kg over, taking a crate off",
["keluar lewat portal"] = "leaving through the portal",
["kotak "] = "box ",
["kotak %s nomor %d dari %d"] = "box %s number %d of %d",
["kotak ini tidak punya pendeteksi, lewat kursor"] = "this box has no detector, using the cursor",
["kurang %d kg = %d merah + %d hijau + %d biru"] = "%d kg short = %d red + %d green + %d blue",
["semua crate sudah di pad, masih kurang %d kg"] = "every crate is on the pad and it is still %d kg short",
["kurang %d kg, crate tidak ketemu di mana pun"] = "%d kg short, no crate found anywhere",
["kurang %d kg tapi tidak ada crate yang muat"] = "%d kg short but no crate fits",
["kurang %d kg, mengumpulkan %d crate di samping pad"] = "%d kg short, gathering %d crates beside the pad",
["ladang goo, %d tuas merah, %d tarikan, %d generator"] = "goo field, %d red levers, %d pulls, %d generators",
["larian dimulai"] = "run started",
["larian selesai"] = "run finished",
["larian selesai, matikan saklarnya kalau sudah"] = "run finished, turn the switch off when you are done",
["larian selesai, menunggu portal siap lagi"] = "run finished, waiting for the portal to be ready again",
["layar timbangan belum terbaca"] = "the scale screen is not readable yet",
["layar timbangan tidak ketemu"] = "the scale screen was not found",
["lonceng ada tapi promptnya tidak ketemu"] = "the bell is there but its prompt was not found",
["lonceng galeon tidak ketemu di pulau, bangun dulu"] = "the galleon bell was not found on the island, build it first",
["masih kurang %d kg, dihitung ulang"] = "still %d kg short, recalculating",
["masuk lewat portal"] = "entering through the portal",
["masuk portal"] = "entering the portal",
["matikan semua fitur, tekan lagi untuk kembali"] = "turn off every feature, press again to restore",
["meledakkan pintu batu ke-%d"] = "blowing up stone door %d",
["memasang baterai ke slot %d"] = "fitting the battery into slot %d",
["membaca urutan, %d warna"] = "reading the order, %d colours",
["membereskan %d musuh di area tengah"] = "clearing %d enemies in the middle area",
["membereskan musuh di geladak"] = "clearing the enemies on deck",
["membereskan penjaga di dalam"] = "clearing the guards inside",
["membuka %d peti"] = "opening %d chests",
["membunyikan lonceng"] = "ringing the bell",
["mengambil hadiah boss"] = "collecting the boss reward",
["menuju lonceng"] = "heading for the bell",
["menunggu boss datang"] = "waiting for the boss to arrive",
["menunggu boss mati, auto shot yang mengerjakan"] = "waiting for the boss to die, auto shot is handling it",
["menunggu galeon tenggelam di depan lonceng"] = "waiting for the galleon to sink in front of the bell",
["menunggu portal siap lagi"] = "waiting for the portal to be ready again",
["menyeret kotak "] = "dragging box ",
["musuh di balik pintu ke-%d"] = "enemies behind door %d",
["musuh geladak"] = "deck enemies",
["musuh pintu masuk"] = "entrance enemies",
["musuh terdekat, damage pamungkas, laju paket"] = "nearest enemy, finishing damage, packet rate",
["network tidak ketemu"] = "network not found",
["no clip hidup atau mati"] = "no clip on or off",
["pasang baterai"] = "fit the battery",
["pegang Fishing Rod dulu"] = "hold a Fishing Rod first",
["pegang Old Sack dulu"] = "hold an Old Sack first",
["pegang dulu senjata ber-IsGun"] = "hold a weapon with IsGun first",
["peragaan "] = "display ",
["peragaan diam "] = "display idle ",
["peragaan diam, mendekati konsolnya dulu"] = "display idle, moving closer to the console first",
["peti %d dari %d"] = "chest %d of %d",
["peti tidak ketemu"] = "chest not found",
["pintu batu ke-%d belum meledak"] = "stone door %d has not blown yet",
["pintu batu ke-%d terbuka"] = "stone door %d is open",
["portal corrupt belum ada, ditunggu sampai 60 detik"] = "no corrupt portal yet, waiting up to 60 seconds",
["portal corrupt tidak ketemu, pasang dulu portalnya lalu nyalakan lagi"] = "corrupt portal not found, place the portal first then turn this on again",
["portal dinyalakan"] = "portal lit",
["portal keluar tidak ketemu"] = "the exit portal was not found",
["portal siap lagi, larian diulang"] = "portal ready again, running once more",
["pulau tuas tidak ketemu, dekati dulu pulaunya"] = "the lever island was not found, get closer to it first",
["salah, teka-tekinya mulai dari awal"] = "wrong, the puzzle starts over",
["pengumuman babak, bukan peragaan"] = "round announcement, not a display",
["sembunyikan atau buka panel"] = "hide or show the panel",
["semi menunggu pintu peragaan 1 terbuka"] = "semi waiting for display 1's door to open",
["semua peti dibuka"] = "every chest opened",
["senjata sibuk"] = "weapon busy",
["sentuhan "] = "tap ",
["server membalas %q, bukan konfirmasi kena"] = "the server replied %q, not a hit confirmation",
["sudah di dalam dungeon"] = "already inside the dungeon",
["tabel CreatureClient tidak ketemu"] = "the CreatureClient table was not found",
["tas %d, grinder %d, campfire %d, peti %d, antar %d"] = "sack %d, grinder %d, campfire %d, chest %d, delivered %d",
["tas 0, grinder 0, campfire 0"] = "sack 0, grinder 0, campfire 0",
["tas jarak jauh ditolak server, mendatangi satu per satu"] = "the server rejected the ranged sack, going one by one",
["tas kosong di pintu ke-%d, mengambil drum lagi"] = "sack empty at door %d, fetching another drum",
["pegang Harpoon dulu, selama tidak dipegang tidak ada yang terkirim"] = "hold the Harpoon first, nothing is sent while it is not held",
["harpoon tidak dipegang, pengiriman dijeda"] = "harpoon not held, delivery paused",
["belum ada barang untuk menguji titik jatuh"] = "no item yet to test the drop point",
["titik jatuh tidak terukur, berdiri di mulut mesin dulu"] = "drop point could not be measured, standing at the machine mouth for now",
["uji titik jatuh: barang mendarat %d stud dari mulut mesin"] = "drop point test: the item landed %d studs from the machine mouth",
["berdiri di depan mesin dipakai"] = "standing in front of the machine is in use",
["berdiri di depan meleset, kembali berdiri di mulut mesin"] = "standing in front missed, back to standing at the machine mouth",
["tas tidak ada di tangan maupun di ransel"] = "the sack is neither in hand nor in the backpack",
["HUD tempur melayang dibubarkan, isinya pindah ke kartu Tempur di tab Main"] =
"the floating combat HUD is gone, its readout moved to the Combat card in Main",
["Panel Status, Hasil Uji Jarak Jauh, dan lima tombol uji coba dihapus"] =
"the Status panel, Ranged Test Result, and five test buttons removed",
["Auto Equip Senjata dihapus beserta isiannya di preset"] =
"Auto Equip Weapon removed, along with its preset field",
["Perbaikan: tiap tombol dan gerakan tetikus tidak lagi mengecilkan panel"] =
"fix: every key and mouse move no longer shrinks the panel",
["Peragaan konsol kini disimak sejak pintu gate terbuka, tidak perlu dipancing"] =
"the console sequence is now heard from the moment the gate opens, no poke needed",
["Di HP, sapuan gulir di atas rel slider tidak lagi menggeser nilainya"] =
"on phones, a scroll swipe over a slider track no longer moves its value",
["Auto Galeon dari base: titik geladak kini terbaca, karakter benar berpindah"] =
"Auto Galleon from base: the deck point now resolves, the character really moves",
["Kartu Tahap Galeon kini menyebut apa yang benar-benar dilihat klien"] =
"the Galleon Stage card now states what the client actually sees",
["Auto Galeon dari base: kapal yang belum terkirim dicari sambil mendekat"] =
"Auto Galleon from base: a ship not yet streamed in is found by closing in",
["Galeon memakai pengumuman hijau game sebagai penanda muncul dan tenggelam"] =
"the galleon run now uses the game's green announcements as its markers",
["Sapuan pencari kapal diperbaiki, yang kemarin mentok jauh sebelum kapalnya"] =
"the ship sweep is fixed, yesterday's stopped far short of the ship",
["Posisi kapal diingat antar sesi, lompatan pertama langsung ke sana"] =
"the ship position is remembered between sessions, the first hop goes straight there",
["Titik galeon dicatat per seed peta, termasuk saat Anda main dengan tangan"] =
"the galleon point is recorded per map seed, including while you play by hand",
["Tahap Galeon"] = "Galleon Stage",
["galeon: petak pemicu boss tersimpan dalam bentuk lama, arah kapal tidak terbaca"] = "galleon: boss trigger tile saved in the old form, the ship's facing could not be read",
["pulang ke titik awal Anda"] = "back at the spot you started from",
["jauh dari mesin, isi tas ditahan dulu"] = "away from the machine, the sack is held for now",
["keluar langsung berhasil, sudah di titik pulang"] = "the direct exit worked, already at the return point",
["pulang ke api unggun"] = "heading home to the campfire",
["keluar langsung ditolak, memakai portal"] = "direct exit refused, using the portal",
["keluar langsung berhasil, sudah di api unggun"] = "direct exit worked, already at the campfire",
["mencoba keluar langsung tanpa portal"] = "trying to leave directly without the portal",
["masuk langsung ditolak, memakai portal"] = "direct entry refused, using the portal",
["masuk langsung berhasil"] = "direct entry worked",
["mencoba masuk langsung tanpa portal"] = "trying to enter directly without the portal",
["galeon: petak pemicu boss direkam untuk sesi ini, berkas tidak bisa ditulis"] = "galleon: boss trigger tile recorded for this session only, the file could not be written",
["galeon: petak pemicu boss direkam dan tersimpan"] = "galleon: boss trigger tile recorded and saved",
["denah dungeon terukur"] = "dungeon layout measured",
["pintu acuan dungeon tidak terbaca, berhenti"] = "dungeon reference doors never loaded, stopping",
["menunggu pintu acuan dungeon terbaca"] = "waiting for the dungeon reference doors to load",
["wadah ada"] = "container present",
["wadah tidak ada"] = "no container",
["galeon ada"] = "galleon present",
["galeon tidak ada"] = "no galleon",
["anak"] = "children",
["bagian"] = "part",
["pivot"] = "pivot",
["jarak"] = "distance",
["streaming"] = "streaming",
["gagal"] = "failed",
["ingat"] = "remembered",
["peta tercatat"] = "maps recorded",
["belum ada titik tersimpan"] = "no point stored yet",
["kapal terbaca di titik yang diingat, lanjut naik"] =
"ship readable at a remembered point, heading up",
["Perbaikan: kapal yang hilang dari panel karena jauh tidak lagi dikira tenggelam"] =
"fix: a ship that drops off the panel because of distance is no longer read as sunk",
["kapal lenyap dari dekat, dihitung tenggelam"] =
"the ship vanished at close range, counted as sunk",
["pengumuman: kapal hantu sudah muncul"] = "announcement: the ghost galleon has appeared",
["pengumuman: kapal hantu sudah tenggelam"] = "announcement: the ghost galleon has sunk",
["menengok tempat kapal terakhir"] = "checking where the ship was last time",
["kapal terbaca di tempat yang sama, lanjut naik"] =
"ship readable in the same place, heading up",
["kapal sudah lahir tapi masih di luar jangkauan, mendekat"] =
"the ship has spawned but is still out of range, closing in",
["menunggu kabar galeon tenggelam"] = "waiting for word that the galleon sank",
["masih di dalam galeon, keluar dulu"] = "still inside the galleon, getting out first",
["kapal tenggelam, siap membunyikan lonceng lagi"] =
"ship sunk, ready to ring the bell again",
["kapal belum terbaca dari sini, mendekat dulu"] =
"the ship is not readable from here, closing in first",
["kapal terbaca, lanjut naik ke geladak"] =
"ship readable, heading up to the deck",
["kapal tidak ketemu sesudah sapuan penuh, kembali ke lonceng"] =
"ship not found after a full sweep, returning to the bell",
["kapalnya ada tapi titik geladaknya belum terbaca"] =
"the ship is there but its deck point cannot be read yet",
["teleport ke geladak tidak mendarat, mengulang"] =
"the teleport to the deck did not land, retrying",
["teleport ke petak pemicu boss"] = "teleporting to the boss trigger tile",
["tempel teks preset di kotak, lalu tekan Pakai di sebelahnya"] = "paste the preset text in the box, then press Apply beside it",
["tenggelam tidak datang, mencoba ulang"] = "the sinking did not come, retrying",
["terbang hidup atau mati"] = "fly on or off",
["tidak ada Bandage"] = "no Bandage",
["tidak ada bahan dalam jangkauan"] = "no material in range",
["tidak ada musuh"] = "no enemy",
["tidak ada musuh dalam "] = "no enemy within ",
["tidak ada musuh di pintu masuk"] = "no enemy at the entrance",
["tidak ada senjata"] = "no weapon",
["tidak ada senjata terbaca, pastikan ada di tangan atau Backpack"] = "no weapon detected, make sure it is in hand or in the Backpack",
["tidak ada terumbu yang terbaca"] = "no reef detected",
["tidak ada tuas berkain merah di pulau ini"] = "no red-cloth lever on this island",
["tidak ada yang cocok dalam jangkauan"] = "nothing matching in range",
["tidak bernama"] = "unnamed",
["timbangan beres"] = "scale done",
["timbangan pas di %d kg"] = "scale exact at %d kg",
["unduhan gagal"] = "download failed",
["urutan dikirim, menunggu pengumuman"] = "order sent, waiting for the announcement",
["waktu habis"] = "out of time",
["ESP Terumbu"] = "Reef ESP",
["READY"] = "READY",
["%d penanda dibuang"] = "%d markers dropped",
["nyalakan ESP terumbu dulu"] = "turn on reef ESP first",
["%s jauh, %d ditarik, %d siap, %d terkirim"] = "%s away, %d pulled, %d ready, %d sent",
["kotaknya kosong, tempel presetnya dulu"] = "the box is empty, paste the preset first",
["belum dicoba"] = "not tried yet",
["gagal, %d calon dicoba"] = "failed, %d candidates tried",
["Lokal"] = "Local",
["isi preset bukan tabel"] = "preset content is not a table",
["executor tidak punya writefile"] = "executor has no writefile",
["gagal menyandi preset"] = "failed to encode the preset",
["tersimpan sebagai %s"] = "saved as %s",
["gagal menulis file"] = "failed to write the file",
["executor tidak punya readfile"] = "executor has no readfile",
["preset %s tidak ada"] = "preset %s does not exist",
["gagal membaca file"] = "failed to read the file",
["isi file rusak"] = "the file content is broken",
["preset %s dimuat"] = "preset %s loaded",
["tidak didukung"] = "not supported",
["preset tidak ada"] = "preset does not exist",
["preset dihapus"] = "preset deleted",
["gagal menghapus"] = "failed to delete",
["auto load dimatikan"] = "auto load turned off",
["preset gagal dibaca"] = "could not read the preset",
["ada di Kotak Preset, salin dari sana"] = "it is in the Preset Box, copy it from there",
["executor tidak punya setclipboard"] = "executor has no setclipboard",
["%d dimatikan, tekan lagi untuk kembali"] = "%d turned off, press again to restore",
}
AUX.ENbalik = {}
for k, v in pairs(AUX.EN) do
if AUX.ENbalik[v] == nil then AUX.ENbalik[v] = k end
end
function AUX.kunci(t)
if type(t) ~= "string" then return t end
if AUX.EN[t] ~= nil then return t end
return AUX.ENbalik[t] or t
end
function AUX.tr(s)
if AUX.BHS ~= "en" then return s end
local t = AUX.EN[s]
if t == nil then return s end
return t
end
function AUX.rakit(asli, gaya)
local s = AUX.tr(asli)
if gaya == "seksi" then return AUX.LEKUK_SEKSI .. string.upper(s) end
if gaya == "tab" then return LEKUK_TAB .. s end
if gaya == "tombol" then return "    " .. s end
if gaya == "opsi" then return "   " .. s end
if gaya == "besar" then return string.upper(s) end
return s
end
function AUX.hias(inst, asli, gaya)
asli = AUX.kunci(asli)
if AUX.EN[asli] ~= nil then
inst:SetAttribute("Asli", asli)
if gaya then inst:SetAttribute("Gaya", gaya) end
end
inst.Text = AUX.rakit(asli, gaya)
return inst
end
function AUX.segarBahasa()
for _, d in ipairs(sg:GetDescendants()) do
local asli = d:GetAttribute("Asli")
if asli ~= nil and (d:IsA("TextLabel") or d:IsA("TextButton")) then
d.Text = AUX.rakit(asli, d:GetAttribute("Gaya"))
end
local pet = d:GetAttribute("AsliPetunjuk")
if pet ~= nil and d:IsA("TextBox") then
d.PlaceholderText = AUX.tr(pet)
end
end
if UIX.repaintAll then pcall(UIX.repaintAll) end
if UIX.terapkan then pcall(UIX.terapkan) end
end
local sideOrder = 0
local function tab(id, label)
sideOrder = sideOrder + 1
local b = Instance.new("TextButton")
b.Size = UDim2.new(1, 0, 0, 42)
b.BackgroundColor3 = T.side
b.BorderSizePixel = 0
b.AutoButtonColor = false
b.Font = Enum.Font.GothamBold
b.TextSize = 15
b.TextColor3 = T.dim
b.TextXAlignment = Enum.TextXAlignment.Left
AUX.hias(b, label, "tab")
b.LayoutOrder = sideOrder
b.Parent = side
Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
b:SetAttribute("Label", label)
gambarIkon(b, AUX.IKONTAB[id] or "titik", 14, IKONWARNA[id] or T.acc, 10)
local garis = Instance.new("Frame")
garis.Name = "Garis"
garis.Size = UDim2.fromOffset(3, 16)
garis.Position = UDim2.new(0, 0, 0.5, -8)
garis.BackgroundColor3 = T.acc
garis.BackgroundTransparency = 1
garis.BorderSizePixel = 0
garis.Parent = b
Instance.new("UICorner", garis).CornerRadius = UDim.new(1, 0)
b.MouseEnter:Connect(function()
if aktif ~= id then b.BackgroundColor3 = T.card end
end)
b.MouseLeave:Connect(function()
if aktif ~= id then b.BackgroundColor3 = T.side end
end)
local p = Instance.new("ScrollingFrame")
p.Size = UDim2.fromScale(1, 1)
p.BackgroundTransparency = 1
p.BorderSizePixel = 0
p.ScrollBarThickness = 3
p.ScrollBarImageColor3 = T.acc
p.CanvasSize = UDim2.new()
p.AutomaticCanvasSize = Enum.AutomaticSize.Y
p.Visible = false
p.Parent = body
local ly = Instance.new("UIListLayout", p)
ly.Padding = UDim.new(0, 10)
local pd = Instance.new("UIPadding", p)
pd.PaddingRight = UDim.new(0, 8)
pd.PaddingBottom = UDim.new(0, 8)
p:SetAttribute("Tab", id)
pages[id] = p
tabs[id] = b
b.MouseButton1Click:Connect(function() pilih(id) end)
return p
end
local repaints = {}
UIX.repaintAll = function()
for _, f in ipairs(repaints) do pcall(f) end
end
local ord = 0
local function nextOrd() ord = ord + 1; return ord end
local function judul(page, txt)
local grup = Instance.new("Frame")
grup.Name = "Grup"
grup.Size = UDim2.new(1, 0, 0, 0)
grup.AutomaticSize = Enum.AutomaticSize.Y
grup.BackgroundColor3 = T.side
grup.BackgroundTransparency = math.min(0.4, UIX.tembus or 0.25)
grup.BorderSizePixel = 0
grup.LayoutOrder = nextOrd()
grup.Parent = page
grup:SetAttribute("Grup", true)
Instance.new("UICorner", grup).CornerRadius = UDim.new(0, 14)
do
local gst = Instance.new("UIStroke", grup)
gst.Color = T.line
gst.Thickness = 1
gst.Transparency = 0.4
end
do
local gl = Instance.new("UIListLayout", grup)
gl.Padding = UDim.new(0, 6)
gl.SortOrder = Enum.SortOrder.LayoutOrder
local gp = Instance.new("UIPadding", grup)
gp.PaddingTop = UDim.new(0, 8)
gp.PaddingBottom = UDim.new(0, 8)
gp.PaddingLeft = UDim.new(0, 8)
gp.PaddingRight = UDim.new(0, 8)
end
local l = Instance.new("TextButton")
l.Name = "Hdr"
l.Size = UDim2.new(1, 0, 0, 30)
l.BackgroundTransparency = 1
l.AutoButtonColor = false
l.Font = Enum.Font.GothamBold
l.TextSize = 12
l.TextColor3 = T.acc
l.TextXAlignment = Enum.TextXAlignment.Left
AUX.hias(l, txt, "seksi")
l.LayoutOrder = 0
l.Parent = grup
l:SetAttribute("Hdr", true)
gambarIkon(l, AUX.ikonSeksi(txt), 10,
IKONWARNA[page:GetAttribute("Tab")] or T.acc, 2)
l:SetAttribute("Tutup", false)
local isi = Instance.new("Frame")
isi.Name = "Isi"
isi.Size = UDim2.new(1, 0, 0, 0)
isi.AutomaticSize = Enum.AutomaticSize.Y
isi.BackgroundTransparency = 1
isi.LayoutOrder = 1
isi.Parent = grup
do
local il = Instance.new("UIListLayout", isi)
il.Padding = UDim.new(0, 8)
il.SortOrder = Enum.SortOrder.LayoutOrder
end
UIX.grup[page] = isi
UIX.kaca[#UIX.kaca+1] = grup
local hitung = Instance.new("TextLabel")
hitung.Size = UDim2.fromOffset(90, 20)
hitung.AnchorPoint = Vector2.new(1, 0.5)
hitung.Position = UDim2.new(1, -30, 0.5, 0)
hitung.BackgroundTransparency = 1
hitung.Font = Enum.Font.Gotham
hitung.TextSize = 11
hitung.TextColor3 = T.ok
hitung.TextXAlignment = Enum.TextXAlignment.Right
hitung.Text = ""
hitung.Parent = l
local tanda = Instance.new("TextLabel")
tanda.Size = UDim2.fromOffset(20, 20)
tanda.AnchorPoint = Vector2.new(1, 0.5)
tanda.Position = UDim2.new(1, 0, 0.5, 0)
tanda.BackgroundColor3 = T.card2
tanda.BackgroundTransparency = 0.25
tanda.Font = Enum.Font.GothamBold
tanda.TextSize = 14
tanda.TextColor3 = T.acc
tanda.Text = "-"
tanda.Parent = l
Instance.new("UICorner", tanda).CornerRadius = UDim.new(0, 6)
local pdj = Instance.new("UIPadding", l)
pdj.PaddingLeft = UDim.new(0, 4)
pdj.PaddingRight = UDim.new(0, 4)
l.MouseEnter:Connect(function()
tanda.BackgroundTransparency = 0
l.TextColor3 = T.text
end)
l.MouseLeave:Connect(function()
tanda.BackgroundTransparency = 0.25
l.TextColor3 = T.acc
end)
l:SetAttribute("Kunci", "")
local ent = { hdr = l, lbl = hitung, grup = grup, isi = isi, page = page, kunci = {} }
UIX.seksi[#UIX.seksi+1] = ent
ent.lipat = function(tutup)
l:SetAttribute("Tutup", tutup)
tanda.Text = tutup and "+" or "-"
isi.Visible = not tutup
end
l.MouseButton1Click:Connect(function()
ent.lipat(not l:GetAttribute("Tutup"))
if UIX.terapkan then UIX.terapkan() end
end)
return l
end
local function kartu(page, tinggi)
local f = Instance.new("Frame")
tinggi = math.floor(tinggi * (sg:GetAttribute("Kartu") or 1.24) + 0.5)
f.Size = UDim2.new(1, 0, 0, tinggi)
f.BackgroundColor3 = T.card
f.BackgroundTransparency = UIX.tembus or 0.25
f.BorderSizePixel = 0
f.LayoutOrder = nextOrd()
f.Parent = UIX.grup[page] or page
Instance.new("UICorner", f).CornerRadius = UDim.new(0, 12)
local st = Instance.new("UIStroke", f)
st.Color = T.line
st.Thickness = 1
st.Transparency = 0.35
f:SetAttribute("Tepi", true)
local tepi = Instance.new("Frame")
tepi.Name = "TepiAksen"
tepi.Size = UDim2.new(0, 3, 1, -16)
tepi.Position = UDim2.fromOffset(0, 8)
tepi.BackgroundColor3 = T.acc
tepi.BackgroundTransparency = 1
tepi.BorderSizePixel = 0
tepi.ZIndex = 2
tepi.Parent = f
Instance.new("UICorner", tepi).CornerRadius = UDim.new(1, 0)
local TSX = game:GetService("TweenService")
local masuk = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
f.MouseEnter:Connect(function()
TSX:Create(tepi, masuk, { BackgroundTransparency = 0.1 }):Play()
TSX:Create(st, masuk, { Transparency = 0.1 }):Play()
end)
f.MouseLeave:Connect(function()
TSX:Create(tepi, masuk, { BackgroundTransparency = 1 }):Play()
TSX:Create(st, masuk, { Transparency = 0.35 }):Play()
end)
UIX.kaca[#UIX.kaca+1] = f
return f
end
local function kartuPas(page, tinggiJadi)
local k = sg:GetAttribute("Kartu") or 1
if k <= 0 then k = 1 end
return kartu(page, math.ceil(tinggiJadi / k))
end
local function teks(parent, txt, size, warna, x, y, w, tebal)
local l = Instance.new("TextLabel")
size = skalaHuruf(size)
l.Size = UDim2.new(1, w or -120, 0, size + 6)
l.Position = UDim2.fromOffset(x, y)
l.BackgroundTransparency = 1
l.Font = tebal and Enum.Font.GothamBold or Enum.Font.Gotham
l.TextSize = size
l.TextColor3 = warna
l.TextXAlignment = Enum.TextXAlignment.Left
l.TextTruncate = Enum.TextTruncate.AtEnd
AUX.hias(l, txt)
l.Parent = parent
return l
end
local function bungkus(f, l, y)
l.TextTruncate = Enum.TextTruncate.None
l.TextWrapped = true
l.TextYAlignment = Enum.TextYAlignment.Top
l.AutomaticSize = Enum.AutomaticSize.Y
local satu = l.Size.Y.Offset
local lalu = 0
local batas = (y or l.Position.Y.Offset) + satu
local function atur()
local sk = mSkala.Scale
if type(sk) ~= "number" or sk ~= sk or sk <= 0 then sk = 1 end
local tambah = math.max(0, l.AbsoluteSize.Y / sk - satu)
local beda = tambah - lalu
if math.abs(beda) < 1 then return end
lalu = tambah
f.Size = UDim2.new(1, 0, 0, f.Size.Y.Offset + beda)
for _, b in ipairs(f:GetChildren()) do
if b ~= l and b:IsA("GuiObject")
and b.Position.Y.Scale == 0
and b.Position.Y.Offset >= batas then
b.Position = b.Position + UDim2.fromOffset(0, beda)
end
end
end
bind(l:GetPropertyChangedSignal("AbsoluteSize"), atur)
task.defer(atur)
return l
end
local function ketTeks(f, txt, x, y, w)
return bungkus(f, teks(f, txt, 11, T.dim, x, y, w), y)
end
local function catatan(page, tajuk, baris)
local f = Instance.new("Frame")
f.Name = "Catatan"
f.Size = UDim2.new(1, 0, 0, 0)
f.AutomaticSize = Enum.AutomaticSize.Y
f.BackgroundColor3 = T.card
f.BackgroundTransparency = UIX.tembus or 0.25
f.BorderSizePixel = 0
f.LayoutOrder = nextOrd()
f.Parent = UIX.grup[page] or page
Instance.new("UICorner", f).CornerRadius = UDim.new(0, 12)
local st = Instance.new("UIStroke", f)
st.Color = T.cool
st.Thickness = 1
st.Transparency = 0.6
f:SetAttribute("Tepi", true)
UIX.kaca[#UIX.kaca+1] = f
do
local ll = Instance.new("UIListLayout", f)
ll.Padding = UDim.new(0, 6)
ll.SortOrder = Enum.SortOrder.LayoutOrder
local pd = Instance.new("UIPadding", f)
pd.PaddingTop = UDim.new(0, 8)
pd.PaddingBottom = UDim.new(0, 8)
pd.PaddingLeft = UDim.new(0, 10)
pd.PaddingRight = UDim.new(0, 10)
end
local hdr = Instance.new("TextButton")
hdr.Size = UDim2.new(1, 0, 0, 26)
hdr.BackgroundTransparency = 1
hdr.Text = ""
hdr.AutoButtonColor = false
hdr.LayoutOrder = 1
hdr.Parent = f
local lencana = Instance.new("Frame")
lencana.Size = UDim2.fromOffset(20, 20)
lencana.Position = UDim2.new(0, 0, 0.5, -10)
lencana.BackgroundColor3 = T.cool
lencana.BackgroundTransparency = 0.78
lencana.BorderSizePixel = 0
lencana.Parent = hdr
Instance.new("UICorner", lencana).CornerRadius = UDim.new(1, 0)
do
local lst = Instance.new("UIStroke", lencana)
lst.Color = T.cool
lst.Thickness = 1
lst.Transparency = 0.45
end
do
local i = Instance.new("TextLabel")
i.Size = UDim2.fromScale(1, 1)
i.BackgroundTransparency = 1
i.Font = Enum.Font.GothamBold
i.TextSize = skalaHuruf(11)
i.TextColor3 = T.cool
i.Text = "i"
i.Parent = lencana
end
local jl = Instance.new("TextLabel")
jl.Size = UDim2.new(1, -52, 1, 0)
jl.Position = UDim2.fromOffset(28, 0)
jl.BackgroundTransparency = 1
jl.Font = Enum.Font.GothamBold
jl.TextSize = skalaHuruf(12)
jl.TextColor3 = T.cool
jl.TextXAlignment = Enum.TextXAlignment.Left
AUX.hias(jl, tajuk)
jl.Parent = hdr
local panah = Instance.new("TextLabel")
panah.Size = UDim2.fromOffset(18, 18)
panah.Position = UDim2.new(1, -18, 0.5, -9)
panah.BackgroundTransparency = 1
panah.Font = Enum.Font.GothamBold
panah.TextSize = skalaHuruf(11)
panah.TextColor3 = T.dim
panah.Text = "+"
panah.Parent = hdr
local isi = Instance.new("Frame")
isi.Name = "Isi"
isi.Size = UDim2.new(1, 0, 0, 0)
isi.AutomaticSize = Enum.AutomaticSize.Y
isi.BackgroundTransparency = 1
isi.BorderSizePixel = 0
isi.Visible = false
isi.LayoutOrder = 2
isi.Parent = f
do
local ll = Instance.new("UIListLayout", isi)
ll.Padding = UDim.new(0, 5)
ll.SortOrder = Enum.SortOrder.LayoutOrder
end
for i, teksBaris in ipairs(baris) do
local row = Instance.new("Frame")
row.Size = UDim2.new(1, 0, 0, 0)
row.AutomaticSize = Enum.AutomaticSize.Y
row.BackgroundTransparency = 1
row.BorderSizePixel = 0
row.LayoutOrder = i
row.Parent = isi
local titik = Instance.new("Frame")
titik.Size = UDim2.fromOffset(4, 4)
titik.Position = UDim2.fromOffset(6, 7)
titik.BackgroundColor3 = T.ok
titik.BorderSizePixel = 0
titik.Parent = row
Instance.new("UICorner", titik).CornerRadius = UDim.new(1, 0)
local l = Instance.new("TextLabel")
l.Size = UDim2.new(1, -20, 0, 0)
l.Position = UDim2.fromOffset(20, 0)
l.AutomaticSize = Enum.AutomaticSize.Y
l.BackgroundTransparency = 1
l.Font = Enum.Font.Gotham
l.TextSize = skalaHuruf(11)
l.TextColor3 = T.dim
l.TextXAlignment = Enum.TextXAlignment.Left
l.TextYAlignment = Enum.TextYAlignment.Top
l.TextWrapped = true
AUX.hias(l, teksBaris)
l.Parent = row
end
local buka = false
local TSX = game:GetService("TweenService")
local gerak = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
hdr.MouseButton1Click:Connect(function()
buka = not buka
isi.Visible = buka
panah.Text = buka and "\u{2013}" or "+"
TSX:Create(st, gerak,
{ Transparency = buka and 0.25 or 0.6 }):Play()
TSX:Create(jl, gerak,
{ TextColor3 = buka and T.text or T.cool }):Play()
end)
hdr.MouseEnter:Connect(function()
TSX:Create(panah, gerak, { TextColor3 = T.cool }):Play()
end)
hdr.MouseLeave:Connect(function()
TSX:Create(panah, gerak, { TextColor3 = T.dim }):Play()
end)
return f
end
local function saklar(page, key, nama, ket)
local f = kartu(page, ket and 58 or 44)
local dy = math.max(34, skalaHuruf(13) + 18)
local judulTxt = bungkus(f, teks(f, nama, 13, T.text, 14,
ket and 10 or 14, -80, true), ket and 10 or 14)
if ket then ketTeks(f, ket, 14, dy, -80) end
local track = Instance.new("Frame")
track.Size = UDim2.fromOffset(42, 22)
track.AnchorPoint = Vector2.new(1, 0.5)
track.Position = UDim2.new(1, -14, 0.5, 0)
track.BackgroundColor3 = T.off
track.BorderSizePixel = 0
track.Parent = f
Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
local knob = Instance.new("Frame")
knob.Size = UDim2.fromOffset(16, 16)
knob.Position = UDim2.fromOffset(3, 3)
knob.BackgroundColor3 = Color3.fromRGB(245, 245, 245)
knob.BorderSizePixel = 0
knob.Parent = track
Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
local TSS = game:GetService("TweenService")
local pegas = TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local lembut = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local kilau = Instance.new("UIStroke", track)
kilau.Color = T.ok
kilau.Thickness = 0
kilau.Transparency = 0.2
local onLalu = nil
local function cat()
local on = S[key] == true
local berubah = (onLalu ~= nil) and (onLalu ~= on)
onLalu = on
local tujuan = on and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3)
if berubah then
TSS:Create(track, lembut,
{ BackgroundColor3 = on and T.ok or T.off }):Play()
TSS:Create(knob, pegas, { Position = tujuan }):Play()
if on then
kilau.Thickness = 3
kilau.Transparency = 0.1
TSS:Create(kilau, TweenInfo.new(0.45),
{ Thickness = 0, Transparency = 1 }):Play()
end
else
track.BackgroundColor3 = on and T.ok or T.off
knob.Position = tujuan
end
judulTxt.TextColor3 = on and T.ok or T.text
end
cat()
UIX.denyut[#UIX.denyut+1] = { f = f, key = key }
local hit = Instance.new("TextButton")
hit.Size = UDim2.fromScale(1, 1)
hit.BackgroundTransparency = 1
hit.Text = ""
hit.Parent = f
hit.MouseEnter:Connect(function() f.BackgroundColor3 = T.card2 end)
hit.MouseLeave:Connect(function() f.BackgroundColor3 = T.card end)
hit.MouseButton1Click:Connect(function()
S[key] = not S[key]
if AUX.jagaPasangan then AUX.jagaPasangan() end
if AUX.jagaScrap then AUX.jagaScrap() end
cat()
if UIX.hitungSeksi then UIX.hitungSeksi() end
if UIX.lepasMode then UIX.lepasMode() end
end)
repaints[#repaints+1] = cat
local sk = UIX.seksi[#UIX.seksi]
if sk then sk.kunci[#sk.kunci+1] = key end
return cat
end
local function saklarVar(page, nama, ket, ambil, pasang)
local f = kartu(page, ket and 58 or 44)
local dy = math.max(34, skalaHuruf(13) + 18)
local judulTxt = bungkus(f, teks(f, nama, 13, T.text, 14,
ket and 10 or 14, -80, true), ket and 10 or 14)
if ket then ketTeks(f, ket, 14, dy, -80) end
local track = Instance.new("Frame")
track.Size = UDim2.fromOffset(42, 22)
track.AnchorPoint = Vector2.new(1, 0.5)
track.Position = UDim2.new(1, -14, 0.5, 0)
track.BackgroundColor3 = T.off
track.BorderSizePixel = 0
track.Parent = f
Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
local knob = Instance.new("Frame")
knob.Size = UDim2.fromOffset(16, 16)
knob.Position = UDim2.fromOffset(3, 3)
knob.BackgroundColor3 = Color3.fromRGB(245, 245, 245)
knob.BorderSizePixel = 0
knob.Parent = track
Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
local function cat()
local on = ambil() == true
track.BackgroundColor3 = on and T.ok or T.off
knob.Position = on and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3)
judulTxt.TextColor3 = on and T.ok or T.text
end
cat()
local hit = Instance.new("TextButton")
hit.Size = UDim2.fromScale(1, 1)
hit.BackgroundTransparency = 1
hit.Text = ""
hit.Parent = f
hit.MouseButton1Click:Connect(function()
pasang(not (ambil() == true))
cat()
if UIX.hitungSeksi then UIX.hitungSeksi() end
end)
repaints[#repaints+1] = cat
local sk = UIX.seksi[#UIX.seksi]
if sk then sk.kunci[#sk.kunci+1] = ambil end
return cat
end
local function dropdown(page, nama, ket, opsi, ambil, pasang, banyak)
local tinggiTutup = 58
local barisT = 32
local f = kartu(page, tinggiTutup)
local dasar = f.Size.Y.Offset
teks(f, nama, 13, T.text, 14, 10, -150, true)
if ket then ketTeks(f, ket, 14, 30, -150) end
local tombolPilih = Instance.new("TextButton")
tombolPilih.Size = UDim2.fromOffset(132, 28)
tombolPilih.AnchorPoint = Vector2.new(1, 0)
tombolPilih.Position = UDim2.new(1, -14, 0, 14)
tombolPilih.BackgroundColor3 = T.card2
tombolPilih.BorderSizePixel = 0
tombolPilih.AutoButtonColor = false
tombolPilih.Font = Enum.Font.GothamBold
tombolPilih.TextSize = 11
tombolPilih.TextColor3 = T.acc
tombolPilih.Parent = f
Instance.new("UICorner", tombolPilih).CornerRadius = UDim.new(0, 8)
local TAMPAK = 6
local isiT = barisT * #opsi + 8
local kotakT = math.min(isiT, barisT * TAMPAK + 8)
local kotak = Instance.new("ScrollingFrame")
kotak.Size = UDim2.fromOffset(176, kotakT)
kotak.BackgroundColor3 = T.side
kotak.BackgroundTransparency = 0.05
kotak.BorderSizePixel = 0
kotak.Visible = false
kotak.ZIndex = 60
kotak.ClipsDescendants = true
kotak.ScrollBarThickness = 4
kotak.ScrollBarImageColor3 = T.acc
kotak.ScrollingDirection = Enum.ScrollingDirection.Y
kotak.CanvasSize = UDim2.fromOffset(0, isiT)
kotak.Parent = m
Instance.new("UICorner", kotak).CornerRadius = UDim.new(0, 10)
do
local st = Instance.new("UIStroke", kotak)
st.Color = T.acc
st.Thickness = 1
st.Transparency = 0.45
end
local kotakPad = Instance.new("UIPadding", kotak)
kotakPad.PaddingTop = UDim.new(0, 4)
kotakPad.PaddingLeft = UDim.new(0, 4)
kotakPad.PaddingRight = UDim.new(0, 4)
local kotakList = Instance.new("UIListLayout", kotak)
kotakList.Padding = UDim.new(0, 2)
local function tempel()
local sk = mSkala.Scale
if type(sk) ~= "number" or sk ~= sk or sk <= 0 then sk = 1 end
local ap = tombolPilih.AbsolutePosition
local mp = m.AbsolutePosition
local bx = (ap.X - mp.X) / sk
local by = (ap.Y - mp.Y) / sk
local bw = tombolPilih.AbsoluteSize.X / sk
local bh = tombolPilih.AbsoluteSize.Y / sk
local panelW = m.AbsoluteSize.X / sk
local panelH = m.AbsoluteSize.Y / sk
local kotakW = kotak.Size.X.Offset
local x = bx + bw - kotakW
local y = by + bh + 4
if y + kotakT > panelH - 8 then
y = by - kotakT - 4
end
if y < 4 then y = 4 end
if x + kotakW > panelW - 8 then x = panelW - 8 - kotakW end
if x < 8 then x = 8 end
kotak.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
end
local baris = {}
local function catJudul()
if banyak then
local n = 0
for _, o in ipairs(opsi) do
if ambil(o[1]) then n = n + 1 end
end
tombolPilih.Text =
string.format(AUX.tr("%d dari %d"), n, #opsi)
else
local v = ambil()
local nm = tostring(v)
for _, o in ipairs(opsi) do
if o[1] == v then nm = o[2] end
end
tombolPilih.Text = string.upper(AUX.tr(nm))
end
for _, b in ipairs(baris) do
local hidup = banyak and ambil(b.nilai) or (ambil() == b.nilai)
b.btn.TextColor3 = hidup and T.ok or T.dim
b.btn.BackgroundColor3 = hidup and T.card2 or T.card
b.btn.BackgroundTransparency = hidup and 0.1 or 0.5
end
end
for _, o in ipairs(opsi) do
local b = Instance.new("TextButton")
b.Size = UDim2.new(1, -4, 0, barisT - 2)
b.ZIndex = 61
b.BackgroundColor3 = T.card
b.BorderSizePixel = 0
b.AutoButtonColor = false
b.Font = Enum.Font.Gotham
b.TextSize = 11
b.TextXAlignment = Enum.TextXAlignment.Left
AUX.hias(b, o[2], "opsi")
b.Parent = kotak
Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
baris[#baris+1] = { btn = b, nilai = o[1] }
b.MouseButton1Click:Connect(function()
if banyak then
pasang(o[1], not ambil(o[1]))
else
pasang(o[1])
end
catJudul()
if not banyak and UIX.tutupDd then UIX.tutupDd() end
end)
end
local function tutup()
kotak.Visible = false
if UIX.ddBuka == tutup then UIX.ddBuka = nil end
end
tombolPilih.MouseButton1Click:Connect(function()
if kotak.Visible then
tutup()
return
end
if UIX.tutupDd then UIX.tutupDd() end
tempel()
kotak.Visible = true
kotak.CanvasPosition = Vector2.new(0, 0)
UIX.ddBuka = tutup
task.spawn(function()
while kotak.Visible and kotak.Parent do
tempel()
RunS.Heartbeat:Wait()
end
end)
end)
f.Size = UDim2.new(1, 0, 0, dasar)
catJudul()
repaints[#repaints+1] = catJudul
return catJudul
end
local function geser(page, nama, ket, minV, maxV, langkah, ambil, pasang, format)
local f = kartu(page, ket and 72 or 58)
teks(f, nama, 13, T.text, 14, ket and 10 or 10, -190, true)
if ket then ketTeks(f, ket, 14, 28, -190) end
local nilai = Instance.new("TextLabel")
nilai.Size = UDim2.fromOffset(78, 22)
nilai.AnchorPoint = Vector2.new(1, 0)
nilai.Position = UDim2.new(1, -40, 0, 8)
nilai.BackgroundColor3 = T.card2
nilai.BorderSizePixel = 0
nilai.Font = Enum.Font.GothamBold
nilai.TextSize = 12
nilai.TextColor3 = T.acc
nilai.Parent = f
Instance.new("UICorner", nilai).CornerRadius = UDim.new(0, 7)
local track = Instance.new("Frame")
track.Size = UDim2.new(1, -28, 0, 6)
track.Position = UDim2.fromOffset(14, ket and 52 or 38)
track.BackgroundColor3 = T.card2
track.BorderSizePixel = 0
track.Parent = f
Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = T.acc
fill.BorderSizePixel = 0
fill.Parent = track
Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
local knob = Instance.new("Frame")
knob.Size = UDim2.fromOffset(14, 14)
knob.AnchorPoint = Vector2.new(0.5, 0.5)
knob.Position = UDim2.fromScale(0, 0.5)
knob.BackgroundColor3 = Color3.fromRGB(245, 245, 245)
knob.BorderSizePixel = 0
knob.ZIndex = 2
knob.Parent = track
Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)
local function segar()
local v = ambil()
local t = (maxV > minV) and math.clamp((v - minV) / (maxV - minV), 0, 1) or 0
fill.Size = UDim2.fromScale(t, 1)
knob.Position = UDim2.fromScale(t, 0.5)
nilai.Text = format and string.format(format, v) or tostring(v)
end
segar()
local function dariX(x)
local a, w = track.AbsolutePosition.X, track.AbsoluteSize.X
local t = math.clamp((x - a) / math.max(w, 1), 0, 1)
local v = minV + (maxV - minV) * t
if langkah and langkah > 0 then v = math.floor(v / langkah + 0.5) * langkah end
pasang(math.clamp(v, minV, maxV))
segar()
end
local function naik(arah)
local lk = (langkah and langkah > 0) and langkah or 1
local v = ambil() + arah * lk
pasang(math.clamp(v, minV, maxV))
segar()
end
local function kecilBtn(txt, x, arah)
local b = Instance.new("TextButton")
b.Size = UDim2.fromOffset(22, 22)
b.AnchorPoint = Vector2.new(1, 0)
b.Position = UDim2.new(1, x, 0, 8)
b.BackgroundColor3 = T.card2
b.BorderSizePixel = 0
b.AutoButtonColor = false
b.Font = Enum.Font.GothamBold
b.TextSize = 14
b.TextColor3 = T.text
b.Text = txt
b.Parent = f
Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
b.MouseEnter:Connect(function() b.BackgroundColor3 = T.acc end)
b.MouseLeave:Connect(function() b.BackgroundColor3 = T.card2 end)
b.MouseButton1Click:Connect(function() naik(arah) end)
return b
end
kecilBtn("-", -122, -1)
kecilBtn("+", -14, 1)
local seret = false
local mulaiP = nil
local hit = Instance.new("TextButton")
hit.Size = UDim2.new(1, 0, 0, 22)
hit.Position = UDim2.fromOffset(0, -8)
hit.BackgroundTransparency = 1
hit.Text = ""
hit.Parent = track
hit.InputBegan:Connect(function(i)
if i.UserInputType == Enum.UserInputType.MouseButton1 then
seret = true
dariX(i.Position.X)
elseif i.UserInputType == Enum.UserInputType.Touch then
seret = "tunggu"
mulaiP = i.Position
end
end)
bind(UIS.InputEnded, function(i)
if i.UserInputType == Enum.UserInputType.MouseButton1 then
seret = false
elseif i.UserInputType == Enum.UserInputType.Touch then
if seret == "tunggu" and mulaiP then
local d = i.Position - mulaiP
if math.abs(d.X) + math.abs(d.Y) <= 4 then
dariX(i.Position.X)
end
end
seret = false
mulaiP = nil
end
end)
bind(UIS.InputChanged, function(i)
if i.UserInputType ~= Enum.UserInputType.MouseMovement
and i.UserInputType ~= Enum.UserInputType.Touch then return end
if seret == "tunggu" then
local d = mulaiP and (i.Position - mulaiP) or nil
if not d then return end
local mx, my = math.abs(d.X), math.abs(d.Y)
if my > mx and my > 6 then
seret = false
mulaiP = nil
elseif mx > my and mx > 4 then
seret = true
dariX(i.Position.X)
end
return
end
if seret == true then dariX(i.Position.X) end
end)
repaints[#repaints+1] = segar
return segar
end
local function tombol(page, nama, ket, fn)
local f = kartu(page, ket and 56 or 42)
local b = Instance.new("TextButton")
b.Size = UDim2.fromScale(1, 1)
b.BackgroundTransparency = 1
b.AutoButtonColor = false
b.Font = Enum.Font.GothamBold
b.TextSize = 13
b.TextColor3 = T.acc
b.TextXAlignment = Enum.TextXAlignment.Left
AUX.hias(b, nama, "tombol")
b.Parent = f
if ket then
b.TextYAlignment = Enum.TextYAlignment.Top
local pd = Instance.new("UIPadding", b); pd.PaddingTop = UDim.new(0, 10)
ketTeks(f, ket, 14, 32, -20)
end
b.MouseEnter:Connect(function() f.BackgroundColor3 = T.card2 end)
b.MouseLeave:Connect(function() f.BackgroundColor3 = T.card end)
b.MouseButton1Click:Connect(function() pcall(fn, b) end)
return b
end
local pMain   = tab("main",   "Utama")
local pMaterial = tab("material", "Bahan")
local pCorrupt = tab("corrupt", "Corrupt")
local pCombat = tab("combat", "Tempur")
local pHidup  = tab("hidup",  "Bertahan")
local pPlayer = tab("player", "Gerak")
local pVisual = tab("dunia",  "Tampilan")
local pCraft  = tab("craft",  "Kerajinan")
local pConfig = tab("config", "Pengaturan")
local pChest  = pMaterial
local pMove   = pPlayer
UIX.hitungSeksi = function()
for _, sk in ipairs(UIX.seksi) do
local n = 0
for _, k in ipairs(sk.kunci) do
if type(k) == "function" then
local ok2, v = pcall(k)
if ok2 and v == true then n = n + 1 end
elseif S[k] == true then
n = n + 1
end
end
if sk.lbl then
sk.lbl.Text = (n > 0) and (tostring(n) .. AUX.tr(" aktif")) or ""
end
end
end
repaints[#repaints+1] = function() UIX.hitungSeksi() end
UIX.lipatAwal = function()
local sudah = {}
for _, sk in ipairs(UIX.seksi) do
local pertama = false
if sk.page and not sudah[sk.page] then
sudah[sk.page] = true
pertama = true
end
if sk.lipat and pertama then
sk.lipat(false)
elseif sk.lipat and #(sk.kunci or {}) > 0 then
local ada = false
for _, k in ipairs(sk.kunci or {}) do
if type(k) == "function" then
local ok2, v = pcall(k)
if ok2 and v == true then ada = true end
elseif S[k] == true then
ada = true
end
end
sk.lipat(not ada)
end
end
if UIX.terapkan then UIX.terapkan() end
end
UIX.terapkan = function()
local kata = string.lower(UIX.cari and UIX.cari.Text or "")
local kena = 0
local function cocok(c)
if kata == "" then return true end
for _, d in ipairs(c:GetDescendants()) do
if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
if string.find(string.lower(d.Text), kata, 1, true) then return true end
end
end
return false
end
for id, page in pairs(pages) do
local jml = 0
for _, g in ipairs(page:GetChildren()) do
if g:IsA("UIListLayout") or g:IsA("UIPadding") then
elseif g:GetAttribute("Grup") then
local hdr = g:FindFirstChild("Hdr")
local isi = g:FindFirstChild("Isi")
local ada = false
if isi then
for _, c in ipairs(isi:GetChildren()) do
if not (c:IsA("UIListLayout") or c:IsA("UIPadding")) then
local ok = cocok(c)
c.Visible = ok
if ok then
ada = true
jml = jml + 1
end
end
end
local tutup = (kata == "") and hdr and hdr:GetAttribute("Tutup")
isi.Visible = ada and not tutup
end
g.Visible = ada or (kata == "")
else
local ok = cocok(g)
g.Visible = ok
if ok then jml = jml + 1 end
end
end
local b = tabs[id]
if b then
local label = b:GetAttribute("Label") or ""
if kata == "" then
b.Text = LEKUK_TAB .. AUX.tr(label)
else
b.Text = LEKUK_TAB .. AUX.tr(label)
.. "  (" .. tostring(jml) .. ")"
end
end
if id == aktif then kena = jml end
end
if UIX.kosong then
if kata ~= "" and kena == 0 then
UIX.kosong.Text = AUX.tr("tidak ada fitur yang cocok dengan \"")
.. UIX.cari.Text .. "\" di halaman ini."
.. " Angka di sebelah nama halaman lain"
.. " menunjukkan di mana hasilnya ada."
UIX.kosong.Visible = true
else
UIX.kosong.Visible = false
end
end
end
judul(pMain, "Mode")
do
local f = kartu(pMain, 112)
local modeKolom = (#UIX.mode <= 1) and 1 or 2
local modeBaris = math.ceil(#UIX.mode / modeKolom)
f.Size = UDim2.new(1, 0, 0, modeBaris * 62 + 16)
do
local te = f:FindFirstChild("TepiAksen")
if te then te.Visible = false end
end
local pad = Instance.new("UIPadding", f)
pad.PaddingTop = UDim.new(0, 12)
pad.PaddingLeft = UDim.new(0, 12)
pad.PaddingRight = UDim.new(0, 12)
local gr = Instance.new("UIGridLayout", f)
gr.CellSize = UDim2.new(1 / modeKolom,
(modeKolom > 1) and -5 or 0, 0, 52)
gr.CellPadding = UDim2.fromOffset(10, 10)
gr.SortOrder = Enum.SortOrder.LayoutOrder
local kepingan = {}
for i, def in ipairs(UIX.mode) do
local b = Instance.new("TextButton")
b.BackgroundColor3 = T.card2
b.BorderSizePixel = 0
b.AutoButtonColor = false
b.Text = ""
b.LayoutOrder = i
b.Parent = f
Instance.new("UICorner", b).CornerRadius = UDim.new(0, 9)
local lampu = Instance.new("Frame")
lampu.Name = "Lampu"
lampu.Size = UDim2.fromOffset(8, 8)
lampu.Position = UDim2.fromOffset(12, 13)
lampu.BackgroundColor3 = T.off
lampu.BorderSizePixel = 0
lampu.Parent = b
Instance.new("UICorner", lampu).CornerRadius = UDim.new(1, 0)
local nm = teks(b, def.nama, 12, T.dim, 28, 6, -34, true)
teks(b, def.ket, 10, T.off, 28, 6 + skalaHuruf(12) + 5, -34)
b.MouseEnter:Connect(function() b.BackgroundColor3 = T.card end)
b.MouseLeave:Connect(function() b.BackgroundColor3 = T.card2 end)
kepingan[i] = { b = b, nm = nm, lampu = lampu, def = def }
end
local aktifKartu = kartu(pMain, 30)
local aktifLbl = teks(aktifKartu, "Mode aktif: tidak ada", 11, T.dim,
14, 8, -20)
UIX.segarMode = function()
for _, kp in ipairs(kepingan) do
local on = (UIX.modeAktif == kp.def.id)
kp.nm.TextColor3 = on and T.ok or T.dim
kp.lampu.BackgroundColor3 = on and T.ok or T.off
end
local nyala = 0
for _, v in pairs(S) do if v == true then nyala = nyala + 1 end end
local nama = "tidak ada"
if UIX.modeAktif then
for _, kp in ipairs(kepingan) do
if kp.def.id == UIX.modeAktif then nama = AUX.tr(kp.def.nama) end
end
elseif UIX.modePernah then
nama = "ubahan sendiri"
end
aktifLbl.Text = string.format(AUX.tr("Mode aktif: %s  .  %d fitur menyala"),
nama, nyala)
end
for _, kp in ipairs(kepingan) do
kp.b.MouseButton1Click:Connect(function()
if AUX.pakaiMode then AUX.pakaiMode(kp.def) end
end)
end
repaints[#repaints+1] = function() pcall(UIX.segarMode) end
UIX.segarMode()
end
judul(pMain, "Akses Cepat")
geser(pMain, "Movement Speed", "WalkSpeed, bawaan game 16", 16, 200, 2,
function() return WALK_SPEED end, function(v) WALK_SPEED = v end, "%d")
geser(pMain, "Fly Speed", "dipakai fitur Fly, Shift dua kali lipat", 20, 400, 10,
function() return FLY_SPEED end, function(v) FLY_SPEED = v end, "%d")
do
local f = kartu(pMain, 280)
do
local te = f:FindFirstChild("TepiAksen")
if te then te.Visible = false end
end
local pad = Instance.new("UIPadding", f)
pad.PaddingTop = UDim.new(0, 12)
pad.PaddingLeft = UDim.new(0, 12)
pad.PaddingRight = UDim.new(0, 12)
local gr = Instance.new("UIGridLayout", f)
gr.CellSize = UDim2.new(0.5, -5, 0, 42)
gr.CellPadding = UDim2.fromOffset(10, 10)
gr.SortOrder = Enum.SortOrder.LayoutOrder
local kolam = {}
UIX.segarPin = function()
local urut = {}
for k in pairs(UIX.nama) do
if UIX.pin[k] then urut[#urut+1] = k end
end
table.sort(urut, function(x, y)
local kx = AUX.PINKAT[x] and AUX.PINKAT[x][3] or 9
local ky = AUX.PINKAT[y] and AUX.PINKAT[y][3] or 9
if kx ~= ky then return kx < ky end
return AUX.tr(UIX.nama[x]) < AUX.tr(UIX.nama[y])
end)
for i = 1, math.max(#urut, #kolam) do
local b = kolam[i]
if not b and urut[i] then
b = Instance.new("TextButton")
b.BackgroundColor3 = T.card2
b.BorderSizePixel = 0
b.AutoButtonColor = false
b.Text = ""
b.LayoutOrder = i
b.Parent = f
Instance.new("UICorner", b).CornerRadius = UDim.new(0, 9)
local tepi = Instance.new("Frame")
tepi.Name = "Tepi"
tepi.Size = UDim2.fromOffset(3, 22)
tepi.Position = UDim2.new(0, 0, 0.5, -11)
tepi.BackgroundTransparency = 1
tepi.BorderSizePixel = 0
tepi.ZIndex = 2
tepi.Parent = b
Instance.new("UICorner", tepi).CornerRadius = UDim.new(1, 0)
local lbl = Instance.new("TextLabel")
lbl.Name = "Nama"
lbl.BackgroundTransparency = 1
lbl.Position = UDim2.fromOffset(38, 0)
lbl.Size = UDim2.new(1, -46, 1, 0)
lbl.Font = Enum.Font.GothamBold
lbl.TextSize = 12
lbl.TextColor3 = T.dim
lbl.TextXAlignment = Enum.TextXAlignment.Left
lbl.TextTruncate = Enum.TextTruncate.AtEnd
lbl.ZIndex = 2
lbl.Parent = b
local gar = Instance.new("UIStroke", b)
gar.Thickness = 1
gar.Transparency = 1
gar.Color = T.acc
b.MouseEnter:Connect(function() b:SetAttribute("Sorot", true) end)
b.MouseLeave:Connect(function() b:SetAttribute("Sorot", false) end)
b.MouseButton1Click:Connect(function()
local key = b:GetAttribute("Kunci")
if key and S[key] ~= nil then
S[key] = not S[key]
if AUX.jagaPasangan then AUX.jagaPasangan() end
if AUX.jagaScrap then AUX.jagaScrap() end
if UIX.repaintAll then UIX.repaintAll() end
if UIX.lepasMode then UIX.lepasMode() end
end
end)
kolam[i] = b
end
if b then
local key = urut[i]
if key then
b:SetAttribute("Kunci", key)
local kat = AUX.PINKAT[key]
local bentuk = kat and kat[2] or "titik"
if b:GetAttribute("Bentuk") ~= bentuk then
local lama = b:FindFirstChild("Ikon")
if lama then lama:Destroy() end
gambarIkon(b, bentuk, 14,
IKONWARNA[kat and kat[1] or "config"] or T.acc, 12)
b:SetAttribute("Bentuk", bentuk)
end
local lbl = b:FindFirstChild("Nama")
if lbl then AUX.hias(lbl, UIX.nama[key]) end
b.Visible = true
else
b.Visible = false
end
end
end
local baris = math.ceil(math.max(#urut, 1) / 2)
f.Size = UDim2.new(1, 0, 0, baris * 52 + 16)
end
repaints[#repaints+1] = function()
for _, b in ipairs(kolam) do
if b and b.Parent and b.Visible then
local key = b:GetAttribute("Kunci")
local on = key and S[key] == true
local kat = key and AUX.PINKAT[key]
local w = IKONWARNA[kat and kat[1] or "config"] or T.acc
local lbl = b:FindFirstChild("Nama")
if lbl then lbl.TextColor3 = on and T.text or T.dim end
b.BackgroundColor3 = on and T.card2:Lerp(w, 0.22) or T.card2
local tepi = b:FindFirstChild("Tepi")
if tepi then
tepi.BackgroundColor3 = w
tepi.BackgroundTransparency = on and 0 or 1
end
AUX.warnaiIkon(b:FindFirstChild("Ikon"),
on and w or w:Lerp(T.off, 0.6))
local gar = b:FindFirstChildOfClass("UIStroke")
if gar then
gar.Color = w
gar.Transparency = (b:GetAttribute("Sorot") == true)
and 0.35 or 1
end
end
end
end
UIX.segarPin()
end
judul(pMain, "Tempur")
do
local sz = skalaHuruf(11)
local f = kartu(pMain, 4 * (sz + 6) + 16)
local l = Instance.new("TextLabel")
l.Size = UDim2.new(1, -28, 1, -16)
l.Position = UDim2.fromOffset(14, 8)
l.BackgroundTransparency = 1
l.Font = Enum.Font.GothamBold
l.TextSize = sz
l.TextColor3 = T.text
l.TextXAlignment = Enum.TextXAlignment.Left
l.TextYAlignment = Enum.TextYAlignment.Top
l.RichText = true
l.Text = ""
l.Parent = f
AUX.lblTempur = l
end
judul(pMain, "Pintasan")
do
local daftar = {
{ "B",      "sembunyikan atau buka panel" },
{ "C",      "terbang hidup atau mati" },
{ "V",      "no clip hidup atau mati" },
{ "Delete", "matikan semua fitur, tekan lagi untuk kembali" },
{ "End",    "unload script" },
}
local tinggiBaris = skalaHuruf(11) + 7
local f = kartuPas(pMain,
8 + (#daftar - 1) * tinggiBaris + (skalaHuruf(11) + 6) + 8)
for i, d in ipairs(daftar) do
local y = 8 + (i - 1) * tinggiBaris
local k = teks(f, d[1], 11, T.cool, 14, y, -120, true)
k.Size = UDim2.fromOffset(58, skalaHuruf(11) + 6)
teks(f, d[2], 11, T.dim, 76, y, -90)
end
end
judul(pCombat, "Auto Shot")
saklar(pCombat, "AutoShot", "Auto Shot", "tembak musuh terdekat, senjata dipegang")
judul(pCombat, "Lanjutan")
saklar(pCombat, "ExploitWeapon", "Exploit Weapon",
"client tidak pernah menghalangi tembakan")
saklar(pCombat, "AntiLag", "Anti Lag",
"hemat beban, damage tidak berubah")
judul(pCombat, "Senjata")
local gunFrame = Instance.new("Frame")
gunFrame.Size = UDim2.new(1, 0, 0, 28)
gunFrame.BackgroundColor3 = T.card
gunFrame.BorderSizePixel = 0
gunFrame.LayoutOrder = nextOrd()
gunFrame.Parent = UIX.grup[pCombat] or pCombat
Instance.new("UICorner", gunFrame).CornerRadius = UDim.new(0, 10)
do
local ly = Instance.new("UIListLayout", gunFrame)
ly.Padding = UDim.new(0, 2)
local pd = Instance.new("UIPadding", gunFrame)
pd.PaddingTop = UDim.new(0, 6)
pd.PaddingBottom = UDim.new(0, 6)
pd.PaddingLeft = UDim.new(0, 10)
pd.PaddingRight = UDim.new(0, 10)
end
local pindaiGun
function pindaiGun()
for _, c in ipairs(gunFrame:GetChildren()) do
if c:IsA("TextButton") or c:IsA("TextLabel") then c:Destroy() end
end
local guns = daftarGun()
local pam = finishGun()
if #guns == 0 then
local l = teks(gunFrame, "tidak ada senjata terbaca, pastikan ada di tangan atau Backpack",
11, T.dim, 0, 0, -20)
l.Size = UDim2.new(1, -20, 0, 18)
gunFrame.Size = UDim2.new(1, 0, 0, 34)
return
end
for i, g in ipairs(guns) do
local dmg = math.floor(tonumber(g:GetAttribute("Damage")) or 0)
local pakai = (i <= 2)
local b = teks(gunFrame, string.format("%s %s   dmg %d%s",
pakai and ("[" .. i .. "]") or "[  ]",
g.Name, dmg,
(g == pam) and ", penutup" or ""),
11, pakai and T.acc or T.dim, 0, 0, -20)
b.Size = UDim2.new(1, -20, 0, 20)
end
gunFrame.Size = UDim2.new(1, 0, 0, #guns * 22 + 12)
end
pindaiGun()
geser(pCombat, "Serahkan di HP", "persen darah, 0 berarti sekali tembak mati",
0, 90, 5, function() return SNIPE_HP end, function(v) SNIPE_HP = v end, "%d%%")
geser(pCombat, "Ambang Rotasi", "penolakan beruntun sebelum ganti senjata",
1, 12, 1, function() return ROT_AMBANG end, function(v) ROT_AMBANG = v end, "%d")
saklarVar(pCombat, "Last Hit Sniper",
"musuh sekarat ditutup sniper",
function() return LAST_HIT end, function(v) LAST_HIT = v end)
judul(pHidup, "Auto Heal")
saklar(pHidup, "AutoHeal", "Auto Heal",
"pakai Bandage sampai HP di atas ambang")
geser(pHidup, "Ambang Heal", "HP di bawah persen ini mulai diobati",
30, 100, 5, function() return HID.healAt end,
function(v) HID.healAt = v end, "%.0f%%")
judul(pHidup, "Auto Eat")
saklar(pHidup, "AutoEat", "Auto Eat",
"makan sendiri saat Food di bawah 80")
dropdown(pHidup, "Mode Makan", "ambang 80, brutal makan terus",
{ { "ambang", "Ambang 80" }, { "brutal", "Brutal" } },
function() return HID.eatMode end,
function(v) HID.eatMode = v end)
judul(pHidup, "Auto Fishing")
saklar(pHidup, "AutoFish", "Auto Fishing",
"pegang Fishing Rod, lempar tiap 0,7 detik")
geser(pHidup, "Sebaran Umpan",
"sebaran lemparan, 0 berarti satu titik",
0, 1, 0.1, function() return HID.fishAcak end, function(v) HID.fishAcak = v end, "%.1f")
judul(pCorrupt, "Dungeon Corrupt")
catatan(pCorrupt, "Syarat Auto Corrupt", {
"Anda harus sudah berada di dalam dungeon. Dari luar, isi dungeon belum terkirim ke client dan larian tidak punya apa pun untuk dibaca.",
"Tahap Awal harus cocok dengan tahap yang sedang Anda hadapi. Jalur penuh mulai dari situ, bukan dari tahap yang tertinggal.",
"Mulai tahap kedua, larian menunggu delapan pintu acuan terbaca dulu. Itu yang dipakai mengukur denah seed ini, dan tanpanya semua teleport ke dalam ruangan akan meleset.",
"Teka-teki konsol menuntut executor yang punya fireproximityprompt. Tanpa itu, tombol warnanya tidak bisa ditekan sama sekali.",
})
saklar(pCorrupt, "AutoCorrupt", "Auto Corrupt",
"portal, drum, dan jelly Anda sendiri")
saklar(pCorrupt, "CorruptESP", "Petunjuk Corrupt",
"tandai peti baterai dan hitung timbangan")
saklar(pCorrupt, "CorruptRun", "Corrupt Jalur Penuh",
"satu larian utuh, portal sampai pulang")
tombol(pCorrupt, "Lanjut Tahap", "paksa pindah ke tahap berikutnya kalau macet", function()
if DUNG.jaLanjut then DUNG.jaLanjut() end
end)
tombol(pCorrupt, "Ulangi dari Tahap Satu", "mulai larian dari portal lagi", function()
if DUNG.jaUlang then DUNG.jaUlang() end
end)
dropdown(pCorrupt, "Mulai dari Tahap", "pilih tahap lalu nyalakan Corrupt Jalur Penuh",
{ { "1", "1 Portal" }, { "2", "2 Musuh tengah" },
{ "3", "3 Pintu batu" }, { "4", "4 Musuh jelly" },
{ "5", "5 Peragaan 1" }, { "6", "6 Peti baterai" },
{ "7", "7 Pasang baterai" }, { "8", "8 Peragaan 2" },
{ "9", "9 Musuh minigun" }, { "10", "10 Timbangan" },
{ "11", "11 Peragaan 3" }, { "12", "12 Boss" } },
function() return HID.corruptTahap or "1" end,
function(v)
HID.corruptTahap = v
if DUNG.jaTahapKe then DUNG.jaTahapKe(tonumber(v) or 1) end
end)
do
local f = kartu(pCorrupt, 46)
teks(f, "Tahap Larian", 12, T.dim, 14, 8, -20)
local lbl = teks(f, "mati", 12, T.acc, 14, 24, -20, true)
bungkus(f, lbl)
repaints[#repaints+1] = function()
local t = DUNG.jaKeadaan and DUNG.jaKeadaan() or "mati"
lbl.Text = t
lbl.TextColor3 = (t == "mati") and T.dim or T.acc
end
end
do
local f = kartu(pCorrupt, 74)
teks(f, "Urutan Warna", 12, T.dim, 14, 8, -20)
local lk = teks(f, "Konsol : -", 12, T.text, 14, 24, -20, true)
local lw = teks(f, "Warna : -", 12, T.acc, 14, 40, -20, true)
local lt = teks(f, "Tekan : 0 dari 0", 12, T.text, 14, 56, -20, true)
bungkus(f, lk)
bungkus(f, lw)
bungkus(f, lt)
repaints[#repaints+1] = function()
local d = DUNG.korPapan and DUNG.korPapan() or nil
if not d or not (S.AutoCorrupt or S.CorruptESP) then
lk.Text = AUX.tr("Konsol : -")
lw.Text = AUX.tr("Warna : -")
lt.Text = string.format(AUX.tr("Tekan : %d dari %d"), 0, 0)
lw.TextColor3 = T.dim
return
end
lk.Text = AUX.tr("Konsol : ") .. tostring(d.konsol)
lw.Text = AUX.tr("Warna : ") .. tostring(d.warna)
lt.Text = string.format(AUX.tr("Tekan : %d dari %d"), d.tekan or 0, d.total or 0)
if (d.ulang or 0) > 0 or (d.dobel or 0) > 0 then
lt.Text = lt.Text .. string.format(AUX.tr(" . ulang %d, dobel %d"),
d.ulang or 0, d.dobel or 0)
end
lw.TextColor3 = (d.warna ~= "-") and T.acc or T.dim
if d.warna == "-" and d.gagal and d.gagal ~= "" then
lw.Text = string.format(AUX.tr("Warna : kurang (%s)"), tostring(d.gagal))
lw.TextColor3 = Color3.fromRGB(226, 170, 84)
end
end
end
judul(pCorrupt, "Galeon Hantu")
catatan(pCorrupt, "Syarat Galeon Jalur Penuh", {
"Loncengnya harus sudah dibangun di pulau. Kalau belum ada, larian berhenti di tahap pertama dan mengatakannya.",
"Rekam Petak Pemicu Boss sekali tiap seed peta, sambil berdiri di petaknya. Tanpa rekaman itu, teleport ke arena boss memakai perkiraan dan bisa meleset.",
"Tempat Anda berdiri saat saklarnya dinyalakan jadi titik pulang sesudah bossnya kalah. Jadi nyalakan di tempat yang Anda tuju untuk putaran berikutnya.",
"Selama menunggu kapal tenggelam, Anda bebas ke mana saja, asal tidak berada di dalam galeon. Selama masih ada orang di dalamnya, kapal itu tidak akan tenggelam.",
})
saklar(pCorrupt, "GalleonRun", "Galeon Jalur Penuh",
"lonceng sampai hadiah, berputar sendiri")
tombol(pCorrupt, "    Rekam Petak Pemicu Boss",
"berdiri di petak pemicu boss, lalu tekan",
function() GAL.rekamBoss() end)
do
local f = kartu(pCorrupt, 112)
teks(f, "Tahap Galeon", 12, T.dim, 14, 8, -20)
local lbl = teks(f, "mati", 12, T.acc, 14, 24, -20, true)
local jam = teks(f, "Sisa waktu : -", 11, T.dim, 14, 42, -20)
local d1 = teks(f, "-", 11, T.dim, 14, 58, -20)
local d2 = teks(f, "-", 11, T.dim, 14, 74, -20)
local d3 = teks(f, "-", 11, T.dim, 14, 90, -20)
bungkus(f, lbl)
bungkus(f, jam)
repaints[#repaints+1] = function()
local t = GAL.keadaan and GAL.keadaan() or "mati"
lbl.Text = t
lbl.TextColor3 = (t == "mati") and T.dim or T.acc
jam.Text = AUX.tr("Sisa waktu : ") .. (GAL.jamTampil and GAL.jamTampil() or "-")
d1.Text = GAL.diagnosa and GAL.diagnosa() or "-"
d2.Text = GAL.diagnosa2 and GAL.diagnosa2() or "-"
d3.Text = GAL.diagnosa3 and GAL.diagnosa3() or "-"
end
end
judul(pMaterial, "Tas")
geser(pMaterial, "Jangkauan Tas",
"pengaman saja, 2000 stud sudah sepeta",
50, 5000, 50,
function() return HID.tasRange or 150 end,
function(v) HID.tasRange = v; HID.tasJauhOk = nil end,
"%d stud")
judul(pMaterial, "Bahan")
saklar(pMaterial, "AutoSack", "Auto Sack Material",
"sapu bahan ke tas tanpa mendekat, tas dipegang sendiri")
dropdown(pMaterial, "Golongan Bahan",
"boleh centang lebih dari satu jenis",
{ { "sackWood", "Kayu" }, { "sackMetal", "Logam" },
{ "sackGoo", "Ghost Goo" }, { "sackFuel", "Bahan Bakar" } },
function(k) return HID[k] == true end,
function(k, v) HID[k] = v end, true)
dropdown(pMaterial, "Tujuan Jatuhan",
"barang yang dibuang diantar ke mesin ini",
{ { "mati", "Tidak diantar" }, { "grinder", "Grinder" },
{ "bonfire", "Campfire" } },
function() return HID.antarKe or "mati" end,
function(v) HID.antarKe = v end)
saklarVar(pMaterial, "Antar Jarak Jauh",
"Scrap dan Bakar bekerja dari seluruh peta",
function() return HID.antarJauh end, function(v) HID.antarJauh = v end)
saklar(pMaterial, "AutoScrap", "Auto Scrap",
"ke grinder, tas dipegang sendiri, tidak bisa bareng Auto Bakar")
saklar(pMaterial, "AutoBakar", "Auto Bakar",
"ke campfire dan bukan logam, tidak bisa bareng Auto Scrap")
judul(pMaterial, "Ladang Goo")
saklar(pMaterial, "LadangGoo", "Ladang Goo",
"tarik tuas merah supaya ghost pirate muncul")
do
local f = kartu(pMaterial, 62)
teks(f, "Keadaan Bahan", 12, T.dim, 14, 8, -20)
local lbl = teks(f, "mati", 12, T.acc, 14, 24, -20, true)
local hit = teks(f, "tas 0, grinder 0, campfire 0", 11, T.dim, 14, 42, -20)
bungkus(f, lbl)
bungkus(f, hit)
repaints[#repaints+1] = function()
lbl.Text = MAT.tampil and MAT.tampil() or AUX.tr("mati")
hit.Text = string.format(AUX.tr("tas %d, grinder %d, campfire %d, peti %d, antar %d"),
MAT.masuk or 0, MAT.olah or 0, MAT.bakar or 0, MAT.peti or 0,
MAT.antar or 0)
end
end
judul(pChest, "Peti")
saklar(pChest, "Chest", "Auto Chests", "buka peti yang belum dijarah di sekitar")
saklar(pChest, "ChestLewat", "Buka Peti Saat Lewat",
"peti terbuka sendiri begitu Anda cukup dekat, tanpa teleport ke mana pun")
tombol(pChest, "Reset Daftar Peti", "peti yang sudah ditandai dicoba lagi", function(b)
chestDone = {}
AUX.chestCoba = {}
say("chest list cleared")
b.Text = AUX.tr("    Daftar Peti Direset")
task.delay(2, function()
if b and b.Parent then b.Text = AUX.rakit("Reset Daftar Peti", "tombol") end
end)
end)
judul(pChest, "Auto Collect")
saklar(pChest, "AutoCollect", "Auto Collect",
"pungut barang di sekitar tanpa menekan E")
dropdown(pChest, "Isi Collect", "jenis barang yang dipungut",
{ { "ColAmmo", "Amunisi" }, { "ColSenjata", "Senjata" },
{ "ColArmor", "Armor" }, { "ColBahan", "Bahan Bakar" },
{ "ColLain", "Lain-lain" },
{ "ColPrompt", "Tombol E di sekitar" } },
function(k) return S[k] == true end,
function(k, v) S[k] = v end, true)
saklar(pChest, "ColArmorUp", "Armor Lebih Baik Saja",
"armor langsung dipakai saat dipungut")
dropdown(pChest, "Armor Minimum",
"tingkat terendah yang mau diambil",
{ { "diamond", "Diamond saja" }, { "warrior", "Warrior ke atas" },
{ "iron", "Iron ke atas" }, { "bronze", "Bronze ke atas" },
{ "wooden", "Wooden ke atas" }, { "auto", "Auto, baca dari badan" } },
function() return HID.colArmorMin end,
function(v) HID.colArmorMin = v end)
geser(pChest, "Jangkauan Collect", "server cuma menyambut sekitar 10 studs",
5, 200, 5, function() return HID.colRange end,
function(v) HID.colRange = v end, "%d st")
judul(pMove, "Gerak")
saklar(pMove, "Fly", "Fly  [C]",
"WASD atau analog, Space naik, arahkan kamera untuk naik turun")
geser(pMove, "Kecepatan Terbang", "dipakai fitur Fly, Shift dua kali lipat",
20, 400, 10,
function() return FLY_SPEED end, function(v) FLY_SPEED = v end, "%d")
saklar(pMove, "Speed", "Kecepatan Gerak",
"WalkSpeed dipatok, kebal reset game")
geser(pMove, "Kecepatan Jalan", "WalkSpeed, bawaan game 16", 16, 200, 2,
function() return WALK_SPEED end, function(v) WALK_SPEED = v end, "%d")
saklar(pMove, "NoClip", "No Clip  [V]",
"tembus dinding, lambung kapal, dan pintu")
judul(pMove, "Teleport")
tombol(pMove, "BASE TP", "kembali ke titik awal script", function(b)
b.Text = returnToBase() and AUX.rakit("Kembali Ke Base", "tombol")
or AUX.rakit("Base belum tercatat", "tombol")
task.delay(2, function() if b and b.Parent then b.Text = "    BASE TP" end end)
end)
judul(pCraft, "Meja Kerajinan")
catatan(pCraft, "Cara Kerjanya", {
"Berdasar rekaman 2 Januari: membuat barang memakai satu paket Craft dengan nama barangnya saja, tanpa jumlah.",
"Jadi jumlah di bawah dikirim sebagai pengiriman berulang, satu per satu, berjeda sepertiga detik.",
"Barang yang jadi masuk ke stok, bukan langsung terpasang di pulau. Memasangnya tetap Anda sendiri.",
"Daftar barangnya dibaca dari menu meja begitu Anda pernah membukanya sekali di sesi ini.",
})
do
local opsiBarang = {}
for _, r in ipairs(AUX.krjDaftar()) do
opsiBarang[#opsiBarang + 1] = { r[1], r[1] }
end
dropdown(pCraft, "Barang", "pilih apa yang mau dibuat", opsiBarang,
function() return AUX.KRJ.pilih end,
function(v) AUX.KRJ.pilih = v end)
geser(pCraft, "Jumlah", "berapa kali paket Craft dikirim", 1, 50, 1,
function() return AUX.KRJ.jumlah end,
function(v) AUX.KRJ.jumlah = v end)
local f = kartu(pCraft, 64)
local lbl = teks(f, "pilih barangnya dulu", 11, T.dim, 14, 10, -24)
lbl.Size = UDim2.new(1, -24, 0, 46)
lbl.TextWrapped = true
lbl.TextTruncate = Enum.TextTruncate.None
lbl.TextYAlignment = Enum.TextYAlignment.Top
tombol(pCraft, "Buat Sekarang", "kirim paket Craft sebanyak jumlah di atas",
function(b)
if AUX.KRJ.jalan then
AUX.KRJ.jalan = false
AUX.KRJ.pesan = AUX.tr("dihentikan")
return
end
AUX.krjJalan()
end)
AUX.jadwal("baris kerajinan", 0.4, function()
if AUX.KRJ.jalan or AUX.KRJ.pesan ~= "" then
lbl.Text = AUX.KRJ.pesan
lbl.TextColor3 = AUX.KRJ.jalan and T.acc or T.ok
return
end
local r = AUX.krjCari(AUX.KRJ.pilih)
if not r then
AUX.hias(lbl, "resepnya belum terbaca, buka menu mejanya sekali")
lbl.TextColor3 = T.dim
return
end
local bagian = {}
for i, nama in ipairs({ "Wood", "Metal", "Cloth", "Goo" }) do
local biaya = r[i + 1] or 0
if biaya > 0 then
bagian[#bagian + 1] = string.format("%s %d", nama, biaya)
end
end
local sanggup = AUX.krjSanggup(r)
local baris = string.format("%s: %s", AUX.tr("biaya satuan"),
#bagian > 0 and table.concat(bagian, ", ") or AUX.tr("tanpa bahan"))
if sanggup ~= nil then
baris = baris .. string.format("   %s %d",
AUX.tr("bahan cukup untuk"), sanggup)
lbl.TextColor3 = (sanggup >= (AUX.KRJ.jumlah or 1)) and T.ok or R
else
lbl.TextColor3 = T.dim
end
lbl.Text = baris
end)
end
judul(pConfig, "Sesi")
saklar(pConfig, "AntiAFK", "Anti AFK",
"menahan tendangan menganggur 20 menit")
do
local f = kartu(pConfig, 46)
teks(f, "Keadaan Anti AFK", 12, T.dim, 14, 8, -20)
local lbl = teks(f, "mati", 12, T.ok, 14, 24, -20, true)
bungkus(f, lbl)
repaints[#repaints+1] = function()
local t = AFK.tampil and AFK.tampil() or "mati"
lbl.Text = t
lbl.TextColor3 = (t == "mati") and T.dim or T.ok
end
end
judul(pVisual, "ESP")
saklar(pVisual, "ESP", "Item ESP", "penanda untuk benda dan makhluk di dunia")
dropdown(pVisual, "Gaya Penanda Badan",
"aura menyala atau kotak garis saja",
{ { "aura", "Aura" }, { "kotak", "Kotak Hitbox" } },
function() return AUX.ESP_OPSI.gaya end,
function(v)
AUX.ESP_OPSI.gaya = v
pcall(AUX.espClear)
end)
dropdown(pVisual, "Target ESP", "apa saja yang ditandai Item ESP",
{ { "EspLoot", "Loot, biru" }, { "EspPeti", "Peti, emas" },
{ "EspMakhluk", "Makhluk, merah" }, { "EspBoss", "Boss, oranye" } },
function(k) return S[k] == true end,
function(k, v) S[k] = v end, true)
saklar(pVisual, "ArenaESP", "ESP Arena Natal",
"arena boss Natal, teka-teki, dan bahannya")
saklar(pVisual, "PlayerESP", "Player ESP", "pemain lain disorot beserta jarak dan HP")
judul(pHidup, "Pencari Ikan Langka")
saklar(pHidup, "FishESP", "Fish Finder", "baca tabel client, tanpa beli penanda")
dropdown(pHidup, "Mode Finder",
"langka paling bersih, semua paling ramai",
{ { "langka", "Langka" }, { "boss", "Boss Saja" }, { "semua", "Semua" } },
function() return IKAN.mode end, function(v) IKAN.mode = v end)
geser(pHidup, "Jangkauan Finder", "terbaca walau ribuan studs jauhnya",
500, 20000, 500, function() return IKAN.range end, function(v) IKAN.range = v end, "%d")
do
local c = kartu(pHidup, 112)
local l = Instance.new("TextLabel")
l.Size = UDim2.new(1, -28, 1, -20)
l.Position = UDim2.fromOffset(14, 10)
l.BackgroundTransparency = 1
l.Font = Enum.Font.Gotham
l.TextSize = 11
l.TextColor3 = T.dim
l.TextXAlignment = Enum.TextXAlignment.Left
l.TextYAlignment = Enum.TextYAlignment.Top
l.Text = AUX.tr("finder mati")
l.Parent = c
IKAN.lbl = l
repaints[#repaints+1] = function()
if IKAN.lbl then IKAN.lbl.Text = IKAN.ringkas end
end
end
tombol(pHidup, "Teleport ke Ikan Terdekat", "pindah ke target terdekat yang ditandai",
function(b)
local t = IKAN.hasil and IKAN.hasil[1]
if not t then
b.Text = AUX.rakit("belum ada target", "tombol")
elseif warp(CFrame.new(t.pos + Vector3.new(0, 8, 0))) then
say("teleport ke %s", t.nama)
b.Text = string.format("    menuju %s", t.nama)
else
b.Text = AUX.rakit("karakter belum siap", "tombol")
end
task.delay(2.5, function()
if b and b.Parent then b.Text = AUX.rakit("Teleport ke Ikan Terdekat", "tombol") end
end)
end)
judul(pHidup, "Terumbu Bawah Air")
saklar(pHidup, "ReefESP", "ESP Terumbu Pusaran",
"tujuh terumbu, terbaca dari jauh")
do
local c = kartu(pHidup, 100)
local l = Instance.new("TextLabel")
l.Size = UDim2.new(1, -28, 1, -20)
l.Position = UDim2.fromOffset(14, 10)
l.BackgroundTransparency = 1
l.Font = Enum.Font.Gotham
l.TextSize = 11
l.TextColor3 = T.dim
l.TextXAlignment = Enum.TextXAlignment.Left
l.TextYAlignment = Enum.TextYAlignment.Top
l.Text = AUX.tr("esp terumbu mati")
l.Parent = c
IKAN.reefLbl = l
repaints[#repaints+1] = function()
if IKAN.reefLbl then IKAN.reefLbl.Text = IKAN.reefRingkas end
end
end
tombol(pHidup, "Teleport ke Terumbu Terdekat", "pindah ke permukaan tepat di atas terumbu",
function(b)
local t = IKAN.reefHasil and IKAN.reefHasil[1]
if not t then
b.Text = AUX.rakit("nyalakan ESP terumbu dulu", "tombol")
elseif warp(CFrame.new(t.pos + Vector3.new(0, 160, 0))) then
say("teleport ke terumbu %s", t.nama)
b.Text = string.format("    menuju %s", t.nama)
else
b.Text = AUX.rakit("karakter belum siap", "tombol")
end
task.delay(2.5, function()
if b and b.Parent then b.Text = AUX.rakit("Teleport ke Terumbu Terdekat", "tombol") end
end)
end)
judul(pVisual, "Lighting")
saklar(pVisual, "NoFog", "No Fog", "kabut hilang, jarak pandang terbuka")
saklar(pVisual, "NoShadow", "No Shadow", "bayangan mati, area gelap jadi terlihat")
judul(pVisual, "Boost FPS")
saklar(pVisual, "BoostFPS", "Boost FPS",
"pangkas gambar, kembali saat dimatikan")
geser(pVisual, "Kecerahan",
"meredupkan pemandangan saja, panel tidak ikut redup",
20, 120, 5,
function() return math.floor((AUX.KECERAHAN or 1) * 100 + 0.5) end,
function(v)
AUX.KECERAHAN = v / 100
if AUX.terapKecerahan then pcall(AUX.terapKecerahan) end
end, "%d%%")
dropdown(pVisual, "Level Boost",
"ringan hanya render, sedang plus partikel",
{ { "ringan", "Ringan" }, { "sedang", "Sedang" } },
function() return HID.boostLevel or "sedang" end,
function(v) HID.boostLevel = v end)
judul(pVisual, "Pintasan")
saklarVar(pVisual, "Pintasan Layang",
"tombol FLY dan TP BASE di pojok layar, fiturnya sendiri tetap jalan",
function() return HID.pintasan ~= false end,
function(v) HID.pintasan = v end)
local KON = { folder = "ArchHub", nama = "default", pilih = nil, daftar = {} }
KON.angka = {
{ "SHOOT_RANGE", 50, 5000, function() return SHOOT_RANGE end, function(v) SHOOT_RANGE = v end },
{ "SHOOT_GAP", 0.05, 1, function() return SHOOT_GAP end, function(v) SHOOT_GAP = v end },
{ "MAX_TARGETS", 1, 20, function() return MAX_TARGETS end, function(v) MAX_TARGETS = v end },
{ "SHOTS_PER", 1, 5, function() return SHOTS_PER end, function(v) SHOTS_PER = v end },
{ "SNIPE_HP", 0, 90, function() return SNIPE_HP end, function(v) SNIPE_HP = v end },
{ "ROT_AMBANG", 1, 12, function() return ROT_AMBANG end, function(v) ROT_AMBANG = v end },
{ "FLY_SPEED", 20, 400, function() return FLY_SPEED end, function(v) FLY_SPEED = v end },
{ "WALK_SPEED", 16, 200, function() return WALK_SPEED end, function(v) WALK_SPEED = v end },
{ "RANGE", 100, 5000, function() return RANGE end, function(v) RANGE = v end },
{ "IKAN_RANGE", 500, 20000, function() return IKAN.range end, function(v) IKAN.range = v end },
{ "fishAcak", 0, 1, function() return HID.fishAcak end, function(v) HID.fishAcak = v end },
{ "kecerahan", 20, 120,
function() return math.floor((AUX.KECERAHAN or 1) * 100 + 0.5) end,
function(v)
AUX.KECERAHAN = v / 100
if AUX.terapKecerahan then pcall(AUX.terapKecerahan) end
end },
{ "colRange", 5, 200, function() return HID.colRange end, function(v) HID.colRange = v end },
{ "tasRange", 50, 5000, function() return HID.tasRange or 2000 end,
function(v) HID.tasRange = v; HID.tasJauhOk = nil end },
{ "healAt", 30, 100, function() return HID.healAt end, function(v) HID.healAt = v end },
{ "tembus", 0, 0.9, function() return UIX.tembus end,
function(v)
UIX.tembus = v
m.BackgroundTransparency = math.min(0.6, v)
for _, f in ipairs(UIX.kaca) do
if f and f.Parent then f.BackgroundTransparency = v end
end
end },
{ "lebar", 0.6, 1.0, function() return UIX.lebar or 1 end,
function(v)
UIX.lebar = v
sg:SetAttribute("LebarUser", v)
end },
{ "skala", 0.7, 2.0, function() return UIX.skala or 1 end,
function(v)
UIX.skala = v
sg:SetAttribute("SkalaUser", v)
end },
}
KON.boolean = {
{ "ROTASI_GUN", function() return ROTASI_GUN end, function(v) ROTASI_GUN = v end },
{ "LAST_HIT", function() return LAST_HIT end, function(v) LAST_HIT = v end },
{ "sackWood", function() return HID.sackWood end, function(v) HID.sackWood = v end },
{ "sackMetal", function() return HID.sackMetal end, function(v) HID.sackMetal = v end },
{ "sackGoo", function() return HID.sackGoo end, function(v) HID.sackGoo = v end },
{ "sackFuel", function() return HID.sackFuel end, function(v) HID.sackFuel = v end },
{ "antarJauh", function() return HID.antarJauh end, function(v) HID.antarJauh = v end },
{ "pintasan", function() return HID.pintasan ~= false end,
function(v) HID.pintasan = v end },
}
KON.pilihan = {
{ "SHOT_MODE", { serbu = true, pintar = true, sapu = true },
function() return SHOT_MODE end, function(v) SHOT_MODE = v end },
{ "AIM_MODE", { target = true, moncong = true },
function() return AIM_MODE end, function(v) AIM_MODE = v end },
{ "eatMode", { ambang = true, brutal = true },
function() return HID.eatMode end, function(v) HID.eatMode = v end },
{ "colArmorMin", { auto = true, wooden = true, bronze = true, iron = true,
warrior = true, diamond = true },
function() return HID.colArmorMin end, function(v) HID.colArmorMin = v end },
{ "fishMode", { langka = true, boss = true, semua = true },
function() return IKAN.mode end, function(v) IKAN.mode = v end },
{ "bahasa", { id = true, en = true },
function() return AUX.BHS end,
function(v)
AUX.BHS = v
if AUX.segarBahasa then pcall(AUX.segarBahasa) end
if not KON.memuatAwal then pcall(KON.bahasaTulis, v) end
end },
{ "espGaya", { aura = true, kotak = true },
function() return AUX.ESP_OPSI.gaya end, function(v) AUX.ESP_OPSI.gaya = v end },
{ "antarKe", { mati = true, grinder = true, bonfire = true },
function() return HID.antarKe or "mati" end,
function(v) HID.antarKe = v end },
}
function KON.kumpul()
local d = { versi = 2, S = {}, N = {}, B = {}, P = {} }
for k, v in pairs(S) do d.S[k] = (v == true) end
for _, f in ipairs(KON.angka) do d.N[f[1]] = f[4]() end
for _, f in ipairs(KON.boolean) do d.B[f[1]] = (f[2]() == true) end
for _, f in ipairs(KON.pilihan) do d.P[f[1]] = f[3]() end
d.pin = {}
for k, v in pairs(UIX.pin) do if v then d.pin[#d.pin+1] = k end end
d.finish = FINISH_NAMA
return d
end
function KON.terap(d)
if type(d) ~= "table" then return false, AUX.tr("isi preset bukan tabel") end
if type(d.S) == "table" then
for k in pairs(S) do
if type(d.S[k]) == "boolean" then S[k] = d.S[k] end
end
end
if type(d.N) == "table" then
for _, f in ipairs(KON.angka) do
local v = tonumber(d.N[f[1]])
if v then f[5](math.clamp(v, f[2], f[3])) end
end
end
if type(d.B) == "table" then
for _, f in ipairs(KON.boolean) do
if type(d.B[f[1]]) == "boolean" then f[3](d.B[f[1]]) end
end
end
if type(d.P) == "table" then
for _, f in ipairs(KON.pilihan) do
local v = d.P[f[1]]
if type(v) == "string" and f[2][v] then f[4](v) end
end
end
if type(d.pin) == "table" then
UIX.pin = {}
for _, k in ipairs(d.pin) do
if type(k) == "string" and UIX.nama[k] then UIX.pin[k] = true end
end
if UIX.segarPin then pcall(UIX.segarPin) end
end
if type(d.finish) == "string" and #d.finish > 0 and #d.finish <= 24 then
FINISH_NAMA = d.finish
end
if UIX.lepasMode then UIX.lepasMode() end
return true
end
AUX.PASANGAN = { { "AutoScrap", "AutoBakar" } }
AUX.pasanganLalu = {}
AUX.jagaPasangan = function()
for _, pas in ipairs(AUX.PASANGAN) do
local a, b = pas[1], pas[2]
if S[a] == true and S[b] == true then
local mati, hidup = b, a
if AUX.pasanganLalu[b] ~= true and AUX.pasanganLalu[a] == true then
mati, hidup = a, b
end
S[mati] = false
say("%s dimatikan, tidak boleh jalan bersama %s",
AUX.tr(UIX.nama[mati] or mati),
AUX.tr(UIX.nama[hidup] or hidup))
end
AUX.pasanganLalu[a] = S[a] == true
AUX.pasanganLalu[b] = S[b] == true
end
end
AUX.TAS_FITUR = { "AutoScrap", "AutoSack" }
AUX.scrapLalu = false
AUX.scrapTool = nil
AUX.butuhTas = function()
for _, k in ipairs(AUX.TAS_FITUR) do
if S[k] == true then return true end
end
return false
end
AUX.cariTas = function()
local c = char()
for _, t in ipairs(c and c:GetChildren() or {}) do
if t:IsA("Tool")
and string.find(string.lower(t.Name), "sack", 1, true) then
return t
end
end
local bp = LP:FindFirstChildOfClass("Backpack")
for _, t in ipairs(bp and bp:GetChildren() or {}) do
if t:IsA("Tool")
and string.find(string.lower(t.Name), "sack", 1, true) then
return t
end
end
return nil
end
AUX.jagaScrap = function()
local on = AUX.butuhTas()
if on == AUX.scrapLalu then return end
local c = char()
if not c then return end
AUX.scrapLalu = on
if on then
AUX.scrapTool = nil
for _, t in ipairs(c:GetChildren()) do
if t:IsA("Tool") then
if not string.find(string.lower(t.Name), "sack", 1, true) then
AUX.scrapTool = t
end
break
end
end
local tas = AUX.cariTas()
if tas then
pakaiTool(tas)
else
say("tas tidak ada di tangan maupun di ransel")
end
else
local h = hum()
if h then pcall(function() h:UnequipTools() end) end
local t = AUX.scrapTool
if t and t.Parent ~= nil then pakaiTool(t) end
AUX.scrapTool = nil
end
end
repaints[#repaints+1] = function()
pcall(AUX.jagaPasangan)
pcall(AUX.jagaScrap)
end
AUX.pakaiMode = function(def)
if type(def) ~= "table" or type(def.data) ~= "table" then return end
local lewat = def.lewat or {}
if UIX.modeAktif == def.id then
for k, v in pairs(def.data.S) do
if v == true and not lewat[k] and type(S[k]) == "boolean" then
S[k] = false
end
end
UIX.modeAktif = nil
else
local d = { versi = 2, S = {}, N = {},
B = def.data.B, P = def.data.P,
pin = def.data.pin, finish = def.data.finish }
for k, v in pairs(def.data.S) do
if not lewat[k] then d.S[k] = v end
end
for k, v in pairs(def.data.N) do
if not lewat[k] then d.N[k] = v end
end
if not KON.terap(d) then return end
UIX.modeAktif = def.id
end
UIX.modePernah = true
if UIX.repaintAll then pcall(UIX.repaintAll) end
if UIX.segarPin then pcall(UIX.segarPin) end
if UIX.hitungSeksi then pcall(UIX.hitungSeksi) end
if UIX.segarMode then pcall(UIX.segarMode) end
if UIX.modeAktif then
local jml = 0
for k, v in pairs(def.data.S) do
if v == true and not lewat[k] then jml = jml + 1 end
end
say("Mode %s, %d fitur dinyalakan", AUX.tr(def.nama), jml)
else
say("Mode %s dimatikan", AUX.tr(def.nama))
end
end
function KON.bersih(n)
n = string.lower(tostring(n or "")):gsub("[^%w_%-]", "")
if #n == 0 then n = "default" end
return string.sub(n, 1, 24)
end
function KON.jalur(n)
return KON.folder .. "/preset_" .. KON.bersih(n) .. ".json"
end
function KON.bisa()
return typeof(writefile) == "function" and typeof(readfile) == "function"
and typeof(isfile) == "function"
end
function KON.sandi(d)
local ok, teksJson = pcall(function()
return game:GetService("HttpService"):JSONEncode(d)
end)
return ok and teksJson or nil
end
function KON.urai(teksJson)
local ok, d = pcall(function()
return game:GetService("HttpService"):JSONDecode(teksJson)
end)
return ok and d or nil
end
function KON.simpan(n)
if not KON.bisa() then return false, AUX.tr("executor tidak punya writefile") end
local teksJson = KON.sandi(KON.kumpul())
if not teksJson then return false, AUX.tr("gagal menyandi preset") end
if typeof(makefolder) == "function" and typeof(isfolder) == "function" then
if not isfolder(KON.folder) then pcall(makefolder, KON.folder) end
end
local ok = pcall(writefile, KON.jalur(n), teksJson)
return ok, ok and string.format(AUX.tr("tersimpan sebagai %s"), KON.bersih(n))
or "gagal menulis file"
end
function KON.muat(n)
if not KON.bisa() then return false, AUX.tr("executor tidak punya readfile") end
local jalur = KON.jalur(n)
if not isfile(jalur) then return false, string.format(AUX.tr("preset %s tidak ada"), KON.bersih(n)) end
local ok, teksJson = pcall(readfile, jalur)
if not ok then return false, AUX.tr("gagal membaca file") end
local d = KON.urai(teksJson)
if not d then return false, AUX.tr("isi file rusak") end
local ok2, kenapa = KON.terap(d)
if not ok2 then return false, kenapa end
return true, string.format(AUX.tr("preset %s dimuat"), KON.bersih(n))
end
function KON.hapus(n)
if typeof(delfile) ~= "function" or not KON.bisa() then return false, AUX.tr("tidak didukung") end
local jalur = KON.jalur(n)
if not isfile(jalur) then return false, AUX.tr("preset tidak ada") end
local ok = pcall(delfile, jalur)
return ok, ok and AUX.tr("preset dihapus") or AUX.tr("gagal menghapus")
end
function KON.autoNama()
if not KON.bisa() then return nil end
local jalur = KON.folder .. "/autoload.txt"
if not isfile(jalur) then return nil end
local ok, isi = pcall(readfile, jalur)
if not ok then return nil end
isi = KON.bersih((tostring(isi):gsub("%s", "")))
return (#isi > 0) and isi or nil
end
function KON.setAuto(n)
if not KON.bisa() then return false end
local jalur = KON.folder .. "/autoload.txt"
if n == nil then
if typeof(delfile) == "function" and isfile(jalur) then pcall(delfile, jalur) end
return true
end
if typeof(makefolder) == "function" and typeof(isfolder) == "function" then
if not isfolder(KON.folder) then pcall(makefolder, KON.folder) end
end
return (pcall(writefile, jalur, KON.bersih(n)))
end
KON.bahasaJalur = function() return KON.folder .. "/bahasa.txt" end
function KON.bahasaTulis(v)
if not KON.bisa() then return false end
if v ~= "id" and v ~= "en" then return false end
if typeof(makefolder) == "function" and typeof(isfolder) == "function" then
if not isfolder(KON.folder) then pcall(makefolder, KON.folder) end
end
return (pcall(writefile, KON.bahasaJalur(), v))
end
function KON.bahasaBaca()
if not KON.bisa() then return nil end
local jalur = KON.bahasaJalur()
if not isfile(jalur) then return nil end
local ok, isi = pcall(readfile, jalur)
if not ok then return nil end
isi = tostring(isi):gsub("%s", "")
if isi == "id" or isi == "en" then return isi end
return nil
end
function KON.baca()
local out = {}
if typeof(listfiles) == "function" and typeof(isfolder) == "function" and isfolder(KON.folder) then
local ok, isi = pcall(listfiles, KON.folder)
if ok and type(isi) == "table" then
for _, f in ipairs(isi) do
local n = string.match(tostring(f), "preset_([%w_%-]+)%.json$")
if n then out[#out+1] = n end
end
end
end
table.sort(out)
return out
end
judul(pConfig, "Kesehatan")
do
local f = kartu(pConfig, 64)
local lbl = teks(f, "semua pekerjaan berkala sehat", 11, T.ok, 14, 10, -24)
lbl.Size = UDim2.new(1, -24, 0, 46)
lbl.TextWrapped = true
lbl.TextTruncate = Enum.TextTruncate.None
lbl.TextYAlignment = Enum.TextYAlignment.Top
AUX.jadwal("baris kesehatan", 1, function()
local sakit = AUX.sakit()
if #sakit == 0 then
AUX.hias(lbl, "semua pekerjaan berkala sehat")
lbl.TextColor3 = T.ok
return
end
local bagian = {}
for _, r in ipairs(sakit) do
bagian[#bagian + 1] = string.format("%s (%dx)", r.nama, r.n)
end
lbl.Text = AUX.tr("berhenti karena galat:") .. " " .. table.concat(bagian, ", ")
lbl.TextColor3 = R
end)
end
judul(pConfig, "Preset")
do
local konCard = kartu(pConfig, 58)
teks(konCard, "Nama Preset", 13, T.text, 14, 10, -180, true)
teks(konCard, "huruf, angka, strip, dan garis bawah saja", 11, T.dim, 14, 30, -180)
local box = Instance.new("TextBox")
box.Size = UDim2.fromOffset(150, 28)
box.AnchorPoint = Vector2.new(1, 0.5)
box.Position = UDim2.new(1, -14, 0.5, 0)
box.BackgroundColor3 = T.card2
box.BorderSizePixel = 0
box.Font = Enum.Font.GothamBold
box.TextSize = 12
box.TextColor3 = T.acc
box.PlaceholderText = "default"
box.PlaceholderColor3 = T.dim
box.ClearTextOnFocus = false
box.Text = KON.nama
box.Parent = konCard
Instance.new("UICorner", box).CornerRadius = UDim.new(0, 8)
KON.box = box
box.FocusLost:Connect(function()
KON.nama = KON.bersih(box.Text)
box.Text = KON.nama
if KON.segar then KON.segar() end
end)
end
KON.frame = Instance.new("Frame")
KON.frame.Size = UDim2.new(1, 0, 0, 28)
KON.frame.BackgroundColor3 = T.card
KON.frame.BorderSizePixel = 0
KON.frame.LayoutOrder = nextOrd()
KON.frame.Parent = UIX.grup[pConfig] or pConfig
Instance.new("UICorner", KON.frame).CornerRadius = UDim.new(0, 10)
do
local ly = Instance.new("UIListLayout", KON.frame)
ly.Padding = UDim.new(0, 2)
local pd = Instance.new("UIPadding", KON.frame)
pd.PaddingTop = UDim.new(0, 6)
pd.PaddingBottom = UDim.new(0, 6)
pd.PaddingLeft = UDim.new(0, 10)
pd.PaddingRight = UDim.new(0, 10)
end
function KON.segar()
for _, c in ipairs(KON.frame:GetChildren()) do
if c:IsA("TextButton") or c:IsA("TextLabel") then c:Destroy() end
end
if KON.box then KON.box.Text = KON.nama end
if not KON.bisa() then
local l = teks(KON.frame, "executor ini tidak punya writefile, preset tidak bisa disimpan",
11, T.dim, 0, 0, -20)
l.Size = UDim2.new(1, -20, 0, 18)
KON.frame.Size = UDim2.new(1, 0, 0, 34)
return
end
KON.daftar = KON.baca()
local auto = KON.autoNama()
if #KON.daftar == 0 then
local l = teks(KON.frame, "belum ada preset tersimpan, isi namanya lalu tekan Simpan Preset",
11, T.dim, 0, 0, -20)
l.Size = UDim2.new(1, -20, 0, 18)
KON.frame.Size = UDim2.new(1, 0, 0, 34)
return
end
for _, nama in ipairs(KON.daftar) do
local b = Instance.new("TextButton")
b.Size = UDim2.new(1, 0, 0, 20)
b.BackgroundTransparency = 1
b.AutoButtonColor = false
b.Font = Enum.Font.Gotham
b.TextSize = 11
b.TextXAlignment = Enum.TextXAlignment.Left
b.TextColor3 = (nama == KON.nama) and T.acc or T.dim
b.Text = string.format("%s %s%s",
(nama == KON.nama) and "[x]" or "[  ]", nama,
(nama == auto) and "   auto load" or "")
b.Parent = KON.frame
b.MouseButton1Click:Connect(function()
KON.nama = nama
KON.segar()
end)
end
KON.frame.Size = UDim2.new(1, 0, 0, #KON.daftar * 22 + 12)
end
tombol(pConfig, "Simpan Preset", "tulis semua setelan sekarang ke nama di atas", function(b)
local ok, kenapa = KON.simpan(KON.nama)
say("%s", kenapa)
b.Text = "    " .. kenapa
KON.segar()
task.delay(2.5, function()
if b and b.Parent then b.Text = AUX.rakit("Simpan Preset", "tombol") end
end)
end)
tombol(pConfig, "Muat Preset", "pakai setelan dari preset yang dipilih", function(b)
local ok, kenapa = KON.muat(KON.nama)
say("%s", kenapa)
b.Text = "    " .. kenapa
for _, f in ipairs(repaints) do pcall(f) end
task.delay(2.5, function()
if b and b.Parent then b.Text = AUX.rakit("Muat Preset", "tombol") end
end)
end)
tombol(pConfig, "Hapus Preset", "tekan dua kali, berkasnya hilang", function(b)
if b:GetAttribute("Minta") ~= true then
b:SetAttribute("Minta", true)
b.Text = AUX.rakit("tekan lagi untuk hapus ", "tombol") .. tostring(KON.nama)
task.delay(3, function()
if b and b.Parent and b:GetAttribute("Minta") == true then
b:SetAttribute("Minta", false)
b.Text = "    Hapus Preset"
end
end)
return
end
b:SetAttribute("Minta", false)
local ok, kenapa = KON.hapus(KON.nama)
say("%s", kenapa)
b.Text = "    " .. kenapa
KON.segar()
task.delay(2.5, function()
if b and b.Parent then b.Text = AUX.rakit("Hapus Preset", "tombol") end
end)
end)
tombol(pConfig, "Auto Load Preset Ini", "muat preset otomatis saat dijalankan",
function(b)
local auto = KON.autoNama()
local hasil
if auto == KON.bersih(KON.nama) then
KON.setAuto(nil)
hasil = AUX.tr("auto load dimatikan")
else
KON.setAuto(KON.nama)
hasil = string.format(AUX.tr("auto load: %s"), KON.bersih(KON.nama))
end
say("%s", hasil)
b.Text = "    " .. hasil
KON.segar()
task.delay(2.5, function()
if b and b.Parent then b.Text = AUX.rakit("Auto Load Preset Ini", "tombol") end
end)
end)
AUX.kotakPreset = nil
do
local f = kartu(pConfig, 96)
teks(f, "Kotak Preset", 13, T.text, 14, 10, -28, true)
teks(f, "tempel teks preset di kotak, lalu tekan Pakai di sebelahnya",
11, T.dim, 14, 30, -28)
local LEBAR_TOMBOL = 84
local box = Instance.new("TextBox")
box.Size = UDim2.new(1, -(28 + LEBAR_TOMBOL + 8), 0, 36)
box.Position = UDim2.fromOffset(14, 52)
box.BackgroundColor3 = T.bg
box.BorderSizePixel = 0
box.Font = Enum.Font.Gotham
box.TextSize = skalaHuruf(12)
box.TextColor3 = T.text
box.PlaceholderText = "tempel teks preset di sini"
box.PlaceholderColor3 = T.dim
box.TextXAlignment = Enum.TextXAlignment.Left
box.ClearTextOnFocus = false
box.TextTruncate = Enum.TextTruncate.AtEnd
box.Text = ""
box.Parent = f
Instance.new("UICorner", box).CornerRadius = UDim.new(0, 8)
local pad = Instance.new("UIPadding", box)
pad.PaddingLeft = UDim.new(0, 10)
pad.PaddingRight = UDim.new(0, 10)
local garis = Instance.new("UIStroke", box)
garis.Color = T.line
garis.Thickness = 1
garis.Transparency = 0.4
AUX.kotakPreset = box
local pakai = Instance.new("TextButton")
pakai.Size = UDim2.fromOffset(LEBAR_TOMBOL, 36)
pakai.AnchorPoint = Vector2.new(1, 0)
pakai.Position = UDim2.new(1, -14, 0, 52)
pakai.BackgroundColor3 = T.acc
pakai.BorderSizePixel = 0
pakai.AutoButtonColor = false
pakai.Font = Enum.Font.GothamBold
pakai.TextSize = skalaHuruf(12)
pakai.TextColor3 = T.bg
pakai.Text = "Pakai"
pakai.Parent = f
Instance.new("UICorner", pakai).CornerRadius = UDim.new(0, 8)
local kabar = teks(f, "", 11, T.dim, 14, 92, -28)
kabar.Visible = false
local function lapor(pesan, baik)
say("%s", pesan)
kabar.Text = pesan
kabar.TextColor3 = baik and T.ok or T.acc
kabar.Visible = true
task.delay(3, function()
if kabar and kabar.Parent then kabar.Visible = false end
end)
end
pakai.MouseButton1Click:Connect(function()
local isi = box.Text or ""
local dari = "kotak"
if isi == "" then
local baca = (getclipboard) or (readclipboard) or (getclipboardtext)
or (get_clipboard) or (syn and syn.get_clipboard)
if baca then
local ok, teksnya = pcall(baca)
if ok and type(teksnya) == "string" then
isi = teksnya
dari = "clipboard"
end
end
end
if isi == "" then
lapor(AUX.tr("kotaknya kosong, tempel presetnya dulu"), false)
return
end
local d = KON.urai(isi)
if not d then
lapor("isi " .. dari .. " bukan preset", false)
return
end
local ok2, kenapa = KON.terap(d)
if ok2 then
lapor("preset dari " .. dari .. " dipakai", true)
for _, fn in ipairs(repaints) do pcall(fn) end
else
lapor(tostring(kenapa), false)
end
end)
end
tombol(pConfig, "Salin Preset ke Clipboard", "buat dipindah ke perangkat lain", function(b)
local teksJson = KON.sandi(KON.kumpul())
local salin = (setclipboard) or (toclipboard) or (writeclipboard)
or (syn and syn.write_clipboard)
local hasil
if teksJson == nil then
hasil = AUX.tr("preset gagal dibaca")
elseif salin ~= nil and pcall(salin, teksJson) then
hasil = AUX.tr("Tersalin!")
if AUX.kotakPreset then AUX.kotakPreset.Text = teksJson end
elseif AUX.kotakPreset then
AUX.kotakPreset.Text = teksJson
hasil = AUX.tr("ada di Kotak Preset, salin dari sana")
else
hasil = AUX.tr("executor tidak punya setclipboard")
end
b.Text = "    " .. hasil
task.delay(2.5, function()
if b and b.Parent then b.Text = AUX.rakit("Salin Preset ke Clipboard", "tombol") end
end)
end)
tombol(pConfig, "Segarkan Daftar Preset", "baca ulang folder ArchHub", function()
KON.segar()
end)
KON.segar()
judul(pConfig, "Akses Cepat")
dropdown(pConfig, "Isi Akses Cepat", "fitur yang dipin muncul di halaman Utama",
{ { "AutoShot", "Auto Shot" }, { "Chest", "Auto Chests" },
{ "AutoHeal", "Auto Heal" }, { "AutoEat", "Auto Eat" },
{ "AutoFish", "Auto Fishing" }, { "AutoCollect", "Auto Collect" },
{ "ArenaESP", "ESP Arena Natal" },
{ "AutoCorrupt", "Auto Corrupt" }, { "CorruptESP", "Petunjuk Corrupt" },
{ "CorruptRun", "Corrupt Jalur Penuh" },
{ "Fly", "Fly" }, { "Speed", "Speed" },
{ "ESP", "Item ESP" }, { "PlayerESP", "Player ESP" },
{ "FishESP", "Fish Finder" }, { "ReefESP", "ESP Terumbu" },
{ "NoFog", "No Fog" }, { "NoShadow", "No Shadow" },
{ "BoostFPS", "Boost FPS" },
{ "GalleonRun", "Galeon Jalur Penuh" },
{ "AntiAFK", "Anti AFK" },
{ "AutoSack", "Auto Sack Material" },
{ "AutoScrap", "Auto Scrap" },
{ "AutoBakar", "Auto Bakar" },
{ "LadangGoo", "Ladang Goo" },
{ "ExploitWeapon", "Exploit Weapon" } },
function(k) return UIX.pin[k] == true end,
function(k, v)
UIX.pin[k] = v or nil
if UIX.segarPin then pcall(UIX.segarPin) end
end, true)
judul(pConfig, "Panel")
dropdown(pConfig, "Bahasa", "bahasa tulisan di panel, tersimpan sendiri",
{ { "id", "Indonesia" }, { "en", "English" } },
function() return AUX.BHS end,
function(v)
AUX.BHS = v
AUX.segarBahasa()
pcall(KON.bahasaTulis, v)
end)
geser(pConfig, "Transparansi Panel", "0 pekat, 0,9 nyaris tembus pandang",
0, 0.9, 0.05, function() return UIX.tembus end,
function(v)
UIX.tembus = v
m.BackgroundTransparency = math.min(0.6, v)
for _, f in ipairs(UIX.kaca) do
if f and f.Parent then f.BackgroundTransparency = v end
end
end, "%.2f")
geser(pConfig, "Skala Panel", "besar huruf dan saklar, isinya saja",
0.7, 2.0, 0.05, function() return UIX.skala or 1 end,
function(v)
UIX.skala = v
sg:SetAttribute("SkalaUser", v)
end, "%.2f")
geser(pConfig, "Lebar Panel", "besar jendelanya, isinya tidak ikut mengecil",
0.6, 1.0, 0.05, function() return UIX.lebar or 1 end,
function(v)
UIX.lebar = v
sg:SetAttribute("LebarUser", v)
end, "%.2f")
UIX.matikanSemua = function()
if UIX.matiLalu and (os.clock() - (UIX.matiT or 0)) < 4 then
local n = 0
for _, k in ipairs(UIX.matiLalu) do
S[k] = true
n = n + 1
end
UIX.matiLalu = nil
if UIX.repaintAll then UIX.repaintAll() end
if UIX.lepasMode then UIX.lepasMode() end
return -n
end
local daftar = {}
for k, v in pairs(S) do
if v == true and UIX.nama[k] then
S[k] = false
daftar[#daftar+1] = k
end
end
UIX.matiLalu = (#daftar > 0) and daftar or nil
UIX.matiT = os.clock()
if UIX.repaintAll then UIX.repaintAll() end
if UIX.lepasMode then UIX.lepasMode() end
return #daftar
end
tombol(pConfig, "Matikan Semua Fitur  [Delete]", "tekan lagi dalam 4 detik untuk mengembalikan",
function(b)
local n = UIX.matikanSemua()
local kata
if n < 0 then
kata = string.format(AUX.tr("%d fitur dikembalikan"), -n)
elseif n == 0 then
kata = AUX.tr("tidak ada fitur yang menyala")
else
kata = string.format(AUX.tr("%d dimatikan, tekan lagi untuk kembali"), n)
end
say("%s", kata)
b.Text = "    " .. kata
task.delay(3, function()
if b and b.Parent then b.Text = AUX.rakit("Matikan Semua Fitur  [Delete]", "tombol") end
end)
end)
tombol(pConfig, "Sembunyikan Panel  [B]", "panel disembunyikan, script tetap jalan", function()
m.Visible = false
end)
tombol(pConfig, "Unload Script  [End]", "semua fitur dimatikan dan panel ditutup", function(b)
b.Text = AUX.rakit("tekan sekali lagi untuk unload", "tombol")
if getgenv().__ARCH_HUB_CONFIRM then
getgenv().__ARCH_HUB_CONFIRM = nil
if getgenv().__POTATO_SEA and getgenv().__POTATO_SEA.u then
getgenv().__POTATO_SEA.u()
end
return
end
getgenv().__ARCH_HUB_CONFIRM = true
task.delay(4, function()
getgenv().__ARCH_HUB_CONFIRM = nil
if b and b.Parent then b.Text = "    Unload Script  [End]" end
end)
end)
judul(pConfig, "Info")
do
local tinggiBaris = skalaHuruf(11) + 7
local y = 10 + skalaHuruf(12) + 10
local f = kartuPas(pConfig,
y + #UBAHAN * tinggiBaris + (skalaHuruf(11) + 6) + 8)
teks(f, "ArchHub v" .. VERSI .. " untuk 100 Days at Sea", 12, T.text,
14, 10, -20, true)
teks(f, "Ubahan terakhir", 11, T.acc, 14, y, -20, true)
for i, u in ipairs(UBAHAN) do
teks(f, ".  " .. u, 11, T.dim, 14, y + i * tinggiBaris, -20)
end
end
do
local f = kartu(pConfig, 46)
teks(f, "Lambang", 12, T.dim, 14, 8, -20)
local lbl = teks(f, "", 12, T.cool, 14, 24, -20, true)
bungkus(f, lbl)
repaints[#repaints+1] = function()
lbl.Text = string.format("%s  .  %s  .  lokal: %s",
AUX.tr(tostring(IKONWARTA.status)), tostring(IKONWARTA.sumber),
tostring(AUX.ikonAlasan))
end
end
do
local f = kartu(pConfig, 62)
teks(f, "Kecerahan", 12, T.dim, 14, 8, -20)
local lbl = teks(f, "", 11, T.cool, 14, 24, -20, true)
local lbl2 = teks(f, "", 11, T.dim, 14, 42, -20, true)
repaints[#repaints+1] = function()
local v = math.floor((AUX.KECERAHAN or 1) * 100 + 0.5)
local cc = AUX.ccTerang
local ada = "tidak ada"
if cc then
local ok, t = pcall(function()
return string.format("%s, tint %.2f",
cc.Enabled and "hidup" or "dimatikan", cc.TintColor.R)
end)
ada = ok and t or "tidak terbaca"
end
lbl.Text = string.format("%d%%  .  efek %s  .  %s", v, ada,
AUX.kecerahanSehat() and "sehat" or "DIPERBAIKI")
local b, e, a = 0, 0, 0
pcall(function()
b = Lighting.Brightness
e = Lighting.ExposureCompensation
a = Lighting.Ambient.R * 255
end)
local mau = select(1, AUX.ambLift())
lbl2.Text = string.format(
"brightness %.1f . pajanan %.2f . ambient %d, target %d",
b, e, a, math.floor(mau.R * 255 + 0.5))
end
end
tombol(pConfig, "Discord - Salin Undangan", "discord.gg/SgBZtPnTkd", function(b)
local DISCORD = "https://discord.gg/SgBZtPnTkd"
local copy = (setclipboard) or (toclipboard) or (writeclipboard) or (syn and syn.write_clipboard)
local ok = copy ~= nil and pcall(copy, DISCORD)
b.Text = ok and AUX.rakit("Tersalin!", "tombol") or "    discord.gg/SgBZtPnTkd"
task.delay(2.5, function()
if b and b.Parent then b.Text = AUX.rakit("Discord - Salin Undangan", "tombol") end
end)
end)
do
local f = kartu(pConfig, 46)
teks(f, "Perangkat yang terbaca", 12, T.dim, 14, 8, -20)
local lbl = teks(f, "", 12, T.cool, 14, 24, -20, true)
bungkus(f, lbl)
repaints[#repaints+1] = function()
lbl.Text = string.format(
AUX.tr("%s  .  %s  .  kanvas 883 x 760  .  diperkecil %s kali"
.. "  .  wadah %s"),
tostring(sg:GetAttribute("Alat")),
tostring(sg:GetAttribute("Layar")),
tostring(sg:GetAttribute("Muat")),
(WADAH.nama == "gagal")
and string.format("gagal, %d calon dicoba", WADAH.calon)
or AUX.tr(tostring(WADAH.nama)))
end
end
do
local okP, errP = pcall(pilih, "main")
if not okP then warn("[ArchHub] pilih main: " .. tostring(errP)) end
end
if UIX.terapkan then pcall(UIX.terapkan) end
KON.memuatAwal = true
local okAuto, errAuto = pcall(function()
local n = KON.autoNama()
if n then
KON.nama = n
local ok, kenapa = KON.muat(n)
say("auto load: %s", kenapa)
pcall(KON.segar)
for _, f in ipairs(repaints) do pcall(f) end
if UIX.lipatAwal then
local ok3, err3 = pcall(UIX.lipatAwal)
if not ok3 then say("lipat awal gagal: %s", tostring(err3)) end
end
if ok then
local function w(b) return b and "ON" or "OFF" end
say("preset %s: auto shot %s, rotasi %s, last hit %s (%s)",
n, w(S.AutoShot), w(ROTASI_GUN), w(LAST_HIT), FINISH_NAMA)
end
end
end)
KON.memuatAwal = false
if not okAuto then say("auto load gagal: %s", tostring(errAuto)) end
pcall(function()
local b = KON.bahasaBaca()
if b == nil or b == AUX.BHS then return end
AUX.BHS = b
AUX.segarBahasa()
end)
pcall(function()
if AUX.segarBahasa then AUX.segarBahasa() end
end)
do
local dragging, dragStart, startPos
bind(bar.InputBegan, function(i)
if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
dragging=true; dragStart=i.Position; startPos=m.Position
m:SetAttribute("Digeser", true)
i.Changed:Connect(function() if i.UserInputState==Enum.UserInputState.End then dragging=false end end)
end
end)
bind(UIS.InputChanged, function(i)
if dragging and (i.UserInputType==Enum.UserInputType.MouseMovement or i.UserInputType==Enum.UserInputType.Touch) then
local d=i.Position-dragStart
m.Position=UDim2.fromOffset(startPos.X.Offset+d.X, startPos.Y.Offset+d.Y)
end
end)
end
do
AUX.layangkan = function(f)
local geser, awal, mula = false, nil, nil
local function jepit()
local cam = Workspace.CurrentCamera
local vp = cam and cam.ViewportSize or Vector2.new(1366, 768)
local w = f.AbsoluteSize.X
local h = f.AbsoluteSize.Y
if w <= 0 then w = f.Size.X.Offset end
if h <= 0 then h = f.Size.Y.Offset end
local x = math.clamp(f.Position.X.Offset, 4,
math.max(4, math.floor(vp.X) - w - 4))
local y = math.clamp(f.Position.Y.Offset, 4,
math.max(4, math.floor(vp.Y) - h - 4))
f.Position = UDim2.fromOffset(x, y)
end
f.InputBegan:Connect(function(i)
if i.UserInputType == Enum.UserInputType.MouseButton1
or i.UserInputType == Enum.UserInputType.Touch then
geser, awal, mula = true, i.Position, f.Position
f:SetAttribute("Pindah", false)
end
end)
f.InputEnded:Connect(function(i)
if i.UserInputType == Enum.UserInputType.MouseButton1
or i.UserInputType == Enum.UserInputType.Touch then
geser = false
jepit()
end
end)
bind(UIS.InputChanged, function(i)
if not geser then return end
if i.UserInputType ~= Enum.UserInputType.MouseMovement
and i.UserInputType ~= Enum.UserInputType.Touch then return end
local d = i.Position - awal
if math.abs(d.X) + math.abs(d.Y) > 4 then
f:SetAttribute("GeserT", os.clock())
f:SetAttribute("Digeser", true)
f:SetAttribute("Pindah", true)
end
f.Position = UDim2.fromOffset(mula.X.Offset + d.X,
mula.Y.Offset + d.Y)
jepit()
end)
return jepit
end
AUX.habisGeser = function(f)
if f:GetAttribute("Pindah") == true then return true end
return (os.clock() - (f:GetAttribute("GeserT") or 0)) < 0.2
end
local function bulat(ukuran, warna)
local b = Instance.new("TextButton")
b.Size = UDim2.fromOffset(ukuran, ukuran)
b.BackgroundColor3 = T.card
b.BackgroundTransparency = 0.15
b.BorderSizePixel = 0
b.AutoButtonColor = false
b.Font = Enum.Font.GothamBold
b.TextSize = 15
b.TextColor3 = T.text
b.Active = true
b.Parent = sg
Instance.new("UICorner", b).CornerRadius = UDim.new(1, 0)
local st = Instance.new("UIStroke", b)
st.Color = warna
st.Thickness = 2
return b, st
end
AUX.LAYANG = { hp = 58, tablet = 72, meja = 88, tv = 96 }
AUX.ukuranLayang = function()
return AUX.LAYANG[sg:GetAttribute("Alat")] or 88
end
local baseBtn = bulat(AUX.ukuranLayang(), T.acc)
baseBtn.Name = "LayangBase"
baseBtn.Text = "TP\nBASE"
local flyBtn, flySt = bulat(AUX.ukuranLayang(), T.off)
flyBtn.Name = "LayangFly"
flyBtn.Text = "FLY"
local jepitBase = AUX.layangkan(baseBtn)
local jepitFly = AUX.layangkan(flyBtn)
local function tataAwal()
local cam = Workspace.CurrentCamera
local vp = cam and cam.ViewportSize or Vector2.new(1366, 768)
local u = AUX.ukuranLayang()
for _, b in ipairs({ baseBtn, flyBtn }) do
b.Size = UDim2.fromOffset(u, u)
b.TextSize = math.max(10, math.floor(u * 0.17 + 0.5))
end
local sela = math.floor(u * 0.2 + 0.5)
local x = math.floor(vp.X) - u - 22
if baseBtn:GetAttribute("Digeser") ~= true then
baseBtn.Position = UDim2.fromOffset(x,
math.floor(vp.Y) - u - 92)
jepitBase()
end
if flyBtn:GetAttribute("Digeser") ~= true then
flyBtn.Position = UDim2.fromOffset(x,
math.floor(vp.Y) - u - 92 - u - sela)
jepitFly()
end
end
tataAwal()
do
local cam = Workspace.CurrentCamera
if cam then
bind(cam:GetPropertyChangedSignal("ViewportSize"), tataAwal)
end
bind(sg:GetAttributeChangedSignal("Alat"), tataAwal)
end
baseBtn.MouseButton1Click:Connect(function()
if AUX.habisGeser(baseBtn) then return end
local ok = returnToBase()
baseBtn.Text = ok and AUX.tr("PULANG") or AUX.tr("BELUM\nTERCATAT")
task.delay(2, function()
if baseBtn and baseBtn.Parent then baseBtn.Text = "TP\nBASE" end
end)
end)
flyBtn.MouseButton1Click:Connect(function()
if AUX.habisGeser(flyBtn) then return end
S.Fly = not S.Fly
if UIX.hitungSeksi then pcall(UIX.hitungSeksi) end
if UIX.lepasMode then pcall(UIX.lepasMode) end
end)
repaints[#repaints+1] = function()
local on = S.Fly == true
flySt.Color = on and T.ok or T.off
flyBtn.TextColor3 = on and T.text or T.dim
flyBtn.BackgroundColor3 = on and T.card:Lerp(T.ok, 0.25) or T.card
local tampil = HID.pintasan ~= false
baseBtn.Visible = tampil
flyBtn.Visible = tampil
end
end
AUX.jadwal("denyut kartu", 0.08, function()
local nadi = 0.12 + 0.3 * (0.5 + 0.5 * math.sin(os.clock() * 2.2))
for _, d in ipairs(UIX.denyut) do
local f = d.f
if f and f.Parent then
d.st = d.st or f:FindFirstChildWhichIsA("UIStroke")
if d.st then
if S[d.key] == true then
d.st.Color = T.acc
d.st.Transparency = nadi
elseif d.st.Color == T.acc then
d.st.Color = T.line
d.st.Transparency = 0.35
end
end
end
end
end)
local nextPaint = 0
bind(RunS.Heartbeat, function()
if not alive then return end
if os.clock() >= nextPaint then
nextPaint = os.clock() + 0.25
for _, f in ipairs(repaints) do pcall(f) end
end
local nyala = 0
for _, v in pairs(S) do if v then nyala = nyala + 1 end end
local want = (nyala == 0) and "READY"
or (nyala .. " " .. AUX.tr("AKTIF"))
if liveBadge.Text ~= want then
liveBadge.Text = want
liveBadge.TextColor3 = (nyala == 0) and T.dim or T.ok
local TSB = game:GetService("TweenService")
liveBadge.Size = UDim2.fromOffset(88, 22)
TSB:Create(liveBadge,
TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
{ Size = UDim2.fromOffset(80, 18) }):Play()
end
end)
local nextStat = 0
bind(RunS.Heartbeat, function()
if not alive or os.clock() < nextStat then return end
nextStat = os.clock() + 0.2
local h = hum()
if UIX.kakiTxt then
local nyala = 0
for _, v in pairs(S) do if v then nyala = nyala + 1 end end
local abu = '<font color="#828E9C">'
local jalan = h and math.floor(h.WalkSpeed) or 0
local lompat = h and math.floor(h.JumpPower or 0) or 0
UIX.kakiTxt.Text = string.format(
'%sHP</font> %s/%s   %sFOOD</font> %d   %sO2</font> %d'
.. '   %s' .. AUX.tr("JALAN") .. '</font> %d'
.. '   %s' .. AUX.tr("TERBANG") .. '</font> %d%s'
.. '   %s' .. AUX.tr("LOMPAT") .. '</font> %d'
.. '   %sSTREAK</font> %d'
.. '   %sFPS</font> %d'
.. '   %s' .. AUX.tr("AKTIF") .. '</font> %d',
abu, h and tostring(math.floor(h.Health)) or "-",
h and tostring(math.floor(h.MaxHealth)) or "-",
abu, math.floor(tonumber(att("Food")) or 0),
abu, math.floor(tonumber(att("O2")) or 0),
abu, jalan,
abu, math.floor(FLY_SPEED),
S.Fly and " ON" or "",
abu, lompat,
abu, math.floor(tonumber(att("Streak")) or 0),
abu, math.floor(BOOST.fps or 0),
abu, nyala)
UIX.kakiTitik.BackgroundColor3 = (nyala > 0) and T.ok or T.off
end
end)
local function u()
pcall(function() if DUNG.jaStop then DUNG.jaStop() end end)
pcall(function() if GAL.stop then GAL.stop() end end)
pcall(function() if AFK.bukaBawaan then AFK.bukaBawaan() end end)
alive = false
for k in pairs(S) do S[k] = false end
pcall(stopFly)
pcall(function() BOOST.on = false end)
pcall(BOOST.pulih)
pcall(AUX.fogRestore)
pcall(AUX.shadowRestore)
pcall(AUX.lepasKecerahan)
pcall(AUX.espClear)
pcall(function() if espBoard then espBoard:Destroy() end end)
pcall(IKAN.bersih)
pcall(function() IKAN.bersih("reef:") end)
pcall(function() if IKAN.board then IKAN.board:Destroy() end end)
pcall(function()
local h = hum()
if h then h.WalkSpeed = 16 end
end)
for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
pcall(function() sg:Destroy() end)
getgenv().__POTATO_SEA = nil
getgenv().__ARCH_HUB = nil
end
getgenv().__POTATO_SEA = { S=S, u=u, net=network, stats=stats, base=returnToBase }
getgenv().__ARCH_HUB = getgenv().__POTATO_SEA
do
local x = Instance.new("TextButton")
x.Name = "Close"
x.Size = UDim2.fromOffset(30, 30)
x.AnchorPoint = Vector2.new(1, 0.5)
x.Position = UDim2.new(1, -14, 0.5, 0)
x.BackgroundColor3 = Color3.fromRGB(44, 50, 60)
x.BorderSizePixel = 0
x.AutoButtonColor = false
x.Font = Enum.Font.GothamBold
x.TextSize = 13
x.TextColor3 = R
x.Text = "X"
x.ZIndex = 3
x.Parent = bar
Instance.new("UICorner", x).CornerRadius = UDim.new(0, 6)
local xs = Instance.new("UIStroke", x); xs.Color = R; xs.Thickness = 1; xs.Transparency = 0.5
local minta = false
x.MouseEnter:Connect(function() x.BackgroundColor3 = Color3.fromRGB(70, 30, 34) end)
x.MouseLeave:Connect(function() x.BackgroundColor3 = Color3.fromRGB(44, 50, 60) end)
do
local kecil = Instance.new("TextButton")
kecil.Name = "Kecilkan"
kecil.Size = UDim2.fromOffset(30, 30)
kecil.AnchorPoint = Vector2.new(1, 0.5)
kecil.Position = UDim2.new(1, -52, 0.5, 0)
kecil.BackgroundColor3 = T.card
kecil.BorderSizePixel = 0
kecil.AutoButtonColor = false
kecil.Font = Enum.Font.GothamBold
kecil.TextSize = 18
kecil.TextColor3 = T.text
kecil.Text = "-"
kecil.ZIndex = 3
kecil.Parent = bar
Instance.new("UICorner", kecil).CornerRadius = UDim.new(0, 8)
local ks = Instance.new("UIStroke", kecil)
ks.Color = T.line
ks.Thickness = 1
ks.Transparency = 0.4
kecil.MouseButton1Click:Connect(function()
if UIX.keOrb then UIX.keOrb() end
end)
end
x.MouseButton1Click:Connect(function()
if not minta then
minta = true
x.Text = "?"
ver.Text = AUX.tr("klik X lagi")
task.delay(3, function()
if x.Parent and minta then
minta = false
x.Text = "X"
ver.Text = "v" .. VERSI .. "  .  100 Days at Sea"
end
end)
return
end
u()
end)
end
bind(UIS.InputBegan, function(i, gp)
if not gp and i.KeyCode == Enum.KeyCode.Delete then
local n = UIX.matikanSemua and UIX.matikanSemua() or 0
if n < 0 then
say("%d fitur dikembalikan", -n)
elseif n == 0 then
say("tidak ada fitur yang menyala")
else
say("%d fitur dimatikan, tekan Delete lagi dalam 4 detik"
.. " untuk mengembalikan", n)
end
end
if not gp and i.KeyCode == Enum.KeyCode.End then u() end
end)
do
local hp = hrp()
baseCF = hp and hp.CFrame or nil
end
task.spawn(function()
while alive do
local t = os.clock()
for _, j in ipairs(AUX.KERJA) do
if t >= j.due then
local ok, err = pcall(j.fn)
AUX.catat(j.nama, ok and nil or err)
j.due = os.clock() + j.irama
end
end
task.wait(0.03)
end
end)
warn(AUX.tr("[ArchHub] siap. C terbang, B sembunyikan panel, X atau End unload."))
