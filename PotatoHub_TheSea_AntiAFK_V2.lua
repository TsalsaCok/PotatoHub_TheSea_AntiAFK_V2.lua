-- Baris pembersih sesi sebelumnya. Dipagari 1 Januari 13:35: dulu getgenv
-- dipanggil telanjang di baris pertama, jadi executor yang tidak punya fungsi
-- itu membunuh seluruh script sebelum satu baris pun sempat jalan, dan yang
-- terlihat pengguna cuma panel yang tidak muncul.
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

-- Wadah tempat GUI ditempelkan. Dulu satu baris di empat tempat: gethui kalau
-- ada, kalau tidak CoreGui. Dua kelemahannya baru terlihat waktu panel tidak
-- muncul sama sekali di Delta, dilaporkan 1 Januari 13:33, padahal di executor
-- lain muncul.
--
--   1. gethui() dipanggil di luar pcall. Executor yang punya nama fungsinya
--      tapi melemparnya saat dipanggil membunuh seluruh script tepat di baris
--      itu, sebelum satu pun bagian panel lahir. Dan karena baris itu berdiri
--      di atas segalanya, tidak ada apa pun yang tersisa untuk dilihat.
--   2. Tidak ada cadangan PlayerGui. Di executor yang menolak menempelkan
--      ScreenGui ke CoreGui, CoreGui jalan buntu, dan panelnya memang tidak
--      akan pernah terlihat. PlayerGui hampir selalu boleh, karena ia milik
--      pemainnya sendiri, cuma ia ikut hilang saat karakter lahir ulang. Itu
--      sebabnya ia cadangan terakhir, bukan pilihan pertama.
--
-- Ketiganya sekarang dicoba berurutan, tiap percobaan dibungkus pcall, dan
-- keberhasilannya diperiksa dengan membaca Parent kembali, bukan dengan
-- menganggap pcall yang tidak melempar berarti berhasil. Yang berhasil dicatat,
-- jadi kartu Info bisa menyebutkan wadah mana yang dipakai.
local WADAH = { nama = "belum dicoba" }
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
    WADAH.nama = "gagal, " .. tostring(#calon) .. " calon dicoba"
    return nil
end

-- Nomor versi. Loader memakai ?v= os.time(), jadi tiap pemain selalu dapat
-- berkas terbaru tanpa menyadarinya. Tanpa nomor yang terlihat, laporan bug
-- tidak bisa dilacak ke berkas mana, dan pemain tidak punya tanda bahwa
-- script ini masih dirawat. Ditambahkan 1 Januari 08:55.
local VERSI = "2.3.0"
local UBAHAN = {
    "Panel dicoba ke gethui, CoreGui, lalu PlayerGui, masing-masing aman",
    "Baris judul dirapikan, tiga tindihan di dalamnya dibereskan",
    "Tiga kartu baru tidak lagi menimpa kartu di bawahnya",
}

local W  = Color3.fromRGB(255,255,255)
local G  = Color3.fromRGB(120,220,120)
local R  = Color3.fromRGB(255,90,90)
local GD = Color3.fromRGB(120,190,230)

local alive = true
local conns = {}
local function bind(sig, fn) local c = sig:Connect(fn); conns[#conns+1] = c; return c end

local S = { Chest=false, Fly=false, ESP=false, NoFog=false, NoShadow=false, AutoShot=false,
            ExploitWeapon=false, AutoHeal=false, AutoFish=false,
            AutoEat=false, Speed=false,
            PlayerESP=false, FishESP=false, ReefESP=false,
            AutoCollect=false,
            -- pilihan target ESP, diatur lewat dropdown Target ESP
            EspLoot=true, EspPeti=true, EspMakhluk=true, EspBoss=true,
            -- jenis barang yang dipungut Auto Collect, lewat dropdown Isi Collect
            ColAmmo=true, ColSenjata=true, ColBahan=true, ColArmor=true,
            ColLain=false, ColPrompt=true,
            ColArmorUp=true, ArenaESP=false,
            -- teka-teki dungeon Corrupt
            AutoCorrupt=false, CorruptESP=false,
            CorruptRun=false,
            AntiLag=false, BoostFPS=false, GalleonRun=false,
            -- Permintaan 31 Desember 09:52: Anti AFK hidup sejak script
            -- dijalankan, tidak perlu dinyalakan sendiri tiap sesi. Saklarnya
            -- tetap ada, jadi ia masih bisa dimatikan kalau perlu.
            AntiAFK=true,
            AutoSack=false, AutoScrap=false, AutoBakar=false,
            LadangGoo=false, NoClip=false }

-- Anti Lag. Permintaan 30 Desember 15:53: saat Auto Shot menyala, musuh terasa
-- berat. Beratnya datang dari tiga tempat, dan tidak satu pun dari jumlah
-- paketnya, jadi semuanya bisa dipangkas tanpa mengurangi damage:
--   1. daftar musuh dibangun ulang puluhan kali per detik oleh tiga loop,
--   2. tiap paket lahir di utas sekali pakai,
--   3. efek tembakan, suara, dan cahaya menumpuk di layar.
local ALAG = { el = nil, elT = 0, antre = {}, utas = 8, antreMaks = 80,
               jatuh = 0, suaraMaks = 6 }

-- Tombol pintas Fly didaftarkan di sini, di baris paling awal yang mungkin.
-- Dulu letaknya di kaki file, jadi satu baris yang jatuh saat dimuat membawa
-- serta tombol C dan B. Dilaporkan 30 Desember 16:00. Fitur Fly sendiri
-- membaca S.Fly, jadi saklar ini tidak perlu menunggu apa pun lahir.
bind(UIS.InputBegan, function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.C then S.Fly = not S.Fly end
    if i.KeyCode == Enum.KeyCode.V then S.NoClip = not S.NoClip end
end)

local RANGE      = 900     -- chest / ESP search radius
local SETTLE     = 0.45    -- pause after warping so the server sees us arrive
local ACT_WAIT   = 0.25
local O2_FLOOR   = 25      -- surface below this: chests can sit underwater
local FLY_SPEED  = 90      -- studs/sec, Shift doubles it
local WALK_SPEED = 16      -- WalkSpeed saat fitur Movement Speed menyala

-- ---------- character ----------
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

local function pivotOf(inst)
    local ok, p = pcall(function() return inst:GetPivot().Position end)
    return ok and p or nil
end

local function partOf(inst)
    if inst:IsA("BasePart") then return inst end
    return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
end

-- creatures and chests are named properly on the model; only loot spawns hide
-- behind an id, and their real name is the Item attribute
local function itemName(inst, kind)
    if kind == "creature" or kind == "chest" or kind == "boss"
        or kind == "player" or kind == "ikan" then
        return (inst.Name:gsub("_CLIENT$", ""))
    end
    local n = inst:GetAttribute("Item")
    if type(n) == "string" and n ~= "" then return n end
    local sackKind = inst:GetAttribute("Sack")
    if type(sackKind) == "string" and sackKind ~= "" then return sackKind end
    local p = partOf(inst)
    if p and not tonumber(p.Name) and p.Name ~= "HumanoidRootPart" then return p.Name end
    return inst.Name
end

-- ================= NETWORK =================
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

-- Sebagian aksi lewat RemoteEvent, bukan RemoteFunction, jadi tidak ada
-- balasannya. Terukur di rekaman 29 Desember 02:39: Eat dan Collect memakai
-- jalur ini, sedangkan Heal dan Cast memakai InvokeServer.
local function fire(name, ...)
    local n = network(); if not n then return false end
    return (pcall(function(...) n:FireServer(name, ...) end, ...))
end

-- ================= STATE =================
local stats = { chests=0, shots=0, kills=0, heals=0, casts=0, loot=0, eats=0 }
local mode, logLine = "idle", ""
-- Pesan dicatat beserta waktunya, supaya tampilannya bisa memudar sendiri.
-- Dulu baris ini tidak pernah kosong, jadi layar terasa terus mengoceh.
local function say(fmt, ...)
    local ok, s = pcall(string.format, fmt, ...)
    logLine = ok and s or tostring(fmt)
    stats.logT = os.clock()
end

-- Where you were standing the moment the script loaded. Never overwritten, so
-- Base TP always means the spot you started from.
local baseCF = nil
local function returnToBase()
    if not baseCF then return false end
    mode = "base tp"
    warp(baseCF)
    say("back at base %d, %d, %d",
        math.floor(baseCF.Position.X), math.floor(baseCF.Position.Y), math.floor(baseCF.Position.Z))
    return true
end

-- O2 only drains underwater, so surfacing is a straight Y push
local function o2Guard()
    local o2, hp = att("O2"), hrp()
    if not hp or type(o2) ~= "number" or o2 > O2_FLOOR then return false end
    mode = "surfacing"
    warp(CFrame.new(hp.Position + Vector3.new(0, 18, 0)))
    task.wait(0.6)
    return true
end

-- ================= CHESTS =================
local chestDone = {}

local function chestTargets()
    local hp = hrp(); if not hp then return {} end
    local out = {}
    local folder = Workspace:FindFirstChild("Chests")
    if not folder then return out end
    for _, c in ipairs(folder:GetChildren()) do
        if c:IsA("Model") and not chestDone[c] then
            local p = pivotOf(c)
            if p then
                local d = (p - hp.Position).Magnitude
                if d <= RANGE then out[#out+1] = { inst=c, pos=p, d=d } end
            end
        end
    end
    table.sort(out, function(a,b) return a.d < b.d end)
    return out
end

-- Dikoreksi 29 Desember 20:15, lihat catatan 31d. Yang benar-benar membuka
-- peti adalah picuan ProximityPrompt-nya, bukan paket OpenChest, yang ternyata
-- cuma pemeriksaan di sisi client. OpenChest dipertahankan sebagai cadangan
-- untuk peti yang memang tidak punya prompt.
local function openOne(t)
    warp(CFrame.new(t.pos + Vector3.new(0, 5, 0)))
    task.wait(SETTLE)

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

    chestDone[t.inst] = true
    if berhasil then
        stats.chests = stats.chests + 1
        say("opened %s", t.inst.Name)
        return true
    end
    return false
end

-- ================= FLY =================
-- BodyVelocity on the root aimed off the camera. Zero input hovers instead of
-- dropping you.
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

    local speed = FLY_SPEED * (UIS:IsKeyDown(Enum.KeyCode.LeftShift) and 2 or 1)
    flyBV.Velocity = (dir.Magnitude > 0) and (dir.Unit * speed) or Vector3.zero
    if flyGyro then flyGyro.CFrame = cf end
end)

-- Movement Speed. WalkSpeed dipatok ulang tiap heartbeat karena skrip game
-- menyetelnya kembali setiap kali keadaan pemain berubah, misalnya sesudah
-- makan atau sesudah masuk air. Begitu fitur dimatikan, nilai bawaan 16
-- dikembalikan sekali saja supaya script tidak terus melawan game.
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

-- No Clip. Permintaan 1 Januari 02:53. Semua bagian badan yang padat dibuat
-- tidak bertabrakan, jadi dinding, lambung kapal, dan pintu bisa dilewati.
--
-- Dipatok ulang berkala, bukan sekali saja, karena Roblox mengembalikan
-- CanCollide tiap kali keadaan Humanoid berubah, misalnya waktu melompat,
-- jatuh, atau berenang. Setengah detik sekali sudah cukup rapat dan jauh
-- lebih murah daripada menyapu seluruh badan tiap heartbeat.
--
-- Yang diubah dicatat, jadi waktu fiturnya dimatikan cuma bagian yang memang
-- tadinya padat yang dipadatkan lagi. Tanpa catatan itu, aksesori dan bagian
-- yang dari sananya memang tembus ikut jadi padat, dan badan tersangkut di
-- tempat yang sebelumnya aman.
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
    -- Badan baru berarti catatan lama tidak ada gunanya lagi.
    bind(LP.CharacterAdded, function()
        asli = {}
    end)
end

-- Keadaan isi tangan. Dideklarasikan di sini karena sudah dipakai handler
-- respawn di bawah, jauh sebelum pengawasnya sendiri dibuat.
local tanganManual = false  -- true kalau pemain sendiri yang mengatur isi tangan
local equipKita = 0         -- kapan terakhir script yang memegang sesuatu
local toolKita = nil        -- tool apa yang terakhir dipegang atas perintah script
local pantauTangan

-- a fresh character loses the movers, so rebuild them on respawn
bind(LP.CharacterAdded, function(c)
    task.wait(1)
    tanganManual = false
    pantauTangan(c)
    if alive and S.Fly then startFly() end
end)

-- ================= ESP =================
local ESP_MAX  = 300     -- dinaikkan, pemain dan boss tetap didahulukan
-- Gaya penanda badan: aura memakai Highlight, kotak memakai SelectionBox di
-- hitbox. Disimpan di tabel supaya bisa diubah dari panel yang dibuat belakangan.
local ESP_OPSI = { gaya = "aura" }
local ESP_TICK = 0.25    -- pemindaian target baru, bukan pembaruan posisi
local espBoard = nil
local espMarks = {}

local ESP_COLOR = {
    loot     = Color3.fromRGB(120, 200, 255),
    chest    = Color3.fromRGB(255, 205, 90),
    creature = Color3.fromRGB(255, 105, 105),
    player   = Color3.fromRGB(170, 160, 255),
    boss     = Color3.fromRGB(255, 160, 60),
    ikan     = Color3.fromRGB(110, 240, 190),
    terumbu  = Color3.fromRGB(255, 215, 120),
}

local function espClear()
    for inst, mark in pairs(espMarks) do
        pcall(function() if mark.hl then mark.hl:Destroy() end end)
        pcall(function() if mark.gui then mark.gui:Destroy() end end)
        pcall(function() if mark.box then mark.box:Destroy() end end)
        espMarks[inst] = nil
    end
end

local function espMark(inst, kind, dist)
    local mark = espMarks[inst]
    if not mark then
        local hl = Instance.new("Highlight")
        hl.FillColor = ESP_COLOR[kind]
        -- aura pemain dan boss dibuat lebih pekat daripada loot, supaya badannya
        -- benar-benar menyala dan kebaca dari ekor mata
        hl.FillTransparency = 0.25
        hl.OutlineColor = ESP_COLOR[kind]
        hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Adornee = inst
        hl.Parent = espBoard

        local gui = Instance.new("BillboardGui")
        gui.Size = UDim2.fromOffset(170, 36)
        gui.StudsOffset = Vector3.new(0, 2.6, 0)
        gui.AlwaysOnTop = true
        -- Tidak ada lagi batas jarak label. Permintaan 29 Desember: ESP harus
        -- tampil setiap saat, sejauh apa pun targetnya.
        gui.MaxDistance = math.huge
        gui.Adornee = partOf(inst)
        gui.Parent = espBoard

        -- Dua baris polos, keduanya rata tengah: nama lalu jaraknya. Tanpa
        -- kotak, tanpa garis tepi, cuma garis luar huruf supaya tetap terbaca
        -- di atas laut yang terang maupun langit putih.
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, 0, 0, 18)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 13
        lbl.TextColor3 = ESP_COLOR[kind]
        lbl.TextXAlignment = Enum.TextXAlignment.Center
        lbl.TextStrokeTransparency = 0
        lbl.Parent = gui

        local lbl2 = Instance.new("TextLabel")
        lbl2.Size = UDim2.new(1, 0, 0, 14)
        lbl2.Position = UDim2.fromOffset(0, 18)
        lbl2.BackgroundTransparency = 1
        lbl2.Font = Enum.Font.GothamBold
        lbl2.TextSize = 12
        lbl2.TextColor3 = ESP_COLOR[kind]
        lbl2.TextXAlignment = Enum.TextXAlignment.Center
        lbl2.TextStrokeTransparency = 0
        lbl2.Parent = gui

        mark = { hl = hl, gui = gui, lbl = lbl, lbl2 = lbl2, kind = kind }
        espMarks[inst] = mark
    elseif mark.kind ~= kind then
        -- makhluk bisa berganti peran, misalnya boss yang baru dikenali
        mark.kind = kind
        pcall(function()
            mark.hl.FillColor = ESP_COLOR[kind]
            mark.hl.OutlineColor = ESP_COLOR[kind]
            mark.lbl.TextColor3 = ESP_COLOR[kind]
            if mark.lbl2 then mark.lbl2.TextColor3 = ESP_COLOR[kind] end
        end)
    end
    -- Gaya badan: aura menyala, atau kotak hitbox yang lebih bersih dipandang.
    do
        local kotak = (ESP_OPSI.gaya == "kotak")
        if mark.hl then mark.hl.Enabled = not kotak end
        if kotak then
            if not mark.box or not mark.box.Parent then
                local bx = Instance.new("SelectionBox")
                bx.LineThickness = 0.06
                bx.SurfaceTransparency = 0.85
                bx.Parent = espBoard
                mark.box = bx
            end
            local sasaran = partOf(inst) or inst
            if mark.box.Adornee ~= sasaran then mark.box.Adornee = sasaran end
            mark.box.Color3 = ESP_COLOR[kind]
            mark.box.SurfaceColor3 = ESP_COLOR[kind]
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
        mark.lbl.Text = itemName(inst, kind)
        if mark.lbl2 then
            mark.lbl2.Text = string.format("[%d studs]%s", math.floor(dist), ekor)
        end
    end
    mark.seen = true
end

task.spawn(function()
    while alive do
        pcall(function()
            -- Player ESP punya saklar sendiri, jadi loop tetap jalan walau Item
            -- ESP mati. Kalau keduanya mati barulah penanda dibersihkan.
            if not (S.ESP or S.PlayerESP) then
                if next(espMarks) then espClear() end
                return
            end
            if not espBoard or not espBoard.Parent then
                espBoard = Instance.new("Folder")
                espBoard.Name = "PotatoESP"
                tempel(espBoard)
            end
            local hp = hrp(); if not hp then return end

            for _, mark in pairs(espMarks) do mark.seen = false end

            local pool = {}
            if S.ESP and S.EspLoot then
            for _, v in ipairs(CS:GetTagged("Interactable")) do
                if v.Parent then
                    local p = pivotOf(v)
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
                        local p = pivotOf(c)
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
                            local p = pivotOf(m)
                            if p then
                                local d = (p - hp.Position).Magnitude
                                -- boss dibedakan warnanya: namanya berawalan King,
                                -- berakhiran Boss, atau ada di daftar khusus
                                local jenis = "creature"
                                if string.sub(m.Name, 1, 4) == "King"
                                    or string.match(m.Name, "Boss$")
                                    or string.find(m.Name, "Rare", 1, true)
                                    or m:FindFirstChild("CrownUI", true)
                                    or m.Name == "Krampus" or m.Name == "Kraken"
                                    or m.Name == "Juggernaut" then
                                    jenis = "boss"
                                end
                                -- Makhluk dan boss tidak lagi dibatasi RANGE:
                                -- replikasi server sudah jadi batas alaminya.
                                local mau = (jenis == "boss") and S.EspBoss or S.EspMakhluk
                                if mau then pool[#pool+1] = { inst=m, kind=jenis, d=d } end
                            end
                        end
                    end
                end
            end

            -- Pemain lain. Karakternya Model di tingkat atas Workspace bertag
            -- Character, jadi cukup lewat objek Player, tidak perlu menyisir.
            if S.PlayerESP then
                for _, pl in ipairs(Players:GetPlayers()) do
                    if pl ~= LP and pl.Character then
                        local pp = pl.Character:FindFirstChild("HumanoidRootPart")
                            or partOf(pl.Character)
                        if pp then
                            local d = (pp.Position - hp.Position).Magnitude
                            pool[#pool+1] = { inst = pl.Character, kind = "player", d = d }
                        end
                    end
                end
            end

            -- Pemain dan boss selalu didahulukan, supaya tidak terbuang oleh
            -- batas ESP_MAX waktu loot di sekitar sedang banyak.
            local function pri(k)
                return (k == "player" or k == "boss") and 0 or 1
            end
            table.sort(pool, function(a, b)
                local pa, pb = pri(a.kind), pri(b.kind)
                if pa ~= pb then return pa < pb end
                return a.d < b.d
            end)
            -- Saat Anti Lag dan Auto Shot sama-sama menyala, penanda dibatasi
            -- dua belas yang terdekat saja. Urutannya sudah dari yang terdekat,
            -- jadi yang hilang memang yang paling jauh.
            local batasEsp = ESP_MAX
            if S.AntiLag and S.AutoShot then batasEsp = math.min(ESP_MAX, 12) end
            for i = 1, math.min(#pool, batasEsp) do
                espMark(pool[i].inst, pool[i].kind, pool[i].d)
            end

            -- Masa tenggang. Dulu penanda langsung dibuang begitu satu pindaian
            -- tidak melihatnya, lalu dibuat lagi di pindaian berikutnya, dan itu
            -- yang terlihat sebagai kedipan nyala mati nyala mati.
            for inst, mark in pairs(espMarks) do
                if mark.seen then mark.t = os.clock() end
                if (not inst.Parent) or (os.clock() - (mark.t or 0)) > 2 then
                    pcall(function() if mark.hl then mark.hl:Destroy() end end)
                    pcall(function() if mark.gui then mark.gui:Destroy() end end)
                    pcall(function() if mark.box then mark.box:Destroy() end end)
                    espMarks[inst] = nil
                end
            end
        end)
        task.wait((S.AntiLag and S.AutoShot) and 0.4 or ESP_TICK)
    end
end)

-- ================= PENCARI IKAN LANGKA =================
-- Terukur di rekaman 29 Desember 12:36: modul
-- ReplicatedStorage.Modules.Systems.CreatureClient menyimpan tabel ById berisi
-- SELURUH makhluk di server, satu entri per makhluk, dengan name, netId, model,
-- rootAttach, dan targetCF. Banyak entri punya posisi walau modelnya belum
-- diparent ke Workspace sama sekali, misalnya Seagull di 1802, 200, -2478. Jadi
-- tabel itu tahu posisi makhluk yang belum dirender, dan itu persis yang
-- dibutuhkan pencari ikan langka. Tidak perlu membeli Rare Fish Finder.
local IKAN = {
    board = nil, marks = {}, ping = {}, rare = {}, modul = nil, lbl = nil,
    mode = "langka",     -- langka | boss | semua
    range = 8000,
    pingPasang = false,
    ringkas = "finder mati",
}

-- Koreksi 29 Desember: daftar pertama memasukkan Shark dan Crab sebagai ikan,
-- padahal keduanya makhluk biasa yang berkeliaran di mana-mana, jadi mode
-- LANGKA jadi penuh hiu dan ikan langkanya tenggelam. Sekarang makhluk umum
-- dibuang lebih dulu, apa pun nama lainnya.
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

-- Ikan langka yang bisa ditarik rod. Diambil dari FishFacts dan BestiarySeen,
-- dikurangi yang ternyata makhluk umum.
IKAN.ikan = {
    Eel = true, Koi = true, Lobster = true, Redfish = true, ["Sea Bass"] = true,
    Squid = true, Swordfish = true, Tilapia = true, Tuna = true,
}

-- Nama di tabel tidak selalu sama dengan nama yang dipakai game di layar.
-- Terukur: penanda berbayar menyebut "King Orca", sedangkan model dan tabelnya
-- bernama KingKillerWhale.
IKAN.alias = {
    KingKillerWhale = "King Orca",
    KingTreasureCrab = "King Treasure Crab",
    KingSalamander = "King Salamander",
    KingShark = "King Shark",
    KingCrab = "King Crab",
}

-- Boss yang namanya tidak berawalan King dan tidak berakhiran Boss.
IKAN.bossEkstra = {
    Krampus = true, Kraken = true, Juggernaut = true, Greenbeard = true,
    GhostPirateCaptain = true, SquidBoss = true,
}

-- Terlihat di layar 29 Desember: ikan langka muncul bernama "Rare Redfish"
-- dengan mahkota di atasnya dan prompt Tangkap. Jadi ada dua penanda yang jauh
-- lebih bisa dipercaya daripada daftar nama: kata Rare di namanya, dan anak
-- CrownUI di modelnya. Model KingKillerWhale juga punya CrownUI, jadi mahkota
-- itu memang penanda resmi game untuk makhluk istimewa.
function IKAN.mahkota(inst)
    if typeof(inst) ~= "Instance" then return false end
    local ok, hasil = pcall(function()
        return inst:FindFirstChild("CrownUI", true) ~= nil
    end)
    return ok and hasil == true
end

function IKAN.peran(nama, inst)
    -- boss diperiksa lebih dulu, karena KingShark berawalan King sekaligus
    -- memuat kata Shark yang ada di daftar makhluk umum
    if string.sub(nama, 1, 4) == "King" or string.match(nama, "Boss$")
        or IKAN.bossEkstra[nama] then
        return "boss"
    end
    -- apa pun yang namanya memuat Rare langsung dihitung langka, tanpa melihat
    -- daftar, karena nama dasarnya bisa saja belum pernah saya rekam
    if string.find(nama, "Rare", 1, true) then return "ikan" end
    if IKAN.mahkota(inst) then return "ikan" end
    local dasar = (nama:gsub("^Rare%s*", ""))
    if IKAN.umum[dasar] then return "lain" end
    if IKAN.ikan[dasar] then return "ikan" end
    return "lain"
end

-- Modul dicari lewat jalur namanya dulu, baru lewat getgc kalau jalurnya
-- berubah. require pada ModuleScript yang sudah dipakai client mengembalikan
-- tabel yang sama, bukan salinan, jadi isinya ikut hidup.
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

-- Penanda berbayar tetap ditangkap kalau pemain memang membelinya: server
-- membalas dengan aksi PingTargetInWorld berisi pingType RareFish dan koordinat
-- ikannya. Argumen masih tersandi, jadi dibaca langsung dari teksnya.
-- Terukur 29 Desember 13:20: server mengirim aksi SetRareFishBossHealthbar
-- berisi id makhluk, nama tampilannya, dan HP maksimum, misalnya
-- ("ePkrDeFUQLCn0u8lLl+54g", "King Crab", 1500). Paket itu datang TANPA
-- pembelian apa pun, begitu ikan langkanya masuk jangkauan replikasi. Jadi
-- inilah penanda gratis yang dicari: id-nya tinggal dicocokkan dengan tabel
-- CreatureClient untuk dapat posisinya, dan namanya dipakai apa adanya. Ini
-- juga menutup lubang lama, yaitu ikan langka yang di tabel bernama generik
-- seperti Crab sehingga lolos dari daftar nama.
-- Penanda berbayar dibuang begitu ikannya selesai, mau ditangkap mau dibunuh.
-- Tiga jalan sekaligus, karena server tidak memberi satu paket yang pasti:
-- kata kunci di paket, turunnya attribute RareFishToFind, dan bukti di tempat
-- yaitu pemain sudah sampai di titiknya tapi tidak ada ikan langka lagi di sana.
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
    -- Jatah pencarian turun tiap kali satu ikan langka selesai. Itu tanda
    -- paling andal bahwa penandanya sudah tidak ada gunanya.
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

-- Tanpa argumen: bersihkan penanda ikan saja, penanda terumbu dibiarkan karena
-- dikendalikan toggle-nya sendiri. Dengan awalan: hanya yang berawalan itu.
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

-- Penanda ikan punya dua lapis: label melayang yang selalu ada walau modelnya
-- belum dirender, dan aura Highlight di badannya kalau modelnya memang sudah
-- berdiri di dunia. Jadi dari jauh kelihatan arahnya, dari dekat kelihatan
-- bentuknya.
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
    local warna = ESP_COLOR.ikan
    if peran == "boss" then warna = ESP_COLOR.boss
    elseif peran == "terumbu" then warna = ESP_COLOR.terumbu end
    mk.lbl.TextColor3 = warna
    mk.lbl.Text = nama
    if mk.lbl2 then
        mk.lbl2.TextColor3 = warna
        mk.lbl2.Text = string.format("[%d studs]", math.floor(d))
    end

    -- Kalau modelnya benar-benar ada di dunia, label ditempelkan ke part-nya
    -- supaya posisinya ikut bergerak tiap frame, bukan menunggu detak loop.
    if typeof(inst) == "Instance" and inst.Parent then
        local liveP = partOf(inst)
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

-- daftar hasil terakhir, dipakai tombol teleport dan kartu di panel
IKAN.hasil = {}

task.spawn(function()
    while alive do
        pcall(function()
            if not S.FishESP then
                if next(IKAN.marks) then IKAN.bersih() end
                IKAN.ringkas = "finder mati"
                return
            end
            if not IKAN.board or not IKAN.board.Parent then
                IKAN.board = Instance.new("Folder")
                IKAN.board.Name = "PotatoIkan"
                tempel(IKAN.board)
            end
            IKAN.pasangPing()
            local hp = hrp(); if not hp then return end
            -- hanya penanda ikan yang direset. Penanda terumbu punya loop
            -- sendiri, dan dulu kedua loop saling membuang penanda lawannya,
            -- itulah sumber kedipan nyala mati nyala mati.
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
                        -- id yang pernah diumumkan server sebagai ikan langka
                        -- selalu dianggap boss, apa pun nama di tabelnya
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
                                pos = pivotOf(e.model)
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

            -- Sapuan mahkota. Ikan langka di layar bernama "Rare Sea Bass"
            -- dengan mahkota di atasnya, tapi di tabel namanya bisa generik dan
            -- wadahnya belum tentu CreatureContainer. Jadi wadah yang masuk akal
            -- disisir langsung, mencari model yang punya CrownUI atau label yang
            -- memuat kata Rare. Wadah besar seperti pulau dan terrain dilewati
            -- supaya sapuan ini tetap murah.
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
                local p3 = pivotOf(m)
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

            -- Sapuan cadangan. Kalau ikan langka ternyata tidak ada di tabel
            -- CreatureClient, dia tetap ketemu lewat CreatureContainer, karena
            -- di sanalah modelnya berdiri saat sudah dirender.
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
                            local p2 = pivotOf(m)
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

            -- penanda berbayar ikut ditampilkan, dan dibuang sesudah 15 menit
            for i = #IKAN.ping, 1, -1 do
                local g = IKAN.ping[i]
                local dPing = (g.pos - hp.Position).Magnitude

                -- Sudah sampai di titiknya. Kalau tidak ada satu pun ikan langka
                -- atau boss dalam 250 studs dari titik itu selama 6 detik, berarti
                -- ikannya memang sudah tidak ada lagi di sana.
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
                IKAN.ringkas = mod and "tidak ada yang cocok dalam jangkauan"
                    or "tabel CreatureClient tidak ketemu"
            else
                local bits = {}
                for i = 1, math.min(#out, 6) do
                    bits[#bits+1] = string.format("  %s  %dm",
                        out[i].nama, math.floor(out[i].d))
                end
                IKAN.ringkas = string.format("%d terlihat\n%s", #out,
                    table.concat(bits, "\n"))
            end
        end)
        task.wait(0.3)
    end
end)

-- ================= ESP TERUMBU BAWAH AIR =================
-- Terukur dari rekaman zona: pusaran yang terlihat di permukaan itu penanda
-- terumbu bawah air. Game menandainya sendiri dengan tag SwimHalo, tepat tujuh
-- buah, dan ketujuhnya model di IslandContainer yang punya attribute
-- IslandType = Underwater. Pantauan 60 detik membuktikan model itu tidak pernah
-- dibuang streaming, jadi penandanya tetap akurat dari jarak berapa pun. Tidak
-- ada satu pun koordinat yang ditulis tangan di sini.
IKAN.reefRingkas = "esp terumbu mati"
IKAN.reefHasil = {}

task.spawn(function()
    while alive do
        pcall(function()
            if not S.ReefESP then
                if next(IKAN.marks) then IKAN.bersih("reef:") end
                IKAN.reefRingkas = "esp terumbu mati"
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

            -- tag dulu, attribute sebagai cadangan kalau tagnya diganti nama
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

            -- Kunci dibuat dari posisi, bukan dari urutan jarak. Dengan kunci
            -- berurut, "reef:1" berganti-ganti menunjuk terumbu yang berbeda
            -- setiap pemain bergerak, dan labelnya ikut lompat-lompat.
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
                IKAN.reefRingkas = "tidak ada terumbu yang terbaca"
            else
                local bits = {}
                for i = 1, math.min(#out, 5) do
                    bits[#bits+1] = string.format("  %s  %dm",
                        out[i].nama, math.floor(out[i].d))
                end
                IKAN.reefRingkas = string.format("%d terumbu\n%s", #out,
                    table.concat(bits, "\n"))
            end
        end)
        task.wait(0.5)
    end
end)

-- ================= NO FOG =================
-- Tidak cuma kabut Lighting. Di area badai salju, yang menutup pandangan
-- justru benda yang menempel di Camera: folder partikel salju dan
-- ColorCorrectionEffect cuaca. Keduanya baru dibuat saat masuk region, dan
-- Atmosphere-nya di-tween terus oleh game, jadi daftar sasaran disisir ulang
-- berkala dan nilainya dipasang ulang tiap frame.
local Lighting = game:GetService("Lighting")
local fogRestore

do
    local FOG_FAR = 1e6
    local SISIR = 2        -- detik antar sisir ulang sasaran
    local fogSaved = nil
    local objSaved = {}    -- [instance] = { nama medan = nilai asli }
    local guiSaved = {}    -- [instance] = Visible asli
    local dibersih = {}    -- ParticleEmitter yang sudah di-Clear
    local streamTold = false
    local nextSisir = 0

    -- nama yang menandai efek cuaca, dipakai untuk partikel dunia dan lapisan layar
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
        local medan = medanOf(o)
        if medan then ingat(o, medan) end
    end

    -- sisir semua tempat yang terbukti jadi sumber: Lighting, Terrain, Camera,
    -- lalu partikel cuaca di sekitar pemain dan lapisan layar putih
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

    -- Streaming adalah batas yang tidak bisa ditembus dari sisi klien, jadi cuma
    -- dilaporkan supaya jelas kalau pandangan jauh tetap kosong karena ini.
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
                -- Enabled=false hanya menghentikan partikel baru, yang sudah
                -- melayang tetap menutup layar sampai umurnya habis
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

    fogRestore = function()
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
            pcall(fogRestore)
        end
    end)
end

-- ================= NO SHADOW =================
-- Mematikan bayangan dan mengangkat cahaya ambient supaya sudut-sudut gelap
-- ikut terlihat. Yang diubah tetap hanya Lighting, jadi texture objek utuh:
-- permukaannya cuma jadi rata terang, bukan diganti warna polos.
local AMB_LIFT = Color3.fromRGB(150, 150, 150)
local shadowSaved = nil

local function shadowApply()
    if not shadowSaved then
        shadowSaved = {
            GlobalShadows          = Lighting.GlobalShadows,
            Ambient                = Lighting.Ambient,
            OutdoorAmbient         = Lighting.OutdoorAmbient,
            Brightness             = Lighting.Brightness,
            EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
        }
    end
    if Lighting.GlobalShadows then Lighting.GlobalShadows = false end
    if Lighting.Ambient ~= AMB_LIFT then Lighting.Ambient = AMB_LIFT end
    if Lighting.OutdoorAmbient ~= AMB_LIFT then Lighting.OutdoorAmbient = AMB_LIFT end
    if Lighting.Brightness < 2 then Lighting.Brightness = 2 end
    if Lighting.EnvironmentDiffuseScale < 1 then Lighting.EnvironmentDiffuseScale = 1 end
end

local function shadowRestore()
    if not shadowSaved then return end
    local old = shadowSaved
    shadowSaved = nil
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
            -- Pemiliknya tetap satu fungsi ini, supaya nilai aslinya tidak
            -- tersimpan dua kali oleh dua fitur yang berbeda.
            if S.NoShadow or (S.AntiLag and S.AutoShot) then
                wasOn = true
                shadowApply()
            elseif wasOn then
                wasOn = false
                shadowRestore()
            end
        end)
        task.wait(0.5)
    end
end)

-- ================= AUTO SHOT =================
-- Paketnya dibuat sama persis dengan tembakan manual:
--   Net:InvokeServer("ToolReplicator", "Gun", "Shoot", Handle, { CFrame })
-- Server yang raycast dan menentukan kena atau tidak, jadi di sini tidak ada
-- damage dan tidak ada nama target yang dikirim. Yang diatur cuma titik asal
-- dan arahnya.
local SHOOT_RANGE = 250     -- jarak maksimum pencarian musuh
local SHOOT_GAP   = 0.1     -- jeda antar siklus; tick server sekitar 0,1 detik
local AUTO_EQUIP  = false   -- kalau true, senjata di Backpack dipegang otomatis
local MAX_TARGETS = 1       -- berapa musuh ditembak dalam satu siklus
local SHOTS_PER   = 1       -- berapa paket dikirim ke tiap musuh per siklus
local SHOT_MODE   = "serbu" -- serbu | pintar | sapu
-- Preset rotasi dua senjata. Dua slot bebas diisi senjata apa saja lewat kartu
-- hasil pindai; senjata pamungkas tetap bekerja di luar preset, khusus untuk
-- menutup musuh sekarat. Disimpan sebagai nama, bukan acuan objek, supaya tetap
-- terbaca sesudah respawn atau sesudah senjata keluar masuk Backpack.
local ROTASI_GUN  = true    -- jatah dihitung per senjata, jadi senjata diganti
                            -- begitu penolakan beruntun mencapai ambang
local LAST_HIT    = true    -- musuh sekarat hanya boleh ditutup senjata pamungkas
local FINISH_NAMA = "Sniper"
local SNIPE_HP    = 0       -- persen HP penyerahan ke sniper, 0 berarti sekali tembak mati
local gunIdx      = 0       -- penunjuk rotasi senjata, berputar tiap siklus -- nama senjata pamungkas, dicocokkan sebagian
local dmgMaksLain = 0       -- damage terbesar yang pernah terukur dari senjata
                            -- non-pamungkas, dipakai menebak batas sekarat
local dmgPamungkas = 0      -- damage terbesar satu paket senjata pamungkas. Kalau
                            -- pasifnya memang menumpuk, angka ini naik terus
local killPamungkas = 0     -- musuh yang mati saat senjata pamungkas dipegang
local lajuOk = 0            -- paket lolos per detik, dari jendela laporan terakhir
local dmgAwal = nil         -- attribute Damage senjata pamungkas saat script mulai.
                            -- Terukur di dump 7: angka itu naik 1 tiap kali
                            -- senjata itu yang membunuh, jadi dia tumpukan pasif
                            -- yang sesungguhnya, bukan tebakan dari HP musuh.
local ROT_AMBANG  = 1       -- berapa penolakan beruntun sebelum senjata diganti.
                            -- 1 membuat aliran damage paling mulus, karena celah
                            -- sniper langsung ditambal senjata lain. Angka besar
                            -- membuat script bertahan di senjata ber-damage
                            -- tertinggi walau tersendat.
local DMG_EST     = 70      -- perkiraan damage per paket, dikoreksi sendiri
local AMMO_PATOK  = 999     -- stok peluru yang dipatok saat Exploit Weapon menyala
local rotasi      = 0       -- penggeser urutan target antar siklus

-- Hitungan untuk mengirim tanpa menunggu. Dulu tiap paket ditunggu 0,2 detik
-- untuk melihat HP turun, dan saat ditolak loop berhenti 0,35 detik. Itu yang
-- menahan laju kita di sekitar 6 paket per detik, padahal server meloloskan
-- sekitar 15. Sekarang penolakan diabaikan dan damage diukur terpisah.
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

-- senjata yang dipakai: yang di tangan dulu, baru Backpack kalau diizinkan
local function pickGun()
    local c = char(); if not c then return nil end
    local g = gunOf(c)
    if g then return g end
    if not AUTO_EQUIP then return nil end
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

-- Terbukti di dump keenam: sesudah sniper ditolak, memakai Handle senjata
-- lain tanpa equip tetap ditolak, tapi begitu senjata lain benar-benar
-- dipegang, tembakan langsung diterima. Jadi jatahnya milik senjata, bukan
-- pemain, dan damage yang dipakai server adalah damage senjata yang dipegang.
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

-- pegang senjata lain, kembalikan tool barunya
-- hindari: senjata yang tidak boleh dipilih, dipakai agar giliran menggerus
-- tidak jatuh ke senjata pamungkas
local function gantiGun(sekarang, hindari)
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

-- Pasif sniper menambah damage permanen tiap kali dia yang membunuh, dan
-- tumpukannya tidak berbatas. Jadi musuh yang sudah sekarat tidak boleh
-- disentuh senjata lain: sniper yang harus menutup.
local function finishGun()
    local list = daftarGun()
    local cari = string.lower(FINISH_NAMA)
    for _, t in ipairs(list) do
        if string.find(string.lower(t.Name), cari, 1, true) then return t end
    end
    return list[1]
end

-- damage per paket menurut attribute, dengan pengali global 0,78 dari dump 6
local function dmgOf(t)
    return (tonumber(t and t:GetAttribute("Damage")) or 0) * 0.78
end

-- Batas HP yang dianggap sekarat: cukup rendah untuk mati oleh satu paket
-- senjata lain. Diambil dari attribute Damage dengan margin dua kali, atau dari
-- damage terbesar yang pernah benar-benar terukur, mana yang lebih besar.
-- Margin itu perlu karena blunderbuss menembakkan beberapa pelet sekaligus.

-- Tiap kali script yang memegang sesuatu, waktunya dicatat. Perubahan isi
-- tangan yang terjadi di luar jendela waktu itu berarti pemain sendiri yang
-- melakukannya, dan sejak itu script tidak ikut campur lagi.
local function pakaiTool(t)
    if not t then return nil end
    if t.Parent == char() then return t end
    local h = hum(); if not h then return nil end
    equipKita, toolKita = os.clock(), t
    pcall(function() h:EquipTool(t) end)
    return t
end

-- Pengawas isi tangan. Kalau pemain memegang barang atau mengosongkan tangan
-- sendiri, misalnya untuk drag and drop, script diam sepenuhnya. Begitu pemain
-- memegang senjata lagi, semuanya kembali seperti biasa.
function pantauTangan(c)
    if not c then return end
    -- Patokannya identitas tool, bukan sekadar waktu. Saat bertarung rotasi
    -- mengganti senjata tiap siklus, jadi jendela waktu saja selalu terbuka dan
    -- aksi pemain ikut tertelan. Yang dianggap pekerjaan script hanya tool yang
    -- memang baru saja diperintahkan dipegang.
    bind(c.ChildAdded, function(t)
        if not t:IsA("Tool") then return end
        if t == toolKita and (os.clock() - equipKita) < 1 then return end
        local f = finishGun()
        tanganManual = not (f and t == f)
    end)
    bind(c.ChildRemoved, function(t)
        if not t:IsA("Tool") then return end
        -- Melepas tool tepat saat script mengganti senjata memang bagian dari
        -- pergantian itu, jadi hanya jendela sependek itu yang diabaikan.
        if (os.clock() - equipKita) < 0.15 then return end
        tanganManual = true
    end)
end

-- Tombol angka adalah tanda paling jelas bahwa pemain sendiri yang memilih
-- tool, dan tidak bisa kalah balapan dengan equip milik script.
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

local function gunBusy(tool)
    return tool:GetAttribute("Reloading") == true or tool:GetAttribute("Firing") == true
end

-- moncong: kalau tool punya Muzzle di dalam Handle, pakai itu, karena dari
-- situlah efek tembakan keluar
local function muzzlePos(tool)
    -- tool bisa nil kalau isi tangan berganti di tengah jalan, misalnya saat
    -- tahap drum menukar tas dan senjata. Dilaporkan 30 Desember 09:54.
    if not tool then return nil, nil end
    local h = tool:FindFirstChild("Handle"); if not h then return nil, nil end
    local m = h:FindFirstChild("Muzzle")
    if m then
        if m:IsA("Attachment") then return h, m.WorldPosition end
        if m:IsA("BasePart") then return h, m.Position end
    end
    return h, h.Position
end

-- Hitbox 5x6x5 membungkus seluruh badan, jadi paling mudah kena raycast server
local function aimPart(m)
    return m:FindFirstChild("Hitbox")
        or m:FindFirstChild("Root")
        or m:FindFirstChild("HumanoidRootPart")
        or m:FindFirstChild("Torso")
        or partOf(m)
end

-- HP sebuah makhluk, dari dua tempat yang berbeda. Terukur di dump 8: hanya 5
-- dari 27 penghuni CreatureContainer yang punya Humanoid. Burung, hiu, kepiting,
-- dan babi hutan menyimpan HP di anak bernama Health bertipe NumberValue, dengan
-- attribute Max sebagai HP penuhnya. Makhluk ber-Humanoid pun punya Health itu,
-- jadi Humanoid didahulukan dan NumberValue jadi cadangannya.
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

-- Daftar musuh hidup dalam jangkauan, diurutkan dari yang terdekat.
--
-- Tiap makhluk hadir dua kali di CreatureContainer: satu model logika yang
-- memegang Health dan sebuah Root tak terlihat sebagai kotak kena, dan satu
-- kembaran bernama <nama>_CLIENT yang cuma berisi mesh tampilan. Kembaran itu
-- dibuang kalau model logikanya ada di dekatnya, supaya satu makhluk tidak
-- ditembak dua kali dan jatah paket tidak terbuang.
-- Jarak dibandingkan dalam bentuk kuadrat. Akar kuadrat hanya dihitung untuk
-- musuh yang benar-benar lolos saringan jarak, bukan untuk tiap penghuni
-- CreatureContainer, dan itu puluhan akar kuadrat yang hilang tiap panggilan.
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

-- Satu daftar dipakai bersama. Loop tembak memanggil ini 50 kali per detik,
-- pengukur damage dan ESP punya loopnya sendiri, dan semuanya membangun daftar
-- yang sama. Dengan Anti Lag menyala daftarnya dihitung sekali tiap 0,08 detik
-- lalu dibagi. Musuh yang mati di sela itu tetap tersaring, karena tiap paket
-- masih memeriksa hidupkah() sendiri sebelum berangkat.
local function enemyList()
    if not S.AntiLag then return hitungMusuh() end
    local now = os.clock()
    if ALAG.el and (now - ALAG.elT) < 0.08 then return ALAG.el end
    ALAG.elT = now
    ALAG.el = hitungMusuh()
    return ALAG.el
end

-- Jumlah titik terbaik. Total damage per paket tetap, dibagi rata ke tiap
-- titik, jadi N terbaik adalah N terbesar yang masih membunuh N musuh
-- terlemah sekaligus: HP musuh ke-N <= total / N.
local function pilihTarget(list, paket)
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

    -- Pintar. Damage satu paket dibagi rata ke tiap titik, jadi kalau kita
    -- merencanakan P paket ke kelompok yang sama, tiap musuh menerima
    -- P * damage / N. Dari situ N terbaik adalah N terbesar yang membuat
    -- N musuh terlemah habis dalam P paket: HP musuh ke-N <= P * damage / N.
    local lemah = {}
    for _, e in ipairs(list) do lemah[#lemah+1] = e end
    table.sort(lemah, function(a, b) return a.hp < b.hp end)

    local jatah = DMG_EST * paket
    local terbaik = 1
    for n = 1, math.min(batas, #lemah) do
        if lemah[n].hp <= (jatah / n) then terbaik = n end
    end

    -- Kalau satu pun tidak bisa dihabiskan, pukul yang paling lemah saja.
    -- Itu cara tercepat mengurangi jumlah musuh yang menyerangmu.
    local out = {}
    for i = 1, terbaik do out[#out+1] = lemah[i].inst end
    return out, terbaik
end

local function nearestEnemy()
    local list = enemyList()
    local first = list[1]
    if not first then return nil end
    return first.inst, first.d
end

-- Satu paket, satu arah. Dipakai oleh loop maupun tombol tes.
--
-- AIM_MODE menentukan posisi CFrame yang dikirim, dan ini yang menentukan
-- musuh kena atau tidak:
--   "target"  : posisi CFrame ditaruh di titik kena, yaitu Hitbox musuh, dengan
--               arah dari moncong ke musuh. Server menerapkan damage di sekitar
--               posisi yang dikirim, jadi mode ini yang bisa kena dari jauh.
--   "moncong" : posisi CFrame ditaruh di moncong senjata. Ini mode awal yang
--               ternyata cuma kena kalau musuh kebetulan dekat dengan moncong.
local AIM_MODE = "target"

-- Satu paket bisa membawa banyak titik kena. Server memutar isinya dan
-- membagi total damage rata ke tiap titik, jadi satu paket bisa mengenai
-- beberapa musuh sekaligus asal HP mereka cukup rendah.
local function shootMany(tool, targets)
    local handle, from = muzzlePos(tool)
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

-- Balasan server untuk tiap paket, ini yang mengatur segalanya:
--   true atau kosong  -> diterima, damage masuk
--   false             -> ditolak, biasanya magasin habis
--   angka unix besar  -> senjata baru siap lagi pada waktu itu
-- Diukur di dump kelima: hanya `false` yang berarti ditolak. Balasan berupa
-- angka unix pun tetap menghasilkan damage, jadi itu bukan penolakan dan
-- bukan waktu reload.
local function bacaBalasan(res)
    if res == false then return "tolak" end
    return "terima"
end

-- sisa magasin dan stok peluru, dibaca dari attribute pemain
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

-- tombol tes: satu tembakan saja, lalu laporkan HP sebelum dan sesudah
local function testShot()
    local tool = pickGun()
    if not tool then return "pegang dulu senjata ber-IsGun" end
    if not network() then return "network tidak ketemu" end
    local target, d = nearestEnemy()
    if not target then return "tidak ada musuh dalam " .. SHOOT_RANGE .. " studs" end
    local before = hpOf(target) or 0
    local ok, res = shootAt(tool, target)
    if not ok then return "gagal kirim" end
    local jenis = bacaBalasan(res)
    stats.shots = stats.shots + 1
    if jenis == "tolak" then
        return string.format("DITOLAK server, magasin %s", (select(1, ammoInfo(tool))))
    end
    if type(res) == "string" then
        return string.format("server membalas %q, bukan konfirmasi kena", res)
    end
    task.wait(0.5)
    local after = (target.Parent and hpOf(target)) or 0
    if after < before then
        return string.format("KENA %s, HP %.1f -> %.1f (jarak %.0f)", target.Name, before, after, d)
    end
    return string.format("diterima tapi HP %s tidak turun (jarak %.0f)", target.Name, d)
end

-- Exploit Weapon: menghapus penanda Reloading dan Firing di tool yang dipegang
-- supaya loop tidak pernah menunggu. Attribute ini milik client, server punya
-- hitungannya sendiri, jadi ini menghilangkan jeda di sisi kita saja.
task.spawn(function()
    while alive do
        pcall(function()
            if not S.ExploitWeapon then return end
            local c = char(); if not c then return end

            -- Pola ini disalin dari rekaman Exploit Weapon script lain, 29
            -- Desember 02:06: mereka menulis Reloading=false, CanFire=true,
            -- Energy=100, dan stok peluru 999 berulang-ulang, dan nol paket
            -- dikirim ke server. Jadi yang dilepas adalah rem di sisi client,
            -- bukan peluru di sisi server.
            --
            -- SniperMag sengaja tidak disentuh. Dump 5 membuktikan server tidak
            -- membaca angka magasin milik client, dan script lain pun
            -- menghindarinya.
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
        task.wait(0.1)
    end
end)

-- ================= TEMBAK SAAT PEGANG =================
-- Permintaan 29 Desember: Auto Shot terasa pasif karena temponya milik pewaktu,
-- bukan milik tangan. Sekarang tiap kali senjata masuk ke tangan, sepersekian
-- detik kemudian satu paket langsung berangkat ke musuh terdekat. Lepas pegang
-- pegang lagi secara manual jadi terasa seperti memompa peluru satu per satu.
-- Pengaman: paling cepat sekali per 0,15 detik, supaya lajunya tetap mungkin
-- dilakukan manusia.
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

-- ================= AUTO HEAL, EAT, FISHING =================
-- Semuanya terukur dari rekaman, rinciannya di ALUR_HIDUP.md. Bentuk paketnya:
--
--   Heal    : RF:InvokeServer("ToolReplicator", "Bandage", "Heal")
--             Bandage wajib dipegang. Satu paket menyembuhkan 27 sampai 31 HP.
--   FishPoof: RF:InvokeServer("ToolReplicator", "Fishing Rod", "FishPoof", CFrame)
--             Ini yang mengeluarkan ikan. Cast cuma lemparan dan animasinya.
--   Grab    : RF:InvokeServer("ToolReplicator", "Harpoon", "Grab", model, posisi)
--             membalas id barang kalau diterima. Harpoon wajib dipegang.
--   Lepas   : RE:FireServer("GiveUpOwnership", part)
--   Eat     : RE:FireServer("Eat", "<id>")  tanpa syarat memegang apa pun.
--
-- Memasukkan barang ke bangunan tidak punya paket sendiri sama sekali.
-- Di rekaman, sebuah Propellor berakhir di Workspace.SpawnIsland.Grinder.
-- Grinding.1798506101 sebelum GiveUpOwnership, jadi server membaca posisi
-- barangnya. Artinya pengalihan dilakukan dengan memindahkan part-nya, bukan
-- dengan mengirim paket khusus.
-- Angka di sini dipatok, bukan lagi slider. Permintaan 29 Desember: panelnya
-- terlalu banyak setelan, jadi yang tersisa hanya yang benar-benar selera.
-- Jembatan antara fitur dungeon Corrupt dan GUI. Tidak bisa lewat UIX, karena
-- UIX baru lahir di bagian GUI, jauh di bawah blok-blok fitur. Menulis ke UIX
-- dari sini membuat scriptnya mati sebelum GUI-nya sempat dibuat, dan itulah
-- yang terjadi pada 30 Desember 05:17.
local DUNG = {}

local HID = {
    -- persen HP, di bawah ini Bandage dipakai. Diturunkan dari 90 ke 60 atas
    -- permintaan pengguna 30 Desember 11:56, dan sekarang bisa diatur sendiri
    -- lewat slider Ambang Heal di tab Survival.
    healAt   = 60,
    fishGap  = 0.7,     -- jeda antar lemparan
    fishRange = 2,      -- permintaan 29 Desember: umpan jatuh dekat pemain
    fishAcak = 0.2,     -- sebaran umpan, 0 sampai 1, dikali fishRange
    eatMode  = "ambang",-- ambang | brutal
    eatAt    = 80,      -- Food di bawah ini baru makan, untuk mode ambang
    eatRange = 300,     -- permintaan pengguna, batas terukur sebelumnya 60
    -- Dikoreksi 30 Desember 03:11. Pengguna mengukur sendiri: Collect hanya
    -- menyambut sekitar 10 studs, jadi server memang memeriksa jarak untuk
    -- barang, tidak seperti Eat yang jalan sampai 300. Bawaannya diturunkan
    -- ke 15 supaya dekat dengan batas aslinya tanpa terlalu mepet.
    colRange = 15,      -- jangkauan Auto Collect
    colArmorMin = "diamond",
    -- Level Boost FPS: ringan atau sedang. Permintaan 30 Desember 20:40.
    boostLevel = "sedang",
    -- Jangkauan sapuan tas, dan hasil ujinya. tasJauhOk bernilai nil selama
    -- belum pernah diuji, true kalau server menerima StoreItem dari jauh, dan
    -- false kalau ditolak. Sekali false, larian langsung memakai cara lama
    -- tanpa membuang waktu mencoba lagi.
    tasRange = 2000,
    tasJauhOk = nil,
    -- Tujuan jatuhan: mati, grinder, atau bonfire. Permintaan 31 Desember
    -- 05:36: barang yang keluar dari tas langsung diantar ke mesin, dan
    -- picunya jatuhan itu sendiri, siapa pun yang menjatuhkannya.
    antarKe = "mati",
    antarJauh = true,
    -- Golongan bahan yang disapu Auto Sack. Centang ganda, permintaan
    -- 31 Desember 04:08: pengguna ingin memilih kayu dan logam sekaligus.
    sackWood = true, sackMetal = true, sackGoo = true, sackFuel = false,
    corruptTahap = "1",   -- tahap awal Corrupt Jalur Penuh -- ambang armor: auto, wooden, bronze, iron, warrior, diamond
    airY     = 153.666, -- tinggi permukaan air, dipakai kalau tidak terdeteksi
}
local hidup = { lootDone = {}, eatBukan = {} }  -- lootDone dipakai barangDekat
local mouse = LP:GetMouse()

local function heldNamed(nama)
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

-- Barang di dunia berupa model di Workspace.DebrisField yang namanya id angka,
-- dan isinya satu atau beberapa part seperti Plank, ScrapMetal, atau Potato1.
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
    for _, w in ipairs({ Workspace:FindFirstChild("DebrisField"), Workspace }) do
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

-- Bangunan tujuan pengalihan. Bonfire ada di Workspace.SpawnIsland.Bonfire,
-- dan penggiling di Workspace.SpawnIsland.Grinder.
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

-- Alur Bring Items milik script Dimz, terukur dari rekaman 29 Desember 09:02.
-- Tiga paket per barang dan tidak butuh harpoon sama sekali:
--
--   InvokeServer("AttemptDrag", part)        membalas true, part jadi milik kita
--   <CFrame part diubah ke titik tujuan>     tidak ada paket, murni di client
--   FireServer("GiveUpOwnership", part, ~v0,0,0)
--
-- Jaraknya tidak dibatasi: barang sejauh 380 studs pun ikut berpindah.
local function antarKe(part, sasaran)
    if not (part and part.Parent and sasaran) then return false end
    local ok, boleh = invoke("AttemptDrag", part)
    if not (ok and boleh == true) then return false end
    pcall(function()
        part.CFrame = CFrame.new(sasaran)
        part.AssemblyLinearVelocity = Vector3.new()
    end)
    task.wait(0.05)
    fire("GiveUpOwnership", part, Vector3.new())
    return true
end

-- Auto Heal. Tool yang sedang dipegang dicatat dulu lalu dikembalikan, supaya
-- auto shot tidak kehilangan senjatanya gara-gara Bandage ikut terpegang.
task.spawn(function()
    while alive do
        pcall(function()
            if not S.AutoHeal then task.wait(0.4) return end
            if not network() then task.wait(1) return end
            local h = hum()
            if not h or h.Health <= 0 then task.wait(0.5) return end
            local persen = h.Health / math.max(h.MaxHealth, 1) * 100
            if persen > HID.healAt then task.wait(0.2) return end
            -- Penghalang tangan manual dicabut 30 Desember 11:55 atas
            -- permintaan pengguna: nyawa lebih penting daripada menjaga isi
            -- tangan. Alat yang tadi dipegang tetap dikembalikan sesudahnya,
            -- jadi drag and drop cuma terputus sebentar, tidak hilang.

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
            -- Dipukul beruntun sampai HP naik di atas ambang, bukan cuma dua
            -- paket lalu melepas Bandage dan mengambilnya lagi dari awal.
            -- Begitu lebih cepat saat damage masuk terus-menerus.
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

-- Tinggi permukaan air. Kalau ada part samudra di Workspace, permukaannya
-- dipakai, kalau tidak ada dipakai angka terukur dari rekaman.
local function airLevel()
    for _, n in ipairs({ "Ocean", "Water", "Sea", "WaterPlane" }) do
        local v = Workspace:FindFirstChild(n, true)
        if v and v:IsA("BasePart") then
            return v.Position.Y + v.Size.Y * 0.5
        end
    end
    return HID.airY
end

-- Auto Fishing, mengikuti DYHUB: Cast lalu FishPoof, berpasangan tiap putaran,
-- jadi lemparannya jalan sendiri selama Fishing Rod dipegang. Titik umpannya
-- mengikuti kursor tapi dipaksa ke permukaan air, dan digeser acak tiap
-- lemparan supaya tangkapannya tidak itu-itu saja.
task.spawn(function()
    while alive do
        pcall(function()
            if not S.AutoFish then task.wait(0.4) return end
            if not network() then task.wait(1) return end
            local hp = hrp(); if not hp then task.wait(0.5) return end

            if not heldNamed("Fishing Rod") then
                mode = "pegang Fishing Rod dulu"
                task.wait(0.5)
                return
            end

            local titik = mouse.Hit and mouse.Hit.Position or nil
            if not titik then
                local arah = hp.CFrame.LookVector
                titik = hp.Position + Vector3.new(arah.X, 0, arah.Z).Unit * 6
            end
            -- Semua titik yang terekam ada tepat di permukaan air, Y 153,666,
            -- sementara kursor biasanya mengenai rakit atau daratan. Jadi
            -- tingginya dipaksa ke permukaan air.
            titik = Vector3.new(titik.X, airLevel(), titik.Z)
            local beda = titik - hp.Position
            if beda.Magnitude > HID.fishRange then
                titik = hp.Position + beda.Unit * HID.fishRange
                beda = titik - hp.Position
            end

            -- Titik yang sama persis berulang kali tampaknya memberi jenis ikan
            -- yang itu-itu saja, jadi titiknya digeser acak sedikit tiap paket.
            -- Besar gesernya bisa diatur, dan nol berarti tepat di kursor.
            if HID.fishAcak > 0 then
                local r = HID.fishAcak * HID.fishRange
                titik = titik + Vector3.new(
                    (math.random() * 2 - 1) * r, 0, (math.random() * 2 - 1) * r)
            end

            -- DYHUB selalu mengirim Cast lebih dulu, lalu FishPoof sekitar 0,05
            -- detik kemudian, dan memang itu yang membuat lemparannya jalan
            -- sendiri tanpa pemain melempar. Penolakan Cast tidak berbalas
            -- false melainkan tanpa balasan sama sekali, jadi tidak ada gunanya
            -- menebak dari balasannya: Cast dikirim apa adanya tiap putaran.
            invoke("ToolReplicator", "Fishing Rod", "Cast")
            task.wait(0.05)
            -- Arah hadap CFrame milik DYHUB tidak mengikuti arah pemain, isinya
            -- arah mendatar yang berbeda-beda tiap lemparan, jadi ditiru begitu.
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

-- Auto Eat, mengikuti DYHUB: cukup satu paket, tanpa memegang apa pun dan
-- tanpa harpoon. AttemptDrag yang sempat terlihat di rekaman manual ternyata
-- dikirim oleh kode game sendiri saat pemain menyeret barang, bukan syarat
-- makan. Id-nya sama dengan nama model barang di Workspace.DebrisField.
--
-- Mana barang yang makanan dipelajari sambil jalan: kalau Food tidak naik, id
-- itu dicatat dan tidak dicoba lagi. Pelajaran hanya diambil saat Food masih di
-- bawah 99, karena saat penuh makanan betulan pun tidak menaikkan apa-apa.
task.spawn(function()
    while alive do
        pcall(function()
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


-- ================= AUTO COLLECT =================
-- Terukur dari PotatoSea_dump_collect2.txt, 29 Desember 18:39. Tombol E yang
-- muncul di kanan bawah layar itu BUKAN ProximityPrompt: dari 32 prompt di
-- sekitar pemain, semuanya GatePrompt milik pintu gerbang dengan maxJarak 10,
-- sedangkan ke-58 barang di DebrisField tercatat tanpa prompt sama sekali.
-- Jadi tombolnya UI buatan game, dan tidak ada gunanya memakai
-- fireproximityprompt untuk memungut barang.
--
-- Paket aslinya cuma satu, sebentuk dengan Eat:
--
--   RE:FireServer("Collect", "~s1798545104")
--
-- "1798545104" itu nama model barangnya di Workspace.DebrisField. AttemptDrag
-- dan GiveUpOwnership yang ikut terlihat di rekaman hanya muncul kalau
-- barangnya sempat diseret pemain. Empat kali di rekaman hanya Collect yang
-- keluar dan barangnya tetap terpungut, jadi satu paket itu memang cukup.
--
-- Peti beda sendiri dan tidak bisa ditiru dari jauh: OpenChest dikirim lewat
-- InvokeServer dengan Instance modelnya, dan balasannya false di jarak 277
-- maupun 350 studs. Jarak peti diperiksa server, jadi Auto Chests tetap harus
-- mendekat.
--
-- Jenis barang dibaca dari attribute-nya, bukan dari namanya, karena namanya
-- cuma angka. Urutan pembacaan penting: Pallet punya BonfireFuel sekaligus
-- Resource, dan yang dimaksud pengguna itu material, jadi Resource dibaca
-- lebih dulu daripada bahan bakar.
do
    local KOL = {
        amunisi  = "ColAmmo",
        senjata  = "ColSenjata",
        bahan    = "ColBahan",
        armor    = "ColArmor",
        lain     = "ColLain",
    }
    -- kata pada attribute Item yang menandai pelindung badan. Dipakai hanya
    -- kalau barangnya tidak punya Resource, supaya Metal Plate yang memang
    -- material tidak ikut terbaca sebagai armor.
    -- "armour" ejaan Inggris ikut masuk, dan itu bukan tambahan iseng: di game
    -- ini namanya memang Bronze Armour, bukan Bronze Armor. Tanpa ejaan ini
    -- tidak ada satu pun armor yang pernah terbaca sebagai armor.
    -- Terukur dari tangkapan layar 29 Desember 19:40: bagian bawah armor
    -- berdiri sebagai barang sendiri dan namanya tidak memuat kata armor sama
    -- sekali, melainkan "Kaki Berlian", yaitu Diamond Legs. Jadi daftar ini
    -- harus memuat nama bagian badan juga, dan ejaan Indonesia, karena nama
    -- yang terlihat pengguna sudah diterjemahkan.
    local KATA_ARMOR = {
        "armour", "armor", "vest", "kevlar", "shield",
        "legs", "leg", "pants", "greaves", "helmet", "helm",
        "kaki", "celana", "baju", "zirah", "perisai",
    }

    -- Terukur dari DATA ARMOR 29 Desember 19:17. Armor yang dipakai tidak
    -- menyimpan angka apa pun: Armor_Chest dan Armor_Legs di dalam karakter
    -- cuma punya attribute Consumable=true. Jadi tingkatnya dibaca dari nama,
    -- dan tangganya diambil dari GlossaryFound milik pemain, yang mencatat
    -- Wooden, Bronze, Iron, Warrior, dan Diamond Armour.
    -- Ejaan Indonesia ikut masuk karena nama barang yang sampai ke pemain
    -- sudah diterjemahkan, misalnya Diamond Legs jadi "Kaki Berlian".
    local TINGKAT = {
        wooden = 1, kayu = 1,
        bronze = 2, perunggu = 2,
        iron = 3, besi = 3,
        warrior = 4, prajurit = 4, ksatria = 4,
        diamond = 5, berlian = 5,
    }
    local URUT_TINGKAT = { "wooden", "bronze", "iron", "warrior", "diamond" }
    local SLOT_ARMOR = { "Armor_Chest", "Armor_Legs" }

    -- Terukur 29 Desember 19:22. Bagian dalam slot armor bernama polos:
    -- Chest, RightLeg, LeftLeg. Tidak ada tingkat di nama mana pun. Yang
    -- membedakan tingkat cuma MeshId dan warnanya, misalnya armor yang sedang
    -- dipakai memakai mesh 92826649878119 untuk dada dan 80420535157186 untuk
    -- kaki, keduanya berwarna 226, 147, 51.
    --
    -- Warna dan mesh itu tidak bisa ditebak dari luar, jadi tidak ditebak:
    -- dipelajari sambil jalan. Armor yang tergeletak membawa attribute Item,
    -- misalnya "Bronze Armour", jadi tingkatnya pasti, dan mesh serta warnanya
    -- bisa dicatat dari situ. Sekali satu tingkat pernah tergeletak di dekat
    -- pemain, armor tingkat itu yang menempel di badan langsung dikenali.
    -- Membaca ini sama sekali tidak mengirim apa pun ke server.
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

    -- Nama slotnya sendiri tidak menyebut tingkat, jadi isinya ikut disisir,
    -- lalu mesh dan warnanya dicocokkan dengan yang sudah dipelajari.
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

    -- Tingkat terendah di antara slot yang terpasang. Itu yang jadi
    -- pembanding, karena armor baru menggantikan slot yang paling lemah.
    -- Slot kosong berarti 0, apa pun lebih baik daripada tidak ada.
    -- Satu slot yang tidak terbaca membuat seluruh jawaban nil, dan nil
    -- berarti jangan ambil apa-apa.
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

    -- Tingkat armor pada barang yang tergeletak, dibaca dari attribute Item,
    -- misalnya Item = "Bronze Armour".
    local function tingkatBarang(m)
        local a = atribOf(m)
        if not a then return nil end
        return tingkatNama(tostring(a.Item or "")) or tingkatNama(m.Name)
    end

    -- Dua jalur yang beda artinya, dan bedanya penting.
    --
    -- Pilihan tetap, misalnya "diamond", berarti ambil yang tingkatnya SAMA
    -- ATAU LEBIH TINGGI. Jadi memilih diamond berarti hanya diamond yang
    -- terambil, bukan sesuatu di atas diamond yang memang tidak ada.
    --
    -- Pilihan "auto" berarti ambil yang LEBIH TINGGI dari yang menempel,
    -- karena mengambil yang sama persis tidak menambah apa-apa.
    local function ambangTetap()
        local pilih = HID.colArmorMin or "auto"
        if pilih == "auto" then return nil end
        return TINGKAT[pilih]
    end
    -- barang yang sudah dicoba tapi tidak hilang juga, biar tidak dikirimi
    -- paket terus-menerus. Dibersihkan tiap kali fiturnya dinyalakan ulang.
    local colGagal = {}
    local colNyala = false
    -- Armor itu langsung terpakai saat dipungut, tidak masuk simpanan, dan
    -- hanya satu yang bisa menempel. Jadi memungut armor yang lebih jelek
    -- sama saja dengan menurunkan pertahanan sendiri, dan itu tidak bisa
    -- dibatalkan. Dua pengaman di bawah ini lahir dari situ.
    --
    -- colArmorPakai: nilai armor terakhir yang dipungut sendiri. Dipakai
    -- sebagai pembanding kalau angka armor yang sedang menempel tidak bisa
    -- dibaca dari attribute mana pun. Sekali memungut, nilainya pasti tahu.
    local colArmorPakai = nil
    local colArmorPesan = false
    -- Berapa armor tiap tingkat yang sudah dipungut dalam nyawa ini. Slotnya
    -- dua, Armor_Chest dan Armor_Legs, jadi dua pungutan bertingkat sama masih
    -- masuk akal. Yang ketiga tidak: itu tanda armor yang baru saja terlepas
    -- sedang dipungut ulang, dan itulah putaran lepas pakai lepas pakai yang
    -- dilaporkan pengguna pada 29 Desember 19:35.
    local colArmorJml = {}

    local function jenisBarang(m)
        local ok, a = pcall(function() return m:GetAttributes() end)
        if not ok or type(a) ~= "table" then return nil end
        -- makanan selalu dilewati: itu wilayah Auto Eat, dan kalau dipungut
        -- malah hilang dari jangkauan makan.
        if a.Food ~= nil then return nil end
        local it = tostring(a.Item or "")
        local itl = string.lower(it)
        -- Armor dibaca PALING DULU, mendahului Resource. Terukur 29 Desember
        -- 19:35: armor ternyata juga membawa Resource, jadi dengan urutan lama
        -- armor terbaca sebagai material, lolos dari seluruh saringan tingkat,
        -- dan ikut terpungut begitu Material dinyalakan. Akibatnya armor yang
        -- lama terlepas, jatuh, lalu dipungut lagi, berputar tanpa henti.
        --
        -- Urutan ini aman sejak kata "plate" dibuang dari daftar, jadi Metal
        -- Plate yang memang material tidak ikut terbaca sebagai armor.
        if a.Armor ~= nil or a.Defense ~= nil or a.ArmorType ~= nil then
            return "armor"
        end
        for _, kata in ipairs(KATA_ARMOR) do
            if string.find(itl, kata, 1, true) then return "armor" end
        end
        -- Nama tingkat sendiri sudah menandakan armor, karena Wooden, Bronze,
        -- Iron, Warrior dan Diamond di game ini hanya dipakai untuk armor.
        -- Ini jaring terakhir kalau nama bagian badannya di luar daftar.
        if tingkatNama(itl) then return "armor" end
        -- Kategori Material dihapus atas permintaan pengguna 29 Desember
        -- 19:40. Barang ber-Resource, termasuk batu dan Pallet, dilewati.
        if a.Resource ~= nil then return nil end
        if a.AmmoType ~= nil then return "senjata" end
        if a.Fuel ~= nil or a.BonfireFuel ~= nil then return "bahan" end
        if a.Consumable ~= nil and string.find(it, "Ammo", 1, true) then
            return "amunisi"
        end
        if a.Item ~= nil then return "lain" end
        return nil
    end

    -- Barang yang benar-benar memunculkan tombol E saat didekati, misalnya
    -- batu tambang, tidak duduk di DebrisField dan tidak kena jalur Collect.
    -- Menyisir seluruh Workspace tiap detik mahal di game sebesar ini, jadi
    -- dipakai PromptShown: prompt baru terlihat kalau pemain sudah masuk
    -- jangkauannya, dan begitu muncul langsung dipicu. Jadi jaraknya pasti
    -- sah di mata server, beda dengan uji peti yang dibalas false dari 277
    -- studs. Pintu gerbang dikecualikan supaya tidak terbuka sendiri.
    local colPromptT = {}

    -- Prompt yang membuka menu, bukan yang memungut sesuatu. Dipicu otomatis,
    -- yang terjadi bukan keuntungan melainkan menu yang terbuka berulang kali
    -- tiap kali pemain lewat. Permintaan 30 Desember 01:09: meja kerajinan,
    -- toko Mukubu, dan toko aquarium dikecualikan. Dua bahasa sekaligus,
    -- karena nama yang sampai ke pemain diterjemahkan, seperti Kaki Berlian
    -- di bagian 30j.
    local PROMPT_TOLAK = {
        "craft", "kerajinan", "bench", "workbench", "meja",
        "shop", "toko", "store", "mukubu", "buy", "beli", "sell", "jual",
        "aquarium", "akuarium", "upgrade", "tingkatkan",
        -- Pintu masuk arena boss, permintaan 30 Desember 02:41. Terukur di
        -- dump boss: Frostfall Cavern.GrottoPortal dengan ActionText "Enter".
        -- Kalau dipicu otomatis, pemain tersedot masuk arena hanya karena
        -- lewat di dekat portalnya.
        "portal", "grotto", "enter", "masuk", "exit", "keluar", "leave",
        "teleport",
    }

    local function promptBoleh(p)
        if p.Name == "GatePrompt" then return false end
        -- Tombol warna di dungeon Corrupt. Prompt-nya tanpa ActionText, jadi
        -- tidak tersaring oleh daftar kata di bawah, dan kalau dipicu oleh
        -- tekan E di sekitar urutan Simon-nya langsung kacau. Permintaan
        -- 30 Desember 07:23. Jalurnya Puzzles.ConsolePuzzle<N>.Buttons.<n>,
        -- jadi cukup ditelusuri induknya beberapa tingkat ke atas.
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

    -- Mati berarti armornya lepas, jadi pembanding hasil pungutan sendiri
    -- tidak berlaku lagi dan harus dibaca ulang dari karakter yang baru.
    bind(LP.CharacterAdded, function()
        colArmorPakai = nil
        colArmorPesan = false
        colArmorJml = {}
    end)

    task.spawn(function()
        while alive do
            pcall(function()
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

                -- dihitung sekali per putaran, bukan per barang
                local minTetap = S.ColArmorUp and ambangTetap() or nil
                local pakaiKini = nil
                if S.ColArmorUp and not minTetap then
                    pakaiKini = armorTerendah()
                    -- Hasil pungutan sendiri lebih dipercaya daripada
                    -- pembacaan mesh, karena nilainya diketahui pasti.
                    if colArmorPakai and (not pakaiKini or colArmorPakai > pakaiKini) then
                        pakaiKini = colArmorPakai
                    end
                end

                local daftar = barangDekat(HID.colRange, function(m)
                    if colGagal[m.Name] == true then return false end
                    local j = jenisBarang(m)
                    if j == nil or S[KOL[j]] ~= true then return false end
                    if j == "armor" then
                        -- dipelajari lebih dulu, bahkan kalau armornya nanti
                        -- dilewati: yang tergeletak itulah satu-satunya sumber
                        -- yang menyebut tingkat sekaligus memperlihatkan mesh.
                        belajarArmor(m, tingkatBarang(m))
                    end
                    if j == "armor" and S.ColArmorUp then
                        local baru = tingkatBarang(m)
                        -- Tingkatnya tidak terbaca: dilewati, bukan diambil.
                        -- Mengambilnya berarti menukar armor yang menempel
                        -- dengan sesuatu yang tidak diketahui, dan itu tidak
                        -- bisa dibatalkan.
                        if not baru then
                            if not colArmorPesan then
                                colArmorPesan = true
                                say("armor dilewati, tingkat tidak terbaca")
                            end
                            return false
                        end
                        if (colArmorJml[baru] or 0) >= 2 then return false end
                        if minTetap then
                            -- sama atau lebih tinggi
                            if baru < minTetap then return false end
                        else
                            -- Tingkat yang menempel tidak terbaca juga berarti
                            -- jangan ambil. Pilih tingkatnya sendiri di
                            -- dropdown Armor Minimum.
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
                    -- Nilai armornya dihitung sebelum paket dikirim, karena
                    -- sesudah terpungut modelnya hilang dari Workspace dan
                    -- attribute-nya ikut hilang.
                    local jauh = (b.d or 0) > 15
                    local nilaiBaru = nil
                    if jenisBarang(b.m) == "armor" then
                        if armorAmbil then
                            -- cukup satu armor per putaran. Yang kedua ditimbang
                            -- ulang di putaran berikutnya, sesudah yang pertama
                            -- menempel dan jadi pembanding baru. Barang lain di
                            -- belakangnya tetap jalan, jadi continue bukan break.
                            continue
                        end
                        armorAmbil = true
                        nilaiBaru = tingkatBarang(b.m)
                    end
                    fire("Collect", nama)
                    n = n + 1
                    -- barang yang berhasil dipungut hilang dari Workspace, jadi
                    -- itu yang dipakai sebagai bukti, bukan balasan paket, yang
                    -- memang tidak ada di jalur RemoteEvent. Yang masih berdiri
                    -- dicatat sekali, dan baru dicoret kalau gagal dua kali.
                    --
                    -- Kegagalan di luar 15 studs tidak dihitung sama sekali.
                    -- Dulu dihitung, dan akibatnya fatal: barang yang kebetulan
                    -- terlihat dari jauh langsung masuk daftar coret, lalu saat
                    -- pemain benar-benar berdiri di sebelahnya barang itu sudah
                    -- tidak pernah dicoba lagi.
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
                -- Jangkauannya sekarang pendek, jadi barang baru masuk
                -- jangkauan sambil pemain berjalan. Putarannya dipercepat
                -- supaya tidak ada jeda terasa saat melewati barang.
                task.wait(n > 0 and 0.15 or 0.25)
            end)
            task.wait(0.05)
        end
    end)
end



-- ================= ESP ARENA BOSS NATAL =================
-- Terukur dari PotatoSea_dump_boss.txt, 30 Desember 01:50. Tiap arena boss
-- berdiri sebagai Model di Workspace.ChristmasArenas, dan attribute-nya sudah
-- menjawab hampir semuanya sendiri:
--
--   WinterRoom     = "Frostfall Cavern"     nama yang dipakai game
--   Solved         = false                  keadaan teka-tekinya
--   ArenaSite      = "ArenaSite_08"
--   ArenaFootprint = Vector3                ukuran kasar arenanya
--
-- Solved itu yang paling berharga: keadaan teka-teki terbaca langsung dari
-- client, jadi penandanya tidak perlu menebak apa pun.
--
-- Bahan teka-tekinya punya penanda sendiri, ChristmasArenaItem = true, yang
-- membedakannya dari loot biasa di DebrisField. Contohnya Star Bundle, yang
-- bertag CantStore karena memang tidak bisa dimasukkan ke simpanan.
--
-- Tidak ada tag khusus boss di game ini. Dari 106 tag yang terdaftar tidak
-- satu pun menyinggung Natal, jadi pintu masuknya memang folder dan attribute.
do
    local AR_WARNA = {
        belum   = Color3.fromRGB(255, 170,  70),
        selesai = Color3.fromRGB(120, 230, 140),
        bahan   = Color3.fromRGB(150, 210, 255),
    }
    local arTanda = {}
    -- Dikoreksi 30 Desember 02:19. Attribute Solved ternyata tidak diperbarui
    -- ke client: pengguna sudah menyelesaikan teka-tekinya dan mengalahkan
    -- bossnya, labelnya tetap "belum". Jadi Solved hanya dipercaya kalau
    -- bernilai true, dan false tidak lagi diartikan apa-apa.
    --
    -- Gantinya dihitung apa yang masih tersisa, dan itu memang terlihat dari
    -- client: prompt teka-teki yang masih berdiri di dalam arena, dan bahan
    -- ber-ChristmasArenaItem yang masih tergeletak di dekatnya. Nol berarti
    -- tidak ada lagi yang harus dikerjakan.
    --
    -- Menyisir isi bangunan sebesar arena itu mahal, jadi hitungannya
    -- disegarkan paling cepat tiap 2 detik dan disimpan di sini.
    local arHitung = {}

    -- Prompt yang bukan bagian teka-teki, melainkan pintu masuknya.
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
            local part = partOf(inst)
            if not part then return end
            local gui = Instance.new("BillboardGui")
            gui.Size = UDim2.fromOffset(220, 36)
            gui.StudsOffset = Vector3.new(0, 3, 0)
            gui.AlwaysOnTop = true
            gui.MaxDistance = math.huge
            gui.Adornee = part
            gui.Parent = espBoard

            -- Dua baris polos rata tengah, sama seperti ESP yang lain.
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
            pcall(function()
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
                            local pos = pivotOf(a)
                            if pos then arena[#arena+1] = { a = a, pos = pos } end
                        end
                    end
                end

                -- Bahan teka-teki yang masih tergeletak, misalnya Star Bundle.
                -- Sekalian dihitung milik arena mana, supaya labelnya bisa
                -- menyebut berapa yang tersisa.
                local bahanArena = {}
                for _, v in ipairs(CS:GetTagged("Interactable")) do
                    if v:IsDescendantOf(Workspace)
                        and v:GetAttribute("ChristmasArenaItem") == true then
                        local pos = pivotOf(v)
                        if pos then
                            local d = (pos - hp.Position).Magnitude
                            if d <= 1500 then
                                arPasang(v,
                                    tostring(v:GetAttribute("Item") or v.Name),
                                    string.format("[%d studs]", math.floor(d)),
                                    AR_WARNA.bahan)
                            end
                            -- dimiliki arena terdekat dalam 500 studs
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

                -- Masa tenggang 2 detik, supaya satu pindaian yang meleset
                -- tidak langsung memadamkan penandanya.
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


-- ================= AUTO CORRUPT =================
-- Terukur dari PotatoSea_dump_corrupt2.txt, 30 Desember 04:24. Isi dungeonnya
-- ada di Workspace.IslandContainer.CorruptDungeon, dan ketiga teka-tekinya
-- sudah terbaca seluruhnya dari client:
--
--   Teka-teki warna. ConsolePuzzle1..3, masing-masing punya Buttons.1..4 dan
--   Screen.SurfaceGui.Menu berisi empat Frame bernama 1 sampai 4 dengan warna
--   tetap: 1 merah, 2 kuning, 3 hijau, 4 biru. Nomor sel sama dengan nomor
--   tombol. Peragaan urutan dibaca dari BackgroundTransparency, menganggur
--   0,90 dan menyala 0,00 selama sekitar 0,65 detik. Keempat sel menyala
--   bersamaan sebagai penanda babak selesai.
--
--   Tidak ada paket sama sekali untuk menekan tombolnya. Sepanjang 600 detik
--   rekaman, paket yang keluar hanya Collect, AttemptDrag, GiveUpOwnership,
--   Eat, OpenChest, DropItem, StoreItem, dan dua paket toko. Jadi tombolnya
--   murni ProximityPrompt yang Triggered-nya ditangkap server sendiri, dan
--   satu-satunya jalan adalah fireproximityprompt.
--
--   Teka-teki peti. ChestPuzzle1.Chests berisi 17 CorruptedChest, dan yang
--   berisi baterai punya attribute ItemDrop = "Battery". Jadi jawabannya sudah
--   tertulis di client sebelum petinya dibuka.
--
--   Teka-teki berat. WeightPuzzle punya Light Crate (Weight = 1, biru), Mid
--   Crate (Weight = 10, hijau), dan Heavy Crate (Weight = 50, merah), dengan
--   Display.SurfaceGui.Required dan .Current bertuliskan "N kg".
--
-- Yang dikerjakan di sini hanya teka-teki warna, karena hanya itu yang bisa
-- dijalankan tanpa menyeret benda. Peti dan berat ditandai dan dihitung, lalu
-- diserahkan ke pemain, sebab menyeret crate harus lewat AttemptDrag dengan
-- fisika yang dipegang client dan itu mudah sekali gagal di tengah jalan.
do
    local KOR_WARNA = {
        [1] = Color3.fromRGB(255,  70,  70),
        [2] = Color3.fromRGB(255, 225,  60),
        [3] = Color3.fromRGB( 90, 255, 120),
        [4] = Color3.fromRGB( 90, 150, 255),
    }
    local KOR_NAMA = { [1] = "merah", [2] = "kuning", [3] = "hijau", [4] = "biru" }

    -- Satu catatan per konsol. nyala menyimpan keadaan tiap sel pada cicipan
    -- sebelumnya, supaya yang dikenali adalah tepi naiknya saja, bukan selama
    -- selnya menyala.
    local korKonsol = {}
    local korTanda = {}
    local korPesan = ""

    -- Papan baca untuk panel. Pemecahnya bekerja jauh dari pandangan
    -- pemain, jadi apa yang dibacanya dan sudah berapa tombol ditekan
    -- harus kelihatan, seperti permintaan 30 Desember 19:15.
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

    -- Laporan 31 Desember 09:46: peragaan tetap macet walaupun penjaga
    -- waktunya sudah menekan, dan pengguna menduga promptnya terhalang
    -- dinding. Dugaan itu benar, dan ia juga menjelaskan kegagalan di 09:31:
    -- ProximityPrompt bawaannya menuntut garis pandang, jadi tombol yang
    -- tidak terlihat dari kamera tidak bisa dipicu sama sekali. Kamera
    -- peragaan yang dipasang di 09:13 justru membuat syarat itu gagal terus,
    -- karena tombolnya jadi berada di belakang kamera.
    --
    -- Syarat itu dimatikan di sini. Ia sifat di sisi klien, jadi mengubahnya
    -- tidak mengirim apa pun ke server, dan sesudah itu tekanan tidak lagi
    -- bergantung pada ke mana kamera menghadap.
    local function korLihat(pr)
        if not pr then return nil end
        pcall(function()
            if pr.RequiresLineOfSight then pr.RequiresLineOfSight = false end
        end)
        return pr
    end

    -- Temuan 31 Desember 15:40, dari rekaman dump_peragaan di ConsolePuzzle3.
    -- Ini penemuan terpenting soal teka-teki ini sejauh ini.
    --
    -- Game sendiri memberi tahu kapan giliran menekan. Keempat prompt tombol
    -- dimatikan selama peragaan berjalan, dan dinyalakan serentak begitu
    -- peragaannya habis. Di rekaman: menyala di 0,62, pemain menekan di 2,52,
    -- lalu dimatikan lagi di 2,97 berbarengan dengan pengumuman hijau.
    -- Menyala lagi di 6,77 sesudah peragaan babak berikutnya selesai.
    --
    -- Jadi tidak perlu menebak kapan peragaan selesai lewat lamanya sunyi.
    -- Tandanya tegas, datang dari game, dan tidak bisa salah.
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

    -- Menekan urutan yang sudah dibaca, satu tombol satu tekanan, lalu
    -- menunggu umpan baliknya. Terukur di dump_console 30 Desember 18:44:
    -- tiap tombol yang benar-benar tertekan membuat kotaknya di layar
    -- berkedip pendek, 0,05 sampai 0,15 detik. Jadi tekanan yang hilang
    -- karena jarak atau lag bisa dikenali, dan diulang sekali.
    local function korTekan(p, urut)
        -- Jeda antar tekanan menyesuaikan panjang urutannya. Pengguna minta
        -- dilambatkan jadi 0,7 detik pada 31 Desember 16:14, dan setengah
        -- jam kemudian melapor urutan panjang gagal di tekanan keenam
        -- sampai kedelapan, selalu di posisi itu dan bukan di tombol
        -- tertentu. Pola seperti itu artinya batas waktu, bukan salah baca:
        -- sembilan tekanan berjarak 0,7 detik makan 6,3 detik, sedangkan
        -- jendela masukannya tampaknya tertutup di sekitar detik lima.
        --
        -- Jadi seluruh urutan dipaksa selesai dalam 3,5 detik. Urutan pendek
        -- tetap 0,7 detik seperti yang diminta, urutan sembilan warna turun
        -- sendiri ke 0,39 detik. Pagar bawahnya 0,18 detik supaya tekanannya
        -- tidak menumpuk.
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
            -- Tombolnya dimatikan game begitu urutannya dianggap lengkap.
            -- Kalau itu terjadi sebelum daftar kita habis, meneruskan
            -- menekan cuma menumpuk tekanan yang tidak dihitung, jadi
            -- berhenti di sini.
            if not korGiliran(p) then return true end
        end
        return true
    end

    -- Pembaca peragaan. Dulu keadaan layar diintip tiap 0,06 detik, dan satu
    -- sendatan klien saja membuat satu warna hilang tanpa ketahuan. Sekarang
    -- tiap kotak dipasangi pendengar perubahan, jadi tiap nyala pasti sampai.
    --
    -- Dua hal lain yang terbaca di dump_console dan dipakai di sini:
    --   Nyala peragaan 0,44 sampai 0,69 detik, nyala umpan balik tekanan
    --   cuma 0,05 sampai 0,19 detik. Jadi tekanan sendiri tidak lagi
    --   mencemari bacaan, dan pembekuan bacaan yang dulu bisa dibuang.
    --
    --   Hasil tiap babak diumumkan: keempat kotak berkedip serempak dengan
    --   satu warna, hijau murni berarti benar dan merah berarti salah. Kotak
    --   nomor 2 yang dibaca, karena warna aslinya kuning, jadi berubah jadi
    --   merah maupun hijau sama-sama berarti pengumuman.
    --
    -- Rekaman 30 Desember 19:08 menunjukkan lama nyala saja tidak cukup.
    -- Kedipan di tengah pengumuman itu sendiri berlangsung 0,59 detik, jadi
    -- ikut lolos ambang 0,32 dan masuk ke bacaan sebagai sampah. Dua
    -- pembeda lain yang terbaca jelas di rekaman yang sama dipakai sekarang:
    --   Peragaan menyalakan satu kotak saja pada satu saat. Pengumuman
    --   menyalakan keempatnya dalam cap waktu yang sama persis.
    --   Peragaan memakai warna asli kotaknya, yang tersimpan di atribut
    --   OGColor. Pengumuman mewarnai keempatnya merah atau hijau.
    local function korDengar(p)
        local k = korKonsol[p]
        if not k then
            k = { umpan = { 0, 0, 0, 0 }, urut = {}, benar = {}, akhir = 0,
                  sibuk = false, dengar = false, kirim = nil,
                  umum = false, umumAt = 0, hidup = os.clock(),
                  tebak = 0 }
            korKonsol[p] = k
        end
        if k.dengar then return k end
        local menu = korMenu(p)
        if not menu then return k end

        for n = 1, 4 do
            local sel = menu:FindFirstChild(tostring(n))
            if sel and sel:IsA("GuiObject") then
                bind(sel:GetPropertyChangedSignal("BackgroundTransparency"), function()
                    -- Hanya tepi naiknya yang dipakai, dan tanpa mengukur
                    -- lama nyala sama sekali. Permintaan 30 Desember 20:10:
                    -- warna kadang terlewat atau tidak terbaca. Sebabnya
                    -- cap waktu di sini diambil saat penangan sinyal kita
                    -- jalan, bukan saat perubahannya terjadi di game. Waktu
                    -- klien tersendat, sinyal yang mengantre dijalankan
                    -- beruntun dalam satu frame, jadi nyala dan padam yang
                    -- aslinya berjarak 0,6 detik terbaca cuma beberapa
                    -- milidetik, lalu langkahnya dibuang sebagai kedipan
                    -- tekanan. Sekarang penggolongannya tidak memakai waktu.
                    if sel.BackgroundTransparency > 0.2 then return end
                    local kini = os.clock()

                    -- Pengumuman hasil babak. Awal dan akhirnya punya sinyal
                    -- sendiri, yaitu warna kotak nomor 2, jadi selama
                    -- pengumuman berlangsung semua nyala diabaikan. Empat
                    -- detik dipasang sebagai jaring pengaman, kalau-kalau
                    -- sinyal penutupnya hilang.
                    if k.umum then
                        if (kini - (k.umumAt or 0)) <= 4 then return end
                        k.umum = false
                    end

                    -- Nyala hanya dihitung sebagai peragaan kalau tombolnya
                    -- sedang mati. Kalau tombolnya hidup, berarti ini giliran
                    -- menekan, dan nyala yang muncul adalah umpan balik
                    -- tekanan, bukan langkah peragaan.
                    --
                    -- Di rekaman 31 Desember 15:40 keduanya memang kembar:
                    -- sama-sama tembus 0,00 lalu balik ke 0,90. Bedanya cuma
                    -- lamanya, 0,10 detik untuk tekanan dan 0,60 detik untuk
                    -- peragaan, dan mengukur lama itu rapuh waktu klien
                    -- tersendat. Keadaan tombol tidak rapuh.
                    if korGiliran(p) then
                        k.umpan[n] = (k.umpan[n] or 0) + 1
                        return
                    end

                    -- Jaring pengaman kedua, kalau sinyal warna kotak nomor
                    -- 2 tidak sempat datang: peragaan selalu memakai warna
                    -- asli kotaknya, pengumuman mewarnai semuanya merah atau
                    -- hijau. Ambangnya longgar supaya nyala yang sah tidak
                    -- ikut terbuang.
                    local og = sel:GetAttribute("OGColor")
                    if typeof(og) == "Color3" then
                        local c = sel.BackgroundColor3
                        local beda = math.abs(c.R - og.R) + math.abs(c.G - og.G)
                            + math.abs(c.B - og.B)
                        if beda > 0.25 then return end
                    end

                    -- Sisanya pasti langkah peragaan, berapa pun lamanya.
                    k.urut[#k.urut+1] = n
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
                            -- Warna aslinya kembali, berarti pengumuman
                            -- sudah lewat dan babak baru siap dibaca.
                            k.umum = false
                            return
                        end
                        -- Pengumuman dimulai. Selama ini berlangsung semua
                        -- nyala diabaikan, dan bacaan yang tersisa dibuang.
                        k.umum = true
                        k.umumAt = os.clock()
                        k.urut = {}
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

    -- Memutuskan kapan menekan. Dipanggil dari putaran utama, tapi bacaannya
    -- sendiri tidak lagi bergantung pada seberapa sering ini dipanggil.
    -- Disederhanakan 31 Desember 14:56 atas permintaan pengguna: tidak perlu
    -- ketat-ketat. Semua aturan tambahan yang menumpuk sepanjang hari ini
    -- dicabut, yaitu hitungan panjang yang harus, pemeriksaan awalan terhadap
    -- urutan yang sudah terbukti, aturan bacaan pendek yang diulang tiga
    -- kali, dan penebakan warna ekor.
    --
    -- Yang tersisa satu kalimat: baca peragaannya, lalu tekan apa yang
    -- terbaca. Kalau bacaannya meleset, babaknya dinyatakan salah oleh game
    -- dan diulang dari awal, dan itu memang cara teka-teki ini bekerja. Lebih
    -- baik mengulang satu babak daripada membeku karena aturan kita sendiri,
    -- yang persis terjadi di bagian 90 dan 103.
    local function korPeriksa(p)
        local k = korDengar(p)
        if k.sibuk or #k.urut == 0 then return end

        -- Menunggu giliran, bukan menunggu sunyi. Tombol yang dinyalakan
        -- game adalah tanda peragaannya sudah habis, dan itu jauh lebih
        -- tegas daripada mengukur berapa lama tidak ada nyala baru.
        if not korGiliran(p) then return end

        local urut = k.urut
        k.urut = {}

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

    -- Pemancing peragaan macet. Laporan 31 Desember 09:31: di peragaan 3
    -- script berhenti total tanpa menekan apa pun, dan baru jalan lagi
    -- sesudah pengguna menekan tombol asal dengan tangan.
    --
    -- Sebabnya saling menunggu. Kalau satu warna terlewat, bacaan yang kurang
    -- dibuang dan pembacanya menunggu peragaan diulang. Tapi peragaan di game
    -- ini tidak mengulang sendiri, ia mengulang kalau pemain menekan tombol.
    -- Jadi script menunggu peragaan, game menunggu tekanan, dan tidak ada
    -- yang bergerak.
    --
    -- Jalan keluarnya persis seperti yang dikerjakan pengguna dengan tangan:
    -- tekan satu tombol dengan sengaja supaya peragaannya diulang. Tekanan
    -- itu memang salah, tapi salah di situ tidak merugikan, karena babaknya
    -- memang sedang macet dan satu-satunya jalan keluar adalah mengulang.
    local KOR_DIAM = 14

    task.spawn(function()
        while alive do
            task.wait(1)
            -- Laporan 31 Desember 11:01: sesudah boss tumbang dan pemain
            -- kembali ke base, kartu ini berbunyi "menunggu pengumuman, diam
            -- 12 detik" berulang kali, padahal tidak ada teka-teki apa pun
            -- lagi.
            --
            -- Sebabnya konsol hantu. Saat dungeonnya dibuang, yang dilepas
            -- cuma model dungeonnya, jadi konsol di dalamnya tetap punya
            -- induk dan syarat pk.Parent masih lolos. Pemancing ini lalu
            -- terus menghitung diam pada konsol yang sudah tidak ada di
            -- dunia. Berbahaya juga, karena lewat 14 detik ia akan menarik
            -- pemain ke posisi lama konsol itu, padahal pemain sedang di base
            -- menunggu portal untuk larian berikutnya.
            --
            -- Jadi pemancing hanya hidup kalau dungeonnya memang ada, dan
            -- konsolnya diperiksa masih tertancap di Workspace atau tidak.
            -- Begitu dungeonnya hilang, daftar konsol dikosongkan.
            if S.AutoCorrupt and korAkar() then
                local hp = hrp()
                for pk, k in pairs(korKonsol) do
                    -- Laporan 31 Desember 11:37: di base, sesudah lariannya
                    -- selesai, kartu ini masih menghitung "menunggu
                    -- pengumuman, diam 7 detik" lalu berujung "tombolnya
                    -- tidak ketemu". Pagar bagian 97 tidak menolong, karena
                    -- objek dungeonnya ternyata masih ada di Workspace
                    -- sementara teka-tekinya sudah beres.
                    --
                    -- Pembedanya folder Buttons. Begitu satu teka-teki
                    -- selesai, tombolnya dilepas server, dan konsol tanpa
                    -- tombol tidak punya urusan apa pun lagi dengan pemecah
                    -- ini. Jadi ia dibuang dari daftar, bukan dihitung
                    -- diamnya terus-terusan.
                    if not pk:FindFirstChild("Buttons") then
                        korKonsol[pk] = nil
                        continue
                    end
                    local diam = os.clock() - (k.hidup or 0)
                    local nganggur = hp and pk and pk:IsDescendantOf(Workspace)
                        and not k.sibuk and #k.urut == 0
                    -- Laporan 31 Desember 10:41: panel berhenti di "urutan
                    -- dikirim, menunggu pengumuman" dan tidak bergerak lagi.
                    -- Lama diamnya sekarang ikut ditulis, supaya kalau macet
                    -- lagi langsung kelihatan pemancingnya hidup atau tidak,
                    -- tanpa menebak-nebak.
                    if nganggur and diam > 3 and diam <= KOR_DIAM then
                        korPesan = string.format(
                            "menunggu pengumuman, diam %d detik", math.floor(diam))
                    end
                    if nganggur and diam > KOR_DIAM then
                        local pv = pivotOf(pk)
                        -- Syarat 60 stud dicabut. Dulu pemancing ini diam
                        -- saja kalau pemainnya terlanjur agak jauh dari
                        -- konsolnya, dan diamnya tak terbatas. Sekarang
                        -- kalau jauh ia didekatkan dulu, bukan dibatalkan.
                        if pv and (pv - hp.Position).Magnitude >= 55 then
                            korPesan = "peragaan diam, mendekati konsolnya dulu"
                            pcall(function()
                                warp(CFrame.new(pv + Vector3.new(0, 4, 6)))
                            end)
                            task.wait(0.8)
                        end
                        -- Tombol satu tidak selalu ada. Dicoba sampai empat,
                        -- karena yang penting cuma satu tekanan apa saja
                        -- supaya peragaannya mau mengulang.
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
                            -- Folder Buttons ada tapi isinya tidak satu pun
                            -- bisa dipakai. Sama saja, konsol ini tidak bisa
                            -- diapa-apakan, jadi dilepas juga.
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
            local part = partOf(inst)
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

    -- Angka dari tulisan "252 kg".
    local function korKg(lbl)
        if not lbl then return nil end
        local s = tostring(lbl.Text or "")
        return tonumber(string.match(s, "(-?%d+)"))
    end

    -- Kombinasi crate untuk berat yang diminta. Karena ada crate 1 kg, berapa
    -- pun angkanya selalu bisa dipenuhi, dan yang paling sedikit cratenya
    -- selalu didapat dengan mengambil yang terberat dulu.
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

                -- Teka-teki warna. Hanya konsol yang dekat yang dijaga, sebab
                -- promptnya memang hanya bisa dipicu dari dekat.
                if S.AutoCorrupt then
                    local adaDekat = false
                    for _, p in ipairs(pz:GetChildren()) do
                        if string.find(string.lower(p.Name), "console", 1, true) then
                            local menu = korMenu(p)
                            -- partOf tidak dipakai di sini: konsolnya sebuah
                            -- Folder, dan membaca PrimaryPart pada Folder itu
                            -- kesalahan yang langsung menghentikan putaran.
                            local part = menu
                                and p:FindFirstChildWhichIsA("BasePart", true)
                            if part and (part.Position - hp.Position).Magnitude <= 60 then
                                adaDekat = true
                                korPeriksa(p)
                            end
                        end
                    end
                    if not adaDekat and korPesan == "" then
                        korPesan = "mendekatlah ke konsolnya"
                    end
                end

                if S.CorruptESP then
                    -- Peti baterai. Jawabannya ada di attribute ItemDrop.
                    for _, p in ipairs(pz:GetChildren()) do
                        if string.find(string.lower(p.Name), "chest", 1, true) then
                            local ch = p:FindFirstChild("Chests")
                            for _, c in ipairs(ch and ch:GetChildren() or {}) do
                                if c:IsA("Model") then
                                    local pos = pivotOf(c)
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

                    -- Teka-teki berat. Resepnya dihitung dari sisa yang masih
                    -- kurang, bukan dari angka yang diminta, supaya tetap benar
                    -- walau sudah ada crate di timbangannya.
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

-- ================= AUTO CORRUPT, JALUR PENUH =================
-- Dirangkai ulang 30 Desember 05:45 sesudah pengguna menunjukkan bahwa versi
-- pertama menunggu dengan batas waktu, bukan dengan tanda. Ternyata game ini
-- memang mengirim tandanya, dan itu terbaca jelas di rekaman versi 3 sebagai
-- paket Audio dari server:
--
--   Audio "World_ColorPuzzleComplete"   peragaan warna selesai, tiga kali
--                                        tepat di detik 146, 197, dan 314
--   Audio "UI_PuzzleComplete"           teka-teki lain selesai, antara lain
--                                        baterai di detik 165 dan timbangan
--                                        di detik 215
--   Audio "Object_GasIgnite" + posisi   drum meledak, empat kali, dan
--                                        posisinya persis di titik pintu batu
--   Audio "NPC_Poof"                    makhluk lenyap
--   ReplicateObject "CorruptBossAscension" dan SetBossHealthbar  boss datang
--
-- Jadi perpindahan tahap sekarang digerakkan tanda, bukan jam. Batas waktu
-- tetap ada, tapi cuma sebagai jaring pengaman, bukan cara kerja utamanya.
--
-- Koordinatnya dari 411 lompatan posisi di rekaman yang sama, dan titik
-- ledakan drum dikoreksi memakai posisi yang ikut terkirim bersama paket
-- Object_GasIgnite, jadi angkanya kini dari server, bukan dari pengamatan.
do
    local JA = {
        batu = {
            Vector3.new(3864.5, 1681.4, 1654.4),
            Vector3.new(3948.6, 1680.7, 1614.4),
            Vector3.new(4001.2, 1707.3, 1420.4),
            Vector3.new(4019.7, 1732.6, 1264.1),
        },
        -- tiga titik tempat baterai dilepas di rekaman, area merahnya
        slot = {
            Vector3.new(3332, 1712, 1507),
            Vector3.new(3335, 1712, 1515),
            Vector3.new(3338, 1711, 1521),
        },
        -- Titik berdiri saat memasang baterai. Terbaca di rekaman 30 Desember
        -- 07:02 detik 198,9 sampai 204,3: hub lain turun ke lantai di bawah
        -- slot dan memasang dari situ. Lemparan dari jauh di detik 190,9
        -- ditolak server, ketiga baterainya jatuh ke lantai.
        padBatre = Vector3.new(3336, 1702, 1512),
        masuk   = Vector3.new(4107, 1682, 1907),
        -- Tumpukan drum awal. Di rekaman 30 Desember 07:02 detik 68 sampai
        -- 70,2 hub lain mengambil empat drum berturut-turut di sekitar sini.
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
        -- Titik kumpul di samping pad, dari rekaman 30 Desember 07:02 detik
        -- 249 sampai 253: hub lain menumpuk crate di sini dulu sebelum
        -- menaikkannya ke pad.
        sisiBerat = Vector3.new(3841, 1698, 2284),
    }

    local jaTahap, jaPesan, jaLanjut, jaJalan = 0, "mati", false, false
    -- Bendera dalam. Saklar S.CorruptRun dan S.AutoCorrupt milik pengguna,
    -- dan larian tidak boleh mengubahnya sendiri, karena yang terlihat di
    -- panel akan berbeda dengan yang ditekan. Semi dan penuh memakai mesin
    -- yang sama, bedanya cuma di tahap mana larian itu mulai.
    local jaOn, jaSemiSelesai = false, false
    -- Sejak kapan larian dinyatakan berhenti padahal putarannya belum keluar.
    -- Dipakai untuk melepaskan larian yang tersangkut, lihat penjaga di bawah.
    local jaMatiSejak, jaPenuhSelesai = nil, false
    -- bossN menghitung berapa bilah HP boss yang sudah muncul. Di rekaman
    -- 30 Desember 07:02 ada tepat dua, detik 363,73 dan 370,03, yaitu fase
    -- satu yang belum berevolusi dan fase dua yang berevolusi.
    local SIG = { warna = 0, puzzle = 0, ledak = 0, ledakPos = nil,
                  boss = 0, bossN = 0 }
    local sigPasang = false

    local function pesan(t)
        jaPesan = t
        say("corrupt: %s", t)
    end

    -- Pendengar tanda. Dipasang saat dibutuhkan, karena saat script dimuat
    -- modul network-nya belum tentu sudah ada.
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

    -- Pintu besi punya attribute Open yang berubah false ke true persis saat
    -- pintunya terbuka. Terbaca di rekaman 30 Desember 07:02: BatteryDoor di
    -- detik 204,61, WeightDoor 247,82, Console2Door 259,02, FinalDoor 360,83,
    -- BossDoor 361,87. Ini patokan yang lebih tepat daripada suara, karena
    -- suara bisa datang dari teka-teki lain di ruangan yang sama.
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

    -- ---------- denah yang berpindah ----------
    -- Pengguna memberi tahu 30 Desember 11:13 bahwa denah dungeonnya berbeda
    -- tiap larian. Koordinat tetap dari rekaman tidak lagi bisa dipercaya
    -- apa adanya, jadi dipakai dua lapis.
    --
    -- Lapis pertama, benda yang punya nama dicari langsung: konsol, slot
    -- baterai, pad timbangan, portal keluar boss.
    --
    -- Lapis kedua, untuk titik yang tidak punya benda bernama, yaitu pintu
    -- batu dan beberapa titik berdiri: seluruh koordinat rekaman digeser
    -- memakai selisih posisi pintu-pintu besi sekarang terhadap posisi
    -- pintu yang sama saat direkam. Kalau dungeonnya memang bangunan yang
    -- sama tapi diletakkan di tempat lain, satu geseran ini membetulkan
    -- semuanya sekaligus.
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

    local function posOf(inst)
        if not inst then return nil end
        if inst:IsA("BasePart") then return inst.Position end
        local ok, pv = pcall(function() return pivotOf(inst) end)
        if ok and pv then return pv end
        local b = inst:FindFirstChildWhichIsA("BasePart", true)
        return b and b.Position or nil
    end

    local function hitungGeser()
        if (os.clock() - jaGeserT) < 5 then return jaGeser end
        jaGeserT = os.clock()
        local cd = akar()
        local d = cd and cd:FindFirstChild("Doors")
        if not d then return jaGeser end
        local jml, total = 0, Vector3.new()
        local beda = {}
        for nama, ref in pairs(PINTU_REF) do
            local pintu = d:FindFirstChild(nama)
            local p = posOf(pintu)
            if p then
                jml = jml + 1
                beda[#beda+1] = p - ref
                total = total + (p - ref)
            end
        end
        if jml == 0 then return jaGeser end
        local rata = total / jml
        jaGeser = rata
        -- Kalau selisih tiap pintu tidak seragam, berarti denahnya memang
        -- diacak, bukan sekadar dipindah. Dikatakan sekali saja.
        local jauh = 0
        for _, b in ipairs(beda) do
            jauh = math.max(jauh, (b - rata).Magnitude)
        end
        if jauh > 30 and not jaDenahPesan then
            jaDenahPesan = true
            pesan(string.format(
                "denah dungeon berbeda dari rekaman, selisih %d studs, titik tetap dipakai sebagai perkiraan",
                math.floor(jauh)))
        end
        return jaGeser
    end

    -- titik rekaman yang sudah digeser ke denah sekarang
    local function TT(v)
        return v + hitungGeser()
    end
    local function TTL(list)
        local g = hitungGeser()
        local out = {}
        for i, v in ipairs(list) do out[i] = v + g end
        return out
    end

    local function cariPuzzle(nama)
        local cd = akar()
        local pz = cd and cd:FindFirstChild("Puzzles")
        return pz and pz:FindFirstChild(nama) or nil
    end

    -- Titik berdiri di konsol. Dibaca dari bendanya, dan koordinat rekaman
    -- yang sudah digeser hanya dipakai kalau bendanya tidak ketemu.
    local function titikKonsol(n)
        local kon = cariPuzzle("ConsolePuzzle" .. n)
        local cadangan = TT(n == 1 and JA.kon1 or (n == 2 and JA.kon2 or JA.kon3))
        if not kon then return cadangan end
        -- Yang dituju tombolnya, bukan titik tengah seluruh bangunan konsol.
        -- Titik tengah itu jatuh di tengah layar yang tinggi, dan itulah
        -- sebabnya larian mendarat di atas monitor, dilaporkan 30 Desember
        -- 11:48 berikut tangkapan layarnya.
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

    -- Slot baterai. Dicari dari benda yang namanya mengandung slot di dalam
    -- dungeon; kalau tidak ketemu, tiga titik rekaman yang sudah digeser.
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

    -- Titik berdiri saat memasang baterai: lantai di bawah slot tengah.
    local function titikPadBatre()
        local sl = slotBatre()
        if #sl == 0 then return TT(JA.padBatre) end
        local t = Vector3.new()
        for _, v in ipairs(sl) do t = t + v end
        t = t / #sl
        return Vector3.new(t.X, t.Y - 10, t.Z + 5)
    end

    -- Pad timbangan, dicari dari WeightPuzzle.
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
        return TT(JA.padBerat)
    end
    local function titikSisi()
        return titikPad() + Vector3.new(14, 0, -2)
    end

    -- Titik boss, dari portal keluarnya.
    local function titikBoss()
        local cd = akar()
        local p = posOf(cd and cd:FindFirstChild("BossPortalExit"))
        if p then return p + Vector3.new(0, 4, 0) end
        return TT(JA.boss)
    end

    -- Menunggu sampai syarat terpenuhi, batas waktu habis, atau pengguna
    -- menekan Lanjut Tahap. Alasan berhentinya dikembalikan apa adanya.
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

    -- Menunggu sebuah tanda dari server. Patokannya waktu tanda terakhir saat
    -- mulai menunggu, jadi tanda lama tidak ikut terhitung.
    local function tungguTanda(kunci, batas, nama)
        pasangSinyal()
        local awal = SIG[kunci]
        pesan(nama .. ", menunggu tanda dari server")
        local sebab = tunggu(batas, function() return SIG[kunci] > awal end)
        pesan(nama .. ": " .. sebab)
        return sebab
    end

    -- Menunggu sebuah pintu terbuka, dengan tanda suara sebagai cadangan
    -- kalau attributnya ternyata tidak terbaca.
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
                local p = pivotOf(c)
                local h = c:FindFirstChildWhichIsA("Humanoid")
                if p and (p - pos).Magnitude <= jangkauan
                    and (not h or h.Health > 0) then
                    n = n + 1
                end
            end
        end
        return n
    end

    -- Daftar makhluk yang masih hidup di sekitar sebuah titik. Dipakai untuk
    -- membereskan musuh tanpa menebak koordinatnya: yang dicari makhluknya,
    -- bukan tempatnya.
    local function musuhDekat(pos, jangkauan)
        local out = {}
        local cc = Workspace:FindFirstChild("CreatureContainer")
        for _, c in ipairs(cc and cc:GetChildren() or {}) do
            local h = c:FindFirstChildWhichIsA("Humanoid")
            local pv = pivotOf(c)
            -- Makhluk yang menyamar jadi peti dilewati. Dilaporkan
            -- 30 Desember 11:44: sesudah pintu batu keempat meledak, larian
            -- langsung terbang ke ruang peti karena si penyamar terhitung
            -- sebagai musuh terdekat, padahal ubur-uburnya belum muncul.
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

    -- Menunggu sampai tidak ada musuh lagi di sekitar titik itu selama
    -- beberapa detik berturut-turut, supaya jeda antar gelombang tidak
    -- disangka sudah bersih.
    -- Memegang senjata ber-damage tertinggi yang dimiliki. Dulu fungsi ini
    -- memegang senjata mana pun yang kebetulan ketemu duluan, dan letaknya di
    -- bawah sini sehingga tahap-tahap pembersihan tidak bisa memanggilnya sama
    -- sekali. Akibatnya tiap teleport ke area musuh tangan bisa saja masih
    -- kosong atau masih memegang tas. Dilaporkan 30 Desember 18:50.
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
        -- Tiap tahap yang membunuh musuh dimulai dengan senjata terkuat di
        -- tangan, karena auto shot tidak menembak apa pun kalau tangannya
        -- berisi tas atau kosong.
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
                -- didekati supaya auto shot sampai jangkauannya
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

    -- Memindahkan benda sambil pemainnya ikut pindah. Berbeda dengan antarKe
    -- yang menembak dari jauh: di sini pemain berdiri di sebelah bendanya saat
    -- mengambil dan saat melepas, karena pemasangan baterai dan crate menuntut
    -- kedekatan, dan rekaman memperlihatkan hub lain pun begitu.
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
        fire("GiveUpOwnership", part, Vector3.new())
        return true
    end

    ---------------------------------------------------------------
    local function tahapPortal()
        local cd = akar()
        local hp = hrp()
        if cd and hp and (hp.Position - TT(JA.masuk)).Magnitude < 1500 then
            pesan("sudah di dalam dungeon")
            return true
        end
        -- Portalnya ditunggu, tidak langsung menyerah. Dilaporkan 30 Desember
        -- 09:32: pengguna menyalakan jalur penuh di atas api unggun dan
        -- saklarnya mati sendiri, karena portalnya memang belum ada saat itu
        -- juga dan tahap ini langsung mengembalikan gagal.
        local portal
        -- Rekaman 31 Desember 10:28 menangkap portal corrupt KEDUA, di
        -- IslandContainer.CargoShip, 3500 stud dari base. Dulu yang pertama
        -- ketemu langsung dipakai, jadi larian bisa saja berangkat ke kapal
        -- kargo dan kacau seluruhnya. Sekarang yang dipakai portal milik
        -- pemain sendiri, dikenali dari atribut Owner, dan kalau ada lebih
        -- dari satu diambil yang terdekat. Portal tanpa pemilik hanya dipakai
        -- kalau tidak ada satu pun yang beratribut Owner milik pemain.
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
                    local pv = pivotOf(d)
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
            local pp = partOf(akt) or partOf(portal)
            if pp then keTitik(pp.Position, 3) end
            task.wait(SETTLE)
            picu(promptDi(akt))
            pesan("portal dinyalakan")
            task.wait(2)
        end
        local pintu = portal:FindFirstChild("Portal", true) or portal
        local pp2 = partOf(pintu)
        if pp2 then keTitik(pp2.Position, 3) end
        task.wait(SETTLE)
        picu(promptDi(pintu))
        pesan("masuk portal")
        return tunggu(20, function() return akar() ~= nil end) ~= "waktu habis"
    end

    -- Tas harus dipegang. Inilah sebab drum tidak mau masuk, dilaporkan
    -- 30 Desember 09:48: paket StoreItem dan DropItem hanya dilayani server
    -- kalau tasnya sedang di tangan. Di rekaman pun begitu: "ALAT Old Sack"
    -- di detik 66,09 lalu StoreItem di 68,00, dan tasnya tetap dipegang
    -- sampai DropItem di 72,31. Rotasi senjata auto shot bisa menukar alat
    -- kapan saja, jadi tasnya dipegang ulang tepat sebelum tiap paket.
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
                -- lewat pakaiTool, bukan EquipTool langsung, supaya pengawas
                -- isi tangan tahu ini perbuatan script dan bukan pemain
                pakaiTool(t)
                task.wait(0.25)
                return true
            end
        end
        return false
    end

    -- Sesudah tasnya dipakai, tangan masih memegang tas, jadi tembakan tidak
    -- jadi apa-apa. Dilaporkan 30 Desember 09:52. Senjata dipegang lagi tepat
    -- sebelum menembak drum.
    -- Musuh yang menunggu tepat sesudah portal. Pengguna menghitung lima
    -- sampai enam ekor. Tempatnya tidak dipatok koordinat, melainkan dicari
    -- dari daftar makhluk yang hidup di dalam dungeon, jadi kalau mereka
    -- bergeser larian tetap menemukannya.
    local function tahapAwalMusuh()
        -- Laporan 31 Desember 13:25: kadang tahap ini lolos begitu saja, dan
        -- lariannya langsung lanjut mengambil drum padahal musuhnya belum
        -- dibereskan sama sekali.
        --
        -- Sebabnya waktu, dan ada dua. Sesaat sesudah masuk portal, makhluk
        -- di dalam dungeon belum lahir di CreatureContainer, jadi sekali
        -- lihat saja hasilnya nol dan tahap ini langsung menyatakan bersih.
        -- Dan posisi pemain sendiri bisa masih tertinggal di base waktu baris
        -- ini jalan, jadi radius 400 stud itu diukur dari tempat yang salah.
        --
        -- Jadi ditunggu dua kali. Pertama sampai pemainnya benar-benar berada
        -- di dekat pintu masuk dungeon, baru sesudah itu sampai delapan detik
        -- lagi sambil terus melihat. Kalau sesudah itu memang kosong, barulah
        -- tahap ini boleh lewat.
        local masuk = TT(JA.masuk)
        tunggu(10, function()
            local h = hrp()
            return h ~= nil and (h.Position - masuk).Magnitude < 400
        end)
        local m = {}
        tunggu(8, function()
            local h = hrp()
            m = musuhDekat(h and h.Position or masuk, 400)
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

    -- Pintu batu. Dirombak 30 Desember 09:05 mengikuti cara pengguna sendiri:
    -- empat drum dimasukkan ke tas sekaligus di tumpukannya, baru dibawa
    -- pintu per pintu. Sesudah tiap pintu meledak diberi jeda satu detik
    -- lalu musuh di baliknya dibereskan dulu sebelum maju.
    -- Saklar "Ikut Kerjakan Drum" dihapus 30 Desember 10:13: jalur penuh
    -- berarti seluruhnya, jadi drum selalu dikerjakan. Yang mau mengerjakan
    -- drum sendiri memakai Auto Corrupt semi.
    local function tahapBatu()
        pasangSinyal()

        -- Mengambil drum ke tas. Sampai empat sekaligus, seperti di rekaman.
        local function isiTas(jml)
            local hp = hrp()
            local dari = hp and hp.Position or TT(JA.drum)
            local tank = bendaDF("OilTank", dari, 600)
            if #tank == 0 then
                tank = bendaDF("OilTank", TT(JA.drum), 600)
            end
            table.sort(tank, function(x, y)
                local g = TT(JA.drum)
                return (x.Position - g).Magnitude
                     < (y.Position - g).Magnitude
            end)
            local n = 0

            -- Sapuan jarak jauh. Dicoba sekali selama belum pernah terbukti
            -- ditolak: tas dipegang di tempat, lalu StoreItem dikirim untuk
            -- tiap drum dalam radius tanpa pindah sama sekali. Penandanya
            -- drum yang masuk lenyap dari DebrisField, jadi hasilnya bisa
            -- dihitung tanpa menebak.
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

        keTitik(TT(JA.drum), 5)
        task.wait(SETTLE)
        isiTas(4)

        for i, titik in ipairs(TTL(JA.batu)) do
            if not jaOn then return false end
            local awal = SIG.ledak
            keTitik(titik, 5)
            task.wait(SETTLE)

            -- Taruh drum. Kalau tasnya ternyata kosong, ambil drum terdekat
            -- dulu lalu coba lagi.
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
                -- jeda satu detik, lalu musuh di balik pintu dibereskan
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
        -- Pintunya yang menentukan, bukan hitungan makhluk: di rekaman
        -- 30 Desember 07:02 WeightDoor terbuka di detik 247,82, 0,2 detik
        -- sesudah tandanya, padahal masih ada makhluk yang terdaftar.
        -- Kalau pintunya disebut, hitungan makhluk sama sekali tidak dipakai.
        -- Jelly datang empat sampai lima gelombang dengan jeda, jadi daftar
        -- yang kosong sesaat bukan berarti ruangannya sudah bersih; hanya
        -- gelombang terakhir yang membuka pintunya.
        local sebab = tunggu(600, function()
            -- Gelombang berikutnya bisa muncul jauh dari titik tunggu, jadi
            -- larian mendekat ke makhluk terdekat supaya auto shot sampai.
            -- Jangkauannya sengaja dipersempit jadi 170 studs, dan larian
            -- tidak pernah pergi lebih jauh dari itu dari titik tahapnya,
            -- supaya tidak tertarik ke ruangan sebelah.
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

    -- Peragaan warna. Selesainya ditandai World_ColorPuzzleComplete, jadi tidak
    -- perlu lagi menebak dari layar yang diam seperti versi pertama.
    local function tahapKonsol(nomor, pos, pintu)
        -- Permintaan 31 Desember 13:01, berikut tangkapan layarnya. Dulu
        -- larian mendarat tepat di depan tombolnya, jadi layar peragaannya
        -- terlihat dari muka dan pemain tidak bisa mengintip apa pun lagi.
        -- Yang diminta berdiri menyerong, seperti di gambar, supaya layarnya
        -- terlihat dari sudut dan kameranya masih bisa diatur sendiri.
        --
        -- Arah keluar konsol dihitung dari titik tengah bangunannya menuju
        -- tombolnya, karena tombol selalu menghadap ke sisi pemain. Dari situ
        -- diambil arah samping tegak lurus, lalu berdirinya digeser tujuh
        -- stud ke belakang dan tujuh stud ke samping. Badannya dihadapkan ke
        -- konsol, jadi kamera bawaan langsung memandang ke layar dari sudut.
        --
        -- Aman sekarang karena sejak bagian 86 semua prompt tombolnya sudah
        -- dimatikan syarat garis pandangnya, jadi menekan dari samping tetap
        -- bisa. Kamera tidak dikunci sama sekali di jalur Corrupt, jadi
        -- pemain bebas memutarnya kapan saja.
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
            -- Dulu 7 dan 7, yang berarti 9,9 stud dari titik tengah
            -- tombolnya. Rekaman dump_peragaan 31 Desember 15:40 menunjukkan
            -- MaxActivationDistance tiap prompt tombol cuma 10 stud, dan
            -- tombolnya sendiri tersebar beberapa stud dari titik tengah itu.
            -- Jadi berdiri 9,9 stud membuat sebagian tombol berada di luar
            -- jangkauan, dan tekanan ke tombol itu ditolak diam-diam. Itu
            -- yang dilaporkan 31 Desember 16:49: peragaan terbaca 9 warna
            -- tapi gagal di tekanan keenam sampai kedelapan.
            --
            -- Sekarang 4 dan 4, yaitu 5,7 stud, jadi seluruh tombol pasti di
            -- dalam jangkauan. Serongnya tetap terasa.
            local titik = pos + keluar * 4 + samping * 4 + Vector3.new(0, 4, 0)
            berdiri = CFrame.lookAt(titik,
                Vector3.new(pos.X, titik.Y, pos.Z))
        end)
        warp(berdiri)
        -- Hub lain berdiri di satu titik dan menekan keempat tombol dari
        -- situ, tanpa pindah sama sekali. Terbaca di rekaman: detik 204,56
        -- sampai 236,57 posisinya tetap 3348, 1705, 1592.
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

    -- Peti. Pengguna minta semuanya dibuka seperti hub lain, bukan hanya yang
    -- ber-ItemDrop, supaya tidak ada baterai yang tertinggal kalau attributnya
    -- ternyata tidak selalu terisi.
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
            keTitik(TT(JA.peti), 4)
            return true
        end
        -- yang berisi didahulukan, sisanya tetap dibuka
        table.sort(daftar, function(a, b)
            local x = a:GetAttribute("ItemDrop") and 1 or 0
            local y = b:GetAttribute("ItemDrop") and 1 or 0
            return x > y
        end)
        pesan(string.format("membuka %d peti", #daftar))
        for i, c in ipairs(daftar) do
            if not jaOn then return false end
            local p = pivotOf(c)
            if p then
                keTitik(p, 4)
                task.wait(SETTLE)
                -- Rekaman 30 Desember 07:02 detik 180,8: hub lain tidak
                -- memicu prompt sama sekali, melainkan mengirim paket
                -- InvokeServer("OpenChest", <model petinya>) dua kali
                -- berturut-turut dengan jeda 0,3 detik. Promptnya memang
                -- tidak mau dipicu dari jarak teleport, dan itulah sebabnya
                -- versi sebelumnya berpindah ke semua peti tanpa satu pun
                -- terbuka.
                for _ = 1, 2 do
                    if not c.Parent then break end
                    invoke("OpenChest", c)
                    task.wait(0.3)
                end
                -- prompt tetap dicoba sebagai cadangan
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

    -- Baterai. Dirombak 30 Desember 07:40 sesudah rekaman memperlihatkan
    -- bahwa hub lain mengerjakannya dua lintasan, dan lintasan pertamanya
    -- memang gagal. Detik 190,9 sampai 192,3 ia melempar ketiga baterai ke
    -- slot dari tempatnya berdiri, dan ketiganya jatuh ke lantai, terdengar
    -- dari suara ObjectLandCloth. Detik 198,9 sampai 204,3 ia berdiri di
    -- lantai di bawah slot dan menaikkan tiap baterai cuma sepuluh studs,
    -- dan baru itu diterima. Jadi syaratnya bukan jarak baterai ke slot,
    -- melainkan jarak pemain ke slot saat baterai dilepas.
    --
    -- Baterainya empat, slotnya tiga. Yang keempat dibiarkan, seperti di
    -- rekaman.
    local function tahapBatre()
        pasangSinyal()
        local awal = SIG.puzzle

        local function diSlot(b)
            for _, s2 in ipairs(slotBatre()) do
                if (b.Position - s2).Magnitude <= 4 then return true end
            end
            return false
        end

        -- Satu baterai, satu slot. Diantar dulu ke dekat slot, lalu dinaikkan
        -- dari petak berdirinya, dan kalau meleset diulang dari petak itu juga
        -- tanpa perlu pergi lagi.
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
            fire("GiveUpOwnership", b, Vector3.new())
            task.wait(0.45)
            -- lintasan kedua, dari petak berdiri, persis seperti hub lain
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
                fire("GiveUpOwnership", b, Vector3.new())
                task.wait(0.5)
            end
            return diSlot(b)
        end

        for putaran = 1, 6 do
            if not jaOn then return false end
            if SIG.puzzle > awal or pintuBuka("BatteryDoor") then break end
            local semua = bendaDF("Battery", TT(JA.batre), 500)
            if #semua == 0 then
                pesan("baterai belum ada, buka petinya dulu")
                break
            end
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

        if SIG.puzzle <= awal and not pintuBuka("BatteryDoor") then
            tungguPintu("BatteryDoor", "puzzle", 90, "pasang baterai")
        else
            pesan("baterai beres")
        end
        return true
    end

    -- Timbangan. Dirombak lagi 30 Desember 08:05 atas uraian pengguna, dan
    -- kali ini memang menghitung. Yang merah di layar itu Current dan yang
    -- putih Required, jadi kelebihan berat pun mungkin terjadi dan harus bisa
    -- dikembalikan. Angkanya dibaca dari label bernama Required dan Current,
    -- bukan dari posisinya di layar, dan berat tiap crate dibaca dari
    -- attribute Weight bendanya sendiri, bukan ditebak dari warnanya.
    --
    -- Alurnya: baca kurang berapa, susun daftar crate dari yang terberat yang
    -- masih muat sampai sisanya nol, kumpulkan semuanya di samping pad dulu,
    -- lalu naikkan satu per satu dari yang terberat. Sesudah tiap crate naik,
    -- Current dibaca lagi; kalau tidak naik berarti crate-nya meleset dan
    -- diulang. Sesudah satu lintasan, kekurangannya dihitung ulang.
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

        -- semua crate, dipisah yang sudah di atas pad dan yang masih di luar
        local function crate(diAtas)
            local out = {}
            local df = Workspace:FindFirstChild("DebrisField")
            for _, m in ipairs(df and df:GetChildren() or {}) do
                for _, d in ipairs(m:GetChildren()) do
                    if d:IsA("BasePart") and beratOf(d) then
                        local jd = (d.Position - titikPad()).Magnitude
                        local atas = jd <= 8
                        if atas == diAtas and jd < 450 then out[#out+1] = d end
                    end
                end
            end
            table.sort(out, function(x, y)
                return (beratOf(x) or 0) > (beratOf(y) or 0)
            end)
            return out
        end

        -- Menaikkan satu crate ke pad lalu memastikan angkanya ikut naik.
        -- Kalau tidak naik berarti crate-nya jatuh atau meleset, dan itu
        -- ketahuan di crate yang bersangkutan, bukan baru di akhir.
        local function naikkan(c, i)
            local w = beratOf(c) or 0
            for coba = 1, 3 do
                if not (c.Parent and jaOn) then return false end
                local sebelum = kg("Current")
                bawaKe(c, titikPad() + Vector3.new(
                    ((i + coba) % 3) - 1, 1.4, ((i + coba + 1) % 3) - 1))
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
                -- Kelebihan. Diturunkan dari yang paling kecil dulu supaya
                -- tidak malah kebablasan ke bawah.
                local lebih = kini - minta
                pesan(string.format("kelebihan %d kg, menurunkan crate", lebih))
                local atas = crate(true)
                for i = #atas, 1, -1 do
                    local w = beratOf(atas[i]) or 0
                    if w <= lebih then
                        bawaKe(atas[i], titikSisi() + Vector3.new(
                            (i % 4) * 2 - 3, 2, (i % 3) * 2 - 2))
                        lebih = lebih - w
                        task.wait(0.5)
                    end
                    if lebih <= 0 then break end
                    if not jaOn then return false end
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
                    pesan(string.format("kurang %d kg tapi tidak ada crate yang muat",
                        minta - kini))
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
        -- Tidak ada prompt yang perlu ditekan. Di rekaman 30 Desember 07:02
        -- hub lain cuma teleport ke 3536, 1696, 1587 di detik 362,38 dan
        -- bosnya naik sendiri 1,3 detik kemudian. Pemicuan BossPortalExit di
        -- versi sebelumnya malah bisa melempar pemain keluar arena.
        tungguTanda("boss", 120, "menunggu boss datang")
        -- Dua fase, seperti yang pengguna sebutkan 30 Desember 09:01, dan itu
        -- terbaca juga di rekaman: SetBossHealthbar datang dua kali, detik
        -- 363,73 dan 370,03. Fase pertama bosnya belum berevolusi dan HP-nya
        -- tipis, fase kedua berevolusi dan HP-nya tebal. Jadi larian tidak
        -- boleh berhenti begitu yang pertama mati: baru dianggap selesai
        -- kalau tidak ada boss hidup DAN tidak ada bilah HP baru selama 20
        -- detik terakhir.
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
        -- Permintaan 30 Desember 10:06: pulang benar-benar saat fase kedua
        -- mati, bukan sesudah menunggu dua puluh detik. Jadi bilah HP-nya
        -- dihitung. Begitu dua bilah sudah muncul dan tidak ada boss yang
        -- hidup, larian langsung pulang dengan jeda dua detik saja sebagai
        -- pemastian. Aturan dua puluh detik tetap ada sebagai jaring pengaman
        -- kalau bilah keduanya tidak pernah terbaca. Jaring itu 8 detik atas
        -- permintaan pengguna 30 Desember 10:08, masih di atas jarak enam
        -- detik antara kedua bilah yang terukur di rekaman.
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

    ---------------------------------------------------------------
    local URUT = {
        { "Portal",         function() return tahapPortal() end },
        { "Musuh tengah",   function() return tahapAwalMusuh() end },
        { "Pintu batu",     function() return tahapBatu() end },
        { "Musuh jelly",    function()
            return tahapMusuh("jelly", TT(JA.jelly), "Console1Door") end },
        { "Peragaan 1",     function()
            return tahapKonsol(1, titikKonsol(1), "MimicDoor") end },
        { "Peti baterai",   function() return tahapPeti() end },
        { "Pasang baterai", function() return tahapBatre() end },
        { "Peragaan 2",     function()
            return tahapKonsol(2, titikKonsol(2), "MinigunDoor") end },
        { "Musuh minigun",  function()
            return tahapMusuh("minigunner", TT(JA.minigun), "WeightDoor") end },
        { "Timbangan",      function() return tahapBerat() end },
        { "Peragaan 3",     function()
            return tahapKonsol(3, titikKonsol(3), "BossDoor") end },
        { "Boss",           function() return tahapBoss() end },
    }

    DUNG.jaKeadaan = function()
        -- Alasan berhentinya tetap ditampilkan walau lariannya sudah mati,
        -- supaya pengguna tahu kenapa saklarnya mati sendiri.
        if not jaOn then
            local ekor = (jaPesan ~= "mati" and jaPesan ~= "")
                and (" . " .. jaPesan) or ""
            if jaJalan then return "berhenti, menutup tahap" .. ekor end
            -- Jalur penuh berputar sendiri sejak 31 Desember 10:30, jadi
            -- "matikan saklarnya" tidak lagi berlaku untuknya: yang benar ia
            -- sedang menunggu giliran berikutnya.
            if S.CorruptRun and jaPenuhSelesai then
                return "larian selesai, menunggu portal siap lagi"
            end
            if jaPenuhSelesai or jaSemiSelesai then
                -- Ekornya dibuang kalau isinya sudah mengatakan hal yang sama,
                -- supaya tidak berbunyi dua kali dalam satu baris.
                if string.find(jaPesan, "larian selesai", 1, true) then
                    return jaPesan
                end
                return "selesai, matikan saklarnya" .. ekor
            end
            return "mati" .. ekor
        end
        local nm = URUT[jaTahap] and URUT[jaTahap][1] or "-"
        return string.format("%d/%d %s . %s", jaTahap, #URUT, nm, jaPesan)
    end
    DUNG.jaLanjut = function() jaLanjut = true end
    DUNG.jaUlang = function() jaTahap = 0 end
    DUNG.jaTahapKe = function(n) jaTahap = n end

    -- Dibagi ke luar untuk Auto Galeon, supaya teleport, pencari musuh, dan
    -- pemegang senjata tidak perlu ditulis dua kali.
    DUNG.keTitik = keTitik
    DUNG.musuhDekat = musuhDekat
    DUNG.pegangSenjata = pegangSenjata

    -- Pintu berhenti. Dipanggil dari unload, karena penjaga saklar di bawah
    -- berjalan di while alive dan ikut mati begitu alive padam, jadi ia tidak
    -- sempat mematikan jaOn sendiri. Dilaporkan 30 Desember 20:16: sesudah
    -- unload, putaran tahap pintu batu masih jalan di latar, memegang tas
    -- berulang-ulang dan mengirim paket StoreItem ke server.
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

    -- Tahap tempat larian semi mulai: portal, musuh tengah, drum, dan jelly
    -- dikerjakan pengguna sendiri, larian mengambil alih di peragaan satu.
    local SEMI_MULAI = 5

    -- Penjaga saklar. Tiap tahap memeriksa jaOn, tapi saklarnya sendiri bisa
    -- dimatikan di tengah tahap yang sedang menunggu lama, dan tanpa ini
    -- larian baru berhenti di pergantian tahap berikutnya.
    task.spawn(function()
        while true do
            -- Script dibuang. Larian dimatikan lebih dulu, baru penjaganya
            -- berhenti, jadi putaran tahap tidak pernah tertinggal menyala.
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
            -- Kalau lariannya sudah dinyatakan mati tapi putarannya belum juga
            -- keluar sesudah 6 detik, berarti ada tahap yang tersangkut di
            -- panggilan yang tidak memeriksa jaOn. Dilepaskan paksa, supaya
            -- saklar yang dinyalakan lagi tidak diam saja. Dilaporkan
            -- 30 Desember 09:39: panel menunjukkan "mati . dihentikan"
            -- padahal saklarnya menyala.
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
            -- Semi hanya mulai kalau pemainnya memang sudah di dalam dungeon,
            -- supaya menyalakan Auto Corrupt di base tidak melemparkan siapa
            -- pun ke konsol.
            local semi = (not S.CorruptRun) and S.AutoCorrupt
                and (akar() ~= nil) and not jaSemiSelesai
            if not S.AutoCorrupt then jaSemiSelesai = false end
            -- Semi menunggu dulu. Permintaan 30 Desember 09:12: pengguna
            -- menyalakannya begitu masuk dungeon dan langsung terlempar ke
            -- konsol satu, padahal pintu batunya belum ia ledakkan. Sekarang
            -- semi baru bergerak kalau pintu ke peragaan satu sudah terbuka,
            -- atau pemainnya memang sudah berdiri di dekat konsol itu, atau
            -- tombol Lanjut Tahap ditekan.
            if semi and jaTahap <= SEMI_MULAI then
                -- Hanya pintu yang terbuka, atau tombol Lanjut Tahap. Syarat
                -- jarak di versi 09:12 ternyata salah: konsol satu dekat
                -- sekali dengan pintunya, jadi begitu pengguna mendekati
                -- pintu dari sisi jelly, larian mengira sudah waktunya dan
                -- menerobos masuk padahal jellynya belum habis. Dilaporkan
                -- 30 Desember 09:21.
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
                -- Putaran, permintaan 31 Desember 10:30. Rekaman portal
                -- membuktikan tidak ada hitung mundur sama sekali: 0,03 detik
                -- sesudah objek dungeon lenyap, prompt Enter dimatikan dan
                -- prompt Activate di ACTIVATOR dinyalakan kembali.
                -- Menyalakan portalnya juga tidak memakan bahan, dipastikan
                -- pengguna di 10:30. Jadi yang ditunggu bukan jam, melainkan
                -- dua tanda itu: dungeonnya sudah lenyap, dan ACTIVATOR sudah
                -- hidup lagi.
                --
                -- Dicari di SpawnIsland.Crafted saja, bukan seluruh Workspace,
                -- karena baris ini dijalankan tiap 0,4 detik dan portal milik
                -- pemain memang bangunan yang berdiri di sana.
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
                    -- Jalur penuh berputar sendiri, jadi tidak ada yang perlu
                    -- dimatikan. Kalimatnya dibedakan supaya panel tidak
                    -- menyuruh hal yang keliru. Dilaporkan 31 Desember 10:45.
                    pesan(penuh and "larian selesai, menunggu portal siap lagi"
                        or "larian selesai, matikan saklarnya kalau sudah")
                    if penuh then jaPenuhSelesai = true end
                    if not penuh then jaSemiSelesai = true end
                end
                -- Saklar pengguna tidak pernah ditulis dari sini. Dulu
                -- larian mematikannya sendiri, dan itu bertabrakan dengan
                -- klik pengguna: klik yang masuk sepersekian detik sebelum
                -- baris ini langsung terhapus, dan panel jadi tidak nyambung
                -- dengan keadaan sebenarnya.
                jaOn = false
                jaMatiSejak = nil
                jaJalan = false
                if penuh and not jaPenuhSelesai then jaPenuhSelesai = true end
            end
            task.wait(0.4)
        end
    end)
end

-- ================= AUTO GALEON =================
-- Satu saklar saja, Galeon Jalur Penuh, permintaan 30 Desember 23:24.
-- Lariannya berputar terus tanpa memakai jam sama sekali: tiap tahap maju
-- karena ada penanda yang berubah di dunia, bukan karena waktu tertentu
-- sudah lewat. Semua perpindahan memakai teleport, jadi tidak ada satu pun
-- langkah yang harus dikerjakan tangan.
--
-- Seluruh penandanya terukur di rekaman 30 Desember 23:19, satu putaran
-- penuh 335 detik:
--   lonceng ditekan, 25 detik kemudian IslandContainer.GhostGalleon lahir
--   masuk lewat GhostGalleon.Portal, pemain naik ke ketinggian 2000-an
--   tiga kotak warna ditaruh, tiap satu benar menerbitkan suara
--     World_GalleonBoxCorrect di bawah ColorPuzzle.<Warna>
--   boss mati, kedua Timer berganti jadi hitungan mundur tiga menit
--   hadiah Corrupt Shard diambil, keluar lewat ExitPortal
--   galeon lenyap dari Workspace, barulah lonceng boleh dibunyikan lagi
local GAL = { on = false, jalan = false, tahap = 0, pesan = "mati",
              sisa = "-", putaran = 0, warna = { "Red", "Green", "Blue" },
              cocok = {}, dengarCP = nil, titikTunggu = nil, geserBoss = nil }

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

-- Lonceng dan bangunan lain milik pemain ada di SpawnIsland.Crafted, dan
-- namanya memuat nomor sendiri, jadi dicari dari atribut BuildableType.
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
    local ok, pv = pcall(function() return pivotOf(inst) end)
    if ok and pv then return pv end
    return nil
end

function GAL.ke(pos, tinggi)
    if not (pos and DUNG.keTitik) then return false end
    return DUNG.keTitik(pos, tinggi or 5)
end

-- Menunggu sampai penandanya muncul. Tidak ada tahap yang maju karena waktu,
-- jadi batas di sini cuma jaring pengaman supaya larian tidak menggantung
-- selamanya kalau ada yang tidak beres.
function GAL.tunggu(cek, batas, label)
    local mulai = os.clock()
    while GAL.on do
        local ok, hasil = pcall(cek)
        if ok and hasil then return true end
        if (os.clock() - mulai) > (batas or 120) then
            GAL.kata((label or "penanda") .. " tidak datang, mencoba ulang")
            return false
        end
        -- Dirapatkan dari 0,3 jadi 0,1 detik, 31 Desember 15:05. Pengakuan
        -- server datang 0,11 detik sesudah paketnya, terukur di dump_kotak,
        -- jadi memeriksa tiap 0,3 detik membuang waktu yang sebenarnya tidak
        -- perlu ada di tiap kotak.
        task.wait(0.1)
    end
    return false
end

-- Sisa waktu dibaca dari papan di portal, bukan dihitung sendiri.
function GAL.jam()
    local g = GAL.luar()
    local prt = g and g:FindFirstChild("Portal")
    local bb = prt and prt:FindFirstChild("Timer")
    local lb = bb and bb:FindFirstChildWhichIsA("TextLabel", true)
    return lb and tostring(lb.Text) or "-"
end

-- Kotak warna hidup sebagai barang DebrisField, dan folder tiap barang
-- membawa atribut Color. Jadi warnanya tidak perlu ditebak dari posisi.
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
    -- Yang paling dekat ke tempatnya duluan. Itulah box lama yang tinggal
    -- disentuh, jadi kotak baru yang tersebar cuma jadi cadangan.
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

-- Penanda satu warna adalah pengakuan server, yaitu suara
-- World_GalleonBoxCorrect yang lahir di bawah ColorPuzzle.<Warna>. Jarak
-- tidak bisa dipakai, karena box lama dari larian sebelumnya sudah
-- tergeletak di atas tempatnya sejak ruangan terbuka, padahal ia masih
-- perlu disentuh sekali supaya tercatat.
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
            -- Kalau suaranya kebetulan masih berbunyi saat pendengar
            -- terpasang, warna itu langsung dicatat.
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

-- Penanda teka-teki tuntas adalah bossnya muncul. Di rekaman ia lahir empat
-- detik sesudah warna terakhir cocok, jadi ia lebih dipercaya daripada
-- catatan suara yang bisa terlewat kalau script baru dinyalakan di tengah.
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
        -- Tingginya ikut diperiksa. Isi galeon berada 2000 stud di atas
        -- dunia luar, jadi makhluk pulau tidak mungkin sejajar dengannya.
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

-- Membersihkan musuh di sekitar satu titik. Auto Shot yang menembak, tahap
-- ini hanya mendekatkan pemain dan menunggu sampai sepi.
-- Hanya penghuni galeon yang dihitung musuh. Makhluk pulau dan penyerang
-- rakit sering ikut terbaca oleh pencari umum, padahal yang harus dihabisi
-- cuma yang di dalam galeon. Penandanya nama berawalan Ghost, ditambah
-- bossnya sendiri, yang namanya tidak memakai Ghost tapi berdiri di titik
-- boss.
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

-- ---------- tahap ----------

-- 1. Lonceng. Kalau galeonnya sudah ada, tahap ini dilewati begitu saja.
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
    -- Sekali lagi sesudah sedetik, karena prompt kadang tidak sampai kalau
    -- teleportnya belum benar-benar mendarat.
    task.wait(1)
    if not GAL.luar() then GAL.tekan(pr) end
    return GAL.tunggu(function() return GAL.luar() ~= nil end, 90, "galeon")
end

-- 2. Masuk. Pintu depan baru terbuka kalau musuh di geladak sudah habis,
-- jadi kalau promptnya belum aktif, geladaknya dibereskan dulu.
function GAL.tahapMasuk()
    if GAL.diDalam() then return true end
    local g = GAL.luar()
    if not g then return false end
    local prt = g:FindFirstChild("Portal")
    local pos = GAL.titik(prt) or GAL.titik(g)
    GAL.kata("menuju geladak galeon")
    GAL.ke(pos, 8)
    task.wait(1.5)

    local pr = prt and prt:FindFirstChildWhichIsA("ProximityPrompt", true)
    if not (pr and pr.Enabled) then
        GAL.kata("membereskan musuh di geladak")
        GAL.bersih(pos, 220, 4, "musuh geladak")
        task.wait(1)
        pr = prt and prt:FindFirstChildWhichIsA("ProximityPrompt", true)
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

-- 3. Penjaga di dalam. Pintu ke ruang teka-teki baru terbuka sesudah mereka
-- habis, jadi penandanya kotak warna sudah bisa didekati tanpa gangguan.
function GAL.tahapPenjaga()
    local hp = hrp()
    if not hp then return false end
    -- Pendengar warna dipasang sedini mungkin, sebelum ada kotak yang
    -- disentuh, supaya tidak ada pengakuan server yang terlewat.
    GAL.pasangDengar()
    GAL.kata("membereskan penjaga di dalam")
    GAL.bersih(hp.Position, 260, 4, "penjaga")
    return true
end

-- 4. Teka-teki kotak warna. Tiap kotak diambil lewat paket Collect, lalu
-- dipindahkan ke tempatnya, lalu dilepas lewat GiveUpOwnership. Susunan
-- paketnya persis seperti yang terekam dari tangan pengguna.
-- Tangan harus benar-benar kosong. Selama ada tool terpegang, klik kiri
-- dipakai tool itu dan bukan untuk mengangkat kotak.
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

-- Seretan kursor sungguhan. Kotaknya dibidik dengan kamera, kursor digeser ke
-- titik layar kotak itu, lalu klik kiri ditahan sebentar dan dilepas di
-- tempat. Paket Collect dan GiveUpOwnership tidak menghasilkan seretan nyata,
-- jadi cara ini yang dipakai lebih dulu.
-- Mencari sudut kamera yang garis pandangnya benar-benar mengenai kotak.
-- Badan avatar sendiri sering berdiri persis di antara kamera dan kotak, dan
-- kalau itu terjadi kursornya mengenai badan, bukan kotaknya. Jadi tiap sudut
-- diuji dengan raycast lebih dulu, dan karakter sendiri dikeluarkan dari
-- pengujian supaya yang terbaca memang benda di belakangnya.
function GAL.bidik(cam, hc)
    local sasaran = hc.Position
    -- Karakter sengaja TIDAK dikecualikan. Kalau badan avatar ada di garis
    -- pandang, sudut itu memang harus ditolak, karena kursornya akan mengenai
    -- badan sendiri dan bukan kotaknya.
    local prm = RaycastParams.new()
    prm.FilterType = Enum.RaycastFilterType.Exclude
    prm.FilterDescendantsInstances = {}
    -- Laporan 31 Desember 10:18: kalau kursor tidak berubah jadi tangan,
    -- pemain cukup zoom masuk sedikit dan tangannya muncul. Artinya jarak
    -- ikut menentukan, bukan cuma sudut, karena pendeteksinya punya batas
    -- jarak sendiri yang tidak kelihatan di layar. Dulu putarannya sudut di
    -- luar dan jarak di dalam, jadi sudut pertama yang lolos bisa saja
    -- dipakai dari 16 stud, padahal sudut berikutnya tersedia dari 7 stud.
    -- Sekarang dibalik: semua sudut dicoba dari dekat dulu, baru menjauh.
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

-- Laporan 31 Desember 10:23: goyangan kursor buatan belum menolong, padahal
-- menggerakkan mouse betulan langsung mengena. Artinya perintah pindah dari
-- executor tidak dihitung game sebagai gerakan sungguhan, dan mengakali
-- kursor terus-terusan tidak akan menyelesaikan apa-apa. Jadi pendeteksinya
-- yang dipicu langsung, tanpa kursor sama sekali.
--
-- Sekalian ini jadi pemeriksaannya sendiri: jenis pendeteksi yang ketemu
-- ditulis ke panel, supaya kalau masih gagal pun langsung kelihatan apa yang
-- sebenarnya menempel di kotak itu, tanpa perlu merekam dump dulu.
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

    -- Zoom pemain menolong, jadi jarak memang ikut menentukan. Batasnya
    -- dilebarkan dari sisi kita sendiri sebelum dipicu.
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

    -- Pemicu pendeteksi dari bagian 93 tidak dipanggil lagi. Rekaman
    -- dump_kotak 31 Desember 11:15 memotret keempat kotak berwarna dan
    -- ketiganya sama: tidak ada ClickDetector, tidak ada DragDetector, tidak
    -- ada ProximityPrompt. Jadi memanggilnya cuma menghabiskan satu
    -- penelusuran model dan menulis pesan yang menyesatkan ke panel.
    -- GAL.picu sendiri dibiarkan ada, karena berguna kalau nanti ada benda
    -- lain di galeon yang memang punya pendeteksi.

    -- Kamera dipegang penuh selama membidik, kalau tidak skrip kamera bawaan
    -- game akan menarik balik arahnya tiap frame.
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

    -- Permintaan 31 Desember 12:27: jangan memakai kursor asli. Dulu jalur
    -- ini memanggil mousemoveabs dan mouse1press dari executor, dan keduanya
    -- menggerakkan kursor Windows yang sebenarnya. Akibatnya kalau pemain
    -- sedang mengerjakan hal lain di layar lain, kursornya tiba-tiba ditarik
    -- ke jendela game.
    --
    -- VirtualInputManager tidak begitu. Ia menyuntik kejadian tetikus ke
    -- dalam mesin Roblox saja, jadi kursor sistemnya tidak ikut pindah dan
    -- jendela lain tidak direbut.
    --
    -- Ini aman sekarang karena sejak bagian 98 jalur kursor cuma cadangan
    -- terakhir: yang menyelesaikan teka-tekinya paketnya sendiri.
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

-- Sentuhan di tempat. Inilah cara hijau dan biru di rekaman: cuma
-- GiveUpOwnership dengan geseran mini, tanpa Collect sama sekali, karena
-- kotaknya sudah berdiri di tempatnya dan tinggal dicatat server.
function GAL.sentuh(warna, f, hc)
    -- Urutannya dibalik 31 Desember 11:15, sesudah rekaman dump_kotak.
    -- Rekaman itu menutup dua pertanyaan sekaligus.
    --
    -- Pertama, kotak berwarna sama sekali tidak punya pendeteksi. Tidak ada
    -- ClickDetector, tidak ada DragDetector, tidak ada ProximityPrompt. Jadi
    -- semua usaha mengakali kursor di bagian 92 sampai 95 memang tidak
    -- menyentuh akar persoalannya.
    --
    -- Kedua, kotak yang sudah terparkir di atas warnanya cukup satu paket.
    -- Tiga kali berturut-turut terekam pola yang sama persis: GiveUpOwnership
    -- pada HeavyCrate1 dengan geseran mini, lalu 0,1 detik kemudian tempatnya
    -- kedatangan Occupied dan World_GalleonBoxCorrect. Tanpa Collect, tanpa
    -- kursor sama sekali.
    --
    -- Jadi paket dikirim lebih dulu, dan kursor tinggal jadi cadangan
    -- terakhir kalau paketnya ternyata tidak dilayani.
    local kunci = "~s" .. tostring(f.Name)
    fire("Collect", kunci)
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

-- Seretan penuh. Inilah cara merah di rekaman: Collect diulang sekitar tiga
-- detik sambil pindah ke tempatnya, lalu dilepas dengan geseran sungguhan.
function GAL.seret(warna, f, hc, tp)
    local kunci = "~s" .. tostring(f.Name)
    GAL.kata("menyeret kotak " .. warna)
    GAL.lepasTool()
    task.wait(0.2)
    -- Kotak yang masih jauh dari tempatnya terekam begini: Collect diulang
    -- terus selama pemain berjalan membawanya, lalu satu GiveUpOwnership di
    -- tempatnya. Jadi jalur paket juga didahulukan di sini, dan kursor
    -- menyusul belakangan kalau perlu.
    -- Dirapatkan 31 Desember 15:05, permintaan pengguna. Di rekaman manual,
    -- Collect dikirim tiap 0,3 detik hanya karena itu tempo pemain berjalan
    -- membawanya. Kita tidak berjalan, kita teleport, jadi jumlah dan jedanya
    -- dipangkas: tiga kali sebelum pindah dan tiga kali sesudahnya sudah
    -- cukup untuk memegang kepemilikannya.
    for _ = 1, 3 do
        if not GAL.on then return false end
        fire("Collect", kunci)
        task.wait(0.12)
    end
    GAL.ke(tp + Vector3.new(0, 0, 6), 4)
    task.wait(0.25)
    for _ = 1, 3 do
        if not GAL.on then return false end
        fire("Collect", kunci)
        task.wait(0.12)
    end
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
    for _ = 1, 5 do
        if not GAL.on then return false end
        fire("Collect", kunci)
        task.wait(0.3)
    end
    GAL.ke(tp + Vector3.new(0, 0, 6), 4)
    task.wait(0.5)
    for _ = 1, 5 do
        if not GAL.on then return false end
        fire("Collect", kunci)
        task.wait(0.3)
    end
    pcall(function()
        hc.CFrame = CFrame.new(tp + Vector3.new(0, 3, 0))
        hc.AssemblyLinearVelocity = Vector3.new()
    end)
    task.wait(0.4)
    fire("Collect", kunci)
    task.wait(0.2)
    local b = hc.Position - tp
    fire("GiveUpOwnership", hc,
        string.format("~v%.4f,%.4f,%.4f", b.X, b.Y, b.Z))
    return GAL.tunggu(function() return GAL.beres(warna) end, 6,
        "kotak " .. warna)
end

-- Satu warna. Kotak dicoba satu per satu, mulai dari yang paling dekat ke
-- tempatnya, dan tiap kotak dicoba sentuhan dulu baru seretan.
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
    -- Penentunya catatan warna kita sendiri, atau bossnya memang sudah ada.
    -- Dulu tahap ini menunggu bossnya muncul, tapi bossnya baru lahir setelah
    -- pemain mendekat, jadi larian diam di tempat. Sekarang begitu tiga warna
    -- tercatat, tahap ini lulus dan tahap boss yang berangkat ke sana.
    if GAL.bossAda() then return true end
    for _, w in ipairs(GAL.warna) do
        if not GAL.beres(w) then return false end
    end
    return true
end

-- 5. Boss. Senjata terkuat dipegang dulu, sama seperti tahap musuh di
-- larian Corrupt.
GAL.BERKAS = "ArchHub/galeon_titik_boss.txt"

function GAL.simpanBoss()
    if not (typeof(writefile) == "function") then return end
    local g = GAL.geserBoss
    if not g then return end
    pcall(function()
        if typeof(isfolder) == "function" and typeof(makefolder) == "function"
            and not isfolder("ArchHub") then
            makefolder("ArchHub")
        end
        writefile(GAL.BERKAS,
            string.format("%.3f,%.3f,%.3f", g.X, g.Y, g.Z))
    end)
end

function GAL.muatBoss()
    if GAL.geserBoss then return GAL.geserBoss end
    if not (typeof(readfile) == "function" and typeof(isfile) == "function") then
        return nil
    end
    local ok, isi = pcall(function()
        if isfile(GAL.BERKAS) then return readfile(GAL.BERKAS) end
        return nil
    end)
    if not (ok and isi) then return nil end
    local x, y, z = string.match(tostring(isi),
        "(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)")
    if not x then return nil end
    GAL.geserBoss = Vector3.new(tonumber(x), tonumber(y), tonumber(z))
    return GAL.geserBoss
end

-- Petaknya disimpan sebagai geseran dari pangkal GhostGalleonInterior, bukan
-- koordinat mentah, supaya tetap benar kalau suatu saat galeonnya lahir di
-- tempat lain.
function GAL.rekamBoss()
    local hp = hrp()
    local d = GAL.dalam()
    local pangkal = GAL.titik(d)
    if not (hp and pangkal) then
        say("galeon: berdirilah di dalam galeon dulu")
        return false
    end
    GAL.geserBoss = hp.Position - pangkal
    GAL.simpanBoss()
    say("galeon: petak pemicu boss direkam")
    return true
end

function GAL.titikBoss()
    local g = GAL.geserBoss or GAL.muatBoss()
    local d = GAL.dalam()
    local pangkal = GAL.titik(d)
    if g and pangkal then return pangkal + g end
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
    -- Satu lompatan ke portal keluar. Di petak itulah bossnya ter-trigger,
    -- dan portalnya memang berdiri di lantai ruang boss, satu tinggi dengan
    -- titik boss. Jadi tidak perlu ditempuh bertahap sama sekali.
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

-- 6. Hadiah. Peti hadiah lahir di Workspace.Effects dengan prompt Unlock.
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

-- 7. Keluar lewat portal di dalam.
function GAL.tahapKeluar()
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
        if not GAL.diDalam() then return true end
        GAL.ke(pos, 6)
        task.wait(0.6)
        GAL.tekan(ex:FindFirstChildWhichIsA("ProximityPrompt", true))
        task.wait(1.2)
    end
    return not GAL.diDalam()
end

-- 8. Menunggu galeonnya tenggelam. Penandanya benda itu sendiri lenyap dari
-- Workspace, bukan hitungan waktu dan bukan tulisan notifikasi. Hitungan
-- mundurnya tetap dibaca, tapi hanya untuk ditampilkan di panel.
-- Tempat menunggu adalah depan lonceng, 7 stud dari sana, bukan base.
-- Sesudah keluar portal, karakter sempat tertarik balik ke titik boss, jadi
-- posisinya dijaga: tiap beberapa detik diperiksa dan dikembalikan kalau
-- sudah melenceng jauh atau naik lagi ke dalam galeon.
-- Titik berdiri di depan lonceng. Kalau saat saklar dinyalakan pemain sudah
-- berdiri di dekat loncengnya, posisi itulah yang direkam dan dipakai
-- seterusnya, karena pemain sendiri yang tahu petak mana yang enak. Kalau
-- tidak, titiknya dihitung: enam stud dari lonceng, lalu diturunkan ke lantai
-- lewat raycast ke bawah supaya tidak mendarat melayang atau di dalam tiang.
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
    GAL.kata("menunggu galeon tenggelam di depan lonceng")
    GAL.keLonceng()
    local b = GAL.lonceng()
    local titikB = GAL.titik(b)
    local cek = 0
    while GAL.on do
        if GAL.luar() == nil then return true end
        local hp = hrp()
        if hp and titikB then
            local jauh = (hp.Position - titikB).Magnitude
            if GAL.diDalam() or jauh > 60 then
                GAL.kata("kembali ke depan lonceng")
                GAL.keLonceng()
            end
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
    if not GAL.on then return "mati" end
    local t = GAL.URUT[GAL.tahap]
    return string.format("%s . %s", t and t[1] or "siap", GAL.pesan)
end
GAL.jamTampil = function()
    if not GAL.on then return "-" end
    return GAL.jam()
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
        pcall(function()
            if S.GalleonRun and not GAL.jalan then
                GAL.jalan, GAL.on = true, true
                GAL.putaran = GAL.putaran + 1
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
                    -- Satu putaran selesai, langsung berputar lagi tanpa
                    -- menunggu apa pun. Yang menahan adalah penanda di tahap
                    -- terakhir, yaitu galeonnya sudah lenyap.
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


-- ================= BAHAN =================
-- Dibangun dari rekaman 31 Desember 03:54, 8.365 baris. Temuan intinya:
--
--   * Tiap benda di DebrisField membawa atribut Item, Resource, dan Value.
--     Resource cuma ada tiga: "Wood", "Metal", dan "Goo" untuk Ghost Goo.
--     BonfireFuel menentukan ia bisa dibakar, Food menentukan ia bisa dimakan.
--   * StoreItem tidak memeriksa jarak. Di rekaman, barang di 265 stud masuk
--     tas 0,06 detik sesudah paketnya dikirim, dan jeda antar paket cuma
--     0,1 detik, jadi tidak mungkin didatangi. Karena itu seluruh fitur ini
--     berbasis radius, tanpa teleport sama sekali.
--   * DropItem tidak punya argumen. Ia menjatuhkan satu barang di posisi
--     pemain, jadi untuk mengolah, pemainnya yang harus berdiri di mesin.
--   * Grinder menerima apa pun ber-Resource, satu barang sekali jalan, tepat
--     3,0 detik. Titik masuknya folder Grinder.Grinding.
--   * Bonfire menerima apa pun ber-BonfireFuel, dan melahapnya dalam 0,28
--     detik, jadi jauh lebih cepat daripada grinder.
local MAT = { NAIK = 2.5, toolLama = nil,
              pesan = "mati", masuk = 0, olah = 0, bakar = 0,
              golongan = { Wood = 0, Metal = 0, Goo = 0 },
              -- Barang yang baru dijatuhkan, beserta kapan. Selama masih di
              -- daftar ini ia tidak disapu lagi. Laporan 31 Desember 05:49:
              -- barang yang baru keluar dan belum sempat terkirim ke mesin
              -- kadang masuk tas lagi, jadi berputar di tempat.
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

-- Golongan satu benda, dibaca dari atributnya sendiri. Model dan part sama
-- saja, karena atributnya menurun ke part di dalamnya.
function MAT.jenis(m)
    local r = m:GetAttribute("Resource")
    if type(r) == "string" and r ~= "" then return r end
    return nil
end

-- Peti jarahan. Di rekaman 31 Desember 04:47 ada 11 Small Crate dan 7 Big
-- Crate di dunia. Atributnya cuma Item, tanpa Resource dan tanpa
-- BonfireFuel, jadi ia bukan bahan melainkan wadah yang harus dibuka.
-- Dikenali dari ketiadaan dua atribut itu, bukan dari daftar nama, supaya
-- peti jenis baru ikut terbaca.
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

-- Saringan. Tiga bentuk, karena tiap fitur punya batasnya sendiri:
--
--   "pilih"  mengikuti centang di panel, dipakai Auto Sack.
--   "olah"   apa pun ber-Resource, karena cuma itu yang diterima grinder.
--   "bakar"  apa pun ber-BonfireFuel, karena cuma itu yang diterima campfire.
--
-- Dari rekaman: logam tidak punya BonfireFuel sama sekali, dan Gas Drum
-- maupun Small Gas Can tidak punya Resource. Jadi dua saringan terakhir
-- memang harus terpisah, tidak bisa disatukan.
function MAT.lolos(m, mode)
    local r = MAT.jenis(m)
    if mode == "bakar" then return MAT.bakarBisa(m) end
    -- Auto Scrap juga mengangkut peti, permintaan 31 Desember 04:52. Grinder
    -- menolaknya, tapi itu justru tidak masalah: ia dijatuhkan di lantai lalu
    -- dibuka, dan isinya yang berupa bahan ikut tersapu di putaran berikutnya.
    if mode == "olah" then return r ~= nil or MAT.petiKah(m) end
    if not r then return HID.sackFuel == true and MAT.bakarBisa(m) end
    if r == "Wood" and HID.sackWood then return true end
    if r == "Metal" and HID.sackMetal then return true end
    if r == "Goo" and HID.sackGoo then return true end
    if HID.sackFuel and MAT.bakarBisa(m) then return true end
    return false
end

-- Semua bahan di DebrisField dalam radius, terurut dari yang paling dekat.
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

-- Hitungan bahan dibaca dari buku catatan, bukan dihitung sendiri, supaya
-- angkanya selalu sama dengan yang dilihat pemain.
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

-- Mesin olah. Titik jatuhnya diambil dari bendanya sendiri, bukan dipatok
-- koordinat, supaya tetap benar kalau pulaunya berubah.
function MAT.mesin(nama)
    local si = Workspace:FindFirstChild("SpawnIsland")
    local b = si and si:FindFirstChild(nama)
    if not b then return nil, nil end
    local p = nil
    pcall(function() p = b:GetPivot().Position end)
    if not p then return b, nil end

    -- Tinggi jatuhnya satu angka saja, supaya gampang disetel saat uji coba.
    -- Rekaman 31 Desember 03:54 menunjukkan barang di dalam folder Grinding
    -- berdiri 2,6 stud di atas pivot, dan rekaman script pembanding 06:11
    -- melepas barangnya 3,6 stud di atasnya. Permintaan pengguna 06:15:
    -- pakai 2,5 dulu untuk pengujian.
    local naik = (nama == "Grinder") and MAT.NAIK or 6
    return b, p + Vector3.new(0, naik, 0)
end

-- Membuka peti yang baru dijatuhkan. Catatan 29 Desember 20:15 sudah
-- memastikan yang benar-benar membuka peti adalah picuan ProximityPrompt-nya,
-- dan OpenChest cuma pemeriksaan di sisi client. Jadi promptnya dulu, paket
-- itu cadangan.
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

-- ---------- antar jatuhan ke mesin ----------
-- Picunya bukan tombol, melainkan barang baru yang muncul di DebrisField
-- dekat pemain. Jadi ia bekerja baik saat Anda sendiri menekan F maupun saat
-- Auto Scrap yang menjatuhkannya.
--
-- Cara memindahkannya memakai alur Bring Items yang sudah terukur sejak
-- 29 Desember 09:02 dan tidak dibatasi jarak:
--
--   InvokeServer("AttemptDrag", part)   membalas true, part jadi milik kita
--   <CFrame part diubah ke titik mesin> murni di client, tanpa paket
--   FireServer("GiveUpOwnership", part, ~v0,0,0)
-- ---------- jalur Harpoon ----------
-- Temuan 31 Desember 06:11, dari rekaman script pembanding. AttemptDrag yang
-- dipakai di atas punya batas jarak, jadi barang yang jauh ditarik balik
-- server dan cuma meninggalkan jejak berbaris. Harpoon tidak punya batas itu.
-- Paketnya terekam apa adanya:
--
--   InvokeServer("ToolReplicator", "Harpoon", "Grab", <Model>, <Vector3 posisi
--   barang saat itu>)
--
-- Yang dikirim modelnya, bukan part, dan vektornya posisi barang itu sendiri,
-- bukan tujuan. Terbukti berhasil pada barang 520 stud jauhnya tanpa pemain
-- bergerak. Pelepasannya memakai GiveUpOwnership berargumen satu, tanpa
-- Vector3 kedua: dari 2247 paket di rekaman itu tidak ada satu pun yang
-- berargumen dua.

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

-- Harpoon harus benar-benar di tangan. Di rekaman, pegangan jarak jauh hanya
-- berhasil selama tool itu ada di dalam karakter, detik 5,63 sampai 26,91.
function MAT.pegangHarpoon()
    local t, ditangan = MAT.cariHarpoon()
    if not t then return false end
    if ditangan then return true end
    local c = char()
    if not c then return false end
    -- Tool yang sedang dipegang diingat, supaya bisa dikembalikan nanti.
    if MAT.toolLama == nil then
        for _, lain in ipairs(c:GetChildren()) do
            if lain:IsA("Tool") then MAT.toolLama = lain.Name break end
        end
    end
    pcall(function() t.Parent = c end)
    task.wait(0.15)
    local _, kini = MAT.cariHarpoon()
    return kini == true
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

-- Satu barang diantar ke mulut mesin dari jarak berapa pun. Script pembanding
-- menembakkan sampai 189 paket per barang tanpa memeriksa hasilnya; di sini
-- cukup diulang sampai barangnya benar-benar lenyap dari DebrisField.
function MAT.antarJauh(m, titik)
    if not (m and m.Parent and titik) then return false end
    MAT.tandai(m)
    for coba = 1, 6 do
        if not (alive and m.Parent) then break end
        if coba == 1 or (coba % 2) == 1 then
            MAT.tarik(m)
            -- Server butuh waktu memindahkan kepemilikannya. Tanpa jeda ini
            -- barang yang jauh cuma berkedip lalu ditarik balik.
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

-- Putaran jarak jauh. Tidak memakai tas sama sekali, dan pemain tidak perlu
-- pindah ke mesinnya. Barang diambil dari seluruh peta lalu diantar satu per
-- satu.
function MAT.jauhTerus(nama, label, mode, hidup)
    local _, titik = MAT.mesin(nama)
    if not titik then
        MAT.kata(nama .. " tidak ketemu di pulau")
        task.wait(3)
        return 0
    end
    if not MAT.pegangHarpoon() then
        MAT.kata("Harpoon tidak ada di tangan maupun di ransel")
        task.wait(3)
        return 0
    end

    -- Permintaan 31 Desember 06:50: tarik lebih banyak, dan jangan ada jeda
    -- diam. Jadi babak tarik dan babak lepas tidak lagi bergantian, melainkan
    -- berjalan bersamaan sebagai dua utas. Penarik terus menyisir peta dan
    -- memasukkan barang ke antrean; pelepas terus menyapu antrean itu dan
    -- melepas yang kepemilikannya sudah cukup umur. Tidak ada lagi saat
    -- kosong di antara keduanya.
    local n = 0
    local jalan = true
    MAT.antre = {}
    MAT.antreN = 0

    -- Umur minimal sebelum dilepas. Inilah pengganti jeda satu detik yang
    -- dulu menghentikan semuanya: sekarang yang menunggu hanya barang itu
    -- sendiri, bukan seluruh putaran.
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
                -- Yang membandel ditarik ulang, umurnya disetel mundur supaya
                -- ia dapat jeda kepemilikan lagi. Kalau sudah terlalu lama
                -- juga tidak masuk, ia dilepas dari antrean supaya tidak
                -- menyumbat tempat barang lain.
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

        MAT.pesan = string.format("%s jauh, %d ditarik, %d siap, %d terkirim",
            label, muda + sisa, sisa, n)
        if (os.clock() - (MAT.lapor or 0)) > 2 then
            MAT.lapor = os.clock()
            say("bahan: %s", MAT.pesan)
        end

        -- Harpoon bisa terlepas sendiri kalau pemain mati atau berganti tool.
        if not select(2, MAT.cariHarpoon()) then
            if not MAT.pegangHarpoon() then
                MAT.kata("Harpoon lepas dari tangan")
                task.wait(2)
            end
        end
        task.wait(0.1)
    end
    jalan = false
    MAT.antre = {}
    MAT.antreN = 0
    MAT.kembalikanTool()
    return n
end


-- ---------- Ladang Goo ----------
-- Temuan 31 Desember 08:06, dari rekaman di SquidIsland26. Menarik tuas
-- merah memunculkan ghost pirate, berapa kali pun diulang. Menarik tuas biru
-- menyelesaikan puzzle-nya dan mematikan ladangnya untuk selamanya, jadi
-- tuas biru sama sekali tidak boleh tersentuh.
--
-- Pembedanya bukan tuasnya. Semua lengan tuas berwarna (12,12,11), jadi
-- menilai dari situ mustahil. Yang berbeda kainnya, di
-- SquidLever.Handle.Cloth.Part: merah (170,0,0), biru (15,57,154).
--
-- Menarik tuas tidak mengirim paket apa pun, jadi satu-satunya jalan adalah
-- memicu promptnya, yang menahan 0,5 detik.

MAT.MERAH = Color3.fromRGB(170, 0, 0)

function MAT.warnaSama(a, b)
    if not (a and b) then return false end
    return math.abs(a.R - b.R) < 0.12
        and math.abs(a.G - b.G) < 0.12
        and math.abs(a.B - b.B) < 0.12
end

-- Pulau tuas dicari dari atributnya, bukan dari namanya, karena nomor
-- pulaunya berbeda di tiap dunia sedangkan atributnya tetap.
function MAT.pulauTuas()
    local ic = Workspace:FindFirstChild("IslandContainer")
    if not ic then return nil end
    local hp = hrp()
    local baik, dekat = nil, math.huge
    for _, pulau in ipairs(ic:GetChildren()) do
        local aksi = nil
        pcall(function() aksi = pulau:GetAttribute("Action") end)
        if aksi == "Lever" and pulau:FindFirstChild("LeverSpawns") then
            local pv = pivotOf(pulau)
            local d = (hp and pv) and (pv - hp.Position).Magnitude or 0
            if d < dekat then baik, dekat = pulau, d end
        end
    end
    return baik
end

-- Hanya tuas berkain merah yang masuk daftar. Tuas biru tidak pernah
-- terdaftar, jadi ia tidak mungkin tertarik walaupun putarannya salah hitung.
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
    -- Jangkauan promptnya 10 stud, jadi teleportnya harus benar-benar dekat.
    if DUNG.keTitik then DUNG.keTitik(t.p, 4) end
    task.wait(0.25)
    if type(fireproximityprompt) ~= "function" then
        MAT.kata("executor ini tidak punya fireproximityprompt")
        return false
    end
    -- Syarat garis pandang dimatikan, pelajaran dari konsol Corrupt
    -- 31 Desember 09:46: prompt yang terhalang tidak bisa dipicu sama sekali.
    pcall(function()
        if t.pr.RequiresLineOfSight then t.pr.RequiresLineOfSight = false end
    end)
    -- Promptnya menahan 0,5 detik. Argumen kedua memberitahu berapa lama
    -- tahanannya, supaya tidak perlu menunggu sendiri.
    local ok = pcall(fireproximityprompt, t.pr, 0.5)
    if not ok then ok = pcall(fireproximityprompt, t.pr) end
    return ok
end

-- Generator goo. Promptnya "Use" menahan 1 detik, dan tiap penekanan
-- memotong 1 Wood serta 1 Metal, jadi ia tidak gratis dan punya saklar
-- sendiri.
function MAT.generator()
    local si = Workspace:FindFirstChild("SpawnIsland")
    local cr = si and si:FindFirstChild("Crafted")
    local out = {}
    for _, b in ipairs(cr and cr:GetChildren() or {}) do
        if string.find(b.Name, "Goo Generator", 1, true) then
            local body = b:FindFirstChild("Body")
            local att = body and body:FindFirstChild("ACTIVATE")
            local pr = att and att:FindFirstChildWhichIsA("ProximityPrompt")
            if pr then out[#out+1] = { m = b, pr = pr, p = pivotOf(b) } end
        end
    end
    return out
end

-- Generator punya jeda produksi. Di rekaman 31 Desember 08:06, tiga
-- generator ditekan pada detik 17,40, 18,95, dan 20,47, dan ketiganya
-- memotong 1 kayu serta 1 logam. Ketiganya ditekan lagi pada detik 40,98,
-- 42,32, dan 43,04, dan kali itu tidak ada potongan sama sekali: penekanan
-- kedua ditolak karena mesinnya masih bekerja. Jadi jedanya lebih dari 23,5
-- detik, dan dalam 28 detik sesudah penekanan pertama belum ada lendir yang
-- keluar. Angka pastinya belum terukur, jadi dipakai 30 detik sebagai dugaan
-- yang aman: menekan terlalu cepat tidak merugikan, cuma ditolak.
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
    -- Kalau tidak ada yang siap, rotasi tuas tidak diganggu sama sekali:
    -- tidak ada teleport, tidak ada jeda.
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
        -- Paketnya juga dikirim langsung sebagai cadangan, karena di rekaman
        -- penekanan promptnya memang menghasilkan Interact berisi modelnya.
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
            -- Daftarnya disegarkan tiap putaran penuh, kalau-kalau pulaunya
            -- berganti atau tuasnya berubah.
            local lagi = MAT.tuasMerah(pulau)
            if #lagi > 0 then tuas = lagi end
        end
        local t = tuas[i]
        if t and t.m and t.m.Parent then
            if MAT.tarikTuas(t) then n = n + 1 end
        end

        MAT.ladang = n
        MAT.pesan = string.format("ladang goo, %d tuas merah, %d tarikan, %d generator",
            #tuas, n, MAT.gen or 0)
        if (os.clock() - (MAT.lapor or 0)) > 2 then
            MAT.lapor = os.clock()
            say("bahan: %s", MAT.pesan)
        end

        -- Ghost pirate lahir 0,12 sampai 0,15 detik sesudah tuas ditarik.
        -- Jedanya diberi kelonggaran supaya Auto Shot sempat mengenainya
        -- sebelum tuas berikutnya ditarik.
        task.wait(1.2)

        -- Permintaan 31 Desember 08:21: rotasi tuas yang diutamakan, dan
        -- generator cuma disinggahi tiap beberapa putaran penuh, karena
        -- produksinya memang lambat. Singgahnya juga cuma terjadi kalau ada
        -- generator yang jedanya sudah lewat, jadi putaran tuas tidak pernah
        -- berhenti sia-sia.
        -- Permintaan 31 Desember 08:24: satu saklar saja. Generator jadi
        -- bagian dari Ladang Goo, bukan fitur terpisah. Kalau di pulau Anda
        -- tidak ada Goo Generator sama sekali, MAT.genSiap mengembalikan
        -- daftar kosong dan putarannya murni tuas saja, tanpa perlu
        -- pengaturan apa pun.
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
    -- Bonfire cuma menerima yang bisa dibakar, grinder cuma yang ber-Resource.
    -- Mengantar yang salah berarti barangnya tergeletak sia-sia di sana.
    if nama == "Bonfire" then
        if not MAT.bakarBisa(m) then return false end
    else
        if MAT.jenis(m) == nil then return false end
    end
    -- Sejak 31 Desember 06:15 pengantarannya satu jalur saja, lewat Harpoon,
    -- karena jalur AttemptDrag punya batas jarak dan jalur ini tidak.
    if not MAT.pegangHarpoon() then return false end
    return MAT.antarJauh(m, titik)
end

do
    local df = Workspace:FindFirstChild("DebrisField")
    local function pasang(f)
        bind(f.ChildAdded, function(m)
            -- Ditandai lebih dulu, apa pun tujuannya, supaya sapuan tidak
            -- memungutnya kembali sebelum sempat terkirim ke mesin.
            if not alive then return end
            local hpA = hrp()
            local pA = partUtama(m)
            if hpA and pA and (pA.Position - hpA.Position).Magnitude <= 25 then
                MAT.tandai(m)
            end
            if HID.antarKe == "mati" then return end
            -- Dijadwalkan, bukan dikerjakan di dalam penangan sinyal, supaya
            -- atribut dan part-nya sempat lahir lebih dulu.
            task.delay(0.1, function()
                if not (alive and m.Parent) then return end
                if HID.antarKe == "mati" then return end
                local hp = hrp()
                local part = partUtama(m)
                if not (hp and part) then return end
                -- Hanya jatuhan di dekat pemain. Barang yang lahir di seberang
                -- peta bukan hasil mengeluarkan tas.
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
    return string.format("%s . kayu %d, logam %d, goo %d", MAT.pesan,
        MAT.golongan.Wood or 0, MAT.golongan.Metal or 0,
        MAT.golongan.Goo or 0)
end

-- ---------- sapuan ke tas ----------
-- Dipakai bertiga: Auto Sack menyapu sesuai centang, Auto Scrap menyapu yang
-- ber-Resource, Auto Bakar menyapu yang ber-BonfireFuel. Jadi tas terisi
-- terus sambil dikosongkan, bukan sekali isi lalu habis.
-- Daya tampung tas, dibaca dari atribut Max milik toolnya sendiri. Di
-- rekaman 31 Desember 03:54, "Old Sack" ber-Max 5. Itulah sebab alur lama
-- terasa menyimpan lama lalu menjatuhkan sedikit: sapuan mengirim ratusan
-- StoreItem, tapi server cuma menerima lima, sisanya ditolak diam-diam.
function MAT.muat()
    local c = char()
    local bp = LP:FindFirstChildOfClass("Backpack")
    for _, w in ipairs({ c, bp }) do
        for _, t in ipairs(w and w:GetChildren() or {}) do
            if t:IsA("Tool") and string.find(string.lower(t.Name), "sack", 1, true) then
                local m = t:GetAttribute("Max")
                if type(m) == "number" and m > 0 then return math.floor(m) end
            end
        end
    end
    return 5
end

-- Menyapu paling banyak sebanyak daya tampung tas, bukan semua yang
-- kelihatan. Dengan begitu tiap putaran singkat, dan isi tas langsung
-- dikeluarkan lagi sebelum sapuan berikutnya.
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

-- ---------- auto sack ----------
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

-- ---------- auto scrap dan auto bakar ----------
-- Keduanya memakai jalan yang sama: berdiri di mesinnya, lalu DropItem
-- berulang kali. DropItem tidak punya argumen, jadi urutan barang yang
-- keluar ditentukan server, bukan kita. Yang bisa kita atur cuma iramanya.
-- Pengosongan tanpa jeda. Permintaan 31 Desember 04:26: tiap barang yang
-- masuk tas langsung dikeluarkan lagi, terus-menerus sampai saklarnya
-- dimatikan. Jadi tidak ada lagi irama yang mengikuti kecepatan mesin.
--
-- Grinder cuma melahap satu barang tiap 3 detik, jadi barang yang keluar
-- lebih cepat daripada itu akan menumpuk di lantai sekitarnya. Itu tidak
-- hilang: tumpukannya tetap ditarik masuk satu per satu, cuma antreannya
-- yang memanjang. Bonfire jauh lebih cepat, 0,28 detik, jadi di sana
-- tumpukannya hampir tidak terasa.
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

function MAT.jalanTerus(nama, label, mode, hidup)
    -- Permintaan 31 Desember 06:15: Auto Scrap dan Auto Bakar ikut memakai
    -- jalur Harpoon, jadi bisa bekerja dari mana saja di peta tanpa pemain
    -- perlu berdiri di dekat mesinnya.
    if HID.antarJauh then
        return MAT.jauhTerus(nama, label, mode, hidup)
    end
    local b, titik = MAT.mesin(nama)
    if not titik then
        MAT.kata(nama .. " tidak ketemu di pulau")
        task.wait(3)
        return 0
    end
    if DUNG.keTitik then DUNG.keTitik(titik, 3) end
    task.wait(0.8)
    if not MAT.pegangTas() then
        MAT.kata("tas tidak ada di tangan maupun di ransel")
        task.wait(3)
        return 0
    end

    local n = 0
    local hampa = 0
    while alive and hidup() do
        -- Satu muatan tas, langsung dikeluarkan lagi. Tas cuma muat beberapa
        -- barang, jadi menyapu lebih dari itu percuma: paketnya ditolak
        -- server dan putarannya jadi panjang tanpa hasil.
        local muat = MAT.muat()
        local masuk = MAT.sapu(mode, hidup, muat)
        if masuk == 0 then
            hampa = hampa + 1
        else
            hampa = 0
        end

        -- DropItem punya langkah tersendiri di server. Di rekaman, jatuhan
        -- beruntun berjarak sekitar 0,25 detik, jadi itu yang dipakai.
        -- Satu lebih banyak daripada yang masuk, untuk menguras sisa.
        for _ = 1, masuk + 1 do
            if not (alive and hidup()) then break end
            fire("DropItem")
            n = n + 1
            task.wait(0.25)
        end
        -- Peti yang baru jatuh dibuka di tempat, supaya isinya ikut tersapu
        -- di putaran berikutnya. Hanya untuk grinder, karena campfire tidak
        -- pernah mengangkut peti.
        if nama == "Grinder" then
            MAT.bukaPeti(30)
        end

        -- Putarannya cepat, jadi pesannya cuma ditaruh di panel. say()
        -- dipanggil paling sering tiap dua detik, supaya log tidak banjir.
        MAT.pesan = string.format("%s, muat %d, %d masuk, %d keluar", label,
            muat, masuk, n)
        if (os.clock() - (MAT.lapor or 0)) > 2 then
            MAT.lapor = os.clock()
            say("bahan: %s", MAT.pesan)
        end

        -- Kalau sepuluh putaran berturut-turut tidak ada bahan sama sekali,
        -- peta memang sedang kosong. Iramanya dikendurkan supaya tidak
        -- membanjiri server dengan paket sia-sia, tapi fiturnya tidak mati.
        if hampa >= 10 then
            task.wait(3)
        else
            task.wait(0.05)
        end

        -- Posisi dijaga, kalau-kalau pemain terdorong menjauh dari mesinnya.
        local hp = hrp()
        if hp and (hp.Position - titik).Magnitude > 25 then
            if DUNG.keTitik then DUNG.keTitik(titik, 3) end
            task.wait(0.4)
        end
    end
    return n
end

task.spawn(function()
    while alive do
        if S.AutoScrap then
            -- Grinder makan tepat 3,0 detik per barang di rekaman, jadi
            -- jedanya 3,2 supaya tidak menumpuk di lantai.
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
            -- Bonfire melahap dalam 0,28 detik, jadi iramanya bisa jauh
            -- lebih rapat daripada grinder.
            MAT.bakar = MAT.bakar + (MAT.jalanTerus("Bonfire", "campfire",
                "bakar", function() return S.AutoBakar end) or 0)
            task.wait(0.5)
        else
            task.wait(0.5)
        end
    end
end)

task.spawn(function()
    while alive do
        pcall(MAT.bacaJumlah)
        -- Penanda dibersihkan berkala, supaya tabelnya tidak tumbuh terus
        -- dan tidak menahan benda yang sudah lenyap.
        pcall(function()
            local kini = os.clock()
            for m, t in pairs(MAT.jangan) do
                if (kini - t) > MAT.SABAR or not m.Parent then
                    MAT.jangan[m] = nil
                end
            end
        end)
        task.wait(2)
    end
end)

-- ================= ANTI AFK =================
-- Roblox menendang pemain yang 20 menit tidak menyentuh apa pun. Larian
-- panjang seperti Galeon Jalur Penuh berjalan tanpa tangan di papan ketik,
-- jadi tanpa ini sesinya putus di tengah jalan.
local AFK = { jumlah = 0, akhir = 0, mati = {} }

-- Dua lapis. Yang pertama menonaktifkan sambungan Idled milik skrip bawaan
-- game, kalau executornya punya getconnections. Itu yang paling pasti, karena
-- hitungan menganggurnya tidak pernah sampai ke penendang.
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

-- Lapis kedua, sentuhan palsu lewat VirtualUser saat Idled tetap menyala.
-- Klik kanan di titik nol tidak mengenai apa pun di dunia, jadi aman.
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
    return string.format("%d sentuhan, %.0f menit lalu", AFK.jumlah,
        (os.clock() - AFK.akhir) / 60)
end

-- Pengukur damage. Paket sekarang dikirim tanpa menunggu, jadi penurunan HP
-- musuh tidak bisa lagi diukur tepat sesudah tiap paket. Pengukurannya
-- dipindah ke sini: HP semua musuh dibandingkan tiap 0,12 detik, lalu
-- penurunannya dibagi jumlah paket yang lolos untuk menaksir damage per paket.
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
                                -- batas sekarat ditebak dari damage nyata senjata
                                -- lain, bukan cuma dari attribute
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

    -- Satu paket, satu titik. InvokeServer menunggu balasan server, jadi kalau
    -- dipanggil berurutan laju kita dibatasi waktu bolak-balik jaringan, sekitar
    -- sepuluh paket per detik. Rekaman script lain memperlihatkan beberapa paket
    -- berangkat pada cap waktu yang sama, jadi tiap paket dikirim di utas sendiri
    -- dan balasannya dihitung di situ juga.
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

    -- Utas tetap. Tanpa Anti Lag tiap paket lahir di utas sekali pakai, dan
    -- pada laju penuh itu ratusan utas per detik yang dibuat lalu dibuang.
    -- Dengan Anti Lag delapan pengirim hidup terus dan mengambil antrean, jadi
    -- jumlah paket per detik persis sama tapi tidak ada lagi ledakan utas.
    local function antar(tool, inst)
        if not S.AntiLag then
            task.spawn(kirim, tool, inst)
            return
        end
        local q = ALAG.antre
        if #q >= ALAG.antreMaks then
            -- Katup pengaman. Antrean hanya sepanjang ini kalau server memang
            -- sedang tidak melayani, dan paket yang menumpuk di situ pun sudah
            -- pasti ditolak. Jumlahnya dicatat supaya terlihat di baris laju.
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
                    -- Saat saklarnya mati, pengirim ini tidur panjang dan
                    -- tidak ikut membebani apa pun.
                    task.wait(S.AntiLag and 0.03 or 0.25)
                end
            end
        end)
    end

    while alive do
        local ok, err = pcall(function()
            if not S.AutoShot then task.wait(0.3) return end
            if tanganManual and not gunOf(char()) then
                -- Pemain sedang mengatur isi tangannya sendiri, misalnya
                -- mengosongkan tangan untuk drag and drop. Script tidak
                -- memegang apa pun dan tidak menembak. Kalau pemain memegang
                -- senjata sendiri, auto shot tetap jalan dengan senjata itu.
                mode = "tangan manual"
                task.wait(0.3)
                return
            end
            if not network() then mode = "no network"; task.wait(1) return end

            local h = hum()
            if not h or h.Health <= 0 then task.wait(0.5) return end

            local tool = pickGun()
            if not tool then mode = "tidak ada senjata"; task.wait(0.5) return end
            if not S.ExploitWeapon and gunBusy(tool) then
                mode = "senjata sibuk"; task.wait(0.1) return
            end

            local list = enemyList()
            if #list == 0 then
                -- Musuh habis, sesi tembak selesai. Permintaan 29 Desember:
                -- apa pun keadaannya, penutup sesi harus sniper, jadi ini tidak
                -- lagi bergantung pada saklar Last Hit.
                --
                -- Syarat tembakAkhir > 0 ditambahkan 29 Desember 19:57. Tanpa
                -- itu, auto load yang menyalakan Auto Shot sejak detik pertama
                -- langsung terbaca sebagai "sesi selesai", padahal sesinya
                -- belum pernah dimulai, dan sniper diambil begitu saja.
                if tembakAkhir > 0 then
                    local f = finishGun()
                    if f and f.Parent ~= char() then pakaiTool(f) end
                end
                mode = "tidak ada musuh"
                task.wait(0.4)
                return
            end

            if os.clock() < nextShot then
                -- Dulu loop bangun 50 kali per detik hanya untuk melihat
                -- jamnya belum waktunya. Dengan Anti Lag ia tidur tepat
                -- sampai siklus berikutnya, jadi temponya sama persis tapi
                -- bangunnya sepersepuluhnya.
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
                -- Diukur dari rekaman script pihak ketiga: server meloloskan
                -- sekitar dua paket tiap tick 0,1 detik dan menolak sisanya
                -- dengan `false`. Penolakan tidak kena hukuman apa pun, tidak
                -- memakan magasin, dan tidak menunda paket berikutnya. Jadi
                -- cara tercepat adalah mengirim terus tanpa jeda dan membiarkan
                -- server yang menyaring, bukan menunggu giliran seperti dulu.
                local n = math.min(#list, math.max(1, math.floor(MAX_TARGETS)))

                -- Mode estafet. Dulu begitu ada satu musuh sekarat, seluruh
                -- siklus dipakai sniper dan senjata lain nganggur. Saat melawan
                -- banyak kroco hampir selalu ada yang sekarat, jadi praktis
                -- semuanya jadi siklus sniper, dan kapasitas sniper yang
                -- terbatas itu habis buat menggerus, bukan buat membunuh.
                --
                -- Sekarang sniper hanya masuk pada musuh yang pasti mati dalam
                -- satu paket, dan hanya sekali tiap beberapa siklus. Sisanya
                -- senjata penggerus yang bekerja ke banyak musuh sekaligus.
                -- Sniper dipakai kalau Last Hit menyala, dan juga selalu saat
                -- tinggal satu musuh, karena paket itulah penutup sesinya.
                local pamungkas = (LAST_HIT or #list <= 1) and finishGun() or nil
                local tutup = {}
                if pamungkas then
                    local satuPaket = dmgOf(pamungkas)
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
                    -- Giliran sniper: satu paket per musuh, tanpa diulang,
                    -- karena paket kedua ke musuh yang sama sudah pasti mubazir.
                    local t2 = pakaiTool(pamungkas)
                    if t2 then tool = t2 end
                    local n2 = math.min(#tutup, n)
                    for k = 1, n2 do
                        if not (alive and S.AutoShot) then break end
                        antar(tool, tutup[k].inst)
                    end
                    mode = "tutup " .. n2 .. " dengan " .. pamungkas.Name
                else
                    -- Giliran menggerus. Rotasi berjalan terus tiap siklus dan
                    -- semua senjata ikut, sniper termasuk, supaya jatah tembak
                    -- tiap senjata terpakai dan tidak ada yang nganggur. Yang
                    -- dijaga cuma satu: musuh yang sudah mau mati tidak digerus
                    -- senjata lain, supaya kill-nya tetap jatuh ke sniper.
                    if ROTASI_GUN then
                        -- Putaran dipersempit jadi dua senjata dengan damage
                        -- tertinggi yang sedang dimiliki, dan satu saja kalau
                        -- memang punya satu. Daftarnya sudah urut dari damage
                        -- terbesar, dan dihitung ulang tiap siklus dari tangan
                        -- dan tas, jadi begitu dapat senjata lebih kuat di
                        -- tengah permainan putarannya ikut berpindah sendiri.
                        -- Permintaan 30 Desember 17:24, menggantikan preset
                        -- yang dulu harus dipilih manual.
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
                    mode = "rotasi " .. tostring(tool.Name)
                end
            else
                -- Mode pintar dan sapu: satu paket banyak titik, damage dibagi
                -- rata. Tetap tanpa jeda, karena penolakan juga tidak dihukum.
                local grup = select(1, pilihTarget(list, paket))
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
                mode = "auto shot " .. SHOT_MODE
            end

            -- Laporan dirangkum tiap dua detik, karena pada laju ini satu baris
            -- per paket akan membanjiri panel.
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
        if not ok then mode = "err"; say("%s", tostring(err)) end
        task.wait(0.02)
    end
end)

-- Senjata yang dipegang saat menganggur. Pengembalian di dalam loop tembak
-- tidak cukup, karena loop itu sering keluar lebih awal: saat senjata sedang
-- isi ulang, atau saat masih ada burung dan hiu jauh yang membuat daftar musuh
-- tidak pernah benar-benar kosong. Jadi patokannya waktu tembakan terakhir:
-- satu setengah detik tanpa menembak berarti menganggur, dan senjata pamungkas
-- dikembalikan ke tangan.
task.spawn(function()
    while alive do
        pcall(function()
            if S.AutoShot and LAST_HIT and not tanganManual
                and tembakAkhir > 0
                and (os.clock() - tembakAkhir) > 1.5 then
                local f = finishGun()
                if f and f.Parent ~= char() then pakaiTool(f) end
            end
        end)
        task.wait(0.4)
    end
end)

-- ================= BOOST FPS =================
-- Berbeda dari Anti Lag, yang cuma hidup selagi Auto Shot menyala dan hanya
-- memangkas efek yang baru lahir, Boost FPS berlaku kapan saja dan juga
-- menyentuh yang sudah ada. Permintaan 30 Desember 20:40.
--
-- Semua yang diubah dicatat nilai aslinya, jadi mematikan saklarnya
-- mengembalikan keadaan tanpa perlu rejoin.
--
-- Satu hal yang tidak pernah disentuh di level mana pun: isi folder Puzzles
-- di dungeon Corrupt. Pemecah peragaan membaca kotak di Screen.SurfaceGui.Menu
-- dan lampunya ikut jadi penanda, jadi mematikannya akan merusak fitur yang
-- justru baru dibenahi.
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

-- Level ringan. Lighting, air, dan kualitas render.
function BOOST.ringan()
    if BOOST.lite then return end
    local L = { pasca = {}, udara = {} }
    L.bayang = Lighting.GlobalShadows
    pcall(function() Lighting.GlobalShadows = false end)
    for _, e in ipairs(Lighting:GetChildren()) do
        -- ColorCorrectionEffect sengaja dilewati. Game laut memakainya untuk
        -- menurunkan kecerahan dan menaikkan kontras, jadi mematikannya
        -- membuat layar jadi mentah dan menyilaukan, dilaporkan 30 Desember
        -- 21:05. Efek ini sendiri hampir tidak makan tenaga, jadi hampir
        -- tidak ada FPS yang didapat dari mematikannya.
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

-- Level sedang. Satu sapuan ke seluruh Workspace, dicicil per 400 benda
-- supaya layar tidak membeku saat saklarnya baru dinyalakan.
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

-- Yang lahir sesudah sapuan ikut dipangkas, selama level sedang menyala.
bind(Workspace.DescendantAdded, function(d)
    if not (BOOST.on and BOOST.lvl == "sedang") then return end
    pcall(BOOST.matikan, d, BOOST.puzzle())
end)

-- Penghitung FPS untuk baris kaki panel.
bind(RunS.Heartbeat, function()
    BOOST.nF = BOOST.nF + 1
    local now = os.clock()
    local lama = now - BOOST.nT
    if lama >= 1 then
        BOOST.fps = BOOST.nF / lama
        BOOST.nF, BOOST.nT = 0, now
    end
end)

task.spawn(function()
    while alive do
        pcall(function()
            local mau = S.BoostFPS
            local lvl = tostring(HID.boostLevel or "sedang")
            if mau and BOOST.on and lvl ~= BOOST.lvl then
                -- Level diganti selagi menyala: dipulihkan dulu, lalu
                -- putaran berikutnya memasangnya lagi dengan level baru.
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
        task.wait(0.5)
    end
end)


-- ================= ANTI LAG, SISI TAMPILAN =================
-- Tiap paket yang lolos membuat server memunculkan kilatan, suara, dan partikel
-- di klien. Damage dihitung sepenuhnya di server, jadi memangkas semua ini tidak
-- mengurangi apa pun selain pemandangan. Yang dipangkas hanya yang lahir selagi
-- Anti Lag dan Auto Shot sama-sama menyala, jadi asap api unggun dan efek lama
-- tetap utuh, dan begitu saklarnya dimatikan semuanya kembali seperti biasa.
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
            -- Suara tembakan bukan dibungkam seluruhnya, hanya dibatasi
            -- jumlahnya per detik, supaya puluhan letusan tidak menumpuk
            -- jadi satu dengung. Yang pertama-pertama tetap terdengar.
            local now = os.clock()
            if now - suaraDtk >= 1 then suaraDtk, suaraN = now, 0 end
            suaraN = suaraN + 1
            if suaraN > ALAG.suaraMaks then pcall(function() d.Volume = 0 end) end
        end
    end)

    -- Air bergelombang dan memantul adalah salah satu yang paling mahal di
    -- game laut, dan selama baku tembak layarnya penuh musuh, bukan laut.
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

-- ================= MAIN LOOP =================
task.spawn(function()
    while alive do
        local ok, err = pcall(function()
            if not S.Chest then mode = "idle"; task.wait(0.4); return end
            if not network() then mode = "no network"; task.wait(1); return end
            if o2Guard() then return end

            local targets = chestTargets()
            if #targets == 0 then
                mode = "no chests in range"
                task.wait(1)
                return
            end
            mode = "chests"
            openOne(targets[1])
        end)
        if not ok then mode = "err"; say("%s", tostring(err)) end
        task.wait(0.15)
    end
end)

-- ================= GUI (ArchHub) =================
-- Palet laut dalam, dirombak 30 Desember 10:30. Yang lama abu kebiruan netral
-- dan tidak ada hubungannya dengan gamenya. Yang ini mengambil biru kehijauan
-- air dalam untuk latar, dan kuningan tembaga untuk aksen, warna logam kapal.
local T = {
    bg    = Color3.fromRGB(10, 22, 30),
    side  = Color3.fromRGB(7, 16, 22),
    card  = Color3.fromRGB(18, 36, 46),
    card2 = Color3.fromRGB(26, 50, 62),
    text  = Color3.fromRGB(226, 240, 243),
    -- Dicerahkan 30 Desember 10:39: pengguna minta tidak ada teks gelap.
    -- Ini warna keterangan, dan yang lama terlalu redup di atas kartu.
    dim   = Color3.fromRGB(186, 208, 216),
    acc   = Color3.fromRGB(226, 170, 84),
    ok    = Color3.fromRGB(94, 214, 170),
    -- Dinaikkan 1 Januari 03:18 dari RGB 58,86,100. Yang lama cuma 2,05
    -- banding 1 terhadap latar kartu, sedangkan WCAG 1.4.11 meminta minimal
    -- 3 banding 1 untuk komponen antarmuka, dan tuas adalah komponen
    -- antarmuka. Yang sekarang 3,67 banding 1.
    off   = Color3.fromRGB(92, 126, 142),
    line  = Color3.fromRGB(32, 60, 74),
    -- biru pucat untuk nilai dan angka, supaya tidak semuanya kuningan
    cool  = Color3.fromRGB(122, 196, 220),
}

-- Lencana ArchHub. Kosongkan untuk memakai lambang yang digambar sendiri dari
-- komponen panel, yaitu huruf A dengan ombak melintanginya. Isi dengan
-- "rbxassetid://..." kalau berkas PNG di folder ikon sudah diunggah ke Roblox
-- lewat Creator Dashboard, dan lambangnya akan dipakai di dua tempat
-- sekaligus: lencana di baris judul dan inti orb. Dibuat 1 Januari 03:32.
-- Diunggah pengguna 1 Januari 05:38. Id pertama, 78048362974670, ternyata
-- bertipe stiker dan bukan gambar, jadi ImageLabel tidak pernah memuatnya dan
-- yang terlihat cuma lingkaran gelap. Diganti id gambarnya 1 Januari 06:44.
-- Diperiksa ulang 1 Januari 13:05, dan sebabnya ketemu. Dokumentasi Roblox
-- menyebutkan bahwa aset yang diimpor bersifat privat secara bawaan, dan baru
-- bisa dipakai siapa pun sesudah didistribusikan. Script ini berjalan di dalam
-- experience milik orang lain, jadi aset privat milik akun pengunggah memang
-- ditolak, dan itu bukan kekeliruan kode. Dua sebab lain bisa menumpuk: ID
-- Decal atau Sticker bukan ID gambar, dan aset baru menunggu moderasi.
--
-- Karena itu sumbernya sekarang berantai. rbxthumb meminta thumbnail asetnya,
-- bukan berkas gambarnya, dan jalur itu tidak menuntut kepemilikan, jadi ia
-- jalan di tempat rbxassetid ditolak. Ukuran yang didukung cuma 150 dan 420
-- piksel, dan orb ini 62 sampai 72 piksel, jadi 150 sudah lebih dari cukup.
-- Kalau dua-duanya gagal, lambang yang digambar sendiri dari Frame tetap
-- terpakai, persis seperti sebelum ada aset sama sekali.
local IKON_ID = "86251509063799"
local IKON = (IKON_ID ~= "") and ("rbxassetid://" .. IKON_ID) or ""
local IKON_SUMBER = {}
if IKON_ID ~= "" then
    IKON_SUMBER[1] = "rbxassetid://" .. IKON_ID
    IKON_SUMBER[2] = "rbxthumb://type=Asset&id=" .. IKON_ID .. "&w=150&h=150"
end

-- Hasil percobaan terakhir, ditampilkan apa adanya di kartu Info tab
-- Pengaturan. Dulu pemuatan gambar cuma diperiksa lewat IsLoaded selama 8
-- detik lalu menyerah diam-diam, jadi saat lambangnya tidak muncul tidak ada
-- yang bisa membedakan aset privat, jenis aset keliru, atau moderasi yang
-- belum selesai. Sekarang ContentProvider yang ditanya, dan sebabnya dicatat.
local IKONWARTA = { status = "belum dicoba", sumber = "-" }

-- Mencoba tiap sumber berurutan sampai ada yang termuat. Dipakai dua tempat:
-- lencana di baris judul dan inti orb.
local function pasangIkon(img, selesai)
    if #IKON_SUMBER == 0 then return end
    task.spawn(function()
        local CP = game:GetService("ContentProvider")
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
-- Daftar pilihan yang mengambang perlu urutan gambar yang dihitung antar
-- saudara, supaya satu cabang bisa naik di atas cabang lain.
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
tempel(sg)

local m = Instance.new("Frame")
m.Size = UDim2.fromOffset(640, 524)
m.Position = UDim2.fromOffset(60, 60)
m.BackgroundColor3 = T.bg
m.BorderSizePixel = 0
m.Active = true
-- Mulai di tengah dihitung ukurPanel di bawah. Nilai di sini cuma sementara
-- supaya panel tidak sempat terlihat di pojok pada satu bingkai pertama.
m.Parent = sg
-- Satu-satunya pengatur besar kecil panel, dan ia lahir bersama panelnya
-- supaya ukurPanel di bawah bisa langsung memakainya. Seluruh isi panel
-- dirancang pada satu kanvas tetap, lalu di perangkat lain kanvas itu
-- diperkecil utuh lewat UIScale ini, seperti menyeret sudut kotak grup di
-- Canva. Dulu UIScale-nya dibuat mendadak oleh geser Skala Panel, jadi cuma
-- pengguna yang bisa menggerakkannya.
local mSkala = Instance.new("UIScale", m)
mSkala.Scale = 1
Instance.new("UICorner", m).CornerRadius = UDim.new(0, 16)
local mstroke = Instance.new("UIStroke", m)
mstroke.Color = T.line
mstroke.Thickness = 1

-- Ukuran panel mengikuti layar, bukan angka tetap. Di layar sentuh panel dibuat
-- hampir selebar layar dan kontrolnya diperbesar, karena jari butuh sasaran yang
-- lebih besar daripada kursor. Flag sentuh disimpan sebagai attribute supaya
-- komponen di bawah bisa membacanya tanpa variabel baru.
sg:SetAttribute("Sentuh", UIS.TouchEnabled and not UIS.KeyboardEnabled)
m.BackgroundTransparency = 0.18

local function ukurPanel()
    local cam = Workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1366, 768)
    local sentuh = sg:GetAttribute("Sentuh") == true

    -- Kelas perangkat. Pembedanya layar sentuh dan sisi pendek layar: hp
    -- dalam posisi mendatar sisi pendeknya di bawah 600 titik, tablet di
    -- atasnya. Konsol dipisah sendiri karena layarnya dilihat dari jauh,
    -- jadi hurufnya yang paling besar.
    local jauh = false
    pcall(function()
        jauh = game:GetService("GuiService"):IsTenFootInterface()
    end)
    -- Pembedanya perbandingan sisi, bukan jumlah piksel. Dulu hp dikenali
    -- dari sisi pendek di bawah 600 titik, dan itu keliru: Roblox Android
    -- melaporkan piksel sebenarnya, jadi hp 2400 kali 1080 pun sisi
    -- pendeknya 1080 dan ikut terbaca sebagai tablet. Perbandingan sisi tidak
    -- terpengaruh kerapatan layar: hp mendatar hampir selalu 1,85 ke atas,
    -- sering 2,2, sedangkan tablet 1,33 sampai 1,6. Diperbaiki 1 Januari
    -- 06:15.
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

    -- ---------- satu kanvas, satu pengali ----------
    -- Panel dirancang pada satu kanvas tetap 883 kali 760, yaitu ukuran
    -- persis yang dipakai pengguna di laptop 1920 kali 1057 waktu rancangan
    -- ini dipatok, 1 Januari 07:36. Tidak ada lagi lebar, tinggi, huruf,
    -- atau tinggi kartu yang dihitung ulang per perangkat. Di layar lain
    -- seluruh panel diperlakukan sebagai satu benda dan diperkecil utuh
    -- lewat UIScale, seperti menyeret sudut kotak grup di Canva.
    --
    -- Cara lama menghitung ulang tiap bagian sendiri-sendiri, dan hasilnya
    -- bukan panel yang sama dalam ukuran lain, melainkan panel yang berbeda.
    -- Terlihat di tangkapan layar hp 1 Januari 07:26: baris judul memakan
    -- hampir sepertiga tinggi panel, sidebar cuma memuat empat tab dari
    -- delapan, judul geser terpotong jadi "Mov..." dan "Fly...", dan baris
    -- keadaan di kaki pecah jadi dua baris. Sekarang bentuknya sama persis
    -- di mana saja, cuma besarnya yang berbeda.
    local KANVAS_W, KANVAS_H = 883, 760
    local muat = 1
    pcall(function()
        local vx, vy = vp.X, vp.Y
        if type(vx) == "number" and type(vy) == "number"
            and vx > 0 and vy > 0 then
            muat = math.min(vx * 0.98 / KANVAS_W, vy * 0.94 / KANVAS_H)
        end
    end)
    -- Pagar atasnya 1,12. Kanvasnya memang dipatok dari tampilan laptop,
    -- tapi pengguna minta didekatkan sedikit, 1 Januari 07:49, jadi semua
    -- perangkat boleh membesar sampai 12 persen di atas kanvas selama
    -- layarnya masih muat. Tanpa pagar sama sekali, laptop acuannya akan
    -- melar jadi 1,31 kali dan panelnya hampir memenuhi layar.
    muat = math.clamp(muat, 0.35, 1.12)
    sg:SetAttribute("Alat", alat)
    sg:SetAttribute("Muat", math.floor(muat * 100 + 0.5) / 100)
    -- Huruf dan tinggi kartu sekarang angka tetap, diambil dari tampilan
    -- laptop yang dipatok itu. Keduanya tetap tinggal di atribut supaya
    -- puluhan pemanggil di bawah tidak perlu diubah satu per satu.
    sg:SetAttribute("Skala", 1.12)
    sg:SetAttribute("Kartu", 1.05)

    local total = muat * (sg:GetAttribute("SkalaUser") or 1)
    mSkala.Scale = total
    if m:GetAttribute("Lipat") == true then return end
    m.Size = UDim2.fromOffset(KANVAS_W, KANVAS_H)
    -- Yang dipakai menengahkan adalah ukuran setelah diperkecil, bukan
    -- ukuran kanvasnya, karena UIScale mengecilkan panel dari sudut kiri
    -- atasnya dan tidak mengubah Size yang tertulis.
    local px, py = 8, 8
    pcall(function()
        px = math.floor((vp.X - KANVAS_W * total) / 2)
        py = math.floor((vp.Y - KANVAS_H * total) / 2)
    end)
    if m:GetAttribute("Digeser") ~= true then
        m.Position = UDim2.fromOffset(math.max(8, px), math.max(8, py))
    end
end
ukurPanel()
do
    local cam = Workspace.CurrentCamera
    if cam then
        bind(cam:GetPropertyChangedSignal("ViewportSize"), ukurPanel)
    end
    bind(sg:GetAttributeChangedSignal("PaksaAlat"), ukurPanel)
    -- Geser Skala Panel cuma menulis atribut ini; ukurPanel yang memasang
    -- angkanya ke UIScale, supaya pengali perangkat dan pengali pengguna
    -- selalu dikalikan di satu tempat saja.
    bind(sg:GetAttributeChangedSignal("SkalaUser"), ukurPanel)
    bind(Workspace:GetPropertyChangedSignal("CurrentCamera"), function()
        local c = Workspace.CurrentCamera
        if c then bind(c:GetPropertyChangedSignal("ViewportSize"), ukurPanel) end
        ukurPanel()
    end)
end

-- Pengali huruf dipakai dari sini ke bawah, termasuk oleh baris judul.
-- Dulu ia lahir jauh di bawah, jadi judul, versi, lencana, dan baris kaki
-- ditulis dengan angka mentah dan tidak ikut besar-kecil antar perangkat.
local function skalaHuruf(size)
    -- Pengalinya dihitung ukurPanel dari lebar panel dan kelas perangkatnya.
    -- 1,25 cuma cadangan kalau atributnya belum sempat ditulis.
    local s = sg:GetAttribute("Skala") or 1.25
    return math.max(9, math.floor(size * s + 0.5))
end

-- ---------- HUD kecil ----------
-- Panel tempel yang ringan: jumlah musuh di dalam jangkauan auto shot, bukti
-- tumpukan pasif senjata pamungkas, dan laju paket yang lolos server. Sengaja
-- kecil dan setengah tembus pandang supaya tidak menutupi layar. Bisa digeser,
-- dan tombol H menyembunyikannya.
local hud = Instance.new("Frame")
hud.Size = UDim2.fromOffset(212, 76)
hud.Position = UDim2.new(1, -210, 0, 12)
hud.BackgroundColor3 = T.bg
hud.BackgroundTransparency = 0.3
hud.BorderSizePixel = 0
hud.Active = true
hud.Visible = false   -- bawaan mati, permintaan 29 Desember. Tombol H menyalakan.
hud.Parent = sg
Instance.new("UICorner", hud).CornerRadius = UDim.new(0, 8)
local hstroke = Instance.new("UIStroke", hud)
hstroke.Color = Color3.fromRGB(58, 65, 76)
hstroke.Thickness = 1
hstroke.Transparency = 0.4

local hudTxt = Instance.new("TextLabel")
hudTxt.Size = UDim2.new(1, -16, 1, -10)
hudTxt.Position = UDim2.fromOffset(9, 6)
hudTxt.BackgroundTransparency = 1
hudTxt.Font = Enum.Font.GothamBold
hudTxt.TextSize = 11
hudTxt.TextColor3 = T.text
hudTxt.TextXAlignment = Enum.TextXAlignment.Left
hudTxt.TextYAlignment = Enum.TextYAlignment.Top
hudTxt.RichText = true
hudTxt.Text = ""
hudTxt.Parent = hud

do
    local geser, awal, mula = false, nil, nil
    hud.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
            geser, awal, mula = true, i.Position, hud.Position
        end
    end)
    hud.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1
            or i.UserInputType == Enum.UserInputType.Touch then
            geser = false
        end
    end)
    bind(UIS.InputChanged, function(i)
        if geser and (i.UserInputType == Enum.UserInputType.MouseMovement
            or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - awal
            hud.Position = UDim2.new(mula.X.Scale, mula.X.Offset + d.X,
                                     mula.Y.Scale, mula.Y.Offset + d.Y)
        end
    end)
end

local nextHud = 0
bind(RunS.Heartbeat, function()
    if not alive or os.clock() < nextHud then return end
    nextHud = os.clock() + 0.25
    if not hud.Visible then return end
    local list = enemyList()
    local pam = finishGun()
    local dmgAttr = pam and tonumber(pam:GetAttribute("Damage")) or nil
    if dmgAttr and not dmgAwal then dmgAwal = dmgAttr end
    local streak = tonumber(LP:GetAttribute("Streak")) or 0
    hudTxt.Text = string.format(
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

-- ---------- title bar ----------
local bar = Instance.new("Frame")
bar.Size = UDim2.new(1, 0, 0, 52)
bar.BackgroundColor3 = T.side
bar.BorderSizePixel = 0
-- Dipotong supaya kilau yang menyapu tidak keluar dari sudut panel.
bar.ClipsDescendants = true
bar.Parent = m
Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 16)

do
    -- Kilau yang menyapu baris judul tiap beberapa detik. Sengaja tipis dan
    -- miring, jadi terbaca sebagai cahaya yang lewat, bukan animasi yang
    -- minta diperhatikan.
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
    -- Garis cahaya tipis di kaki baris judul, kesan permukaan air.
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
-- putih kehangatan, bukan warna gelap, supaya huruf di lencana tetap terbaca
mark.TextColor3 = Color3.fromRGB(255, 248, 238)
mark.Text = "A"
mark.Parent = bar
do
    -- Lambang gambaran sendiri selalu dibuat: huruf A dengan ombak
    -- melintanginya, sama bentuknya dengan berkas PNG-nya. Gambar yang
    -- diunggah baru menggantikannya kalau ia benar-benar termuat.
    --
    -- Dulu gambarnya langsung dipakai dan huruf A-nya dikosongkan, jadi waktu
    -- asetnya tidak termuat yang tersisa cuma lingkaran gelap tanpa apa-apa.
    -- Dilaporkan 1 Januari 06:12.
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

    -- Lingkaran cahaya di luar lencana, bernapas pelan. Ia duduk di belakang
    -- lencananya, jadi yang terlihat cuma pendar di tepinya.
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
-- Naik dari y 9 ke 5, dan baris versi di bawahnya turun dari 28 ke 30.
-- Keduanya mulai di x yang sama, dan kotak label selalu lebih tinggi daripada
-- hurufnya: judul setinggi 20 di kotak 26 menempati y 12 sampai 32, sedangkan
-- versi setinggi 15 di kotak 19 menempati 30 sampai 45. Jadi huruf keduanya
-- bertindih dua piksel, cukup untuk membuat ekor huruf judul menyentuh baris di
-- bawahnya. Sesudah digeser selanya empat piksel, dan kaki blok ini di y 49,
-- masih di dalam baris judul yang tingginya 52. Diperbaiki 1 Januari 13:27.
tt.Position = UDim2.fromOffset(56, 5)
tt.BackgroundTransparency = 1
tt.Font = Enum.Font.GothamBold
tt.TextSize = skalaHuruf(18)
tt.TextColor3 = T.text
tt.TextXAlignment = Enum.TextXAlignment.Left
tt.Text = "ArchHub"
tt.Parent = bar
do
    -- Gradien pada tulisan judulnya, dari aksen ke putih hangat, supaya
    -- namanya terbaca sebagai lencana dan bukan teks biasa.
    local g = Instance.new("UIGradient", tt)
    g.Color = ColorSequence.new(T.acc, Color3.fromRGB(255, 244, 228))
    g.Rotation = 8
end

local ver = Instance.new("TextLabel")
-- Lebarnya dipendekkan supaya tidak menyelip di bawah kotak cari, yang mulai
-- di x 222. Dilaporkan 30 Desember 17:03.
--
-- Dilebarkan ke 160 dan dipagari TextTruncate 1 Januari 13:27. Nomor versi
-- ditambahkan ke baris ini pagi tadi tanpa memeriksa lebarnya, dan tulisan
-- sepanjang itu tidak berhenti di tepi kotaknya sendiri: ia terus tergambar
-- menembus lencana keadaan di x 176 dan kotak cari di x 222. Kotaknya berhenti
-- di 216, jadi sekarang selisihnya tidak bisa lagi jadi tumpang tindih, cuma
-- tulisan yang terpotong. Versinya ditaruh di depan karena itu bagian yang
-- dipakai saat ada laporan bug, jadi bagian itu yang selamat kalau terpotong.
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

-- Satu tabel untuk keadaan tampilan, supaya tidak menambah banyak local.
local UIX = { kecil = false, penuh = m.Size, tembus = 0.25, kaca = {},
              seksi = {}, denyut = {}, grup = {} }

-- Hanya satu daftar pilihan yang boleh mengambang pada satu waktu.
UIX.tutupDd = function()
    if UIX.ddBuka then UIX.ddBuka() end
end

-- Keadaan yang artinya "tidak sedang mengerjakan apa pun". Dulu kata-kata ini
-- ikut dicetak dan berganti berkali-kali tiap detik, itulah sumber rasa pusing.
UIX.diam = {
    ["idle"] = true, ["no network"] = true, ["tidak ada musuh"] = true,
    ["tidak ada senjata"] = true, ["senjata sibuk"] = true,
    ["tangan manual"] = true, ["pegang Old Sack dulu"] = true,
}
-- fitur yang dipin ke Akses Cepat di halaman Main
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

-- Mode Cepat. Akses Cepat di bawahnya menyalakan fitur satu per satu, dan itu
-- sudah benar untuk yang hafal isinya. Yang belum terjawab: pemain baru tidak
-- tahu fitur mana yang harus hidup bersamaan. Contoh paling sering, Auto Shot
-- dinyalakan sendirian lalu mati karena Auto Heal ada di halaman lain dan tidak
-- terpikir. Mode adalah satu lapis di atasnya: kombinasi yang sudah benar,
-- sekali ketuk. Ditambahkan 1 Januari 08:55.
--
-- Tiga fitur bertahan hidup ikut di semua mode, karena itu yang paling sering
-- dilupakan dan paling murah untuk selalu dinyalakan.
UIX.mode = {
    { id = "afk", nama = "AFK Aman", ket = "bertahan hidup, tidak bergerak",
      isi = { "AntiAFK", "AutoHeal", "AutoEat", "AntiLag", "BoostFPS" } },
    { id = "tani", nama = "Farming Bahan", ket = "peti, bahan, ESP barang",
      tab = "material",
      isi = { "AntiAFK", "AutoHeal", "AutoEat", "Chest", "AutoCollect",
              "AutoSack", "AutoScrap", "ESP", "AntiLag" },
      -- ESP disempitkan ke barang. Menyalakan semua target saat farming cuma
      -- memenuhi layar dengan makhluk yang tidak sedang dicari.
      esp = { EspLoot = true, EspPeti = true,
              EspMakhluk = false, EspBoss = false } },
    { id = "perang", nama = "Tempur", ket = "auto shot, ESP makhluk",
      tab = "combat",
      isi = { "AntiAFK", "AutoHeal", "AutoEat", "AutoShot", "ExploitWeapon",
              "AntiLag", "ESP" },
      esp = { EspLoot = false, EspPeti = false,
              EspMakhluk = true, EspBoss = true } },
    { id = "ikan", nama = "Mancing", ket = "umpan dan pencari ikan",
      tab = "hidup",
      -- No Fog ikut karena memancing berarti memandang jauh ke laut.
      isi = { "AntiAFK", "AutoHeal", "AutoEat", "AutoFish", "FishESP",
              "NoFog" } },
}
UIX.modeAktif = nil

-- Dipanggil dari mana pun saklar diubah sendiri oleh pemain. Mode tidak
-- berpura-pura masih aktif sesudah isinya digeser: labelnya berubah jadi
-- "ubahan sendiri". Satu baris ini lebih jujur daripada menghitung ulang
-- apakah keadaan sekarang masih cocok dengan salah satu mode.
UIX.lepasMode = function()
    if UIX.modeAktif ~= nil then
        UIX.modeAktif = nil
        if UIX.segarMode then pcall(UIX.segarMode) end
    end
end
-- Keadaan diam yang sebenarnya penghalang. Selama fiturnya mati, diamnya
-- memang tidak berarti apa-apa dan tetap dibaca "siap". Begitu fiturnya hidup,
-- diamnya punya sebab, dan sebab itulah yang ditampilkan.
--
-- Tanpa pembedaan ini Auto Shot dengan tangan kosong terbaca "siap": tuasnya
-- hijau, statusnya siap, dan tidak ada yang terjadi. Dari sisi pemain itu tidak
-- bisa dibedakan dari script yang rusak, dan itulah bentuk laporan bug palsu
-- yang paling sering masuk. Peredaman kalimatnya sendiri tetap, yang keliru
-- cuma satu hal: keadaan diam dulu diperlakukan sama, baik fiturnya hidup
-- maupun mati. Ditambahkan 1 Januari 08:55.
UIX.sebab = {
    ["tidak ada senjata"]    = { "AutoShot", "Auto Shot menunggu senjata di tangan" },
    ["senjata sibuk"]        = { "AutoShot", "Auto Shot menunggu senjata siap" },
    ["tidak ada musuh"]      = { "AutoShot", "Auto Shot tidak menemukan musuh dalam jarak" },
    ["tangan manual"]        = { "AutoShot", "Auto Shot berhenti, tangan dipakai manual" },
    ["pegang Old Sack dulu"] = { "AutoSack", "Auto Sack menunggu Old Sack di tangan" },
}
UIX.modeTampil = function()
    local sb = UIX.sebab[mode]
    if sb and S[sb[1]] == true then return sb[2] end
    if UIX.diam[mode] then return "siap" end
    return mode
end
UIX.pesanTampil = function()
    if (os.clock() - (stats.logT or 0)) > 5 then return "" end
    return logLine
end

-- Chip fitur aktif di HUD. Bukan sekadar penanda: ditekan, fiturnya mati, jadi
-- tidak perlu membuka panel dan mencari tabnya hanya untuk mematikan sesuatu.
do
    hud.Size = UDim2.fromOffset(212, 112)
    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(1, -16, 0, 42)
    bar.Position = UDim2.fromOffset(8, 66)
    bar.BackgroundTransparency = 1
    bar.Parent = hud
    local gr = Instance.new("UIGridLayout", bar)
    gr.CellSize = UDim2.new(0.5, -3, 0, 18)
    gr.CellPadding = UDim2.fromOffset(6, 4)
    gr.SortOrder = Enum.SortOrder.LayoutOrder

    local kolam = {}
    UIX.segarChip = function()
        local hidupKey = {}
        for k, v in pairs(S) do
            if v == true and UIX.nama[k] then hidupKey[#hidupKey+1] = k end
        end
        table.sort(hidupKey)
        for i = 1, math.max(#hidupKey, #kolam) do
            local c = kolam[i]
            if not c and hidupKey[i] then
                c = Instance.new("TextButton")
                c.BackgroundColor3 = T.card2
                c.BorderSizePixel = 0
                c.AutoButtonColor = false
                c.Font = Enum.Font.GothamBold
                c.TextSize = 10
                c.TextColor3 = T.acc
                c.TextTruncate = Enum.TextTruncate.AtEnd
                c.LayoutOrder = i
                c.Parent = bar
                Instance.new("UICorner", c).CornerRadius = UDim.new(1, 0)
                c.MouseButton1Click:Connect(function()
                    local key = c:GetAttribute("Kunci")
                    if key and S[key] ~= nil then
                        S[key] = false
                        say("%s dimatikan lewat chip", UIX.nama[key] or key)
                        if UIX.repaintAll then UIX.repaintAll() end
                        if UIX.lepasMode then UIX.lepasMode() end
                        UIX.segarChip()
                    end
                end)
                kolam[i] = c
            end
            if c then
                local key = hidupKey[i]
                if key then
                    c:SetAttribute("Kunci", key)
                    c.Text = UIX.nama[key]
                    c.Visible = true
                else
                    c.Visible = false
                end
            end
        end
    end

    task.spawn(function()
        while alive do
            pcall(UIX.segarChip)
            task.wait(0.4)
        end
    end)
end

-- Kotak cari. Dengan tujuh halaman dan puluhan pengaturan, mencari lebih cepat
-- daripada mengingat sebuah fitur ada di halaman mana.
do
    local box = Instance.new("TextBox")
    box.Size = UDim2.fromOffset(206, 34)
    box.Position = UDim2.fromOffset(222, 12)
    box.BackgroundColor3 = T.card
    box.BorderSizePixel = 0
    box.Font = Enum.Font.Gotham
    box.TextSize = skalaHuruf(14)
    box.TextColor3 = T.text
    box.PlaceholderText = "cari fitur, misal sniper"
    box.PlaceholderColor3 = T.dim
    box.TextXAlignment = Enum.TextXAlignment.Left
    box.ClearTextOnFocus = false
    box.Text = ""
    box.Parent = bar
    Instance.new("UICorner", box).CornerRadius = UDim.new(0, 9)
    local pad = Instance.new("UIPadding", box)
    pad.PaddingLeft = UDim.new(0, 10)
    pad.PaddingRight = UDim.new(0, 10)
    UIX.cari = box
    box:GetPropertyChangedSignal("Text"):Connect(function()
        if UIX.terapkan then UIX.terapkan() end
    end)
end

-- Pojok kanan atas disisakan satu tombol x saja, permintaan 1 Januari 02:17.
-- Lencana keadaan tidak dibuang, cuma pindah ke bawah judul, karena isinya
-- masih dipakai: ia menghitung berapa fitur yang sedang hidup.
--
-- Dipindah ke kanan kotak cari 1 Januari 13:27. Di x 176 ia selebar 80, jadi
-- ujungnya di 256, sedangkan kotak cari mulai di 222 dan tingginya menutup
-- y 12 sampai 46. Keduanya menindih di petak x 222 sampai 256, dan waktu
-- lencana berdenyut ia melebar ke 88 sehingga tindihannya bertambah. Ini sudah
-- begitu sejak sebelum pekerjaan hari ini, cuma belum pernah terlihat karena
-- lencananya pendek dan latarnya sama-sama gelap. Sekarang ia berdiri di 440,
-- di ruang kosong antara kotak cari dan tombol kecilkan di 801.
local liveBadge = Instance.new("TextLabel")
liveBadge.Size = UDim2.fromOffset(80, 18)
liveBadge.AnchorPoint = Vector2.new(0, 0.5)
liveBadge.Position = UDim2.fromOffset(440, 29)
liveBadge.BackgroundColor3 = T.card
liveBadge.Font = Enum.Font.GothamBold
liveBadge.TextSize = skalaHuruf(11)
liveBadge.TextColor3 = T.ok
liveBadge.Text = "READY"
liveBadge.Parent = bar
Instance.new("UICorner", liveBadge).CornerRadius = UDim.new(1, 0)

-- Pojok kanan atas sengaja kosong di sini. Dulu ada dua tombol yang saling
-- menindih: "x" kecil yang menyembunyikan panel, dan "X" besar yang memuat
-- ulang script. Permintaan 1 Januari 02:17 menyisakan satu saja, jadi yang
-- kecil dibuang. Menyembunyikan panel sekarang lewat kotak kecilkan di tengah
-- bawah panel, orb, atau tombol B, yang ketiganya sudah ada.

-- Pegangan mengecilkan di tepi bawah panel dicabut 1 Januari 02:36. Yang
-- dimaksud pengguna ternyata orb yang sudah ada, bukan kotak baru, dan orb
-- itu sekarang menempel di tengah atas panel. Dua pegangan untuk satu arti
-- cuma menambah ramai, apalagi yang di bawah menindih bilah barang game.

-- ---------- orb ArchHub ----------
-- Mengecilkan panel tidak lagi menyisakan baris judul, tapi menyusut jadi satu
-- ikon bundar yang bisa digeser ke mana saja. Ikonnya bernapas pelan, cincinnya
-- berputar, dan ikut berdenyut tiap kali ada fitur yang hidup.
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
    -- Selalu terlihat, juga saat panelnya terbuka. Ditekan sekali mengecilkan,
    -- ditekan lagi membuka, sama dengan tombol B. Permintaan 30 Desember 10:23.
    orb.Visible = true
    orb.Active = true
    -- Urutan gambar dipatok tinggi. Sejak daftar pilihan yang mengambang
    -- dipasang, ScreenGui memakai ZIndexBehavior Sibling, dan di situ panel
    -- bisa menutupi orb kalau keduanya sama-sama memakai urutan bawaan.
    orb.ZIndex = 100
    orb.Parent = sg
    Instance.new("UICorner", orb).CornerRadius = UDim.new(1, 0)

    local tepi = Instance.new("UIStroke", orb)
    tepi.Color = T.acc
    tepi.Thickness = 2
    tepi.Transparency = 0.15

    -- cincin luar yang berputar pelan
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

    -- Lampu berjalan. Tiga titik yang mengelilingi orb dengan jarak sudut
    -- sama, plus satu titik kepala yang lebih besar dan lebih cepat, supaya
    -- geraknya tidak terbaca sebagai sekadar perputaran.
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
    -- Disamakan dengan lencana dan berkas PNG-nya, 1 Januari 03:32. Dulu
    -- "AH", dan dua lambang yang berbeda untuk satu merek membuat orbnya
    -- tidak langsung dikenali sebagai panel yang sama.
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

    local BESAR = (sg:GetAttribute("Sentuh") == true) and 72 or 62
    local KECIL = math.floor(BESAR * 0.62)
    -- Saat panel terbuka, orbnya kecil saja, supaya tidak menutupi layar.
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
            -- Dikembalikan tanpa syarat. Dulu hanya dikembalikan kalau masih
            -- mengecil, jadi kalau panel dibuka lagi sebelum 0,16 detik, nilai
            -- 1 dari tween itu tertinggal dan panelnya jadi bening sepenuhnya.
            -- Itu yang dilaporkan pengguna 30 Desember 03:14.
            m.BackgroundTransparency = math.min(0.6, UIX.tembus or 0.25)
        end)
    end

    UIX.dariOrb = function()
        if not UIX.kecil then return end
        UIX.kecil = false
        m:SetAttribute("Lipat", false)
        m.Visible = true
        -- Latar dipulihkan di sini juga, bukan hanya di keOrb, supaya tween
        -- yang belum selesai tidak meninggalkan panel dalam keadaan bening.
        m.BackgroundTransparency = math.min(0.6, UIX.tembus or 0.25)
        -- Orbnya tidak lagi menghilang, cuma mengecil, karena dialah tombol
        -- minimize sekarang.
        TS:Create(orb, halus, { Size = UDim2.fromOffset(KECIL, KECIL) }):Play()
    end

    -- B dan H juga dipindah ke sini, dengan alasan yang sama seperti C.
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
        elseif i.KeyCode == Enum.KeyCode.H then
            hud.Visible = not hud.Visible
        end
    end)

    hit.MouseButton1Click:Connect(function()
        -- Geseran tidak boleh dihitung sebagai ketukan, jadi klik diabaikan
        -- kalau orbnya baru saja dipindahkan.
        if (os.clock() - (orb:GetAttribute("GeserT") or 0)) < 0.2 then return end
        TS:Create(inti, TweenInfo.new(0.1), { TextSize = 26 }):Play()
        task.delay(0.1, function()
            TS:Create(inti, TweenInfo.new(0.12), { TextSize = 20 }):Play()
        end)
        -- Panel yang ditutup lewat X dibuka lagi, bukan dikecilkan.
        if not m.Visible then
            UIX.kecil = true
            UIX.dariOrb()
        elseif UIX.kecil then
            UIX.dariOrb()
        else
            UIX.keOrb()
        end
    end)
    local function ukuranOrb()
        return UIX.kecil and BESAR or KECIL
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

    -- Geser sendiri, bukan Draggable bawaan, supaya bisa dibatasi tepi layar
    -- dan supaya geseran bisa dibedakan dari ketukan. Permintaan 30 Desember
    -- 10:23.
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
        -- Tempat awalnya dihitung dari tinggi layar, bukan angka mati.
        -- Dulu 220 piksel dari atas, yang kebetulan di tengah pada layar
        -- 440 piksel saja dan terlihat naik di layar yang lebih tinggi.
        -- Dilaporkan 1 Januari 03:38. Begitu pengguna menggesernya sendiri,
        -- perhitungan ini berhenti ikut campur.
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

    -- animasi: cincin berputar, inti bernapas, denyut mengikuti fitur aktif
    -- Dibungkus pcall. Tanpa itu satu galat sekali saja menghentikan utasnya
    -- untuk selamanya, dan orbnya berhenti bernapas sampai script dimuat ulang.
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
                jml.Text = (n > 0) and (tostring(n) .. " aktif") or ""
                local warna = (n > 0) and T.ok or T.off
                cStroke.Color = warna
                tepi.Color = warna
                inti.TextColor3 = (n > 0) and T.ok or T.text

                local napas = 0.5 + 0.35 * math.sin(os.clock() * 2)
                cStroke.Transparency = napas

                -- Lampu berjalan mengelilingi orb. Tiga titik ekor berjarak
                -- 120 derajat, lalu satu titik kepala yang berlari lebih cepat
                -- dan arahnya berlawanan.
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

-- ---------- sidebar ----------
-- ScrollingFrame, bukan Frame biasa. Sejak tab Player ditambahkan jumlah tab
-- jadi enam, dan di panel terpendek, 280 piksel, tinggi sisi ini cuma 170
-- piksel sementara enam tab butuh sekitar 232. Dengan Frame biasa tab terakhir
-- menjulur keluar panel.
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
    -- Gradien tegak: makin ke bawah makin gelap, seperti air yang makin dalam.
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

-- Baris keadaan di kaki panel. Isinya hal yang ingin dilihat sambil bermain:
-- apa yang sedang dikerjakan script dan berapa musuh di jangkauan, jadi halaman
-- Utama tidak perlu dibuka hanya untuk mengintip.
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
    -- Kalimat keadaan bisa panjang, misalnya "peragaan diam, mendekati
    -- konsolnya dulu". Dulu ujungnya keluar dari panel, sekarang turun baris.
    txt.TextWrapped = true
    txt.Font = Enum.Font.Gotham
    txt.TextSize = skalaHuruf(12)
    txt.TextColor3 = T.dim
    txt.TextXAlignment = Enum.TextXAlignment.Left
    txt.RichText = true
    txt.Text = "siap"
    txt.Parent = kaki
    UIX.kaki, UIX.kakiTxt, UIX.kakiTitik = kaki, txt, titik
    UIX.isi = { side, body, kaki }

    -- Kalau pencarian tidak menemukan apa pun, halamannya kosong begitu saja
    -- dan pengguna tidak tahu apakah panelnya rusak atau memang nihil.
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

    -- Lebar sidebar ikut lebar panel, bukan angka mati. Dulu 150 piksel apa
    -- pun layarnya, jadi di panel hp yang cuma 300-an piksel ia memakan
    -- separuh ruang dan nama tabnya terpotong.
    UIX.tataIsi = function()
        -- Kanvasnya tetap, jadi tata letak header dan sidebar ikut tetap.
        -- Dulu fungsi ini membaca lebar panel yang berubah-ubah lalu
        -- menyembunyikan lencana dan memendekkan sidebar di layar sempit.
        -- Justru itu yang membuat tampilan hp jadi panel yang lain, bukan
        -- panel yang sama dalam ukuran lebih kecil.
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
            -- Isinya masuk dengan geser kecil dari kanan. Tidak memakai
            -- GroupTransparency, karena halaman ini ScrollingFrame dan
            -- properti itu cuma ada di CanvasGroup.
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
        -- Ikon tab terdiri dari beberapa kepingan, jadi yang diredupkan
        -- kepingannya satu per satu, bukan satu Frame tunggal seperti noktah
        -- dulu. Kepingan berongga diredupkan lewat garis tepinya, karena
        -- isinya memang sudah tembus pandang.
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

-- ---------- mesin ikon ----------
-- Ikon digambar dari beberapa Frame, bukan huruf simbol atau berkas gambar.
-- Alasannya sama dengan alasan penanda bulat dulu dibuat begini, dan sekarang
-- lebih kuat lagi: berkas ini ditarik mentah dari GitHub ke executor yang
-- berbeda-beda, jadi ia sebaiknya tetap ASCII dan tidak bergantung pada font
-- yang mungkin tidak punya glifnya. Emoji juga bukan pilihan karena warnanya
-- tidak bisa diubah lewat TextColor3, padahal hijau sama dengan hidup adalah
-- aturan warna panel ini. Dan seperti terlihat di urusan lambang orb, berkas
-- gambar menuntut aset yang publik dan lolos moderasi. Digambar sendiri berarti
-- tidak ada satu pun dari ketiga ketergantungan itu. Dibuat 1 Januari 13:10.
--
-- Tiap ikon adalah daftar bentuk, dan tiap bentuk memakai satuan nisbi terhadap
-- kotak ikonnya, bukan piksel. Jadi ikon yang sama bisa digambar 14 piksel di
-- sidebar dan 10 piksel di judul seksi tanpa satu angka pun dihitung ulang.
-- cincin berarti bentuknya berongga: isinya tembus pandang dan yang tergambar
-- garis tepinya saja.
local IKONBENTUK = {
    -- rumah, untuk halaman depan: atap berlian di atas badan kotak
    rumah = {
        { x = 0.5, y = 0.33, w = 0.52, h = 0.52, r = 0.12, rot = 45 },
        { x = 0.5, y = 0.72, w = 0.56, h = 0.34, r = 0.12 },
    },
    -- dua batang bersilang, untuk yang berurusan dengan senjata
    silang = {
        { x = 0.5, y = 0.5, w = 0.86, h = 0.18, r = 1, rot = 45 },
        { x = 0.5, y = 0.5, w = 0.86, h = 0.18, r = 1, rot = -45 },
    },
    -- tanda tambah, lambang pertolongan, untuk yang menjaga pemain tetap hidup
    tambah = {
        { x = 0.5, y = 0.5, w = 0.80, h = 0.24, r = 0.3 },
        { x = 0.5, y = 0.5, w = 0.24, h = 0.80, r = 0.3 },
    },
    -- panah ke atas, untuk perpindahan
    panah = {
        { x = 0.5, y = 0.64, w = 0.20, h = 0.52, r = 0.3 },
        { x = 0.5, y = 0.30, w = 0.46, h = 0.46, r = 0.12, rot = 45 },
    },
    -- mata, untuk yang memperlihatkan sesuatu: ESP, HUD, status
    mata = {
        { x = 0.5, y = 0.5, w = 0.90, h = 0.90, r = 1, cincin = true },
        { x = 0.5, y = 0.5, w = 0.30, h = 0.30, r = 1 },
    },
    -- berlian berongga, untuk teka-teki dungeon
    berlian = {
        { x = 0.5, y = 0.5, w = 0.64, h = 0.64, r = 0.14, rot = 45,
          cincin = true },
        { x = 0.5, y = 0.5, w = 0.20, h = 0.20, r = 1 },
    },
    -- peti, untuk barang dan bahan: kotak dengan pita melintang
    kotak = {
        { x = 0.5, y = 0.5, w = 0.88, h = 0.70, r = 0.18, cincin = true },
        { x = 0.5, y = 0.5, w = 0.88, h = 0.14 },
    },
    -- gerigi, untuk setelan
    gerigi = {
        { x = 0.5,  y = 0.5,  w = 0.48, h = 0.48, r = 1, cincin = true },
        { x = 0.5,  y = 0.09, w = 0.20, h = 0.20, r = 0.4 },
        { x = 0.5,  y = 0.91, w = 0.20, h = 0.20, r = 0.4 },
        { x = 0.09, y = 0.5,  w = 0.20, h = 0.20, r = 0.4 },
        { x = 0.91, y = 0.5,  w = 0.20, h = 0.20, r = 0.4 },
    },
    -- cadangan, bentuk penanda bulat yang lama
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
            -- Berongga: isinya dihilangkan dan yang tergambar garis tepinya.
            -- Tebalnya ikut ukuran ikon, supaya ikon 10 piksel tidak penuh
            -- garis dan ikon 14 piksel tidak terlihat tipis sekali.
            g.BackgroundTransparency = 1
            local st = Instance.new("UIStroke", g)
            st.Color = warna
            st.Thickness = math.max(1, math.floor(ukuran / 9))
        end
    end
    return f
end

-- Warna khas tiap tab. Dulu tinggal di dalam tab() sendiri, dikeluarkan ke
-- sini supaya judul seksi di halaman itu bisa memakai warna yang sama.
local IKONWARNA = {
    main     = Color3.fromRGB(226, 170, 84),
    combat   = Color3.fromRGB(226, 110, 96),
    hidup    = Color3.fromRGB(94, 214, 170),
    player   = Color3.fromRGB(140, 176, 240),
    dunia    = Color3.fromRGB(122, 196, 220),
    corrupt  = Color3.fromRGB(182, 126, 226),
    material = Color3.fromRGB(214, 190, 110),
    config   = Color3.fromRGB(170, 184, 196),
}
local IKONTAB = {
    main = "rumah", combat = "silang", hidup = "tambah", player = "panah",
    dunia = "mata", corrupt = "berlian", material = "kotak",
    config = "gerigi",
}

-- Ikon judul seksi dipilih dari nama seksinya, bukan didaftar satu per satu.
-- Ada 29 seksi dan cuma 8 bentuk, dan itu disengaja: ikon sebaiknya jadi satu
-- sistem yang bisa dibaca, bukan 29 gambar yang masing-masing harus dihafal.
-- Urutan daftar ini berarti, karena yang pertama cocok yang dipakai. "tas"
-- sengaja diletakkan sesudah "pintasan", sebab kata pintasan mengandung tas.
local IKONKATA = {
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
    { "hud", "mata" },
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
local function ikonSeksi(txt)
    local t = string.lower(tostring(txt or ""))
    for _, pasang in ipairs(IKONKATA) do
        if string.find(t, pasang[1], 1, true) then return pasang[2] end
    end
    return "titik"
end

-- Lekuk label, satu tempat saja. Tab ditulis di dua tempat, tab() dan
-- UIX.terapkan, dan sebelumnya keduanya memegang angka spasinya sendiri, jadi
-- mengubah jarak di satu tempat berarti lupa di tempat lain.
--
-- Dilaporkan 1 Januari 13:12: jaraknya terlalu mepet. Ikon tab 14 piksel mulai
-- di x 10, jadi berakhir di 24, sedangkan tujuh spasi Gotham 15 cuma sampai
-- sekitar 29. Dinaikkan ke delapan spasi, sekitar 34, jadi selanya sekitar 10
-- piksel. Untuk judul seksi ikonnya 10 piksel mulai di x 2 dengan huruf Gotham
-- 12, jadi tujuh spasi sudah memberi sela yang setara.
local LEKUK_TAB = "        "
local LEKUK_SEKSI = "       "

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
    b.Text = LEKUK_TAB .. label
    b.LayoutOrder = sideOrder
    b.Parent = side
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
    b:SetAttribute("Label", label)

    -- Penanda tiap tab. Dulu noktah bulat, sekarang ikon yang digambar dari
    -- beberapa Frame, tetap memakai warna khas tab itu. Lebarnya 14, sedangkan
    -- noktah dulu 9 dan mulai di x 12: ikon mulai di x 10 supaya ujung
    -- kanannya jatuh di tempat yang kira-kira sama, jadi lekuk tujuh spasi di
    -- depan label tidak perlu diubah, termasuk yang ditulis ulang UIX.terapkan.
    gambarIkon(b, IKONTAB[id] or "titik", 14, IKONWARNA[id] or T.acc, 10)

    -- Garis aksen di tepi kiri tab yang sedang dibuka. Lebih mudah ditangkap
    -- mata daripada hanya perbedaan warna huruf.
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

-- ---------- widget ----------
local repaints = {}
UIX.repaintAll = function()
    for _, f in ipairs(repaints) do pcall(f) end
end
local ord = 0
local function nextOrd() ord = ord + 1; return ord end

-- Kepala seksi. Sekarang bisa diklik untuk melipat isinya, jadi halaman yang
-- panjang seperti Survival bisa diringkas sampai tersisa bagian yang dipakai.
-- Tiap kelompok fitur adalah satu kartu dengan badan sendiri, bukan judul lepas
-- dengan kartu-kartu berserakan di bawahnya. Permintaan 30 Desember 16:39:
-- waktu kelompoknya terlipat, yang tersisa dulu cuma tulisan mengambang di atas
-- game. Sekarang yang tersisa kartu tipis berisi nama kelompoknya.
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
    -- Baris judul kelompok itu sendiri tombolnya. Tingginya tetap, karena
    -- kanvasnya tetap: 30, sedikit di atas 26 yang dipakai laptop dulu,
    -- supaya di hp yang kanvasnya mengecil ia masih enak ditekan. Tanda
    -- lipat di ujungnya cuma ikon.
    l.Size = UDim2.new(1, 0, 0, 30)
    l.BackgroundTransparency = 1
    l.AutoButtonColor = false
    l.Font = Enum.Font.GothamBold
    l.TextSize = 12
    l.TextColor3 = T.acc
    l.TextXAlignment = Enum.TextXAlignment.Left
    -- Lekuk menyisakan tempat untuk ikon seksi di depannya. Baris judul punya
    -- UIPadding kiri 4 piksel yang menggeser ikon dan tulisan sekaligus, jadi
    -- selanya dihitung dari jarak nisbi keduanya, bukan dari x mutlaknya.
    l.Text = LEKUK_SEKSI .. txt:upper()
    l.LayoutOrder = 0
    l.Parent = grup
    l:SetAttribute("Hdr", true)

    -- Ikon seksi. Bentuknya dipilih dari nama seksi, warnanya ikut warna khas
    -- halaman tempat seksi itu berdiri, jadi satu halaman terbaca sebagai satu
    -- keluarga dan tidak ada warna baru yang perlu ditetapkan.
    gambarIkon(l, ikonSeksi(txt), 10,
        IKONWARNA[page:GetAttribute("Tab")] or T.acc, 2)
    l:SetAttribute("Tutup", false)

    -- Isi kelompok duduk di dalam kartunya. Tiap saklar, slider, dan dropdown
    -- yang dibuat sesudah judul ini masuk ke sini, tanpa satu pun baris
    -- pemanggilan di bawah perlu diubah.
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
    -- Ikut slider transparansi panel, sama seperti kartu biasa.
    UIX.kaca[#UIX.kaca+1] = grup

    -- Hitungan fitur aktif di dalam seksi, supaya melipat tidak berarti
    -- kehilangan informasi.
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

    -- Tanda buka tutup duduk di ujung kanan baris judul. Sempat ditaruh di
    -- kiri, dan di situ ia bertumpuk dengan nama kelompoknya, karena UIPadding
    -- menggeser anak dan tulisan sekaligus. Dilaporkan 30 Desember 17:03.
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

    -- Dipakai juga oleh pelipatan awal di bawah, supaya tandanya ikut berubah.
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

-- Tiap kartu ikut daftar kaca, supaya slider transparansi di Config bisa
-- mengubah semuanya sekaligus tanpa menyisir pohon GUI.
local function kartu(page, tinggi)
    local f = Instance.new("Frame")
    -- ikut naik bersama hurufnya, supaya isinya tidak berdesakan
    tinggi = math.floor(tinggi * (sg:GetAttribute("Kartu") or 1.24) + 0.5)
    -- Di hp tambahannya lebih kecil daripada tablet: layarnya pendek, jadi
    -- kartu yang terlalu tinggi bikin satu layar cuma memuat tiga fitur.
    f.Size = UDim2.new(1, 0, 0, tinggi)
    f.BackgroundColor3 = T.card
    f.BackgroundTransparency = UIX.tembus or 0.25
    f.BorderSizePixel = 0
    f.LayoutOrder = nextOrd()
    -- Masuk ke wadah kelompok yang sedang aktif untuk halaman ini. Kalau
    -- halamannya belum punya kelompok, kartunya berdiri langsung di halaman
    -- seperti dulu.
    f.Parent = UIX.grup[page] or page
    Instance.new("UICorner", f).CornerRadius = UDim.new(0, 12)
    local st = Instance.new("UIStroke", f)
    st.Color = T.line
    st.Thickness = 1
    st.Transparency = 0.35
    f:SetAttribute("Tepi", true)

    -- Garis aksen di tepi kiri, muncul saat kursor lewat.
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

-- Kartu yang tingginya dihitung dari isinya, bukan ditaksir. kartu() mengalikan
-- tinggi yang diminta dengan atribut Kartu, jadi pemanggil yang sudah tahu
-- berapa piksel jadi yang ia butuhkan harus membagi balik dulu. Dibuat
-- 1 Januari 13:20, sesudah tiga kartu baru ternyata kekecilan: pembaginya
-- ditulis 1,24 mengikuti nilai cadangan di kepala kartu(), padahal ukurPanel
-- memasang 1,05. Selisihnya sekitar 10 piksel per kartu, dan karena kartu
-- berdiri dalam UIListLayout, yang 10 piksel itu menimpa kartu di bawahnya.
local function kartuPas(page, tinggiJadi)
    local k = sg:GetAttribute("Kartu") or 1
    if k <= 0 then k = 1 end
    return kartu(page, math.ceil(tinggiJadi / k))
end

-- Semua ukuran huruf dinaikkan di satu tempat ini, bukan diubah satu per satu
-- di puluhan pemanggilan. Pengguna melaporkan 30 Desember 10:18 harus mendekat
-- ke layar untuk membaca. Faktornya 1,25, jadi judul kartu 13 jadi 16 dan
-- keterangan 11 jadi 14.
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
    l.Text = txt
    l.Parent = parent
    return l
end

-- Keterangan fitur. Dulu dipotong di ujung kartu karena satu baris dan
-- TextTruncate, jadi kalimat panjang hilang separuh. Sekarang ia membungkus
-- ke beberapa baris, kartunya ikut bertambah tinggi, dan benda yang berdiri
-- di bawah keterangan digeser turun sebanyak tambahannya. Lebar kartu bisa
-- berubah, jadi perhitungannya diulang tiap kali tinggi teksnya berubah.
-- Permintaan 31 Desember 10:08: keterangan di panel jangan sampai terputus,
-- karena yang terpotong justru ujung kalimatnya, dan di kartu Keadaan Corrupt
-- ujung itulah yang memuat warna terakhir. Isi ketTeks dikeluarkan jadi
-- pembungkus umum, supaya label mana pun bisa ikut turun baris, bukan cuma
-- keterangan fitur.
local function bungkus(f, l, y)
    l.TextTruncate = Enum.TextTruncate.None
    l.TextWrapped = true
    l.TextYAlignment = Enum.TextYAlignment.Top
    l.AutomaticSize = Enum.AutomaticSize.Y
    local satu = l.Size.Y.Offset
    local lalu = 0
    local batas = (y or l.Position.Y.Offset) + satu
    local function atur()
        local tambah = math.max(0, l.AbsoluteSize.Y - satu)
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
    -- Ditunda satu giliran, supaya benda lain di kartu itu sudah lahir dan
    -- ikut tergeser.
    task.defer(atur)
    return l
end

local function ketTeks(f, txt, x, y, w)
    return bungkus(f, teks(f, txt, 11, T.dim, x, y, w), y)
end

-- saklar on/off, sama gayanya dengan yang di gambar
local function saklar(page, key, nama, ket)
    local f = kartu(page, ket and 58 or 44)
    -- Judul ikut turun baris kalau namanya panjang, sama seperti
    -- keterangannya, karena saklar menyisakan ruang paling sempit: 80 piksel
    -- kanan kartu dipakai tuas on/off. Keterangannya digeser ke bawah batas
    -- pembungkus judul, supaya ia ikut turun waktu judulnya jadi dua baris.
    -- Batas itu ikut besar huruf, jadi jaraknya dihitung, bukan angka mati.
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
                -- pendar sebentar saat dinyalakan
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
    -- Didaftarkan ke denyut bersama: kartu fitur yang hidup berdenyut pelan,
    -- jadi terlihat mana yang bekerja tanpa harus membaca.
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
        cat()
        if UIX.hitungSeksi then UIX.hitungSeksi() end
        if UIX.lepasMode then UIX.lepasMode() end
    end)
    repaints[#repaints+1] = cat

    -- didaftarkan ke seksi terakhir, supaya judul seksi bisa menampilkan
    -- berapa fitur di dalamnya yang sedang hidup
    local sk = UIX.seksi[#UIX.seksi]
    if sk then sk.kunci[#sk.kunci+1] = key end
    return cat
end

-- Saklar untuk boolean yang tidak tinggal di tabel S, misalnya LAST_HIT.
-- Bentuknya sengaja sama persis dengan saklar biasa: dulu hal yang sama
-- ditampilkan sebagai tombol ON/OFF, dan dua bentuk untuk satu arti itulah
-- yang bikin panel terasa membingungkan.
local function saklarVar(page, nama, ket, ambil, pasang)
    local f = kartu(page, ket and 58 or 44)
    -- Judul ikut turun baris kalau namanya panjang, sama seperti
    -- keterangannya, karena saklar menyisakan ruang paling sempit: 80 piksel
    -- kanan kartu dipakai tuas on/off. Keterangannya digeser ke bawah batas
    -- pembungkus judul, supaya ia ikut turun waktu judulnya jadi dua baris.
    -- Batas itu ikut besar huruf, jadi jaraknya dihitung, bukan angka mati.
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

-- Dropdown. Satu komponen untuk semua pilihan, menggantikan tombol yang dulu
-- harus ditekan berulang kali untuk berganti nilai. Mode banyak dipakai untuk
-- memilih target ESP, di situ tiap baris berlaku seperti centang.
local function dropdown(page, nama, ket, opsi, ambil, pasang, banyak)
    local tinggiTutup = 58
    -- Tinggi baris pilihan juga tetap. 32 dipilih supaya sasaran jarinya
    -- masih cukup sesudah kanvas mengecil di hp.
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

    -- Daftar pilihannya mengambang di atas isi lain, bukan menyelip di dalam
    -- kartu, jadi kartu di bawahnya tidak ikut terdorong turun. Permintaan
    -- 30 Desember 12:05. Induknya panel, bukan kartu, supaya tidak terpotong
    -- oleh halaman yang bisa digulir.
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

    -- Menempel di bawah tombolnya, dan dibalik ke atas kalau kaki panel sudah
    -- mepet, supaya daftarnya tidak keluar dari panel.
    local function tempel()
        local ap = tombolPilih.AbsolutePosition
        local mp = m.AbsolutePosition
        local x = ap.X - mp.X + tombolPilih.AbsoluteSize.X - kotak.AbsoluteSize.X
        local y = ap.Y - mp.Y + tombolPilih.AbsoluteSize.Y + 4
        if y + kotakT > m.AbsoluteSize.Y - 8 then
            y = ap.Y - mp.Y - kotakT - 4
        end
        if y < 4 then y = 4 end
        kotak.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
    end

    local baris = {}
    local function catJudul()
        if banyak then
            local n = 0
            for _, o in ipairs(opsi) do
                if ambil(o[1]) then n = n + 1 end
            end
            tombolPilih.Text = string.format("%d dari %d", n, #opsi)
        else
            local v = ambil()
            local nm = tostring(v)
            for _, o in ipairs(opsi) do
                if o[1] == v then nm = o[2] end
            end
            tombolPilih.Text = string.upper(nm)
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
        b.Text = "   " .. o[2]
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
            -- Pada pilihan satu nilai daftarnya langsung menutup, karena
            -- pekerjaannya sudah selesai. Pada pilihan banyak dibiarkan
            -- terbuka supaya bisa mencentang beberapa sekaligus.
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
        -- Halaman masih bisa digulir sementara daftarnya terbuka, jadi
        -- letaknya diikutkan tiap bingkai selama terbuka saja.
        task.spawn(function()
            while kotak.Visible and kotak.Parent do
                tempel()
                RunS.Heartbeat:Wait()
            end
        end)
    end)

    -- Kartunya tetap setinggi semula, apa pun keadaan daftarnya.
    f.Size = UDim2.new(1, 0, 0, dasar)

    catJudul()
    repaints[#repaints+1] = catJudul
    return catJudul
end

-- geser nilai angka
local function geser(page, nama, ket, minV, maxV, langkah, ambil, pasang, format)
    local f = kartu(page, ket and 72 or 58)
    teks(f, nama, 13, T.text, 14, ket and 10 or 10, -190, true)
    if ket then ketTeks(f, ket, 14, 28, -190) end

    -- Nilai ditaruh di kepingan sendiri, diapit tombol minus dan plus. Menyeret
    -- rel bagus untuk perubahan besar, tapi untuk menggeser satu langkah saja
    -- menekan tombol jauh lebih enak daripada mengincar titik di rel.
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
    local hit = Instance.new("TextButton")
    hit.Size = UDim2.new(1, 0, 0, 22)
    hit.Position = UDim2.fromOffset(0, -8)
    hit.BackgroundTransparency = 1
    hit.Text = ""
    hit.Parent = track
    hit.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            seret = true
            dariX(i.Position.X)
        end
    end)
    bind(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            seret = false
        end
    end)
    bind(UIS.InputChanged, function(i)
        if seret and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            dariX(i.Position.X)
        end
    end)
    -- Nilai yang sama bisa muncul di dua halaman, dan bisa juga berubah dari
    -- luar, misalnya waktu preset dimuat. Jadi slider ikut disegarkan berkala.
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
    b.Text = "    " .. nama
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

-- ---------- halaman ----------
-- Lima tab saja. Chests dan Movement dulu hampir kosong, jadi keduanya ikut
-- masuk ke tab Dunia bersama ESP dan pencahayaan.
-- Urutannya yang paling sering dibuka di atas, permintaan 1 Januari 01:35,
-- dengan Bahan tepat di bawah Utama. Namanya disatukan ke bahasa Indonesia,
-- karena dulu campur, ada Survival tapi ada Dunia. Id-nya sengaja tidak ikut
-- diubah, karena preset yang sudah tersimpan memakai id itu.
local pMain   = tab("main",   "Utama")
local pMaterial = tab("material", "Bahan")
local pCorrupt = tab("corrupt", "Corrupt")
local pCombat = tab("combat", "Tempur")
local pHidup  = tab("hidup",  "Bertahan")
local pPlayer = tab("player", "Gerak")
local pVisual = tab("dunia",  "Tampilan")
local pConfig = tab("config", "Pengaturan")
-- Peti dan Auto Collect pindah ke tabnya sendiri atas permintaan pengguna
-- 29 Desember 19:52. Gerak tetap di Dunia.
-- Peti dan Auto Collect pindah ke halaman Bahan, 1 Januari 03:25. Keduanya
-- soal barang, sama seperti Tas dan Bahan, sedangkan halaman Pemain dulu
-- mencampur barang, perpindahan, dan sesi sekaligus: 14 kontrol dalam 5 seksi
-- yang tidak punya satu benang merah pun.
local pChest  = pMaterial
-- Gerak dan Base TP dipindah ke tab Player, permintaan 30 Desember 12:02.
-- Sejak pemindahan di atas, halaman itu memang tinggal soal perpindahan, jadi
-- namanya pun jadi Gerak.
local pMove   = pPlayer

-- Penyaring. Satu fungsi yang menentukan kartu mana yang terlihat, dengan dua
-- aturan sekaligus: kata yang sedang dicari, dan seksi yang sedang dilipat.
-- Saat kotak cari terisi, seksi yang terlipat ikut dibuka supaya hasil yang
-- cocok tidak tersembunyi, dan tiap tab memperlihatkan jumlah kecocokannya.
-- Judul seksi menampilkan berapa saklar di dalamnya yang hidup, jadi seksi
-- yang terlipat tetap memberi tahu keadaannya.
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
            sk.lbl.Text = (n > 0) and (tostring(n) .. " aktif") or ""
        end
    end
end
repaints[#repaints+1] = function() UIX.hitungSeksi() end

-- Pelipatan awal. Seksi yang tidak punya satu pun fitur menyala ditutup, jadi
-- tiap tab terbuka sebagai daftar kelompok, bukan daftar panjang. Dijalankan
-- sesudah auto load, supaya yang dinilai keadaan sesudah preset dipasang.
UIX.lipatAwal = function()
    -- Kelompok pertama tiap halaman dibiarkan terbuka, apa pun keadaannya,
    -- supaya tab yang baru dibuka tidak terbaca kosong. Permintaan
    -- 30 Desember 16:38.
    local sudah = {}
    for _, sk in ipairs(UIX.seksi) do
        local pertama = false
        if sk.page and not sudah[sk.page] then
            sudah[sk.page] = true
            pertama = true
        end
        if sk.lipat and pertama then
            sk.lipat(false)
        -- Kelompok yang isinya hanya tombol atau slider, tanpa saklar sama
        -- sekali, juga dibiarkan terbuka, karena menutupnya cuma menyembunyikan
        -- tombol tanpa memberi tahu apa pun.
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

-- Sejak kelompok jadi kartu, penyaring pencarian menyisir isi tiap kelompok,
-- bukan isi halaman. Kelompok yang tidak punya satu pun kartu cocok ikut
-- disembunyikan seluruhnya, jadi hasil pencarian tetap rapat.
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
                -- lewati, bukan isi halaman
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
                -- Tanpa kata pencarian, kelompok selalu terlihat, juga kalau
                -- isinya kebetulan kosong. Yang hilang saat mencari hanya
                -- kelompok yang tidak punya satu pun kartu cocok.
                g.Visible = ada or (kata == "")
            else
                -- kartu lepas, yang dibuat sebelum halamannya punya kelompok
                local ok = cocok(g)
                g.Visible = ok
                if ok then jml = jml + 1 end
            end
        end
        local b = tabs[id]
        if b then
            local label = b:GetAttribute("Label") or ""
            if kata == "" then
                b.Text = LEKUK_TAB .. label
            else
                b.Text = LEKUK_TAB .. label .. "  (" .. tostring(jml) .. ")"
            end
        end
        if id == aktif then kena = jml end
    end
    if UIX.kosong then
        if kata ~= "" and kena == 0 then
            UIX.kosong.Text = "tidak ada fitur yang cocok dengan \""
                .. UIX.cari.Text .. "\" di halaman ini."
                .. " Angka di sebelah nama halaman lain"
                .. " menunjukkan di mana hasilnya ada."
            UIX.kosong.Visible = true
        else
            UIX.kosong.Visible = false
        end
    end
end

-- Main
-- Mode Cepat. Satu lapis di atas Akses Cepat: bukan saklar satuan, melainkan
-- kombinasi yang sudah benar. Isinya ada di UIX.mode, dan tiap mode dijalankan
-- lewat jalur yang sama dengan Muat Preset, yaitu menulis ke S lalu meminta
-- panel mengecat ulang. Jadi tidak ada mesin baru di sini, dan karenanya tidak
-- ada sumber bug baru. Ditambahkan 1 Januari 08:55.
judul(pMain, "Mode")
do
    local f = kartu(pMain, 112)
    -- Tingginya dipasang sendiri, bukan hasil kartu(), persis seperti kisi
    -- Akses Cepat di bawah. Yang menentukan tinggi di sini UIGridLayout, dan
    -- petaknya berukuran piksel tetap, jadi tinggi kartunya harus dihitung dari
    -- petaknya: dua baris kali 62, yaitu petak 52 ditambah sela 10, ditambah 16
    -- untuk padding atas dan napas di bawah. Tanpa ini kartunya 117 piksel
    -- sedangkan kisinya butuh 126, dan sembilan piksel kelebihannya menimpa
    -- kartu Mode aktif di bawahnya. Diperbaiki 1 Januari 13:20.
    f.Size = UDim2.new(1, 0, 0, 2 * 62 + 16)
    -- Sama seperti kartu Akses Cepat: UIGridLayout menata SEMUA anak kartu,
    -- termasuk garis aksen tepi kiri bawaan kartu, jadi garis itu menjadi
    -- kepingan kuning sebesar satu petak di sudut kiri atas. Disembunyikan.
    do
        local te = f:FindFirstChild("TepiAksen")
        if te then te.Visible = false end
    end
    local pad = Instance.new("UIPadding", f)
    pad.PaddingTop = UDim.new(0, 12)
    pad.PaddingLeft = UDim.new(0, 12)
    pad.PaddingRight = UDim.new(0, 12)
    local gr = Instance.new("UIGridLayout", f)
    gr.CellSize = UDim2.new(0.5, -5, 0, 52)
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

        -- Baris kedua dihitung dari tinggi baris pertama, bukan angka mati,
        -- supaya di hp yang hurufnya lebih besar keduanya tidak bertindihan.
        local nm = teks(b, def.nama, 12, T.dim, 28, 6, -34, true)
        -- Lima piksel, bukan dua. Kotak label lebih tinggi daripada hurufnya,
        -- jadi dua piksel menyisakan sela huruf yang cuma dua piksel juga.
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
                if kp.def.id == UIX.modeAktif then nama = kp.def.nama end
            end
        elseif UIX.modePernah then
            -- Mode tidak berpura-pura masih aktif sesudah isinya digeser
            -- sendiri oleh pemain. Lihat UIX.lepasMode.
            nama = "ubahan sendiri"
        end
        aktifLbl.Text = string.format("Mode aktif: %s  .  %d fitur menyala",
            nama, nyala)
    end

    local function pakaiMode(def)
        if UIX.modeAktif == def.id then
            -- Ketuk mode yang sedang aktif, semua fiturnya mati. Jadi
            -- tombolnya dua arah dan tidak perlu tombol mati terpisah.
            for _, k in ipairs(def.isi) do S[k] = false end
            UIX.modeAktif = nil
        else
            -- Penyapu, supaya berpindah mode selalu memberi keadaan yang sama
            -- tidak peduli apa yang hidup sebelumnya. Esp* dan Col*
            -- dikecualikan: keduanya bukan fitur melainkan isi dropdown Target
            -- ESP dan Isi Collect. Kalau ikut tersapu, kedua dropdown itu
            -- kosong sesudah mode pertama ditekan dan pemain harus mengisinya
            -- ulang sendiri.
            for k, v in pairs(S) do
                if type(v) == "boolean"
                    and not string.find(k, "^Esp")
                    and not string.find(k, "^Col") then
                    S[k] = false
                end
            end
            for _, k in ipairs(def.isi) do S[k] = true end
            if def.esp then
                for k, v in pairs(def.esp) do S[k] = v end
            end
            UIX.modeAktif = def.id
            -- Melompat ke tab terkait. Bukan sekadar kenyamanan: inilah yang
            -- mengajari pemain baru di mana setelan lanjutannya tinggal.
            if def.tab then pcall(pilih, def.tab) end
        end
        UIX.modePernah = true
        if UIX.repaintAll then UIX.repaintAll() end
        if UIX.segarPin then pcall(UIX.segarPin) end
        if UIX.hitungSeksi then pcall(UIX.hitungSeksi) end
        UIX.segarMode()
        if UIX.modeAktif then
            say("Mode %s, %d fitur dinyalakan", def.nama, #def.isi)
        else
            say("Mode %s dimatikan", def.nama)
        end
    end

    for _, kp in ipairs(kepingan) do
        kp.b.MouseButton1Click:Connect(function() pakaiMode(kp.def) end)
    end

    repaints[#repaints+1] = function() pcall(UIX.segarMode) end
    UIX.segarMode()
end

-- Akses cepat. Saklar yang paling sering dinyalakan dikumpulkan di satu kisi,
-- jadi untuk memulai sesi tidak perlu berpindah-pindah halaman dulu. Tiap
-- kepingan membaca S yang sama dengan saklar panjangnya, jadi keduanya selalu
-- menunjukkan keadaan yang sama.
judul(pMain, "Akses Cepat")

-- Dua slider ini menulis nilai yang sama dengan slider di tab Player, dan
-- keduanya ikut daftar segar, jadi menggeser di sini langsung terlihat di sana
-- dan sebaliknya. Ditaruh paling atas atas permintaan 30 Desember 17:24.
geser(pMain, "Movement Speed", "WalkSpeed, bawaan game 16", 16, 200, 2,
    function() return WALK_SPEED end, function(v) WALK_SPEED = v end, "%d")
geser(pMain, "Fly Speed", "dipakai fitur Fly, Shift dua kali lipat", 20, 400, 10,
    function() return FLY_SPEED end, function(v) FLY_SPEED = v end, "%d")

-- Isinya tidak lagi tetap. Pemain memilih sendiri fitur mana yang dipin lewat
-- dropdown Isi Akses Cepat di tab Config, jadi panel ikut kebiasaan pemakainya.
do
    local f = kartu(pMain, 280)
    -- Kartu ini memakai UIGridLayout, dan layout itu menata SEMUA anak kartu,
    -- termasuk garis aksen tepi kiri bawaan kartu. Akibatnya garis itu menjadi
    -- kepingan kuning sebesar satu petak di sudut kiri atas tiap kali kursor
    -- lewat. Dilaporkan 30 Desember 17:14. Disembunyikan, karena yang hilang
    -- cuma hiasan tepi untuk satu kartu ini saja.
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
        table.sort(urut, function(x, y) return UIX.nama[x] < UIX.nama[y] end)

        for i = 1, math.max(#urut, #kolam) do
            local b = kolam[i]
            if not b and urut[i] then
                b = Instance.new("TextButton")
                b.BackgroundColor3 = T.card2
                b.BorderSizePixel = 0
                b.AutoButtonColor = false
                b.Font = Enum.Font.GothamBold
                b.TextSize = 12
                b.TextColor3 = T.dim
                b.TextXAlignment = Enum.TextXAlignment.Left
                b.LayoutOrder = i
                b.Parent = f
                Instance.new("UICorner", b).CornerRadius = UDim.new(0, 9)

                local lampu = Instance.new("Frame")
                lampu.Name = "Lampu"
                lampu.Size = UDim2.fromOffset(8, 8)
                lampu.Position = UDim2.new(0, 14, 0.5, -4)
                lampu.BackgroundColor3 = T.off
                lampu.BorderSizePixel = 0
                lampu.Parent = b
                Instance.new("UICorner", lampu).CornerRadius = UDim.new(1, 0)

                b.MouseButton1Click:Connect(function()
                    local key = b:GetAttribute("Kunci")
                    if key and S[key] ~= nil then
                        S[key] = not S[key]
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
                    b.Text = "        " .. UIX.nama[key]
                    b.Visible = true
                else
                    b.Visible = false
                end
            end
        end

        local baris = math.ceil(math.max(#urut, 1) / 2)
        f.Size = UDim2.new(1, 0, 0, baris * 52 + 16)
    end

    -- warna lampu mengikuti keadaan saklar
    repaints[#repaints+1] = function()
        for _, b in ipairs(kolam) do
            if b and b.Parent and b.Visible then
                local key = b:GetAttribute("Kunci")
                local on = key and S[key] == true
                b.TextColor3 = on and T.ok or T.dim
                local lampu = b:FindFirstChild("Lampu")
                if lampu then lampu.BackgroundColor3 = on and T.ok or T.off end
            end
        end
    end

    UIX.segarPin()
end

judul(pMain, "Status")
local statCard = kartu(pMain, 104)
local stat = Instance.new("TextLabel")
stat.Size = UDim2.new(1, -28, 1, -20)
stat.Position = UDim2.fromOffset(14, 10)
stat.BackgroundTransparency = 1
stat.Font = Enum.Font.Gotham
stat.TextSize = 12
stat.TextColor3 = T.text
stat.TextXAlignment = Enum.TextXAlignment.Left
stat.TextYAlignment = Enum.TextYAlignment.Top
stat.RichText = true
stat.Text = "  siap"
stat.Parent = statCard

-- Seksi ini dulu bernama Pintasan tapi berisi tombol Sembunyikan Panel dan
-- salin undangan Discord, sedangkan daftar tombol pintas yang sebenarnya ada di
-- Pengaturan, di dalam kartu Info, bercampur satu kalimat tentang cara kerja
-- Auto Shot. Akibatnya tombol pintas jadi fitur yang hampir tidak ditemukan:
-- namanya di halaman depan, isinya di halaman terakhir. Sekarang isinya keenam
-- tombolnya. Sembunyikan Panel sudah punya kembaran di Pengaturan, jadi yang di
-- sini dibuang, dan Discord pindah ke kartu Info. Ditukar 1 Januari 08:55.
judul(pMain, "Pintasan")
do
    local daftar = {
        { "B",      "sembunyikan atau buka panel" },
        { "H",      "sembunyikan atau buka HUD tempur" },
        { "C",      "terbang hidup atau mati" },
        { "V",      "no clip hidup atau mati" },
        { "Delete", "matikan semua fitur, tekan lagi untuk kembali" },
        { "End",    "unload script" },
    }
    -- Tinggi baris ikut besar huruf, jadi daftar ini tetap muat di hp yang
    -- hurufnya diperbesar, dan tidak menyisakan ruang kosong di laptop.
    -- Tinggi kartunya dihitung dari baris terakhir, bukan ditaksir: baris
    -- pertama mulai di y 8, tiap baris berikutnya turun tinggiBaris, dan baris
    -- terakhir setinggi satu label penuh. Delapan piksel terakhir napas bawah.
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

-- Combat
-- Dulu "Exploit Class Settings", satu-satunya judul seksi berbahasa Inggris
-- di antara Senjata, Peti, Gerak, Tas, dan Bahan, sekaligus menampung 11 dari
-- 16 kontrol halaman ini. Dipecah jadi Auto Shot dan Lanjutan, 1 Januari
-- 03:25.
judul(pCombat, "Auto Shot")
saklar(pCombat, "AutoShot", "Auto Shot", "tembak musuh terdekat, senjata dipegang")
tombol(pCombat, "TES 1 TEMBAK", "uji satu paket, lapor HP sebelum dan sesudah", function(b)
    b.Text = "    menguji..."
    local hasil = testShot()
    say("tes tembak: %s", hasil)
    b.Text = "    " .. hasil
    task.delay(5, function()
        if b and b.Parent then b.Text = "    TES 1 TEMBAK" end
    end)
end)
geser(pCombat, "Paket per Siklus", "berapa kali menembak tiap putaran",
    1, 5, 1, function() return SHOTS_PER end, function(v) SHOTS_PER = v end, "%d")
geser(pCombat, "Jarak Tembak (Studs)", "musuh di luar jarak ini tidak dibidik",
    50, 5000, 50, function() return SHOOT_RANGE end, function(v) SHOOT_RANGE = v end, "%d")
geser(pCombat, "Jeda Siklus", "detik antar siklus, 0,1 ikut tick server",
    0.05, 1, 0.05, function() return SHOOT_GAP end, function(v) SHOOT_GAP = v end, "%.2f s")

geser(pCombat, "Max Targets", "batas musuh atau titik tiap putaran",
    1, 20, 1, function() return MAX_TARGETS end, function(v) MAX_TARGETS = v end, "%d")
dropdown(pCombat, "Mode Tembak",
    "serbu tercepat, sapu serentak, pintar berhitung",
    { { "serbu", "Serbu" }, { "pintar", "Pintar" }, { "sapu", "Sapu" } },
    function() return SHOT_MODE end, function(v) SHOT_MODE = v end)
dropdown(pCombat, "Mode Bidik",
    "titik kena dari jauh, moncong hanya dekat",
    { { "target", "Titik Kena" }, { "moncong", "Moncong" } },
    function() return AIM_MODE end, function(v) AIM_MODE = v end)
saklarVar(pCombat, "Rotasi Senjata",
    "senjata baru langsung dapat jatah penuh",
    function() return ROTASI_GUN end, function(v) ROTASI_GUN = v end)

-- Dua saklar yang mengubah cara kerjanya, bukan sasarannya, jadi tempatnya
-- memang terpisah dari pengaturan bidikan di atas.
judul(pCombat, "Lanjutan")
saklar(pCombat, "ExploitWeapon", "Exploit Weapon",
    "client tidak pernah menghalangi tembakan")
saklar(pCombat, "AntiLag", "Anti Lag",
    "hemat beban, damage tidak berubah")


judul(pCombat, "Senjata")

-- Daftar senjata hasil pindai, sekarang murni informasi. Rotasi memilih sendiri
-- dua senjata ber-damage tertinggi, jadi tidak ada lagi yang perlu diklik.
-- Dua teratas ditandai [1] dan [2], dan senjata penutup diberi keterangan.
local gunFrame = Instance.new("Frame")
gunFrame.Size = UDim2.new(1, 0, 0, 28)
gunFrame.BackgroundColor3 = T.card
gunFrame.BorderSizePixel = 0
gunFrame.LayoutOrder = nextOrd()
-- Ikut masuk ke kartu kelompoknya, sama seperti kartu lain, supaya daftar ini
-- tidak berdiri di luar kotak kelompok.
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

tombol(pCombat, "Pindai Senjata", "baca ulang senjata di tangan dan tas", pindaiGun)
pindaiGun()

geser(pCombat, "Serahkan di HP", "persen darah, 0 berarti sekali tembak mati",
    0, 90, 5, function() return SNIPE_HP end, function(v) SNIPE_HP = v end, "%d%%")
geser(pCombat, "Ambang Rotasi", "penolakan beruntun sebelum ganti senjata",
    1, 12, 1, function() return ROT_AMBANG end, function(v) ROT_AMBANG = v end, "%d")

saklarVar(pCombat, "Last Hit Sniper",
    "musuh sekarat ditutup sniper",
    function() return LAST_HIT end, function(v) LAST_HIT = v end)
saklarVar(pCombat, "Auto Equip Senjata",
    "ambil senjata dari tas kalau tangan kosong",
    function() return AUTO_EQUIP end, function(v) AUTO_EQUIP = v end)

-- Survival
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


-- Tab sendiri untuk dungeon Corrupt, permintaan 30 Desember 10:10.
-- Isinya dipindah utuh dari tab Player, yang mulai terlalu panjang.
judul(pCorrupt, "Dungeon Corrupt")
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
-- Pemilih tahap, supaya satu bagian bisa diuji tanpa mengulang seluruh larian.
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

-- Kartu tahap. Larian panjang ini bekerja jauh dari pandangan pemain, jadi
-- tahap keberapa dan apa yang sedang ditunggu harus kelihatan.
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

-- Kartu Keadaan Corrupt dicabut 31 Desember 15:15. Kalimatnya ditulis untuk
-- melacak bug, bukan untuk dibaca sambil bermain, dan pengguna menyatakan
-- justru bikin pusing. DUNG.korPesan masih ada dan masih diisi, jadi kartunya
-- gampang dipasang lagi kalau suatu saat perlu melacak sesuatu.

-- Papan urutan warna, permintaan 30 Desember 19:15. Tiga baris: konsol yang
-- sedang dikerjakan, warna yang sudah terbaca, dan sudah berapa tombol
-- ditekan dari urutan itu. Dengan ini salah baca kelihatan langsung di
-- layar, tanpa harus merekam dump dulu.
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
            lk.Text = "Konsol : -"
            lw.Text = "Warna : -"
            lt.Text = "Tekan : 0 dari 0"
            lw.TextColor3 = T.dim
            return
        end
        lk.Text = "Konsol : " .. tostring(d.konsol)
        lw.Text = "Warna : " .. tostring(d.warna)
        lt.Text = string.format("Tekan : %d dari %d", d.tekan or 0, d.total or 0)
        -- Ulangan dan tekanan dobel ikut ditampilkan, karena itulah penyebab
        -- babak gagal yang paling sulit dilihat dari layar.
        if (d.ulang or 0) > 0 or (d.dobel or 0) > 0 then
            lt.Text = lt.Text .. string.format(" . ulang %d, dobel %d",
                d.ulang or 0, d.dobel or 0)
        end
        lw.TextColor3 = (d.warna ~= "-") and T.acc or T.dim
        -- Bacaan terakhir yang kurang panjang ikut ditampilkan, supaya kalau
        -- peragaannya macet langsung kelihatan warna ke berapa yang terlewat.
        if d.warna == "-" and d.gagal and d.gagal ~= "" then
            lw.Text = "Warna : kurang (" .. tostring(d.gagal) .. ")"
            lw.TextColor3 = Color3.fromRGB(226, 170, 84)
        end
    end
end

judul(pCorrupt, "Galeon Hantu")
saklar(pCorrupt, "GalleonRun", "Galeon Jalur Penuh",
    "lonceng sampai hadiah, berputar sendiri")
tombol(pCorrupt, "    Rekam Petak Pemicu Boss",
    "berdiri di petak pemicu boss, lalu tekan",
    function() GAL.rekamBoss() end)

-- Kartu tahap galeon. Lariannya berputar jauh dari pandangan pemain, jadi
-- tahap keberapa dan sisa hitungan mundurnya harus kelihatan.
do
    local f = kartu(pCorrupt, 62)
    teks(f, "Tahap Galeon", 12, T.dim, 14, 8, -20)
    local lbl = teks(f, "mati", 12, T.acc, 14, 24, -20, true)
    local jam = teks(f, "Sisa waktu : -", 11, T.dim, 14, 42, -20)
    bungkus(f, lbl)
    bungkus(f, jam)
    repaints[#repaints+1] = function()
        local t = GAL.keadaan and GAL.keadaan() or "mati"
        lbl.Text = t
        lbl.TextColor3 = (t == "mati") and T.dim or T.acc
        jam.Text = "Sisa waktu : " .. (GAL.jamTampil and GAL.jamTampil() or "-")
    end
end

-- Tab Material. Tempat fitur pengumpul bahan nanti tumbuh: auto pick
-- material dan auto sack material. Untuk sekarang isinya baru setelan
-- jangkauan tas, yang dipakai bersama oleh larian Corrupt.
judul(pMaterial, "Tas")
geser(pMaterial, "Jangkauan Tas",
    "pengaman saja, 2000 stud sudah sepeta",
    50, 5000, 50,
    function() return HID.tasRange or 150 end,
    function(v) HID.tasRange = v; HID.tasJauhOk = nil end,
    "%d stud")

judul(pMaterial, "Bahan")
saklar(pMaterial, "AutoSack", "Auto Sack Material",
    "sapu bahan ke tas tanpa perlu mendekat")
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
    "sapu bahan dan peti sepeta ke grinder")
saklar(pMaterial, "AutoBakar", "Auto Bakar",
    "sama, tapi ke campfire dan bukan logam")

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
        lbl.Text = MAT.tampil and MAT.tampil() or "mati"
        hit.Text = string.format("tas %d, grinder %d, campfire %d, peti %d, antar %d",
            MAT.masuk or 0, MAT.olah or 0, MAT.bakar or 0, MAT.peti or 0,
            MAT.antar or 0)
    end
end

do
    local f = kartu(pMaterial, 46)
    teks(f, "Hasil Uji Jarak Jauh", 12, T.dim, 14, 8, -20)
    local lbl = teks(f, "belum diuji", 12, T.acc, 14, 24, -20, true)
    bungkus(f, lbl)
    repaints[#repaints+1] = function()
        local v = HID.tasJauhOk
        local t = (v == nil) and "belum diuji"
            or (v and "diterima server" or "ditolak server, mendatangi satu per satu")
        lbl.Text = t
        lbl.TextColor3 = (v == false) and T.dim or T.acc
    end
end

-- Chests
judul(pChest, "Peti")
saklar(pChest, "Chest", "Auto Chests", "buka peti yang belum dijarah di sekitar")
tombol(pChest, "Reset Daftar Peti", "peti yang sudah ditandai dicoba lagi", function(b)
    chestDone = {}
    say("chest list cleared")
    b.Text = "    Daftar Peti Direset"
    task.delay(2, function() if b and b.Parent then b.Text = "    Reset Daftar Peti" end end)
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


-- Movement
judul(pMove, "Gerak")
saklar(pMove, "Fly", "Fly  [C]", "WASD, Space naik, Ctrl turun")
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
    b.Text = returnToBase() and "    Kembali Ke Base" or "    Base belum tercatat"
    task.delay(2, function() if b and b.Parent then b.Text = "    BASE TP" end end)
end)

-- Visual
-- Sesi pindah ke Pengaturan, 1 Januari 03:25. Anti AFK itu soal sesi main,
-- bukan soal perpindahan, jadi tempatnya memang bukan di halaman Gerak.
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
        -- Hijau berarti hidup, mengikuti aturan warna yang ditetapkan
        -- dalam kajian 1 Januari.
        lbl.TextColor3 = (t == "mati") and T.dim or T.ok
    end
end

judul(pVisual, "HUD")
local hudCard = kartu(pVisual, 58)
teks(hudCard, "HUD Tempur", 13, T.text, 14, 10, -140, true)
teks(hudCard, "musuh terdekat, damage pamungkas, laju paket",
    11, T.dim, 14, 30, -140)
local hudBtn = Instance.new("TextButton")
hudBtn.Size = UDim2.fromOffset(120, 26)
hudBtn.AnchorPoint = Vector2.new(1, 0.5)
hudBtn.Position = UDim2.new(1, -14, 0.5, 0)
hudBtn.BackgroundColor3 = T.card2
hudBtn.BorderSizePixel = 0
hudBtn.AutoButtonColor = false
hudBtn.Font = Enum.Font.GothamBold
hudBtn.TextSize = 11
hudBtn.Parent = hudCard
Instance.new("UICorner", hudBtn).CornerRadius = UDim.new(0, 8)
local function catHud()
    hudBtn.Text = hud.Visible and "ON" or "OFF"
    hudBtn.TextColor3 = hud.Visible and T.ok or T.dim
end
catHud()
hudBtn.MouseButton1Click:Connect(function()
    hud.Visible = not hud.Visible
    catHud()
end)

judul(pVisual, "ESP")
saklar(pVisual, "ESP", "Item ESP", "penanda untuk benda dan makhluk di dunia")
dropdown(pVisual, "Gaya Penanda Badan",
    "aura menyala atau kotak garis saja",
    { { "aura", "Aura" }, { "kotak", "Kotak Hitbox" } },
    function() return ESP_OPSI.gaya end,
    function(v)
        ESP_OPSI.gaya = v
        pcall(espClear)
    end)
dropdown(pVisual, "Target ESP", "apa saja yang ditandai Item ESP",
    { { "EspLoot", "Loot, biru" }, { "EspPeti", "Peti, emas" },
      { "EspMakhluk", "Makhluk, merah" }, { "EspBoss", "Boss, oranye" } },
    function(k) return S[k] == true end,
    function(k, v) S[k] = v end, true)
saklar(pVisual, "ArenaESP", "ESP Arena Natal",
    "arena boss Natal, teka-teki, dan bahannya")
saklar(pVisual, "PlayerESP", "Player ESP", "pemain lain disorot beserta jarak dan HP")

-- Pencari Ikan Langka dan Terumbu Bawah Air dipindah ke halaman Bertahan
-- pada 1 Januari 01:52, supaya berkumpul dengan Auto Fishing. Keduanya fitur
-- memancing, bukan tampilan, dan dengan begitu halaman Tampilan tinggal HUD,
-- ESP, Lighting, dan Boost FPS.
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
    l.Text = "finder mati"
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
            b.Text = "    belum ada target"
        elseif warp(CFrame.new(t.pos + Vector3.new(0, 8, 0))) then
            say("teleport ke %s", t.nama)
            b.Text = string.format("    menuju %s", t.nama)
        else
            b.Text = "    karakter belum siap"
        end
        task.delay(2.5, function()
            if b and b.Parent then b.Text = "    Teleport ke Ikan Terdekat" end
        end)
    end)
-- Alat periksa, bukan fitur. Kalau ada ikan langka di depan mata tapi tidak
-- tertandai, tombol ini memberitahu di mana persisnya dia berdiri di pohon
-- Workspace, dan dengan nama apa, supaya pemeriksaannya bisa diperbaiki.
tombol(pHidup, "Periksa Ikan Dekat", "lapor jalur ikan langka di sekitar",
    function(b)
        local hp = hrp()
        if not hp then
            b.Text = "    karakter belum siap"
            return
        end
        local temu, n = {}, 0
        for _, d in ipairs(Workspace:GetDescendants()) do
            local kena = false
            if d.Name == "CrownUI" then
                kena = true
            elseif d:IsA("TextLabel") and string.find(d.Text, "Rare", 1, true) then
                kena = true
            end
            if kena then
                local m = d:FindFirstAncestorWhichIsA("Model") or d.Parent
                local p = m and pivotOf(m)
                if p and (p - hp.Position).Magnitude <= 2000 then
                    n = n + 1
                    if n <= 6 then
                        temu[#temu+1] = string.format("%s di %s, %dm",
                            m.Name,
                            m.Parent and m.Parent.Name or "-",
                            math.floor((p - hp.Position).Magnitude))
                    end
                end
            end
        end
        if n == 0 then
            say("tidak ada mahkota atau label Rare dalam 2000 studs")
            b.Text = "    tidak ada yang ketemu"
        else
            say("ikan langka terdekat: %s", table.concat(temu, " | "))
            b.Text = string.format("    %d ketemu, lihat baris status", n)
        end
        task.delay(6, function()
            if b and b.Parent then b.Text = "    Periksa Ikan Dekat" end
        end)
    end)
tombol(pHidup, "Hapus Penanda Berbayar", "buang penanda berbayar yang tersimpan",
    function(b)
        local n = #IKAN.ping
        IKAN.ping = {}
        b.Text = string.format("    %d penanda dibuang", n)
        task.delay(2.5, function()
            if b and b.Parent then b.Text = "    Hapus Penanda Berbayar" end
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
    l.Text = "esp terumbu mati"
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
            b.Text = "    nyalakan ESP terumbu dulu"
        elseif warp(CFrame.new(t.pos + Vector3.new(0, 160, 0))) then
            say("teleport ke terumbu %s", t.nama)
            b.Text = string.format("    menuju %s", t.nama)
        else
            b.Text = "    karakter belum siap"
        end
        task.delay(2.5, function()
            if b and b.Parent then b.Text = "    Teleport ke Terumbu Terdekat" end
        end)
    end)

judul(pVisual, "Lighting")
saklar(pVisual, "NoFog", "No Fog", "kabut hilang, jarak pandang terbuka")
saklar(pVisual, "NoShadow", "No Shadow", "bayangan mati, area gelap jadi terlihat")
judul(pVisual, "Boost FPS")
saklar(pVisual, "BoostFPS", "Boost FPS",
    "pangkas gambar, kembali saat dimatikan")
dropdown(pVisual, "Level Boost",
    "ringan hanya render, sedang plus partikel",
    { { "ringan", "Ringan" }, { "sedang", "Sedang" } },
    function() return HID.boostLevel or "sedang" end,
    function(v) HID.boostLevel = v end)

-- Config
-- ================= PRESET CONFIG =================
-- Semua setelan bisa disimpan ke file lalu dimuat lagi. Isi file di disk adalah
-- data dari luar: bisa rusak, bisa diubah tangan, bisa juga dibuat versi script
-- yang lain. Jadi tiap nilai dicocokkan ulang dengan jangkauan slidernya atau
-- daftar nilai yang sah, dan kunci yang tidak dikenal diabaikan begitu saja.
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
    { "colRange", 5, 200, function() return HID.colRange end, function(v) HID.colRange = v end },
    { "healAt", 30, 100, function() return HID.healAt end, function(v) HID.healAt = v end },
    { "tembus", 0, 0.9, function() return UIX.tembus end,
        function(v)
            UIX.tembus = v
            m.BackgroundTransparency = math.min(0.6, v)
            for _, f in ipairs(UIX.kaca) do
                if f and f.Parent then f.BackgroundTransparency = v end
            end
        end },
    { "skala", 0.7, 2.0, function() return UIX.skala or 1 end,
        function(v)
            UIX.skala = v
            sg:SetAttribute("SkalaUser", v)
        end },
    -- Letak panel sengaja tidak ikut disimpan, permintaan 1 Januari 08:18:
    -- tiap kali script dijalankan panelnya harus muncul di tengah layar.
    -- Dulu posX dan posY ikut tersimpan, dan begitu keduanya dipasang
    -- kembali saat muat otomatis, atribut Digeser ikut menyala, sehingga
    -- ukurPanel tidak lagi boleh menengahkan panelnya. Akibatnya panel
    -- muncul di tempat terakhir ia diseret, bukan di tengah. Menggeser
    -- panel tetap bisa seperti biasa, cuma tidak diingat sampai
    -- dijalankan berikutnya.
}

KON.boolean = {
    { "ROTASI_GUN", function() return ROTASI_GUN end, function(v) ROTASI_GUN = v end },
    { "LAST_HIT", function() return LAST_HIT end, function(v) LAST_HIT = v end },
    { "AUTO_EQUIP", function() return AUTO_EQUIP end, function(v) AUTO_EQUIP = v end },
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
    { "espGaya", { aura = true, kotak = true },
        function() return ESP_OPSI.gaya end, function(v) ESP_OPSI.gaya = v end },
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
    if type(d) ~= "table" then return false, "isi preset bukan tabel" end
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
    -- Preset menulis ke S sendiri, jadi keadaan sesudahnya bukan lagi isi mode
    -- mana pun. Labelnya ikut dilepas, supaya panel tidak mengaku masih berada
    -- di mode yang sudah tidak berlaku.
    if UIX.lepasMode then UIX.lepasMode() end
    return true
end

-- nama file dibersihkan: hanya huruf, angka, strip, dan garis bawah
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
    if not KON.bisa() then return false, "executor tidak punya writefile" end
    local teksJson = KON.sandi(KON.kumpul())
    if not teksJson then return false, "gagal menyandi preset" end
    if typeof(makefolder) == "function" and typeof(isfolder) == "function" then
        if not isfolder(KON.folder) then pcall(makefolder, KON.folder) end
    end
    local ok = pcall(writefile, KON.jalur(n), teksJson)
    return ok, ok and ("tersimpan sebagai " .. KON.bersih(n)) or "gagal menulis file"
end

function KON.muat(n)
    if not KON.bisa() then return false, "executor tidak punya readfile" end
    local jalur = KON.jalur(n)
    if not isfile(jalur) then return false, "preset " .. KON.bersih(n) .. " tidak ada" end
    local ok, teksJson = pcall(readfile, jalur)
    if not ok then return false, "gagal membaca file" end
    local d = KON.urai(teksJson)
    if not d then return false, "isi file rusak" end
    local ok2, kenapa = KON.terap(d)
    if not ok2 then return false, kenapa end
    return true, "preset " .. KON.bersih(n) .. " dimuat"
end

function KON.hapus(n)
    if typeof(delfile) ~= "function" or not KON.bisa() then return false, "tidak didukung" end
    local jalur = KON.jalur(n)
    if not isfile(jalur) then return false, "preset tidak ada" end
    local ok = pcall(delfile, jalur)
    return ok, ok and "preset dihapus" or "gagal menghapus"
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

-- Daftar preset yang ada di folder. Satu baris satu preset; yang ditandai akan
-- dimuat otomatis tiap kali script dieksekusi.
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
        if b and b.Parent then b.Text = "    Simpan Preset" end
    end)
end)
tombol(pConfig, "Muat Preset", "pakai setelan dari preset yang dipilih", function(b)
    local ok, kenapa = KON.muat(KON.nama)
    say("%s", kenapa)
    b.Text = "    " .. kenapa
    for _, f in ipairs(repaints) do pcall(f) end
    task.delay(2.5, function()
        if b and b.Parent then b.Text = "    Muat Preset" end
    end)
end)
tombol(pConfig, "Hapus Preset", "tekan dua kali, berkasnya hilang", function(b)
    -- Dua klik, sama seperti tombol keluar. Sebelum 1 Januari 03:18 tombol
    -- ini menghapus berkas seketika, padahal tombol keluar yang akibatnya
    -- lebih ringan justru minta konfirmasi. Keadaannya dititip di attribute
    -- supaya tidak perlu variabel baru di luar fungsinya.
    if b:GetAttribute("Minta") ~= true then
        b:SetAttribute("Minta", true)
        b.Text = "    tekan lagi untuk hapus " .. tostring(KON.nama)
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
        if b and b.Parent then b.Text = "    Hapus Preset" end
    end)
end)
tombol(pConfig, "Auto Load Preset Ini", "muat preset otomatis saat dijalankan",
    function(b)
        local auto = KON.autoNama()
        local hasil
        if auto == KON.bersih(KON.nama) then
            KON.setAuto(nil)
            hasil = "auto load dimatikan"
        else
            KON.setAuto(KON.nama)
            hasil = "auto load: " .. KON.bersih(KON.nama)
        end
        say("%s", hasil)
        b.Text = "    " .. hasil
        KON.segar()
        task.delay(2.5, function()
            if b and b.Parent then b.Text = "    Auto Load Preset Ini" end
        end)
    end)
tombol(pConfig, "Salin Preset ke Clipboard", "buat dipindah ke perangkat lain", function(b)
    local teksJson = KON.sandi(KON.kumpul())
    local salin = (setclipboard) or (toclipboard) or (writeclipboard)
        or (syn and syn.write_clipboard)
    local ok = teksJson ~= nil and salin ~= nil and pcall(salin, teksJson)
    b.Text = ok and "    Tersalin!" or "    executor tidak punya setclipboard"
    task.delay(2.5, function()
        if b and b.Parent then b.Text = "    Salin Preset ke Clipboard" end
    end)
end)
tombol(pConfig, "Tempel Preset dari Clipboard", "pakai preset yang ada di clipboard sekarang",
    function(b)
        local baca = (getclipboard) or (readclipboard) or (getclipboardtext)
        local hasil = "executor tidak punya getclipboard"
        if baca then
            local ok, isi = pcall(baca)
            if ok and type(isi) == "string" and #isi > 0 then
                local d = KON.urai(isi)
                if d then
                    local ok2, kenapa = KON.terap(d)
                    hasil = ok2 and "preset dari clipboard dipakai" or kenapa
                    for _, f in ipairs(repaints) do pcall(f) end
                else
                    hasil = "isi clipboard bukan preset"
                end
            else
                hasil = "clipboard kosong"
            end
        end
        say("%s", hasil)
        b.Text = "    " .. hasil
        task.delay(2.5, function()
            if b and b.Parent then b.Text = "    Tempel Preset dari Clipboard" end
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
-- Dropdown "Kelas Perangkat" dicabut 1 Januari 07:46. Ia dulu memaksa kelas
-- perangkat supaya huruf dan ukuran panel dihitung ulang dengan cara kelas
-- itu. Sejak ukurannya dipatok pada satu kanvas, kelas perangkat tidak lagi
-- menggerakkan apa pun, jadi dropdown itu cuma tombol mati. Yang mengatur
-- besar kecil sekarang cuma satu: geser Skala Panel di bawah ini.
geser(pConfig, "Transparansi Panel", "0 pekat, 0,9 nyaris tembus pandang",
    0, 0.9, 0.05, function() return UIX.tembus end,
    function(v)
        UIX.tembus = v
        m.BackgroundTransparency = math.min(0.6, v)
        for _, f in ipairs(UIX.kaca) do
            if f and f.Parent then f.BackgroundTransparency = v end
        end
    end, "%.2f")
geser(pConfig, "Skala Panel", "perbesar atau perkecil seluruh isi panel",
    0.7, 2.0, 0.05, function() return UIX.skala or 1 end,
    function(v)
        UIX.skala = v
        sg:SetAttribute("SkalaUser", v)
    end, "%.2f")
-- Satu jalan untuk dua pintu. Tombol ini dan tombol Delete dulu punya salinan
-- kodenya sendiri-sendiri, jadi waktu pembatalan ditambahkan ke tombol Delete
-- pada 1 Januari 03:18, tombol di panel ini tertinggal dan tetap tidak bisa
-- dibatalkan. Dua perilaku berbeda untuk satu perintah yang sama.
UIX.matikanSemua = function()
    if UIX.matiLalu and (os.clock() - (UIX.matiT or 0)) < 4 then
        local n = 0
        for _, k in ipairs(UIX.matiLalu) do
            S[k] = true
            n = n + 1
        end
        UIX.matiLalu = nil
        if UIX.repaintAll then UIX.repaintAll() end
        if UIX.segarChip then pcall(UIX.segarChip) end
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
    if UIX.segarChip then pcall(UIX.segarChip) end
    if UIX.lepasMode then UIX.lepasMode() end
    return #daftar
end

tombol(pConfig, "Matikan Semua Fitur  [Delete]", "tekan lagi dalam 4 detik untuk mengembalikan",
    function(b)
        local n = UIX.matikanSemua()
        local kata
        if n < 0 then
            kata = string.format("%d fitur dikembalikan", -n)
        elseif n == 0 then
            kata = "tidak ada fitur yang menyala"
        else
            kata = string.format("%d dimatikan, tekan lagi untuk kembali", n)
        end
        say("%s", kata)
        b.Text = "    " .. kata
        task.delay(3, function()
            if b and b.Parent then b.Text = "    Matikan Semua Fitur  [Delete]" end
        end)
    end)
tombol(pConfig, "Sembunyikan Panel  [B]", "panel disembunyikan, script tetap jalan", function()
    m.Visible = false
end)
tombol(pConfig, "Unload Script  [End]", "semua fitur dimatikan dan panel ditutup", function(b)
    b.Text = "    tekan sekali lagi untuk unload"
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
-- Daftar tombol pintas yang dulu ada di sini pindah ke seksi Pintasan di
-- halaman Utama, tempat namanya memang sudah tertulis. Yang tinggal di sini
-- nomor versi dan tiga ubahan terakhir, supaya laporan bug bisa dilacak ke
-- berkas mana dan pemain punya tanda bahwa script ini masih dirawat.
-- Ditukar 1 Januari 08:55.
judul(pConfig, "Info")
do
    -- Sama seperti kartu Pintasan: tinggi dihitung dari baris terakhir. Judul
    -- di y 10, lalu "Ubahan terakhir" di y, lalu satu baris per ubahan.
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

-- Keadaan pemuatan lambang, apa adanya dari ContentProvider. Success berarti
-- gambarnya terpakai. Failure berarti asetnya ditolak, dan penyebab paling
-- sering adalah aset yang masih privat: aset yang diunggah ke Creator Dashboard
-- privat secara bawaan, sedangkan script ini berjalan di experience milik orang
-- lain. TimedOut berarti masih mungkin berhasil nanti, misalnya karena moderasi
-- belum selesai. None berarti mesin tidak pernah mencatat aset itu sama sekali,
-- biasanya karena ID-nya bukan ID gambar, melainkan Decal atau Sticker.
do
    local f = kartu(pConfig, 46)
    teks(f, "Lambang", 12, T.dim, 14, 8, -20)
    local lbl = teks(f, "", 12, T.cool, 14, 24, -20, true)
    bungkus(f, lbl)
    repaints[#repaints+1] = function()
        lbl.Text = string.format("%s  .  %s",
            tostring(IKONWARTA.status), tostring(IKONWARTA.sumber))
    end
end
tombol(pConfig, "Discord - Salin Undangan", "discord.gg/SgBZtPnTkd", function(b)
    local DISCORD = "https://discord.gg/SgBZtPnTkd"
    local copy = (setclipboard) or (toclipboard) or (writeclipboard) or (syn and syn.write_clipboard)
    local ok = copy ~= nil and pcall(copy, DISCORD)
    b.Text = ok and "    Tersalin!" or "    discord.gg/SgBZtPnTkd"
    task.delay(2.5, function()
        if b and b.Parent then b.Text = "    Discord - Salin Undangan" end
    end)
end)

-- Kelas perangkat yang terbaca, ditampilkan apa adanya. Tanpa ini, menguji
-- di emulator berarti menebak apakah panel membacanya sebagai hp, tablet,
-- atau meja. Ditambahkan 1 Januari 06:15.
do
    local f = kartu(pConfig, 46)
    teks(f, "Perangkat yang terbaca", 12, T.dim, 14, 8, -20)
    local lbl = teks(f, "", 12, T.cool, 14, 24, -20, true)
    bungkus(f, lbl)
    -- Wadah GUI ikut ditampilkan. Kalau suatu saat panel tidak muncul di
    -- executor tertentu, baris inilah yang menjawab sampai mana ia berhasil:
    -- gethui, CoreGui, PlayerGui, atau tidak satu pun. Ditambahkan
    -- 1 Januari 13:35.
    repaints[#repaints+1] = function()
        lbl.Text = string.format(
            "%s  .  %s  .  kanvas 883 x 760  .  diperkecil %s kali"
            .. "  .  wadah %s",
            tostring(sg:GetAttribute("Alat")),
            tostring(sg:GetAttribute("Layar")),
            tostring(sg:GetAttribute("Muat")),
            tostring(WADAH.nama))
    end
end

-- Dua baris ini pun dibungkus. Keduanya berdiri di atas pendaftaran tombol
-- pintas, jadi apa pun yang jatuh di sini ikut membawa tombol B dan C.
do
    local okP, errP = pcall(pilih, "main")
    if not okP then warn("[ArchHub] pilih main: " .. tostring(errP)) end
end
if UIX.terapkan then pcall(UIX.terapkan) end

-- Auto load. Dijalankan paling akhir supaya semua saklar dan slider sudah ada,
-- jadi nilai yang dimuat langsung terlihat di panel.
-- Dibungkus pcall seluruhnya. Blok ini berdiri tepat di atas pendaftaran
-- tombol pintas, jadi kalau satu nilai preset membuatnya berhenti, tombol B dan
-- C ikut tidak pernah terdaftar. Dilaporkan 30 Desember 16:00.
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
        -- laporan keadaan sesudah preset dipasang, supaya tidak perlu menebak
        if ok then
            local function w(b) return b and "ON" or "OFF" end
            say("preset %s: auto shot %s, rotasi %s, last hit %s (%s), auto equip %s",
                n, w(S.AutoShot), w(ROTASI_GUN), w(LAST_HIT), FINISH_NAMA, w(AUTO_EQUIP))
        end
    end
end)
if not okAuto then say("auto load gagal: %s", tostring(errAuto)) end

-- ---------- geser panel ----------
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

-- ---------- tombol melayang, untuk layar sentuh ----------
-- Dulu ini tombol toggle Fly. Permintaan 29 Desember: ganti jadi TP Base, karena
-- Fly sudah ada di tab Dunia dan tombol C, sementara pulang ke base adalah hal
-- yang paling sering ditekan di tengah permainan.
do
    local fg = Instance.new("Frame")
    fg.Size = UDim2.fromOffset(88, 88)
    fg.Position = UDim2.new(1, -110, 1, -180)
    fg.BackgroundTransparency = 1
    fg.Active = true
    fg.Draggable = true
    fg.Parent = sg

    local baseBtn = Instance.new("TextButton")
    baseBtn.Size = UDim2.fromScale(1, 1)
    baseBtn.BackgroundColor3 = T.card
    baseBtn.BackgroundTransparency = 0.15
    baseBtn.BorderSizePixel = 0
    baseBtn.AutoButtonColor = false
    baseBtn.Font = Enum.Font.GothamBold
    baseBtn.TextSize = 15
    baseBtn.TextColor3 = T.text
    baseBtn.Text = "TP\nBASE"
    baseBtn.Parent = fg
    Instance.new("UICorner", baseBtn).CornerRadius = UDim.new(1, 0)
    local st = Instance.new("UIStroke", baseBtn)
    st.Color = T.acc
    st.Thickness = 2

    baseBtn.MouseButton1Click:Connect(function()
        local ok = returnToBase()
        baseBtn.Text = ok and "PULANG" or "BELUM\nTERCATAT"
        task.delay(2, function()
            if baseBtn and baseBtn.Parent then baseBtn.Text = "TP\nBASE" end
        end)
    end)

end


-- Denyut bersama. Satu putaran untuk semua kartu, bukan satu putaran per
-- kartu, jadi bebannya tetap kecil walau kartunya puluhan. Kartu yang fiturnya
-- hidup diberi tepi kuningan yang bernapas pelan.
task.spawn(function()
    while alive do
        pcall(function()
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
        task.wait(0.08)
    end
end)

-- lencana di kanan atas ikut keadaan fitur yang menyala, dan saklar ikut
-- disegarkan supaya tetap cocok kalau fitur diubah lewat tombol lain
local nextPaint = 0
bind(RunS.Heartbeat, function()
    if not alive then return end
    if os.clock() >= nextPaint then
        nextPaint = os.clock() + 0.25
        for _, f in ipairs(repaints) do pcall(f) end
    end
    local nyala = 0
    for _, v in pairs(S) do if v then nyala = nyala + 1 end end
    local want = (nyala == 0) and "READY" or (nyala .. " AKTIF")
    if liveBadge.Text ~= want then
        liveBadge.Text = want
        liveBadge.TextColor3 = (nyala == 0) and T.dim or T.ok
        -- berdenyut sebentar tiap kali angkanya berubah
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
    stat.Text = string.format(
        '<font color="#F5A63C">%s</font>\n'
        .. '<font color="#828E9C">FOOD</font> %d   <font color="#828E9C">O2</font> %d'
        .. '   <font color="#828E9C">HP</font> %s\n'
        .. '<font color="#828E9C">PETI</font> %d   <font color="#828E9C">TEMBAK</font> %d'
        .. '   <font color="#828E9C">MATI</font> %d   <font color="#828E9C">PELURU</font> %s\n'
        .. '<font color="#828E9C">HEAL</font> %d   <font color="#828E9C">POOF</font> %d'
        .. '   <font color="#828E9C">BARANG</font> %d   <font color="#828E9C">MAKAN</font> %d\n'
        .. '<font color="#828E9C">%s</font>',
        UIX.modeTampil(),
        math.floor(tonumber(att("Food")) or 0),
        math.floor(tonumber(att("O2")) or 0),
        h and tostring(math.floor(h.Health)) or "-",
        stats.chests,
        stats.shots,
        stats.kills,
        (select(1, ammoInfo())),
        stats.heals,
        stats.casts,
        stats.loot,
        stats.eats,
        UIX.pesanTampil())

    -- Baris kaki: keadaan karakter, bukan lagi kalimat kerja script. Permintaan
    -- 30 Desember 17:24: kalimat seperti "pegang Fishing Rod dulu" dibuang,
    -- yang tinggal angka yang memang ingin dilihat sambil bermain. Kalimat
    -- kerjanya tetap ada di kartu Status tab Main dan di HUD.
    if UIX.kakiTxt then
        local nyala = 0
        for _, v in pairs(S) do if v then nyala = nyala + 1 end end
        local abu = '<font color="#828E9C">'
        local jalan = h and math.floor(h.WalkSpeed) or 0
        local lompat = h and math.floor(h.JumpPower or 0) or 0
        UIX.kakiTxt.Text = string.format(
            '%sHP</font> %s/%s   %sFOOD</font> %d   %sO2</font> %d'
            .. '   %sJALAN</font> %d   %sTERBANG</font> %d%s'
            .. '   %sLOMPAT</font> %d   %sSTREAK</font> %d'
            .. '   %sFPS</font> %d   %sAKTIF</font> %d',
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

-- ---------- unload ----------
local function u()
    -- Larian Corrupt dihentikan lebih dulu. Kalau alive dipadamkan duluan,
    -- penjaga saklarnya ikut mati sebelum sempat mematikan larian, dan
    -- putaran tahap yang sedang jalan tidak pernah tahu script sudah dibuang.
    pcall(function() if DUNG.jaStop then DUNG.jaStop() end end)
    pcall(function() if GAL.stop then GAL.stop() end end)
    pcall(function() if AFK.bukaBawaan then AFK.bukaBawaan() end end)
    alive = false
    for k in pairs(S) do S[k] = false end
    pcall(stopFly)
    pcall(function() BOOST.on = false end)
    pcall(BOOST.pulih)
    pcall(fogRestore)
    pcall(shadowRestore)
    pcall(espClear)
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

-- Didaftarkan tepat sesudah u() lahir, bukan di baris terakhir file. Kalau ada
-- satu baris di bawah yang jatuh, pintu unload tetap terpasang, jadi memuat
-- ulang script tidak pernah meninggalkan dua panel sekaligus.
getgenv().__POTATO_SEA = { S=S, u=u, net=network, stats=stats, base=returnToBase }
getgenv().__ARCH_HUB = getgenv().__POTATO_SEA

-- ---------- close button on the title bar ----------
-- Dibuat sesudah u() supaya tombolnya memanggil fungsi unload yang asli,
-- bukan variabel global kosong.
do
    local x = Instance.new("TextButton")
    x.Name = "Close"
    -- Ukurannya tetap, karena kanvasnya tetap. Di hp tombol ini ikut
    -- mengecil bersama seluruh panel, bukan dibesarkan sendiri.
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

    -- klik pertama minta konfirmasi, supaya tidak tertutup karena salah pencet
    local minta = false
    x.MouseEnter:Connect(function() x.BackgroundColor3 = Color3.fromRGB(70, 30, 34) end)
    x.MouseLeave:Connect(function() x.BackgroundColor3 = Color3.fromRGB(44, 50, 60) end)
    do
        -- Tombol kecilkan sekarang selalu ada, bukan cuma di layar sentuh.
        -- Kanvasnya satu untuk semua perangkat, jadi kalau tombol ini cuma
        -- muncul di sentuh, kanvasnya jadi dua macam lagi. Di laptop pun ia
        -- berguna, dan penekan lamanya tetap: orb dan tombol B.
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
            ver.Text = "klik X lagi"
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
        -- Jalannya sama persis dengan tombol Matikan Semua Fitur di panel.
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
    -- B, H, dan C didaftarkan lebih awal di atas. Yang tersisa di sini hanya
    -- yang memang butuh u(), karena fungsi unload lahir tepat di atas baris ini.
    if not gp and i.KeyCode == Enum.KeyCode.End then u() end
end)

do
    local hp = hrp()
    baseCF = hp and hp.CFrame or nil
end
warn("[ArchHub] siap. C terbang, B sembunyikan panel, H sembunyikan HUD, X atau End unload.")
