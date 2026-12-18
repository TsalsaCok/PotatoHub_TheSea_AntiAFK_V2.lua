-- ARCHHUB  ·  Cyber Blueprint
--
-- Tab Waypoint : simpan / rename / favorite / delete / teleport (tombol atau klik 2x), delay per waypoint
-- Tab Record   : rekam pergerakan + replay hibrid (Humanoid + koreksi CFrame) + storage + export/import
-- Tab Auto     : Auto Grill (menu giling) + Auto Cook (menu resep) lewat prompt E dan klik tombol GUI
--                + Auto Beli Bahan di Toko Bahan (NPC) saat "Bahan kurang"; daging kurang = sesi dilewati
-- Tab Amethyst : Auto Teleport Event Amethyst Falls (Azure: 30m aktif / 30m istirahat)
--                + Auto Kalibrasi Perfect Machine Rod (langkah 1-3 manual, 4 bar otomatis)
-- Tab Christmas: Auto Antar Kado ke Rumah (+ bungkus kado otomatis)
-- Tab Pet      : Auto Pasang Pet per Lokasi (Gua Event Amethyst / Pulau Natal / lain)
-- Tab Notif    : Notifikasi Luck Server (in-game + webhook Discord opsional)
-- Tab Pinned   : fitur yang kamu pin (klik ikon ☆ di baris fitur)
-- Tab Settings : pengaturan hotkey terpusat, minimize, teleport, animasi UI, Anti AFK, Auto-Save
--                + info map yang sedang dimainkan (nama, PlaceId, GameId)
-- DETEKSI MAP  : nama map dibaca otomatis (MarketplaceService) dan tampil di header.
--                Fitur event bisa dibatasi hanya untuk map tertentu.
--
-- PENYIMPANAN  : waypoint + rekaman disimpan per map (map_<PlaceId>.json),
--                hotkey / pin / pengaturan disimpan global (settings.json).
--                Auto-save tertunda 1 detik, Save Now, Load From File, backup .bak,
--                serta Export/Import kode "ARCHHUB1:".
-- MIGRASI      : rekaman movement dari versi lama (recordings_v1.json) dimasukkan sekali
--                saat script ini pertama kali dijalankan di map mana pun. File lama tidak dihapus.
--
-- HOTKEY KUSTOM: atur seluruh hotkey dari halaman Settings.
--   Esc = batal, Backspace = kosongkan saat mengatur hotkey di Settings.
-- Default: B = minimize, R = record, P = replay.

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer

---------------------------------------------------------------------
-- TEMA (Cyber Blueprint)
---------------------------------------------------------------------
local T = {
    bg         = Color3.fromHex("#0B1220"),
    bg2        = Color3.fromHex("#0E1A30"),
    panel      = Color3.fromHex("#111B2E"),
    panel2     = Color3.fromHex("#16233B"),
    line       = Color3.fromHex("#1E3350"),
    accent     = Color3.fromHex("#1FB6FF"),
    accentDeep = Color3.fromHex("#1478D4"),
    text       = Color3.fromHex("#E6F1FF"),
    muted      = Color3.fromHex("#8FA6C4"),
    dark       = Color3.fromHex("#06101F"),
    danger     = Color3.fromHex("#FF5C6C"),
    ok         = Color3.fromHex("#3DDC97"),
    warn       = Color3.fromHex("#F5B94A"),
    off        = Color3.fromHex("#22304A"),
    selected   = Color3.fromHex("#1B4468"),
    running    = Color3.fromHex("#12483A"),
}

---------------------------------------------------------------------
-- PENGATURAN
---------------------------------------------------------------------
local DEFAULT_DELAY = 5       -- detik (default delay tiap waypoint baru)
local MIN_DELAY = 0.5
local MAX_DELAY = 86400

local SAMPLE_INTERVAL = 0.1   -- rekam 10 titik per detik
local CORRECT_DIST = 4        -- stud; selisih > ini => snap ke jalur rekaman
local STEER_GAIN = 0.25       -- kekuatan arahan Humanoid kembali ke jalur
local LOOP_GAP = 2            -- jeda antar putaran replay (detik)
local MIN_SPEED, MAX_SPEED = 0.25, 3

local HEADER_H = 46

---------------------------------------------------------------------
-- STATE
---------------------------------------------------------------------
local waypoints = {}
local selected = nil
local lastClickIndex, lastClickTime = nil, 0

local mode = "normal" -- "normal" | "max" | "min"
local connections = {}

-- Bersihkan koneksi input dari eksekusi ArchHub sebelumnya (jika executor menyediakan getgenv).
local runtimeEnv = (type(getgenv) == "function" and getgenv()) or _G
-- Re-execute: matikan instance lama DULU (simpan datanya, hentikan semua loop, kunci
-- penyimpanannya) supaya instance lama tidak menimpa file setelah instance baru memuat.
if type(runtimeEnv.__ARCHHUB_SHUTDOWN) == "function" then
    pcall(runtimeEnv.__ARCHHUB_SHUTDOWN)
    runtimeEnv.__ARCHHUB_SHUTDOWN = nil
    task.wait(0.3) -- beri waktu loop lama berhenti
end
if type(runtimeEnv.__ARCHHUB_CONNECTIONS) == "table" then
    for _, oldConnection in ipairs(runtimeEnv.__ARCHHUB_CONNECTIONS) do
        pcall(function() oldConnection:Disconnect() end)
    end
end
runtimeEnv.__ARCHHUB_CONNECTIONS = connections

local animEnabled = true
local autosaveEnabled = true
local antiAfkEnabled = true
local legacyMigrated = false

-- rute waypoint
local routeRunning = false
local routeToken = 0
local routeIndex = nil
local loopEnabled = false

-- recorder
local recordings = {}
local recSelected = nil
local recCounter = 0
local recording = false
local playing = false
local paused = false
local playToken = 0
local replayLoop = false
local startMode = "start"     -- "start" | "nearest"
local replaySpeed = 1

-- auto grill / auto cook
local RARITY_TABS = {"Common", "Uncommon", "Rare", "Epic", "Legendary", "Unknown", "Forgotten"}
local autoCfg = {
    grillTab = "Unknown",
    grillInterval = 30,   -- detik antar siklus grill
    cookTab = "Common",
    cookRecipe = "",      -- kosong = kartu pertama
    cookPlus = 0,         -- berapa kali klik tombol +
    cookWait = 450,       -- detik sesi masak (7m30s); masak lagi baru bisa setelah sesi selesai
    clickMode = "Koneksi", -- "Koneksi" (panggil fungsi tombol) | "Virtual" (klik mouse virtual)
    rodBack = true,       -- sesudah siklus grill/cook & balik ke spot: pegang rod lagi + Auto rod ON
    bagRefresh = true,    -- buka tas + bolak-balik tab sebelum grill supaya daftar ikan ter-refresh
    bagSell = false,      -- jual makanan (-> Diamond) lewat tas sebelum tiap siklus Cook
    sellMode = "Makanan Saja", -- "Makanan Saja" (daging tidak dijual, dipakai masak) | "Semua + Daging"
    autoBuy = false,      -- beli bahan toko (Bahan Roti, Bumbu Dapur, ...) saat bahan kurang
    buyMinCoins = 0,      -- jangan beli kalau Coins sesudah beli di bawah angka ini
    buyMode = "Borong Semua", -- "Borong Semua" (semua bahan qty 100 x buyTimes) | "Yang Kurang"
    buyTimes = 10,        -- mode Borong: berapa kali tombol BELI ditekan per bahan
    buyMaxStock = 5000,   -- mode Borong: bahan yang stoknya sudah >= ini tidak dibeli (0 = tanpa batas)
    buyMax = 500          -- maksimal unit yang dibeli per bahan per siklus
}
local autoSpots = {grill = nil, cook = nil, fish = nil, toko = nil, event = nil, eventBack = nil} -- CFrame, disimpan per map
local autoRunning = false
local autoGrillOn, autoCookOn = false, false
local autoMoved = false   -- true kalau siklus memindahkan karakter
local autoToken = 0
local autoStatusLbl
-- state fitur tambahan digabung dalam satu tabel supaya jumlah local top-level
-- tetap jauh di bawah batas 200 (beberapa executor, mis. Delta, menambah local sendiri)
local X = {}
X.autoCycleBusy = false -- true selama satu siklus grill/cook sedang berjalan

-- auto teleport event Amethyst Falls (Event Azure)
X.eventCfg = {
    activeDur = 1800,  -- detik event aktif (30m)
    breakDur = 1800,   -- detik istirahat (30m)
    anchor = nil       -- os.time() saat event terakhir dimulai (sinkron jadwal)
}
X.eventAutoOn = false
X.eventHoldSpot = nil   -- CFrame spot event selama karakter dipindah ke sana
-- X.eventStatusLbl
-- X.eventSyncManual       -- diisi di bagian AUTO TELEPORT EVENT

-- Machine Rod (kalibrasi mutasi rod)
X.mrCfg = {
    thr = 0.985,                   -- hanya tekan STOP kalau isi bar >= ambang ini (PERFECT)
    thrTimeout = 6,                -- detik; sesudah ini ambang turun ke 0.95 supaya tidak kehabisan waktu
    missOnFail = true,             -- kalau satu bar tidak PERFECT, bar berikutnya dibuat MISS
    precise = true,                -- Mode Presisi: perpanjang frame agar update bar jatuh di puncak
    lagMs = 3,                     -- jeda frame hasil belajar (otomatis)
    leadMs = 0,                    -- tekan STOP lebih awal (ms) kalau sering lewat penuh
    fpsBoost = true                -- setfpscap(240) selama kalibrasi supaya lebih presisi
}
X.machineBusy = false
X.mrLearn = {perfectMin = math.huge, goodMax = -math.huge} -- ambang grade yang teramati
-- X.machineStatusLbl
-- X.uiClick, X.uiConnClick: diisi dari blok klik Auto (dipakai kalibrasi Machine Rod)
X.eventMaps = {}        -- [tostring(PlaceId)] = true; kosong = fitur event boleh di semua map

-- Auto Antar Kado (event XmasGift)
X.giftCfg = {
    autoWrap = true,   -- bungkus kado di meja kalau warna yang diminta habis
    perColor = 5,      -- target stok per warna saat membungkus (tas maks 60 total)
    colors = {Common = true, Uncommon = true, Rare = true, Epic = true, Legendary = true, Unknown = true, Forgotten = true}
}
X.giftBusy = false      -- true selama satu langkah antar/bungkus kado berjalan

-- Favorite Ikan (filter berlaku untuk Favorite All / Unfavorite All & saring tampilan)
X.fishCfg = {
    name = "",            -- cari nama (sebagian), kosong = semua
    mut = "Semua",        -- "Semua" | "Bermutasi" | "Tidak Bermutasi"
    minW = 0,             -- berat minimal kg (0 = bebas)
    maxW = 0,             -- berat maksimal kg (0 = bebas)
    filterView = false,   -- sembunyikan kartu yang tidak cocok di tas
    showBar = true,       -- tombol FAV ALL / UNFAV ALL di atas bar filter tas
    favTop = false        -- ikan favorit dikelompokkan di atas
}

-- Auto Pasang Pet per Lokasi (nama pet dipisah koma, maks 2)
X.petCfg = {
    enabled = false,
    autoRod = true,    -- sesudah ganti pet & rod dipegang lagi, tombol Auto rod dinyalakan
    presets = {
        amethyst = "Big Evo Penguin, Evo Azure",
        natal = "Big Evo Penguin, Big Evo Arctic Fox",
        other = ""   -- kosong = pet tidak diubah
    }
}
X.petBusy = false

-- Notifikasi Luck Server
X.luckCfg = {
    enabled = false,
    threshold = 10000000, -- notif kalau luck server >= angka ini
    linkEvent = false,    -- Auto Teleport Event Amethyst ON/OFF mengikuti ambang ini
    interval = 10,        -- detik antar cek
    webhook = ""          -- URL webhook Discord (opsional, untuk notif ke HP)
}

-- Auto Buka Crate Bait
X.crateCfg = {
    maxOpen = 0,   -- 0 = tanpa batas (sampai crate habis)
    keep = 0,      -- berhenti kalau sisa crate <= angka ini
    delay = 0.3,   -- jeda antar buka (detik)
    stopOn = "Storm Bait", -- berhenti kalau dapat bait ini (kosong = tidak berhenti)
    -- Auto Buka Crate OPEN 1x/5x (popup crate dengan tombol OPEN 1x & OPEN 5x)
    b5Btn = "OPEN 5x",    -- tombol yang ditekan: "OPEN 5x" | "OPEN 1x"
    b5Max = 0             -- maks berapa kali tombol ditekan per sesi (0 = sampai habis)
}

-- Mode Ringan / FPS Boost
X.perfCfg = {
    on = false,
    fpsCap = 30    -- 0 = tanpa batas; butuh executor dengan setfpscap
}

-- Mancing Cepat (akselerator siklus mancing; lantai dibaca dari server)
X.ffCfg = {
    profile = "Seimbang",   -- "Seimbang" | "Maksimal" | "Aman" | "Kustom"
    scale = 0.35,           -- pengali jeda client (0 = sependek yang diizinkan klem)
    margin = 0.12,          -- detik tambahan di atas interval pacing server
    autoTune = true,        -- margin naik otomatis tiap kali server menolak
    minInterval = 0,        -- 0 = ikut server; > server = sengaja lebih lambat
    spoof = true,           -- tulis HasFishingSpeed lokal (membalik cabang cepat)
    autoPressAuto = true    -- tombol AUTO game ikut dinyalakan saat fitur ON
}

-- map yang sedang dimainkan (nama diisi async lewat MarketplaceService)
X.mapInfo = {
    placeId = game.PlaceId,
    gameId = game.GameId,
    name = nil,          -- contoh "100 Days at Sea", "Mount Senadi"
    onNameChanged = {}   -- callback saat nama map selesai dibaca
}
function X.mapName()
    return X.mapInfo.name or ("Place " .. tostring(X.mapInfo.placeId))
end
function X.eventAllowedHere()
    return next(X.eventMaps) == nil or X.eventMaps[tostring(X.mapInfo.placeId)] == true
end

-- modul penyimpanan (diisi di bagian PENYIMPANAN)
local Storage = {}

-- forward declaration
local toast, updateAllRows, showTab, refresh, refreshRec, rebuildPinned
local scheduleSave, saveNow, refreshHotkeyRows, stopAuto

---------------------------------------------------------------------
-- HELPER UI
---------------------------------------------------------------------
local function make(class, parent, props)
    local obj = Instance.new(class)
    for k, v in pairs(props) do
        obj[k] = v
    end
    obj.Parent = parent
    return obj
end

local function corner(obj, radius)
    return make("UICorner", obj, {CornerRadius = UDim.new(0, radius)})
end

local function stroke(obj, color, thickness, transparency)
    return make("UIStroke", obj, {
        Color = color,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    })
end

local function tw(obj, props, duration)
    if animEnabled then
        TweenService:Create(
            obj,
            TweenInfo.new(duration or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            props
        ):Play()
    else
        for k, v in pairs(props) do
            obj[k] = v
        end
    end
end

local function sectionTitle(parent, text, order)
    return make("TextLabel", parent, {
        Size = UDim2.new(1, -6, 0, 20),
        LayoutOrder = order or 0,
        BackgroundTransparency = 1,
        Text = "// " .. text,
        TextColor3 = T.accent,
        TextSize = 12,
        Font = Enum.Font.Code,
        TextXAlignment = Enum.TextXAlignment.Left
    })
end

local function noteLabel(parent, text, order, color, height)
    return make("TextLabel", parent, {
        Size = UDim2.new(1, -6, 0, height or 30),
        LayoutOrder = order,
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = color or T.muted,
        TextSize = 11,
        Font = Enum.Font.Code,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top
    })
end

local function styledButton(parent, text, bg, textColor, height, order)
    local b = make("TextButton", parent, {
        Size = UDim2.new(1, 0, 0, height),
        LayoutOrder = order or 0,
        BackgroundColor3 = bg,
        Text = text,
        TextColor3 = textColor or T.text,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        AutoButtonColor = true
    })
    corner(b, 8)
    return b
end

local function clearPage(page)
    for _, c in ipairs(page:GetChildren()) do
        if c:IsA("GuiObject") then
            c:Destroy()
        end
    end
end

local function newScroll(parent)
    local s = make("ScrollingFrame", parent, {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = T.accent,
        CanvasSize = UDim2.new(),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false
    })
    make("UIListLayout", s, {
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder
    })
    return s
end

---------------------------------------------------------------------
-- HELPER WAKTU
---------------------------------------------------------------------
-- 5 -> "5s", 90 -> "1m30s", 120 -> "2m"
local function fmtDuration(sec)
    sec = math.max(0, sec)
    if sec >= 60 then
        local m = math.floor(sec / 60)
        local s = math.floor((sec - m * 60) * 10 + 0.5) / 10
        if s <= 0 then
            return string.format("%gm", m)
        end
        return string.format("%gm%gs", m, s)
    end
    return string.format("%gs", math.floor(sec * 10 + 0.5) / 10)
end

-- terima: "5", "30s", "2m", "1m30s", "0.5"
local function parseDuration(text)
    text = string.lower((tostring(text or ""):gsub("%s+", "")))
    if text == "" then return nil end

    local value = tonumber(text)
    if not value then
        if not string.match(text, "^[%d%.ms]+$") then return nil end
        local mm = string.match(text, "(%d+%.?%d*)m")
        local ss = string.match(text, "(%d+%.?%d*)s")
        if not mm and not ss then return nil end
        value = (tonumber(mm) or 0) * 60 + (tonumber(ss) or 0)
    end

    if value ~= value then return nil end -- NaN
    return math.clamp(value, MIN_DELAY, MAX_DELAY)
end

---------------------------------------------------------------------
-- WINDOW (shell)
---------------------------------------------------------------------
local camera = workspace.CurrentCamera
local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)

local NORMAL_W = math.min(660, viewport.X - 20)
local NORMAL_H = math.min(400, viewport.Y - 20)
local MAX_W = math.min(820, viewport.X - 10)
local MAX_H = math.min(520, viewport.Y - 10)

local NORMAL_SIZE = UDim2.fromOffset(NORMAL_W, NORMAL_H)
local MAX_SIZE = UDim2.fromOffset(MAX_W, MAX_H)

local playerGui = player:WaitForChild("PlayerGui")
local previousGui = playerGui:FindFirstChild("ArchHub")
if previousGui then
    previousGui:Destroy()
end
pcall(function()
    RunService:UnbindFromRenderStep("ArchHubReplay")
end)

local gui = Instance.new("ScreenGui")
gui.Name = "ArchHub"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = playerGui

local main = make("Frame", gui, {
    Size = NORMAL_SIZE,
    Position = UDim2.new(0.5, -NORMAL_W / 2, 0.5, -NORMAL_H / 2),
    BackgroundColor3 = Color3.new(1, 1, 1),
    BorderSizePixel = 0,
    ClipsDescendants = true
})
corner(main, 12)
stroke(main, T.accent, 1.5, 0.45)
make("UIGradient", main, {
    Color = ColorSequence.new(T.bg2, T.bg),
    Rotation = 90
})

-- ArchHub insignia v2: orb gelap, cincin komet, huruf A rute, denyut waypoint.
-- Warna cincin: biru = idle, hijau = route/replay, merah = merekam.
local miniIcon = make("TextButton", gui, {
    Name = "ArchHubMiniIcon",
    Size = UDim2.fromOffset(64, 64),
    Position = UDim2.new(0.5, -32, 0, 0),
    BackgroundColor3 = T.dark,
    BorderSizePixel = 0,
    Text = "",
    AutoButtonColor = false,
    Visible = false,
    ZIndex = 100
})

do
    local white = Color3.new(1, 1, 1)

    local function round(obj)
        make("UICorner", obj, {CornerRadius = UDim.new(1, 0)})
        return obj
    end

    local function circle(x, y, size, color, z, transparency)
        return round(make("Frame", miniIcon, {
            Size = UDim2.fromOffset(size, size),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset(x, y),
            BackgroundColor3 = color,
            BackgroundTransparency = transparency or 0,
            BorderSizePixel = 0,
            ZIndex = z
        }))
    end

    local function line(x1, y1, x2, y2, color)
        local dx, dy = x2 - x1, y2 - y1
        local l = round(make("Frame", miniIcon, {
            Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 6, 6),
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2),
            Rotation = math.deg(math.atan2(dy, dx)),
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            ZIndex = 103
        }))
        return l
    end

    round(miniIcon)

    -- cincin komet
    local ring = stroke(miniIcon, white, 3, 0)
    local comet = make("UIGradient", ring, {
        Color = ColorSequence.new(T.accent),
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(0.45, 0.25),
            NumberSequenceKeypoint.new(1, 0.9)
        })
    })

    -- cincin dalam tipis
    local halo = circle(32, 32, 52, T.panel2, 101)
    local haloStroke = stroke(halo, T.accent, 1, 0.75)

    line(32, 18, 21, 46, white)
    line(32, 18, 43, 46, white)
    local bar = line(25, 37, 39, 37, T.accent)

    -- denyut di puncak A
    local pulse = circle(32, 18, 12, white, 102, 1)
    local pulseStroke = stroke(pulse, T.accent, 1.5, 0)
    circle(32, 18, 12, white, 104)
    local core = circle(32, 18, 6, T.accent, 105)

    table.insert(connections, RunService.RenderStepped:Connect(function()
        if not miniIcon.Visible then return end

        local color = T.accent
        if recording then
            color = T.danger
        elseif routeRunning or playing or autoRunning then
            color = T.ok
        end
        comet.Color = ColorSequence.new(color)
        haloStroke.Color = color
        pulseStroke.Color = color
        bar.BackgroundColor3 = color
        core.BackgroundColor3 = color

        if animEnabled then
            local now = os.clock()
            comet.Rotation = (now * 120) % 360
            local p = (now % 1.6) / 1.6
            pulse.Size = UDim2.fromOffset(12 + p * 14, 12 + p * 14)
            pulseStroke.Transparency = p
        else
            pulseStroke.Transparency = 1
        end
    end))

    local scale = make("UIScale", miniIcon, {Scale = 1})
    miniIcon.MouseEnter:Connect(function() tw(scale, {Scale = 1.08}) end)
    miniIcon.MouseLeave:Connect(function() tw(scale, {Scale = 1}) end)
end

-- HEADER
local header = make("Frame", main, {
    Size = UDim2.new(1, 0, 0, HEADER_H),
    BackgroundTransparency = 1
})

make("TextLabel", header, {
    Size = UDim2.fromOffset(160, 24),
    Position = UDim2.fromOffset(16, 4),
    BackgroundTransparency = 1,
    RichText = true,
    Text = 'Arch<font color="#1FB6FF">Hub</font>',
    TextColor3 = T.text,
    TextSize = 22,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left
})

X.headerMapLbl = make("TextLabel", header, {
    Size = UDim2.fromOffset(260, 12),
    Position = UDim2.fromOffset(17, 28),
    BackgroundTransparency = 1,
    Text = "MAP: mendeteksi...",
    TextColor3 = T.muted,
    TextSize = 9,
    Font = Enum.Font.Code,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd
})

-- DETEKSI MAP: nama place dari MarketplaceService (fallback: game.Name / PlaceId)
function X.setMapName(name)
    if type(name) ~= "string" or name == "" then return end
    X.mapInfo.name = name
    X.headerMapLbl.Text = "MAP: " .. string.upper(name)
    for _, cb in ipairs(X.mapInfo.onNameChanged) do
        pcall(cb, name)
    end
end
X.headerMapLbl.Text = "MAP: " .. X.mapName()
task.spawn(function()
    local MarketplaceService = game:GetService("MarketplaceService")
    for _ = 1, 3 do
        local ok, info = pcall(function()
            return MarketplaceService:GetProductInfo(game.PlaceId)
        end)
        if ok and type(info) == "table" and type(info.Name) == "string" and info.Name ~= "" then
            X.setMapName(info.Name)
            return
        end
        task.wait(3)
    end
    if game.Name ~= "" and game.Name ~= "Game" then
        X.setMapName(game.Name)
    end
end)

local function headerButton(text, offsetFromRight, color)
    local b = make("TextButton", header, {
        Size = UDim2.fromOffset(28, 26),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -offsetFromRight, 0.5, 0),
        BackgroundColor3 = T.panel,
        Text = text,
        TextColor3 = color or T.text,
        Font = Enum.Font.GothamBold,
        TextSize = 13
    })
    corner(b, 7)
    stroke(b, T.line, 1, 0)
    return b
end

local closeBtn = headerButton("✕", 12, T.danger)
local maxBtn = headerButton("□", 46, T.text)
local minBtn = headerButton("–", 80, T.text)

local searchBox = make("TextBox", header, {
    Size = UDim2.fromOffset(180, 28),
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -118, 0.5, 0),
    BackgroundColor3 = T.panel,
    PlaceholderText = "Search features...",
    PlaceholderColor3 = T.muted,
    Text = "",
    TextColor3 = T.text,
    ClearTextOnFocus = false,
    Font = Enum.Font.Code,
    TextSize = 12
})
corner(searchBox, 8)
stroke(searchBox, T.line, 1, 0)

-- garis pemisah header (glow memudar ke kanan)
do
    local headerLine = make("Frame", main, {
        Size = UDim2.new(1, -24, 0, 1),
        Position = UDim2.fromOffset(12, HEADER_H - 1),
        BackgroundColor3 = T.accent,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0
    })
    make("UIGradient", headerLine, {
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0),
            NumberSequenceKeypoint.new(1, 1)
        })
    })
end

-- BODY
local body = make("Frame", main, {
    Size = UDim2.new(1, 0, 1, -HEADER_H),
    Position = UDim2.fromOffset(0, HEADER_H),
    BackgroundTransparency = 1,
    ClipsDescendants = true
})

local sidebar = make("ScrollingFrame", body, {
    Size = UDim2.new(0, 140, 1, -38),
    Position = UDim2.fromOffset(12, 8),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 2,
    ScrollBarImageColor3 = T.accent,
    ScrollingDirection = Enum.ScrollingDirection.Y,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y
})
make("UIListLayout", sidebar, {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder
})

make("Frame", body, {
    Size = UDim2.new(0, 1, 1, -38),
    Position = UDim2.fromOffset(156, 8),
    BackgroundColor3 = T.line,
    BorderSizePixel = 0
})

local pageHost = make("Frame", body, {
    Size = UDim2.new(1, -174, 1, -38),
    Position = UDim2.fromOffset(164, 8),
    BackgroundTransparency = 1
})

-- FOOTER
local footerLabel
do
    local footer = make("Frame", body, {
        Size = UDim2.new(1, 0, 0, 22),
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        BackgroundTransparency = 1
    })

    footerLabel = make("TextLabel", footer, {
        Size = UDim2.new(1, -150, 1, 0),
        Position = UDim2.fromOffset(14, 0),
        BackgroundTransparency = 1,
        Text = "Ready",
        TextColor3 = T.muted,
        TextSize = 10,
        Font = Enum.Font.Code,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd
    })

    make("TextLabel", footer, {
        Size = UDim2.fromOffset(130, 22),
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -14, 0, 0),
        BackgroundTransparency = 1,
        Text = "ARCHHUB · LOCAL",
        TextColor3 = T.muted,
        TextTransparency = 0.4,
        TextSize = 9,
        Font = Enum.Font.Code,
        TextXAlignment = Enum.TextXAlignment.Right
    })
end

local toastToken = 0
toast = function(text, color)
    toastToken += 1
    local token = toastToken
    footerLabel.Text = text
    footerLabel.TextColor3 = color or T.muted
    task.delay(4, function()
        if toastToken == token and footerLabel.Parent then
            footerLabel.Text = "Ready"
            footerLabel.TextColor3 = T.muted
        end
    end)
end

---------------------------------------------------------------------
-- PAGES
---------------------------------------------------------------------
local pages = {}

pages.wp = make("Frame", pageHost, {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    Visible = false
})
pages.route = newScroll(pageHost)
pages.rec = make("Frame", pageHost, {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    Visible = false
})
pages.auto = newScroll(pageHost)
pages.fish = newScroll(pageHost)
pages.amethyst = newScroll(pageHost)
pages.xmas = newScroll(pageHost)
pages.notif = newScroll(pageHost)
pages.pet = newScroll(pageHost)
pages.pinned = newScroll(pageHost)
pages.settings = newScroll(pageHost)
pages.search = newScroll(pageHost)

---------------------------------------------------------------------
-- PAGE WAYPOINT: UI
---------------------------------------------------------------------
local filterBox = make("TextBox", pages.wp, {
    Size = UDim2.new(1, -206, 0, 30),
    BackgroundColor3 = T.panel,
    PlaceholderText = "Filter waypoint...",
    PlaceholderColor3 = T.muted,
    Text = "",
    TextColor3 = T.text,
    ClearTextOnFocus = false,
    Font = Enum.Font.Code,
    TextSize = 12
})
corner(filterBox, 8)
stroke(filterBox, T.line, 1, 0)

local list = make("ScrollingFrame", pages.wp, {
    Size = UDim2.new(1, -206, 1, -36),
    Position = UDim2.fromOffset(0, 36),
    BackgroundColor3 = T.panel,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = T.accent,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y
})
corner(list, 8)
stroke(list, T.line, 1, 0)
make("UIListLayout", list, {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder
})
make("UIPadding", list, {
    PaddingTop = UDim.new(0, 4),
    PaddingLeft = UDim.new(0, 4),
    PaddingRight = UDim.new(0, 4),
    PaddingBottom = UDim.new(0, 4)
})

local wpRight = make("Frame", pages.wp, {
    Size = UDim2.new(0, 196, 1, 0),
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, 0, 0, 0),
    BackgroundTransparency = 1
})
make("UIListLayout", wpRight, {
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder
})

local saveBtn = styledButton(wpRight, "+ SAVE POSITION", T.accent, T.dark, 36, 1)

local tpBtn = styledButton(wpRight, "TELEPORT", T.panel2, T.accent, 36, 2)
stroke(tpBtn, T.accent, 1, 0.3)

local delayRow = make("Frame", wpRight, {
    Size = UDim2.new(1, 0, 0, 30),
    LayoutOrder = 3,
    BackgroundTransparency = 1
})
make("TextLabel", delayRow, {
    Size = UDim2.fromOffset(50, 30),
    BackgroundTransparency = 1,
    Text = "Delay",
    TextColor3 = T.muted,
    TextSize = 11,
    Font = Enum.Font.Code,
    TextXAlignment = Enum.TextXAlignment.Left
})
local delayBox = make("TextBox", delayRow, {
    Size = UDim2.new(1, -54, 1, 0),
    Position = UDim2.fromOffset(54, 0),
    BackgroundColor3 = T.panel,
    PlaceholderText = "5s / 2m / 1m30s",
    PlaceholderColor3 = T.muted,
    Text = "",
    TextColor3 = T.text,
    ClearTextOnFocus = false,
    Font = Enum.Font.Code,
    TextSize = 12
})
corner(delayBox, 8)
stroke(delayBox, T.line, 1, 0)

local wpActionRow = make("Frame", wpRight, {
    Size = UDim2.new(1, 0, 0, 30),
    LayoutOrder = 4,
    BackgroundTransparency = 1
})
make("UIListLayout", wpActionRow, {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder
})

local function halfButton(parent, text, order, color, textColor)
    local b = make("TextButton", parent, {
        Size = UDim2.new(0.5, -3, 1, 0),
        LayoutOrder = order,
        BackgroundColor3 = color,
        Text = text,
        TextColor3 = textColor or T.text,
        Font = Enum.Font.GothamBold,
        TextSize = 11
    })
    corner(b, 8)
    return b
end

local renameBtn = halfButton(wpActionRow, "RENAME", 1, T.panel2)
local favBtn = halfButton(wpActionRow, "FAVORITE", 2, T.panel2)

X.islandBtn = styledButton(wpRight, "+ LOKASI PULAU", T.panel2, T.ok, 30, 5)
stroke(X.islandBtn, T.ok, 1, 0.55)

local deleteBtn = styledButton(wpRight, "DELETE", T.panel, T.danger, 30, 6)
stroke(deleteBtn, T.danger, 1, 0.55)

local wpInfo = make("TextLabel", wpRight, {
    Size = UDim2.new(1, 0, 0, 60),
    LayoutOrder = 7,
    BackgroundTransparency = 1,
    Text = "Selected: none",
    TextColor3 = T.muted,
    TextSize = 11,
    Font = Enum.Font.Code,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top
})

local function setInfo(text)
    wpInfo.Text = text
end

---------------------------------------------------------------------
-- PAGE ROUTE: UI (baris fitur ditambahkan nanti)
---------------------------------------------------------------------
sectionTitle(pages.route, "AUTO ROUTE", 0)
local routeStatus = noteLabel(pages.route, "Rute: idle", 100, T.ok, 20)
noteLabel(pages.route, "Delay tiap waypoint diatur di tab Waypoint (kolom Delay). Rute berjalan sesuai urutan list.", 101, T.muted, 44)

local function setStatus(text)
    routeStatus.Text = text
end

---------------------------------------------------------------------
-- PAGE RECORD: UI
---------------------------------------------------------------------
local recLeft = make("Frame", pages.rec, {
    Size = UDim2.new(0, 210, 1, 0),
    BackgroundTransparency = 1
})

local recList = make("ScrollingFrame", recLeft, {
    Size = UDim2.new(1, 0, 1, -36),
    BackgroundColor3 = T.panel,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = T.accent,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y
})
corner(recList, 8)
stroke(recList, T.line, 1, 0)
make("UIListLayout", recList, {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder
})
make("UIPadding", recList, {
    PaddingTop = UDim.new(0, 4),
    PaddingLeft = UDim.new(0, 4),
    PaddingRight = UDim.new(0, 4),
    PaddingBottom = UDim.new(0, 4)
})

local recActionRow = make("Frame", recLeft, {
    Size = UDim2.new(1, 0, 0, 30),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 0, 1, 0),
    BackgroundTransparency = 1
})
make("UIListLayout", recActionRow, {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder
})
local recRenameBtn = halfButton(recActionRow, "RENAME", 1, T.panel2)
local recDeleteBtn = halfButton(recActionRow, "DELETE", 2, T.panel, T.danger)
stroke(recDeleteBtn, T.danger, 1, 0.55)

local recRight = newScroll(pages.rec)
recRight.Position = UDim2.fromOffset(220, 0)
recRight.Size = UDim2.new(1, -220, 1, 0)
recRight.Visible = true

sectionTitle(recRight, "RECORDER", 0)

-- baris speed
local speedRow = make("Frame", recRight, {
    Size = UDim2.new(1, -6, 0, 40),
    LayoutOrder = 100,
    BackgroundColor3 = T.panel
})
corner(speedRow, 8)
stroke(speedRow, T.line, 1, 0)
make("TextLabel", speedRow, {
    Size = UDim2.new(1, -90, 1, 0),
    Position = UDim2.fromOffset(14, 0),
    BackgroundTransparency = 1,
    Text = "Replay Speed",
    TextColor3 = T.text,
    TextSize = 13,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left
})
local speedBox = make("TextBox", speedRow, {
    Size = UDim2.fromOffset(64, 24),
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -10, 0.5, 0),
    BackgroundColor3 = T.panel2,
    Text = "1x",
    TextColor3 = T.text,
    ClearTextOnFocus = false,
    Font = Enum.Font.Code,
    TextSize = 12
})
corner(speedBox, 6)
stroke(speedBox, T.line, 1, 0)

local recStatusLbl = noteLabel(recRight, "Idle", 101, T.ok, 18)
local recInfoLbl = noteLabel(recRight, "Belum ada rekaman", 102, T.muted, 30)

sectionTitle(recRight, "PERSISTENT STORAGE", 103)
local storageStatus = noteLabel(recRight, "Storage: memeriksa...", 104, T.muted, 44)

-- kolom tempel kode import
local importBox
do
    local importRow = make("Frame", recRight, {
        Size = UDim2.new(1, -6, 0, 34),
        LayoutOrder = 113,
        BackgroundColor3 = T.panel
    })
    corner(importRow, 8)
    stroke(importRow, T.line, 1, 0)
    importBox = make("TextBox", importRow, {
        Size = UDim2.new(1, -16, 1, 0),
        Position = UDim2.fromOffset(8, 0),
        BackgroundTransparency = 1,
        PlaceholderText = "Tempel kode export (kosong = import.txt)",
        PlaceholderColor3 = T.muted,
        Text = "",
        TextColor3 = T.text,
        ClearTextOnFocus = false,
        Font = Enum.Font.Code,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        ClipsDescendants = true
    })
end

local function setRecStatus(text) recStatusLbl.Text = text end
local function setRecInfo(text) recInfoLbl.Text = text end

---------------------------------------------------------------------
-- HELPER KARAKTER
---------------------------------------------------------------------
local function getRoot()
    local char = player.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
    local char = player.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end

-- root hanya valid kalau karakter masih hidup
local function getAliveRoot()
    local char = player.Character
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    if root and hum and hum.Health > 0 then
        return root
    end
    return nil
end

local function promptRename(parent, currentName, onDone)
    local box = make("TextBox", parent, {
        Size = UDim2.fromOffset(240, 38),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.4),
        BackgroundColor3 = T.panel2,
        Text = currentName,
        TextColor3 = T.text,
        ClearTextOnFocus = false,
        Font = Enum.Font.Code,
        TextSize = 13,
        ZIndex = 10
    })
    corner(box, 8)
    stroke(box, T.accent, 1.5, 0)

    box.FocusLost:Connect(function()
        local text = box.Text
        box:Destroy()
        onDone(text)
    end)
    box:CaptureFocus()
end

---------------------------------------------------------------------
-- TELEPORT
---------------------------------------------------------------------
local function teleportTo(wp)
    if not wp then
        setInfo("Pilih waypoint dulu")
        return
    end

    local root = getRoot()
    if not root then
        setInfo("Karakter tidak ditemukan")
        return
    end

    -- reset kecepatan agar tidak terlempar setelah pindah
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero

    -- naik 3 stud supaya tidak menyangkut di lantai
    root.CFrame = wp.cframe + Vector3.new(0, 3, 0)

    setInfo("Teleported: " .. wp.name)
end

---------------------------------------------------------------------
-- LIST WAYPOINT
---------------------------------------------------------------------
local function syncDelayBox()
    if delayBox:IsFocused() then return end
    local wp = selected and waypoints[selected]
    delayBox.Text = wp and fmtDuration(wp.delay) or ""
end

refresh = function()
    for _, child in ipairs(list:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end

    local filtered = {}
    local query = string.lower(filterBox.Text)

    for i, wp in ipairs(waypoints) do
        if string.find(string.lower(wp.name), query, 1, true) then
            table.insert(filtered, {data = wp, index = i})
        end
    end

    table.sort(filtered, function(a, b)
        if a.data.favorite ~= b.data.favorite then
            return a.data.favorite
        end
        return a.index < b.index
    end)

    for order, item in ipairs(filtered) do
        local wp = item.data
        local index = item.index

        local color = T.panel2
        if routeRunning and routeIndex == index then
            color = T.running          -- waypoint yang sedang dijalankan rute
        elseif selected == index then
            color = T.selected
        end

        local btn = make("TextButton", list, {
            Size = UDim2.new(1, -6, 0, 30),
            LayoutOrder = order,
            BackgroundColor3 = color,
            Text = (wp.favorite and "★ " or "   ") .. wp.name .. "  ·  " .. fmtDuration(wp.delay),
            TextColor3 = T.text,
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.Gotham,
            TextSize = 12,
            AutoButtonColor = false
        })
        corner(btn, 6)
        make("UIPadding", btn, {PaddingLeft = UDim.new(0, 8)})
        if selected == index then
            stroke(btn, T.accent, 1, 0.3)
        end

        btn.MouseButton1Click:Connect(function()
            local now = os.clock()

            -- klik dua kali pada item yang sama = teleport
            if lastClickIndex == index and now - lastClickTime < 0.4 then
                lastClickIndex = nil
                selected = index
                teleportTo(wp)
                refresh()
                return
            end

            lastClickIndex = index
            lastClickTime = now
            selected = index
            setInfo("Selected: " .. wp.name .. "\nDelay: " .. fmtDuration(wp.delay))
            refresh()
        end)
    end

    syncDelayBox()
end

saveBtn.MouseButton1Click:Connect(function()
    local root = getRoot()
    if not root then
        toast("Karakter tidak ditemukan", T.warn)
        return
    end

    local number = #waypoints + 1
    table.insert(waypoints, {
        name = "Waypoint " .. number,
        cframe = root.CFrame,
        favorite = false,
        delay = DEFAULT_DELAY
    })

    selected = #waypoints
    setInfo("Saved: " .. waypoints[selected].name)
    toast("Posisi disimpan: " .. waypoints[selected].name, T.ok)
    refresh()
    scheduleSave()
end)

filterBox:GetPropertyChangedSignal("Text"):Connect(function() refresh() end)

tpBtn.MouseButton1Click:Connect(function()
    if not selected or not waypoints[selected] then
        setInfo("Pilih waypoint dulu")
        return
    end
    teleportTo(waypoints[selected])
end)

delayBox.FocusLost:Connect(function()
    local wp = selected and waypoints[selected]
    if not wp then
        setInfo("Pilih waypoint dulu")
        delayBox.Text = ""
        return
    end

    local value = parseDuration(delayBox.Text)
    if value then
        wp.delay = value
        setInfo(wp.name .. "\nDelay: " .. fmtDuration(value))
        scheduleSave()
    else
        setInfo("Delay tidak valid (contoh: 5, 30s, 2m, 1m30s)")
    end
    delayBox.Text = fmtDuration(wp.delay)
    refresh()
end)

renameBtn.MouseButton1Click:Connect(function()
    if not selected or not waypoints[selected] then
        setInfo("Pilih waypoint dulu")
        return
    end
    local wp = waypoints[selected]
    promptRename(pages.wp, wp.name, function(text)
        if text ~= "" then
            wp.name = text
            setInfo("Selected: " .. wp.name .. "\nDelay: " .. fmtDuration(wp.delay))
            scheduleSave()
        end
        refresh()
    end)
end)

favBtn.MouseButton1Click:Connect(function()
    if not selected or not waypoints[selected] then return end
    waypoints[selected].favorite = not waypoints[selected].favorite
    refresh()
    scheduleSave()
end)

deleteBtn.MouseButton1Click:Connect(function()
    if not selected or not waypoints[selected] then return end
    table.remove(waypoints, selected)
    selected = nil
    lastClickIndex = nil
    setInfo("Selected: none")
    refresh()
    scheduleSave()
end)

---------------------------------------------------------------------
-- LOKASI PULAU: tambah waypoint siap pakai per pulau
--   1. titik tetap dari data dump map Gunung Senadi (Summit, Pulau Natal)
--   2. dipindai dari dunia: area memancing ("Area ..."), portal, spot event tersimpan
-- Hanya menambah waypoint lokal; yang namanya sudah ada tidak diduplikat.
---------------------------------------------------------------------
do
    local SENADI_PLACE = 96058414266541
    -- {nama, posisi berdiri, titik yang dihadap}
    local PRESETS = {
        {"[Summit] Area Masak & Toko Bahan", Vector3.new(-6958.0, 2238.1, 22437.0), Vector3.new(-6963.7, 2238.1, 22441.1)},
        {"[Summit] Meja Bungkus Kado", Vector3.new(-6920.5, 2238.2, 22433.2), Vector3.new(-6915.0, 2238.2, 22433.1)},
        {"[Summit] Papan Leaderboard", Vector3.new(-6937.0, 2236.0, 22470.0), Vector3.new(-6937.0, 2236.0, 22483.3)},
        {"[Pulau Natal] Rumah Kado (tengah)", Vector3.new(-8945.0, 2232.0, 23275.0), Vector3.new(-8963.8, 2235.0, 23289.2)},
        {"[Pulau Natal] Toko Santa", Vector3.new(-8680.0, 2230.0, 23178.0), Vector3.new(-8672.2, 2233.3, 23171.0)},
        {"[Pulau Natal] Gua Frostfin", Vector3.new(-8622.0, 2235.5, 23158.0), Vector3.new(-8612.0, 2235.5, 23151.2)},
        {"[Pulau Natal] Portal ke Summit", Vector3.new(-8818.0, 2238.7, 23332.0), Vector3.new(-8810.1, 2238.7, 23342.2)},
    }

    local function hasName(name)
        for _, wp in ipairs(waypoints) do
            if wp.name == name then return true end
        end
        return false
    end

    local function ground(pos)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {player.Character}
        local hit = workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -200, 0), params)
        return hit and hit.Position or pos
    end

    local function add(list, name, pos, look)
        if hasName(name) then return end
        local cf
        if look and (Vector3.new(look.X, 0, look.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude > 0.5 then
            cf = CFrame.lookAt(pos, Vector3.new(look.X, pos.Y, look.Z))
        else
            cf = CFrame.new(pos)
        end
        table.insert(waypoints, {name = name, cframe = cf, favorite = false, delay = DEFAULT_DELAY})
        table.insert(list, name)
    end

    local function scanWorld(list)
        for _, d in ipairs(workspace:GetDescendants()) do
            -- area memancing (mis. "Area Pulau Natal", "Area Amethyst Falls")
            if d:IsA("BasePart") and string.sub(d.Name, 1, 5) == "Area " then
                local zone = string.sub(d.Name, 6)
                local top = d.Position + Vector3.new(0, d.Size.Y / 2, 0)
                add(list, "[" .. zone .. "] Area Memancing", ground(top), nil)
            -- portal antar pulau: berdiri 8 stud di depannya (tidak masuk portal)
            elseif d:IsA("Model") and string.find(string.lower(d.Name), "portal", 1, true) then
                local ok, cf = pcall(function() return d:GetPivot() end)
                if ok then
                    local p = cf.Position
                    local stand = ground(p + cf.LookVector * 8)
                    add(list, "[Portal] " .. d.Name, stand, p)
                end
            end
        end
    end

    X.islandBtn.MouseButton1Click:Connect(function()
        local added = {}
        if game.PlaceId == SENADI_PLACE then
            for _, p in ipairs(PRESETS) do add(added, p[1], p[2], p[3]) end
        end
        pcall(scanWorld, added)
        if autoSpots.event then
            if not hasName("[Gua Event] Spot Event (tersimpan)") then
                table.insert(waypoints, {name = "[Gua Event] Spot Event (tersimpan)", cframe = autoSpots.event,
                    favorite = false, delay = DEFAULT_DELAY})
                table.insert(added, "[Gua Event] Spot Event (tersimpan)")
            end
        end
        if #added == 0 then
            toast("Tidak ada lokasi baru (semua sudah ada di daftar)", T.muted)
            return
        end
        toast("Ditambah " .. #added .. " lokasi pulau", T.ok)
        setInfo("Lokasi baru:\n" .. table.concat(added, "\n"))
        refresh()
        scheduleSave()
    end)
end

---------------------------------------------------------------------
-- AUTO ROUTE (WAYPOINT)
---------------------------------------------------------------------
local function stopRoute(message)
    if not routeRunning then return end
    routeRunning = false
    routeToken += 1          -- membatalkan thread rute yang sedang berjalan
    routeIndex = nil
    setStatus(message or "Rute dihentikan")
    updateAllRows()
    refresh()
end

local function startRoute()
    if routeRunning then return end
    if recording or playing or autoRunning then
        toast("Hentikan rekaman/replay/auto dulu", T.warn)
        return
    end
    if #waypoints == 0 then
        setStatus("Belum ada waypoint untuk dijalankan")
        toast("Belum ada waypoint", T.warn)
        return
    end

    routeRunning = true
    routeToken += 1
    local token = routeToken
    updateAllRows()

    local function alive()
        return routeRunning and routeToken == token
    end

    task.spawn(function()
        local i = 1

        while alive() do
            local wp = waypoints[i]

            if not wp then
                -- waypoint habis (atau terhapus saat rute berjalan)
                if loopEnabled and #waypoints > 0 then
                    i = 1
                else
                    break
                end
            else
                -- tunggu karakter hidup (misal setelah respawn)
                local root = getAliveRoot()
                while not root and alive() do
                    setStatus("Menunggu karakter respawn...")
                    task.wait(0.5)
                    root = getAliveRoot()
                end
                if not alive() then break end

                routeIndex = i
                refresh()
                teleportTo(wp)

                local lastRoot = root
                local elapsed = 0

                -- hitung mundur; delay dibaca ulang tiap langkah supaya perubahan langsung berlaku
                while alive() and elapsed < wp.delay do
                    local r = getAliveRoot()
                    if not r then
                        setStatus("Karakter mati, menunggu respawn...")
                        task.wait(0.5)
                    else
                        if r ~= lastRoot then
                            -- karakter baru muncul: teleport ulang ke waypoint ini
                            lastRoot = r
                            task.wait(0.3)
                            teleportTo(wp)
                        end
                        local remaining = math.max(0, wp.delay - elapsed)
                        setStatus(string.format(
                            "WP %d/%d: %s · lanjut dalam %s",
                            i, #waypoints, wp.name, fmtDuration(math.ceil(remaining))
                        ))
                        local step = math.min(0.25, math.max(0.05, remaining))
                        task.wait(step)
                        elapsed += step
                    end
                end
                if not alive() then break end

                if i >= #waypoints then
                    if loopEnabled then
                        i = 1
                    else
                        break
                    end
                else
                    i += 1
                end
            end
        end

        -- rute selesai sendiri (bukan dihentikan manual)
        if routeToken == token and routeRunning then
            routeRunning = false
            routeIndex = nil
            setStatus("Rute selesai")
            updateAllRows()
            refresh()
        end
    end)
end

local function toggleRoute()
    if routeRunning then
        stopRoute("Rute dihentikan")
    else
        startRoute()
    end
end

---------------------------------------------------------------------
-- RECORDER: LIST
---------------------------------------------------------------------
refreshRec = function()
    for _, child in ipairs(recList:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end

    for i, rec in ipairs(recordings) do
        local btn = make("TextButton", recList, {
            Size = UDim2.new(1, -6, 0, 30),
            LayoutOrder = i,
            BackgroundColor3 = (recSelected == i) and T.selected or T.panel2,
            Text = rec.name .. "  ·  " .. fmtDuration(rec.duration),
            TextColor3 = T.text,
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.Gotham,
            TextSize = 12,
            AutoButtonColor = false
        })
        corner(btn, 6)
        make("UIPadding", btn, {PaddingLeft = UDim.new(0, 8)})
        if recSelected == i then
            stroke(btn, T.accent, 1, 0.3)
        end

        btn.MouseButton1Click:Connect(function()
            recSelected = i
            setRecInfo("Dipilih: " .. rec.name)
            refreshRec()
        end)
    end
end

---------------------------------------------------------------------
-- RECORDER: MEREKAM
---------------------------------------------------------------------
local currentFrames = nil
local recElapsed, recLastSample, recJumpFlag = 0, 0, false
local recConn, recStateConn = nil, nil

local function sampleFrame(t)
    local root, hum = getAliveRoot(), getHumanoid()
    if not root or not hum or not currentFrames then return end

    table.insert(currentFrames, {
        t = t,
        cf = root.CFrame,
        move = hum.MoveDirection,   -- arah jalan (world space)
        jump = recJumpFlag,
        ws = hum.WalkSpeed
    })
    recJumpFlag = false
end

local function stopRecording(message)
    if not recording then return end
    recording = false

    if recConn then recConn:Disconnect() recConn = nil end
    if recStateConn then recStateConn:Disconnect() recStateConn = nil end

    -- sampel terakhir supaya ujung rekaman tepat
    if recElapsed - recLastSample > 0.02 then
        sampleFrame(recElapsed)
    end

    local frames = currentFrames
    currentFrames = nil

    if frames and #frames >= 2 then
        recCounter += 1
        local rec = {
            name = "Rekaman " .. recCounter,
            frames = frames,
            duration = frames[#frames].t
        }
        table.insert(recordings, rec)
        recSelected = #recordings
        setRecInfo((message or "Tersimpan") .. ": " .. rec.name .. " (" .. fmtDuration(rec.duration) .. ")")
        toast("Rekaman tersimpan: " .. rec.name, T.ok)
        scheduleSave()
    else
        setRecInfo("Rekaman terlalu pendek, dibuang")
    end

    setRecStatus("Idle")
    updateAllRows()
    refreshRec()
end

local function startRecording()
    if recording then return end
    if playing then
        toast("Hentikan replay dulu", T.warn)
        return
    end
    if routeRunning then
        toast("Hentikan rute waypoint dulu", T.warn)
        return
    end

    if autoRunning then
        toast("Hentikan Auto Grill/Cook dulu", T.warn)
        return
    end

    local hum = getHumanoid()
    if not getAliveRoot() or not hum then
        toast("Karakter tidak ditemukan", T.warn)
        return
    end

    recording = true
    currentFrames = {}
    recElapsed, recLastSample, recJumpFlag = 0, 0, false

    -- tandai lompatan lewat perubahan state Humanoid
    recStateConn = hum.StateChanged:Connect(function(_, newState)
        if newState == Enum.HumanoidStateType.Jumping then
            recJumpFlag = true
        end
    end)

    sampleFrame(0)
    updateAllRows()
    setRecInfo("Merekam pergerakan...")

    recConn = RunService.Heartbeat:Connect(function(dt)
        if not getAliveRoot() or not getHumanoid() then
            stopRecording("Karakter mati, rekaman disimpan")
            return
        end

        recElapsed += dt
        if recElapsed - recLastSample >= SAMPLE_INTERVAL then
            recLastSample = recElapsed
            sampleFrame(recElapsed)
            setRecStatus(string.format("● Merekam %s · %d titik", fmtDuration(recElapsed), #currentFrames))
        end
    end)
end

local function toggleRecording()
    if recording then
        stopRecording("Tersimpan")
    else
        startRecording()
    end
end

---------------------------------------------------------------------
-- RECORDER: REPLAY HIBRID
-- Humanoid:Move() + lompat mengikuti rekaman, lalu koreksi ke jalur:
--   * selisih kecil          -> Humanoid diarahkan (steer) kembali ke jalur
--   * selisih > CORRECT_DIST -> karakter di-snap ke posisi rekaman
---------------------------------------------------------------------
local PLAY_BIND = "ArchHubReplay"
local playBound = false
local savedHum, savedWS = nil, nil

local function unbindPlay()
    if playBound then
        playBound = false
        RunService:UnbindFromRenderStep(PLAY_BIND)
    end
end

local function stopPlayback(message)
    if not playing then return end
    playing = false
    paused = false
    playToken += 1
    unbindPlay()

    local hum = getHumanoid()
    if hum then
        hum:Move(Vector3.zero, false)
        if savedHum == hum and savedWS then
            hum.WalkSpeed = savedWS
        end
    end
    savedHum, savedWS = nil, nil

    setRecStatus(message or "Replay dihentikan")
    updateAllRows()
end

local function startPlayback()
    if playing then return end
    if recording then
        toast("Hentikan rekaman dulu", T.warn)
        return
    end
    if routeRunning then
        toast("Hentikan rute waypoint dulu", T.warn)
        return
    end

    if autoRunning then
        toast("Hentikan Auto Grill/Cook dulu", T.warn)
        return
    end

    local rec = recSelected and recordings[recSelected]
    if not rec then
        toast("Pilih rekaman dulu (tab Record)", T.warn)
        setRecInfo("Pilih rekaman dulu")
        return
    end

    playing = true
    paused = false
    playToken += 1
    local token = playToken
    updateAllRows()

    local frames = rec.frames
    local total = #frames
    local duration = rec.duration
    local idx, elapsed = 1, 0
    local state = "run"          -- "run" | "wait" | "gap"
    local timer = 0
    local firstRun = true

    -- siapkan awal putaran: teleport ke titik awal, atau mulai dari titik terdekat
    local function beginRun()
        local root = getAliveRoot()
        if not root then return false end

        idx, elapsed = 1, 0

        if startMode == "nearest" and firstRun then
            local best, bestDist = 1, math.huge
            local p = root.Position
            for i, f in ipairs(frames) do
                local d = (f.cf.Position - p).Magnitude
                if d < bestDist then
                    best, bestDist = i, d
                end
            end
            idx, elapsed = best, frames[best].t
        else
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            root.CFrame = frames[1].cf
        end

        firstRun = false
        return true
    end

    if not beginRun() then
        state = "wait"
        timer = 0.5
    end

    setRecInfo("Replay: " .. rec.name)

    local function step(dt)
        if not playing or playToken ~= token then return end

        local root, hum = getAliveRoot(), getHumanoid()

        -- karakter mati
        if not root or not hum then
            if replayLoop then
                state = "wait"
                timer = 0.5
                setRecStatus("Karakter mati, menunggu respawn...")
            else
                stopPlayback("Karakter mati, replay berhenti")
            end
            return
        end

        -- tunggu karakter baru stabil, lalu mulai dari awal
        if state == "wait" then
            timer -= dt
            if timer <= 0 then
                if beginRun() then
                    state = "run"
                else
                    timer = 0.5
                end
            end
            return
        end

        -- jeda antar putaran
        if state == "gap" then
            hum:Move(Vector3.zero, false)
            timer -= dt
            setRecStatus(string.format("Loop: mulai lagi dalam %s", fmtDuration(math.ceil(math.max(timer, 0)))))
            if timer <= 0 then
                if beginRun() then
                    state = "run"
                else
                    state = "wait"
                    timer = 0.5
                end
            end
            return
        end

        -- pause
        if paused then
            hum:Move(Vector3.zero, false)
            setRecStatus(string.format("⏸ Pause %s / %s", fmtDuration(elapsed), fmtDuration(duration)))
            return
        end

        -- simpan WalkSpeed asli supaya bisa dikembalikan
        if savedHum ~= hum then
            savedHum = hum
            savedWS = hum.WalkSpeed
        end

        -- majukan waktu & pointer frame
        elapsed += dt * replaySpeed
        local prev = idx
        while idx < total and frames[idx + 1].t <= elapsed do
            idx += 1
        end

        -- picu lompatan yang terlewati
        for k = prev + 1, idx do
            if frames[k].jump then
                hum.Jump = true
            end
        end

        -- selesai satu putaran
        if idx >= total or elapsed >= duration then
            hum:Move(Vector3.zero, false)
            if replayLoop then
                state = "gap"
                timer = LOOP_GAP
            else
                stopPlayback("Replay selesai")
            end
            return
        end

        local a, b = frames[idx], frames[idx + 1]
        local span = b.t - a.t
        local alpha = (span > 0) and math.clamp((elapsed - a.t) / span, 0, 1) or 0
        local targetCF = a.cf:Lerp(b.cf, alpha)

        -- sesuaikan kecepatan jalan dengan rekaman dan speed replay
        local ws = a.ws * replaySpeed
        if hum.WalkSpeed ~= ws then
            hum.WalkSpeed = ws
        end

        local err = targetCF.Position - root.Position
        if err.Magnitude > CORRECT_DIST then
            -- terlalu jauh melenceng: snap ke jalur rekaman
            root.AssemblyLinearVelocity = Vector3.zero
            root.CFrame = targetCF
        else
            -- gerak lewat Humanoid + sedikit arahan kembali ke jalur
            local dir = a.move
            local flat = Vector3.new(err.X, 0, err.Z)
            if flat.Magnitude > 1 then
                dir = dir + flat * STEER_GAIN
            end
            if dir.Magnitude > 1 then
                dir = dir.Unit
            end
            hum:Move(dir, false)
        end

        setRecStatus(string.format("▶ %s / %s · %gx", fmtDuration(elapsed), fmtDuration(duration), replaySpeed))
    end

    -- prioritas tepat setelah kontrol bawaan Roblox, supaya Move() kita tidak ditimpa
    playBound = true
    RunService:BindToRenderStep(PLAY_BIND, Enum.RenderPriority.Input.Value + 1, step)
end

local function togglePlayback()
    if playing then
        stopPlayback("Replay dihentikan")
    else
        startPlayback()
    end
end

speedBox.FocusLost:Connect(function()
    local text = string.lower((tostring(speedBox.Text):gsub("[%sx]", "")))
    local value = tonumber(text)
    if value and value == value then
        replaySpeed = math.clamp(value, MIN_SPEED, MAX_SPEED)
        setRecInfo(string.format("Speed replay: %gx", replaySpeed))
    else
        setRecInfo(string.format("Speed tidak valid (%g - %g)", MIN_SPEED, MAX_SPEED))
    end
    speedBox.Text = string.format("%gx", replaySpeed)
    scheduleSave()
end)

recRenameBtn.MouseButton1Click:Connect(function()
    if not recSelected or not recordings[recSelected] then
        setRecInfo("Pilih rekaman dulu")
        return
    end
    local rec = recordings[recSelected]
    promptRename(pages.rec, rec.name, function(text)
        if text ~= "" then
            rec.name = text
            setRecInfo("Dipilih: " .. rec.name)
            scheduleSave()
        end
        refreshRec()
    end)
end)

recDeleteBtn.MouseButton1Click:Connect(function()
    if not recSelected or not recordings[recSelected] then
        setRecInfo("Pilih rekaman dulu")
        return
    end
    if playing then
        stopPlayback("Replay dihentikan")
    end
    table.remove(recordings, recSelected)
    recSelected = nil
    setRecInfo("Rekaman dihapus")
    refreshRec()
    scheduleSave()
end)

---------------------------------------------------------------------
-- WINDOW CONTROLS: MINIMIZE / MAXIMIZE / CLOSE
---------------------------------------------------------------------
local function applyMode(newMode)
    mode = newMode

    if mode == "min" then
        -- Ikon memakai posisi floating terakhir; posisi awalnya top-center.
        body.Visible = false
        main.Visible = false
        miniIcon.Visible = true
        minBtn.Text = "▢"
        return
    end

    miniIcon.Visible = false
    main.Visible = true
    body.Visible = true
    minBtn.Text = "–"

    local targetSize = (mode == "max") and MAX_SIZE or NORMAL_SIZE

    local tween = TweenService:Create(
        main,
        TweenInfo.new(animEnabled and 0.2 or 0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        {Size = targetSize}
    )
    tween.Completed:Connect(function()
        if mode ~= "min" then
            refresh()
            refreshRec()
        end
    end)
    tween:Play()
end

-- Minimize mengubah window menjadi satu ikon; klik ikon untuk membuka kembali.
local function toggleMinimize()
    if mode == "min" then
        applyMode("normal")
    else
        applyMode("min")
    end
end

minBtn.MouseButton1Click:Connect(toggleMinimize)

-- Ikon dapat di-drag dengan mouse maupun touch. Batas drag mengikuti tepi fisik layar,
-- bukan area aman ScreenGui, sehingga bagian atas dan bawah tidak menyisakan celah.
;(function()
    local iconDragging = false
    local iconMoved = false
    local iconDragStart
    local iconStartPos
    local iconActiveInput
    local guiService = game:GetService("GuiService")

    local function getIconBounds()
        local cam = workspace.CurrentCamera
        local view = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local topLeftInset = guiService:GetGuiInset()
        local width = miniIcon.AbsoluteSize.X
        local height = miniIcon.AbsoluteSize.Y
        -- ScreenGui memakai inset Roblox; offset negatif mengompensasi inset atas/kiri.
        return -topLeftInset.X,
            -topLeftInset.Y,
            math.max(-topLeftInset.X, view.X - width - topLeftInset.X),
            math.max(-topLeftInset.Y, view.Y - height - topLeftInset.Y)
    end

    -- Default benar-benar menempel pada tepi atas dan tepat di tengah layar.
    do
        local _, minY = getIconBounds()
        local cam = workspace.CurrentCamera
        local view = cam and cam.ViewportSize or Vector2.new(1280, 720)
        local inset = guiService:GetGuiInset()
        miniIcon.Position = UDim2.fromOffset(
            math.floor((view.X - miniIcon.AbsoluteSize.X) / 2 - inset.X),
            minY
        )
    end

    miniIcon.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            iconDragging = true
            iconMoved = false
            iconDragStart = input.Position
            iconStartPos = miniIcon.Position
            iconActiveInput = input
        end
    end)

    table.insert(connections, UIS.InputChanged:Connect(function(input)
        if not iconDragging then return end
        local isMouseMove = input.UserInputType == Enum.UserInputType.MouseMovement
        local isTouchMove = input.UserInputType == Enum.UserInputType.Touch
            and iconActiveInput == input
        if not isMouseMove and not isTouchMove then return end

        local delta = input.Position - iconDragStart
        if math.abs(delta.X) + math.abs(delta.Y) > 6 then
            iconMoved = true
        end
        if iconMoved then
            local minX, minY, maxX, maxY = getIconBounds()
            local x = math.clamp(iconStartPos.X.Offset + delta.X, minX, maxX)
            local y = math.clamp(iconStartPos.Y.Offset + delta.Y, minY, maxY)
            miniIcon.Position = UDim2.fromOffset(x, y)
        end
    end))

    table.insert(connections, UIS.InputEnded:Connect(function(input)
        if iconDragging and (
            input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
        ) then
            iconDragging = false
            iconActiveInput = nil
        end
    end))

    miniIcon.MouseButton1Click:Connect(function()
        if iconMoved then
            iconMoved = false
            return
        end
        if mode == "min" then
            applyMode("normal")
        end
    end)
end)()

-- maximize: toggle antara maximize dan normal (kalau sedang minimize -> normal)
maxBtn.MouseButton1Click:Connect(function()
    if mode == "normal" then
        applyMode("max")
    else
        applyMode("normal")
    end
end)

-- close / re-execute: hentikan semuanya, simpan, putus koneksi, hapus GUI
local function shutdownHub()
    if X.dead then return end

    routeRunning = false
    routeToken += 1
    stopRecording("Tersimpan")
    stopPlayback("")
    if stopAuto then stopAuto("") end
    if saveNow then pcall(saveNow) end
    -- sesudah disimpan terakhir kali, instance ini tidak boleh menulis file lagi
    X.dead = true
    for _, c in ipairs(connections) do
        pcall(function() c:Disconnect() end)
    end
    pcall(function() gui:Destroy() end)
    for _, name in ipairs({"ArchHubFishBar", "ArchHubMiniIcon"}) do
        local o = playerGui:FindFirstChild(name)
        if o then pcall(function() o:Destroy() end) end
    end
end
X.shutdown = shutdownHub
runtimeEnv.__ARCHHUB_SHUTDOWN = shutdownHub
closeBtn.MouseButton1Click:Connect(shutdownHub)

---------------------------------------------------------------------
-- FITUR + HOTKEY KUSTOM
---------------------------------------------------------------------
local features = {}
local featureById = {}
local listening = nil            -- {def = ...} saat menunggu tombol hotkey baru
local rowUpdaters = {}

local function addFeature(def)
    def.order = #features + 1
    def.defaultKey = def.key
    def.pinned = false
    table.insert(features, def)
    featureById[def.id] = def
end

-- Route: fitur Auto Route dihapus dari menu (permintaan user). Fungsi intinya dibiarkan tanpa tombol/hotkey.

-- Record
addFeature({
    id = "record", name = "Record", page = "rec", kind = "toggle",
    key = Enum.KeyCode.R,
    get = function() return recording end,
    run = toggleRecording
})
addFeature({
    id = "replay", name = "Replay", page = "rec", kind = "toggle",
    key = Enum.KeyCode.P,
    get = function() return playing end,
    run = togglePlayback
})
addFeature({
    id = "pause", name = "Pause Replay", page = "rec", kind = "toggle",
    key = nil,
    get = function() return paused end,
    run = function()
        if not playing then
            toast("Replay belum berjalan", T.warn)
            return
        end
        paused = not paused
    end
})
addFeature({
    id = "replayLoop", name = "Loop Replay", page = "rec", kind = "toggle",
    key = nil,
    get = function() return replayLoop end,
    run = function()
        replayLoop = not replayLoop
        scheduleSave()
    end
})
addFeature({
    id = "nearest", name = "Nearest Start", page = "rec", kind = "toggle",
    key = nil,
    get = function() return startMode == "nearest" end,
    run = function()
        startMode = (startMode == "start") and "nearest" or "start"
        scheduleSave()
    end
})

-- Settings
addFeature({
    id = "minimize", name = "Minimize Window", page = "settings", kind = "action",
    key = Enum.KeyCode.B,
    run = toggleMinimize
})
addFeature({
    id = "teleportSel", name = "Teleport to Selected", page = "settings", kind = "action",
    key = nil,
    run = function()
        if not selected or not waypoints[selected] then
            toast("Pilih waypoint dulu", T.warn)
            return
        end
        teleportTo(waypoints[selected])
    end
})
addFeature({
    id = "animations", name = "UI Animations", page = "settings", kind = "toggle",
    key = nil,
    get = function() return animEnabled end,
    run = function()
        animEnabled = not animEnabled
        toast(animEnabled and "Animasi UI: ON" or "Animasi UI: OFF (hemat performa)", T.muted)
        scheduleSave()
    end
})

-- Anti AFK
-- Roblox mengeluarkan player yang idle ~20 menit. player.Idled terpicu sekitar
-- 2 menit idle; kita balas dengan input virtual agar timer idle direset.
;(function()
    local VirtualUser = game:GetService("VirtualUser")
    local ANTI_AFK_INTERVAL = 300 -- detik; pulse cadangan tiap 5 menit

    local function antiAfkPulse()
        local ok = pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        end)
        return ok
    end

    table.insert(connections, player.Idled:Connect(function()
        if not antiAfkEnabled then return end
        if antiAfkPulse() then
            toast("Anti AFK: timer idle direset", T.ok)
        end
    end))

    task.spawn(function()
        while gui.Parent do
            task.wait(ANTI_AFK_INTERVAL)
            if not gui.Parent then break end
            if antiAfkEnabled then
                antiAfkPulse()
            end
        end
    end)

    addFeature({
        id = "antiAfk", name = "Anti AFK", page = "settings", kind = "toggle",
        key = nil,
        get = function() return antiAfkEnabled end,
        run = function()
            antiAfkEnabled = not antiAfkEnabled
            toast(antiAfkEnabled and "Anti AFK: ON" or "Anti AFK: OFF", antiAfkEnabled and T.ok or T.warn)
            scheduleSave()
        end
    })
end)()

addFeature({
    id = "copyMapInfo", name = "Salin Info Map", page = "settings", kind = "action", rowOrder = 92,
    key = nil,
    run = function()
        local text = string.format("%s | PlaceId %d | GameId %d", X.mapName(), X.mapInfo.placeId, X.mapInfo.gameId)
        local clip = (type(setclipboard) == "function" and setclipboard)
            or (type(toclipboard) == "function" and toclipboard) or nil
        if clip and pcall(clip, text) then
            toast("Disalin: " .. text, T.ok)
        else
            toast(text, T.accent)
        end
    end
})

---------------------------------------------------------------------
-- AUTO GRILL & AUTO COOK
-- Membuka menu lewat ProximityPrompt (fireproximityprompt), lalu menekan
-- tombol GUI lewat getconnections (cadangan: klik virtual di tengah tombol).
-- Semua berjalan di sisi client; tidak ada RemoteEvent yang dipanggil langsung.
---------------------------------------------------------------------
;(function()
    local GuiService = game:GetService("GuiService")
    local VirtualInputManager = nil
    pcall(function()
        VirtualInputManager = game:GetService("VirtualInputManager")
    end)

    local function setAutoStatus(text)
        if autoStatusLbl then
            autoStatusLbl.Text = text
        end
    end

    -- terlihat = semua induk Visible dan ScreenGui-nya Enabled
    local function guiVisible(obj)
        local o = obj
        while o do
            if o:IsA("GuiObject") and not o.Visible then return false end
            if o:IsA("ScreenGui") then return o.Enabled end
            o = o.Parent
        end
        return false
    end

    local function getMenu(name)
        local sg = playerGui:FindFirstChild(name)
        local main = sg and sg:FindFirstChild("Main")
        return sg, main
    end

    local function menuOpen(name)
        local _, main = getMenu(name)
        return main ~= nil and guiVisible(main)
    end

    -- token == nil berarti tidak bisa dibatalkan (dipakai saat membersihkan)
    local function autoWait(seconds, token)
        local t = 0
        while t < seconds do
            if token and token ~= autoToken then return false end
            task.wait(0.1)
            t += 0.1
        end
        return (not token) or token == autoToken
    end

    local function waitUntil(cond, timeout, token)
        local t = 0
        while t < timeout do
            if token and token ~= autoToken then return false end
            if cond() then return true end
            task.wait(0.1)
            t += 0.1
        end
        return cond()
    end

    local clickButton, resolveClickMode
    do
    -- cara menekan tombol:
    --   Virtual = klik mouse virtual di tengah tombol (paling mirip input asli)
    --   Koneksi = menjalankan fungsi event tombol lewat getconnections
    --   Auto    = Virtual untuk executor yang getconnections-nya lemah (Xeno), selain itu Koneksi
    resolveClickMode = function()
        local mode = autoCfg.clickMode
        if mode ~= "Auto" then return mode end

        local name = ""
        if type(identifyexecutor) == "function" then
            local ok, n = pcall(identifyexecutor)
            if ok and type(n) == "string" then name = string.lower(n) end
        end
        -- Auto (config lama) = Koneksi: tombol ditekan dengan memanggil fungsinya, tanpa klik
        return "Koneksi"
    end

    -- geser daftar scroll supaya tombol terlihat sebelum diklik virtual
    local function scrollIntoView(btn)
        local o = btn.Parent
        while o do
            if o:IsA("ScrollingFrame") then
                local top = btn.AbsolutePosition.Y - o.AbsolutePosition.Y
                local bottom = top + btn.AbsoluteSize.Y
                if top < 0 or bottom > o.AbsoluteSize.Y then
                    local target = o.CanvasPosition.Y + top - (o.AbsoluteSize.Y - btn.AbsoluteSize.Y) / 2
                    o.CanvasPosition = Vector2.new(o.CanvasPosition.X, math.max(target, 0))
                    task.wait(0.2)
                end
            end
            o = o.Parent
        end
    end

    local function virtualClick(btn)
        if not VirtualInputManager then return false end
        scrollIntoView(btn)

        -- AbsolutePosition selalu dihitung dari bawah top bar (juga untuk ScreenGui
        -- IgnoreGuiInset), sedangkan VirtualInputManager memakai koordinat layar penuh.
        -- Terbukti dari diagnosa: klik BELI hanya masuk kalau ditambah GuiInset.
        local center = btn.AbsolutePosition + btn.AbsoluteSize / 2 + GuiService:GetGuiInset()

        -- panel ArchHub (DisplayOrder lebih tinggi) bisa menutupi tombol game, terutama
        -- di jendela kecil -> klik virtual kena panel. Sembunyikan sebentar saat klik.
        local hidden = false
        if gui and gui.Enabled then
            local raw = btn.AbsolutePosition + btn.AbsoluteSize / 2
            for _, f in ipairs({main, miniIcon}) do
                if f and f.Visible then
                    local p, sz = f.AbsolutePosition, f.AbsoluteSize
                    if raw.X >= p.X - 4 and raw.X <= p.X + sz.X + 4 and raw.Y >= p.Y - 4 and raw.Y <= p.Y + sz.Y + 4 then
                        hidden = true
                    end
                end
            end
            if hidden then
                gui.Enabled = false
                task.wait(0.05)
            end
        end

        local okV = pcall(function()
            VirtualInputManager:SendMouseButtonEvent(center.X, center.Y, 0, true, game, 0)
            task.wait(0.08)
            VirtualInputManager:SendMouseButtonEvent(center.X, center.Y, 0, false, game, 0)
        end)
        if hidden then
            task.wait(0.05)
            gui.Enabled = true
        end
        return okV
    end

    local function connectionClick(btn)
        if type(getconnections) ~= "function" then return false end

        for _, signalName in ipairs({"MouseButton1Click", "Activated"}) do
            local okC, conns = pcall(getconnections, btn[signalName])
            if okC and type(conns) == "table" and #conns > 0 then
                local fired = false
                for _, conn in ipairs(conns) do
                    if conn.Enabled ~= false then
                        local okF = pcall(function() conn:Fire() end)
                        if not okF and type(conn.Function) == "function" then
                            okF = pcall(conn.Function)
                        end
                        fired = fired or okF
                    end
                end
                if fired then return true end
            end
        end
        return false
    end

    clickButton = function(btn, virtualOnly)
        if not btn or not btn.Parent or not btn:IsA("GuiButton") then return false end

        if virtualOnly or resolveClickMode() == "Virtual" then
            if virtualClick(btn) then return true end
            return connectionClick(btn)
        end

        -- mode Koneksi: hanya panggil fungsi tombol, tidak ada klik mouse
        return connectionClick(btn)
    end
    X.uiClick, X.uiConnClick = clickButton, connectionClick
    X.clickMode = resolveClickMode
    -- klik virtual cepat (tanpa scroll/sembunyi panel) untuk tombol yang butuh tepat waktu
    X.fastVirtualClick = function(btn)
        if not (VirtualInputManager and btn and btn.Parent) then return false end
        local c = btn.AbsolutePosition + btn.AbsoluteSize / 2 + GuiService:GetGuiInset()
        local ok = pcall(function()
            VirtualInputManager:SendMouseButtonEvent(c.X, c.Y, 0, true, game, 0)
        end)
        if ok then
            task.delay(0.03, function()
                pcall(function() VirtualInputManager:SendMouseButtonEvent(c.X, c.Y, 0, false, game, 0) end)
            end)
        end
        return ok
    end

    ---------------------------------------------------------------
    -- KLIK TERVERIFIKASI: coba beberapa cara sampai efeknya benar-benar terjadi.
    -- Tombol game kadang punya koneksi MouseButton1Click yang hanya memutar suara,
    -- atau popup masih beranimasi (posisi bergeser) sehingga klik virtual meleset.
    -- Cara yang berhasil diingat per jenis tombol.
    ---------------------------------------------------------------
    local function fireConns(btn, signalName)
        if type(getconnections) ~= "function" then return false end
        local okS, sig = pcall(function() return btn[signalName] end)
        if not okS or not sig then return false end
        local okC, conns = pcall(getconnections, sig)
        if not okC or type(conns) ~= "table" or #conns == 0 then return false end
        local fired = false
        for _, conn in ipairs(conns) do
            if conn.Enabled ~= false then
                local okF = pcall(function() conn:Fire() end)
                if not okF and type(conn.Function) == "function" then okF = pcall(conn.Function) end
                fired = fired or okF
            end
        end
        return fired
    end

    local function waitStable(btn, maxWait)
        local t0 = os.clock()
        local lastP, lastS = btn.AbsolutePosition, btn.AbsoluteSize
        while os.clock() - t0 < (maxWait or 0.8) do
            task.wait(0.08)
            if not btn.Parent then return false end
            local p, sz = btn.AbsolutePosition, btn.AbsoluteSize
            if (p - lastP).Magnitude < 0.5 and (sz - lastS).Magnitude < 0.5 then return true end
            lastP, lastS = p, sz
        end
        return true
    end

    local ROBUST = {
        {name = "virtual", fn = function(b) waitStable(b) return virtualClick(b) end},
        {name = "Activated", fn = function(b) return fireConns(b, "Activated") end},
        {name = "MouseButton1Click", fn = function(b) return fireConns(b, "MouseButton1Click") end},
        {name = "firesignal", fn = function(b)
            if type(firesignal) ~= "function" then return false end
            local ok1 = pcall(firesignal, b.MouseButton1Click)
            local ok2 = pcall(firesignal, b.Activated)
            return ok1 or ok2
        end},
        {name = "Down/Up", fn = function(b)
            local a = fireConns(b, "MouseButton1Down")
            local c = fireConns(b, "MouseButton1Up")
            return a or c
        end},
    }
    local robustPref = {}

    -- getBtn(): tombol terkini · done(): efek sudah terjadi · return ok, namaCara
    X.robustClick = function(kind, getBtn, done, isAlive, timeout)
        local function alive() return not isAlive or isAlive() end
        local okD, d0 = pcall(done)
        if okD and d0 then return true, "sudah" end
        local order = {}
        local virtualMode = resolveClickMode() == "Virtual"
        if robustPref[kind] and (virtualMode or robustPref[kind] ~= 1) then table.insert(order, robustPref[kind]) end
        -- urutan awal mengikuti Metode Klik
        -- mode Virtual (mis. Xeno): getconnections hanya mengembalikan koneksi palsu
        -- (CoreGui Locales) -> klik virtual diulang dulu baru cara lain.
        local first = virtualMode and {1, 1, 2, 3, 4, 5} or {2, 3, 4, 5}
        for _, i in ipairs(first) do
            if i ~= robustPref[kind] or i == 1 then table.insert(order, i) end
        end
        for _, i in ipairs(order) do
            if not alive() then return false, "dihentikan" end
            local btn = getBtn()
            if not (btn and btn.Parent and btn:IsA("GuiButton")) then
                local okD2, d2 = pcall(done)
                return okD2 and d2 or false, "tombol hilang"
            end
            local okF, fired = pcall(ROBUST[i].fn, btn)
            if okF and fired then
                local t0 = os.clock()
                while os.clock() - t0 < (timeout or 1.6) do
                    if not alive() then return false, "dihentikan" end
                    local okC, r = pcall(done)
                    if okC and r then
                        robustPref[kind] = i
                        return true, ROBUST[i].name
                    end
                    task.wait(0.05)
                end
            end
        end
        local okE, e = pcall(done)
        return okE and e or false, "semua cara gagal"
    end

    end -- blok klik

    -- return true kalau menu sudah tertutup
    local function closeMenu(uiName, token)
        local _, main = getMenu(uiName)
        if not main or not guiVisible(main) then return true end
        local header = main:FindFirstChild("Header")
        local closeBtn = header and header:FindFirstChild("CloseBtn")

        for _ = 1, 3 do
            -- hanya klik virtual: memicu koneksi event langsung pernah membuat menu macet
            clickButton(closeBtn, true)
            if waitUntil(function() return not menuOpen(uiName) end, 1.5, token) then
                return true
            end
            if token and token ~= autoToken then return false end
        end
        return not menuOpen(uiName)
    end

    ---------------------------------------------------------------
    -- TAS: refresh ikan + jual makanan ke Token
    -- Alur: buka tas -> tab Makanan -> (Jual -> Token) -> tab Ikan -> tutup tas
    -- Jual: SellFoodTokenButton -> popup FoodSellGui (Diamond). Daging tidak dijual
    -- kecuali Mode Jual = "Semua + Daging".
    ---------------------------------------------------------------
    local bagRoutine, cleanupBag
    do
    local sellFoodPopup
    local INV_UI = "CustomInventoryGui"
    local bagOpenedByUs = false

    local function invParts()
        local sg = playerGui:FindFirstChild(INV_UI)
        local frame = sg and sg:FindFirstChild("MainInventoryFrame")
        return sg, frame
    end

    local function invOpen()
        local _, frame = invParts()
        return frame ~= nil and guiVisible(frame)
    end

    local function findPath(root, ...)
        local o = root
        for _, name in ipairs({...}) do
            o = o and o:FindFirstChild(name)
        end
        return o
    end

    -- tutup tas hanya dengan klik virtual (sama seperti menu lain)
    local function closeInventory(token)
        if not invOpen() then
            bagOpenedByUs = false
            return true
        end
        local _, frame = invParts()
        local btn = findPath(frame, "Header", "CloseButtonHolder", "CloseButton")

        for _ = 1, 3 do
            clickButton(btn, true)
            if waitUntil(function() return not invOpen() end, 1.5, token) then
                bagOpenedByUs = false
                return true
            end
            if token and token ~= autoToken then return false end
        end
        return not invOpen()
    end

    -- dipanggil saat berhenti/selesai: tutup tas kalau script yang membukanya
    cleanupBag = function()
        if bagOpenedByUs then
            closeInventory(nil)
        end
    end

    ---------------------------------------------------------------
    -- POPUP JUAL MAKANAN & DAGING (FoodSellGui, hasil Diamond)
    --  Makanan Saja : tiap baris non-"Daging ..." -> pilih -> MAX -> JUAL Nx
    --                 (daging dibiarkan karena dipakai Auto Cook)
    --  Semua+Daging : JUAL SEMUA -> "YAKIN JUAL SEMUA? KLIK LAGI" -> klik lagi
    ---------------------------------------------------------------
    local function sellGui()
        local sg = playerGui:FindFirstChild("FoodSellGui")
        local panel = sg and sg:FindFirstChild("Panel")
        if panel and guiVisible(panel) then return panel:FindFirstChild("Body") end
        return nil
    end

    local function faceText(btn)
        if not btn then return "" end
        if btn:IsA("TextButton") and btn.Text ~= "" then return btn.Text end
        for _, d in ipairs(btn:GetDescendants()) do
            if d:IsA("TextLabel") and d.Text ~= "" then return d.Text end
        end
        return ""
    end

    local function needsConfirm(btn)
        local t = string.upper(faceText(btn))
        return string.find(t, "YAKIN", 1, true) ~= nil or string.find(t, "KLIK LAGI", 1, true) ~= nil
            or string.find(t, "?", 1, true) ~= nil or string.find(t, "SURE", 1, true) ~= nil
    end

    local function closeSellGui(token)
        local body = sellGui()
        if not body then return true end
        local closeBtn = findPath(body, "CloseHolder", "Face")
        for _ = 1, 3 do
            if closeBtn then clickButton(closeBtn) end
            if waitUntil(function() return sellGui() == nil end, 1.2, token) then return true end
            if token and token ~= autoToken then break end
        end
        pcall(function() playerGui.FoodSellGui.Panel.Visible = false end)
        pcall(function() playerGui.FoodSellGui.Dim.Visible = false end)
        return sellGui() == nil
    end

    -- "Lobster Platter  x3" -> "Lobster Platter"
    local function baseItemName(t)
        t = tostring(t or ""):gsub("%s+x%d+%s*$", "")
        return (t:gsub("^%s+", ""):gsub("%s+$", ""))
    end

    local function sellRows(body)
        local list = findPath(body, "ListBg", "List")
        local rows = {}
        if not list then return rows end
        for _, row in ipairs(list:GetChildren()) do
            if row:IsA("GuiButton") and row.Visible then
                local lbl = row:FindFirstChild("ItemName")
                local name = lbl and lbl:IsA("TextLabel") and baseItemName(lbl.Text) or ""
                if name ~= "" then table.insert(rows, {btn = row, name = name}) end
            end
        end
        return rows
    end

    local function isMeat(name)
        return string.find(string.lower(name), "^daging") ~= nil
    end

    -- tekan tombol jual; kalau berubah jadi konfirmasi, tekan sekali lagi
    -- tombol sedang cooldown server ("Tolong tunggu...")
    local function isWaiting(btn)
        local t = string.upper(faceText(btn))
        return string.find(t, "TUNGGU", 1, true) ~= nil or string.find(t, "WAIT", 1, true) ~= nil
            or string.find(t, "...", 1, true) ~= nil
    end

    local SELL_GAP = 1.5   -- jeda aman antar penjualan (server menolak kalau terlalu cepat)
    local lastSellAt = 0

    -- tekan 1x -> teks berubah jadi konfirmasi ("Apakah anda yakin?") -> tekan lagi
    local function pressSell(btn, token)
        -- tunggu tombol tidak "Tolong tunggu" dan beri jeda dari penjualan sebelumnya
        waitUntil(function() return not isWaiting(btn) end, 6, token)
        local gap = SELL_GAP - (os.clock() - lastSellAt)
        if gap > 0 and not autoWait(gap, token) then return false end
        local before = faceText(btn)
        clickButton(btn)
        local changed = waitUntil(function()
            return needsConfirm(btn) or (faceText(btn) ~= before and faceText(btn) ~= "")
        end, 1.2, token)
        if changed and needsConfirm(btn) then
            if not autoWait(0.6, token) then return false end
            clickButton(btn)
        end
        lastSellAt = os.clock()
        return true
    end

    sellFoodPopup = function(token)
        if not waitUntil(function() return sellGui() ~= nil end, 3, token) then
            return false, "popup Jual Makanan tidak muncul"
        end
        if not autoWait(0.5, token) then closeSellGui(token) return false, "Dihentikan" end

        local body = sellGui()
        if autoCfg.sellMode == "Semua + Daging" then
            local allBtn = findPath(body, "SellAllHolder", "Face")
            if not allBtn then closeSellGui(token) return false, "tombol JUAL SEMUA tidak ada" end
            local before = faceText(allBtn)
            if string.find(before, "%(0 ") then closeSellGui(token) return true, "tidak ada yang bisa dijual" end
            setAutoStatus("Jual: JUAL SEMUA " .. before)
            pressSell(allBtn, token)
            local ok = waitUntil(function()
                local b = sellGui()
                local f = b and findPath(b, "SellAllHolder", "Face")
                return f ~= nil and string.find(faceText(f), "%(0 ") ~= nil
            end, 4, token)
            closeSellGui(token)
            return ok, ok and ("semua terjual " .. before) or "JUAL SEMUA tidak terkonfirmasi"
        end

        -- Makanan Saja
        local soldNames, failed = {}, {}
        local tried, retries = {}, {}
        for _ = 1, 40 do
            if token and token ~= autoToken then break end
            body = sellGui()
            if not body then break end
            local target = nil
            for _, row in ipairs(sellRows(body)) do
                if not isMeat(row.name) and not tried[row.name] then target = row break end
            end
            if not target then break end
            tried[target.name] = true
            setAutoStatus("Jual: " .. target.name)
            clickButton(target.btn)
            local detailOk = waitUntil(function()
                local b = sellGui()
                local lbl = b and findPath(b, "Detail", "ItemName")
                return lbl ~= nil and baseItemName(lbl.Text) == target.name
            end, 1.5, token)
            local maxBtn = findPath(body, "Detail", "QtyRow", "Max", "Face")
            local sellBtn = findPath(body, "Detail", "SellHolder", "Face")
            if detailOk and maxBtn and sellBtn then
                clickButton(maxBtn)
                autoWait(0.3, token)
                pressSell(sellBtn, token)
                -- sukses = baris item hilang dari daftar
                local gone = waitUntil(function()
                    local b = sellGui()
                    if not b then return true end
                    for _, row in ipairs(sellRows(b)) do
                        if row.name == target.name then return false end
                    end
                    return true
                end, 4, token)
                if not gone and isWaiting(sellBtn) then
                    -- ditolak karena terlalu cepat: tunggu cooldown lalu ulangi item ini (maks 3x)
                    waitUntil(function() return not isWaiting(sellBtn) end, 8, token)
                    retries[target.name] = (retries[target.name] or 0) + 1
                    if retries[target.name] <= 3 then tried[target.name] = nil else table.insert(failed, target.name) end
                    setAutoStatus("Jual: " .. target.name .. " · menunggu cooldown, ulangi")
                elseif gone then table.insert(soldNames, target.name)
                else table.insert(failed, target.name) end
            else
                table.insert(failed, target.name)
            end
            if not autoWait(0.8, token) then break end
        end
        closeSellGui(token)
        if #soldNames == 0 and #failed == 0 then return true, "tidak ada makanan (daging dibiarkan)" end
        local info = #soldNames .. " jenis makanan terjual"
        if #failed > 0 then info = info .. ", gagal: " .. table.concat(failed, ", ") end
        return #soldNames > 0, info
    end

    bagRoutine = function(sell, token)
        local sg = playerGui:FindFirstChild(INV_UI)
        if not sg then return false, "Tas tidak ditemukan" end

        if not invOpen() then
            setAutoStatus("Tas: membuka...")
            clickButton(findPath(sg, "HotbarFrame", "BagButton"))
            if not waitUntil(invOpen, 3, token) then
                return false, "Tas tidak terbuka"
            end
            bagOpenedByUs = true
        end
        if not autoWait(0.5, token) then return false, "Dihentikan" end

        local _, frame = invParts()
        local foodTab = findPath(frame, "TabsFrame", "FoodTabButtonHolder", "FoodTabButton")
        local fishTab = findPath(frame, "TabsFrame", "FishTabButtonHolder", "FishTabButton")
        local content = findPath(frame, "ContentFrame")
        local foodContent = content and content:FindFirstChild("FoodContent")
        local fishContent = content and content:FindFirstChild("FishContent")
        if not (foodTab and fishTab) then
            closeInventory(token)
            return false, "Tab tas tidak ditemukan"
        end

        setAutoStatus("Tas: tab Makanan")
        clickButton(foodTab)
        waitUntil(function() return foodContent ~= nil and guiVisible(foodContent) end, 2, token)
        if not autoWait(0.6, token) then return false, "Dihentikan" end

        local sold = false
        local sellInfo = ""
        if sell then
            local sellBtn = findPath(frame, "Footer", "SellFoodTokenButtonHolder", "SellFoodTokenButton")
            -- tunggu tombol jual muncul setelah tab Makanan terbuka
            waitUntil(function() return sellBtn ~= nil and guiVisible(sellBtn) end, 2.5, token)
            local onFood = foodContent ~= nil and guiVisible(foodContent)
            local btnShown = sellBtn ~= nil and guiVisible(sellBtn)
            -- jangan menekan apa pun kalau tidak yakin sedang di tab Makanan
            if onFood and btnShown then
                setAutoStatus("Tas: membuka menu Jual Makanan")
                clickButton(sellBtn)
                local okSell, info = sellFoodPopup(token)
                sold = okSell
                sellInfo = info or ""
                if token and token ~= autoToken then return false, "Dihentikan" end
            else
                sellInfo = string.format(" (tab Makanan=%s, tombol=%s)", tostring(onFood), tostring(btnShown))
            end
        end

        setAutoStatus("Tas: kembali ke tab Ikan")
        clickButton(fishTab)
        waitUntil(function() return fishContent ~= nil and guiVisible(fishContent) end, 2, token)
        if not autoWait(0.5, token) then return false, "Dihentikan" end

        closeInventory(token)

        if sell then
            if sold then return true, "jual makanan: " .. sellInfo end
            return false, "jual makanan gagal" .. (sellInfo ~= "" and (" (" .. sellInfo .. ")") or "")
        end
        return true, "ikan ter-refresh"
    end
    end -- blok tas

    local grillCycle, cookCycle, fillStockCycle
    do
    local GRILL_PROMPT = "GilingPrompt_EDIT"
    local COOK_PROMPT = "KomporPrompt_EDIT"
    local promptCache = {}

    local function findPrompt(key, name)
        local cached = promptCache[key]
        if cached and cached.Parent then return cached end
        promptCache[key] = nil
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d.Name == name then
                promptCache[key] = d
                return d
            end
        end
        return nil
    end

    local function promptPosition(prompt)
        local p = prompt.Parent
        if p and p:IsA("BasePart") then return p.Position end
        if p and p:IsA("Attachment") then return p.WorldPosition end
        local model = prompt:FindFirstAncestorWhichIsA("Model")
        if model then
            local ok, cf = pcall(function() return model:GetPivot() end)
            if ok then return cf.Position end
        end
        return nil
    end

    -- pindah ke spot tersimpan lalu cari prompt-nya; tanpa spot, cukup cek jarak ke prompt.
    -- Teleport DULU baru cari prompt: dengan StreamingEnabled, penggiling/kompor yang jauh
    -- (misalnya saat karakter di spot event dalam gua) belum dimuat sehingga prompt-nya
    -- belum ada di workspace sebelum karakter mendekat.
    local function goToSpot(kind, promptName, notFoundMsg, token)
        local root = getAliveRoot()
        if not root then return false, "Karakter tidak ditemukan" end

        local spot = autoSpots[kind]
        if spot then
            pcall(function()
                player:RequestStreamAroundAsync(spot.Position, 5)
            end)
            root = getAliveRoot()
            if not root then return false, "Karakter tidak ditemukan" end
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            root.CFrame = spot + Vector3.new(0, 3, 0)
            autoMoved = true
            if not autoWait(0.5, token) then return false, "Dihentikan" end

            -- tunggu area di sekitar spot selesai dimuat
            -- (cek tiap 0.5 detik, karena findPrompt menelusuri seluruh workspace)
            local prompt = findPrompt(kind, promptName)
            for _ = 1, 16 do
                if prompt then break end
                if not autoWait(0.5, token) then return false, "Dihentikan" end
                prompt = findPrompt(kind, promptName)
            end
            if not prompt then return false, notFoundMsg .. " di spot" end
            return true, prompt
        end

        local prompt = findPrompt(kind, promptName)
        if not prompt then return false, notFoundMsg .. " (dekati atau atur Spot)" end
        local pos = promptPosition(prompt)
        if pos and (root.Position - pos).Magnitude > prompt.MaxActivationDistance + 4 then
            return false, "Terlalu jauh dari prompt. Dekati dulu atau atur Spot"
        end
        return true, prompt
    end

    local function openMenu(prompt, uiName, token)
        for _ = 1, 3 do
            if token ~= autoToken then return false end
            if menuOpen(uiName) then return true end

            if type(fireproximityprompt) == "function" then
                pcall(fireproximityprompt, prompt)
            end
            if waitUntil(function() return menuOpen(uiName) end, 2.5, token) then
                return true
            end

            -- cadangan: tahan prompt manual selama HoldDuration
            pcall(function()
                prompt:InputHoldBegin()
                task.wait(math.max(prompt.HoldDuration, 0) + 0.15)
                prompt:InputHoldEnd()
            end)
            if waitUntil(function() return menuOpen(uiName) end, 2, token) then
                return true
            end
        end
        return false
    end

    local function countVisible(container, name)
        if not container then return 0 end
        local n = 0
        for _, d in ipairs(container:GetDescendants()) do
            if d.Name == name and d:IsA("GuiObject") and guiVisible(d) then
                n += 1
            end
        end
        return n
    end

    -- judul kartu resep = label teks berukuran terbesar di luar Controls
    local function cardTitle(card)
        local controls = card:FindFirstChild("Controls")
        local best, bestSize = nil, -1
        for _, d in ipairs(card:GetDescendants()) do
            if d:IsA("TextLabel") and d.Text ~= "" and not (controls and d:IsDescendantOf(controls)) then
                if d.TextSize > bestSize then
                    best, bestSize = d.Text, d.TextSize
                end
            end
        end
        return best
    end

    local function findCard(list, query)
        if not list then return nil end

        local cards = {}
        for _, c in ipairs(list:GetChildren()) do
            if c:IsA("GuiObject") and c:FindFirstChild("Controls") and guiVisible(c) then
                table.insert(cards, c)
            end
        end
        table.sort(cards, function(a, b)
            if a.AbsolutePosition.Y ~= b.AbsolutePosition.Y then
                return a.AbsolutePosition.Y < b.AbsolutePosition.Y
            end
            return a.AbsolutePosition.X < b.AbsolutePosition.X
        end)

        if query == "" then
            return cards[1], cards[1] and cardTitle(cards[1])
        end

        local q = string.lower(query)
        for _, c in ipairs(cards) do
            local title = cardTitle(c)
            if title and string.find(string.lower(title), q, 1, true) then
                return c, title
            end
        end
        return nil
    end

    ---------------------------------------------------------------
    -- SATU SIKLUS GRILL
    ---------------------------------------------------------------
    grillCycle = function(token)
        -- tas hanya dibuka kalau "Refresh Tas" ON. Kalau OFF, siklus giling tidak
        -- menyentuh tas sama sekali; penjualan makanan tetap jalan di siklus Cook.
        if autoCfg.bagRefresh then
            local okB, msgB = bagRoutine(autoCfg.bagSell, token)
            if token ~= autoToken then return false, "Dihentikan" end
            if autoCfg.bagSell then
                toast("Tas: " .. tostring(msgB), okB and T.ok or T.warn)
            end
        end

        local okGo, prompt = goToSpot("grill", GRILL_PROMPT, "Prompt penggiling tidak ditemukan", token)
        if not okGo then return false, prompt end

        setAutoStatus("Grill: membuka menu giling...")
        if not openMenu(prompt, "GrinderMenuUI", token) then
            return false, "Menu giling tidak terbuka"
        end
        if not autoWait(0.5, token) then return false, "Dihentikan" end

        local _, main = getMenu("GrinderMenuUI")
        local grid = main and main:FindFirstChild("RarityGrid")
        local footer = main and main:FindFirstChild("Footer")
        local tabBtn = grid and grid:FindFirstChild("Tab_" .. autoCfg.grillTab)
        local selectAll = footer and footer:FindFirstChild("SelectAllBtn")
        local grindBtn = footer and footer:FindFirstChild("GrindBtn")
        if not (tabBtn and selectAll and grindBtn) then
            closeMenu("GrinderMenuUI", token)
            return false, "Tombol menu giling tidak lengkap"
        end

        setAutoStatus("Grill: kategori " .. autoCfg.grillTab)
        clickButton(tabBtn)
        if not autoWait(0.6, token) then return false, "Dihentikan" end

        local body = main:FindFirstChild("Body")
        local count = countVisible(body and body:FindFirstChild("List"), "SelectBtn")
        if count == 0 then
            closeMenu("GrinderMenuUI", token)
            return true, "Tidak ada item " .. autoCfg.grillTab .. " untuk digiling"
        end

        setAutoStatus("Grill: pilih semua (" .. count .. " item)")
        clickButton(selectAll)
        if not autoWait(0.5, token) then return false, "Dihentikan" end

        clickButton(grindBtn)
        waitUntil(function() return not menuOpen("GrinderMenuUI") end, 6, token)
        closeMenu("GrinderMenuUI", token) -- jaga-jaga kalau belum menutup sendiri

        return true, string.format("Giling selesai (%d item %s)", count, autoCfg.grillTab)
    end

    ---------------------------------------------------------------
    -- BAHAN MASAK: baca "Bahan kurang! Butuh: ...", lalu beli di Toko Bahan (NPC)
    -- Alur beli lewat GUI: prompt E "Buka Toko Bahan" -> atur jumlah (< >) -> BELI.
    -- Daging tidak dijual di toko: kalau daging kurang, sesi masak dilewati.
    ---------------------------------------------------------------
    local SHOP_UI = "TokoBahanGui"
    local SHOP_PROMPT = "TokoPrompt"
    local SHOP_STEP, SHOP_MAX = 5, 100   -- tombol < > naik/turun 5, maksimal 100 per beli

    -- hasil masak dari server (hanya didengarkan, tidak dikirim)
    local lastCookResult = nil  -- {ok, msg, at}
    task.spawn(function()
        local rs = game:GetService("ReplicatedStorage")
        local cs = rs:WaitForChild("CookingSystem", 30)
        local ev = cs and cs:WaitForChild("CookingResult", 30)
        if ev and ev:IsA("RemoteEvent") then
            table.insert(connections, ev.OnClientEvent:Connect(function(ok, msg)
                lastCookResult = {ok = ok, msg = tostring(msg or ""), at = os.clock()}
            end))
        end
    end)

    local function cookStatusText()
        local _, main = getMenu("RecipeMenuUI")
        local lbl = main and main:FindFirstChild("StatusLabel")
        return (lbl and lbl:IsA("TextLabel")) and lbl.Text or ""
    end

    -- tunggu hasil setelah klik Masak: {ok, msg} atau nil (tidak ada kabar)
    local function waitCookResult(since, statusBefore, token)
        local t = 0
        while t < 3 do
            if lastCookResult and lastCookResult.at >= since then
                return lastCookResult
            end
            local st = cookStatusText()
            if st ~= statusBefore and string.find(string.lower(st), "kurang", 1, true) then
                return {ok = false, msg = st}
            end
            if not autoWait(0.1, token) then return nil end
            t += 0.1
        end
        return nil
    end

    -- "Bahan kurang! Butuh: 100x Daging Forgotten, Bumbu Dapur x50" -> {{name, qty}, ...}
    local function parseNeeds(msg)
        local list = string.match(msg, "[Bb]utuh%s*:%s*(.+)$") or msg
        local needs = {}
        for part in string.gmatch(list, "[^,+]+") do
            part = string.match(part, "^%s*(.-)%s*$")
            local qty, name = string.match(part, "^(%d+)%s*[xX]%s*(.+)$")
            if not qty then
                name, qty = string.match(part, "^(.-)%s*[xX]%s*(%d+)$")
            end
            if qty and name and name ~= "" then
                table.insert(needs, {name = name, qty = tonumber(qty)})
            end
        end
        return needs
    end

    local function needsText(needs)
        local parts = {}
        for _, n in ipairs(needs) do
            table.insert(parts, n.qty .. "x " .. n.name)
        end
        return table.concat(parts, ", ")
    end

    local function getCoins()
        local v = player:GetAttribute("Coins")
        if type(v) == "number" then return v end
        local ls = player:FindFirstChild("leaderstats")
        local c = ls and ls:FindFirstChild("Coins")
        return c and tonumber(c.Value) or nil
    end

    local function fmtCoins(n)
        local s = tostring(math.floor(n))
        local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
        return (out:gsub("^%.", ""))
    end

    -- tutup Toko Bahan. Selalu jalan sampai selesai (tidak ikut dibatalkan token),
    -- supaya menu tidak tertinggal walau Auto dimatikan di tengah pembelian.
    -- return ok, caraTutup / alasanGagal
    local function closeShop()
        if not menuOpen(SHOP_UI) then return true, "sudah tertutup" end
        local _, main = getMenu(SHOP_UI)
        local bar = main and main:FindFirstChild("TitleBar")
        local closeBtn = (bar and bar:FindFirstChild("CloseBtn")) or (main and main:FindFirstChild("CloseBtn", true))
        if not (closeBtn and closeBtn:IsA("GuiButton")) then
            closeBtn = nil
        end
        local closed = function() return not menuOpen(SHOP_UI) end

        if closeBtn then
            -- 1) klik virtual (mouse) di tombol X
            for _ = 1, 2 do
                X.uiClick(closeBtn, true)
                if waitUntil(closed, 1.2, nil) then return true, "klik virtual" end
            end
            -- 2) klik koneksi: jalankan fungsi tombol X langsung (cara yang sama dengan tombol BELI)
            for _ = 1, 2 do
                X.uiConnClick(closeBtn)
                if waitUntil(closed, 1.2, nil) then return true, "klik koneksi (klik virtual tidak mempan)" end
            end
        end

        -- 3) cadangan terakhir: sembunyikan menu di sisi klien
        pcall(function()
            main.Visible = false
            local dim = main.Parent and main.Parent:FindFirstChild("DimBackground")
            if dim and dim:IsA("GuiObject") then dim.Visible = false end
        end)
        if closed() then
            return true, closeBtn and "disembunyikan paksa (tombol X tidak merespons)"
                or "disembunyikan paksa (tombol X tidak ditemukan)"
        end
        return false, closeBtn and "tombol X tidak merespons" or "tombol X tidak ditemukan"
    end
    X.closeShop = closeShop

    -- pindah ke toko: Spot Toko kalau ada, kalau tidak ke samping NPC (jika prompt-nya termuat)
    local function goToShop(token)
        if autoSpots.toko then
            return goToSpot("toko", SHOP_PROMPT, "Prompt Toko Bahan tidak ditemukan", token)
        end
        local prompt = findPrompt("toko", SHOP_PROMPT)
        if not prompt then
            return false, "Toko Bahan tidak ditemukan (atur Spot Toko)"
        end
        local root = getAliveRoot()
        local pos = promptPosition(prompt)
        if root and pos and (root.Position - pos).Magnitude > prompt.MaxActivationDistance - 2 then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            root.CFrame = CFrame.new(pos + Vector3.new(0, 1, 4), pos)
            autoMoved = true
            if not autoWait(0.6, token) then return false, "Dihentikan" end
        end
        return true, prompt
    end

    -- Tombol BELI tidak memeriksa posisi karakter: selama menu Toko Bahan
    -- terbuka, pembelian tetap masuk. fireproximityprompt juga memicu prompt
    -- tanpa harus berdiri di dekat NPC. Jadi urutannya dibalik: coba di
    -- tempat dulu, pindah hanya kalau itu gagal.
    local function openShopInPlace(token)
        if menuOpen(SHOP_UI) then return true, "menu Toko sudah terbuka" end

        local prompt = findPrompt("toko", SHOP_PROMPT)
        if not prompt then return false end
        if openMenu(prompt, SHOP_UI, token) then
            return true, "menu Toko dibuka dari tempat berdiri"
        end
        return false
    end

    -- set jumlah di toko lewat tombol < > ; return jumlah akhir
    local function setShopQty(frame, target, token)
        local lbl = frame:FindFirstChild("QtyLabel")
        local left = frame:FindFirstChild("QtyLeft")
        local right = frame:FindFirstChild("QtyRight")
        if not (lbl and left and right) then return nil end
        local stuck = 0
        for _ = 1, 50 do
            local cur = tonumber(string.match(lbl.Text, "%d+"))
            if not cur then return nil end
            if cur == target then return cur end
            local before = lbl.Text
            local arrow = cur < target and right or left
            X.robustClick("shopQty", function() return arrow end,
                function() return lbl.Text ~= before end,
                function() return token == autoToken end, 0.6)
            if token ~= autoToken then return nil end
            if lbl.Text == before then
                stuck += 1
                if stuck >= 4 then return cur end   -- sudah di batas min/maks
            else
                stuck = 0
            end
        end
        return tonumber(string.match(lbl.Text, "%d+"))
    end

    -- beli satu bahan sampai stok >= need (stok dibaca dari teks "OK! x734 (100)")
    local function buyOne(main, name, need, token)
        local buyBtn = main:FindFirstChild("Beli_" .. name, true)
        local frame = buyBtn and buyBtn.Parent
        if not (buyBtn and frame) then
            return false, name .. " tidak dijual di Toko Bahan"
        end

        local bought, stock = 0, nil
        local cap = math.max(autoCfg.buyMax, SHOP_STEP)
        while bought < cap do
            local missing = stock and (need - stock) or (need - bought)
            if missing <= 0 then break end
            local chunk = math.clamp(math.ceil(missing / SHOP_STEP) * SHOP_STEP, SHOP_STEP, SHOP_MAX)
            chunk = math.min(chunk, cap - bought)

            local qty = setShopQty(frame, chunk, token)
            if token ~= autoToken then return false, "Dihentikan" end
            if not qty or qty <= 0 then return false, "Jumlah " .. name .. " tidak bisa diatur" end

            local priceLbl = frame:FindFirstChild("PriceLabel")
            local price = priceLbl and tonumber((string.gsub(priceLbl.Text, "%D", ""))) or 0
            local coins = getCoins()
            if coins and coins - price < autoCfg.buyMinCoins then
                return false, string.format("Coins di bawah batas (%s)", fmtCoins(autoCfg.buyMinCoins))
            end

            local coinsBefore = coins
            setAutoStatus(string.format("Beli: %s x%d (%s)", name, qty, fmtCoins(price)))
            local okBuy = X.robustClick("shopBuy", function() return buyBtn end, function()
                if string.find(buyBtn.Text, "OK", 1, true) then return true end
                local c = getCoins()
                return coinsBefore ~= nil and c ~= nil and c < coinsBefore
            end, function() return token == autoToken end, 2.5)
            if token ~= autoToken then return false, "Dihentikan" end
            if not okBuy then
                return false, "Beli " .. name .. " tidak berhasil (" .. buyBtn.Text .. ")"
            end

            bought += qty
            local s = tonumber(string.match(buyBtn.Text, "[xX](%d+)"))
            if s then stock = s end
            toast(string.format("Beli %s x%d (-%s)%s", name, qty, fmtCoins(price),
                stock and (" · stok " .. stock) or ""), T.ok)
            -- tunggu tombol kembali "BELI" sebelum beli lagi
            waitUntil(function() return not string.find(buyBtn.Text, "OK", 1, true) end, 2, token)
            if not autoWait(0.3, token) then return false, "Dihentikan" end
        end
        return true, bought
    end

    -- MODE BORONG: semua bahan di toko diset qty 100 lalu tombol BELI ditekan N kali.
    -- Klik lewat koneksi -> semua bahan diproses bersamaan; klik virtual -> satu per satu
    -- (mouse virtual hanya satu, jadi tidak bisa paralel).
    X.bahanStock = X.bahanStock or {}   -- [nama bahan] = stok terakhir yang terbaca

    local function buyAllBulk(main, token, needs, fillTarget)
        local needed = {}
        for _, n in ipairs(needs or {}) do needed[string.lower(n.name)] = true end
        local cap = fillTarget or autoCfg.buyMaxStock
        local bagStock = {}
        local function full(it)
            if cap <= 0 then return false end
            -- mode isi stok: hanya percaya angka dari tas (cache sesi bisa basi karena dipakai masak)
            local st = it.stock or bagStock[it.name] or (not fillTarget and X.bahanStock[it.name] or nil)
            return st ~= nil and st >= cap
        end
        local items = {}
        for _, d in ipairs(main:GetDescendants()) do
            if d:IsA("GuiButton") and string.sub(d.Name, 1, 5) == "Beli_" and d.Parent then
                table.insert(items, {name = string.sub(d.Name, 6), btn = d, frame = d.Parent, done = 0, fail = nil})
            end
        end
        if #items == 0 then return false, "daftar bahan di toko tidak ditemukan" end
        -- stok dari tas (kalau terbaca) dipakai lebih dulu
        if X.readBahanStock then
            local okS, bag = pcall(X.readBahanStock)
            if okS and type(bag) == "table" then
                for name, n in pairs(bag) do
                    X.bahanStock[name] = n
                    bagStock[name] = n
                end
            end
        end
        local skipped = {}
        local kept = {}
        for _, it in ipairs(items) do
            -- bahan yang sedang kurang selalu dibeli; lainnya dilewati kalau stok sudah penuh
            if not needed[string.lower(it.name)] and full(it) then
                table.insert(skipped, it.name .. " (" .. tostring(X.bahanStock[it.name]) .. ")")
            else
                table.insert(kept, it)
            end
        end
        items = kept
        if #items == 0 then return true, "semua bahan stoknya sudah >= " .. cap .. ", tidak ada yang dibeli" end
        local parallel = resolveClickMode() ~= "Virtual"
        local times = math.max(1, autoCfg.buyTimes)
        if fillTarget then
            -- isi sampai target: berhenti per bahan begitu stok >= target (batas aman jumlah klik)
            times = math.ceil(fillTarget / SHOP_MAX) + 3
        end

        local function runAll(fn)
            if not parallel then
                for _, it in ipairs(items) do
                    if token ~= autoToken then return end
                    fn(it)
                end
                return
            end
            local left = #items
            for _, it in ipairs(items) do
                task.spawn(function()
                    pcall(fn, it)
                    left -= 1
                end)
            end
            waitUntil(function() return left <= 0 end, 120, token)
        end

        -- 1) qty semua bahan -> 100
        setAutoStatus(string.format("Beli: set qty %d bahan ke %d%s...", #items, SHOP_MAX, parallel and " (bersamaan)" or ""))
        runAll(function(it)
            it.qty = setShopQty(it.frame, SHOP_MAX, token)
        end)
        if token ~= autoToken then return false, "Dihentikan" end

        -- 2) tekan BELI tiap bahan N kali. Satu bahan per waktu: server menolak beli yang
        --    datang bersamaan, jadi bagian ini selalu berurutan (qty tetap diatur bersamaan).
        parallel = false
        local stopCoins = false
        setAutoStatus(string.format("Beli: borong %d bahan x%d klik...", #items, times))
        runAll(function(it)
            if not it.qty or it.qty <= 0 then it.fail = "qty tidak bisa diatur" return end
            for _ = 1, times do
                if token ~= autoToken or stopCoins then return end
                if it.stock and cap > 0 and it.stock >= cap then return end
                local priceLbl = it.frame:FindFirstChild("PriceLabel")
                local price = priceLbl and tonumber((string.gsub(priceLbl.Text, "%D", ""))) or 0
                local coins = getCoins()
                if coins and coins - price < autoCfg.buyMinCoins then
                    stopCoins = true
                    return
                end
                -- tunggu tombol siap (bukan sedang "OK!")
                waitUntil(function() return not string.find(it.btn.Text, "OK", 1, true) end, 2.5, token)
                local coinsBefore = getCoins()
                local okBuy = X.robustClick("shopBuy", function() return it.btn end, function()
                    if string.find(it.btn.Text, "OK", 1, true) then return true end
                    local c = getCoins()
                    return coinsBefore ~= nil and c ~= nil and c < coinsBefore
                end, function() return token == autoToken end, 2.5)
                if okBuy then
                    it.done += 1
                    local st = tonumber(string.match(it.btn.Text, "[xX](%d+)"))
                    if st then
                        it.stock = st
                        X.bahanStock[it.name] = st
                    end
                else
                    it.miss = (it.miss or 0) + 1
                    if it.miss >= 3 then it.fail = it.btn.Text return end
                end
                autoWait(0.08, token)
            end
        end)
        if token ~= autoToken then return false, "Dihentikan" end

        local parts, total = {}, 0
        for _, it in ipairs(items) do
            total += it.done
            table.insert(parts, string.format("%s %dx%s", it.name, it.done, it.stock and ("(stok " .. it.stock .. ")") or ""))
        end
        local msg = string.format("%s %d klik: %s", fillTarget and ("isi stok s/d " .. fillTarget) or "borong", total, table.concat(parts, ", "))
        if #skipped > 0 then msg = msg .. " · dilewati (stok penuh): " .. table.concat(skipped, ", ") end
        if stopCoins then msg = msg .. " · berhenti: Coins mencapai batas minimum" end
        return total > 0, msg
    end

    -- beli semua bahan toko yang kurang, lalu kembali ke posisi sebelum ke toko
    local function buyIngredients(needs, token, fillTarget)
        local moved = false
        local backTo = nil

        local opened, howOpen = openShopInPlace(token)
        if opened then
            setAutoStatus("Beli: " .. howOpen)
            if not autoWait(0.2, token) then
                closeShop()
                return false, "Dihentikan"
            end
        else
            local root = getAliveRoot()
            backTo = root and root.CFrame
            moved = true

            local okGo, prompt = goToShop(token)
            if not okGo then return false, prompt end

            setAutoStatus("Beli: membuka Toko Bahan...")
            if not openMenu(prompt, SHOP_UI, token) then
                -- menu bisa saja terbuka terlambat: pastikan tidak tertinggal
                task.wait(0.5)
                closeShop()
                return false, "Toko Bahan tidak terbuka"
            end
            if not autoWait(0.6, token) then
                closeShop()
                return false, "Dihentikan"
            end
        end

        local _, main = getMenu(SHOP_UI)
        local bar = main and main:FindFirstChild("TabBar")
        local tokoTab = bar and bar:FindFirstChild("TabToko")
        if tokoTab then
            clickButton(tokoTab)
            autoWait(0.4, token)
        end

        local ok, msg = true, nil
        local done = {}
        -- dibungkus pcall: kalau ada error di tengah beli, toko tetap ditutup
        local okRun, err = pcall(function()
            if fillTarget or autoCfg.buyMode == "Borong Semua" then
                local okB, res = buyAllBulk(main, token, needs, fillTarget)
                if not okB then ok, msg = false, res else table.insert(done, res) end
                return
            end
            for _, n in ipairs(needs) do
                local okOne, res = buyOne(main, n.name, n.qty, token)
                if not okOne then
                    ok, msg = false, res
                    break
                end
                table.insert(done, n.name .. " +" .. tostring(res))
            end
        end)
        if not okRun then
            ok, msg = false, "Error saat beli: " .. tostring(err)
        end

        setAutoStatus("Beli: menutup Toko Bahan...")
        local okClose, how = closeShop()
        if okClose then
            if how ~= "klik virtual" and how ~= "sudah tertutup" then
                toast("Toko ditutup lewat " .. how, T.warn)
            end
        else
            toast("Toko gagal ditutup: " .. how, T.danger)
        end

        -- hanya pulang kalau memang sempat dipindahkan
        if moved and backTo and token == autoToken then
            local r = getAliveRoot()
            if r then
                r.AssemblyLinearVelocity = Vector3.zero
                r.AssemblyAngularVelocity = Vector3.zero
                r.CFrame = backTo
                autoWait(0.6, token)
            end
        end
        return ok, msg or ("dibeli: " .. table.concat(done, ", "))
    end

    ---------------------------------------------------------------
    -- SATU SIKLUS COOK
    ---------------------------------------------------------------
    local function cookOnce(token, allowBuy)
        if autoCfg.bagSell and allowBuy then
            local okS, msgS = bagRoutine(true, token)
            if token ~= autoToken then return false, "Dihentikan" end
            toast("Tas: " .. tostring(msgS), okS and T.ok or T.warn)
        end

        local okGo, prompt = goToSpot("cook", COOK_PROMPT, "Prompt kompor tidak ditemukan", token)
        if not okGo then return false, prompt end

        setAutoStatus("Cook: membuka menu resep...")
        if not openMenu(prompt, "RecipeMenuUI", token) then
            return false, "Menu resep tidak terbuka"
        end
        if not autoWait(0.5, token) then return false, "Dihentikan" end

        local _, main = getMenu("RecipeMenuUI")
        local tabRow = main and main:FindFirstChild("TabRow")
        local tabBtn = tabRow and tabRow:FindFirstChild("Tab_" .. autoCfg.cookTab)
        if not tabBtn then
            closeMenu("RecipeMenuUI", token)
            return false, "Tombol kategori resep tidak ditemukan"
        end

        clickButton(tabBtn)
        if not autoWait(0.6, token) then return false, "Dihentikan" end

        local body = main:FindFirstChild("Body")
        local card, title = findCard(body and body:FindFirstChild("List"), autoCfg.cookRecipe)
        if not card then
            closeMenu("RecipeMenuUI", token)
            return false, "Resep \"" .. autoCfg.cookRecipe .. "\" tidak ditemukan di " .. autoCfg.cookTab
        end

        local controls = card:FindFirstChild("Controls")
        local plus = controls and controls:FindFirstChild("PlusBtn")
        local masak = controls and controls:FindFirstChild("MasakBtn")
        if not masak then
            closeMenu("RecipeMenuUI", token)
            return false, "Tombol Masak tidak ditemukan"
        end

        for _ = 1, autoCfg.cookPlus do
            clickButton(plus)
            if not autoWait(0.15, token) then return false, "Dihentikan" end
        end

        setAutoStatus("Cook: masak " .. tostring(title or "resep"))
        local statusBefore = cookStatusText()
        local clickedAt = os.clock()
        clickButton(masak)

        -- cek apakah server menolak karena bahan kurang
        local result = waitCookResult(clickedAt, statusBefore, token)
        if token ~= autoToken then return false, "Dihentikan" end
        local shortMsg = result and result.ok == false and string.find(string.lower(result.msg), "kurang", 1, true) and result.msg

        -- tutup menu; sesi masak berjalan di server
        if not autoWait(0.3, token) then return false, "Dihentikan" end
        if not closeMenu("RecipeMenuUI", token) then
            toast("Menu resep tidak bisa ditutup otomatis", T.warn)
        end

        if shortMsg then
            toast(shortMsg, T.warn)
            local needs = parseNeeds(shortMsg)
            local meat, shop = {}, {}
            for _, n in ipairs(needs) do
                if string.find(string.lower(n.name), "daging", 1, true) then
                    table.insert(meat, n)
                else
                    table.insert(shop, n)
                end
            end
            if #meat > 0 then
                return true, "Skip sesi: daging kurang (" .. needsText(meat) .. ")"
            end
            if #shop == 0 then
                return true, "Skip sesi: " .. shortMsg
            end
            if not autoCfg.autoBuy then
                return true, "Skip sesi: bahan kurang (" .. needsText(shop) .. ") · Auto Beli OFF"
            end
            if not allowBuy then
                return true, "Skip sesi: bahan masih kurang setelah beli (" .. needsText(shop) .. ")"
            end

            local okBuy, buyMsg = buyIngredients(shop, token)
            if token ~= autoToken then return false, "Dihentikan" end
            if not okBuy then
                toast("Auto Beli gagal: " .. tostring(buyMsg), T.danger)
                return true, "Skip sesi: " .. tostring(buyMsg)
            end
            toast("Bahan " .. tostring(buyMsg) .. " · masak ulang", T.ok)
            return cookOnce(token, false)
        end

        if result and result.ok == false then
            return true, "Masak ditolak: " .. result.msg
        end
        return true, string.format("Masak dimulai: %s (sesi %s)", tostring(title or "resep"), fmtDuration(autoCfg.cookWait))
    end

    cookCycle = function(token)
        return cookOnce(token, true)
    end

    fillStockCycle = function(token)
        local target = autoCfg.buyMaxStock > 0 and autoCfg.buyMaxStock or 5000
        return buyIngredients({}, token, target)
    end

    end -- blok siklus

    ---------------------------------------------------------------
    -- RUNNER: penjadwal Grill + Cook (bisa menyala bersamaan)
    -- Tiap siklus: pindah ke spot -> kerjakan -> kembali ke posisi awal
    -- (Spot Mancing, atau posisi karakter saat siklus dimulai).
    ---------------------------------------------------------------
    local autoNext = {grill = 0, cook = 0}   -- os.clock() jadwal siklus berikutnya
    local KIND_LABEL = {grill = "Grill", cook = "Cook", bag = "Tas", bagSell = "Jual", fillStock = "Isi Stok"}

    local function fmtClock(sec)
        return fmtDuration(math.ceil(math.max(sec, 0)))
    end

    local function returnToOrigin(origin)
        if not autoMoved then return end
        autoMoved = false
        local root = getAliveRoot()
        if root and origin then
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            root.CFrame = origin + Vector3.new(0, 3, 0)
        end
    end

    -- rod dipegang lagi sesudah siklus, lalu tombol Auto game dinyalakan kalau tadinya ON.
    -- Selama grill/cook game melepas alat yang dipegang, jadi tanpa ini mancing berhenti.
    local function restoreRod(tool, wantAuto, token)
        if not tool or not tool.Parent then return nil end
        local ch = player.Character
        local hum = getHumanoid()
        if not ch or not hum then return nil end
        if tool.Parent ~= ch then
            pcall(function() hum:UnequipTools() end)
            if not autoWait(0.25, token) then return nil end
            pcall(function() hum:EquipTool(tool) end)
            waitUntil(function() return tool.Parent == ch end, 2.5, token)
        end
        if tool.Parent ~= ch then return "rod gagal dipegang lagi" end
        if not wantAuto then return "rod dipegang lagi" end
        if X.ensureAutoRod then
            local okR, msg = pcall(X.ensureAutoRod)
            if okR then return "rod dipegang lagi · " .. tostring(msg) end
        end
        return "rod dipegang lagi"
    end

    -- satu siklus + kembali ke tempat mancing
    local function runCycle(kind, token)
        local root = getAliveRoot()
        -- saat event aktif dan karakter sedang di spot event, kembali ke sana
        local origin = X.eventHoldSpot or autoSpots.fish or (root and root.CFrame)
        autoMoved = false
        -- tunggu langkah Auto Antar Kado selesai supaya tidak rebutan teleport
        local giftWait = 0
        while X.giftBusy and giftWait < 60 do
            task.wait(0.2)
            giftWait += 0.2
        end
        X.autoCycleBusy = true

        -- alat yang dipegang sebelum siklus (rod) + status tombol Auto game
        local heldRod = player.Character and player.Character:FindFirstChildOfClass("Tool")
        if heldRod and heldRod:GetAttribute("IsPet") == true then heldRod = nil end
        local rodAutoBefore = X.autoRodState ~= nil and X.autoRodState() == true
        -- selama grill/cook karakter tidak memegang apa-apa: Auto rod game dimatikan
        -- dulu, lalu rod dilepas. Keduanya dikembalikan sesudah balik ke spot.
        if autoCfg.rodBack and heldRod then
            if rodAutoBefore and X.setAutoRodOff then pcall(X.setAutoRodOff) end
            local humStart = getHumanoid()
            if humStart then pcall(function() humStart:UnequipTools() end) end
            autoWait(0.25, token)
        end

        local cycle = ({
            grill = grillCycle,
            cook = cookCycle,
            bag = function(t) return bagRoutine(false, t) end,
            bagSell = function(t) return bagRoutine(true, t) end,
            fillStock = fillStockCycle
        })[kind]
        local okRun, ok, msg = pcall(cycle, token)
        if not okRun then
            ok, msg = false, tostring(ok)
        end

        -- tutup menu yang mungkin tertinggal, lalu kembali
        closeMenu("GrinderMenuUI", nil)
        closeMenu("RecipeMenuUI", nil)
        if X.closeShop then X.closeShop() end
        cleanupBag()
        returnToOrigin(origin)
        if autoCfg.rodBack then
            local okR, rodMsg = pcall(restoreRod, heldRod, rodAutoBefore, token)
            if okR and rodMsg then msg = tostring(msg) .. " · " .. rodMsg end
        end
        X.autoCycleBusy = false

        return ok, msg
    end

    stopAuto = function(message)
        if not autoRunning then return end
        autoRunning = false
        autoGrillOn, autoCookOn = false, false
        autoToken += 1
        setAutoStatus(message or "Auto dihentikan")
        task.spawn(function()
            closeMenu("GrinderMenuUI", nil)
            closeMenu("RecipeMenuUI", nil)
            if X.closeShop then X.closeShop() end
            cleanupBag()
        end)
        updateAllRows()
    end

    local function canStartAuto()
        if routeRunning or recording or playing then
            toast("Hentikan rute/rekaman/replay lebih dulu", T.warn)
            return false
        end
        if type(fireproximityprompt) ~= "function" then
            toast("Executor tidak mendukung fireproximityprompt", T.danger)
            return false
        end
        return true
    end

    local function startScheduler()
        if autoRunning then return end
        autoRunning = true
        autoToken += 1
        local token = autoToken
        updateAllRows()

        task.spawn(function()
            local fails = {grill = 0, cook = 0}

            while token == autoToken and (autoGrillOn or autoCookOn) and gui.Parent do
                local now = os.clock()

                -- pilih siklus yang paling dulu jatuh tempo
                local due, dueAt = nil, math.huge
                for _, kind in ipairs({"grill", "cook"}) do
                    -- catatan: jangan pakai "(kind == 'grill') and autoGrillOn or autoCookOn";
                    -- kalau autoGrillOn = false, ekspresi itu jatuh ke autoCookOn sehingga
                    -- Grill tetap jalan walau sudah OFF selama Cook masih ON.
                    local on
                    if kind == "grill" then on = autoGrillOn else on = autoCookOn end
                    if on and autoNext[kind] <= now and autoNext[kind] < dueAt then
                        due, dueAt = kind, autoNext[kind]
                    end
                end

                if not due then
                    local parts = {}
                    if autoGrillOn then table.insert(parts, "Grill " .. fmtClock(autoNext.grill - now)) end
                    if autoCookOn then table.insert(parts, "Cook " .. fmtClock(autoNext.cook - now)) end
                    setAutoStatus("Menunggu · " .. table.concat(parts, " · "))
                    autoWait(0.5, token)
                else
                    local label = KIND_LABEL[due]
                    setAutoStatus(label .. ": menunggu karakter...")
                    waitUntil(function() return getAliveRoot() ~= nil end, 20, token)
                    if token ~= autoToken then break end

                    local ok, msg = runCycle(due, token)
                    if token ~= autoToken then break end

                    if ok then
                        fails[due] = 0
                        setAutoStatus(label .. ": " .. tostring(msg))
                        autoNext[due] = os.clock() + ((due == "grill") and autoCfg.grillInterval or autoCfg.cookWait)
                    else
                        fails[due] += 1
                        setAutoStatus(string.format("%s: gagal (%d/3) %s", label, fails[due], tostring(msg)))
                        if fails[due] >= 3 then
                            toast(label .. " dimatikan: " .. tostring(msg), T.warn)
                            if due == "grill" then autoGrillOn = false else autoCookOn = false end
                            fails[due] = 0
                            updateAllRows()
                        else
                            autoNext[due] = os.clock() + 5
                        end
                    end
                    autoWait(1, token)
                end
            end

            -- semua auto mati (manual atau karena gagal beruntun)
            if token == autoToken then
                autoRunning = false
                autoToken += 1
                updateAllRows()
            end
        end)
    end

    local function setKindEnabled(kind, on)
        if on then
            if autoRunning and not autoGrillOn and not autoCookOn then
                toast("Tunggu uji coba 1x selesai dulu", T.warn)
                return
            end
            if not canStartAuto() then return end
            if kind == "grill" then autoGrillOn = true else autoCookOn = true end
            autoNext[kind] = 0   -- jalankan segera
            startScheduler()
            toast("Metode klik: " .. resolveClickMode(), T.muted)
        else
            if kind == "grill" then autoGrillOn = false else autoCookOn = false end
            if not autoGrillOn and not autoCookOn then
                stopAuto(KIND_LABEL[kind] .. " dihentikan")
            end
        end
        updateAllRows()
    end

    -- satu siklus saja (untuk uji coba)
    local function runOnce(kind)
        if autoRunning then
            toast("Matikan Auto Grill/Cook dulu", T.warn)
            return
        end
        if not canStartAuto() then return end

        autoRunning = true
        autoToken += 1
        local token = autoToken
        updateAllRows()

        task.spawn(function()
            local label = KIND_LABEL[kind]
            setAutoStatus(label .. ": menunggu karakter...")
            waitUntil(function() return getAliveRoot() ~= nil end, 20, token)

            if token == autoToken then
                local ok, msg = runCycle(kind, token)
                if token == autoToken then
                    setAutoStatus(label .. (ok and ": " or ": gagal · ") .. tostring(msg))
                end
            end

            if token == autoToken then
                autoRunning = false
                autoToken += 1
                updateAllRows()
            end
        end)
    end

    ---------------------------------------------------------------
    -- ALAT BANTU: SCAN MENU AKTIF (untuk laporan nama tombol)
    ---------------------------------------------------------------
    local function scanMenus()
        local lines = {}
        local found = false

        for _, name in ipairs({"GrinderMenuUI", "RecipeMenuUI", "CustomInventoryGui"}) do
            local sg, main = getMenu(name)
            local isInv = (name == "CustomInventoryGui")
            local open = sg and ((isInv and sg.Enabled) or (main and guiVisible(main)))
            if open then
                found = true
                table.insert(lines, "== " .. name .. " ==")
                local seen = {}
                for _, d in ipairs(sg:GetDescendants()) do
                    -- tas: hanya elemen yang sedang terlihat (hindari template tersembunyi)
                    if d:IsA("GuiObject") and (not isInv or guiVisible(d)) then
                        local path = d:GetFullName()
                        seen[path] = (seen[path] or 0) + 1
                        if seen[path] <= 2 then
                            local text = ""
                            if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
                                text = string.sub(d.Text, 1, 60)
                            end
                            table.insert(lines, string.format("%s [%s] size=%d text=%s",
                                path, d.ClassName, d:IsA("TextLabel") and d.TextSize or d:IsA("TextButton") and d.TextSize or 0, text))
                        end
                    end
                end
            end
        end

        if not found then
            toast("Buka menu giling/resep/tas dulu, lalu jalankan Scan", T.warn)
            return
        end

        local text = table.concat(lines, "\n")
        local clip = (type(setclipboard) == "function" and setclipboard)
            or (type(toclipboard) == "function" and toclipboard) or nil
        local copied = clip and pcall(clip, text)
        local saved = type(writefile) == "function" and pcall(writefile, "ArchHub_menu_dump.txt", text)

        if copied then
            toast("Scan: disalin ke clipboard" .. (saved and " + ArchHub_menu_dump.txt" or ""), T.ok)
        elseif saved then
            toast("Scan: disimpan di ArchHub_menu_dump.txt", T.ok)
        else
            toast("Scan gagal: clipboard dan writefile tidak tersedia", T.danger)
        end
    end

    ---------------------------------------------------------------
    -- FITUR (muncul di tab Auto, Pinned, Search, dan hotkey Settings)
    ---------------------------------------------------------------
    addFeature({
        id = "autoGrill", name = "Auto Grill", page = "auto", kind = "toggle", rowOrder = 1,
        key = nil,
        get = function() return autoGrillOn end,
        run = function() setKindEnabled("grill", not autoGrillOn) end
    })

    addFeature({
        id = "autoCook", name = "Auto Cook", page = "auto", kind = "toggle", rowOrder = 2,
        key = nil,
        get = function() return autoCookOn end,
        run = function() setKindEnabled("cook", not autoCookOn) end
    })

    addFeature({
        id = "autoRodBack", name = "Lepas Rod saat Grill/Cook, Pegang Lagi Sesudahnya", page = "auto", kind = "toggle", rowOrder = 4,
        key = nil,
        get = function() return autoCfg.rodBack end,
        run = function()
            autoCfg.rodBack = not autoCfg.rodBack
            scheduleSave()
        end
    })

    addFeature({
        id = "setFishSpot", name = "Set Spot Mancing (posisi sekarang)", page = "auto", kind = "action", rowOrder = 5,
        key = nil,
        run = function()
            local root = getAliveRoot()
            if not root then
                toast("Karakter tidak ditemukan", T.warn)
                return
            end
            autoSpots.fish = root.CFrame
            toast("Spot mancing disimpan", T.ok)
            scheduleSave()
        end
    })

    addFeature({
        id = "setGrillSpot", name = "Set Grill Spot (posisi sekarang)", page = "auto", kind = "action", rowOrder = 14,
        key = nil,
        run = function()
            local root = getAliveRoot()
            if not root then
                toast("Karakter tidak ditemukan", T.warn)
                return
            end
            autoSpots.grill = root.CFrame
            toast("Grill spot disimpan", T.ok)
            scheduleSave()
        end
    })

    addFeature({
        id = "grillOnce", name = "Test Grill (1x)", page = "auto", kind = "action", rowOrder = 15,
        key = nil,
        run = function() runOnce("grill") end
    })

    addFeature({
        id = "setCookSpot", name = "Set Cook Spot (posisi sekarang)", page = "auto", kind = "action", rowOrder = 25,
        key = nil,
        run = function()
            local root = getAliveRoot()
            if not root then
                toast("Karakter tidak ditemukan", T.warn)
                return
            end
            autoSpots.cook = root.CFrame
            toast("Cook spot disimpan", T.ok)
            scheduleSave()
        end
    })

    addFeature({
        id = "cookOnce", name = "Test Cook (1x)", page = "auto", kind = "action", rowOrder = 26,
        key = nil,
        run = function() runOnce("cook") end
    })

    addFeature({
        id = "bagRefresh", name = "Buka Tas Sebelum Grill (refresh ikan)", page = "auto", kind = "toggle", rowOrder = 16,
        key = nil,
        get = function() return autoCfg.bagRefresh end,
        run = function()
            autoCfg.bagRefresh = not autoCfg.bagRefresh
            scheduleSave()
        end
    })

    addFeature({
        id = "bagTest", name = "Test Refresh Tas (tanpa jual)", page = "auto", kind = "action", rowOrder = 17,
        key = nil,
        run = function() runOnce("bag") end
    })

    addFeature({
        id = "bagSell", name = "Auto Jual Makanan -> Diamond", page = "auto", kind = "toggle", rowOrder = 27,
        key = nil,
        get = function() return autoCfg.bagSell end,
        run = function()
            autoCfg.bagSell = not autoCfg.bagSell
            toast(autoCfg.bagSell and "Auto jual makanan: ON (tidak bisa dibatalkan)" or "Auto jual makanan: OFF", autoCfg.bagSell and T.warn or T.muted)
            scheduleSave()
        end
    })

    addFeature({
        id = "bagSellNow", name = "Jual Makanan Sekarang (1x)", page = "auto", kind = "action", rowOrder = 28,
        key = nil,
        run = function() runOnce("bagSell") end
    })

    addFeature({
        id = "autoBuy", name = "Auto Beli Bahan (Toko NPC)", page = "auto", kind = "toggle", rowOrder = 32,
        key = nil,
        get = function() return autoCfg.autoBuy end,
        run = function()
            autoCfg.autoBuy = not autoCfg.autoBuy
            toast(autoCfg.autoBuy and "Auto Beli Bahan: ON (memakai Coins)" or "Auto Beli Bahan: OFF",
                autoCfg.autoBuy and T.warn or T.muted)
            scheduleSave()
        end
    })

    addFeature({
        id = "fillStockNow", name = "Isi Stok Semua Bahan s/d Stok Maks (1x)", page = "auto", kind = "action", rowOrder = 39,
        key = nil,
        run = function() runOnce("fillStock") end
    })

    addFeature({
        id = "setTokoSpot", name = "Set Spot Toko (posisi sekarang)", page = "auto", kind = "action", rowOrder = 33,
        key = nil,
        run = function()
            local root = getAliveRoot()
            if not root then
                toast("Karakter tidak ditemukan", T.warn)
                return
            end
            autoSpots.toko = root.CFrame
            toast("Spot toko disimpan", T.ok)
            scheduleSave()
        end
    })

    addFeature({
        id = "scanMenus", name = "Scan Menu Aktif", page = "auto", kind = "action", rowOrder = 46,
        key = nil,
        run = scanMenus
    })

    addFeature({
        id = "clearSpots", name = "Hapus Semua Spot", page = "auto", kind = "action", rowOrder = 47,
        key = nil,
        run = function()
            autoSpots.grill, autoSpots.cook, autoSpots.fish, autoSpots.toko = nil, nil, nil, nil
            toast("Spot dihapus (tidak teleport lagi)", T.muted)
            scheduleSave()
        end
    })
end)()

---------------------------------------------------------------------
-- AUTO TELEPORT EVENT AMETHYST FALLS (Event Azure Serpent)
-- Event berjalan 30 menit AKTIF lalu 30 menit istirahat, berulang.
-- Status dibaca dari teks timer milik game (panel event / papan timer di gua),
-- contoh "EVENT AKTIF · sisa 3M 32S". Timer yang sedang berdetak dipakai untuk
-- menyinkronkan jadwal, jadi status tetap diketahui walau panel ditutup.
-- Event mulai  -> teleport ke Spot Event.
-- Event selesai -> teleport ke Spot Kembali (tanpa itu: posisi sebelum teleport).
-- Hanya membaca GUI + memindahkan karakter sendiri; tidak memanggil RemoteEvent.
---------------------------------------------------------------------
;(function()
    local ReplicatedStorage = game:GetService("ReplicatedStorage")

    local SCAN_INTERVAL = 30     -- detik; cari ulang label timer kalau belum ada
    local SCAN_WORDS = {"event", "azure", "serpent", "amethyst"}
    local INACTIVE_WORDS = {"istirahat", "tidak aktif", "nonaktif", "non-aktif", "mulai dalam",
        "dimulai dalam", "berikutnya", "next", "break", "cooldown", "starts in", "inactive"}
    local ACTIVE_WORDS = {"aktif", "active", "berlangsung", "sedang", "live", "ends in"}

    local labels = {}            -- {obj, last} label timer yang dipantau
    local boolSources = {}       -- {obj, attr} BoolValue / atribut status event
    local lastScan = -math.huge
    local syncedBy = nil         -- "timer" | "manual" | "file"
    local atSpot = false         -- karakter sudah dipindah ke spot event
    local backFallback = nil     -- posisi sebelum teleport (kalau Spot Kembali kosong)

    if X.eventCfg.anchor then syncedBy = "file" end

    local function setEventStatus(text)
        if X.eventStatusLbl then
            X.eventStatusLbl.Text = text
        end
    end

    local function plainText(s)
        return string.lower((tostring(s or ""):gsub("<[^>]->", "")))
    end

    local function hasAny(text, words)
        for _, w in ipairs(words) do
            if string.find(text, w, 1, true) then return true end
        end
        return false
    end

    -- "3m 32s", "1j 2m", "03:32", "1:02:03" -> detik; nil kalau tidak ada timer
    local function parseTimer(text)
        local h, m, s = string.match(text, "(%d+):(%d%d):(%d%d)")
        if h then return tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(s) end
        m, s = string.match(text, "(%d+):(%d%d)")
        if m then return tonumber(m) * 60 + tonumber(s) end

        local hh = string.match(text, "(%d+)%s*[hj]%f[%A]")
        local mm = string.match(text, "(%d+)%s*m%f[%A]")
        local ss = string.match(text, "(%d+)%s*s%f[%A]")
        if not hh and not mm and not ss then return nil end
        return (tonumber(hh) or 0) * 3600 + (tonumber(mm) or 0) * 60 + (tonumber(ss) or 0)
    end

    -- true = aktif, false = istirahat, nil = tidak jelas
    local function classify(text)
        if hasAny(text, INACTIVE_WORDS) then return false end
        if hasAny(text, ACTIVE_WORDS) then return true end
        return nil
    end

    -- kata kunci dari label itu sendiri, kalau tidak ada: dari label saudaranya
    local function labelState(obj, text)
        local st = classify(text)
        if st ~= nil then return st end
        local parent = obj.Parent
        if not parent then return nil end
        local parts = {}
        for _, c in ipairs(parent:GetChildren()) do
            if c ~= obj and (c:IsA("TextLabel") or c:IsA("TextButton")) then
                table.insert(parts, plainText(c.Text))
            end
        end
        return classify(table.concat(parts, " "))
    end

    local function isTimerLabel(obj)
        if not (obj:IsA("TextLabel") or obj:IsA("TextButton")) then return false end
        if gui and obj:IsDescendantOf(gui) then return false end
        local text = plainText(obj.Text)
        if #text > 80 or not parseTimer(text) then return false end
        return hasAny(text, SCAN_WORDS) or hasAny(string.lower(obj:GetFullName()), SCAN_WORDS)
    end

    local function isBoolName(name)
        name = string.lower(name)
        return string.find(name, "azure", 1, true) ~= nil
            or (string.find(name, "event", 1, true) ~= nil
                and (string.find(name, "active", 1, true) ~= nil or string.find(name, "aktif", 1, true) ~= nil))
    end

    -- cari label timer di PlayerGui + Workspace (bertahap supaya tidak patah-patah)
    local scanning = false
    local function scanSources()
        if scanning then return end
        scanning = true
        lastScan = os.clock()
        task.spawn(function()
            local found, bools = {}, {}
            for _, rootObj in ipairs({playerGui, workspace, ReplicatedStorage}) do
                for name, v in pairs(rootObj:GetAttributes()) do
                    if type(v) == "boolean" and isBoolName(name) then
                        table.insert(bools, {obj = rootObj, attr = name})
                    end
                end
                local ok, list = pcall(function() return rootObj:GetDescendants() end)
                if ok then
                    for i, d in ipairs(list) do
                        if d:IsA("BoolValue") and isBoolName(d.Name) then
                            table.insert(bools, {obj = d})
                        elseif rootObj ~= ReplicatedStorage and isTimerLabel(d) then
                            table.insert(found, {obj = d, last = d.Text})
                        end
                        if i % 4000 == 0 then task.wait() end
                    end
                end
            end
            labels, boolSources = found, bools
            scanning = false
        end)
    end

    -- status menurut jadwal: aktif?, detik tersisa pada fase ini
    local function scheduleState()
        if not X.eventCfg.anchor then return nil, 0 end
        local period = X.eventCfg.activeDur + X.eventCfg.breakDur
        local phase = (os.time() - X.eventCfg.anchor) % period
        if phase < X.eventCfg.activeDur then
            return true, X.eventCfg.activeDur - phase
        end
        return false, period - phase
    end

    local function syncFromTimer(active, remaining)
        if active then
            X.eventCfg.anchor = os.time() + remaining - X.eventCfg.activeDur
        else
            X.eventCfg.anchor = os.time() + remaining
        end
        if syncedBy ~= "timer" then
            syncedBy = "timer"
            scheduleSave()
        end
    end

    -- baca sumber: BoolValue/atribut (langsung), lalu label timer yang teksnya berubah
    local function pollSources()
        local direct = nil
        for i = #boolSources, 1, -1 do
            local src = boolSources[i]
            if not src.obj.Parent and src.obj ~= workspace then
                table.remove(boolSources, i)
            else
                local v
                if src.attr then v = src.obj:GetAttribute(src.attr) else v = src.obj.Value end
                if type(v) == "boolean" then direct = v end
            end
        end

        for i = #labels, 1, -1 do
            local l = labels[i]
            if not l.obj.Parent then
                table.remove(labels, i)
            elseif l.obj.Text ~= l.last then
                -- teks berubah = timer sedang berdetak, aman dipakai untuk sinkron
                l.last = l.obj.Text
                local text = plainText(l.last)
                local remaining = parseTimer(text)
                local st = remaining and labelState(l.obj, text)
                if st ~= nil then
                    syncFromTimer(st, remaining)
                end
            end
        end

        if #labels == 0 and os.clock() - lastScan > SCAN_INTERVAL then
            scanSources()
        end
        return direct
    end

    local function busyReason()
        if routeRunning then return "rute berjalan" end
        if recording then return "sedang merekam" end
        if playing then return "replay berjalan" end
        if X.autoCycleBusy then return "siklus grill/cook berjalan" end
        if X.machineBusy then return "Machine Rod berjalan" end
        if X.giftBusy then return "Auto Antar Kado berjalan" end
        return nil
    end

    local function moveTo(cf)
        local root = getAliveRoot()
        if not root or not cf then return false end
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        root.CFrame = cf + Vector3.new(0, 3, 0)
        return true
    end

    local function tick()
        if not X.eventAllowedHere() then
            if atSpot then
                atSpot = false
                X.eventHoldSpot = nil
                backFallback = nil
            end
            setEventStatus("Fitur event dimatikan untuk map ini (" .. X.mapName() .. ").\nAktifkan dari map event lewat 'Event Hanya di Map Ini'.")
            return
        end
        local direct = pollSources()
        local active, remaining = scheduleState()
        if direct ~= nil then active = direct end

        local lines = {}
        if active == nil then
            table.insert(lines, "Event: belum terdeteksi. Buka panel event / dekati papan timer, atau sinkron manual.")
        else
            local src = (direct ~= nil) and "status game" or ({timer = "timer game", manual = "sinkron manual", file = "jadwal tersimpan"})[syncedBy] or "jadwal"
            local timeTxt = (direct ~= nil and syncedBy == nil) and "" or (" · sisa " .. fmtDuration(remaining))
            table.insert(lines, string.format("Event: %s%s (%s)", active and "AKTIF" or "ISTIRAHAT", timeTxt, src))
        end

        if not X.eventAutoOn then
            table.insert(lines, "Auto teleport: OFF · map " .. X.mapName())
            setEventStatus(table.concat(lines, "\n"))
            return
        end

        local busy = busyReason()
        if active == true and not atSpot then
            if not autoSpots.event then
                table.insert(lines, "Spot Event belum diatur")
            elseif busy then
                table.insert(lines, "Menunggu (" .. busy .. ") sebelum teleport")
            else
                local root = getAliveRoot()
                if root then
                    backFallback = backFallback or root.CFrame
                    if moveTo(autoSpots.event) then
                        atSpot = true
                        X.eventHoldSpot = autoSpots.event
                        toast("Event Azure aktif: teleport ke Spot Event", T.ok)
                    end
                else
                    table.insert(lines, "Menunggu karakter...")
                end
            end
        elseif active == false and atSpot then
            local target = autoSpots.eventBack or backFallback
            if busy then
                table.insert(lines, "Menunggu (" .. busy .. ") sebelum kembali")
            elseif getAliveRoot() then
                moveTo(target)
                atSpot = false
                X.eventHoldSpot = nil
                backFallback = nil
                toast("Event Azure selesai: kembali ke " .. (autoSpots.eventBack and "Spot Kembali" or "posisi awal"), T.ok)
            end
        end

        if atSpot then
            table.insert(lines, "Posisi: di Spot Event")
        elseif active == false then
            table.insert(lines, "Posisi: menunggu event berikutnya")
        end
        setEventStatus(table.concat(lines, "\n"))
    end

    -- dipakai combo luck: pulangkan karakter kalau sedang di Spot Event.
    -- hasil: "home" (sudah dipulangkan), "none" (tidak sedang di spot), "busy" (tunda)
    X.eventReturnHome = function()
        if not atSpot then return "none" end
        local busy = busyReason()
        if busy then return "busy", busy end
        local target = autoSpots.eventBack or backFallback
        if not target or not getAliveRoot() then return "none" end
        moveTo(target)
        atSpot = false
        X.eventHoldSpot = nil
        backFallback = nil
        toast("Luck turun: kembali ke " .. (autoSpots.eventBack and "Spot Kembali" or "posisi awal"), T.ok)
        return "home"
    end

    -- mati lalu respawn saat event: teleport ulang ke spot event
    table.insert(connections, player.CharacterAdded:Connect(function()
        if atSpot then
            atSpot = false
            X.eventHoldSpot = nil
        end
    end))

    task.spawn(function()
        scanSources()
        while gui.Parent do
            local ok, err = pcall(tick)
            if not ok then
                setEventStatus("Event: error · " .. tostring(err))
            end
            task.wait(1)
        end
    end)

    -- dipakai baris input "Sisa Event Aktif" di tab Auto
    X.eventSyncManual = function(activeRemaining)
        X.eventCfg.anchor = os.time() + activeRemaining - X.eventCfg.activeDur
        syncedBy = "manual"
        scheduleSave()
    end

    ---------------------------------------------------------------
    -- ALAT BANTU: SCAN TIMER EVENT (untuk laporan nama label)
    ---------------------------------------------------------------
    local function scanEvent()
        local lines = {"== Label timer terpantau: " .. #labels .. " =="}
        for _, l in ipairs(labels) do
            table.insert(lines, l.obj:GetFullName() .. " text=" .. string.sub(l.obj.Text, 1, 80))
        end
        table.insert(lines, "== Status bool: " .. #boolSources .. " ==")
        for _, b in ipairs(boolSources) do
            table.insert(lines, b.obj:GetFullName() .. (b.attr and (" @" .. b.attr) or "") .. " = " .. tostring(b.attr and b.obj:GetAttribute(b.attr) or b.obj.Value))
        end
        table.insert(lines, "== Teks lain yang menyebut event ==")
        local n = 0
        for _, rootObj in ipairs({playerGui, workspace}) do
            for _, d in ipairs(rootObj:GetDescendants()) do
                if n >= 150 then break end
                if (d:IsA("TextLabel") or d:IsA("TextButton")) and not (gui and d:IsDescendantOf(gui)) then
                    local t = plainText(d.Text)
                    if #t <= 120 and (hasAny(t, SCAN_WORDS) or hasAny(t, {"aktif", "istirahat", "sisa"})) then
                        n += 1
                        table.insert(lines, d:GetFullName() .. " text=" .. string.sub(d.Text, 1, 120))
                    end
                end
            end
        end

        local text = table.concat(lines, "\n")
        local clip = (type(setclipboard) == "function" and setclipboard)
            or (type(toclipboard) == "function" and toclipboard) or nil
        local copied = clip and pcall(clip, text)
        local saved = type(writefile) == "function" and pcall(writefile, "ArchHub_event_dump.txt", text)

        if copied then
            toast("Scan event: disalin ke clipboard" .. (saved and " + ArchHub_event_dump.txt" or ""), T.ok)
        elseif saved then
            toast("Scan event: disimpan di ArchHub_event_dump.txt", T.ok)
        else
            toast("Scan gagal: clipboard dan writefile tidak tersedia", T.danger)
        end
        scanSources()
    end

    ---------------------------------------------------------------
    -- FITUR (tab Auto)
    ---------------------------------------------------------------
    addFeature({
        id = "eventTeleport", name = "Auto Teleport Event Amethyst", page = "amethyst", kind = "toggle", rowOrder = 53,
        key = nil,
        get = function() return X.eventAutoOn end,
        run = function()
            if not X.eventAutoOn and not X.eventAllowedHere() then
                toast("Fitur event tidak dipakai di map ini (" .. X.mapName() .. ")", T.warn)
                return
            end
            X.eventAutoOn = not X.eventAutoOn
            if X.eventAutoOn then
                if not autoSpots.event then
                    toast("Atur Spot Event dulu (berdiri di lokasi lalu Set Spot Event)", T.warn)
                end
                if #labels == 0 then scanSources() end
                toast("Auto teleport event: ON", T.ok)
            else
                -- matikan tanpa memindahkan karakter
                atSpot = false
                X.eventHoldSpot = nil
                backFallback = nil
                toast("Auto teleport event: OFF", T.muted)
            end
        end
    })

    addFeature({
        id = "setEventSpot", name = "Set Spot Event (posisi sekarang)", page = "amethyst", kind = "action", rowOrder = 54,
        key = nil,
        run = function()
            local root = getAliveRoot()
            if not root then
                toast("Karakter tidak ditemukan", T.warn)
                return
            end
            autoSpots.event = root.CFrame
            if atSpot then X.eventHoldSpot = autoSpots.event end
            toast("Spot event disimpan", T.ok)
            scheduleSave()
        end
    })

    addFeature({
        id = "setEventBack", name = "Set Spot Kembali (posisi sekarang)", page = "amethyst", kind = "action", rowOrder = 55,
        key = nil,
        run = function()
            local root = getAliveRoot()
            if not root then
                toast("Karakter tidak ditemukan", T.warn)
                return
            end
            autoSpots.eventBack = root.CFrame
            toast("Spot kembali disimpan", T.ok)
            scheduleSave()
        end
    })

    addFeature({
        id = "eventTestGo", name = "Test Teleport ke Spot Event", page = "amethyst", kind = "action", rowOrder = 56,
        key = nil,
        run = function()
            if not autoSpots.event then
                toast("Spot Event belum diatur", T.warn)
                return
            end
            if not moveTo(autoSpots.event) then
                toast("Karakter tidak ditemukan", T.warn)
            end
        end
    })

    addFeature({
        id = "eventStartNow", name = "Sinkron: Event Mulai Sekarang", page = "amethyst", kind = "action", rowOrder = 57,
        key = nil,
        run = function()
            X.eventSyncManual(X.eventCfg.activeDur)
            toast("Jadwal event disinkronkan: mulai sekarang", T.ok)
        end
    })

    addFeature({
        id = "eventScan", name = "Scan Timer Event", page = "amethyst", kind = "action", rowOrder = 58,
        key = nil,
        run = scanEvent
    })

    addFeature({
        id = "eventMapOnly", name = "Event Hanya di Map Ini", page = "amethyst", kind = "toggle", rowOrder = 64,
        key = nil,
        get = function() return X.eventMaps[tostring(X.mapInfo.placeId)] == true end,
        run = function()
            local id = tostring(X.mapInfo.placeId)
            if X.eventMaps[id] then
                X.eventMaps[id] = nil
                toast(next(X.eventMaps) and ("Map " .. X.mapName() .. " dilepas dari daftar event") or "Fitur event aktif di semua map", T.muted)
            else
                X.eventMaps[id] = true
                toast("Fitur event hanya di: " .. X.mapName() .. " (+ map lain yang ditandai)", T.ok)
            end
            scheduleSave()
        end
    })

    addFeature({
        id = "clearEventSpots", name = "Hapus Spot Event & Kembali", page = "amethyst", kind = "action", rowOrder = 59,
        key = nil,
        run = function()
            autoSpots.event, autoSpots.eventBack = nil, nil
            toast("Spot event dihapus", T.muted)
            scheduleSave()
        end
    })
end)()

---------------------------------------------------------------------
-- AUTO KALIBRASI PERFECT (Machine Rod · Amethyst Falls)
-- Langkah 1-3 (pilih rod, pilih ikan Azure, konfirmasi) dilakukan MANUAL.
-- Saat layar kalibrasi (langkah 04) muncul dan fitur ini ON, script mengambil alih:
-- 4 bar (ATAS, KANAN, BAWAH, KIRI) terisi bolak-balik 0..1, makin cepat; grade dari
-- isi bar saat STOP ditekan (PERFECT ~penuh, GOOD, MISS). Solver membaca Fill tiap
-- frame lalu menekan STOP pada frame yang paling dekat dengan penuh.
-- Hanya membaca GUI + menekan tombol STOP; tidak memanggil RemoteEvent sendiri.
---------------------------------------------------------------------
;(function()
    local MR_UI = "MechineRodGui"
    local BAR_ORDER = {"BarATAS", "BarKANAN", "BarBAWAH", "BarKIRI"}
    local VirtualInputManager = nil
    pcall(function() VirtualInputManager = game:GetService("VirtualInputManager") end)

    local mrToken = 0
    local mrOn = false
    local stopViaInput = false   -- true kalau STOP harus lewat input (ada jeda 1 frame)
    local runProbes = 0          -- jumlah probe dalam satu kalibrasi (4 bar)

    local function setMrStatus(text)
        if X.machineStatusLbl then X.machineStatusLbl.Text = text end
    end

    local function guiVis(obj)
        local o = obj
        while o do
            if o:IsA("GuiObject") and not o.Visible then return false end
            if o:IsA("ScreenGui") then return o.Enabled end
            o = o.Parent
        end
        return false
    end

    local function mrWaitUntil(cond, timeout, token)
        local t = 0
        while t < timeout do
            if token ~= mrToken then return false end
            if cond() then return true end
            task.wait(0.05)
            t += 0.05
        end
        return cond()
    end

    local function getStep4()
        local sg = playerGui:FindFirstChild(MR_UI)
        local main = sg and sg:FindFirstChild("Main")
        return main and main:FindFirstChild("Step4"), main
    end

    local function click(btn)
        if X.uiClick then return X.uiClick(btn) end
        return false
    end

    local function pressStop(stopBtn)
        -- executor dengan getconnections palsu (mis. Xeno, mode Virtual): koneksi tidak
        -- berefek tapi tetap "berhasil" -> langsung klik virtual cepat ke tombol STOP.
        if X.clickMode and X.clickMode() == "Virtual" then
            if X.fastVirtualClick and X.fastVirtualClick(stopBtn) then return "virtual" end
        end
        -- koneksi langsung = tanpa jeda input (paling tepat waktu)
        if X.uiConnClick and X.uiConnClick(stopBtn) then return "koneksi" end
        if VirtualInputManager then
            local ok = pcall(function()
                VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.Space, false, game)
            end)
            if ok then
                task.delay(0.05, function()
                    pcall(function() VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.Space, false, game) end)
                end)
                return "spasi"
            end
        end
        click(stopBtn)
        return "klik"
    end

    local function reflect(x)
        x = x % 2
        return (x <= 1) and x or (2 - x)
    end

    -- regresi linear isi bar terhadap waktu (kecepatan naik per detik)
    local function slope(seg)
        local n, st, sv, stt, stv = #seg, 0, 0, 0, 0
        for _, p in ipairs(seg) do
            st += p[1]; sv += p[2]; stt += p[1] * p[1]; stv += p[1] * p[2]
        end
        local d = n * stt - st * st
        if d == 0 then return 0 end
        return (n * stv - st * sv) / d
    end

    -- hentikan satu bar; return grade, nilai saat ditekan, info
    -- Mode Presisi (STOP lewat koneksi + FPS tinggi):
    --   1) probe: di tengah putaran, satu frame diperpanjang (spin) agar update bar
    --      berikutnya jatuh di 0.75 -> dari selisihnya dipelajari jeda frame (lag).
    --   2) tembak: frame sebelum puncak diperpanjang agar update berikutnya tepat di
    --      ~0.997, lalu STOP ditekan di frame itu juga.
    -- Tanpa Mode Presisi: tekan di frame yang paling dekat dengan penuh.
    local function solveBar(step4, barName, token, forceMiss)
        local bar = step4:FindFirstChild(barName)
        local fill = bar and bar:FindFirstChild("Fill")
        local grade = bar and bar:FindFirstChild("Grade")
        local stopBtn = step4:FindFirstChild("StopButton")
        if not (bar and fill and grade and stopBtn) then return nil, 0, "elemen bar tidak lengkap" end

        local horizontal = bar.AbsoluteSize.X >= bar.AbsoluteSize.Y
        local function value()
            return horizontal and fill.Size.X.Scale or fill.Size.Y.Scale
        end

        -- tunggu bar ini aktif (grade kosong + isi mulai bergerak)
        local startV = value()
        if not mrWaitUntil(function()
            return grade.Text == "" and math.abs(value() - startV) > 0.001
        end, 6, token) then
            if grade.Text ~= "" then return grade.Text, 0, "bar sudah selesai" end
            return nil, 0, "bar tidak bergerak"
        end

        local done, pressedAt, how = false, 0, ""
        local vAfter, afterFrames = nil, 0
        local lastT, lastV = os.clock(), value()
        local dtAvg, dtMin, speed = 1 / 60, math.huge, 0
        local leadSec = X.mrCfg.leadMs / 1000
        local lag = math.clamp(X.mrCfg.lagMs / 1000, 0, 0.03)
        local seg = {}
        local mode, armTarget, sArm = "watch", 0, 0
        local probes = 0
        local stretchedPrev = false
        local barStart = os.clock()
        local name = "ArchHubKalibrasi"
        local connOk = X.uiConnClick ~= nil and type(getconnections) == "function" and not stopViaInput
            and not (X.clickMode and X.clickMode() == "Virtual")

        local function fire(v, label)
            mode = "fired"
            pressedAt = v
            how = pressStop(stopBtn)
            stopViaInput = (how ~= "koneksi")
            how = how .. (label and ("/" .. label) or "")
        end

        RunService:BindToRenderStep(name, Enum.RenderPriority.Last.Value + 50, function()
            if done then return end
            if token ~= mrToken then
                done = true
                return
            end
            local t, v = os.clock(), value()

            -- sesudah STOP: catat isi bar yang berhenti (nilai yang dinilai game)
            if mode == "fired" then
                afterFrames += 1
                if afterFrames == 1 then vAfter = v end
                if afterFrames >= 2 then done = true end
                return
            end
            if grade.Text ~= "" then
                done = true
                return
            end

            -- MISS sengaja: tekan STOP saat bar hampir kosong (ikan kembali, tidak terpakai)
            if forceMiss then
                if v <= 0.12 and os.clock() - barStart > 0.15 then
                    fire(v, "miss-sengaja")
                end
                lastT, lastV = t, v
                return
            end

            -- ambang tembak: nilai yang dibaca di frame ini = nilai yang dinilai game
            -- (STOP lewat koneksi diproses langsung, sebelum bar di-update lagi)
            local barAge = os.clock() - barStart
            local thr = (barAge > X.mrCfg.thrTimeout) and 0.95 or X.mrCfg.thr

            -- frame ini adalah update yang sudah diarahkan ke puncak
            if mode == "armed" then
                if v >= thr then
                    fire(v, "presisi")
                    return
                end
                -- meleset dari ambang: lewati puncak ini, coba putaran berikutnya
                mode = "watch"
                stretchedPrev = true
            end
            -- hasil probe: pelajari jeda frame dari selisih target 0.75
            if mode == "probe" then
                local err = (v - armTarget) / sArm
                -- probe pertama langsung koreksi penuh, berikutnya dirata-rata
                lag = math.clamp(lag + err * ((runProbes == 0) and 1 or 0.6), 0, 0.03)
                probes += 1
                runProbes += 1
                mode = "watch"
                seg = {}
                stretchedPrev = true
            end

            local dt = t - lastT
            local wasStretched = stretchedPrev
            stretchedPrev = false
            if dt > 0 and not wasStretched then
                dtAvg = dtAvg * 0.8 + dt * 0.2
                dtMin = math.min(dtMin, dt)
            end
            local rising = v > lastV
            if rising and not wasStretched then
                table.insert(seg, {t, v})
                if #seg > 8 then table.remove(seg, 1) end
            elseif not rising then
                seg = {}
            end
            if rising and dt > 0 then
                local s = (v - lastV) / dt
                speed = (speed > 0) and (speed * 0.5 + s * 0.5) or s
            end
            lastT, lastV = t, v

            -- hanya tekan kalau isi bar saat ini sudah di atas ambang PERFECT
            -- (naik atau turun sama saja); kalau tidak, tunggu puncak berikutnya
            if connOk and v >= thr and v >= 0.9 then
                fire(v, rising and "ambang-naik" or "ambang-turun")
                return
            end
            if not rising or #seg < 2 then return end

            local precise = X.mrCfg.precise and connOk
            if precise then
                local s = slope(seg)
                if s <= 0 then return end
                local dEff = math.max(dtMin, lag)
                -- 1 probe tiap bar sebelum tembakan (maks 2 detik menunggu)
                -- probe membidik 0.75, jadi bisa dilakukan selama isi bar masih di bawah ~0.74
                local wantProbe = probes < 1 and (os.clock() - barStart < 2)
                local probing = wantProbe and v < 0.74
                if wantProbe and not probing then return end   -- tunggu putaran berikutnya
                local target = probing and 0.75 or 0.997
                local need = (target - v) / s - (probing and 0 or leadSec)
                if need >= dEff and need < dEff + dtAvg then
                    local spinEnd = t + need - lag
                    local cap = t + 0.05
                    while os.clock() < spinEnd and os.clock() < cap do end
                    mode = probing and "probe" or "armed"
                    armTarget, sArm = target, s
                    stretchedPrev = true
                end
                return
            end

            if connOk then return end   -- dengan koneksi cukup pakai ambang di atas

            -- tanpa koneksi (STOP lewat input): tekan di frame yang paling dekat dengan penuh
            local lead = math.max(leadSec, 0)
            if not connOk then lead += dtAvg end
            local nowEff = reflect(v + speed * lead)
            local nextEff = reflect(v + speed * (dtAvg + lead))
            if nowEff >= 0.6 and nextEff < nowEff then
                fire(nowEff, "frame")
            end
        end)

        mrWaitUntil(function() return done end, 12, token)
        pcall(function() RunService:UnbindFromRenderStep(name) end)
        if token ~= mrToken then return nil, 0, "Dihentikan" end

        -- simpan jeda frame hasil belajar untuk bar/sesi berikutnya
        if probes > 0 then
            X.mrCfg.lagMs = math.floor(lag * 100000 + 0.5) / 100
        end

        mrWaitUntil(function() return grade.Text ~= "" end, 2, token)
        local g = grade.Text ~= "" and grade.Text or nil
        local judged = vAfter or pressedAt
        if g and not forceMiss then
            local up = string.upper(g)
            if string.find(up, "PERFECT", 1, true) then
                X.mrLearn.perfectMin = math.min(X.mrLearn.perfectMin, judged)
            elseif string.find(up, "GOOD", 1, true) or string.find(up, "GREAT", 1, true) then
                X.mrLearn.goodMax = math.max(X.mrLearn.goodMax, judged)
            end
        end
        -- info diagnosa: cara tekan, FPS, kecepatan bar, lag
        local info = string.format("%s, %dfps, %.1f/s%s", how, math.floor(1 / math.max(dtAvg, 0.001) + 0.5),
            speed, connOk and "" or ", tanpa koneksi")
        return g, judged, info
    end

    local function calibrate(token)
        local step4 = getStep4()
        if not step4 then return false, "Layar kalibrasi tidak ditemukan" end
        if not mrWaitUntil(function() return guiVis(step4) end, 4, token) then
            return false, "Layar kalibrasi tidak muncul"
        end

        runProbes = 0
        local oldCap = nil
        local setCap = (type(setfpscap) == "function" and setfpscap)
            or (type(set_fps_cap) == "function" and set_fps_cap) or nil
        if X.mrCfg.fpsBoost and setCap then
            if type(getfpscap) == "function" then pcall(function() oldCap = getfpscap() end) end
            pcall(setCap, 240)
        end

        local grades = {}
        local ok, err = true, nil
        local cancel = false   -- true = sisa bar dibuat MISS supaya ikan kembali
        local main = step4.Parent
        for i, barName in ipairs(BAR_ORDER) do
            -- kalibrasi sudah berakhir (mis. setelah MISS) -> tidak ada bar lagi
            local step5 = main and main:FindFirstChild("Step5")
            if step5 and guiVis(step5) then break end

            setMrStatus(string.format("04/04 Kalibrasi bar %d/4 (%s)%s...", i, string.sub(barName, 4),
                cancel and " · MISS sengaja" or ""))
            local g, v, info = solveBar(step4, barName, token, cancel)
            if token ~= mrToken then ok, err = false, "Dihentikan" break end
            if not g then
                if cancel then break end   -- bar tidak muncul lagi karena kalibrasi sudah gagal
                ok, err = false, "Bar " .. i .. ": " .. tostring(info)
                break
            end
            table.insert(grades, string.format("%s %.3f (%s)", g, v, tostring(info)))
            setMrStatus(string.format("Bar %d/4: %s (isi %.3f, %s, lag %.1fms)", i, g, v, tostring(info), X.mrCfg.lagMs))

            -- bar tidak PERFECT -> batalkan lewat MISS di bar berikutnya (ikan tetap aman)
            if not cancel and X.mrCfg.missOnFail and i < #BAR_ORDER
                and not string.find(string.upper(g), "PERFECT", 1, true) then
                cancel = true
                toast("Bar " .. i .. " " .. g .. " -> bar berikutnya dibuat MISS (ikan kembali)", T.warn)
            end
        end
        if cancel then
            table.insert(grades, "DIBATALKAN (MISS sengaja)")
        end

        if X.mrCfg.fpsBoost and setCap then
            pcall(setCap, (type(oldCap) == "number" and oldCap > 0) and oldCap or 60)
        end
        scheduleSave()
        local th = ""
        if X.mrLearn.perfectMin < math.huge or X.mrLearn.goodMax > -math.huge then
            th = string.format(" · lag %.1fms · ambang PERFECT: >%s, <=%s", X.mrCfg.lagMs,
                X.mrLearn.goodMax > -math.huge and string.format("%.3f", X.mrLearn.goodMax) or "?",
                X.mrLearn.perfectMin < math.huge and string.format("%.3f", X.mrLearn.perfectMin) or "?")
        end
        return ok, (ok and table.concat(grades, " · ") or err) .. th
    end

    -- ambil alih setiap kali layar kalibrasi muncul; langkah 1-3 tetap manual
    local function startWatcher()
        mrToken += 1
        local token = mrToken
        task.spawn(function()
            setMrStatus("Menunggu layar kalibrasi... (pilih rod, ikan, konfirmasi secara manual)")
            while token == mrToken and gui.Parent do
                local step4, main = getStep4()
                if step4 and guiVis(step4) then
                    X.machineBusy = true
                    local ok, msg = calibrate(token)
                    if token ~= mrToken then break end
                    setMrStatus((ok and "Kalibrasi: " or "Gagal: ") .. tostring(msg))

                    -- baca hasil akhir (layar 5) tanpa menekan Selesai
                    local step5 = main and main:FindFirstChild("Step5")
                    local res = step5 and step5:FindFirstChild("Result")
                    local text = ""
                    mrWaitUntil(function()
                        text = res and res.Text or ""
                        return text ~= "" and not string.find(text, "Memproses", 1, true)
                    end, 6, token)
                    if token ~= mrToken then break end
                    text = (string.gsub(text, "\n+", " · "))
                    if text ~= "" then
                        setMrStatus(tostring(msg) .. "\n=> " .. text)
                    end
                    toast(ok and "Kalibrasi selesai" or ("Kalibrasi gagal: " .. tostring(msg)), ok and T.ok or T.warn)
                    X.machineBusy = false

                    -- tunggu layar kalibrasi tertutup sebelum siaga lagi
                    mrWaitUntil(function()
                        local s4 = getStep4()
                        return not (s4 and guiVis(s4))
                    end, 600, token)
                    if token ~= mrToken then break end
                end
                task.wait(0.1)
            end
            X.machineBusy = false
        end)
    end

    addFeature({
        id = "machineAuto", name = "Auto Kalibrasi Perfect (Machine Rod)", page = "amethyst", kind = "toggle", rowOrder = 72,
        key = nil,
        get = function() return mrOn end,
        run = function()
            mrOn = not mrOn
            if mrOn then
                startWatcher()
                toast("Auto kalibrasi: ON · lakukan langkah 1-3 manual", T.ok)
            else
                mrToken += 1
                X.machineBusy = false
                pcall(function() RunService:UnbindFromRenderStep("ArchHubKalibrasi") end)
                setMrStatus("Auto kalibrasi: OFF")
                toast("Auto kalibrasi: OFF", T.muted)
            end
        end
    })

    addFeature({
        id = "machineMissOnFail", name = "Batalkan (MISS) Jika Ada Bar Tidak Perfect", page = "amethyst", kind = "toggle", rowOrder = 73,
        key = nil,
        get = function() return X.mrCfg.missOnFail end,
        run = function()
            X.mrCfg.missOnFail = not X.mrCfg.missOnFail
            toast(X.mrCfg.missOnFail and "Hanya terima 400/400: bar gagal -> MISS, ikan kembali" or "Terima hasil apa pun", T.muted)
            scheduleSave()
        end
    })

    addFeature({
        id = "machinePrecise", name = "Mode Presisi (tekan di antara frame)", page = "amethyst", kind = "toggle", rowOrder = 74,
        key = nil,
        get = function() return X.mrCfg.precise end,
        run = function()
            X.mrCfg.precise = not X.mrCfg.precise
            toast(X.mrCfg.precise and "Mode Presisi: ON (butuh FPS tinggi + klik koneksi)" or "Mode Presisi: OFF (pilih frame terdekat)", T.muted)
            scheduleSave()
        end
    })

    addFeature({
        id = "machineFps", name = "FPS Tinggi Saat Kalibrasi (lebih presisi)", page = "amethyst", kind = "toggle", rowOrder = 75,
        key = nil,
        get = function() return X.mrCfg.fpsBoost end,
        run = function()
            X.mrCfg.fpsBoost = not X.mrCfg.fpsBoost
            if X.mrCfg.fpsBoost and type(setfpscap) ~= "function" then
                toast("Executor tidak mendukung setfpscap; opsi ini tidak berpengaruh", T.warn)
            end
            scheduleSave()
        end
    })
end)()

---------------------------------------------------------------------
-- AUTO ANTAR KADO NATAL (event XmasGift · Pulau Natal)
-- Alur manual yang ditiru (dari dump):
--   Meja Bungkus Kado (WrapPrompt) -> menu XmasGiftPicker -> +1/+5 per warna
--   Rumah (Houses.HouseN) minta warna lewat atribut player XmasReqN (= rarity)
--   Gerobak: pegang alat "Gerobak Santa" -> HUD "Simpan/Letakkan Gerobak" untuk
--   memindah gerobak ke depan rumah -> pegang "Kado WARNA" -> HUD "Taruh Kado"
--   -> tekan E (DeliverPrompt) di pintu. Permintaan rumah langsung berganti.
-- Semua lewat prompt + tombol GUI game (tidak memanggil RemoteEvent sendiri).
---------------------------------------------------------------------
;(function()
    local GIFT_ORDER = {"Common", "Uncommon", "Rare", "Epic", "Legendary", "Unknown", "Forgotten"}
    local GIFT_COLOR = {
        Common = "PUTIH", Uncommon = "HIJAU", Rare = "BIRU", Epic = "UNGU",
        Legendary = "EMAS", Unknown = "HITAM", Forgotten = "MERAH"
    }
    -- posisi cadangan (dipakai saat objek belum termuat karena streaming)
    local HOUSE_POS = {
        Vector3.new(-8990.7, 2252.8, 23281.9), Vector3.new(-9020.0, 2241.0, 23323.8),
        Vector3.new(-8958.0, 2241.0, 23252.1), Vector3.new(-8908.5, 2231.7, 23243.6),
        Vector3.new(-8983.5, 2231.7, 23337.5), Vector3.new(-8922.1, 2231.7, 23296.0)
    }
    local HOUSE_CENTER = Vector3.new(-8963.8, 2238, 23289.2)
    local MEJA_POS = Vector3.new(-6915.0, 2238.2, 22433.1)
    local MEJA_STAND = Vector3.new(-6920.5, 2238.2, 22433.2)
    local BAG_CAP_DEFAULT = 60

    local giftOn = false
    local giftToken = 0
    local lastHouse = nil
    local srv = {food = {}, bag = {}, cap = BAG_CAP_DEFAULT, at = 0} -- data terakhir dari server (hanya didengar)

    local function setGiftStatus(text)
        if X.giftStatusLbl then X.giftStatusLbl.Text = text end
    end

    local function alive(token) return token == giftToken and giftOn and gui.Parent ~= nil end

    local function gWait(sec, token)
        local t = 0
        while t < sec do
            if not alive(token) then return false end
            task.wait(0.1)
            t += 0.1
        end
        return alive(token)
    end

    local function gUntil(cond, timeout, token)
        local t = 0
        while t < timeout do
            if token and not alive(token) then return false end
            if cond() then return true end
            task.wait(0.1)
            t += 0.1
        end
        return cond()
    end

    local function visible(obj)
        local o = obj
        while o do
            if o:IsA("GuiObject") and not o.Visible then return false end
            if o:IsA("ScreenGui") then return o.Enabled end
            o = o.Parent
        end
        return false
    end

    local function xmasFolder() return workspace:FindFirstChild("XmasGift") end

    local function posOf(obj)
        local p = obj and obj.Parent
        if p and p:IsA("BasePart") then return p.Position end
        if p and p:IsA("Attachment") then return p.WorldPosition end
        local m = obj and obj:FindFirstAncestorWhichIsA("Model")
        if m then
            local ok, cf = pcall(function() return m:GetPivot() end)
            if ok then return cf.Position end
        end
        return nil
    end

    -- dengarkan data tas/makanan dari server (tidak mengirim apa pun)
    task.spawn(function()
        local rs = game:GetService("ReplicatedStorage")
        local folder = rs:WaitForChild("XmasGift", 60)
        local ev = folder and folder:WaitForChild("XmasGiftEvent", 30)
        if not (ev and ev:IsA("RemoteEvent")) then return end
        table.insert(connections, ev.OnClientEvent:Connect(function(kind, a, b, c, d)
            if kind == "Picker" and type(a) == "table" then
                srv.food, srv.bag, srv.cap, srv.at = a, (type(b) == "table" and b) or srv.bag, tonumber(c) or srv.cap, os.clock()
            elseif kind == "Wrapped" and type(b) == "table" then
                srv.food, srv.bag, srv.cap, srv.at = b, (type(c) == "table" and c) or srv.bag, tonumber(d) or srv.cap, os.clock()
            end
        end))
    end)

    local function bagTotal() return tonumber(player:GetAttribute("XmasBag")) or 0 end
    local function requestOf(n) return player:GetAttribute("XmasReq" .. n) end

    local function giftTool(rarity)
        local name = "Kado " .. (GIFT_COLOR[rarity] or "?")
        local char = player.Character
        local bp = player:FindFirstChildOfClass("Backpack")
        return (char and char:FindFirstChild(name)) or (bp and bp:FindFirstChild(name))
    end

    local function haveGift(rarity)
        local n = srv.bag[rarity]
        if type(n) == "number" and os.clock() - srv.at < 600 and n <= 0 then return false end
        return giftTool(rarity) ~= nil
    end

    -- tanah di bawah titik (supaya tidak teleport ke dalam dinding / melayang)
    local function groundAt(pos)
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {player.Character}
        local hit = workspace:Raycast(pos + Vector3.new(0, 8, 0), Vector3.new(0, -40, 0), params)
        return hit and (hit.Position + Vector3.new(0, 3, 0)) or (pos + Vector3.new(0, 2, 0))
    end

    local function tpTo(pos, lookAt, token)
        local root = getAliveRoot()
        if not root then return false end
        if (root.Position - pos).Magnitude > 6 then
            pcall(function() player:RequestStreamAroundAsync(pos, 3) end)
            root = getAliveRoot()
            if not root then return false end
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
            local flat = lookAt and Vector3.new(lookAt.X, pos.Y, lookAt.Z) or nil
            if flat and (flat - pos).Magnitude > 0.5 then
                root.CFrame = CFrame.lookAt(pos, flat)
            else
                root.CFrame = CFrame.new(pos)
            end
            if not gWait(0.5, token) then return false end
            -- posisi akhir setelah tanah termuat
            local r2 = getAliveRoot()
            if r2 then
                local g = groundAt(pos)
                if (r2.Position - g).Magnitude > 4 then
                    r2.AssemblyLinearVelocity = Vector3.zero
                    r2.CFrame = flat and CFrame.lookAt(g, Vector3.new(flat.X, g.Y, flat.Z)) or CFrame.new(g)
                end
            end
        end
        return true
    end

    local function firePrompt(prompt)
        if not prompt then return false end
        local ok = false
        if type(fireproximityprompt) == "function" then
            ok = pcall(fireproximityprompt, prompt)
        end
        if not ok then
            ok = pcall(function()
                prompt:InputHoldBegin()
                task.wait(math.max(prompt.HoldDuration, 0) + 0.15)
                prompt:InputHoldEnd()
            end)
        end
        return ok
    end

    -- tutup menu: klik virtual -> klik koneksi -> sembunyikan paksa; return ok, cara
    local function closeGui(isOpen, btn, hideObj)
        if not isOpen() then return true, "sudah tertutup" end
        local closed = function() return not isOpen() end
        if btn then
            for _ = 1, 2 do
                X.uiClick(btn, true)
                if gUntil(closed, 1.2) then return true, "klik virtual" end
            end
            for _ = 1, 2 do
                X.uiConnClick(btn)
                if gUntil(closed, 1.2) then return true, "klik koneksi" end
            end
        end
        pcall(function() hideObj.Visible = false end)
        return closed(), "disembunyikan paksa"
    end

    ---------------------------------------------------------------
    -- KLIK PINTAR: coba beberapa cara menekan tombol dan cek hasilnya.
    -- Tombol kado/gerobak kadang punya koneksi MouseButton1Click hanya untuk suara,
    -- sementara aksinya ada di Activated -> klik koneksi biasa "berhasil" tapi tidak
    -- terjadi apa-apa. Cara yang terbukti berhasil diingat per jenis tombol.
    ---------------------------------------------------------------
    local function fireSignal(btn, signalName)
        if type(getconnections) ~= "function" then return false end
        local okS, sig = pcall(function() return btn[signalName] end)
        if not okS or not sig then return false end
        local okC, conns = pcall(getconnections, sig)
        if not okC or type(conns) ~= "table" or #conns == 0 then return false end
        local fired = false
        for _, conn in ipairs(conns) do
            if conn.Enabled ~= false then
                local okF = pcall(function() conn:Fire() end)
                if not okF and type(conn.Function) == "function" then
                    okF = pcall(conn.Function)
                end
                fired = fired or okF
            end
        end
        return fired
    end

    X.fireSignal = fireSignal

    local CLICK_METHODS = {
        {name = "mode klik", fn = function(b) return X.uiClick(b) end},
        {name = "virtual", fn = function(b) return X.uiClick(b, true) end},
        {name = "Activated", fn = function(b) return fireSignal(b, "Activated") end},
        {name = "MouseButton1Click", fn = function(b) return fireSignal(b, "MouseButton1Click") end},
        {name = "Down/Up", fn = function(b)
            local a = fireSignal(b, "MouseButton1Down")
            local c = fireSignal(b, "MouseButton1Up")
            return a or c
        end},
    }
    local preferredClick = {}   -- [jenis] = index CLICK_METHODS yang terakhir berhasil

    -- getBtn() mengembalikan tombol terkini; done() = efek yang diharapkan sudah terjadi
    local function smartClick(kind, getBtn, done, token, timeout)
        if done() then return true end
        local order = {}
        if preferredClick[kind] then table.insert(order, preferredClick[kind]) end
        for i = 1, #CLICK_METHODS do
            if i ~= preferredClick[kind] then table.insert(order, i) end
        end
        for _, i in ipairs(order) do
            if token and not alive(token) then return false end
            local btn = getBtn()
            if not btn then
                gUntil(function() btn = getBtn() return btn ~= nil end, 1.5, token)
                if not btn then return done() end
            end
            if CLICK_METHODS[i].fn(btn) then
                if gUntil(done, timeout or 1.8, token) then
                    preferredClick[kind] = i
                    return true
                end
            end
        end
        return done()
    end

    ---------------------------------------------------------------
    -- HUD gerobak (XmasGiftHud.Bar): satu tombol yang teksnya berganti
    ---------------------------------------------------------------
    local function hudButton(pattern)
        local hud = playerGui:FindFirstChild("XmasGiftHud")
        local bar = hud and hud:FindFirstChild("Bar")
        if not bar then return nil end
        for _, d in ipairs(bar:GetDescendants()) do
            if d:IsA("GuiButton") and visible(d) then
                local cap = d:FindFirstChild("Caption", true)
                local text = (cap and cap:IsA("TextLabel") and cap.Text) or (d:IsA("TextButton") and d.Text) or ""
                if pattern == nil or string.find(string.lower(text), pattern, 1, true) then
                    return d, text
                end
            end
        end
        return nil
    end

    local function cartModel()
        local f = xmasFolder()
        local carts = f and f:FindFirstChild("Carts")
        return carts and carts:FindFirstChild("Gerobak_" .. player.UserId)
    end

    local function cartPos()
        local m = cartModel()
        if not m then return nil end
        local r = m:FindFirstChild("Root")
        if r and r:IsA("BasePart") then return r.Position end
        local ok, cf = pcall(function() return m:GetPivot() end)
        return ok and cf.Position or nil
    end

    local function equipTool(tool, token)
        local char = player.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not (tool and hum) then return false end
        if tool.Parent == char then return true end
        pcall(function() hum:EquipTool(tool) end)
        return gUntil(function() return tool.Parent == char end, 2, token)
    end

    local function cartPrompt()
        local m = cartModel()
        return m and m:FindFirstChild("UsePrompt", true)
    end

    local function attr(name) return player:GetAttribute(name) end

    -- lepas gerobak yang sedang ditarik; return true kalau sudah lepas
    local function releaseCart(token)
        if attr("XmasCartAttached") ~= true then return true end
        setGiftStatus("Kado: melepas gerobak...")
        if not gUntil(function() return hudButton("lepas") ~= nil end, 3, token) then
            return attr("XmasCartAttached") ~= true
        end
        return smartClick("hud", function() return (hudButton("lepas")) end,
            function() return attr("XmasCartAttached") ~= true end, token, 2)
    end

    -- pastikan gerobak terparkir (tidak ditarik) dekat posisi berdiri sekarang
    local function ensureCart(nearPos, token)
        if attr("XmasCartOwned") == false then
            return false, "Belum punya Gerobak Santa"
        end
        local lastErr = "Gerobak tidak bisa disiapkan"
        for _ = 1, 4 do
            if not alive(token) then return false, "Dihentikan" end

            -- 1) sedang ditarik -> lepas dulu (dicek ulang, tidak lanjut selama masih menempel)
            if attr("XmasCartAttached") == true then
                if not releaseCart(token) then
                    lastErr = "Gerobak tidak mau dilepas"
                    gWait(0.5, token)
                    continue
                end
                gWait(0.4, token)
            end

            local cp = cartPos()
            if attr("XmasCartOut") == true and cp and (cp - nearPos).Magnitude <= 14 then
                return true
            end

            -- 2) pindahkan lewat alat Gerobak Santa: Simpan (kalau sedang terparkir jauh) lalu Letakkan
            local bp = player:FindFirstChildOfClass("Backpack")
            local tool = (player.Character and player.Character:FindFirstChild("Gerobak Santa")) or (bp and bp:FindFirstChild("Gerobak Santa"))
            if not tool then return false, "Alat 'Gerobak Santa' tidak ada di tas" end
            if not equipTool(tool, token) then
                lastErr = "Gagal memegang Gerobak Santa"
                continue
            end
            gWait(0.4, token)

            if attr("XmasCartOut") == true then
                setGiftStatus("Kado: memindah gerobak (simpan)...")
                local okS = gUntil(function() return hudButton("simpan") ~= nil end, 3, token)
                    and smartClick("hud", function() return (hudButton("simpan")) end,
                        function() return attr("XmasCartOut") == false end, token, 2)
                if not okS then
                    -- cadangan: tarik gerobak lewat prompt F lalu bawa ke sini
                    local prompt = cartPrompt()
                    local pp = prompt and posOf(prompt)
                    if prompt and pp then
                        setGiftStatus("Kado: menjemput gerobak...")
                        tpTo(groundAt(pp + Vector3.new(3, 0, 0)), pp, token)
                        firePrompt(prompt)
                        if gUntil(function() return attr("XmasCartAttached") == true end, 3, token) then
                            tpTo(nearPos, nil, token)
                            gWait(0.6, token)
                            releaseCart(token)
                        end
                    end
                    lastErr = "Tombol 'Simpan Gerobak' tidak berfungsi"
                    continue
                end
            end

            setGiftStatus("Kado: meletakkan gerobak di depan rumah...")
            local okL = gUntil(function() return hudButton("letakkan") ~= nil end, 3, token)
                and smartClick("hud", function() return (hudButton("letakkan")) end,
                    function() return attr("XmasCartOut") == true end, token, 2)
            if not okL then
                lastErr = "Tombol 'Letakkan Gerobak' tidak berfungsi"
                continue
            end
            gWait(0.5, token)
            -- loop berikutnya memverifikasi: terparkir, tidak menempel, dan dekat
        end
        return false, lastErr
    end

    ---------------------------------------------------------------
    -- MEJA BUNGKUS KADO
    ---------------------------------------------------------------
    local function pickerFrame()
        local sg = playerGui:FindFirstChild("XmasGiftPicker")
        local picker = sg and sg:FindFirstChild("Picker")
        -- Picker punya DUA anak bernama "Frame": yang pertama header (judul, Tas kado,
        -- tombol X), yang kedua daftar baris (UIGridLayout + Common/Uncommon/...).
        -- FindFirstChild("Frame") selalu dapat header, jadi baris tidak pernah ketemu.
        -- Ambil Frame yang benar-benar berisi baris.
        local rows = nil
        if picker then
            for _, c in ipairs(picker:GetChildren()) do
                if c:IsA("GuiObject") and (c:FindFirstChild("Common") or c:FindFirstChildOfClass("UIGridLayout")
                    or c:FindFirstChildOfClass("UIListLayout")) then
                    rows = c
                    break
                end
            end
        end
        return picker, rows or picker or sg
    end

    local function pickerOpen()
        local picker = pickerFrame()
        return picker ~= nil and visible(picker)
    end

    local function wrapPrompt()
        local f = xmasFolder()
        local meja = f and f:FindFirstChild("Meja Bungkus Kado")
        return meja and meja:FindFirstChild("WrapPrompt", true)
    end

    -- baca baris warna: makanan, isi tas, tombol +1/+5
    -- (dibuat lebih longgar: label/tombol boleh bersarang, format teks boleh
    --  "Makanan 5 · Tas 0", "Makanan: 5 | Tas: 0", atau dua label terpisah)
    local function plainText(o)
        return (string.gsub(o.Text or "", "<[^>]->", ""))
    end
    -- jumlah label judul baris ("Kado PUTIH", "Kado BIRU", ...) di dalam o
    local function kadoTitleCount(o)
        local n = 0
        for _, d in ipairs(o:GetDescendants()) do
            if d:IsA("TextLabel") and string.match(string.upper(plainText(d)), "^%s*KADO%s+%a+%s*$") then
                n += 1
            end
        end
        return n
    end

    -- baris warna: cari dari nama (rarity/warna), kalau tidak ada dari label "Kado WARNA".
    -- Dari label itu naik ke induk terbesar yang masih berisi SATU judul kado saja,
    -- supaya teks Makanan/Tas dan tombol Jual/+1/+5 di baris yang sama ikut terambil.
    local function findRow(frame, rarity)
        if not frame then return nil end
        local color = GIFT_COLOR[rarity]
        local named = frame:FindFirstChild(rarity) or frame:FindFirstChild(rarity, true)
            or (color and (frame:FindFirstChild(color, true) or frame:FindFirstChild("Kado " .. color, true)))
        if named and not named:IsA("TextLabel") then
            -- hanya dipakai kalau benar-benar baris (berisi teks Makanan), bukan ikon/warna
            for _, d in ipairs(named:GetDescendants()) do
                if d:IsA("TextLabel") and string.find(string.upper(plainText(d)), "MAKANAN", 1, true) then
                    return named
                end
            end
        end
        if not color then return nil end
        for _, d in ipairs(frame:GetDescendants()) do
            if d:IsA("TextLabel") and string.match(string.upper(plainText(d)), "^%s*KADO%s+" .. color .. "%s*$") then
                local o = d
                while o.Parent and o.Parent ~= frame.Parent and kadoTitleCount(o.Parent) <= 1 do
                    o = o.Parent
                end
                return o
            end
        end
        return nil
    end

    local function pickerRow(frame, rarity)
        local row = findRow(frame, rarity)
        if not row then return nil end
        local info = {food = nil, bag = nil}
        for _, d in ipairs(row:GetDescendants()) do
            if d:IsA("TextLabel") then
                local t = plainText(d)
                local f, b = string.match(t, "[Mm][Aa][Kk][Aa][Nn][Aa][Nn]%D*(%d+)%D+[Tt][Aa][Ss]%D*(%d+)")
                if f then
                    info.food, info.bag = tonumber(f), tonumber(b)
                else
                    local f2 = string.match(t, "[Mm][Aa][Kk][Aa][Nn][Aa][Nn]%D*(%d+)")
                    if f2 and info.food == nil then info.food = tonumber(f2) end
                    local b2 = string.match(t, "^%s*[Tt][Aa][Ss]%D*(%d+)")
                    if b2 and info.bag == nil then info.bag = tonumber(b2) end
                end
            elseif d:IsA("GuiButton") and visible(d) then
                local t = d:IsA("TextButton") and string.gsub(plainText(d), "%s+", "") or ""
                if t == "" then
                    for _, c in ipairs(d:GetDescendants()) do
                        if c:IsA("TextLabel") then
                            t = string.gsub(plainText(c), "%s+", "")
                            if t ~= "" then break end
                        end
                    end
                end
                if t == "+1" then info.plus1 = d
                elseif t == "+5" then info.plus5 = d end
            end
        end
        return info
    end

    local function pickerTotal(frame)
        -- "Tas kado: 10/60" ada di header, bukan di daftar baris: cari di seluruh Picker
        local picker = pickerFrame()
        frame = picker or frame
        if frame then
            for _, d in ipairs(frame:GetDescendants()) do
                if d:IsA("TextLabel") then
                    local n, cap = string.match(d.Text, "(%d+)%s*/%s*(%d+)")
                    if n and string.find(d.Text, "Tas", 1, true) then return tonumber(n), tonumber(cap) end
                end
            end
        end
        return bagTotal(), srv.cap
    end

    local function closePicker()
        local picker = pickerFrame()
        if not picker then return true, "sudah tertutup" end
        local xBtn
        do
            -- tombol X ada di header: cari di seluruh Picker
            for _, d in ipairs(picker:GetDescendants()) do
                if d:IsA("TextButton") and string.upper(string.gsub(d.Text, "%s+", "")) == "X" then xBtn = d break end
            end
        end
        return closeGui(pickerOpen, xBtn, picker)
    end
    X.closeGiftPicker = closePicker

    -- warna yang diminta rumah sekarang (diprioritaskan saat membungkus)
    local function requestedCounts()
        local c = {}
        for n = 1, #HOUSE_POS do
            local r = requestOf(n)
            if r then c[r] = (c[r] or 0) + 1 end
        end
        return c
    end

    -- bungkus kado sampai stok tiap warna aktif = target (batas total tas 60)
    local function wrapGifts(token)
        local backTo = getAliveRoot() and getAliveRoot().CFrame
        setGiftStatus("Kado: ke Meja Bungkus Kado...")
        if not tpTo(groundAt(MEJA_STAND), MEJA_POS, token) then return false, "Dihentikan" end

        local prompt
        if not gUntil(function() prompt = wrapPrompt() return prompt ~= nil end, 8, token) then
            return false, "Meja Bungkus Kado tidak ditemukan (map/streaming)"
        end
        local pp = posOf(prompt)
        local root = getAliveRoot()
        if pp and root and (root.Position - pp).Magnitude > prompt.MaxActivationDistance - 2 then
            tpTo(groundAt(pp + (MEJA_STAND - MEJA_POS).Unit * 5), pp, token)
        end

        local opened = false
        for _ = 1, 3 do
            if not alive(token) then break end
            firePrompt(prompt)
            if gUntil(pickerOpen, 2.5, token) then opened = true break end
        end
        if not opened then
            closePicker()
            return false, "Menu Bungkus Kado tidak terbuka"
        end
        gWait(0.5, token)

        local made, msgs = 0, {}
        local req = {}
        local okRun, err = pcall(function()
            req = requestedCounts()
            local order = {}
            for _, r in ipairs(GIFT_ORDER) do
                if X.giftCfg.colors[r] and (req[r] or 0) > 0 then table.insert(order, r) end
            end
            for _, r in ipairs(GIFT_ORDER) do
                if X.giftCfg.colors[r] and not ((req[r] or 0) > 0) then table.insert(order, r) end
            end

            for _, r in ipairs(order) do
                local target = math.max(X.giftCfg.perColor, req[r] or 0)
                local stuck = 0
                while alive(token) do
                    local _, frame = pickerFrame()
                    local row = pickerRow(frame, r)
                    if not row then
                        table.insert(msgs, "baris " .. GIFT_COLOR[r] .. " tidak ada")
                        break
                    end
                    -- catat makanan & isi tas dari menu (dipakai untuk melewati warna yang makanannya habis)
                    if row.food then srv.food[r] = row.food srv.at = os.clock() end
                    if row.bag then srv.bag[r] = row.bag end
                    if row.food == nil then
                        table.insert(msgs, "stok makanan " .. GIFT_COLOR[r] .. " tidak terbaca")
                        break
                    end
                    if (row.food or 0) <= 0 and (req[r] or 0) > 0 and (row.bag or 0) <= 0 then
                        table.insert(msgs, "makanan " .. GIFT_COLOR[r] .. " habis")
                        break
                    end
                    local total, cap = pickerTotal(frame)
                    local free = (cap or BAG_CAP_DEFAULT) - (total or 0)
                    local need = math.min(target - (row.bag or 0), row.food or 0, free)
                    if need <= 0 then
                        if free <= 0 then table.insert(msgs, "tas penuh") end
                        break
                    end
                    local useFive = need >= 5 and row.plus5 ~= nil
                    if not (row.plus5 or row.plus1) then
                        table.insert(msgs, "tombol +1/+5 " .. GIFT_COLOR[r] .. " tidak ketemu")
                        break
                    end
                    local before = bagTotal()
                    setGiftStatus(string.format("Kado: bungkus %s (%d/%d) · tas %d/%d", GIFT_COLOR[r], row.bag or 0, target, total or 0, cap or 60))
                    local getBtn = function()
                        local _, fr = pickerFrame()
                        local rw = pickerRow(fr, r)
                        return rw and ((useFive and rw.plus5) or rw.plus1)
                    end
                    if smartClick("wrap", getBtn, function() return bagTotal() ~= before end, token, 2) then
                        made += math.max(bagTotal() - before, 0)
                        stuck = 0
                        gWait(0.35, token)
                    else
                        stuck += 1
                        if stuck >= 2 then
                            table.insert(msgs, GIFT_COLOR[r] .. " tidak bertambah")
                            break
                        end
                    end
                end
                if not alive(token) then break end
            end
        end)

        local okClose, how = closePicker()
        if not okClose then toast("Menu Bungkus Kado gagal ditutup", T.warn) end
        if how ~= "klik virtual" and how ~= "sudah tertutup" then
            toast("Menu kado ditutup lewat " .. how, T.warn)
        end
        if backTo and alive(token) then
            local r = getAliveRoot()
            if r then r.CFrame = backTo end
        end
        if not okRun then return false, "Error bungkus: " .. tostring(err) end
        if not alive(token) then return false, "Dihentikan" end
        local text = "Bungkus " .. made .. " kado"
        if #msgs > 0 then text ..= " (" .. table.concat(msgs, ", ") .. ")" end
        return made > 0, text
    end

    ---------------------------------------------------------------
    -- ANTAR KE RUMAH
    ---------------------------------------------------------------
    local function housePrompt(n)
        local f = xmasFolder()
        local houses = f and f:FindFirstChild("Houses")
        local h = houses and houses:FindFirstChild("House" .. n)
        return h and h:FindFirstChild("DeliverPrompt", true)
    end

    local function houseStand(doorPos)
        local dir = Vector3.new(HOUSE_CENTER.X - doorPos.X, 0, HOUSE_CENTER.Z - doorPos.Z)
        dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.new(0, 0, 1)
        return groundAt(doorPos + dir * 5)
    end

    local function cartCount()
        local _, text = hudButton("taruh")
        local n, cap = string.match(text or "", "(%d+)%s*/%s*(%d+)")
        return tonumber(n), tonumber(cap)
    end

    local function deliverTo(n, rarity, token)
        local color = GIFT_COLOR[rarity]
        local doorPos = HOUSE_POS[n]
        local prompt = housePrompt(n)
        doorPos = (prompt and posOf(prompt)) or doorPos

        setGiftStatus(string.format("Kado: ke Rumah %d (minta %s)...", n, color))
        local stand = houseStand(doorPos)
        if not tpTo(stand, doorPos, token) then return false, "Dihentikan" end
        if not gUntil(function() prompt = housePrompt(n) return prompt ~= nil end, 8, token) then
            return false, "Rumah " .. n .. " tidak termuat"
        end
        doorPos = posOf(prompt) or doorPos
        lastHouse = n

        local okCart, cartErr = ensureCart(stand, token)
        if not okCart then return false, cartErr end

        -- pegang kado sesuai warna
        local tool = giftTool(rarity)
        if not tool then return false, "Kado " .. color .. " habis" end
        if not equipTool(tool, token) then return false, "Gagal memegang Kado " .. color end

        local inCart, cartCap = nil, nil
        if not gUntil(function()
            inCart, cartCap = cartCount()
            return inCart ~= nil
        end, 3, token) then
            return false, "Tombol 'Taruh Kado' tidak muncul (gerobak terlalu jauh?)"
        end

        if cartCap and inCart >= cartCap then
            toast("Gerobak penuh (" .. inCart .. "/" .. cartCap .. "), langsung antar", T.warn)
        else
            local before = bagTotal()
            setGiftStatus(string.format("Kado: taruh Kado %s ke gerobak (%d/%d)", color, inCart, cartCap or 6))
            local putDone = function() return bagTotal() < before end
            if not smartClick("hud", function() return (hudButton("taruh")) end, putDone, token, 2.5) then
                -- pegang ulang lalu coba sekali lagi
                equipTool(giftTool(rarity), token)
                if not smartClick("hud", function() return (hudButton("taruh")) end, putDone, token, 2.5) then
                    return false, "Kado tidak masuk gerobak"
                end
            end
            gWait(0.3, token)
        end

        -- antar: tekan E di pintu
        local delivered = tonumber(player:GetAttribute("XmasDelivered")) or 0
        setGiftStatus(string.format("Kado: antar Kado %s ke Rumah %d...", color, n))
        local root = getAliveRoot()
        if root and (root.Position - doorPos).Magnitude > prompt.MaxActivationDistance - 2 then
            tpTo(houseStand(doorPos), doorPos, token)
        end
        for _ = 1, 3 do
            firePrompt(prompt)
            if gUntil(function() return (tonumber(player:GetAttribute("XmasDelivered")) or 0) > delivered end, 3, token) then
                return true, string.format("Kado %s terantar ke Rumah %d", color, n)
            end
            if not alive(token) then return false, "Dihentikan" end
        end
        return false, "Antar ke Rumah " .. n .. " tidak berhasil"
    end

    -- rumah berikutnya: rumah terakhir dulu (permintaannya langsung berganti), lalu terdekat
    local function pickHouse(skip)
        local root = getAliveRoot()
        local best, bestScore, bestR = nil, math.huge, nil
        for n = 1, #HOUSE_POS do
            local r = requestOf(n)
            if r and not skip[n] and X.giftCfg.colors[r] and haveGift(r) then
                local score = root and (root.Position - HOUSE_POS[n]).Magnitude or n
                if n == lastHouse then score = -1 end
                if score < bestScore then best, bestScore, bestR = n, score, r end
            end
        end
        return best, bestR
    end

    local function wantedSummary()
        local parts = {}
        for n = 1, #HOUSE_POS do
            local r = requestOf(n)
            local note = ""
            if r and not X.giftCfg.colors[r] then
                note = "(off)"
            elseif r and type(srv.food[r]) == "number" and srv.food[r] <= 0 and not haveGift(r) then
                note = "(makanan habis)"
            end
            table.insert(parts, n .. ":" .. (r and GIFT_COLOR[r] or "-") .. note)
        end
        return table.concat(parts, " ")
    end

    -- apakah ada permintaan (warna aktif) yang bisa dipenuhi dengan membungkus dulu
    local function canWrapForRequests()
        for n = 1, #HOUSE_POS do
            local r = requestOf(n)
            if r and X.giftCfg.colors[r] and not haveGift(r) then
                local food = srv.food[r]
                if type(food) ~= "number" or os.clock() - srv.at > 600 or food > 0 then
                    return true
                end
            end
        end
        return false
    end

    local function waitTurn(token)
        -- jangan bentrok dengan siklus grill/cook, Machine Rod, rute, atau replay
        return gUntil(function()
            return not (X.autoCycleBusy or X.machineBusy or routeRunning or playing or recording)
        end, 600, token)
    end

    local function giftLoop(token)
        local fails, lastWrapFail = 0, -math.huge
        local skip = {}
        setGiftStatus("Kado: mulai...")
        while alive(token) do
            if not xmasFolder() then
                setGiftStatus("Kado: event kado tidak ada di map ini")
                if not gWait(5, token) then break end
            elseif not waitTurn(token) then
                if not alive(token) then break end
            else
                local n, r = pickHouse(skip)
                if n then
                    X.giftBusy = true
                    local okRun, ok, msg = pcall(deliverTo, n, r, token)
                    X.giftBusy = false
                    if not okRun then ok, msg = false, "Error: " .. tostring(ok) end
                    if not alive(token) then break end
                    if ok then
                        fails = 0
                        skip = {}
                        X.giftDone = (X.giftDone or 0) + 1
                        setGiftStatus(string.format("Kado: %s · total %d · tas %d", msg, X.giftDone, bagTotal()))
                        gWait(0.4, token)
                    else
                        fails += 1
                        skip[n] = true
                        setGiftStatus("Kado gagal: " .. tostring(msg))
                        toast("Kado: " .. tostring(msg), T.warn)
                        if fails >= 4 then
                            giftOn = false
                            setGiftStatus("Kado berhenti setelah 4 kali gagal: " .. tostring(msg))
                            toast("Auto Antar Kado berhenti: " .. tostring(msg), T.danger)
                            updateAllRows()
                            break
                        end
                        gWait(1, token)
                    end
                elseif X.giftCfg.autoWrap and canWrapForRequests() and os.clock() - lastWrapFail > 60 then
                    X.giftBusy = true
                    local okRun, ok, msg = pcall(wrapGifts, token)
                    X.giftBusy = false
                    if not okRun then ok, msg = false, "Error: " .. tostring(ok) end
                    if not alive(token) then break end
                    skip = {}
                    toast("Kado: " .. tostring(msg), ok and T.ok or T.warn)
                    if not ok then lastWrapFail = os.clock() end
                    X.giftLastWrap = tostring(msg)
                    setGiftStatus("Kado: " .. tostring(msg))
                else
                    skip = {}
                    local waitWrap = os.clock() - lastWrapFail <= 60
                    setGiftStatus("Kado: tidak ada permintaan yang bisa dipenuhi.\nPermintaan rumah " .. wantedSummary() ..
                        (waitWrap and X.giftLastWrap
                            and ("\nBungkus terakhir gagal: " .. X.giftLastWrap .. " · coba lagi "
                                .. math.ceil(60 - (os.clock() - lastWrapFail)) .. " dtk")
                            or "\n(warna mati / kado & makanannya habis). Cek lagi tiap 5 detik."))
                    if not gWait(5, token) then break end
                end
            end
        end
        X.giftBusy = false
        if X.closeGiftPicker then X.closeGiftPicker() end
    end

    ---------------------------------------------------------------
    -- FITUR (tab Event)
    ---------------------------------------------------------------
    -- alat bantu: salin struktur menu Meja Bungkus Kado (buka menunya manual dulu)
    addFeature({
        id = "giftDumpPicker", name = "Salin Struktur Menu Kado (buka menunya dulu)", page = "xmas", kind = "action", rowOrder = 96,
        key = nil,
        run = function()
            local sg = playerGui:FindFirstChild("XmasGiftPicker")
            if not sg then
                toast("Buka dulu menu Meja Bungkus Kado (tekan E di meja), lalu tekan ini", T.warn)
                return
            end
            local lines = {"ArchHub dump XmasGiftPicker · " .. os.date("%Y-%m-%d %H:%M:%S")}
            local function walk(o, depth)
                if depth > 10 or #lines > 800 then return end
                local extra = ""
                if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
                    extra = ' = "' .. (string.gsub(tostring(o.Text), "\n", " / ")) .. '"'
                end
                if o:IsA("GuiObject") and not o.Visible then extra = extra .. " [hidden]" end
                table.insert(lines, string.rep("  ", depth) .. o.Name .. " (" .. o.ClassName .. ")" .. extra)
                for _, c in ipairs(o:GetChildren()) do walk(c, depth + 1) end
            end
            walk(sg, 0)
            local out = table.concat(lines, "\n")
            local saved = type(writefile) == "function" and pcall(writefile, "ArchHub_dump_kado.txt", out)
            local clip = (type(setclipboard) == "function" and setclipboard) or (type(toclipboard) == "function" and toclipboard)
            if clip then pcall(clip, out) end
            toast("Struktur menu kado " .. (clip and "disalin" or "") .. (saved and " + ArchHub_dump_kado.txt" or ""), T.ok)
        end
    })

    addFeature({
        id = "giftAuto", name = "Auto Antar Kado ke Rumah", page = "xmas", kind = "toggle", rowOrder = 82,
        key = nil,
        get = function() return giftOn end,
        run = function()
            giftOn = not giftOn
            giftToken += 1
            if giftOn then
                if not xmasFolder() then
                    toast("Event kado tidak ditemukan di map ini", T.warn)
                end
                local token = giftToken
                task.spawn(function() giftLoop(token) end)
                toast("Auto Antar Kado: ON", T.ok)
            else
                X.giftBusy = false
                setGiftStatus("Kado: OFF")
                toast("Auto Antar Kado: OFF", T.muted)
                task.spawn(closePicker)
            end
        end
    })

    addFeature({
        id = "giftAutoWrap", name = "Bungkus Kado Otomatis Jika Habis", page = "xmas", kind = "toggle", rowOrder = 83,
        key = nil,
        get = function() return X.giftCfg.autoWrap end,
        run = function()
            X.giftCfg.autoWrap = not X.giftCfg.autoWrap
            scheduleSave()
        end
    })

    for i, r in ipairs(GIFT_ORDER) do
        addFeature({
            id = "giftColor" .. r, name = "Antar Kado " .. GIFT_COLOR[r] .. " (" .. r .. ")", page = "xmas", kind = "toggle",
            rowOrder = 84 + i,
            key = nil,
            get = function() return X.giftCfg.colors[r] == true end,
            run = function()
                X.giftCfg.colors[r] = not X.giftCfg.colors[r]
                scheduleSave()
            end
        })
    end

    addFeature({
        id = "giftWrapOnce", name = "Bungkus Kado Sekarang (1x)", page = "xmas", kind = "action", rowOrder = 93,
        key = nil,
        run = function()
            if giftOn then
                toast("Matikan Auto Antar Kado dulu", T.warn)
                return
            end
            giftOn = true
            giftToken += 1
            local token = giftToken
            task.spawn(function()
                local okRun, ok, msg = pcall(wrapGifts, token)
                if not okRun then ok, msg = false, tostring(ok) end
                giftOn = false
                giftToken += 1
                setGiftStatus("Kado: " .. tostring(msg))
                toast("Kado: " .. tostring(msg), ok and T.ok or T.warn)
                updateAllRows()
            end)
        end
    })
end)()

---------------------------------------------------------------------
-- NOTIFIKASI LUCK SERVER
-- Membaca angka "Luck server" (atribut game atau label di menu Statistik)
-- dan memberi notifikasi saat mencapai ambang (default x10.000.000).
-- Hanya membaca; tidak mengubah luck. Webhook Discord opsional (ke HP).
---------------------------------------------------------------------
;(function()
    local luckOn = false
    local luckToken = 0
    local lastValue, lastSource = nil, nil
    local notified = false

    local function setLuckStatus(text)
        if X.luckStatusLbl then X.luckStatusLbl.Text = text end
    end

    local function fmtNum(n)
        local s = tostring(math.floor(n))
        local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
        return (out:gsub("^%.", ""))
    end

    -- "x10,000,000" / "10.000.000x" / "x10M" / "10jt" -> 10000000
    local function parseLuck(text)
        if type(text) ~= "string" then return nil end
        local t = string.lower(text):gsub("<[^>]->", ""):gsub("%s", "")
        local num, suf = t:match("([%d%.,]+)([kmbt]?[a-z]*)")
        if not num then return nil end
        local digits = num:gsub("[%.,]", "")
        local v
        if suf == "" or suf == "x" then
            v = tonumber(digits)
        else
            local dec = tonumber((num:gsub(",", "."))) or tonumber(digits)
            local mult = ({k = 1e3, rb = 1e3, m = 1e6, jt = 1e6, b = 1e9, t = 1e12})[suf]
                or ({k = 1e3, m = 1e6, b = 1e9, t = 1e12})[suf:sub(1, 1)]
            v = dec and mult and dec * mult or tonumber(digits)
        end
        return v
    end

    local function readAttr(inst)
        if not inst then return nil end
        local ok, attrs = pcall(function() return inst:GetAttributes() end)
        if not ok or type(attrs) ~= "table" then return nil end
        for name, val in pairs(attrs) do
            local n = string.lower(name)
            if string.find(n, "luck", 1, true) and (string.find(n, "server", 1, true) or string.find(n, "global", 1, true)) then
                local v = type(val) == "number" and val or parseLuck(tostring(val))
                if v then return v, inst.Name .. "@" .. name end
            end
        end
        return nil
    end

    local function readFromAttributes()
        local RS = game:GetService("ReplicatedStorage")
        for _, inst in ipairs({workspace, RS, player, game:GetService("Lighting")}) do
            local v, src = readAttr(inst)
            if v then return v, src end
        end
        for _, inst in ipairs(RS:GetChildren()) do
            if inst:IsA("Folder") or inst:IsA("Configuration") then
                local v, src = readAttr(inst)
                if v then return v, src end
            end
            if inst:IsA("ValueBase") then
                local n = string.lower(inst.Name)
                if string.find(n, "luck", 1, true) and string.find(n, "server", 1, true) then
                    local v = tonumber(inst.Value) or parseLuck(tostring(inst.Value))
                    if v then return v, inst.Name end
                end
            end
        end
        return nil
    end

    -- label "Luck server" di menu Statistik; nilai = label lain di kartu yang sama.
    -- Bisa ada beberapa label "Luck server" (HUD lain / template tersembunyi), jadi semua
    -- kandidat dikumpulkan lalu dipilih: yang terlihat > teks berawalan "x" > angka terbesar.

    local function isShown(obj)
        local o = obj
        while o and o ~= game do
            if o:IsA("GuiObject") and not o.Visible then return false end
            if o:IsA("LayerCollector") then return o.Enabled end
            o = o.Parent
        end
        return true
    end

    local function fullPath(o)
        local ok, n = pcall(function() return o:GetFullName() end)
        return ok and n or tostring(o)
    end

    local function collectGui()
        local list = {}
        local pg = player:FindFirstChild("PlayerGui")
        if not pg then return list end
        for _, d in ipairs(pg:GetDescendants()) do
            if d:IsA("TextLabel") and not d:IsDescendantOf(gui) then
                local txt = string.lower(d.Text or "")
                if txt:find("luck server", 1, true) or txt:find("server luck", 1, true) then
                    local card = d.Parent
                    local found = nil
                    local function better(a, b)
                        if not b then return true end
                        if a.shown ~= b.shown then return a.shown end
                        if a.xPrefix ~= b.xPrefix then return a.xPrefix end
                        return a.value > b.value
                    end
                    for _ = 1, 2 do
                        if not card or found then break end
                        for _, c in ipairs(card:GetDescendants()) do
                            if c ~= d and (c:IsA("TextLabel") or c:IsA("TextBox")) then
                                local t = c.Text or ""
                                local v = parseLuck(t)
                                if v and v >= 1 then
                                    local cand = {label = d, valueLbl = c, value = v, text = t,
                                        shown = isShown(c),
                                        xPrefix = string.match(string.lower(t), "^%s*x%s*%d") ~= nil}
                                    if better(cand, found) then found = cand end
                                end
                            end
                        end
                        card = card.Parent
                    end
                    if found then table.insert(list, found) end
                end
            end
        end
        return list
    end
    X.luckCollectGui = collectGui

    local function findPath(root, ...)
        local o = root
        for _, n in ipairs({...}) do
            o = o and o:FindFirstChild(n)
        end
        return o
    end

    -- sumber pasti (hasil scan): menu Statistik & Luck Generator. Toko item luck diabaikan.
    local function readFromGui()
        local pg = player:FindFirstChild("PlayerGui")
        if not pg then return nil end
        local statVal = findPath(pg, "UnifiedMenu", "MainFrame", "StatistikPage", "LuckGrid", "ServerBonus", "Value")
        local statV = statVal and statVal:IsA("GuiObject") and parseLuck(statVal.Text)
        if statV and isShown(statVal) then return statV, "menu Statistik" end

        local multLbl = findPath(pg, "LuckGeneratorGui", "MainFrame", "StatusFrame", "MultiplierLabel")
        if multLbl and multLbl:IsA("GuiObject") then
            local t = string.lower(multLbl.Text or "")
            local after = t:match("x%s*([%d%.,]+[kmbt]?[a-z]*)")
            local v = after and parseLuck(after)
            if v then return v, "Luck Generator" end
            if not t:find("%d") then return 1, "Luck Generator (tidak aktif)" end
        end

        if statV then return statV, "menu Statistik (terakhir dibuka)" end

        -- cadangan umum: hanya label yang sedang terlihat, bukan di toko
        for _, c in ipairs(collectGui()) do
            if c.shown and not fullPath(c.label):find("Shop", 1, true) then
                return c.value, "label: " .. c.label.Name
            end
        end
        return nil
    end

    local function readLuck()
        local ok, v, src = pcall(readFromAttributes)
        if ok and v then return v, src end
        ok, v, src = pcall(readFromGui)
        if ok and v then return v, src end
        return nil
    end

    local function httpRequest(opts)
        local fn = (syn and syn.request) or (http and http.request) or http_request or request or (fluxus and fluxus.request)
        if type(fn) ~= "function" then return false, "executor tidak punya fungsi request" end
        local ok, res = pcall(fn, opts)
        if not ok then return false, tostring(res) end
        local code = type(res) == "table" and (res.StatusCode or res.Status) or 0
        return (tonumber(code) or 0) < 300, "HTTP " .. tostring(code)
    end

    local function sendNotif(title, text)
        pcall(function()
            game:GetService("StarterGui"):SetCore("SendNotification", {
                Title = title, Text = text, Duration = 15
            })
        end)
        pcall(function()
            local s = Instance.new("Sound")
            s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
            s.Volume = 1
            s.Parent = gui
            s:Play()
            task.delay(3, function() pcall(function() s:Destroy() end) end)
        end)
        toast(title .. " · " .. text, T.ok)
        local url = X.luckCfg.webhook or ""
        if url ~= "" then
            task.spawn(function()
                local body = HttpService:JSONEncode({
                    content = string.format("**%s**\n%s\nServer JobId: `%s`", title, text, tostring(game.JobId))
                })
                local ok, msg = httpRequest({
                    Url = url, Method = "POST",
                    Headers = {["Content-Type"] = "application/json"},
                    Body = body
                })
                if not ok then toast("Webhook gagal: " .. tostring(msg), T.warn) end
            end)
        end
    end
    X.luckSendNotif = sendNotif

    -- Combo: Auto Teleport Event Amethyst ikut luck server
    local belowCount = 0
    local function linkEvent(v, thr)
        if not X.luckCfg.linkEvent then return nil end
        local def = featureById["eventTeleport"]
        if not def then return nil end
        local on = def.get()
        if v >= thr then
            belowCount = 0
            if not on then
                def.run()
                updateAllRows()
                if def.get() then
                    toast("Luck x" .. fmtNum(v) .. " -> Auto Teleport Event: ON", T.ok)
                    return "Auto Event dinyalakan"
                end
                return "Auto Event gagal dinyalakan (cek map/Spot Event)"
            end
            return "Auto Event ON"
        else
            belowCount += 1
            -- dimatikan setelah 2x cek berturut-turut di bawah ambang (hindari salah baca sesaat)
            if on and belowCount >= 2 then
                if X.eventReturnHome then
                    local r, why = X.eventReturnHome()
                    if r == "busy" then
                        return "Luck turun · menunggu (" .. tostring(why) .. ") sebelum pulang"
                    end
                end
                def.run()
                updateAllRows()
                toast("Luck turun ke x" .. fmtNum(v) .. " -> Auto Teleport Event: OFF", T.muted)
                return "Auto Event dimatikan, karakter dipulangkan"
            end
            return on and "Auto Event ON (cek ulang sebelum dimatikan)" or "Auto Event OFF"
        end
    end

    local function loopActive() return luckOn or X.luckCfg.linkEvent end
    local loopRunning = false

    local function luckLoop(token)
        loopRunning = true
        while loopActive() and token == luckToken and gui.Parent do
            local v, src = readLuck()
            if v then
                lastValue, lastSource = v, src
                local thr = X.luckCfg.threshold
                local okL, linkMsg = pcall(linkEvent, v, thr)
                local tail = (okL and linkMsg) and ("\n" .. linkMsg) or ""
                if v >= thr then
                    if luckOn and not notified then
                        notified = true
                        sendNotif("LUCK SERVER x" .. fmtNum(v), "Sudah mencapai ambang x" .. fmtNum(thr) .. ". Ayo mancing!")
                    end
                    setLuckStatus(string.format("Luck server: x%s (>= x%s)%s · sumber: %s%s", fmtNum(v), fmtNum(thr),
                        luckOn and " · notif terkirim" or "", tostring(src), tail))
                else
                    notified = false
                    setLuckStatus(string.format("Luck server: x%s · menunggu x%s · sumber: %s%s", fmtNum(v), fmtNum(thr), tostring(src), tail))
                end
            else
                setLuckStatus("Luck server: belum terbaca. Buka menu Pengaturan -> Statistik sekali supaya angkanya bisa dibaca.")
            end
            local waitT = X.luckCfg.interval
            local t0 = os.clock()
            while os.clock() - t0 < waitT and loopActive() and token == luckToken do task.wait(0.5) end
        end
        if token == luckToken then loopRunning = false end
    end

    local function ensureLoop()
        if loopActive() and not loopRunning then
            luckToken += 1
            local token = luckToken
            task.spawn(function() luckLoop(token) end)
        end
    end

    addFeature({
        id = "luckNotif", name = "Notifikasi Luck Server", page = "notif", kind = "toggle", rowOrder = 102,
        key = nil,
        get = function() return luckOn end,
        run = function()
            luckOn = not luckOn
            X.luckCfg.enabled = luckOn
            if luckOn then
                notified = false
                ensureLoop()
                toast("Notifikasi Luck Server: ON", T.ok)
            else
                if not loopActive() then setLuckStatus("Luck server: OFF") end
                toast("Notifikasi Luck Server: OFF", T.muted)
            end
            scheduleSave()
        end
    })

    addFeature({
        id = "luckLinkEvent", name = "Auto Event Amethyst Ikut Luck Server", page = "notif", kind = "toggle", rowOrder = 108,
        key = nil,
        get = function() return X.luckCfg.linkEvent end,
        run = function()
            X.luckCfg.linkEvent = not X.luckCfg.linkEvent
            belowCount = 0
            if X.luckCfg.linkEvent then
                ensureLoop()
                toast("Combo ON: Auto Event menyala saat luck >= ambang, mati saat di bawah", T.ok)
            else
                if not loopActive() then setLuckStatus("Luck server: OFF") end
                toast("Combo luck -> Auto Event: OFF (Auto Event dibiarkan seperti sekarang)", T.muted)
            end
            scheduleSave()
        end
    })

    addFeature({
        id = "luckScan", name = "Scan Sumber Luck (salin hasil)", page = "notif", kind = "action", rowOrder = 107,
        key = nil,
        run = function()
            local lines = {"ArchHub scan luck server"}
            local okA, v, src = pcall(readFromAttributes)
            table.insert(lines, "Atribut: " .. (okA and v and (tostring(v) .. " @ " .. tostring(src)) or "tidak ada"))
            local okG, list = pcall(collectGui)
            list = okG and list or {}
            for i, c in ipairs(list) do
                table.insert(lines, string.format("%d) %s | terlihat=%s | label=%s | nilai=%s",
                    i, tostring(c.text), tostring(c.shown), fullPath(c.label), fullPath(c.valueLbl)))
            end
            pcall(function()
                local m = player.PlayerGui.LuckGeneratorGui.MainFrame.StatusFrame.MultiplierLabel
                table.insert(lines, "MultiplierLabel: " .. tostring(m.Text))
            end)
            local okR, rv, rs = pcall(readLuck)
            table.insert(lines, "Dipakai: " .. (okR and rv and (tostring(rv) .. " dari " .. tostring(rs)) or "tidak terbaca"))
            local out = table.concat(lines, "\n")
            local clip = (type(setclipboard) == "function" and setclipboard) or (type(toclipboard) == "function" and toclipboard)
            if clip then pcall(clip, out) end
            toast(string.format("%d kandidat label luck%s", #list, clip and " · hasil disalin" or ""), T.accent)
        end
    })

    addFeature({
        id = "luckNotifTest", name = "Tes Notifikasi (+ webhook)", page = "notif", kind = "action", rowOrder = 105,
        key = nil,
        run = function()
            local v = readLuck()
            sendNotif("TES ArchHub", v and ("Luck server sekarang x" .. fmtNum(v)) or "Luck server belum terbaca")
        end
    })

    -- nyalakan lagi otomatis kalau terakhir disimpan ON
    task.defer(function()
        task.wait(2)
        if X.luckCfg.enabled and not luckOn then
            luckOn = true
            updateAllRows()
        end
        ensureLoop()
    end)
end)()

---------------------------------------------------------------------
-- AUTO PASANG PET PER LOKASI
-- Alur sama seperti manual: pegang tool pet -> popup PET.MenuFrame muncul ->
-- tekan Equip / Unequip -> tutup popup. Pet terpasang dibaca dari atribut
-- FollowPetTool / FollowPetTool2 (maks 2). Tidak memanggil RemoteEvent sendiri.
---------------------------------------------------------------------
;(function()
    local petOn = false
    local petToken = 0
    local lastApplied = nil       -- kunci lokasi yang presetnya sudah terpasang
    local LOC_LABEL = {amethyst = "Gua Event Amethyst", natal = "Pulau Natal", other = "Lokasi lain"}
    local NATAL_ANCHOR = Vector3.new(-8800, 2235, 23250)

    local function setPetStatus(text)
        if X.petStatusLbl then X.petStatusLbl.Text = text end
    end

    local function pWait(sec, token)
        local t0 = os.clock()
        while os.clock() - t0 < sec do
            if token and token ~= petToken then return false end
            task.wait(0.05)
        end
        return true
    end

    local function pUntil(cond, timeout, token)
        local t0 = os.clock()
        while os.clock() - t0 < timeout do
            if token and token ~= petToken then return false end
            local ok, r = pcall(cond)
            if ok and r then return true end
            task.wait(0.05)
        end
        return false
    end

    ---------------------------------------------------------------
    -- LOKASI
    ---------------------------------------------------------------
    local areaParts, areaScanAt = {}, 0
    local function refreshAreas()
        if os.clock() - areaScanAt < 30 and #areaParts > 0 then return end
        areaScanAt = os.clock()
        areaParts = {}
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("BasePart") and string.sub(d.Name, 1, 5) == "Area " then
                table.insert(areaParts, d)
            end
        end
    end

    local function zoneNameAt(pos)
        refreshAreas()
        local best, bestVol = nil, math.huge
        for _, p in ipairs(areaParts) do
            if p.Parent then
                local rel = p.CFrame:PointToObjectSpace(pos)
                local s = p.Size
                if math.abs(rel.X) <= s.X / 2 and math.abs(rel.Z) <= s.Z / 2
                    and rel.Y >= -s.Y / 2 - 60 and rel.Y <= s.Y / 2 + 250 then
                    local vol = s.X * s.Z
                    if vol < bestVol then best, bestVol = string.sub(p.Name, 6), vol end
                end
            end
        end
        return best
    end

    local function classify(text)
        local t = string.lower(text or "")
        if t:find("amethyst", 1, true) or t:find("azure", 1, true) or t:find("gua", 1, true) or t:find("cave", 1, true) then
            return "amethyst"
        end
        if t:find("natal", 1, true) or t:find("christmas", 1, true) or t:find("xmas", 1, true)
            or t:find("frost", 1, true) or t:find("salju", 1, true) then
            return "natal"
        end
        return nil
    end

    -- mengembalikan kunci preset + teks lokasi untuk status
    local function detectLocation()
        local root = getAliveRoot()
        if not root then return nil end
        local pos = root.Position
        local ev = autoSpots.event
        if ev and (pos - ev.Position).Magnitude <= 150 then
            return "amethyst", "Gua Event (dekat Spot Event)"
        end
        local zone = zoneNameAt(pos)
        local key = zone and classify(zone)
        if key then return key, "Area " .. zone end
        if (pos - NATAL_ANCHOR).Magnitude <= 500 then
            return "natal", "Pulau Natal (jarak)"
        end
        return "other", zone and ("Area " .. zone) or "di luar area yang dikenal"
    end
    X.petDetectLocation = detectLocation

    ---------------------------------------------------------------
    -- PET
    ---------------------------------------------------------------
    local function parseList(text)
        local list = {}
        for part in string.gmatch(text or "", "[^,;/+]+") do
            local name = part:gsub("^%s+", ""):gsub("%s+$", "")
            if name ~= "" and #list < 2 then table.insert(list, name) end
        end
        return list
    end

    -- nama dibandingkan tanpa huruf besar/kecil, spasi, dan simbol ("Baby Azure" = "baby_azure")
    local function normName(n)
        return (string.lower(tostring(n or "")):gsub("[^%w]", ""))
    end

    -- pet terpasang dibaca dari 2 sumber:
    --  1) model di karakter "<Nama>_Pundak" / "<Nama>_Pundak2" (pet jalan DAN pet pundak)
    --  2) atribut FollowPetTool / FollowPetTool2 (hanya pet jalan; pet pundak seperti
    --     Baby Azure tidak menulis atribut ini -> dulu dianggap belum terpasang -> looping)
    local function equippedPets()
        local list, seen = {}, {}
        local function add(n)
            local k = normName(n)
            if k ~= "" and not seen[k] then seen[k] = true table.insert(list, n) end
        end
        local ch = player.Character
        if ch then
            for _, m in ipairs(ch:GetChildren()) do
                if m:IsA("Model") then
                    local base = string.match(m.Name, "^(.-)_Pundak%d*$")
                    if base and base ~= "" then add(base) end
                end
            end
        end
        for _, a in ipairs({"FollowPetTool", "FollowPetTool2"}) do
            local v = player:GetAttribute(a)
            if type(v) == "string" and v ~= "" then add(v) end
        end
        return list
    end

    local function isEquipped(name)
        local key = normName(name)
        for _, v in ipairs(equippedPets()) do
            if normName(v) == key then return true end
        end
        return false
    end

    local function sameSet(a, b)
        if #a ~= #b then return false end
        local seen = {}
        for _, v in ipairs(a) do seen[normName(v)] = (seen[normName(v)] or 0) + 1 end
        for _, v in ipairs(b) do
            local k = normName(v)
            if not seen[k] or seen[k] == 0 then return false end
            seen[k] -= 1
        end
        return true
    end

    local function ownedPets()
        local names = {}
        local bp = player:FindFirstChildOfClass("Backpack")
        for _, holder in ipairs({bp, player.Character}) do
            if holder then
                for _, t in ipairs(holder:GetChildren()) do
                    if t:IsA("Tool") and t:GetAttribute("IsPet") == true then table.insert(names, t.Name) end
                end
            end
        end
        table.sort(names)
        return names
    end
    X.petOwnedList = ownedPets

    local function findPetTool(name)
        local key = normName(name)
        local bp = player:FindFirstChildOfClass("Backpack")
        for _, holder in ipairs({player.Character, bp}) do
            if holder then
                for _, t in ipairs(holder:GetChildren()) do
                    if t:IsA("Tool") and normName(t.Name) == key then return t end
                end
            end
        end
        return nil
    end
    X.petNormName = normName
    -- pet bahu/pundak = tool pet tanpa atribut FollowPet (mis. Baby Azure); nil kalau tidak ada di tas
    X.petIsShoulder = function(name)
        local t = findPetTool(name)
        if not t then return nil end
        return t:GetAttribute("FollowPet") == nil
    end

    local function menuFrame()
        local pg = player:FindFirstChild("PlayerGui")
        local sg = pg and pg:FindFirstChild("PET")
        local mf = sg and sg:FindFirstChild("MenuFrame")
        if mf and mf:IsA("GuiObject") and mf.Visible and (not sg:IsA("LayerCollector") or sg.Enabled) then
            return mf
        end
        return nil
    end

    local function menuTitle()
        local mf = menuFrame()
        local h = mf and mf:FindFirstChild("Header")
        local t = h and h:FindFirstChild("Title")
        return t and t:IsA("TextLabel") and t.Text or nil
    end

    local function equipButton()
        local mf = menuFrame()
        local bc = mf and mf:FindFirstChild("ButtonContainer")
        local b = bc and bc:FindFirstChild("EquipButton")
        if b and b:IsA("GuiButton") and b.Visible then return b end
        return nil
    end

    local function closeButton()
        local mf = menuFrame()
        local h = mf and mf:FindFirstChild("Header")
        local b = h and h:FindFirstChild("CloseButton")
        if b and b:IsA("GuiButton") then return b end
        return nil
    end

    local function clickUntil(getBtn, done, token, kind, timeout)
        if not X.robustClick then return done() end
        local ok = X.robustClick(kind or "petBtn", getBtn, done, function() return token == petToken end, timeout or 1.8)
        return ok
    end

    local function closeMenu(token)
        if not menuFrame() then return true end
        -- tombol tutup: klik virtual saja (memanggil koneksi tutup bisa bikin menu macet)
        for _ = 1, 2 do
            local b = closeButton()
            if b and X.uiClick then pcall(X.uiClick, b, true) end
            if pUntil(function() return menuFrame() == nil end, 0.8, token) then return true end
        end
        if clickUntil(closeButton, function() return menuFrame() == nil end, token, "petClose", 0.8) then return true end
        pcall(function() player.PlayerGui.PET.MenuFrame.Visible = false end)
        return menuFrame() == nil
    end

    -- pegang tool pet -> popup -> tekan tombol sampai status sesuai wantOn
    local function setPet(name, wantOn, token)
        if isEquipped(name) == wantOn then return true end
        local hum = getHumanoid()
        local tool = findPetTool(name)
        if not hum then return false, "karakter belum siap" end
        if not tool then return false, "pet '" .. name .. "' tidak ada di tas" end
        for attempt = 1, 3 do
            if token ~= petToken then return false, "dihentikan" end
            closeMenu(token)
            pcall(function() hum:UnequipTools() end)
            pWait(0.2, token)
            pcall(function() hum:EquipTool(tool) end)
            local shown = pUntil(function()
                local t = menuTitle()
                if t == nil or equipButton() == nil then return false end
                local a, b = normName(t), normName(name)
                return a == b or (a ~= "" and (string.find(a, b, 1, true) or string.find(b, a, 1, true))) ~= nil
            end, 3, token)
            if shown then
                local want = wantOn and "equip" or "unequip"
                pUntil(function()
                    local b = equipButton()
                    return b and b:IsA("TextButton") and string.lower(b.Text) == want
                end, 1, token)
                -- tunggu animasi popup selesai supaya klik tidak meleset
                pWait(0.35, token)
                -- sukses = atribut pet berubah ATAU teks tombol berbalik (atribut kadang telat)
                local wantText = wantOn and "unequip" or "equip"
                local okClick = clickUntil(equipButton, function()
                    if isEquipped(name) == wantOn then return true end
                    local b = equipButton()
                    return b ~= nil and b:IsA("TextButton") and string.lower(b.Text) == wantText
                end, token, "petEquip", 3.5)
                if okClick and pUntil(function() return isEquipped(name) == wantOn end, 3, token) then
                    closeMenu(token)
                    return true
                end
            end
            pWait(0.4 * attempt, token)
        end
        closeMenu(token)
        local eqF = equippedPets()
        local hint = (wantOn and #eqF > 0) and (" (sudah terpasang " .. table.concat(eqF, " + ")
            .. "; kombinasi ini mungkin tidak diizinkan game)") or ""
        return isEquipped(name) == wantOn, "tombol " .. (wantOn and "Equip" or "Unequip") .. " tidak berhasil untuk " .. name .. hint
    end

    -- tombol Auto memancing milik game: FishingGui.AutoButton (label anak "Text": "Auto: ON/OFF")
    local function autoRodButton()
        local pg = player:FindFirstChild("PlayerGui")
        local fg = pg and pg:FindFirstChild("FishingGui")
        local b = fg and fg:FindFirstChild("AutoButton")
        if b and b:IsA("GuiButton") and b.Visible and (not fg:IsA("LayerCollector") or fg.Enabled) then
            return b
        end
        return nil
    end

    local function autoRodState()
        local b = autoRodButton()
        if not b then return nil end
        local lbl = b:FindFirstChild("Text")
        local t = string.lower((lbl and lbl:IsA("TextLabel") and lbl.Text) or (b:IsA("TextButton") and b.Text) or "")
        if t:find("on", 1, true) and not t:find("off", 1, true) then return true end
        if t:find("off", 1, true) then return false end
        return nil
    end
    X.autoRodState = autoRodState

    -- dipanggil sesudah rod dipegang lagi; nyalakan Auto kalau masih OFF
    local function ensureAutoRod(token)
        if not pUntil(function() return autoRodState() ~= nil end, 3, token) then
            return "tombol Auto rod tidak muncul (rod tidak dipegang?)"
        end
        if autoRodState() == true then return "Auto rod ON" end
        pWait(0.3, token)
        if clickUntil(autoRodButton, function() return autoRodState() == true end, token, "autoRod") then
            return "Auto rod dinyalakan"
        end
        return "gagal menyalakan Auto rod"
    end
    -- dipakai modul lain (mis. sesudah siklus grill/cook): nyalakan Auto rod game
    X.ensureAutoRod = function() return ensureAutoRod(petToken) end
    -- matikan tombol Auto rod game (dipakai sebelum siklus grill/cook)
    X.setAutoRodOff = function()
        local token = petToken
        if autoRodState() ~= true then return "Auto rod sudah OFF" end
        if clickUntil(autoRodButton, function() return autoRodState() ~= true end, token, "autoRod") then
            return "Auto rod dimatikan"
        end
        return "gagal mematikan Auto rod"
    end

    local function applyPreset(key, token)
        local target = parseList(X.petCfg.presets[key] or "")
        if #target == 0 then return true, "preset kosong, pet tidak diubah" end
        for _, n in ipairs(target) do
            if not findPetTool(n) then return false, "pet '" .. n .. "' tidak ada di tas (cek ejaan)" end
        end
        local current = equippedPets()
        if sameSet(current, target) then return true, "sudah terpasang" end

        X.petBusy = true
        local hum = getHumanoid()
        local held = player.Character and player.Character:FindFirstChildOfClass("Tool")
        if held and held:GetAttribute("IsPet") == true then held = nil end

        local ok, msg = true, nil
        local function inList(list, n)
            local low = string.lower(n)
            for _, v in ipairs(list) do if string.lower(v) == low then return true end end
            return false
        end
        -- 1) lepas hanya pet yang TIDAK ada di preset (preset 1 pet: pet lain dilepas,
        --    pet preset yang sudah terpasang dibiarkan)
        for _, n in ipairs(current) do
            if not inList(target, n) then
                local okU, m = setPet(n, false, token)
                if not okU then ok, msg = false, m break end
            end
        end
        -- 2) pasang pet preset yang belum terpasang. Pet pundak (tool tanpa atribut FollowPet,
        --    mis. Baby Azure) dipasang lebih dulu, baru pet jalan.
        local order = {}
        for _, n in ipairs(target) do
            local t = findPetTool(n)
            local shoulder = t ~= nil and t:GetAttribute("FollowPet") == nil
            table.insert(order, shoulder and 1 or #order + 1, n)
        end
        local function equipMissing()
            for _, n in ipairs(order) do
                if not isEquipped(n) then
                    local okE, m = setPet(n, true, token)
                    if not okE then return false, m end
                end
            end
            return true
        end
        if ok then ok, msg = equipMissing() end
        -- 3) cadangan: kalau masih gagal, lepas semua pet lalu pasang ulang dari awal
        if not ok and token == petToken then
            ok, msg = true, nil
            for _, n in ipairs(equippedPets()) do
                local okU, m = setPet(n, false, token)
                if not okU then ok, msg = false, m break end
            end
            if ok then ok, msg = equipMissing() end
        end
        if ok and not sameSet(equippedPets(), target) then
            pUntil(function() return sameSet(equippedPets(), target) end, 2, token)
        end
        -- hanya dianggap berhasil kalau pet yang terpasang benar-benar sama dengan preset;
        -- kalau tidak, loop masuk jeda 60 dtk (bukan mengulang terus sampai tidak bisa mancing)
        if ok and not sameSet(equippedPets(), target) then
            local eqNow = equippedPets()
            ok, msg = false, "terpasang " .. (#eqNow > 0 and table.concat(eqNow, " + ") or "tidak ada")
                .. ", preset " .. table.concat(target, " + ")
                .. (#target >= 2 and " · game mungkin tidak mengizinkan 2 pet ini dipakai bersamaan (pet pundak menggeser pet lain)" or " (nama beda?)")
        end
        closeMenu(token)
        pcall(function() if hum then hum:UnequipTools() end end)
        local autoMsg = nil
        if held and held.Parent and hum then
            task.wait(0.15)
            pcall(function() hum:EquipTool(held) end)
            if X.petCfg.autoRod then
                autoMsg = ensureAutoRod(token)
            end
        end
        X.petBusy = false
        if ok and autoMsg then
            return true, "terpasang: " .. table.concat(target, " + ") .. " · " .. autoMsg
        end
        if ok then return true, "terpasang: " .. table.concat(target, " + ") end
        return false, msg or "gagal"
    end

    local function busyReason()
        if recording then return "sedang merekam" end
        if playing then return "replay berjalan" end
        if X.autoCycleBusy then return "siklus grill/cook" end
        if X.machineBusy then return "Machine Rod" end
        if X.giftBusy then return "antar kado" end
        if X.petBusy then return "pet sedang diganti" end
        return nil
    end

    local function petLoop(token)
        local lastKey, sameCount = nil, 0
        local failAt = {}
        while petOn and token == petToken and gui.Parent do
            local key, where = detectLocation()
            if key then
                if key == lastKey then sameCount += 1 else lastKey, sameCount = key, 1 end
                local eq = equippedPets()
                local eqText = #eq > 0 and table.concat(eq, " + ") or "tidak ada"
                if sameCount >= 2 then
                    local target = parseList(X.petCfg.presets[key] or "")
                    local busy = busyReason()
                    if #target == 0 or sameSet(eq, target) then
                        lastApplied = key
                        setPetStatus(string.format("Lokasi: %s (%s)\nPet: %s", LOC_LABEL[key], where, eqText))
                    elseif busy then
                        setPetStatus(string.format("Lokasi: %s · ditunda (%s)\nPet: %s", LOC_LABEL[key], busy, eqText))
                    elseif failAt[key] and os.clock() - failAt[key] < 60 then
                        setPetStatus(string.format("Lokasi: %s · gagal, coba lagi %ds\nPet: %s", LOC_LABEL[key], math.ceil(60 - (os.clock() - failAt[key])), eqText))
                    else
                        setPetStatus(string.format("Lokasi: %s · memasang %s...", LOC_LABEL[key], table.concat(target, " + ")))
                        local okRun, ok, msg = pcall(applyPreset, key, token)
                        if not okRun then ok, msg = false, tostring(ok) X.petBusy = false end
                        if token ~= petToken then break end
                        if ok then
                            lastApplied = key
                            failAt[key] = nil
                            toast("Pet " .. LOC_LABEL[key] .. ": " .. tostring(msg), T.ok)
                        else
                            failAt[key] = os.clock()
                            toast("Pet: " .. tostring(msg), T.warn)
                        end
                        local eq2 = equippedPets()
                        setPetStatus(string.format("Lokasi: %s · %s\nPet: %s", LOC_LABEL[key], tostring(msg), #eq2 > 0 and table.concat(eq2, " + ") or "tidak ada"))
                    end
                else
                    setPetStatus(string.format("Lokasi: %s (%s) · memastikan...\nPet: %s", LOC_LABEL[key], where, eqText))
                end
            else
                setPetStatus("Lokasi: karakter belum siap")
            end
            pWait(1.5, token)
        end
    end

    local function startPet()
        petOn = true
        petToken += 1
        lastApplied = nil
        local token = petToken
        task.spawn(function() petLoop(token) end)
    end

    addFeature({
        id = "petAuto", name = "Auto Pasang Pet per Lokasi", page = "pet", kind = "toggle", rowOrder = 2,
        key = nil,
        get = function() return petOn end,
        run = function()
            if petOn then
                petOn = false
                petToken += 1
                X.petBusy = false
                setPetStatus("Auto Pet: OFF")
                toast("Auto Pet: OFF", T.muted)
            else
                startPet()
                toast("Auto Pet: ON", T.ok)
            end
            X.petCfg.enabled = petOn
            scheduleSave()
        end
    })

    addFeature({
        id = "petAutoRod", name = "Nyalakan Auto Rod Sesudah Ganti Pet", page = "pet", kind = "toggle", rowOrder = 3,
        key = nil,
        get = function() return X.petCfg.autoRod end,
        run = function()
            X.petCfg.autoRod = not X.petCfg.autoRod
            scheduleSave()
        end
    })

    addFeature({
        id = "petApplyNow", name = "Pasang Pet Lokasi Ini Sekarang", page = "pet", kind = "action", rowOrder = 7,
        key = nil,
        run = function()
            if X.petBusy then toast("Pet sedang diganti", T.warn) return end
            task.spawn(function()
                local key, where = detectLocation()
                if not key then toast("Karakter belum siap", T.warn) return end
                local wasOn = petOn
                if not wasOn then petToken += 1 end
                local token = petToken
                local okRun, ok, msg = pcall(applyPreset, key, token)
                if not okRun then ok, msg = false, tostring(ok) X.petBusy = false end
                toast(LOC_LABEL[key] .. " (" .. where .. "): " .. tostring(msg), ok and T.ok or T.warn)
                if not petOn then
                    local eq = equippedPets()
                    setPetStatus(string.format("Lokasi: %s · %s\nPet: %s", LOC_LABEL[key], tostring(msg), #eq > 0 and table.concat(eq, " + ") or "tidak ada"))
                end
            end)
        end
    })

    addFeature({
        id = "petWhere", name = "Cek Lokasi & Daftar Pet", page = "pet", kind = "action", rowOrder = 8,
        key = nil,
        run = function()
            local key, where = detectLocation()
            local owned = ownedPets()
            local eq = equippedPets()
            local text = string.format("Lokasi: %s (%s) · Terpasang: %s",
                key and LOC_LABEL[key] or "?", tostring(where), #eq > 0 and table.concat(eq, " + ") or "tidak ada")
            toast(text, T.accent)
            if X.petListLbl then
                X.petListLbl.Text = "Pet di tas: " .. (#owned > 0 and table.concat(owned, ", ") or "(tidak ada)")
            end
            if X.petCardsRefresh then X.petCardsRefresh(true) end
        end
    })

    task.defer(function()
        task.wait(2.5)
        if X.petCfg.enabled and not petOn then
            startPet()
            updateAllRows()
        end
    end)
end)()

---------------------------------------------------------------------
-- FAVORITE IKAN (tas -> tab Ikan)
-- Membaca kartu ikan milik game (FishContent.FishCard.Face: FishName, FishWeight,
-- FishMutation, RarityPill.FishRarity, FavoriteButton ☆/⭐). Favorite / Unfavorite
-- dilakukan dengan menekan tombol bintang di kartu, sama seperti manual.
-- Saring tampilan & "favorit di atas" hanya mengubah tampilan di layarmu.
---------------------------------------------------------------------
;(function()
    local favToken = 0
    local favRunning = false

    local function setFishStatus(text)
        if X.fishStatusLbl then X.fishStatusLbl.Text = text end
    end

    local function fWait(sec, token)
        local t0 = os.clock()
        while os.clock() - t0 < sec do
            if token and token ~= favToken then return false end
            task.wait(0.05)
        end
        return true
    end

    local function fUntil(cond, timeout, token)
        local t0 = os.clock()
        while os.clock() - t0 < timeout do
            if token and token ~= favToken then return false end
            local ok, r = pcall(cond)
            if ok and r then return true end
            task.wait(0.05)
        end
        return false
    end

    local function shown(o)
        while o and o ~= game do
            if o:IsA("GuiObject") and not o.Visible then return false end
            if o:IsA("LayerCollector") then return o.Enabled end
            o = o.Parent
        end
        return o ~= nil
    end

    local function invFrame()
        local pg = player:FindFirstChild("PlayerGui")
        local g = pg and pg:FindFirstChild("CustomInventoryGui")
        return g and g:FindFirstChild("MainInventoryFrame"), g
    end

    local function fishContent()
        local mf = invFrame()
        local cf = mf and mf:FindFirstChild("ContentFrame")
        return cf and cf:FindFirstChild("FishContent")
    end

    local function fishTabOpen()
        local fc = fishContent()
        return fc ~= nil and shown(fc)
    end

    local function openFishTab(token)
        if fishTabOpen() then return true end
        local mf, g = invFrame()
        if not g then return false end
        if not (mf and shown(mf)) then
            local hb = g:FindFirstChild("HotbarFrame")
            local bag = hb and hb:FindFirstChild("BagButton")
            if bag then
                X.robustClick("bagOpen", function() return bag end,
                    function() local m = invFrame() return m ~= nil and shown(m) end,
                    function() return token == favToken end, 2)
            end
        end
        mf = invFrame()
        local tabs = mf and mf:FindFirstChild("TabsFrame")
        local holder = tabs and tabs:FindFirstChild("FishTabButtonHolder")
        local tb = holder and holder:FindFirstChild("FishTabButton")
        if tb then
            X.robustClick("fishTab", function() return tb end, fishTabOpen,
                function() return token == favToken end, 2)
        end
        return fUntil(fishTabOpen, 1, token)
    end

    -- data satu kartu
    local function readCard(card)
        local face = card:FindFirstChild("Face")
        if not face then return nil end
        local nameL = face:FindFirstChild("FishName")
        local wL = face:FindFirstChild("FishWeight")
        local mL = face:FindFirstChild("FishMutation")
        local fav = face:FindFirstChild("FavoriteButton")
        local rp = face:FindFirstChild("RarityPill")
        local rL = rp and rp:FindFirstChild("FishRarity")
        if not (nameL and fav) then return nil end
        local wText = (wL and wL.Text or ""):gsub(",", "")
        local num = tonumber(wText:match("([%d%.]+)")) or 0
        local low = string.lower(wText)
        if low:find("ton", 1, true) or low:match("[%d%.]+%s*t$") then num = num * 1000 end
        local mut = nil
        if mL and mL:IsA("TextLabel") and mL.Visible then
            local t = mL.Text:gsub("^%s+", ""):gsub("%s+$", "")
            local tl = string.lower(t)
            if t ~= "" and tl ~= "none" and tl ~= "-" and tl ~= "normal" then mut = t end
        end
        local favText = fav:IsA("TextButton") and fav.Text or ""
        return {
            card = card, face = face, favBtn = fav,
            name = nameL.Text, weight = num, mutation = mut,
            rarity = rL and rL.Text or "",
            fav = favText:find("⭐", 1, true) ~= nil or favText:find("★", 1, true) ~= nil,
            key = nameL.Text .. "|" .. (wL and wL.Text or "") .. "|" .. tostring(mut)
        }
    end

    local function isFav(info)
        local t = info.favBtn:IsA("TextButton") and info.favBtn.Text or ""
        return t:find("⭐", 1, true) ~= nil or t:find("★", 1, true) ~= nil
    end

    -- teks di kotak "Cari ikan / mutasi" milik game (tas -> tab Ikan)
    local function gameSearchText()
        local mf = invFrame()
        local cf = mf and mf:FindFirstChild("ContentFrame")
        local fb = cf and cf:FindFirstChild("FilterBar")
        local bg = fb and fb:FindFirstChild("SearchBg")
        local box = bg and bg:FindFirstChild("FishSearchBox")
        if box and box:IsA("TextBox") then return box.Text or "" end
        return ""
    end

    local function trim(t) return ((t or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

    local function matches(info)
        local c = X.fishCfg
        -- kolom Cari Nama di ArchHub; kalau kosong pakai kotak pencarian game
        local q = string.lower(trim(c.name))
        if q == "" then q = string.lower(trim(gameSearchText())) end
        if q ~= "" then
            local inName = string.find(string.lower(info.name), q, 1, true) ~= nil
            local inMut = info.mutation ~= nil and string.find(string.lower(info.mutation), q, 1, true) ~= nil
            if not (inName or inMut) then return false end
        end
        if c.mut == "Bermutasi" and not info.mutation then return false end
        if c.mut == "Tidak Bermutasi" and info.mutation then return false end
        if (c.minW or 0) > 0 and info.weight < c.minW then return false end
        if (c.maxW or 0) > 0 and info.weight > c.maxW then return false end
        return true
    end
    X.fishMatches = matches

    local function cards()
        local fc = fishContent()
        local list = {}
        if not fc then return list end
        for _, c in ipairs(fc:GetChildren()) do
            if c:IsA("GuiObject") and c.Name == "FishCard" then table.insert(list, c) end
        end
        return list
    end

    ---------------------------------------------------------------
    -- tampilan: saring kartu + favorit di atas (lokal saja)
    ---------------------------------------------------------------
    local function restoreView()
        for _, c in ipairs(cards()) do
            if c:GetAttribute("ArchHidden") then
                c:SetAttribute("ArchHidden", nil)
                c.Visible = true
            end
            local orig = c:GetAttribute("ArchOrigOrder")
            if orig ~= nil then
                c.LayoutOrder = orig
                c:SetAttribute("ArchOrigOrder", nil)
                c:SetAttribute("ArchSetOrder", nil)
            end
        end
    end

    local function applyView()
        local c = X.fishCfg
        for _, card in ipairs(cards()) do
            local info = readCard(card)
            if info then
                -- saring
                if c.filterView then
                    local ok = matches(info)
                    if not ok and card.Visible then
                        card:SetAttribute("ArchHidden", true)
                        card.Visible = false
                    elseif ok and card:GetAttribute("ArchHidden") then
                        card:SetAttribute("ArchHidden", nil)
                        card.Visible = true
                    end
                elseif card:GetAttribute("ArchHidden") then
                    card:SetAttribute("ArchHidden", nil)
                    card.Visible = true
                end
                -- favorit di atas
                if c.favTop then
                    local setO = card:GetAttribute("ArchSetOrder")
                    if setO == nil or card.LayoutOrder ~= setO then
                        card:SetAttribute("ArchOrigOrder", card.LayoutOrder)
                    end
                    local orig = card:GetAttribute("ArchOrigOrder") or 0
                    local want = info.fav and (orig - 10000000) or orig
                    if card.LayoutOrder ~= want then card.LayoutOrder = want end
                    card:SetAttribute("ArchSetOrder", want)
                elseif card:GetAttribute("ArchOrigOrder") ~= nil then
                    card.LayoutOrder = card:GetAttribute("ArchOrigOrder")
                    card:SetAttribute("ArchOrigOrder", nil)
                    card:SetAttribute("ArchSetOrder", nil)
                end
            end
        end
    end
    X.fishRestoreView = restoreView

    -- jalan terus di latar: hanya bekerja saat tab Ikan terbuka & salah satu opsi tampilan aktif
    task.spawn(function()
        local wasActive = false
        while gui.Parent do
            local active = X.fishCfg.filterView or X.fishCfg.favTop
            if active and fishTabOpen() then
                pcall(applyView)
                wasActive = true
            elseif wasActive and not active then
                pcall(restoreView)
                wasActive = false
            end
            task.wait(0.4)
        end
    end)

    ---------------------------------------------------------------
    -- FAVORITE ALL / UNFAVORITE ALL (hanya ikan yang lolos filter)
    ---------------------------------------------------------------
    -- Daftar ikan menyusun ulang sendiri tiap kali satu kartu di-fav/unfav
    -- (favorit naik ke atas), jadi menyusuri kartu sekali dari atas ke bawah
    -- selalu melewatkan kartu yang pindah. Karena itu: selalu ambil kartu
    -- teratas yang terlihat & belum sesuai, lalu ulangi dari atas sampai
    -- satu putaran penuh tidak mengubah apa pun.
    local function setFavAll(wantFav, token)
        if not openFishTab(token) then return false, "tab Ikan di tas tidak bisa dibuka" end
        local fc = fishContent()
        if not fc then return false, "daftar ikan tidak ditemukan" end
        local changed, failed = 0, 0
        local tries = {}          -- kartu yang gagal diklik: maks 2 percobaan
        local MAX_PASS = 30

        -- kartu ikan: anak langsung FishContent, atau di dalam bingkai gulir di bawahnya
        local function allCards()
            local list = cards()
            if #list > 0 then return list end
            for _, d in ipairs(fc:GetDescendants()) do
                if d:IsA("GuiObject") and d.Name == "FishCard" then table.insert(list, d) end
            end
            return list
        end

        -- bingkai yang benar-benar bisa digulir (FishContent sendiri atau induk kartu)
        local sc = nil
        if fc:IsA("ScrollingFrame") then
            sc = fc
        else
            local first = allCards()[1]
            local o = first and first.Parent
            while o and o ~= fc.Parent do
                if o:IsA("ScrollingFrame") then sc = o break end
                o = o.Parent
            end
            if not sc then
                for _, d in ipairs(fc:GetDescendants()) do
                    if d:IsA("ScrollingFrame") then sc = d break end
                end
            end
        end

        local function isScroll() return sc ~= nil end
        local function scrollTo(y)
            if sc then sc.CanvasPosition = Vector2.new(sc.CanvasPosition.X, math.max(0, y)) end
        end
        local function maxScroll()
            if not sc then return 0 end
            return math.max(0, sc.AbsoluteCanvasSize.Y - sc.AbsoluteWindowSize.Y)
        end
        -- klik virtual butuh kartu yang benar-benar terlihat di jendela daftar
        local function inView(card)
            if not sc then return true end
            local top = sc.AbsolutePosition.Y
            local bottom = top + sc.AbsoluteWindowSize.Y
            local cTop = card.AbsolutePosition.Y
            return (cTop + card.AbsoluteSize.Y) > top + 2 and cTop < bottom - 2
        end

        -- Urutan kerja mengikuti grid kartu supaya kartu target lain tidak bergeser:
        --   UNFAV: gulir ke paling bawah dulu, lalu baris paling bawah -> atas,
        --          tiap baris dari KANAN ke KIRI (favorit terakhir lebih dulu)
        --   FAV  : gulir ke paling atas dulu, lalu baris paling atas -> bawah,
        --          tiap baris dari KIRI ke KANAN (non-favorit pertama lebih dulu)
        local fromBottom = (wantFav == false)
        local ROW_TOL = 6   -- piksel; kartu dengan selisih Y sekecil ini dianggap satu baris

        local function better(x, y, bx, by)
            if by == nil then return true end
            if math.abs(y - by) > ROW_TOL then
                if fromBottom then return y > by else return y < by end
            end
            if fromBottom then return x > bx else return x < bx end
        end

        local function findTarget()
            local best, bx, by = nil, nil, nil
            for _, card in ipairs(allCards()) do
                if (shown(card) or card:GetAttribute("ArchHidden")) and inView(card)
                    and (tries[card] or 0) < 2 then
                    local info = readCard(card)
                    if info and matches(info) and isFav(info) ~= wantFav then
                        local p = card.AbsolutePosition
                        if better(p.X, p.Y, bx, by) then
                            best, bx, by = info, p.X, p.Y
                        end
                    end
                end
            end
            return best
        end

        local function stepScroll()
            -- true kalau masih bisa digulir ke arah kerja
            if not isScroll() then return false end
            local y, maxY = sc.CanvasPosition.Y, maxScroll()
            local step = math.max(100, sc.AbsoluteWindowSize.Y * 0.8)
            if fromBottom then
                if y <= 2 then return false end
                scrollTo(math.max(0, y - step))
            else
                if y >= maxY - 2 then return false end
                scrollTo(math.min(maxY, y + step))
            end
            return true
        end

        local pass = 0
        while token == favToken and pass < MAX_PASS do
            pass += 1
            local changedInPass = 0
            scrollTo(fromBottom and maxScroll() or 0)
            fWait(0.35, token)
            -- kanvas bisa memanjang setelah kartu terbawah dimuat; pastikan benar-benar di dasar
            if fromBottom and isScroll() then
                for _ = 1, 4 do
                    local m = maxScroll()
                    if sc.CanvasPosition.Y >= m - 2 then break end
                    scrollTo(m)
                    fWait(0.25, token)
                end
            end
            if pass == 1 then
                local where
                if not isScroll() then
                    where = "daftar tidak bisa digulir, semua kartu dicek langsung"
                elseif fromBottom then
                    where = string.format("mulai dari bawah (gulir %d/%d)", math.floor(sc.CanvasPosition.Y), math.floor(maxScroll()))
                else
                    where = "mulai dari atas"
                end
                setFishStatus("Ikan: " .. (wantFav and "favorite" or "unfavorite") .. " · " .. where)
            end
            while token == favToken do
                local info = findTarget()
                if info then
                    local okC = X.robustClick("fishFav", function() return info.favBtn end,
                        function() return isFav(info) == wantFav end,
                        function() return token == favToken end, 2.5)
                    if okC then
                        changed += 1
                        changedInPass += 1
                    else
                        failed += 1
                        tries[info.card] = (tries[info.card] or 0) + 1
                    end
                    setFishStatus(string.format("Ikan: %s %d · putaran %d%s",
                        wantFav and "favorite" or "unfavorite", changed, pass,
                        failed > 0 and (" · gagal " .. failed) or ""))
                    fWait(0.15, token)
                else
                    if not stepScroll() then break end
                    fWait(0.35, token)
                end
            end
            if changedInPass == 0 then break end
        end
        if token ~= favToken then return false, "dihentikan" end
        return true, string.format("%s %d ikan dalam %d putaran%s",
            wantFav and "Difavoritkan" or "Favorit dilepas", changed, pass,
            failed > 0 and (", gagal " .. failed) or "")
    end

    local function runFav(wantFav)
        if favRunning then
            favToken += 1
            favRunning = false
            setFishStatus("Ikan: dihentikan")
            toast("Favorite ikan dihentikan", T.muted)
            return
        end
        favRunning = true
        favToken += 1
        local token = favToken
        task.spawn(function()
            local okRun, ok, msg = pcall(setFavAll, wantFav, token)
            if not okRun then ok, msg = false, tostring(ok) end
            if token == favToken then
                favRunning = false
                setFishStatus("Ikan: " .. tostring(msg))
                toast(tostring(msg), ok and T.ok or T.warn)
            end
        end)
    end

    -- tombol ★ FAV ALL / ☆ UNFAV ALL menempel di atas bar filter tas (tab Ikan)
    task.spawn(function()
        local old = player:WaitForChild("PlayerGui"):FindFirstChild("ArchHubFishBar")
        if old then old:Destroy() end
        local bar = Instance.new("ScreenGui")
        bar.Name = "ArchHubFishBar"
        bar.ResetOnSpawn = false
        bar.DisplayOrder = 60
        bar.Enabled = false
        bar.Parent = player:WaitForChild("PlayerGui")
        local holder = make("Frame", bar, {
            Size = UDim2.fromOffset(196, 26), BackgroundTransparency = 1
        })
        make("UIListLayout", holder, {
            FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6),
            SortOrder = Enum.SortOrder.LayoutOrder
        })
        local function mk(text, order, bg)
            local b = make("TextButton", holder, {
                Size = UDim2.fromOffset(95, 26), LayoutOrder = order, BackgroundColor3 = bg,
                Text = text, TextColor3 = T.dark, Font = Enum.Font.GothamBold, TextSize = 11,
                AutoButtonColor = true
            })
            corner(b, 6)
            return b
        end
        local favB = mk("★ FAV ALL", 1, T.warn)
        local unfB = mk("☆ UNFAV ALL", 2, T.panel2)
        unfB.TextColor3 = T.text
        favB.MouseButton1Click:Connect(function() runFav(true) end)
        unfB.MouseButton1Click:Connect(function() runFav(false) end)

        while gui.Parent do
            local show = false
            if X.fishCfg.showBar ~= false and fishTabOpen() then
                local mf, g = invFrame()
                local cf = mf and mf:FindFirstChild("ContentFrame")
                local fb = cf and cf:FindFirstChild("FilterBar")
                if fb and fb:IsA("GuiObject") then
                    show = true
                    if g and g:IsA("ScreenGui") then bar.IgnoreGuiInset = g.IgnoreGuiInset end
                    local p, sz = fb.AbsolutePosition, fb.AbsoluteSize
                    holder.Position = UDim2.fromOffset(p.X + sz.X - 196, p.Y - 30)
                end
            end
            bar.Enabled = show
            favB.Text = favRunning and "■ STOP" or "★ FAV ALL"
            unfB.Text = favRunning and "■ STOP" or "☆ UNFAV ALL"
            task.wait(0.2)
        end
        bar:Destroy()
    end)

    addFeature({
        id = "fishFavAll", name = "Favorite All (ikan terfilter)", page = "auto", kind = "action", rowOrder = 208,
        key = nil,
        run = function() runFav(true) end
    })
    addFeature({
        id = "fishUnfavAll", name = "Unfavorite All (ikan terfilter)", page = "auto", kind = "action", rowOrder = 209,
        key = nil,
        run = function() runFav(false) end
    })
    addFeature({
        id = "fishFilterView", name = "Saring Tampilan Tas Sesuai Filter", page = "auto", kind = "toggle", rowOrder = 206,
        key = nil,
        get = function() return X.fishCfg.filterView end,
        run = function()
            X.fishCfg.filterView = not X.fishCfg.filterView
            scheduleSave()
        end
    })
    addFeature({
        id = "fishFavTop", name = "Ikan Favorit Dipisah di Atas", page = "auto", kind = "toggle", rowOrder = 207,
        key = nil,
        get = function() return X.fishCfg.favTop end,
        run = function()
            X.fishCfg.favTop = not X.fishCfg.favTop
            scheduleSave()
        end
    })
    addFeature({
        id = "fishCount", name = "Hitung Ikan Terfilter", page = "auto", kind = "action", rowOrder = 210,
        key = nil,
        run = function()
            task.spawn(function()
                favToken += 1
                local token = favToken
                if not openFishTab(token) then toast("Tab Ikan tidak bisa dibuka", T.warn) return end
                fWait(0.4, token)
                local m, f = 0, 0
                for _, card in ipairs(cards()) do
                    if shown(card) or card:GetAttribute("ArchHidden") then
                        local info = readCard(card)
                        if info and matches(info) then
                            m += 1
                            if info.fav then f += 1 end
                        end
                    end
                end
                local msg = string.format("Terlihat di tas: %d ikan cocok filter, %d sudah favorit", m, f)
                setFishStatus("Ikan: " .. msg)
                toast(msg, T.accent)
            end)
        end
    })
end)()

---------------------------------------------------------------------
-- AUTO BUKA CRATE BAIT (Inventory -> tab Bait)
-- Menekan tombol "BUKA CRATE" lalu "SKIP" seperti pemain biasa, berulang.
-- Tombol dicari dari teksnya (bukan nama objek) supaya tahan perubahan GUI.
-- Tidak memanggil RemoteEvent sendiri; hasil tetap diundi server.
---------------------------------------------------------------------
;(function()
    local crateOn = false
    local open5On = false      -- Auto Buka Crate OPEN 1x/5x (popup crate biasa)
    local crateToken = 0
    local opened = 0
    local batches = 0
    local CLOSE_WORDS = {"OK", "OKE", "TUTUP", "AMBIL", "KLAIM", "LANJUT", "CLOSE", "MANTAP"}

    local function setCrateStatus(text)
        if X.crateStatusLbl then X.crateStatusLbl.Text = text end
    end

    local function alive(token) return token == crateToken and (crateOn or open5On) and gui.Parent ~= nil end

    local function cWait(sec, token)
        local t = 0
        while t < sec do
            if not alive(token) then return false end
            task.wait(0.1)
            t += 0.1
        end
        return alive(token)
    end

    local function cUntil(cond, timeout, token)
        local t = 0
        while t < timeout do
            if not alive(token) then return false end
            if cond() then return true end
            task.wait(0.1)
            t += 0.1
        end
        return cond()
    end

    local function visible(obj)
        local o = obj
        while o do
            if o:IsA("GuiObject") and not o.Visible then return false end
            if o:IsA("ScreenGui") then return o.Enabled end
            o = o.Parent
        end
        return false
    end

    -- teks tombol: teks sendiri + label di dalamnya (huruf besar, tanpa tag RichText)
    local function buttonText(b)
        local parts = {}
        if b:IsA("TextButton") and b.Text ~= "" then table.insert(parts, b.Text) end
        for _, d in ipairs(b:GetDescendants()) do
            if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" then
                table.insert(parts, d.Text)
            end
        end
        local t = table.concat(parts, " ")
        t = string.gsub(t, "<[^>]->", "")
        return string.upper(t)
    end

    local function findButton(pred, root)
        for _, d in ipairs((root or playerGui):GetDescendants()) do
            if d:IsA("GuiButton") and not d:IsDescendantOf(gui) and visible(d) and pred(buttonText(d)) then
                return d
            end
        end
        return nil
    end

    local function openButton()
        return findButton(function(t) return string.find(t, "BUKA CRATE", 1, true) ~= nil end)
    end

    local function skipButton()
        return findButton(function(t) return string.find(t, "SKIP", 1, true) ~= nil end)
    end

    -- tombol OPEN 1x / OPEN 5x (spasi diabaikan: "OPEN 5X" = "OPEN5X" = "BUKA 5X")
    local function openNButton(n)
        local keys = {"OPEN" .. n .. "X", "BUKA" .. n .. "X", "OPEN" .. n, "BUKA" .. n}
        return findButton(function(t)
            local c = string.gsub(t, "%s+", "")
            for _, k in ipairs(keys) do
                if string.find(c, k, 1, true) then return true end
            end
            return false
        end)
    end
    local function b5Count() return X.crateCfg.b5Btn == "OPEN 1x" and 1 or 5 end
    local function b5Button() return openNButton(b5Count()) end

    -- tombol jangkar = tombol yang tetap ada di balik popup hasil (BUKA CRATE / OPEN 1x / OPEN 5x)
    local function anchorButton()
        for _, d in ipairs(playerGui:GetDescendants()) do
            if d:IsA("GuiButton") and not d:IsDescendantOf(gui) then
                local t = buttonText(d)
                local c = string.gsub(t, "%s+", "")
                if string.find(t, "BUKA CRATE", 1, true)
                    or string.find(c, "OPEN5X", 1, true) or string.find(c, "OPEN1X", 1, true) then
                    return d
                end
            end
        end
        return nil
    end

    -- "Punya: 65"
    local function crateCount()
        for _, d in ipairs(playerGui:GetDescendants()) do
            if d:IsA("TextLabel") and not d:IsDescendantOf(gui) then
                local n = string.match(d.Text, "Punya%s*:%s*(%d+)")
                if n and visible(d) then return tonumber(n) end
            end
        end
        return nil
    end

    -- jendela popup = turunan langsung ScreenGui yang memuat tombol SKIP
    -- (berhenti sebelum naik ke bingkai yang juga memuat tombol BUKA CRATE, supaya
    --  yang dianggap popup bukan seluruh jendela Inventory)
    local function popupRoot(btn)
        local openBtn = anchorButton()
        local o = btn
        while o and o.Parent and not o.Parent:IsA("ScreenGui")
            and not (openBtn and openBtn:IsDescendantOf(o.Parent)) do
            o = o.Parent
        end
        return o
    end

    -- coba beberapa cara klik, cek hasilnya; cara yang berhasil diingat per jenis
    local preferred = {}
    local function methods()
        local fire = X.fireSignal or function() return false end
        return {
            function(b) return X.uiClick(b) end,
            function(b) return X.uiClick(b, true) end,
            function(b) return fire(b, "Activated") end,
            function(b) return fire(b, "MouseButton1Click") end,
            function(b)
                local a = fire(b, "MouseButton1Down")
                local c = fire(b, "MouseButton1Up")
                return a or c
            end,
        }
    end

    local function smartClick(kind, getBtn, done, token, timeout)
        if done() then return true end
        local list = methods()
        local order = {}
        if preferred[kind] then table.insert(order, preferred[kind]) end
        for i = 1, #list do
            if i ~= preferred[kind] then table.insert(order, i) end
        end
        for _, i in ipairs(order) do
            if not alive(token) then return false end
            local btn = getBtn()
            if not btn then return done() end
            if list[i](btn) and cUntil(done, timeout or 1.8, token) then
                preferred[kind] = i
                return true
            end
        end
        return done()
    end

    -- teks hasil di popup (mis. "Kamu dapat Frost Bait!")
    local function resultText(root)
        if not root then return nil end
        for _, d in ipairs(root:GetDescendants()) do
            if d:IsA("TextLabel") and visible(d) then
                local t = string.gsub(d.Text, "<[^>]->", "")
                local u = string.upper(t)
                if (string.find(u, "DAPAT", 1, true) or string.find(u, "MENDAPAT", 1, true)
                    or string.find(u, "SELAMAT", 1, true) or string.find(u, "HADIAH", 1, true))
                    and not string.find(u, "MEMILIH", 1, true) then
                    return (string.gsub(t, "\n", " "))
                end
            end
        end
        return nil
    end

    local function closePopup(root, token)
        if not root or not visible(root) then return true end
        local btn = findButton(function(t)
            t = string.gsub(t, "%s+", " ")
            t = string.match(t, "^%s*(.-)%s*$")
            for _, w in ipairs(CLOSE_WORDS) do
                if t == w or string.find(t, "^" .. w .. "[%s!%.]") then return true end
            end
            return false
        end, root)
        if not btn then return false end
        return smartClick("close", function() return btn.Parent and btn or nil end,
            function() return not visible(root) end, token, 1.5)
    end

    -- jumlah label bertuliskan nama bait target di luar popup (kartu bait di inventory)
    local function targetCount(exclude)
        local target = string.upper(X.crateCfg.stopOn or "")
        if target == "" then return 0 end
        local n = 0
        for _, d in ipairs(playerGui:GetDescendants()) do
            if d:IsA("TextLabel") and not d:IsDescendantOf(gui) and not (exclude and d:IsDescendantOf(exclude))
                and visible(d) and string.find(string.upper(d.Text), target, 1, true) then
                n += 1
            end
        end
        return n
    end

    local function openOne(token)
        local before = crateCount()
        if before == 0 then return false, "Crate habis" end

        local root
        local rolled = function()
            local s = skipButton()
            if s then root = popupRoot(s) return true end
            local now = crateCount()
            return before ~= nil and now ~= nil and now < before
        end
        setCrateStatus(string.format("Crate: membuka #%d (punya %s)", opened + 1, before and tostring(before) or "?"))
        if not smartClick("open", openButton, rolled, token, 2) then
            return false, "Tombol BUKA CRATE tidak merespons"
        end

        -- SKIP animasi roda
        if cUntil(function()
            local s = skipButton()
            if s then root = root or popupRoot(s) end
            return s ~= nil
        end, 2, token) then
            smartClick("skip", skipButton, function() return skipButton() == nil end, token, 1.5)
        end
        if not alive(token) then return false, "Dihentikan" end

        -- tunggu popup selesai; tutup kalau ada tombol OK/Ambil/Tutup
        local got
        local closed = cUntil(function()
            got = got or resultText(root)
            return root == nil or not visible(root)
        end, 2.5, token)
        if not closed then
            got = got or resultText(root)
            closePopup(root, token)
            closed = cUntil(function() return root == nil or not visible(root) end, 2, token)
        end
        if not closed and not openButton() then
            return false, "Popup hasil tidak tertutup (kirim dump supaya bisa saya tambahkan)"
        end
        opened += 1
        return true, got
    end

    local function crateLoop(token)
        opened = 0
        local fails = 0
        while alive(token) do
            if X.autoCycleBusy then
                -- siklus grill/cook sedang memakai tas; tunggu
                setCrateStatus("Crate: menunggu siklus grill/cook selesai...")
                cWait(1, token)
            elseif skipButton() then
                -- popup dari putaran sebelumnya masih terbuka
                smartClick("skip", skipButton, function() return skipButton() == nil end, token, 1.5)
                cWait(0.5, token)
            elseif not openButton() then
                setCrateStatus("Crate: buka Inventory -> tab Bait (tombol BUKA CRATE harus terlihat)")
                cWait(1, token)
            else
                local targetBefore = targetCount()
                local ok, info = openOne(token)
                if not alive(token) then break end
                if ok then
                    fails = 0
                    local target = X.crateCfg.stopOn or ""
                    if target ~= "" then
                        cWait(0.4, token)
                        local hitText = info and string.find(string.upper(info), string.upper(target), 1, true)
                        if hitText or targetCount() > targetBefore then
                            crateOn = false
                            setCrateStatus(string.format("Crate: DAPAT %s setelah %d buka! Berhenti.", target, opened))
                            toast("Dapat " .. target .. "! Auto Buka Crate berhenti", T.ok)
                            break
                        end
                    end
                    local left = crateCount()
                    setCrateStatus(string.format("Crate: dibuka %d · sisa %s%s", opened,
                        left and tostring(left) or "?", info and (" · " .. info) or ""))
                    if X.crateCfg.maxOpen > 0 and opened >= X.crateCfg.maxOpen then
                        crateOn = false
                        setCrateStatus(string.format("Crate: selesai, %d dibuka (batas %d)", opened, X.crateCfg.maxOpen))
                        toast("Auto Buka Crate selesai: " .. opened .. " crate", T.ok)
                        break
                    end
                    if left and left <= X.crateCfg.keep then
                        crateOn = false
                        setCrateStatus(string.format("Crate: berhenti, sisa %d (batas sisa %d)", left, X.crateCfg.keep))
                        toast("Auto Buka Crate berhenti: crate tersisa " .. left, T.ok)
                        break
                    end
                    cWait(X.crateCfg.delay, token)
                else
                    fails += 1
                    setCrateStatus("Crate: " .. tostring(info))
                    if info == "Crate habis" or fails >= 3 then
                        crateOn = false
                        toast("Auto Buka Crate berhenti: " .. tostring(info), info == "Crate habis" and T.ok or T.warn)
                        break
                    end
                    cWait(1, token)
                end
            end
        end
        updateAllRows()
    end

    ---------------------------------------------------------------
    -- AUTO BUKA CRATE OPEN 1x / 5x (popup crate dengan tombol OPEN 1x & OPEN 5x)
    -- Alurnya sama seperti Crate Bait: tekan tombol OPEN -> SKIP animasi ->
    -- tutup popup hasil -> ulang. Hasil tetap diundi server.
    ---------------------------------------------------------------
    local function openBatch(token)
        local btn = b5Button()
        if not btn then return false, "Tombol " .. X.crateCfg.b5Btn .. " tidak terlihat" end

        local root
        local rolled = function()
            local s = skipButton()
            if s then root = root or popupRoot(s) return true end
            return b5Button() == nil
        end
        setCrateStatus(string.format("Crate %s: tekan ke-%d...", X.crateCfg.b5Btn, batches + 1))
        if not smartClick("open5", b5Button, rolled, token, 2.5) then
            return false, "Tombol " .. X.crateCfg.b5Btn .. " tidak merespons"
        end

        -- SKIP animasi; OPEN 5x bisa memutar beberapa kali berturut-turut
        local skips = 0
        for _ = 1, b5Count() + 3 do
            if not alive(token) then return false, "Dihentikan" end
            if not cUntil(function()
                local sb = skipButton()
                if sb then root = root or popupRoot(sb) end
                return sb ~= nil
            end, 1.5, token) then break end
            if smartClick("skip", skipButton, function() return skipButton() == nil end, token, 1.5) then
                skips += 1
            end
            cWait(0.15, token)
        end
        if not alive(token) then return false, "Dihentikan" end

        -- tunggu popup hasil selesai; tutup kalau ada tombol OK/Ambil/Tutup
        local got
        local closed = cUntil(function()
            got = got or resultText(root)
            return root == nil or not visible(root)
        end, 2.5, token)
        if not closed then
            got = got or resultText(root)
            closePopup(root, token)
            closed = cUntil(function() return root == nil or not visible(root) end, 2, token)
        end
        if not closed and not b5Button() then
            return false, "Popup hasil tidak tertutup (kirim dump supaya bisa saya tambahkan)"
        end
        batches += 1
        opened += b5Count()
        return true, got or (skips > 0 and (skips .. "x skip") or nil)
    end

    local function open5Loop(token)
        batches, opened = 0, 0
        local fails = 0
        while alive(token) do
            if X.autoCycleBusy then
                setCrateStatus("Crate: menunggu siklus grill/cook selesai...")
                cWait(1, token)
            elseif skipButton() then
                smartClick("skip", skipButton, function() return skipButton() == nil end, token, 1.5)
                cWait(0.4, token)
            elseif not b5Button() then
                setCrateStatus("Crate: buka popup crate dulu (tombol " .. X.crateCfg.b5Btn .. " harus terlihat)")
                cWait(1, token)
            else
                local ok, info = openBatch(token)
                if not alive(token) then break end
                if ok then
                    fails = 0
                    setCrateStatus(string.format("Crate %s: %d tekan · %d crate%s", X.crateCfg.b5Btn,
                        batches, opened, info and (" · " .. tostring(info)) or ""))
                    if X.crateCfg.b5Max > 0 and batches >= X.crateCfg.b5Max then
                        open5On = false
                        setCrateStatus(string.format("Crate %s: selesai, %d tekan (batas %d)",
                            X.crateCfg.b5Btn, batches, X.crateCfg.b5Max))
                        toast("Auto Buka Crate " .. X.crateCfg.b5Btn .. " selesai: " .. batches .. " tekan", T.ok)
                        break
                    end
                    cWait(X.crateCfg.delay, token)
                else
                    fails += 1
                    setCrateStatus("Crate: " .. tostring(info))
                    if fails >= 3 then
                        open5On = false
                        toast("Auto Buka Crate " .. X.crateCfg.b5Btn .. " berhenti: " .. tostring(info), T.warn)
                        break
                    end
                    cWait(1, token)
                end
            end
        end
        updateAllRows()
    end

    addFeature({
        id = "crateOpen5", name = "Auto Buka Crate OPEN 1x/5x (+ Skip)", page = "auto", kind = "toggle", rowOrder = 145,
        key = nil,
        get = function() return open5On end,
        run = function()
            open5On = not open5On
            crateToken += 1
            if open5On then
                crateOn = false   -- tidak bersamaan dengan Auto Buka Crate Bait
                local token = crateToken
                task.spawn(function() open5Loop(token) end)
                toast("Auto Buka Crate " .. X.crateCfg.b5Btn .. ": ON", T.ok)
            else
                setCrateStatus(string.format("Crate: OFF · %d tekan (%d crate)", batches, opened))
                toast("Auto Buka Crate " .. X.crateCfg.b5Btn .. ": OFF", T.muted)
            end
            updateAllRows()
        end
    })

    addFeature({
        id = "crateAuto", name = "Auto Buka Crate Bait (+ Skip)", page = "auto", kind = "toggle", rowOrder = 140,
        key = nil,
        get = function() return crateOn end,
        run = function()
            crateOn = not crateOn
            crateToken += 1
            if crateOn then
                open5On = false   -- tidak bersamaan dengan Auto Buka Crate OPEN 1x/5x
                local token = crateToken
                task.spawn(function() crateLoop(token) end)
                toast("Auto Buka Crate: ON", T.ok)
            else
                setCrateStatus(string.format("Crate: OFF · dibuka %d", opened))
                toast("Auto Buka Crate: OFF", T.muted)
            end
        end
    })
end)()

---------------------------------------------------------------------
-- SEMBUNYIKAN KARAKTER SENDIRI (hanya di layar sendiri)
-- Meniru opsi game "Sembunyikan pemain lain", tapi untuk karakter kita.
-- CATATAN PENTING: ini efek sisi client. Posisi & karakter kita tetap
-- dikirim server ke pemain lain, jadi pemain lain TETAP melihat kita.
-- Yang bisa ikut hilang untuk orang lain cuma label nama di atas kepala
-- (opsi terpisah), karena pengaturan Humanoid itu memang direplikasi.
---------------------------------------------------------------------
;(function()
    local hideOn = false
    local hideTagOn = false
    local renderConn = nil
    local charConn = nil
    local tagState = nil   -- {dist = ..., type = ...} nilai asli sebelum disembunyikan

    local function setHidden(ch, on)
        if not ch then return end
        for _, d in ipairs(ch:GetDescendants()) do
            if d:IsA("BasePart") then
                d.LocalTransparencyModifier = on and 1 or 0
            elseif d:IsA("Decal") or d:IsA("Texture") then
                d.LocalTransparencyModifier = on and 1 or 0
            elseif d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") then
                if on then
                    if d:GetAttribute("ArchHubWasOn") == nil then d:SetAttribute("ArchHubWasOn", d.Enabled) end
                    d.Enabled = false
                elseif d:GetAttribute("ArchHubWasOn") ~= nil then
                    d.Enabled = d:GetAttribute("ArchHubWasOn") == true
                    d:SetAttribute("ArchHubWasOn", nil)
                end
            end
        end
    end

    local function stopHide()
        if renderConn then renderConn:Disconnect() renderConn = nil end
        if charConn then charConn:Disconnect() charConn = nil end
        setHidden(player.Character, false)
    end

    local function startHide()
        stopHide()
        -- LocalTransparencyModifier di-reset tiap frame oleh kamera, jadi dipasang ulang terus
        renderConn = RunService.RenderStepped:Connect(function()
            if not hideOn or not gui.Parent then return end
            setHidden(player.Character, true)
        end)
        table.insert(connections, renderConn)
        charConn = player.CharacterAdded:Connect(function(ch)
            if not hideOn then return end
            task.wait(0.5)
            setHidden(ch, true)
        end)
        table.insert(connections, charConn)
        setHidden(player.Character, true)
    end

    -- label nama/health di atas kepala milik kita sendiri
    local function setTag(on)
        local ch = player.Character
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        if not hum then return false end
        if on then
            tagState = tagState or {dist = hum.NameDisplayDistance, type = hum.DisplayDistanceType}
            pcall(function()
                hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
                hum.NameDisplayDistance = 0
                hum.HealthDisplayDistance = 0
            end)
        elseif tagState then
            pcall(function()
                hum.DisplayDistanceType = tagState.type
                hum.NameDisplayDistance = tagState.dist
            end)
            tagState = nil
        end
        return true
    end

    addFeature({
        id = "hideSelf", name = "Sembunyikan Karakter Sendiri (layar sendiri)", page = "settings", kind = "toggle", rowOrder = 70,
        key = nil,
        get = function() return hideOn end,
        run = function()
            hideOn = not hideOn
            if hideOn then
                startHide()
                toast("Karakter disembunyikan di layarmu (pemain lain tetap melihatmu)", T.ok)
            else
                stopHide()
                toast("Karakter ditampilkan lagi", T.muted)
            end
        end
    })

    addFeature({
        id = "hideSelfTag", name = "Sembunyikan Nama di Atas Kepala Sendiri", page = "settings", kind = "toggle", rowOrder = 71,
        key = nil,
        get = function() return hideTagOn end,
        run = function()
            hideTagOn = not hideTagOn
            if not setTag(hideTagOn) then
                hideTagOn = not hideTagOn
                toast("Karakter belum siap", T.warn)
                return
            end
            toast(hideTagOn and "Label nama disembunyikan" or "Label nama ditampilkan lagi", hideTagOn and T.ok or T.muted)
        end
    })

    table.insert(connections, player.CharacterAdded:Connect(function()
        task.wait(1)
        if hideTagOn then setTag(true) end
    end))
end)()

---------------------------------------------------------------------
-- MODE RINGAN / FPS BOOST
-- Menurunkan beban render: kualitas grafis minimum, bayangan & air mati,
-- semua efek partikel/asap/api dimatikan, plus batas FPS (butuh executor
-- yang punya setfpscap). Semua perubahan disimpan nilai aslinya dan
-- dikembalikan saat mode dimatikan. Tidak mengirim apa pun ke server.
---------------------------------------------------------------------
;(function()
    local Lighting = game:GetService("Lighting")
    local perfOn = false
    local saved = nil
    local fxConn = nil

    local function setPerfStatus(text)
        if X.perfStatusLbl then X.perfStatusLbl.Text = text end
    end

    local function isFx(d)
        return d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam")
            or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles")
    end

    local function offFx(d)
        if d.Enabled ~= false then
            d:SetAttribute("ArchFxOn", true)
            d.Enabled = false
        end
    end

    -- jalan bertahap supaya tidak bikin lag sesaat di map besar
    local function sweepFx(on)
        local n = 0
        local okAll = pcall(function()
            for i, d in ipairs(workspace:GetDescendants()) do
                if isFx(d) then
                    if on then
                        offFx(d)
                        n += 1
                    elseif d:GetAttribute("ArchFxOn") ~= nil then
                        d.Enabled = true
                        d:SetAttribute("ArchFxOn", nil)
                        n += 1
                    end
                end
                if i % 2000 == 0 then task.wait() end
            end
        end)
        return okAll and n or 0
    end

    local function capFps(v)
        local setCap = (type(setfpscap) == "function" and setfpscap)
            or (type(set_fps_cap) == "function" and set_fps_cap) or nil
        if not setCap then return false end
        return (pcall(setCap, v))
    end

    local function applyPerf(on)
        if on then
            if not saved then
                saved = {}
                pcall(function() saved.shadow = Lighting.GlobalShadows end)
                pcall(function()
                    saved.decor = workspace.Terrain.Decoration
                    saved.wave = workspace.Terrain.WaterWaveSize
                    saved.waveSpd = workspace.Terrain.WaterWaveSpeed
                    saved.refl = workspace.Terrain.WaterReflectance
                end)
                pcall(function() saved.quality = settings().Rendering.QualityLevel end)
                if type(getfpscap) == "function" then pcall(function() saved.cap = getfpscap() end) end
            end
            pcall(function() Lighting.GlobalShadows = false end)
            pcall(function()
                workspace.Terrain.Decoration = false
                workspace.Terrain.WaterWaveSize = 0
                workspace.Terrain.WaterWaveSpeed = 0
                workspace.Terrain.WaterReflectance = 0
            end)
            pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
            pcall(function()
                local ugs = UserSettings():GetService("UserGameSettings")
                ugs.SavedQualityLevel = Enum.SavedQualitySetting.QualityLevel1
            end)
            local n = sweepFx(true)
            -- efek baru yang muncul kemudian ikut dimatikan
            if not fxConn then
                fxConn = workspace.DescendantAdded:Connect(function(d)
                    if perfOn and isFx(d) then
                        task.defer(function() if perfOn then pcall(offFx, d) end end)
                    end
                end)
                table.insert(connections, fxConn)
            end
            local capped = X.perfCfg.fpsCap > 0 and capFps(X.perfCfg.fpsCap)
            setPerfStatus(string.format("Mode Ringan: ON · %d efek dimatikan · FPS %s", n,
                capped and ("dibatasi " .. X.perfCfg.fpsCap) or "tidak dibatasi (executor tidak mendukung)"))
        else
            if fxConn then fxConn:Disconnect() fxConn = nil end
            local n = sweepFx(false)
            if saved then
                pcall(function() Lighting.GlobalShadows = saved.shadow end)
                pcall(function()
                    workspace.Terrain.Decoration = saved.decor
                    workspace.Terrain.WaterWaveSize = saved.wave
                    workspace.Terrain.WaterWaveSpeed = saved.waveSpd
                    workspace.Terrain.WaterReflectance = saved.refl
                end)
                pcall(function() settings().Rendering.QualityLevel = saved.quality end)
                pcall(function()
                    local ugs = UserSettings():GetService("UserGameSettings")
                    ugs.SavedQualityLevel = Enum.SavedQualitySetting.Automatic
                end)
                if saved.cap and saved.cap > 0 then capFps(saved.cap) else capFps(240) end
                saved = nil
            end
            setPerfStatus(string.format("Mode Ringan: OFF · %d efek dinyalakan lagi", n))
        end
    end

    addFeature({
        id = "perfLite", name = "Mode Ringan (FPS Boost, hemat CPU)", page = "settings", kind = "toggle", rowOrder = 73,
        key = nil,
        get = function() return perfOn end,
        run = function()
            perfOn = not perfOn
            X.perfCfg.on = perfOn
            task.spawn(function() applyPerf(perfOn) end)
            toast(perfOn and "Mode Ringan: ON" or "Mode Ringan: OFF", perfOn and T.ok or T.muted)
            scheduleSave()
        end
    })

    addFeature({
        id = "perfSweep", name = "Matikan Efek yang Baru Muncul (1x)", page = "settings", kind = "action", rowOrder = 75,
        key = nil,
        run = function()
            task.spawn(function()
                local n = sweepFx(true)
                toast(n .. " efek dimatikan", T.ok)
                setPerfStatus("Mode Ringan: " .. (perfOn and "ON" or "OFF") .. " · " .. n .. " efek dimatikan manual")
            end)
        end
    })

    X.perfApplyCap = function()
        if perfOn and X.perfCfg.fpsCap > 0 then return capFps(X.perfCfg.fpsCap) end
        return false
    end

    task.defer(function()
        task.wait(3)
        if X.perfCfg.on and not perfOn then
            perfOn = true
            applyPerf(true)
            updateAllRows()
        end
    end)
end)()

---------------------------------------------------------------------
-- AUTO MANCING CEPAT (Fast Fishing)
-- Memangkas jeda sisi client di FishingSystem game (jeda lempar, jeda
-- gigitan, jarak tap minigame, jeda kirim tangkapan), lalu mengeklem
-- hasilnya supaya permintaan tangkapan tidak pernah mendahului jendela
-- server. Lantai server dibaca dari CatchResult argumen ke-6 (detik per
-- tangkapan): 5 tanpa gamepass speed, 3.3333 dengan gamepass.
-- Loop AUTO tetap milik game; script tidak mengirim RemoteEvent sendiri.
---------------------------------------------------------------------
;(function()
    local RS = game:GetService("ReplicatedStorage")

    local MIN_WAIT = 0.03    -- jeda terpendek yang boleh dikembalikan
    local PACED_MIN = 0.8    -- jeda >= ini dianggap jeda gigitan berpacing

    local ffOn = false
    local ffToken = 0
    local ffHookReady = false
    local ffHookNote = "belum dicek"

    -- Telemetry selalu hidup (hanya membaca CatchResult) supaya lantai
    -- server sudah diketahui sebelum fitur dinyalakan.
    local tele = {
        interval = nil,   -- CatchResult arg6 apa adanya
        lastCatch = nil,  -- os.clock() tangkapan terakhir
        lastPaced = nil,  -- os.clock() saat jeda berpacing selesai
        tail = 1.0,       -- perkiraan waktu jeda-selesai -> tangkapan mendarat
        catches = 0, rejects = 0, clean = 0,
        sum = 0, n = 0, last = nil, best = nil
    }
    X.ffTele = tele

    local function setFfStatus(text, color)
        if X.ffStatusLbl then
            X.ffStatusLbl.Text = text
            X.ffStatusLbl.TextColor3 = color or T.ok
        end
    end

    local function fishingFolder()
        return RS:FindFirstChild("FishingSystem")
    end

    ---------------------------------------------------------------
    -- TOMBOL AUTO MILIK GAME (FishingGui.AutoButton, label anak "Text")
    ---------------------------------------------------------------
    local function autoButton()
        local fg = playerGui:FindFirstChild("FishingGui")
        local btn = fg and fg:FindFirstChild("AutoButton")
        if btn and btn:IsA("TextButton") then return btn end
        return nil
    end

    local function autoButtonOn(btn)
        btn = btn or autoButton()
        if not btn then return nil end
        local lbl = btn:FindFirstChild("Text")
        local t = string.upper(((lbl and lbl.Text) or btn.Text) or "")
        if string.find(t, "OFF", 1, true) then return false end
        if string.find(t, "ON", 1, true) then return true end
        return nil
    end

    local function ensureGameAuto()
        local btn = autoButton()
        if not btn then return false, "tombol AUTO game belum ada (pegang rod dulu)" end
        if autoButtonOn(btn) == true then return true, "AUTO game sudah ON" end
        if type(X.fireSignal) ~= "function" then return false, "getconnections tidak ada, nyalakan AUTO manual" end

        local fired = X.fireSignal(btn, "MouseButton1Click")
        if not fired then fired = X.fireSignal(btn, "Activated") end
        if not fired then return false, "tombol AUTO tidak merespons, nyalakan manual" end

        local t = 0
        while t < 1.5 do
            task.wait(0.1)
            t += 0.1
            if autoButtonOn(btn) == true then return true, "AUTO game dinyalakan" end
        end
        return autoButtonOn(btn) == true, "status AUTO game tidak berubah"
    end

    ---------------------------------------------------------------
    -- PAKSA MODE CEPAT: atribut dibaca client saat dipakai, jadi menulis
    -- lokal sudah membalik semua cabang cepat. Tulisan tidak replikasi.
    -- Hanya menulis atribut yang memang belum bernilai benar, supaya akun
    -- yang asli punya gamepass tidak kehilangan nilainya saat fitur OFF.
    ---------------------------------------------------------------
    local wrote = {has = false, dis = false}

    local function applySpoof()
        local ok = true
        if player:GetAttribute("HasFishingSpeed") ~= true then
            ok = pcall(function() player:SetAttribute("HasFishingSpeed", true) end) and ok
            wrote.has = true
        end
        if player:GetAttribute("DisableFishingSpeed") == true then
            ok = pcall(function() player:SetAttribute("DisableFishingSpeed", false) end) and ok
            wrote.dis = true
        end
        return ok
    end

    local function restoreSpoof()
        if wrote.has then
            pcall(function() player:SetAttribute("HasFishingSpeed", nil) end)
            wrote.has = false
        end
        if wrote.dis then
            pcall(function() player:SetAttribute("DisableFishingSpeed", nil) end)
            wrote.dis = false
        end
    end

    ---------------------------------------------------------------
    -- HITUNGAN PACING
    ---------------------------------------------------------------
    local function effInterval()
        local srv = tele.interval
        if type(srv) ~= "number" or srv ~= srv or srv <= 0 then return nil end
        local manual = X.ffCfg.minInterval
        if type(manual) == "number" and manual > srv then return manual end
        return srv
    end

    -- Jeda terpendek yang masih membuat tangkapan mendarat pada atau
    -- sesudah lastCatch + interval + margin.
    local function pacedFloor()
        local iv = effInterval()
        if not iv or not tele.lastCatch then return nil end
        local remain = tele.lastCatch + iv + X.ffCfg.margin - os.clock() - tele.tail
        if remain < 0 then remain = 0 end
        return remain
    end

    ---------------------------------------------------------------
    -- DAFTAR SCRIPT YANG BOLEH DISENTUH SCALER
    ---------------------------------------------------------------
    local ffScripts = {}
    local ffScriptsAt = 0

    local function buildFfScripts()
        local list = {}
        local ps = player:FindFirstChild("PlayerScripts")
        local s = ps and ps:FindFirstChild("FishingSystem")
        if s then list[s] = true end

        local root = fishingFolder()
        local mods = root and root:FindFirstChild("FishingModules")
        if mods then
            for _, c in ipairs(mods:GetChildren()) do
                if c:IsA("ModuleScript") then list[c] = true end
            end
        end

        ffScripts = list
        ffScriptsAt = os.clock()

        local n = 0
        for _ in pairs(list) do n += 1 end
        return n
    end

    local getCaller = (type(getcallingscript) == "function" and getcallingscript) or nil

    local function callerIsFishing()
        if not getCaller then return false end
        local ok, src = pcall(getCaller)
        if not ok or not src then return false end
        if ffScripts[src] then return true end
        -- PlayerScripts.FishingSystem baru ada sesudah join; segarkan daftar
        -- paling sering sekali per detik.
        if os.clock() - ffScriptsAt > 1 then
            buildFfScripts()
            return ffScripts[src] == true
        end
        return false
    end

    ---------------------------------------------------------------
    -- SCALER task.wait / task.delay (butuh hookfunction + getcallingscript)
    ---------------------------------------------------------------
    local realWait, realDelay
    local ffScalerOk = false   -- false => ffWait/ffDelay jadi passthrough

    local function scaleShort(d)
        local v = d * X.ffCfg.scale
        if v < MIN_WAIT then v = MIN_WAIT end
        if v > d then v = d end
        return v
    end

    local function ffWait(d)
        if not realWait then
            -- jendela teoretis sebelum closure asli tersimpan; tiru durasinya
            -- lewat Heartbeat supaya tidak pernah jadi jeda nol.
            local t = 0
            local target = (type(d) == "number" and d == d and d > 0) and d or 0
            while t < target do
                t += RunService.Heartbeat:Wait()
            end
            return t
        end
        if not (ffOn and ffScalerOk) or type(d) ~= "number" or d ~= d or d <= 0 then
            return realWait(d)
        end
        if not callerIsFishing() then
            return realWait(d)
        end

        if d >= PACED_MIN then
            local floorV = pacedFloor()
            if not floorV then
                -- lantai server belum diketahui: jalankan penuh daripada menebak
                local e = realWait(d)
                tele.lastPaced = os.clock()
                return e
            end
            local v = scaleShort(d)
            if v < floorV then v = floorV end
            if v > d then v = d end
            local e = realWait(v)
            tele.lastPaced = os.clock()
            return e
        end

        return realWait(scaleShort(d))
    end

    local function ffDelay(d, fn, ...)
        if not realDelay then
            return task.defer(fn, ...)
        end
        if not (ffOn and ffScalerOk) or type(d) ~= "number" or d ~= d or d <= 0 then
            return realDelay(d, fn, ...)
        end
        -- jeda panjang di script ini adalah watchdog 12 detik dan retry
        -- kiriman server; biarkan apa adanya.
        if d > 0.6 or not callerIsFishing() then
            return realDelay(d, fn, ...)
        end
        return realDelay(scaleShort(d), fn, ...)
    end

    local function installHook()
        if ffHookReady then return true end

        local hook = (type(hookfunction) == "function" and hookfunction)
            or (type(replaceclosure) == "function" and replaceclosure) or nil

        if not getCaller then
            ffHookNote = "getcallingscript tidak ada - hanya mode paksa cepat"
            return false
        end
        if not hook then
            ffHookNote = "hookfunction tidak ada - hanya mode paksa cepat"
            return false
        end

        buildFfScripts()

        local okW, oW = pcall(hook, task.wait, ffWait)
        if not okW or type(oW) ~= "function" then
            ffHookNote = "hook task.wait gagal - hanya mode paksa cepat"
            return false
        end
        realWait = oW

        local okD, oD = pcall(hook, task.delay, ffDelay)
        if not okD or type(oD) ~= "function" then
            pcall(hook, ffWait, realWait)   -- batalkan hook pertama
            realWait = nil
            ffHookNote = "hook task.delay gagal - hanya mode paksa cepat"
            return false
        end
        realDelay = oD

        -- Uji yield: sebagian executor gagal yield lintas batas C pada
        -- closure hasil hook. Kalau gagal, scaler dimatikan permanen dan
        -- hook hanya meneruskan ke closure asli.
        local testOk, testDone = false, false
        task.spawn(function()
            testOk = pcall(function() realWait(0.05) end)
            testDone = true
        end)
        local waited = 0
        while not testDone and waited < 1 do
            waited += RunService.Heartbeat:Wait()
        end
        if not testOk then
            ffScalerOk = false
            ffHookReady = false
            ffHookNote = "hook tidak bisa yield di executor ini - hanya mode paksa cepat"
            return false
        end

        ffScalerOk = true
        ffHookReady = true
        ffHookNote = "scaler aktif"
        return true
    end

    ---------------------------------------------------------------
    -- TELEMETRY: CatchResult(rarity, nama, id, big, retryAfter, interval)
    -- rarity == nil + retryAfter angka  => server menolak, tangkapan
    -- ditunda dan dikirim ulang sendiri oleh script game.
    ---------------------------------------------------------------
    local function onReject(retryAfter)
        tele.rejects += 1
        tele.clean = 0
        if X.ffCfg.autoTune then
            X.ffCfg.margin = math.clamp(X.ffCfg.margin + 0.15, 0.06, 1.5)
            setFfStatus(string.format(
                "Mancing Cepat: server menolak (tunggu %.1fs) -> margin naik ke %.2fs",
                retryAfter or 0, X.ffCfg.margin), T.warn)
        else
            setFfStatus(string.format(
                "Mancing Cepat: server menolak (tunggu %.1fs) · auto-tune OFF",
                retryAfter or 0), T.warn)
        end
    end

    local function onCatch(pacing)
        local now = os.clock()

        if type(pacing) == "number" and pacing == pacing and pacing > 0 then
            tele.interval = pacing
        end

        if tele.lastCatch then
            local measured = now - tele.lastCatch
            tele.last = measured
            tele.sum += measured
            tele.n += 1
            if not tele.best or measured < tele.best then tele.best = measured end
        end

        if tele.lastPaced then
            local observed = now - tele.lastPaced
            if observed > 0 and observed < 15 then
                tele.tail = math.clamp(tele.tail * 0.75 + observed * 0.25, 0.15, 4)
            end
            tele.lastPaced = nil
        end

        tele.lastCatch = now
        tele.catches += 1
        tele.clean += 1

        if X.ffCfg.autoTune and tele.clean >= 6 then
            tele.clean = 0
            X.ffCfg.margin = math.clamp(X.ffCfg.margin - 0.02, 0.06, 1.5)
        end
    end

    local function attachTelemetry()
        local root = fishingFolder()
        local cr = root and root:FindFirstChild("CatchResult")
        if not cr or not cr:IsA("RemoteEvent") then return false end

        table.insert(connections, cr.OnClientEvent:Connect(function(rarity, _name, _id, _big, retryAfter, pacing)
            if rarity == nil then
                if type(retryAfter) == "number" and retryAfter == retryAfter and retryAfter >= 0 then
                    onReject(retryAfter)
                end
                return
            end
            onCatch(pacing)
        end))
        return true
    end

    task.spawn(function()
        for _ = 1, 30 do
            if attachTelemetry() then return end
            task.wait(1)
        end
    end)

    table.insert(connections, player:GetAttributeChangedSignal("HasFishingSpeed"):Connect(function()
        if ffOn and X.ffCfg.spoof and player:GetAttribute("HasFishingSpeed") ~= true then
            applySpoof()
        end
    end))
    table.insert(connections, player:GetAttributeChangedSignal("DisableFishingSpeed"):Connect(function()
        if ffOn and X.ffCfg.spoof and player:GetAttribute("DisableFishingSpeed") == true then
            applySpoof()
        end
    end))

    ---------------------------------------------------------------
    -- STATUS
    ---------------------------------------------------------------
    local function statusText()
        local iv = effInterval()
        local avg = tele.n > 0 and (tele.sum / tele.n) or nil
        return string.format(
            "Mancing Cepat: %s · %s\nSiklus: terakhir %s · rata-rata %s · terbaik %s · %s ikan/jam\nLantai server %s + margin %.2fs · tangkapan %d · ditolak %d",
            ffOn and "ON" or "OFF",
            ffHookReady and (ffOn and "paksa cepat + scaler" or "scaler siaga") or ffHookNote,
            tele.last and string.format("%.2fs", tele.last) or "-",
            avg and string.format("%.2fs", avg) or "-",
            tele.best and string.format("%.2fs", tele.best) or "-",
            avg and string.format("%.0f", 3600 / avg) or "-",
            iv and string.format("%.3fs", iv) or "belum terbaca",
            X.ffCfg.margin, tele.catches, tele.rejects
        )
    end

    X.ffStatusText = statusText

    local function ffStatusLoop(token)
        while ffOn and token == ffToken and gui.Parent do
            setFfStatus(statusText(), tele.rejects > 0 and T.warn or T.ok)
            task.wait(1)
        end
    end

    ---------------------------------------------------------------
    -- PROFIL
    ---------------------------------------------------------------
    X.ffApplyProfile = function(name)
        if name == "Maksimal" then
            X.ffCfg.scale, X.ffCfg.margin = 0.0, 0.08
        elseif name == "Seimbang" then
            X.ffCfg.scale, X.ffCfg.margin = 0.35, 0.12
        elseif name == "Aman" then
            X.ffCfg.scale, X.ffCfg.margin = 0.7, 0.45
        else
            return false
        end
        X.ffCfg.profile = name
        return true
    end

    addFeature({
        id = "fastFish", name = "Mancing Cepat", page = "fish", kind = "toggle", rowOrder = 10,
        key = nil,
        get = function() return ffOn end,
        run = function()
            ffOn = not ffOn
            ffToken += 1

            if ffOn then
                if X.ffCfg.spoof then applySpoof() end
                installHook()

                local token = ffToken
                task.spawn(function() ffStatusLoop(token) end)

                if X.ffCfg.autoPressAuto then
                    task.spawn(function()
                        local ok, note = ensureGameAuto()
                        toast("Mancing Cepat: " .. note, ok and T.ok or T.warn)
                    end)
                end

                if ffHookReady then
                    toast("Mancing Cepat: ON", T.ok)
                else
                    toast("Mancing Cepat: ON · " .. ffHookNote, T.warn)
                end
            else
                restoreSpoof()
                setFfStatus(statusText(), T.muted)
                toast("Mancing Cepat: OFF", T.muted)
            end
            updateAllRows()
        end
    })

    addFeature({
        id = "fastFishSpoof", name = "Paksa Mode Cepat (atribut)", page = "fish", kind = "toggle", rowOrder = 16,
        key = nil,
        get = function() return X.ffCfg.spoof end,
        run = function()
            X.ffCfg.spoof = not X.ffCfg.spoof
            if ffOn then
                if X.ffCfg.spoof then applySpoof() else restoreSpoof() end
            end
            toast(X.ffCfg.spoof and "Paksa Mode Cepat: ON" or "Paksa Mode Cepat: OFF",
                X.ffCfg.spoof and T.ok or T.muted)
            scheduleSave()
        end
    })

    addFeature({
        id = "fastFishTune", name = "Auto-tune Margin", page = "fish", kind = "toggle", rowOrder = 17,
        key = nil,
        get = function() return X.ffCfg.autoTune end,
        run = function()
            X.ffCfg.autoTune = not X.ffCfg.autoTune
            toast(X.ffCfg.autoTune and "Auto-tune Margin: ON" or "Auto-tune Margin: OFF (margin manual)",
                X.ffCfg.autoTune and T.ok or T.warn)
            scheduleSave()
        end
    })

    addFeature({
        id = "fastFishPressAuto", name = "Nyalakan AUTO Game saat ON", page = "fish", kind = "toggle", rowOrder = 18,
        key = nil,
        get = function() return X.ffCfg.autoPressAuto end,
        run = function()
            X.ffCfg.autoPressAuto = not X.ffCfg.autoPressAuto
            toast(X.ffCfg.autoPressAuto and "Tombol AUTO game ikut dinyalakan" or "Tombol AUTO game dibiarkan manual",
                T.muted)
            scheduleSave()
        end
    })

    addFeature({
        id = "fastFishAuto", name = "Nyalakan AUTO Game Sekarang", page = "fish", kind = "action", rowOrder = 20,
        key = nil,
        run = function()
            task.spawn(function()
                local ok, note = ensureGameAuto()
                toast("AUTO game: " .. note, ok and T.ok or T.warn)
            end)
        end
    })

    addFeature({
        id = "fastFishReset", name = "Reset Statistik Mancing", page = "fish", kind = "action", rowOrder = 22,
        key = nil,
        run = function()
            tele.catches, tele.rejects, tele.clean = 0, 0, 0
            tele.sum, tele.n, tele.last, tele.best = 0, 0, nil, nil
            tele.tail = 1.0
            setFfStatus(statusText(), T.muted)
            toast("Statistik mancing direset", T.muted)
        end
    })
end)()

---------------------------------------------------------------------
-- PENYIMPANAN (writefile / readfile) + EXPORT / IMPORT + MIGRASI
-- Hanya memakai file API executor; tidak mengirim data ke server.
--   map_<PlaceId>.json : waypoint + rekaman (per map)
--   settings.json      : hotkey, pin, animasi, speed, loop, anti AFK, dll (global)
---------------------------------------------------------------------
;(function()
    local FOLDER = "ArchHub"
    local EXPORT_PREFIX = "ARCHHUB1:"
    local unpackValues = table.unpack or unpack

    -- file rekaman versi lama (script sebelum penyimpanan per-map)
    local LEGACY_FOLDER_FILE = FOLDER .. "/recordings_v1.json"
    local LEGACY_FLAT_FILE = "ArchHub_recordings_v1.json"

    local canWrite = type(readfile) == "function" and type(writefile) == "function"
    local clipboardFn = (type(setclipboard) == "function" and setclipboard)
        or (type(toclipboard) == "function" and toclipboard)
        or nil

    Storage.canWrite = canWrite

    -- folder khusus ArchHub (kalau executor mendukung makefolder)
    local useFolder = false
    if canWrite and type(makefolder) == "function" then
        local okF = pcall(function()
            if type(isfolder) ~= "function" or not isfolder(FOLDER) then
                makefolder(FOLDER)
            end
        end)
        useFolder = okF
        if okF and type(isfolder) == "function" then
            local okI, exists = pcall(isfolder, FOLDER)
            useFolder = okI and exists == true
        end
    end

    local pathPrefix = useFolder and (FOLDER .. "/") or "ArchHub_"

    -- data per akun: ArchHub/users/u_<UserId>/ (UserId tetap walau username diganti)
    local userKey = "u_" .. tostring(player.UserId)
    local userPrefix = pathPrefix .. userKey .. "_"
    if useFolder then
        local okU = pcall(function()
            for _, dir in ipairs({FOLDER .. "/users", FOLDER .. "/users/" .. userKey}) do
                if type(isfolder) ~= "function" or not isfolder(dir) then makefolder(dir) end
            end
        end)
        if okU and type(isfolder) == "function" then
            local okI, exists = pcall(isfolder, FOLDER .. "/users/" .. userKey)
            okU = okI and exists == true
        end
        if okU then userPrefix = FOLDER .. "/users/" .. userKey .. "/" end
    end

    local mapFile = userPrefix .. "map_" .. tostring(game.PlaceId) .. ".json"     -- per akun + per map
    local settingsFile = userPrefix .. "settings.json"                             -- per akun
    local importFile = pathPrefix .. "import.txt"
    Storage.userFolder = userPrefix

    local function fileExists(path)
        if type(isfile) == "function" then
            local ok, res = pcall(isfile, path)
            if ok and res == true then return true end
        end
        return (pcall(readfile, path))
    end

    -- akun yang baru pertama kali memakai penyimpanan per akun: salin data lama (global)
    -- sebagai titik awal supaya waypoint/setelan tidak hilang.
    Storage.copiedFromGlobal = false
    if canWrite then
        local pairsToCopy = {
            {pathPrefix .. "map_" .. tostring(game.PlaceId) .. ".json", mapFile},
            {pathPrefix .. "settings.json", settingsFile},
        }
        for _, pr in ipairs(pairsToCopy) do
            if pr[1] ~= pr[2] and not fileExists(pr[2]) and fileExists(pr[1]) then
                local okR, raw = pcall(readfile, pr[1])
                if okR and type(raw) == "string" and raw ~= "" and pcall(writefile, pr[2], raw) then
                    Storage.copiedFromGlobal = true
                end
            end
        end
    end

    -- info file per akun untuk profil (nama terakhir, waktu dipakai)
    Storage.profileFile = userPrefix .. "profile.json"

    local function rnd(n, decimals)
        local m = 10 ^ decimals
        return math.floor(n * m + 0.5) / m
    end

    local function jsonDecode(text)
        local ok, res = pcall(function()
            return HttpService:JSONDecode(text)
        end)
        if ok then return res end
        return nil
    end

    -- CFrame disimpan sebagai posisi + orientasi (6 angka) supaya kecil dan tetap valid
    local function encodeCF(cf)
        local p = cf.Position
        local rx, ry, rz = cf:ToOrientation()
        return {rnd(p.X, 2), rnd(p.Y, 2), rnd(p.Z, 2), rnd(rx, 3), rnd(ry, 3), rnd(rz, 3)}
    end

    local function decodeCF(a)
        return CFrame.new(a[1], a[2], a[3]) * CFrame.fromOrientation(a[4], a[5], a[6])
    end

    local function allNumbers(a, count)
        if type(a) ~= "table" then return false end
        for i = 1, count do
            local v = a[i]
            if type(v) ~= "number" or v ~= v then return false end
        end
        return true
    end

    local function encodeWaypoint(wp)
        return {n = wp.name, c = encodeCF(wp.cframe), f = wp.favorite, d = wp.delay}
    end

    local function decodeWaypoint(obj)
        if type(obj) ~= "table" or not allNumbers(obj.c, 6) then return nil end
        return {
            name = type(obj.n) == "string" and obj.n or "Waypoint",
            cframe = decodeCF(obj.c),
            favorite = obj.f == true,
            delay = math.clamp(tonumber(obj.d) or DEFAULT_DELAY, MIN_DELAY, MAX_DELAY)
        }
    end

    -- frame: {t, x, y, z, rx, ry, rz, moveX, moveZ, jump(0/1), walkSpeed}
    local function encodeFrame(f)
        local p = f.cf.Position
        local rx, ry, rz = f.cf:ToOrientation()
        return {
            rnd(f.t, 3), rnd(p.X, 2), rnd(p.Y, 2), rnd(p.Z, 2),
            rnd(rx, 3), rnd(ry, 3), rnd(rz, 3),
            rnd(f.move.X, 2), rnd(f.move.Z, 2),
            f.jump and 1 or 0, rnd(f.ws, 1)
        }
    end

    local function decodeFrame(a)
        if not allNumbers(a, 11) then return nil end
        return {
            t = a[1],
            cf = CFrame.new(a[2], a[3], a[4]) * CFrame.fromOrientation(a[5], a[6], a[7]),
            move = Vector3.new(a[8], 0, a[9]),
            jump = a[10] == 1,
            ws = a[11]
        }
    end

    local function encodeRecording(rec)
        local frames = {}
        for i, f in ipairs(rec.frames) do
            frames[i] = encodeFrame(f)
        end
        return {n = rec.name, fr = frames}
    end

    local function decodeRecording(obj)
        if type(obj) ~= "table" or type(obj.fr) ~= "table" then return nil end

        local frames = {}
        local lastT = -1
        for _, a in ipairs(obj.fr) do
            local frame = decodeFrame(a)
            if frame and frame.t >= lastT then
                lastT = frame.t
                table.insert(frames, frame)
            end
        end
        if #frames < 2 then return nil end

        return {
            name = type(obj.n) == "string" and obj.n or "Rekaman",
            frames = frames,
            duration = frames[#frames].t
        }
    end

    -- backup file lama satu kali per sesi, sebelum ditimpa
    local backedUp = false
    local function backupOnce()
        if backedUp then return end
        backedUp = true
        pcall(function()
            if fileExists(mapFile) then
                writefile(mapFile .. ".bak", readfile(mapFile))
            end
        end)
    end

    local saveWarned = false

    saveNow = function()
        if not canWrite or X.dead then return false end

        local mapData = {
            version = 1,
            recCounter = recCounter,
            waypoints = {},
            recordings = {}
        }
        for i, wp in ipairs(waypoints) do
            mapData.waypoints[i] = encodeWaypoint(wp)
        end
        for i, rec in ipairs(recordings) do
            mapData.recordings[i] = encodeRecording(rec)
        end

        mapData.auto = {
            grill = autoSpots.grill and encodeCF(autoSpots.grill) or nil,
            cook = autoSpots.cook and encodeCF(autoSpots.cook) or nil,
            fish = autoSpots.fish and encodeCF(autoSpots.fish) or nil,
            toko = autoSpots.toko and encodeCF(autoSpots.toko) or nil,
            event = autoSpots.event and encodeCF(autoSpots.event) or nil,
            eventBack = autoSpots.eventBack and encodeCF(autoSpots.eventBack) or nil
        }

        local settings = {
            version = 1,
            auto = {
                grillTab = autoCfg.grillTab,
                grillInterval = autoCfg.grillInterval,
                cookTab = autoCfg.cookTab,
                cookRecipe = autoCfg.cookRecipe,
                cookPlus = autoCfg.cookPlus,
                cookWait = autoCfg.cookWait,
                clickMode = autoCfg.clickMode,
                rodBack = autoCfg.rodBack,
                bagRefresh = autoCfg.bagRefresh,
                bagSell = autoCfg.bagSell,
                sellMode = autoCfg.sellMode,
                autoBuy = autoCfg.autoBuy,
                buyMinCoins = autoCfg.buyMinCoins,
                buyMode = autoCfg.buyMode,
                buyTimes = autoCfg.buyTimes,
                buyMaxStock = autoCfg.buyMaxStock,
                buyMax = autoCfg.buyMax
            },
            machine = {
                thr = X.mrCfg.thr,
                thrTimeout = X.mrCfg.thrTimeout,
                missOnFail = X.mrCfg.missOnFail,
                precise = X.mrCfg.precise,
                lagMs = X.mrCfg.lagMs,
                leadMs = X.mrCfg.leadMs,
                fpsBoost = X.mrCfg.fpsBoost
            },
            perf = {
                on = X.perfCfg.on,
                fpsCap = X.perfCfg.fpsCap
            },
            crate = {
                stopOn = X.crateCfg.stopOn,
                maxOpen = X.crateCfg.maxOpen,
                keep = X.crateCfg.keep,
                b5Btn = X.crateCfg.b5Btn,
                b5Max = X.crateCfg.b5Max
            },
            fastfish = {
                profile = X.ffCfg.profile,
                scale = X.ffCfg.scale,
                margin = X.ffCfg.margin,
                autoTune = X.ffCfg.autoTune,
                minInterval = X.ffCfg.minInterval,
                spoof = X.ffCfg.spoof,
                autoPressAuto = X.ffCfg.autoPressAuto
            },
            fish = {
                name = X.fishCfg.name, mut = X.fishCfg.mut,
                minW = X.fishCfg.minW, maxW = X.fishCfg.maxW,
                filterView = X.fishCfg.filterView, favTop = X.fishCfg.favTop
            },
            pet = {
                enabled = X.petCfg.enabled,
                autoRod = X.petCfg.autoRod,
                presets = X.petCfg.presets
            },
            luck = {
                enabled = X.luckCfg.enabled,
                threshold = X.luckCfg.threshold,
                linkEvent = X.luckCfg.linkEvent,
                webhook = X.luckCfg.webhook
            },
            gift = {
                autoWrap = X.giftCfg.autoWrap,
                perColor = X.giftCfg.perColor,
                colors = X.giftCfg.colors
            },
            event = {
                activeDur = X.eventCfg.activeDur,
                breakDur = X.eventCfg.breakDur,
                anchor = X.eventCfg.anchor,
                maps = (function()
                    local list = {}
                    for id in pairs(X.eventMaps) do table.insert(list, id) end
                    return list
                end)()
            },
            hotkeys = {},
            pinned = {},
            anim = animEnabled,
            autosave = autosaveEnabled,
            antiAfk = antiAfkEnabled,
            legacyMigrated = legacyMigrated,
            speed = replaySpeed,
            routeLoop = loopEnabled,
            replayLoop = replayLoop,
            nearest = (startMode == "nearest")
        }
        for _, def in ipairs(features) do
            settings.hotkeys[def.id] = def.key and def.key.Name or ""
            if def.pinned then
                settings.pinned[def.id] = true
            end
        end

        backupOnce()

        local ok, err = pcall(function()
            writefile(mapFile, HttpService:JSONEncode(mapData))
            writefile(settingsFile, HttpService:JSONEncode(settings))
        end)

        if not ok then
            if not saveWarned then
                saveWarned = true
                toast("Gagal menyimpan: " .. tostring(err), T.danger)
            end
            return false
        end
        return true
    end

    -- auto-save: ditunda 1 detik supaya banyak perubahan beruntun hanya menulis satu kali
    local saveToken = 0
    scheduleSave = function()
        if not autosaveEnabled or not canWrite or X.dead then return end
        saveToken += 1
        local token = saveToken
        task.delay(1, function()
            if token == saveToken then
                saveNow()
            end
        end)
    end

    -- return: true, jumlahWaypoint, jumlahRekaman | false, alasan
    function Storage.loadMap()
        if not canWrite then return false, "nofs" end
        if not fileExists(mapFile) then return false, "none" end

        local okR, raw = pcall(readfile, mapFile)
        if not okR or type(raw) ~= "string" or raw == "" then return false, "read" end

        local data = jsonDecode(raw)
        if type(data) ~= "table" then return false, "corrupt" end

        local newWaypoints, newRecordings = {}, {}

        if type(data.waypoints) == "table" then
            for _, obj in ipairs(data.waypoints) do
                local wp = decodeWaypoint(obj)
                if wp then table.insert(newWaypoints, wp) end
            end
        end
        if type(data.recordings) == "table" then
            for _, obj in ipairs(data.recordings) do
                local rec = decodeRecording(obj)
                if rec then table.insert(newRecordings, rec) end
            end
        end

        waypoints = newWaypoints
        recordings = newRecordings
        recCounter = math.max(tonumber(data.recCounter) or 0, #newRecordings)
        selected = nil
        recSelected = nil

        autoSpots.grill, autoSpots.cook, autoSpots.fish = nil, nil, nil
        autoSpots.event, autoSpots.eventBack, autoSpots.toko = nil, nil, nil
        if type(data.auto) == "table" then
            if allNumbers(data.auto.grill, 6) then autoSpots.grill = decodeCF(data.auto.grill) end
            if allNumbers(data.auto.cook, 6) then autoSpots.cook = decodeCF(data.auto.cook) end
            if allNumbers(data.auto.fish, 6) then autoSpots.fish = decodeCF(data.auto.fish) end
            if allNumbers(data.auto.toko, 6) then autoSpots.toko = decodeCF(data.auto.toko) end
            if allNumbers(data.auto.event, 6) then autoSpots.event = decodeCF(data.auto.event) end
            if allNumbers(data.auto.eventBack, 6) then autoSpots.eventBack = decodeCF(data.auto.eventBack) end
        end

        return true, #newWaypoints, #newRecordings
    end

    function Storage.loadSettings()
        if not canWrite or not fileExists(settingsFile) then return end

        local okR, raw = pcall(readfile, settingsFile)
        if not okR or type(raw) ~= "string" then return end
        local data = jsonDecode(raw)
        if type(data) ~= "table" then return end

        if type(data.hotkeys) == "table" then
            for _, def in ipairs(features) do
                local v = data.hotkeys[def.id]
                if type(v) == "string" then
                    if v == "" then
                        def.key = nil
                    else
                        local okK, code = pcall(function() return Enum.KeyCode[v] end)
                        if okK and code then
                            def.key = code
                        end
                    end
                end
            end

            -- hindari dua fitur memakai tombol yang sama
            local seen = {}
            for _, def in ipairs(features) do
                if def.key then
                    if seen[def.key] then
                        def.key = nil
                    else
                        seen[def.key] = true
                    end
                end
            end
        end

        if type(data.pinned) == "table" then
            for _, def in ipairs(features) do
                def.pinned = data.pinned[def.id] == true
            end
        end

        if type(data.anim) == "boolean" then animEnabled = data.anim end
        if type(data.autosave) == "boolean" then autosaveEnabled = data.autosave end
        if type(data.antiAfk) == "boolean" then antiAfkEnabled = data.antiAfk end
        if type(data.legacyMigrated) == "boolean" then legacyMigrated = data.legacyMigrated end
        if type(data.routeLoop) == "boolean" then loopEnabled = data.routeLoop end
        if type(data.replayLoop) == "boolean" then replayLoop = data.replayLoop end
        if type(data.nearest) == "boolean" then startMode = data.nearest and "nearest" or "start" end

        if type(data.auto) == "table" then
            local a = data.auto
            local function validTab(v)
                for _, name in ipairs(RARITY_TABS) do
                    if name == v then return true end
                end
                return false
            end
            if validTab(a.grillTab) then autoCfg.grillTab = a.grillTab end
            if validTab(a.cookTab) then autoCfg.cookTab = a.cookTab end
            if type(a.cookRecipe) == "string" then autoCfg.cookRecipe = string.sub(a.cookRecipe, 1, 40) end
            if a.clickMode == "Virtual" or a.clickMode == "Koneksi" then
                autoCfg.clickMode = a.clickMode
            end
            if type(a.rodBack) == "boolean" then autoCfg.rodBack = a.rodBack end
            if type(a.bagRefresh) == "boolean" then autoCfg.bagRefresh = a.bagRefresh end
            if type(a.bagSell) == "boolean" then autoCfg.bagSell = a.bagSell end
            if a.sellMode == "Makanan Saja" or a.sellMode == "Semua + Daging" then autoCfg.sellMode = a.sellMode end
            if type(a.autoBuy) == "boolean" then autoCfg.autoBuy = a.autoBuy end
            local bmc = tonumber(a.buyMinCoins)
            if bmc and bmc == bmc then autoCfg.buyMinCoins = math.max(0, math.floor(bmc)) end
            if a.buyMode == "Borong Semua" or a.buyMode == "Yang Kurang" then autoCfg.buyMode = a.buyMode end
            local bms = tonumber(a.buyMaxStock)
            if bms and bms == bms then autoCfg.buyMaxStock = math.clamp(math.floor(bms), 0, 1000000) end
            local bt = tonumber(a.buyTimes)
            if bt and bt == bt then autoCfg.buyTimes = math.clamp(math.floor(bt), 1, 50) end
            local bm = tonumber(a.buyMax)
            if bm and bm == bm then autoCfg.buyMax = math.clamp(math.floor(bm), 5, 5000) end
            local gi = tonumber(a.grillInterval)
            if gi and gi == gi then autoCfg.grillInterval = math.clamp(gi, 5, 3600) end
            local cw = tonumber(a.cookWait)
            if cw and cw == cw then autoCfg.cookWait = math.clamp(cw, 3, 1800) end
            local cp = tonumber(a.cookPlus)
            if cp and cp == cp then autoCfg.cookPlus = math.clamp(math.floor(cp), 0, 50) end
        end

        if type(data.machine) == "table" then
            local m = data.machine
            if type(m.precise) == "boolean" then X.mrCfg.precise = m.precise end
            if type(m.missOnFail) == "boolean" then X.mrCfg.missOnFail = m.missOnFail end
            local th = tonumber(m.thr)
            if th and th == th then X.mrCfg.thr = math.clamp(th, 0.9, 0.999) end
            local tt = tonumber(m.thrTimeout)
            if tt and tt == tt then X.mrCfg.thrTimeout = math.clamp(tt, 1, 30) end
            local lg = tonumber(m.lagMs)
            if lg and lg == lg then X.mrCfg.lagMs = math.clamp(lg, 0, 30) end
            local lm = tonumber(m.leadMs)
            if lm and lm == lm then X.mrCfg.leadMs = math.clamp(lm, -100, 200) end
            if type(m.fpsBoost) == "boolean" then X.mrCfg.fpsBoost = m.fpsBoost end
        end

        if type(data.perf) == "table" then
            if type(data.perf.on) == "boolean" then X.perfCfg.on = data.perf.on end
            local fc = tonumber(data.perf.fpsCap)
            if fc and fc == fc then X.perfCfg.fpsCap = math.clamp(math.floor(fc), 0, 360) end
        end

        if type(data.crate) == "table" then
            local mo = tonumber(data.crate.maxOpen)
            if mo and mo == mo then X.crateCfg.maxOpen = math.clamp(math.floor(mo), 0, 100000) end
            local kp = tonumber(data.crate.keep)
            if kp and kp == kp then X.crateCfg.keep = math.clamp(math.floor(kp), 0, 100000) end
            if type(data.crate.stopOn) == "string" then X.crateCfg.stopOn = data.crate.stopOn end
            if data.crate.b5Btn == "OPEN 5x" or data.crate.b5Btn == "OPEN 1x" then X.crateCfg.b5Btn = data.crate.b5Btn end
            local b5m = tonumber(data.crate.b5Max)
            if b5m and b5m == b5m then X.crateCfg.b5Max = math.clamp(math.floor(b5m), 0, 100000) end
        end

        if type(data.fastfish) == "table" then
            local ff = data.fastfish
            if ff.profile == "Seimbang" or ff.profile == "Maksimal"
                or ff.profile == "Aman" or ff.profile == "Kustom" then
                X.ffCfg.profile = ff.profile
            end
            local sc = tonumber(ff.scale)
            if sc and sc == sc then X.ffCfg.scale = math.clamp(sc, 0, 1) end
            local mg = tonumber(ff.margin)
            if mg and mg == mg then X.ffCfg.margin = math.clamp(mg, 0.06, 1.5) end
            local mi = tonumber(ff.minInterval)
            if mi and mi == mi and mi >= 0 then X.ffCfg.minInterval = math.clamp(mi, 0, 60) end
            if type(ff.autoTune) == "boolean" then X.ffCfg.autoTune = ff.autoTune end
            if type(ff.spoof) == "boolean" then X.ffCfg.spoof = ff.spoof end
            if type(ff.autoPressAuto) == "boolean" then X.ffCfg.autoPressAuto = ff.autoPressAuto end
        end

        if type(data.fish) == "table" then
            local fcfg = data.fish
            if type(fcfg.name) == "string" then X.fishCfg.name = fcfg.name end
            if fcfg.mut == "Semua" or fcfg.mut == "Bermutasi" or fcfg.mut == "Tidak Bermutasi" then X.fishCfg.mut = fcfg.mut end
            local a, b = tonumber(fcfg.minW), tonumber(fcfg.maxW)
            if a and a == a and a >= 0 then X.fishCfg.minW = a end
            if b and b == b and b >= 0 then X.fishCfg.maxW = b end
            if type(fcfg.filterView) == "boolean" then X.fishCfg.filterView = fcfg.filterView end
            if type(fcfg.favTop) == "boolean" then X.fishCfg.favTop = fcfg.favTop end
        end

        if type(data.pet) == "table" then
            if type(data.pet.enabled) == "boolean" then X.petCfg.enabled = data.pet.enabled end
            if type(data.pet.autoRod) == "boolean" then X.petCfg.autoRod = data.pet.autoRod end
            if type(data.pet.presets) == "table" then
                for k in pairs(X.petCfg.presets) do
                    if type(data.pet.presets[k]) == "string" then X.petCfg.presets[k] = data.pet.presets[k] end
                end
            end
        end

        if type(data.luck) == "table" then
            local lc = data.luck
            if type(lc.enabled) == "boolean" then X.luckCfg.enabled = lc.enabled end
            local th = tonumber(lc.threshold)
            if th and th == th and th >= 1 then X.luckCfg.threshold = th end
            if type(lc.webhook) == "string" then X.luckCfg.webhook = lc.webhook end
            if type(lc.linkEvent) == "boolean" then X.luckCfg.linkEvent = lc.linkEvent end
        end

        if type(data.gift) == "table" then
            local gc = data.gift
            if type(gc.autoWrap) == "boolean" then X.giftCfg.autoWrap = gc.autoWrap end
            local pc = tonumber(gc.perColor)
            if pc and pc == pc then X.giftCfg.perColor = math.clamp(math.floor(pc), 1, 60) end
            if type(gc.colors) == "table" then
                for r in pairs(X.giftCfg.colors) do
                    if type(gc.colors[r]) == "boolean" then X.giftCfg.colors[r] = gc.colors[r] end
                end
            end
        end

        if type(data.event) == "table" then
            local ad = tonumber(data.event.activeDur)
            if ad and ad == ad then X.eventCfg.activeDur = math.clamp(ad, 10, 86400) end
            local bd = tonumber(data.event.breakDur)
            if bd and bd == bd then X.eventCfg.breakDur = math.clamp(bd, 0, 86400) end
            local an = tonumber(data.event.anchor)
            if an and an == an then X.eventCfg.anchor = an end
            if type(data.event.maps) == "table" then
                X.eventMaps = {}
                for _, id in ipairs(data.event.maps) do
                    if type(id) == "string" or type(id) == "number" then
                        X.eventMaps[tostring(id)] = true
                    end
                end
            end
        end

        local sp = tonumber(data.speed)
        if sp and sp == sp then
            replaySpeed = math.clamp(sp, MIN_SPEED, MAX_SPEED)
            speedBox.Text = string.format("%gx", replaySpeed)
        end
    end

    -----------------------------------------------------------------
    -- MIGRASI: rekaman movement dari file versi lama
    -- File lama bersifat global, jadi hanya dimigrasikan sekali (ditandai
    -- legacyMigrated di settings.json). Data Operation lama diabaikan.
    -- File lama tidak dihapus.
    -----------------------------------------------------------------
    local function decodeLegacyRecording(rec)
        if type(rec) ~= "table" or type(rec.frames) ~= "table" then return nil end

        local frames = {}
        local lastT = -1
        for _, f in ipairs(rec.frames) do
            if type(f) == "table" and allNumbers(f.cf, 12) and allNumbers(f.move, 3) then
                local t = tonumber(f.t)
                if t and t == t and t >= lastT then
                    lastT = t
                    table.insert(frames, {
                        t = t,
                        cf = CFrame.new(unpackValues(f.cf, 1, 12)),
                        move = Vector3.new(f.move[1], 0, f.move[3]),
                        jump = f.jump == true,
                        ws = tonumber(f.ws) or 16
                    })
                end
            end
        end
        if #frames < 2 then return nil end

        return {
            name = tostring(rec.name or "Rekaman"),
            frames = frames,
            duration = frames[#frames].t
        }
    end

    local function readLegacyData()
        for _, path in ipairs({LEGACY_FOLDER_FILE, LEGACY_FLAT_FILE}) do
            if fileExists(path) then
                local okR, raw = pcall(readfile, path)
                if okR and type(raw) == "string" and raw ~= "" then
                    local data = jsonDecode(raw)
                    if type(data) == "table" and type(data.recordings) == "table" then
                        return data
                    end
                end
            end
        end
        return nil
    end

    -- return: nil (tidak ada yang dimigrasi) | jumlah rekaman yang dimasukkan
    function Storage.migrateLegacy()
        if not canWrite or legacyMigrated then return nil end

        local data = readLegacyData()
        if not data then return nil end

        local added = 0
        for _, saved in ipairs(data.recordings) do
            local rec = decodeLegacyRecording(saved)
            if rec then
                table.insert(recordings, rec)
                added += 1
            end
        end

        legacyMigrated = true
        recCounter = math.max(recCounter, #recordings)
        if added > 0 and not recSelected then
            recSelected = #recordings
        end
        saveNow() -- simpan hasil migrasi + penanda legacyMigrated sekarang juga
        return added
    end

    function Storage.updateStatus()
        if canWrite then
            storageStatus.Text = "Auto-save: " .. (autosaveEnabled and "ON" or "OFF") .. "\nFile: " .. mapFile
            storageStatus.TextColor3 = T.ok
        else
            storageStatus.Text = "writefile/readfile tidak tersedia di executor ini. Gunakan Export/Import."
            storageStatus.TextColor3 = T.warn
        end
    end

    -- EXPORT: rekaman terpilih -> teks "ARCHHUB1:{...}" (clipboard dan/atau file)
    local function exportSelected()
        local rec = recSelected and recordings[recSelected]
        if not rec then
            toast("Pilih rekaman dulu", T.warn)
            return
        end

        local okE, code = pcall(function()
            return EXPORT_PREFIX .. HttpService:JSONEncode(encodeRecording(rec))
        end)
        if not okE then
            toast("Gagal membuat kode export", T.danger)
            return
        end

        local copied = false
        if clipboardFn then
            copied = pcall(clipboardFn, code)
        end

        local savedPath = nil
        if canWrite then
            local safeName = (string.gsub(rec.name, "[^%w_%-]", "_"))
            local exportPath = pathPrefix .. "export_" .. safeName .. ".txt"
            if pcall(writefile, exportPath, code) then
                savedPath = exportPath
            end
        end

        if copied and savedPath then
            toast("Export: disalin ke clipboard + file " .. savedPath, T.ok)
        elseif copied then
            toast("Export: kode disalin ke clipboard", T.ok)
        elseif savedPath then
            toast("Export: kode disimpan di file " .. savedPath, T.ok)
        else
            toast("Export gagal: clipboard dan writefile tidak tersedia", T.danger)
        end
    end

    -- IMPORT: dari kolom tempel, atau dari file import.txt kalau kolom kosong
    local function importCode()
        local raw = string.match(importBox.Text or "", "^%s*(.-)%s*$") or ""

        if raw == "" then
            if canWrite and fileExists(importFile) then
                local okR, fileText = pcall(readfile, importFile)
                if okR and type(fileText) == "string" then
                    raw = string.match(fileText, "^%s*(.-)%s*$") or ""
                end
            end
            if raw == "" then
                toast("Tempel kode di kolom, atau simpan kode ke " .. importFile, T.warn)
                return
            end
        end

        if string.sub(raw, 1, #EXPORT_PREFIX) ~= EXPORT_PREFIX then
            toast("Kode tidak valid (harus diawali " .. EXPORT_PREFIX .. ")", T.warn)
            return
        end

        local obj = jsonDecode(string.sub(raw, #EXPORT_PREFIX + 1))
        local rec = decodeRecording(obj)
        if not rec then
            toast("Kode rusak atau tidak lengkap", T.danger)
            return
        end

        rec.name = rec.name .. " (import)"
        table.insert(recordings, rec)
        recSelected = #recordings
        importBox.Text = ""

        refreshRec()
        setRecInfo("Diimpor: " .. rec.name .. " (" .. fmtDuration(rec.duration) .. ")")
        toast("Rekaman diimpor: " .. rec.name, T.ok)
        scheduleSave()
    end

    addFeature({
        id = "saveNow", name = "Save Now", page = "rec", kind = "action", rowOrder = 110,
        key = nil,
        run = function()
            if not canWrite then
                toast("writefile/readfile tidak tersedia di executor ini", T.warn)
                return
            end
            if saveNow() then
                toast(string.format("Disimpan: %d waypoint, %d rekaman", #waypoints, #recordings), T.ok)
            else
                toast("Gagal menyimpan (cek izin file executor)", T.danger)
            end
        end
    })

    addFeature({
        id = "loadNow", name = "Load From File", page = "rec", kind = "action", rowOrder = 111,
        key = nil,
        run = function()
            if routeRunning or recording or playing or autoRunning then
                toast("Hentikan rute/rekaman/replay/auto dulu", T.warn)
                return
            end
            local ok, a, b = Storage.loadMap()
            if ok then
                refresh()
                refreshRec()
                setInfo("Selected: none")
                setRecInfo(string.format("Dimuat: %d waypoint, %d rekaman", a, b))
                toast(string.format("Dimuat: %d waypoint, %d rekaman", a, b), T.ok)
            elseif a == "nofs" then
                toast("writefile/readfile tidak tersedia di executor ini", T.warn)
            elseif a == "none" then
                toast("Belum ada file simpan untuk map ini", T.warn)
            else
                toast("File simpan rusak atau tidak terbaca", T.danger)
            end
        end
    })

    addFeature({
        id = "exportRec", name = "Export Selected", page = "rec", kind = "action", rowOrder = 112,
        key = nil,
        run = exportSelected
    })

    addFeature({
        id = "importRec", name = "Import Code", page = "rec", kind = "action", rowOrder = 114,
        key = nil,
        run = importCode
    })

    addFeature({
        id = "autosave", name = "Auto-Save", page = "settings", kind = "toggle", rowOrder = 12,
        key = nil,
        get = function() return autosaveEnabled end,
        run = function()
            autosaveEnabled = not autosaveEnabled
            Storage.updateStatus()
            if canWrite then
                saveNow() -- simpan status toggle ini supaya tidak hilang
            end
            toast(autosaveEnabled and "Auto-save: ON" or "Auto-save: OFF (gunakan Save Now)", T.muted)
        end
    })
end)()

---------------------------------------------------------------------
-- BARIS FITUR
---------------------------------------------------------------------
-- cari fitur lain yang sudah memakai tombol ini
local function keyOwner(keyCode, exceptDef)
    for _, def in ipairs(features) do
        if def ~= exceptDef and def.key == keyCode then
            return def
        end
    end
    return nil
end

updateAllRows = function()
    if refreshHotkeyRows then refreshHotkeyRows() end
    for i = #rowUpdaters, 1, -1 do
        local r = rowUpdaters[i]
        if not r.frame.Parent then
            table.remove(rowUpdaters, i)
        else
            r.update()
        end
    end
end

-- baris fitur: [nama] [pin] [switch / RUN]; hotkey dikelola terpusat di Settings
local function buildFeatureRow(parent, def, layoutOrder)
    local row = make("Frame", parent, {
        Size = UDim2.new(1, -6, 0, 40),
        LayoutOrder = layoutOrder,
        BackgroundColor3 = T.panel
    })
    corner(row, 8)
    stroke(row, T.line, 1, 0)

    make("TextLabel", row, {
        Size = UDim2.new(1, -92, 1, 0),
        Position = UDim2.fromOffset(14, 0),
        BackgroundTransparency = 1,
        Text = def.name,
        TextColor3 = T.text,
        TextSize = 13,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd
    })

    -- kontrol kanan: switch (toggle) atau tombol RUN (action)
    local switch, knob, runBtn
    if def.kind == "toggle" then
        switch = make("TextButton", row, {
            Size = UDim2.fromOffset(40, 20),
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -10, 0.5, 0),
            BackgroundColor3 = T.off,
            Text = "",
            AutoButtonColor = false
        })
        corner(switch, 10)
        knob = make("Frame", switch, {
            Size = UDim2.fromOffset(16, 16),
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, 2, 0.5, 0),
            BackgroundColor3 = T.text,
            BorderSizePixel = 0
        })
        corner(knob, 8)
    else
        runBtn = make("TextButton", row, {
            Size = UDim2.fromOffset(40, 22),
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -10, 0.5, 0),
            BackgroundColor3 = T.accent,
            Text = "RUN",
            TextColor3 = T.dark,
            Font = Enum.Font.GothamBold,
            TextSize = 10
        })
        corner(runBtn, 6)
    end

    local pin = make("TextButton", row, {
        Size = UDim2.fromOffset(24, 24),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -58, 0.5, 0),
        BackgroundTransparency = 1,
        Text = "☆",
        TextColor3 = T.muted,
        Font = Enum.Font.GothamBold,
        TextSize = 16
    })

    local function update()
        pin.Text = def.pinned and "★" or "☆"
        pin.TextColor3 = def.pinned and T.accent or T.muted

        if switch then
            local on = def.get()
            tw(switch, {BackgroundColor3 = on and T.accent or T.off})
            tw(knob, {Position = on and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)})
        end
    end

    local function trigger()
        def.run()
        updateAllRows()
    end

    if switch then
        switch.MouseButton1Click:Connect(trigger)
    else
        runBtn.MouseButton1Click:Connect(trigger)
    end

    pin.MouseButton1Click:Connect(function()
        def.pinned = not def.pinned
        toast(def.name .. (def.pinned and " di-pin" or " dilepas dari pin"), T.muted)
        scheduleSave()
        updateAllRows()
        rebuildPinned()
    end)

    table.insert(rowUpdaters, {frame = row, update = update})
    update()
    return row
end

rebuildPinned = function()
    clearPage(pages.pinned)
    sectionTitle(pages.pinned, "PINNED", 0)

    local n = 0
    for _, def in ipairs(features) do
        if def.pinned then
            n += 1
            buildFeatureRow(pages.pinned, def, n)
        end
    end

    if n == 0 then
        noteLabel(pages.pinned, "Belum ada fitur yang di-pin. Klik ikon ☆ pada sebuah fitur untuk menambahkannya ke sini.", 1, T.muted, 40)
    end
end

-- isi baris fitur ke tiap halaman
do
    local holders = {route = pages.route, rec = recRight, settings = pages.settings, auto = pages.auto,
        fish = pages.fish, amethyst = pages.amethyst, xmas = pages.xmas, notif = pages.notif, pet = pages.pet}
    for _, def in ipairs(features) do
        if holders[def.page] then
            buildFeatureRow(holders[def.page], def, def.rowOrder or def.order)
        end
    end
end

-- PAGE AUTO: status + pengaturan (nilai disimpan lewat sistem penyimpanan)
;(function()
    local page = pages.auto

    local function buildCycleRow(label, order, options, get, set, parent)
        local row = make("Frame", parent or page, {
            Size = UDim2.new(1, -6, 0, 40),
            LayoutOrder = order,
            BackgroundColor3 = T.panel
        })
        corner(row, 8)
        stroke(row, T.line, 1, 0)

        make("TextLabel", row, {
            Size = UDim2.new(1, -140, 1, 0),
            Position = UDim2.fromOffset(14, 0),
            BackgroundTransparency = 1,
            Text = label,
            TextColor3 = T.text,
            TextSize = 13,
            Font = Enum.Font.Gotham,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd
        })

        local btn = make("TextButton", row, {
            Size = UDim2.fromOffset(110, 24),
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -10, 0.5, 0),
            BackgroundColor3 = T.panel2,
            Text = "",
            TextColor3 = T.accent,
            Font = Enum.Font.GothamBold,
            TextSize = 11
        })
        corner(btn, 6)
        stroke(btn, T.line, 1, 0)

        local function update()
            btn.Text = tostring(get())
        end

        btn.MouseButton1Click:Connect(function()
            local current, index = get(), 1
            for i, v in ipairs(options) do
                if v == current then index = i end
            end
            set(options[index % #options + 1])
            scheduleSave()
            updateAllRows()
        end)

        table.insert(rowUpdaters, {frame = row, update = update})
        update()
    end

    local function buildInputRow(label, order, placeholder, get, set, parent)
        local row = make("Frame", parent or page, {
            Size = UDim2.new(1, -6, 0, 40),
            LayoutOrder = order,
            BackgroundColor3 = T.panel
        })
        corner(row, 8)
        stroke(row, T.line, 1, 0)

        make("TextLabel", row, {
            Size = UDim2.new(1, -140, 1, 0),
            Position = UDim2.fromOffset(14, 0),
            BackgroundTransparency = 1,
            Text = label,
            TextColor3 = T.text,
            TextSize = 13,
            Font = Enum.Font.Gotham,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd
        })

        local box = make("TextBox", row, {
            Size = UDim2.fromOffset(110, 24),
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -10, 0.5, 0),
            BackgroundColor3 = T.panel2,
            PlaceholderText = placeholder,
            PlaceholderColor3 = T.muted,
            Text = "",
            TextColor3 = T.text,
            ClearTextOnFocus = false,
            Font = Enum.Font.Code,
            TextSize = 11
        })
        corner(box, 6)
        stroke(box, T.line, 1, 0)

        local function update()
            if not box:IsFocused() then
                box.Text = tostring(get())
            end
        end

        box.FocusLost:Connect(function()
            set(box.Text)
            box.Text = tostring(get())
            scheduleSave()
        end)

        table.insert(rowUpdaters, {frame = row, update = update})
        update()
    end

    sectionTitle(page, "AUTO GRILL & COOK", 0)
    autoStatusLbl = noteLabel(page, "Auto: idle", 3, T.ok, 32)

    local spotInfo = noteLabel(page, "", 4, T.muted, 58)
    table.insert(rowUpdaters, {frame = spotInfo, update = function()
        spotInfo.Text = string.format(
            "Spot: Mancing %s · Grill %s · Cook %s · Toko %s\nSetelah grill/cook, karakter kembali ke Spot Mancing (tanpa itu: ke posisi saat siklus dimulai).",
            autoSpots.fish and "ok" or "kosong",
            autoSpots.grill and "ok" or "kosong",
            autoSpots.cook and "ok" or "kosong",
            autoSpots.toko and "ok" or "kosong"
        )
    end})
    spotInfo.Text = "Spot: Mancing kosong · Grill kosong · Cook kosong"

    buildCycleRow("Metode Klik", 8, {"Koneksi", "Virtual"},
        function() return autoCfg.clickMode end,
        function(v) autoCfg.clickMode = v end)

    sectionTitle(page, "GRILL", 10)
    buildCycleRow("Kategori Grill", 11, RARITY_TABS,
        function() return autoCfg.grillTab end,
        function(v) autoCfg.grillTab = v end)
    buildInputRow("Jeda Grill", 12, "30s / 1m",
        function() return fmtDuration(autoCfg.grillInterval) end,
        function(text)
            local v = parseDuration(text)
            if v then
                autoCfg.grillInterval = math.clamp(v, 5, 3600)
            else
                toast("Jeda tidak valid (contoh: 30s, 1m)", T.warn)
            end
        end)

    sectionTitle(page, "COOK", 20)
    buildCycleRow("Kategori Cook", 21, RARITY_TABS,
        function() return autoCfg.cookTab end,
        function(v) autoCfg.cookTab = v end)
    buildInputRow("Nama Resep", 22, "kosong = kartu pertama",
        function() return autoCfg.cookRecipe end,
        function(text)
            autoCfg.cookRecipe = string.sub(string.match(text, "^%s*(.-)%s*$") or "", 1, 40)
        end)
    buildInputRow("Klik + (tambah jumlah)", 23, "0 - 50",
        function() return autoCfg.cookPlus end,
        function(text)
            local v = tonumber(text)
            if v and v == v then
                autoCfg.cookPlus = math.clamp(math.floor(v), 0, 50)
            else
                toast("Angka tidak valid (0 - 50)", T.warn)
            end
        end)
    buildInputRow("Durasi Sesi Masak", 24, "7m30s",
        function() return fmtDuration(autoCfg.cookWait) end,
        function(text)
            local v = parseDuration(text)
            if v then
                autoCfg.cookWait = math.clamp(v, 3, 1800)
            else
                toast("Waktu tidak valid (contoh: 12s, 1m)", T.warn)
            end
        end)

    sectionTitle(page, "BELI BAHAN", 30)
    noteLabel(page, "Saat muncul 'Bahan kurang': daging kurang = sesi masak dilewati; bahan toko dibeli lalu masak diulang sekali. Menu Toko dibuka dari tempat berdiri; karakter hanya dipindahkan kalau menu gagal dibuka di tempat, dan dipulangkan sesudahnya. Mode Borong Semua: semua bahan di toko diset qty 100 lalu tombol BELI masing-masing ditekan N kali (bersamaan kalau metode klik Koneksi). Mode Yang Kurang: hanya bahan yang kurang, sesuai Maks Beli per Bahan.", 31, T.muted, 72)
    buildInputRow("Coins Minimum (sisa)", 34, "0",
        function() return autoCfg.buyMinCoins end,
        function(text)
            local v = tonumber((string.gsub(text, "[%.,%s]", "")))
            if v and v == v then
                autoCfg.buyMinCoins = math.max(0, math.floor(v))
            else
                toast("Angka tidak valid", T.warn)
            end
        end)
    buildCycleRow("Mode Jual Makanan", 29, {"Makanan Saja", "Semua + Daging"},
        function() return autoCfg.sellMode end,
        function(v) autoCfg.sellMode = v end)
    buildCycleRow("Mode Beli", 36, {"Borong Semua", "Yang Kurang"},
        function() return autoCfg.buyMode end,
        function(v) autoCfg.buyMode = v end)
    buildInputRow("Borong: Klik BELI per Bahan", 37, "10",
        function() return autoCfg.buyTimes end,
        function(text)
            local v = tonumber(text)
            if v and v == v then
                autoCfg.buyTimes = math.clamp(math.floor(v), 1, 50)
            else
                toast("Angka tidak valid (1 - 50)", T.warn)
            end
        end)
    buildInputRow("Borong: Stok Maks per Bahan (0 = bebas)", 38, "5000",
        function() return autoCfg.buyMaxStock end,
        function(text)
            local v = tonumber((string.gsub(text, "[%.,%s]", "")))
            if v and v == v then
                autoCfg.buyMaxStock = math.clamp(math.floor(v), 0, 1000000)
            else
                toast("Angka tidak valid", T.warn)
            end
        end)
    buildInputRow("Maks Beli per Bahan", 35, "500",
        function() return autoCfg.buyMax end,
        function(text)
            local v = tonumber(text)
            if v and v == v then
                autoCfg.buyMax = math.clamp(math.floor(v), 5, 5000)
            else
                toast("Angka tidak valid (5 - 5000)", T.warn)
            end
        end)

    sectionTitle(page, "CRATE BAIT", 138)
    X.crateStatusLbl = noteLabel(page, "Crate: OFF", 139, T.ok, 32)
    buildInputRow("Maks Buka per Sesi (0 = habis)", 141, "0",
        function() return X.crateCfg.maxOpen end,
        function(text)
            local v = tonumber(text)
            if v and v == v then
                X.crateCfg.maxOpen = math.clamp(math.floor(v), 0, 100000)
            else
                toast("Angka tidak valid", T.warn)
            end
        end)
    buildInputRow("Sisakan Crate", 142, "0",
        function() return X.crateCfg.keep end,
        function(text)
            local v = tonumber(text)
            if v and v == v then
                X.crateCfg.keep = math.clamp(math.floor(v), 0, 100000)
            else
                toast("Angka tidak valid", T.warn)
            end
        end)
    buildInputRow("Berhenti Kalau Dapat", 143, "Storm Bait",
        function() return X.crateCfg.stopOn end,
        function(text)
            X.crateCfg.stopOn = string.match(text, "^%s*(.-)%s*$") or ""
            toast(X.crateCfg.stopOn ~= "" and ("Berhenti kalau dapat: " .. X.crateCfg.stopOn) or "Tidak berhenti di bait tertentu", T.muted)
        end)
    noteLabel(page, "Buka Inventory -> tab Bait dulu, lalu nyalakan. Script menekan BUKA CRATE lalu SKIP berulang sampai crate habis / batas tercapai. Hasil tetap diundi game.", 144, T.muted, 44)

    sectionTitle(page, "CRATE OPEN 1x / 5x", 146)
    buildCycleRow("Tombol yang Ditekan", 147, {"OPEN 5x", "OPEN 1x"},
        function() return X.crateCfg.b5Btn end,
        function(v) X.crateCfg.b5Btn = v end)
    buildInputRow("Maks Tekan per Sesi (0 = sampai habis)", 148, "0",
        function() return X.crateCfg.b5Max end,
        function(text)
            local v = tonumber(text)
            if v and v == v then
                X.crateCfg.b5Max = math.clamp(math.floor(v), 0, 100000)
            else
                toast("Angka tidak valid", T.warn)
            end
        end)
    noteLabel(page, "Untuk popup crate yang punya tombol OPEN 1x & OPEN 5x. Buka popup crate-nya dulu, lalu nyalakan. Script menekan tombolnya, men-skip semua animasi, menutup popup hasil, lalu mengulang. Tidak bisa jalan bersamaan dengan Auto Buka Crate Bait.", 149, T.muted, 58)

    sectionTitle(page, "FAVORITE IKAN", 200)
    X.fishStatusLbl = noteLabel(page, "Ikan: siap", 201, T.ok, 20)
    buildInputRow("Cari Nama/Mutasi (kosong = pakai pencarian tas)", 202, "",
        function() return X.fishCfg.name end,
        function(text) X.fishCfg.name = (text:gsub("^%s+", ""):gsub("%s+$", "")) end)
    buildCycleRow("Mutasi", 203, {"Semua", "Bermutasi", "Tidak Bermutasi"},
        function() return X.fishCfg.mut end,
        function(v) X.fishCfg.mut = v end)
    local function kgSetter(field)
        return function(text)
            local t = (text:gsub("[%s,]", ""):gsub("kg$", ""))
            if t == "" then X.fishCfg[field] = 0 return end
            local v = tonumber(t)
            if v and v == v and v >= 0 then X.fishCfg[field] = v else toast("Berat tidak valid (contoh: 1000)", T.warn) end
        end
    end
    buildInputRow("Berat Min (kg, 0 = bebas)", 204, "0", function() return X.fishCfg.minW end, kgSetter("minW"))
    buildInputRow("Berat Max (kg, 0 = bebas)", 205, "0", function() return X.fishCfg.maxW end, kgSetter("maxW"))
    noteLabel(page, "Paling mudah: buka tas -> tab Ikan, ketik di kotak 'Cari ikan / mutasi' milik game (nama ikan atau nama mutasi), lalu tekan tombol ★ FAV ALL / ☆ UNFAV ALL yang muncul di atas bar filter tas. Yang diproses hanya ikan yang tampil & cocok. Kolom Cari di sini dipakai kalau diisi (mengalahkan kotak pencarian game). Tas dibuka otomatis ke tab Ikan, lalu tombol bintang tiap kartu ditekan sambil menggulir ke bawah. Tekan lagi untuk berhenti. Saring Tampilan & Favorit di Atas hanya mengubah tampilan di layarmu. Filter rarity/sort bawaan game tetap bisa dipakai bersamaan.", 211, T.muted, 72)

    sectionTitle(page, "TOOLS", 45)
    noteLabel(page, "Auto Grill dan Auto Cook bisa menyala bersamaan; masing-masing jalan sesuai jadwalnya. Test (1x) menjalankan satu siklus saja.", 48, T.muted, 44)

    -- PAGE EVENT: Amethyst Falls / Christmas / Notifikasi (fungsi baris dipinjam dari tab Auto)
    local ev = pages.amethyst
    sectionTitle(ev, "EVENT AMETHYST FALLS · AZURE", 50)
    X.eventStatusLbl = noteLabel(ev, "Event: mendeteksi...", 51, T.ok, 44)

    local eventSpotInfo = noteLabel(ev, "", 52, T.muted, 32)
    table.insert(rowUpdaters, {frame = eventSpotInfo, update = function()
        eventSpotInfo.Text = string.format(
            "Spot Event %s · Spot Kembali %s (kosong = kembali ke posisi sebelum teleport)",
            autoSpots.event and "ok" or "kosong",
            autoSpots.eventBack and "ok" or "kosong"
        )
    end})
    eventSpotInfo.Text = "Spot Event kosong · Spot Kembali kosong"

    buildInputRow("Durasi Event Aktif", 60, "30m",
        function() return fmtDuration(X.eventCfg.activeDur) end,
        function(text)
            local v = parseDuration(text)
            if v and v >= 10 then
                X.eventCfg.activeDur = v
            else
                toast("Durasi tidak valid (contoh: 30m)", T.warn)
            end
        end, ev)
    buildInputRow("Durasi Istirahat", 61, "30m",
        function() return fmtDuration(X.eventCfg.breakDur) end,
        function(text)
            local v = parseDuration(text)
            if v then
                X.eventCfg.breakDur = v
            else
                toast("Durasi tidak valid (contoh: 30m)", T.warn)
            end
        end, ev)
    buildInputRow("Sinkron: Sisa Event Aktif", 62, "3m32s",
        function() return "" end,
        function(text)
            if string.match(text, "^%s*$") then return end
            local v = parseDuration(text)
            if v and X.eventSyncManual then
                X.eventSyncManual(math.min(v, X.eventCfg.activeDur))
                toast("Jadwal event disinkronkan: sisa " .. fmtDuration(v), T.ok)
            else
                toast("Waktu tidak valid (contoh: 3m32s)", T.warn)
            end
        end, ev)
    noteLabel(ev, "Status event dibaca otomatis dari timer game (panel event atau papan timer di gua). Kalau belum terdeteksi, ketik sisa waktu yang tampil di panel ke kolom Sinkron, atau tekan Sinkron saat event baru mulai. Teleport ditunda selama rute/rekam/replay/siklus grill-cook berjalan.", 63, T.muted, 58)

    ev = pages.xmas
    sectionTitle(ev, "KADO NATAL · ANTAR KE RUMAH", 80)
    X.giftStatusLbl = noteLabel(ev, "Kado: OFF", 81, T.ok, 58)
    buildInputRow("Stok Bungkus per Warna", 84, "5",
        function() return X.giftCfg.perColor end,
        function(text)
            local v = tonumber(text)
            if v and v == v then
                X.giftCfg.perColor = math.clamp(math.floor(v), 1, 60)
            else
                toast("Angka tidak valid (1 - 60)", T.warn)
            end
        end, ev)
    noteLabel(ev, "Alur: cari rumah yang minta warna yang kamu nyalakan -> gerobak dipindah ke depan rumah (Simpan/Letakkan) -> pegang kado -> Taruh Kado -> E di pintu. Kalau kado warna itu habis, ke Meja Bungkus Kado dulu (tas maks 60 total, warna yang diminta rumah didahulukan). Warna yang dimatikan tidak diantar & tidak dibungkus.", 94, T.muted, 72)

    ev = pages.notif
    sectionTitle(ev, "NOTIFIKASI LUCK SERVER", 100)
    X.luckStatusLbl = noteLabel(ev, "Luck server: OFF", 101, T.ok, 58)
    buildInputRow("Ambang Luck Server", 103, "10000000",
        function() return string.format("%d", X.luckCfg.threshold) end,
        function(text)
            local v = tonumber((string.gsub(text, "[%.,%s]", "")))
            if v and v == v and v >= 1 then
                X.luckCfg.threshold = v
            else
                toast("Angka tidak valid (contoh: 10000000)", T.warn)
            end
        end, ev)
    buildInputRow("Webhook Discord (opsional)", 104, "https://discord.com/api/webhooks/...",
        function() return X.luckCfg.webhook ~= "" and "(tersimpan)" or "" end,
        function(text)
            text = string.gsub(text, "^%s+", ""):gsub("%s+$", "")
            if text == "(tersimpan)" then return end
            if text == "" or string.find(text, "^https://") then
                X.luckCfg.webhook = text
                toast(text == "" and "Webhook dihapus" or "Webhook disimpan", T.ok)
            else
                toast("URL webhook harus diawali https://", T.warn)
            end
        end, ev)
    noteLabel(ev, "Cek tiap 10 detik. Notifikasi muncul sekali tiap kali luck naik melewati ambang (muncul lagi kalau sempat turun lalu naik). Kalau tulisan 'belum terbaca', buka Pengaturan -> Statistik sekali. Webhook Discord dipakai supaya notif sampai ke HP walau kamu tidak sedang melihat layar; kosongkan kalau tidak perlu.", 106, T.muted, 72)
    noteLabel(ev, "Combo Auto Event: kalau luck server >= ambang, Auto Teleport Event Amethyst dinyalakan otomatis; kalau 2x cek berturut-turut (sekitar 20 detik) luck di bawah ambang, Auto Event dimatikan dan kalau karakter sedang di gua, ia dipulangkan ke Spot Kembali (atau posisi sebelum teleport). Tetap perlu Spot Event di tab Amethyst Falls. Combo ini jalan walau Notifikasi Luck Server dimatikan.", 109, T.muted, 58)

    ev = pages.pet
    sectionTitle(ev, "AUTO PASANG PET PER LOKASI", 0)
    X.petStatusLbl = noteLabel(ev, "Auto Pet: OFF", 1, T.ok, 44)
    -- PRESET PET LEWAT CARD: pilih lokasi -> klik card pet hasil scan tas.
    -- Maks 2 pet jalan; pet bahu (tidak jalan) cukup 1 pet saja. Nama sama = 1 jenis.
    -- Pet di preset yang tidak terdeteksi di tas tetap tampil abu-abu (bisa diklik untuk batal).
    local PET_LOCS = {
        {key = "amethyst", label = "Gua Amethyst"},
        {key = "natal", label = "Pulau Natal"},
        {key = "other", label = "Lokasi Lain"},
    }
    local petEditKey = "amethyst"
    local petOwnedCache = nil

    local function pNorm(n)
        if X.petNormName then return X.petNormName(n) end
        return (string.lower(tostring(n or "")):gsub("[^%w]", ""))
    end
    local function presetList(key)
        local list = {}
        for part in string.gmatch(X.petCfg.presets[key] or "", "[^,;/+]+") do
            local n = part:gsub("^%s+", ""):gsub("%s+$", "")
            if n ~= "" and #list < 2 then table.insert(list, n) end
        end
        return list
    end
    local function scanOwned()
        local seen, out = {}, {}
        local raw = X.petOwnedList and X.petOwnedList() or {}
        for _, n in ipairs(raw) do
            local k = pNorm(n)
            if k ~= "" and not seen[k] then
                seen[k] = true
                table.insert(out, {name = n, shoulder = X.petIsShoulder and X.petIsShoulder(n) == true})
            end
        end
        petOwnedCache = out
        return out
    end

    local tabRow = make("Frame", ev, {
        Size = UDim2.new(1, -6, 0, 30), LayoutOrder = 4, BackgroundTransparency = 1
    })
    make("UIListLayout", tabRow, {
        FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder
    })
    local petSumLbl = noteLabel(ev, "", 5, T.text, 30)
    local cardGrid = make("Frame", ev, {
        Size = UDim2.new(1, -6, 0, 0), LayoutOrder = 6, BackgroundTransparency = 1,
        AutomaticSize = Enum.AutomaticSize.Y
    })
    make("UIGridLayout", cardGrid, {
        CellSize = UDim2.new(0.5, -4, 0, 40), CellPadding = UDim2.fromOffset(6, 6),
        SortOrder = Enum.SortOrder.LayoutOrder
    })

    local tabBtns = {}
    local refreshCards

    local function setPreset(key, list)
        X.petCfg.presets[key] = table.concat(list, ", ", 1, math.min(2, #list))
        scheduleSave()
    end

    local function togglePet(name, shoulder)
        local key = petEditKey
        local list = presetList(key)
        local nk = pNorm(name)
        for i, v in ipairs(list) do
            if pNorm(v) == nk then
                table.remove(list, i)
                setPreset(key, list)
                refreshCards(false)
                return
            end
        end
        if shoulder then
            if #list > 0 then toast("Pet bahu: preset cukup 1 pet, pilihan lain diganti", T.muted) end
            list = {name}
        else
            -- pet bahu yang sudah dipilih diganti pet jalan ini
            local kept = {}
            for _, v in ipairs(list) do
                if X.petIsShoulder and X.petIsShoulder(v) == true then
                    toast("Pet bahu '" .. v .. "' diganti (pet bahu cukup 1 pet)", T.muted)
                else
                    table.insert(kept, v)
                end
            end
            list = kept
            if #list >= 2 then
                toast("Maksimal 2 pet. Klik card yang terpilih untuk batal dulu", T.warn)
                return
            end
            table.insert(list, name)
        end
        setPreset(key, list)
        refreshCards(false)
    end

    local function makeCard(order, name, state, tag)
        -- state: "sel" terpilih, "off" belum dipilih, "missing" di preset tapi tidak terdeteksi
        local bg = state == "sel" and T.selected or (state == "missing" and T.off or T.panel)
        local b = make("TextButton", cardGrid, {
            LayoutOrder = order, BackgroundColor3 = bg, Text = "", AutoButtonColor = true
        })
        corner(b, 8)
        stroke(b, state == "sel" and T.accent or T.line, state == "sel" and 2 or 1, 0)
        make("TextLabel", b, {
            Size = UDim2.new(1, -12, 0, 20), Position = UDim2.fromOffset(8, 3),
            BackgroundTransparency = 1,
            Text = (state == "sel" and "✓ " or "") .. name,
            TextColor3 = state == "missing" and T.muted or T.text,
            TextSize = 12, Font = Enum.Font.GothamBold,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd
        })
        make("TextLabel", b, {
            Size = UDim2.new(1, -12, 0, 14), Position = UDim2.fromOffset(8, 22),
            BackgroundTransparency = 1, Text = tag,
            TextColor3 = state == "missing" and T.warn or (state == "sel" and T.accent or T.muted),
            TextSize = 10, Font = Enum.Font.Code,
            TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd
        })
        return b
    end

    refreshCards = function(rescan)
        if rescan or not petOwnedCache then scanOwned() end
        for _, c in ipairs(cardGrid:GetChildren()) do
            if c:IsA("GuiObject") then c:Destroy() end
        end
        for _, info in ipairs(PET_LOCS) do
            local btn = tabBtns[info.key]
            if btn then
                local on = info.key == petEditKey
                btn.BackgroundColor3 = on and T.accent or T.panel2
                btn.TextColor3 = on and T.dark or T.text
            end
        end
        local sel = presetList(petEditKey)
        local selSet = {}
        for i, v in ipairs(sel) do selSet[pNorm(v)] = i end
        local ownedSet = {}
        local order = 0
        -- pet preset yang tidak terdeteksi di tas: tetap tampil paling atas (abu-abu)
        for _, p in ipairs(petOwnedCache) do ownedSet[pNorm(p.name)] = true end
        for _, v in ipairs(sel) do
            if not ownedSet[pNorm(v)] then
                order += 1
                local b = makeCard(order, v, "missing", "tidak terdeteksi di tas · klik = batal")
                b.MouseButton1Click:Connect(function() togglePet(v, false) end)
            end
        end
        for _, p in ipairs(petOwnedCache) do
            order += 1
            local idx = selSet[pNorm(p.name)]
            local tag = (p.shoulder and "pet bahu · 1 pet saja" or "pet jalan")
            if idx then tag = "dipilih #" .. idx .. " · " .. tag end
            local b = makeCard(order, p.name, idx and "sel" or "off", tag)
            b.MouseButton1Click:Connect(function() togglePet(p.name, p.shoulder) end)
        end
        if #petOwnedCache == 0 and #sel == 0 then
            order += 1
            makeCard(order, "(belum ada pet)", "missing", "tekan Cek Lokasi & Daftar Pet")
        end
        local locLabel = petEditKey
        for _, info in ipairs(PET_LOCS) do if info.key == petEditKey then locLabel = info.label end end
        petSumLbl.Text = "Preset " .. locLabel .. ": "
            .. (#sel > 0 and table.concat(sel, " + ") or (petEditKey == "other" and "(kosong = pet tidak diubah)" or "(kosong)"))
        if X.petListLbl then
            local names = {}
            for _, p in ipairs(petOwnedCache) do table.insert(names, p.name) end
            X.petListLbl.Text = "Pet di tas (" .. #names .. " jenis): " .. (#names > 0 and table.concat(names, ", ") or "(tidak ada)")
        end
    end
    X.petCardsRefresh = refreshCards

    for i, info in ipairs(PET_LOCS) do
        local b = make("TextButton", tabRow, {
            Size = UDim2.new(0.25, -5, 1, 0), LayoutOrder = i, BackgroundColor3 = T.panel2,
            Text = info.label, TextColor3 = T.text, Font = Enum.Font.GothamBold, TextSize = 11,
            AutoButtonColor = true, TextTruncate = Enum.TextTruncate.AtEnd
        })
        corner(b, 6)
        tabBtns[info.key] = b
        b.MouseButton1Click:Connect(function()
            petEditKey = info.key
            refreshCards(false)
        end)
    end
    local clearB = make("TextButton", tabRow, {
        Size = UDim2.new(0.25, -5, 1, 0), LayoutOrder = 9, BackgroundColor3 = T.panel2,
        Text = "Kosongkan", TextColor3 = T.danger, Font = Enum.Font.GothamBold, TextSize = 11,
        AutoButtonColor = true
    })
    corner(clearB, 6)
    clearB.MouseButton1Click:Connect(function()
        setPreset(petEditKey, {})
        refreshCards(false)
        toast("Preset dikosongkan", T.muted)
    end)

    -- scan otomatis tiap tab Pet dibuka, dan sekali di awal
    ev:GetPropertyChangedSignal("Visible"):Connect(function()
        if ev.Visible then pcall(refreshCards, true) end
    end)
    task.delay(3, function() pcall(refreshCards, true) end)
    X.petListLbl = noteLabel(ev, "Pet di tas: tekan 'Cek Lokasi & Daftar Pet' untuk scan.", 9, T.muted, 30)
    noteLabel(ev, "Pilih lokasi di atas, lalu klik card pet untuk memasukkan ke preset (klik lagi = batal). Maks 2 pet jalan; pet bahu cukup 1 pet (memilih pet bahu mengganti pilihan lain). Pet dengan nama sama dihitung 1. Card abu-abu = pet di preset yang tidak terdeteksi di tas (cek kalau pet hilang). Lokasi dicek tiap 1,5 detik; pet diganti setelah 3 detik di lokasi baru. Caranya sama seperti manual: pegang pet -> popup -> Unequip pet yang bukan preset -> Equip pet preset yang belum terpasang -> tutup popup, lalu alat yang tadi dipegang (rod) dipegang lagi dan tombol Auto rod dinyalakan kalau masih OFF. Ditunda saat grill/cook, Machine Rod, antar kado, rekam, atau replay berjalan. Gua Event dikenali dari Spot Event yang tersimpan di tab Amethyst Falls.", 10, T.muted, 100)

    ev = pages.amethyst
    sectionTitle(ev, "MACHINE ROD · KALIBRASI MUTASI", 70)
    X.machineStatusLbl = noteLabel(ev, "Machine Rod: idle", 71, T.ok, 96)
    buildInputRow("Ambang PERFECT (isi bar)", 77, "0.985",
        function() return X.mrCfg.thr end,
        function(text)
            local v = tonumber((string.gsub(text, ",", ".")))
            if v and v == v then
                X.mrCfg.thr = math.clamp(v, 0.9, 0.999)
            else
                toast("Angka tidak valid (0.9 - 0.999)", T.warn)
            end
        end, ev)
    buildInputRow("Batas Tunggu per Bar (detik)", 78, "6",
        function() return X.mrCfg.thrTimeout end,
        function(text)
            local v = tonumber(text)
            if v and v == v then
                X.mrCfg.thrTimeout = math.clamp(v, 1, 30)
            else
                toast("Angka tidak valid (1 - 30)", T.warn)
            end
        end, ev)
    buildInputRow("Tekan Lebih Awal (ms)", 79, "0",
        function() return X.mrCfg.leadMs end,
        function(text)
            local v = tonumber(text)
            if v and v == v then
                X.mrCfg.leadMs = math.clamp(v, -100, 200)
            else
                toast("Angka tidak valid (-100 - 200)", T.warn)
            end
        end, ev)
    noteLabel(ev, "Nyalakan Auto Kalibrasi, lalu lakukan manual: buka Machine Rod -> pilih rod -> pilih ikan Azure -> Mulai Kalibrasi. Begitu layar bar muncul, 4 bar ditekan otomatis saat paling dekat penuh. STOP hanya ditekan kalau isi bar saat itu >= Ambang PERFECT; kalau puncak ini meleset, script menunggu putaran berikutnya (bar terus bolak-balik). Sesudah Batas Tunggu, ambang turun ke 0.95. Mode Presisi membantu mengarahkan frame ke puncak; FPS tinggi menambah peluang per putaran.", 80, T.muted, 72)

    -- PAGE MANCING: Mancing Cepat (lantai pacing dibaca dari server)
    sectionTitle(pages.settings, "PERFORMA", 72)
    X.perfStatusLbl = noteLabel(pages.settings, "Mode Ringan: OFF", 74, T.ok, 32)
    buildInputRow("Batas FPS (0 = tanpa batas)", 76, "30",
        function() return X.perfCfg.fpsCap end,
        function(text)
            local v = tonumber(text)
            if v and v == v then
                X.perfCfg.fpsCap = math.clamp(math.floor(v), 0, 360)
                if X.perfApplyCap then X.perfApplyCap() end
                scheduleSave()
            else
                toast("Angka tidak valid (0 - 360)", T.warn)
            end
        end, pages.settings)
    noteLabel(pages.settings, "Mode Ringan menurunkan kualitas grafis ke level terendah, mematikan bayangan, ombak & pantulan air, dan mematikan semua efek partikel/asap/api di map, lalu membatasi FPS. Semua nilai aslinya disimpan dan dikembalikan saat dimatikan. Batas FPS butuh executor yang punya setfpscap. Buat hemat CPU paling terasa, pakai juga opsi game sendiri: Pengaturan -> Tampilan -> Sembunyikan pemain lain.", 78, T.muted, 72)

    ev = pages.fish
    sectionTitle(ev, "MANCING CEPAT", 0)
    X.ffStatusLbl = noteLabel(ev, "Mancing Cepat: OFF · lantai server belum terbaca", 1, T.ok, 58)

    buildCycleRow("Profil", 4, {"Seimbang", "Maksimal", "Aman"},
        function() return X.ffCfg.profile end,
        function(v)
            if X.ffApplyProfile and X.ffApplyProfile(v) then
                toast(string.format("Profil %s · skala %.2f · margin %.2fs", v, X.ffCfg.scale, X.ffCfg.margin), T.muted)
            end
        end, ev)
    buildInputRow("Skala Jeda (0 = sependek mungkin)", 5, "0.35",
        function() return string.format("%.2f", X.ffCfg.scale) end,
        function(text)
            local v = tonumber((string.gsub(text, ",", ".")))
            if v and v == v then
                X.ffCfg.scale = math.clamp(v, 0, 1)
                X.ffCfg.profile = "Kustom"
            else
                toast("Angka tidak valid (0 - 1)", T.warn)
            end
        end, ev)
    buildInputRow("Margin Aman (detik)", 6, "0.12",
        function() return string.format("%.2f", X.ffCfg.margin) end,
        function(text)
            local v = tonumber((string.gsub(text, ",", ".")))
            if v and v == v then
                X.ffCfg.margin = math.clamp(v, 0.06, 1.5)
                X.ffCfg.profile = "Kustom"
            else
                toast("Angka tidak valid (0.06 - 1.5)", T.warn)
            end
        end, ev)
    buildInputRow("Interval Minimum (0 = ikut server)", 7, "0",
        function() return string.format("%.2f", X.ffCfg.minInterval) end,
        function(text)
            local v = tonumber((string.gsub(text, ",", ".")))
            if v and v == v and v >= 0 then
                X.ffCfg.minInterval = math.clamp(v, 0, 60)
                toast(v > 0 and string.format("Mancing dibatasi minimal %.2fs per ikan", v)
                    or "Mengikuti lantai server", T.muted)
            else
                toast("Angka tidak valid (0 - 60)", T.warn)
            end
        end, ev)
    noteLabel(ev, "Batas kecepatan ditentukan server, bukan script: tiap tangkapan membawa interval pacing (5 detik tanpa gamepass Fishing Speed, 3,33 detik dengan gamepass). Yang dipangkas di sini hanya jeda sisi client. Kalau permintaan tangkapan mendahului jendela server, game menampilkan 'Menunggu batas waktu mancing' dan mengirim ulang sendiri - ikan tidak hilang, hanya tertunda; Auto-tune Margin akan menaikkan margin sampai tidak terjadi lagi.", 8, T.muted, 86)
    noteLabel(ev, "Cara pakai: pegang rod, nyalakan Mancing Cepat (tombol AUTO game ikut dinyalakan kalau opsinya ON). Siklus pertama jalan panjang kalau belum pernah ada tangkapan di sesi ini - itu normal, lantai server baru terbaca dari tangkapan pertama. Profil Maksimal mengejar lantai server, Aman menyisakan jarak lebih lebar. Akun yang sudah punya gamepass Fishing Speed tidak mendapat tambahan dari Paksa Mode Cepat, hanya dari Skala Jeda.", 9, T.muted, 86)
    noteLabel(ev, "Scaler jeda butuh hookfunction + getcallingscript dari executor. Kalau tidak tersedia, fitur tetap jalan dalam mode paksa cepat saja (atribut) dan statusnya ditulis di baris status.", 10, T.muted, 44)
end)()

---------------------------------------------------------------------
-- PAGE SETTINGS: tombol, hotkey terpusat, catatan
---------------------------------------------------------------------
sectionTitle(pages.settings, "SETTINGS", 0)

-- PROFIL USER: data script tersimpan per akun (UserId)
;(function()
    sectionTitle(pages.settings, "TAMPILAN", 69)
    noteLabel(pages.settings, "Sembunyikan Karakter Sendiri hanya berlaku di layarmu, sama seperti opsi 'Sembunyikan pemain lain' milik game: karaktermu tetap dikirim server, jadi pemain lain tetap melihatmu. Tidak ada cara dari sisi script untuk benar-benar menghilang dari layar pemain lain. Yang ikut hilang untuk orang lain cuma label nama di atas kepala, karena pengaturan itu memang direplikasi game.", 72, T.muted, 72)

    sectionTitle(pages.settings, "PROFIL USER", 80)
    local card = make("Frame", pages.settings, {
        Size = UDim2.new(1, -6, 0, 76),
        LayoutOrder = 81,
        BackgroundColor3 = T.panel2,
    })
    corner(card, 8)
    stroke(card, T.accent, 1, 0.6)
    local avatar = make("ImageLabel", card, {
        Size = UDim2.new(0, 60, 0, 60),
        Position = UDim2.new(0, 8, 0, 8),
        BackgroundColor3 = T.panel,
        Image = "",
    })
    corner(avatar, 30)
    local nameLbl = make("TextLabel", card, {
        Size = UDim2.new(1, -80, 0, 20),
        Position = UDim2.new(0, 76, 0, 8),
        BackgroundTransparency = 1,
        Text = player.DisplayName,
        TextColor3 = T.text,
        TextSize = 15,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    })
    local infoLbl = make("TextLabel", card, {
        Size = UDim2.new(1, -80, 0, 44),
        Position = UDim2.new(0, 76, 0, 28),
        BackgroundTransparency = 1,
        Text = "",
        TextColor3 = T.muted,
        TextSize = 11,
        Font = Enum.Font.Code,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
    })

    local prof = {}
    if Storage.canWrite and Storage.profileFile then
        local okR, raw = pcall(readfile, Storage.profileFile)
        if okR and type(raw) == "string" and raw ~= "" then
            local okJ, d = pcall(function() return HttpService:JSONDecode(raw) end)
            if okJ and type(d) == "table" then prof = d end
        end
    end
    local now = os.time()
    local firstUse = tonumber(prof.firstUse) or now
    local uses = (tonumber(prof.uses) or 0) + 1
    local oldName = type(prof.name) == "string" and prof.name ~= player.Name and prof.name or nil
    if Storage.canWrite and Storage.profileFile then
        pcall(writefile, Storage.profileFile, HttpService:JSONEncode({
            userId = player.UserId, name = player.Name, displayName = player.DisplayName,
            firstUse = firstUse, lastUse = now, uses = uses,
        }))
    end

    infoLbl.Text = string.format("@%s · ID %d\nUmur akun %d hari · dipakai %dx sejak %s%s",
        tostring(player.Name), tonumber(player.UserId) or 0, tonumber(player.AccountAge) or 0, uses, os.date("%d/%m/%Y", firstUse),
        oldName and ("\nNama lama: @" .. oldName) or "")

    noteLabel(pages.settings,
        Storage.canWrite and ("Waypoint, rekaman, dan semua setelan tersimpan khusus akun ini di:\n"
            .. tostring(Storage.userFolder) .. (Storage.copiedFromGlobal and "\n(data lama sudah disalin ke akun ini)" or ""))
        or "writefile/readfile tidak tersedia: setelan tidak bisa disimpan per akun.",
        82, T.muted, 44)

    task.spawn(function()
        local okT, img = pcall(function()
            return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
        end)
        if okT and type(img) == "string" then avatar.Image = img end
    end)
end)()

-- INFO MAP
do
    sectionTitle(pages.settings, "MAP SAAT INI", 90)
    local mapLbl = noteLabel(pages.settings, "", 91, T.text, 44)
    local function updateMapLbl()
        mapLbl.Text = string.format("%s\nPlaceId %d · GameId %d · data disimpan di map_%d.json (per akun)",
            X.mapName(), X.mapInfo.placeId, X.mapInfo.gameId, X.mapInfo.placeId)
    end
    updateMapLbl()
    table.insert(X.mapInfo.onNameChanged, updateMapLbl)
end

do
    local resetBtn = styledButton(pages.settings, "RESET HOTKEYS", T.panel2, T.accent, 34, 100)
    stroke(resetBtn, T.accent, 1, 0.4)
    resetBtn.Size = UDim2.new(1, -6, 0, 34)
    resetBtn.MouseButton1Click:Connect(function()
        for _, def in ipairs(features) do
            def.key = def.defaultKey
        end
        listening = nil
        toast("Semua hotkey dikembalikan ke default", T.ok)
        scheduleSave()
        updateAllRows()
    end)

    sectionTitle(pages.settings, "HOTKEY CONFIGURATION", 102)
    local hotkeyRows = {}
    refreshHotkeyRows = function()
        for _, updater in ipairs(hotkeyRows) do updater() end
    end
    for i, def in ipairs(features) do
        local row = make("Frame", pages.settings, {
            Size = UDim2.new(1, -6, 0, 34), LayoutOrder = 102 + i,
            BackgroundColor3 = T.panel
        })
        corner(row, 7)
        stroke(row, T.line, 1, 0)
        make("TextLabel", row, {
            Size = UDim2.new(1, -94, 1, 0), Position = UDim2.fromOffset(10, 0),
            BackgroundTransparency = 1, Text = def.name, TextColor3 = T.text,
            TextSize = 11, Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd
        })
        local keyButton = make("TextButton", row, {
            Size = UDim2.fromOffset(72, 24), AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -6, 0.5, 0), BackgroundColor3 = T.panel2,
            Text = "—", TextColor3 = T.text, Font = Enum.Font.Code,
            TextSize = 10, AutoButtonColor = true
        })
        corner(keyButton, 6)
        stroke(keyButton, T.line, 1, 0)
        local function updateKey()
            if listening and listening.def == def then
                keyButton.Text = "PRESS KEY"
                keyButton.TextColor3 = T.accent
            else
                keyButton.Text = def.key and def.key.Name or "—"
                keyButton.TextColor3 = def.key and T.text or T.muted
            end
        end
        keyButton.MouseButton1Click:Connect(function()
            local focused = UIS:GetFocusedTextBox()
            if focused then focused:ReleaseFocus() end
            listening = {def = def}
            toast("Tekan tombol untuk " .. def.name .. " · Esc batal · Backspace kosong", T.accent)
            refreshHotkeyRows()
        end)
        table.insert(hotkeyRows, updateKey)
        updateKey()
    end
end

noteLabel(pages.settings, "Semua data tersimpan per akun (UserId). Waypoint dan rekaman per map; hotkey, pin, dan pengaturan per akun di file executor (jika readfile/writefile tersedia). Semua hotkey diatur dari sini.", 999, T.muted, 56)

---------------------------------------------------------------------
-- TAB SIDEBAR + PENCARIAN FITUR
---------------------------------------------------------------------
local tabs = {}
local currentTab = "wp"

local function makeTab(id, text, order)
    local btn = make("TextButton", sidebar, {
        Size = UDim2.new(1, -6, 0, 32),
        LayoutOrder = order,
        BackgroundColor3 = T.panel,
        Text = "",
        AutoButtonColor = false
    })
    corner(btn, 8)

    local grad = make("UIGradient", btn, {
        Color = ColorSequence.new(T.accentDeep, T.accent),
        Rotation = 0,
        Enabled = false
    })

    local bar = make("Frame", btn, {
        Size = UDim2.new(0, 3, 0.6, 0),
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 4, 0.5, 0),
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        Visible = false
    })
    corner(bar, 2)

    local label = make("TextLabel", btn, {
        Size = UDim2.new(1, -24, 1, 0),
        Position = UDim2.fromOffset(18, 0),
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = T.muted,
        TextSize = 13,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left
    })

    tabs[id] = {btn = btn, grad = grad, bar = bar, label = label}

    btn.MouseButton1Click:Connect(function()
        currentTab = id
        if searchBox.Text ~= "" then
            searchBox.Text = ""          -- memicu pencarian -> kembali ke tab ini
        else
            showTab(id)
        end
    end)
end

local function setTabActive(tab, active)
    tab.grad.Enabled = active
    tab.btn.BackgroundColor3 = active and Color3.new(1, 1, 1) or T.panel
    tab.bar.Visible = active
    tab.label.TextColor3 = active and Color3.new(1, 1, 1) or T.muted
end

makeTab("wp", "Waypoint", 1)
makeTab("rec", "Record", 3)
makeTab("auto", "Cook & Grill", 4)
makeTab("fish", "Mancing", 5)
makeTab("amethyst", "Amethyst Falls", 6)
makeTab("xmas", "Christmas", 7)
makeTab("pet", "Pet", 8)
makeTab("notif", "Notifikasi", 9)
makeTab("pinned", "Pinned", 10)
makeTab("settings", "Settings", 11)

showTab = function(name)
    for id, page in pairs(pages) do
        page.Visible = (id == name)
    end
    for id, tab in pairs(tabs) do
        setTabActive(tab, id == name)
    end
    if name == "pinned" then
        rebuildPinned()
    end
end

local function runSearch()
    local q = string.lower(searchBox.Text)
    if q == "" then
        showTab(currentTab)
        return
    end

    clearPage(pages.search)
    sectionTitle(pages.search, "RESULTS", 0)

    local n = 0
    for _, def in ipairs(features) do
        if string.find(string.lower(def.name), q, 1, true) then
            n += 1
            buildFeatureRow(pages.search, def, n)
        end
    end
    if n == 0 then
        noteLabel(pages.search, "Tidak ada fitur yang cocok.", 1, T.muted, 24)
    end

    for id, page in pairs(pages) do
        page.Visible = (id == "search")
    end
end

searchBox:GetPropertyChangedSignal("Text"):Connect(runSearch)

---------------------------------------------------------------------
-- INPUT: HOTKEY
---------------------------------------------------------------------
local function handleListen(input)
    if not listening then return false end
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return false end
    if UIS:GetFocusedTextBox() then return false end

    local def = listening.def
    listening = nil

    local code = input.KeyCode
    if code == Enum.KeyCode.Escape then
        toast("Perubahan hotkey dibatalkan", T.muted)
    elseif code == Enum.KeyCode.Backspace then
        def.key = nil
        toast(def.name .. ": hotkey dikosongkan", T.muted)
        scheduleSave()
    elseif code == Enum.KeyCode.Unknown then
        toast("Tombol tidak dikenali", T.warn)
    else
        local other = keyOwner(code, def)
        if other then
            toast("Tombol " .. code.Name .. " sudah dipakai: " .. other.name, T.warn)
        else
            def.key = code
            toast(def.name .. " → " .. code.Name, T.ok)
            scheduleSave()
        end
    end

    updateAllRows()
    return true
end

table.insert(connections, UIS.InputBegan:Connect(function(input, gameProcessed)
    if handleListen(input) then return end
    if gameProcessed then return end                 -- abaikan kalau input sudah dipakai game/chat
    if UIS:GetFocusedTextBox() then return end       -- abaikan saat sedang mengetik
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end

    for _, def in ipairs(features) do
        if def.key and def.key == input.KeyCode then
            def.run()
            updateAllRows()
            break
        end
    end
end))

---------------------------------------------------------------------
-- DRAG WINDOW (hanya lewat header)
---------------------------------------------------------------------
do
    local dragging, dragStart, startPos

    header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = main.Position
        end
    end)

    table.insert(connections, UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            main.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end))

    table.insert(connections, UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

---------------------------------------------------------------------
-- INIT
---------------------------------------------------------------------
Storage.loadSettings()
do
local loadedOk, loadedA, loadedB = Storage.loadMap()
local migrated = Storage.migrateLegacy()

local initMsg = "ArchHub siap · B minimize · R record · P replay"
local initColor = T.accent
if loadedOk then
    initMsg = string.format("Dimuat: %d waypoint, %d rekaman · ArchHub siap", loadedA, loadedB)
    initColor = T.ok
elseif not Storage.canWrite then
    initMsg = "writefile/readfile tidak tersedia · pakai Export/Import untuk rekaman"
    initColor = T.warn
elseif loadedA == "corrupt" or loadedA == "read" then
    initMsg = "File simpan tidak terbaca, dilewati"
    initColor = T.warn
end

if migrated and migrated > 0 then
    initMsg = string.format("Migrasi: %d rekaman lama dimasukkan ke map ini · ArchHub siap", migrated)
    initColor = T.ok
end

Storage.updateStatus()
showTab("wp")
updateAllRows()
refresh()
refreshRec()
toast(initMsg, initColor)
end