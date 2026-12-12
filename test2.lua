-- ARCHHUB  ·  Cyber Blueprint
-- LOCAL ONLY. No server manipulation.
--
-- Tab Waypoint : simpan / rename / favorite / delete / teleport (tombol atau klik 2x), delay per waypoint
-- Tab Route    : auto route antar waypoint (delay per waypoint, loop)
-- Tab Record   : rekam pergerakan + replay hibrid (Humanoid + koreksi CFrame) + storage + export/import
-- Tab Pinned   : fitur yang kamu pin (klik ikon ☆ di baris fitur)
-- Tab Settings : pengaturan hotkey terpusat, minimize, teleport, animasi UI, Anti AFK, Auto-Save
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
-- Default: B = minimize, N = auto route, R = record, P = replay.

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

-- modul penyimpanan (diisi di bagian PENYIMPANAN)
local Storage = {}

-- forward declaration
local toast, updateAllRows, showTab, refresh, refreshRec, rebuildPinned
local scheduleSave, saveNow, refreshHotkeyRows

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
        elseif routeRunning or playing then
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

make("TextLabel", header, {
    Size = UDim2.fromOffset(220, 12),
    Position = UDim2.fromOffset(17, 28),
    BackgroundTransparency = 1,
    Text = "WAYPOINT · ROUTE · RECORD",
    TextColor3 = T.muted,
    TextSize = 9,
    Font = Enum.Font.Code,
    TextXAlignment = Enum.TextXAlignment.Left
})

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

local sidebar = make("Frame", body, {
    Size = UDim2.new(0, 140, 1, -38),
    Position = UDim2.fromOffset(12, 8),
    BackgroundTransparency = 1
})
make("UIListLayout", sidebar, {
    Padding = UDim.new(0, 6),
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

local deleteBtn = styledButton(wpRight, "DELETE", T.panel, T.danger, 30, 5)
stroke(deleteBtn, T.danger, 1, 0.55)

local wpInfo = make("TextLabel", wpRight, {
    Size = UDim2.new(1, 0, 0, 60),
    LayoutOrder = 6,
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
---------------------------------------------------------------------
-- AUTO GILING + AUTO MASAK
-- Tempel SELURUH blok ini tepat di ATAS bagian "-- AUTO ROUTE (WAYPOINT)".
---------------------------------------------------------------------
local runAction -- dipakai oleh startRoute

do
    local GuiService = game:GetService("GuiService")
    local busy = false

    local function waitFor(seconds, alive, check)
        local t = 0
        while t < seconds and alive() do
            local result = check()
            if result then return result end
            t += task.wait(0.1)
        end
        return nil
    end

    local function pause(seconds, alive)
        waitFor(seconds, alive, function() return false end)
        return alive()
    end

    local function isShown(obj)
        while obj and obj ~= playerGui do
            if obj:IsA("GuiObject") and not obj.Visible then return false end
            if obj:IsA("ScreenGui") and not obj.Enabled then return false end
            obj = obj.Parent
        end
        return obj == playerGui
    end

    -- tekan tombol lewat koneksinya; cadangan: simulasi tap di tengah tombol
    local function press(btn)
        if not btn then return false end

        local fired = false
        if type(getconnections) == "function" then
            for _, signal in ipairs({btn.MouseButton1Click, btn.Activated}) do
                local ok, conns = pcall(getconnections, signal)
                if ok then
                    for _, c in ipairs(conns) do
                        if pcall(function() c:Fire() end) then fired = true end
                    end
                end
                if fired then return true end
            end
        end

        return (pcall(function()
            local vim = game:GetService("VirtualInputManager")
            local pos = btn.AbsolutePosition + btn.AbsoluteSize / 2
            local screen = btn:FindFirstAncestorOfClass("ScreenGui")
            if screen and not screen.IgnoreGuiInset then
                pos += GuiService:GetGuiInset()
            end
            vim:SendMouseButtonEvent(pos.X, pos.Y, 0, true, game, 1)
            task.wait(0.05)
            vim:SendMouseButtonEvent(pos.X, pos.Y, 0, false, game, 1)
        end))
    end

    local function path(root, ...)
        for _, name in ipairs({...}) do
            root = root and root:FindFirstChild(name)
        end
        return root
    end

    -- prompt terdekat dengan nama tertentu
    local function findPrompt(name)
        local char = player.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        if not root then return nil end

        local best, bestDist = nil, math.huge
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj.Name == name and obj:IsA("ProximityPrompt") then
                local part = obj.Parent
                local pos
                if part:IsA("BasePart") then pos = part.Position
                elseif part:IsA("Attachment") then pos = part.WorldPosition
                elseif part:IsA("Model") then pos = part:GetPivot().Position end
                if pos then
                    local d = (pos - root.Position).Magnitude
                    if d < bestDist and d <= obj.MaxActivationDistance + 5 then
                        best, bestDist = obj, d
                    end
                end
            end
        end
        return best
    end

    local function openMenu(promptName, guiName, alive)
        for attempt = 1, 3 do
            if not alive() then return nil end
            local prompt = findPrompt(promptName)
            if prompt then
                if attempt == 1 then
                    pcall(fireproximityprompt, prompt)
                else
                    -- tiru menahan E selama HoldDuration
                    pcall(function() prompt:InputHoldBegin() end)
                    task.wait(prompt.HoldDuration + 0.2)
                    pcall(function() prompt:InputHoldEnd() end)
                end
                local main = waitFor(3, alive, function()
                    local m = path(playerGui, guiName, "Main")
                    return m and isShown(m) and m
                end)
                if main then return main end
            end
            pause(1, alive)
        end
        return nil
    end

    local function closeMenu(main)
        press(path(main, "Header", "CloseBtn"))
    end

    -- GILING: arg = rarity. Kosong = Unknown.
    local function grind(arg, alive)
        local rarity = (arg ~= "" and arg) or "Unknown"
        rarity = rarity:sub(1, 1):upper() .. rarity:sub(2):lower()

        local main = openMenu("GilingPrompt_EDIT", "GrinderMenuUI", alive)
        if not main then return false, "Menu giling tidak terbuka" end

        -- kalau tab tidak ada, JANGAN lanjut (supaya tidak menggiling semua ikan)
        local tab = path(main, "RarityGrid", "Tab_" .. rarity)
        if not tab then
            closeMenu(main)
            return false, "Rarity tidak dikenal: " .. rarity
        end

        press(tab)
        if not pause(0.8, alive) then return false, "Dibatalkan" end
        press(path(main, "Footer", "SelectAllBtn"))
        if not pause(0.8, alive) then return false, "Dibatalkan" end
        press(path(main, "Footer", "GrindBtn"))
        -- menu giling menutup sendiri kalau berhasil
        local closed = waitFor(4, alive, function() return not isShown(main) end)
        if not closed then
            closeMenu(main)
            return false, "Giling gagal (menu tidak menutup), cek stok ikan"
        end
        return true, "Giling " .. rarity .. " dimulai"
    end

    local function clean(text)
        text = string.gsub(text, "<[^>]->", "") -- buang tag RichText
        return string.lower((string.match(text, "^%s*(.-)%s*$")))
    end

    -- kartu resep yang punya label sama persis dengan nama resep
    local function findCard(main, name)
        local list = path(main, "Body", "List")
        if not list then return nil end
        for _, card in ipairs(list:GetChildren()) do
            if card:IsA("GuiObject") and card.Visible and card:FindFirstChild("Controls") then
                for _, d in ipairs(card:GetDescendants()) do
                    if d:IsA("TextLabel") and clean(d.Text) == name then
                        return card
                    end
                end
            end
        end
        return nil
    end

    -- MASAK: arg = "Nama Resep" (= 100) atau "Nama Resep x50"
    local function cook(arg, alive)
        local name, qty = string.match(arg, "^(.-)%s+[xX]%s*(%d+)$")
        name = clean(name or arg)
        qty = math.clamp(tonumber(qty) or 100, 1, 100)
        if name == "" then return false, "Isi nama resep dulu" end

        local main = openMenu("KomporPrompt_EDIT", "RecipeMenuUI", alive)
        if not main then return false, "Menu resep tidak terbuka" end

        -- tab Unknown dulu, baru tab lain kalau resep tidak ada di sana
        local card = nil
        for _, r in ipairs({"Unknown", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Forgotten"}) do
            if card or not alive() then break end
            press(path(main, "TabRow", "Tab_" .. r))
            pause(0.6, alive)
            card = findCard(main, name)
        end

        if not card then
            closeMenu(main)
            return false, "Resep tidak ditemukan: " .. name
        end

        for _ = 2, qty do
            if not alive() then return false, "Dibatalkan" end
            press(path(card, "Controls", "PlusBtn"))
            task.wait(0.1)
        end
        if not pause(0.3, alive) then return false, "Dibatalkan" end
        press(path(card, "Controls", "MasakBtn"))
        pause(1.5, alive)
        closeMenu(main)
        return true, "Masak " .. name .. " x" .. qty .. " dikirim"
    end

    runAction = function(wp, alive)
        local action = wp.action or ""
        if action == "" or busy then return end

        busy = true
        local ok, success, message = pcall(function()
            if action == "grind" then
                return grind(wp.arg or "", alive)
            end
            return cook(wp.arg or "", alive)
        end)
        busy = false

        if not ok then
            toast("Error aksi: " .. tostring(success), T.danger)
        else
            toast(message, success and T.ok or T.warn)
        end
    end

    -----------------------------------------------------------------
    -- UI di kolom kanan tab Waypoint
    -----------------------------------------------------------------
    local NAMES = {[""] = "AKSI: -", grind = "AKSI: GILING", cook = "AKSI: MASAK"}
    local NEXT = {[""] = "grind", grind = "cook", cook = ""}

    local row = make("Frame", wpRight, {
        Size = UDim2.new(1, 0, 0, 30),
        LayoutOrder = 6,
        BackgroundTransparency = 1
    })
    make("UIListLayout", row, {
        FillDirection = Enum.FillDirection.Horizontal,
        Padding = UDim.new(0, 6),
        SortOrder = Enum.SortOrder.LayoutOrder
    })
    local actionBtn = halfButton(row, "AKSI: -", 1, T.panel2, T.accent)
    local testBtn = halfButton(row, "TES AKSI", 2, T.panel2)

    local argBox = make("TextBox", wpRight, {
        Size = UDim2.new(1, 0, 0, 30),
        LayoutOrder = 7,
        BackgroundColor3 = T.panel,
        PlaceholderText = "Rarity / Nama resep",
        PlaceholderColor3 = T.muted,
        Text = "",
        TextColor3 = T.text,
        ClearTextOnFocus = false,
        Font = Enum.Font.Code,
        TextSize = 11
    })
    corner(argBox, 8)
    stroke(argBox, T.line, 1, 0)

    wpInfo.LayoutOrder = 8
    wpInfo.Size = UDim2.new(1, 0, 0, 28)

    local function sync()
        local wp = selected and waypoints[selected]
        actionBtn.Text = NAMES[(wp and wp.action) or ""] or "AKSI: -"
        if not argBox:IsFocused() then
            argBox.Text = (wp and wp.arg) or ""
        end
    end

    local oldRefresh = refresh
    refresh = function()
        oldRefresh()
        sync()
    end

    actionBtn.MouseButton1Click:Connect(function()
        local wp = selected and waypoints[selected]
        if not wp then toast("Pilih waypoint dulu", T.warn) return end
        wp.action = NEXT[wp.action or ""] or ""
        wp.arg = (wp.action == "grind") and "Unknown" or ""
        sync()
        scheduleSave()
    end)

    argBox.FocusLost:Connect(function()
        local wp = selected and waypoints[selected]
        if not wp then return end
        wp.arg = argBox.Text
        scheduleSave()
    end)

    testBtn.MouseButton1Click:Connect(function()
        local wp = selected and waypoints[selected]
        if not wp or (wp.action or "") == "" then
            toast("Pilih waypoint dan aksinya dulu", T.warn)
            return
        end
        task.spawn(runAction, wp, function() return gui.Parent ~= nil end)
    end)
end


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
    if recording or playing then
        toast("Hentikan rekaman/replay dulu", T.warn)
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

                task.wait(0.8)
                runAction(wp, alive)
                if not alive() then break end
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
do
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
end

-- maximize: toggle antara maximize dan normal (kalau sedang minimize -> normal)
maxBtn.MouseButton1Click:Connect(function()
    if mode == "normal" then
        applyMode("max")
    else
        applyMode("normal")
    end
end)

-- close: hentikan semuanya, simpan, putus koneksi, hapus GUI
closeBtn.MouseButton1Click:Connect(function()
    routeRunning = false
    routeToken += 1
    stopRecording("Tersimpan")
    stopPlayback("")
    if saveNow then saveNow() end
    for _, c in ipairs(connections) do
        c:Disconnect()
    end
    gui:Destroy()
end)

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

-- Route
addFeature({
    id = "route", name = "Auto Route", page = "route", kind = "toggle",
    key = Enum.KeyCode.N,
    get = function() return routeRunning end,
    run = toggleRoute
})
addFeature({
    id = "routeLoop", name = "Loop Route", page = "route", kind = "toggle",
    key = nil,
    get = function() return loopEnabled end,
    run = function()
        loopEnabled = not loopEnabled
        scheduleSave()
    end
})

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
do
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
end

---------------------------------------------------------------------
-- PENYIMPANAN (writefile / readfile) + EXPORT / IMPORT + MIGRASI
-- Hanya memakai file API executor; tidak mengirim data ke server.
--   map_<PlaceId>.json : waypoint + rekaman (per map)
--   settings.json      : hotkey, pin, animasi, speed, loop, anti AFK, dll (global)
---------------------------------------------------------------------
do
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
    local mapFile = pathPrefix .. "map_" .. tostring(game.PlaceId) .. ".json"     -- per map
    local settingsFile = pathPrefix .. "settings.json"                             -- global
    local importFile = pathPrefix .. "import.txt"

    local function fileExists(path)
        if type(isfile) == "function" then
            local ok, res = pcall(isfile, path)
            if ok and res == true then return true end
        end
        return (pcall(readfile, path))
    end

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
        return {n = wp.name, c = encodeCF(wp.cframe), f = wp.favorite, d = wp.delay, a = wp.action, g = wp.arg}
    end

    local function decodeWaypoint(obj)
        if type(obj) ~= "table" or not allNumbers(obj.c, 6) then return nil end
        return {
            name = type(obj.n) == "string" and obj.n or "Waypoint",
            cframe = decodeCF(obj.c),
            favorite = obj.f == true,
            delay = math.clamp(tonumber(obj.d) or DEFAULT_DELAY, MIN_DELAY, MAX_DELAY),
            action = type(obj.a) == "string" and obj.a or "",
            arg = type(obj.g) == "string" and obj.g or ""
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
        if not canWrite then return false end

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

        local settings = {
            version = 1,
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
        if not autosaveEnabled or not canWrite then return end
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
            if routeRunning or recording or playing then
                toast("Hentikan rute/rekaman/replay dulu", T.warn)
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
end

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
    local holders = {route = pages.route, rec = recRight, settings = pages.settings}
    for _, def in ipairs(features) do
        if holders[def.page] then
            buildFeatureRow(holders[def.page], def, def.rowOrder or def.order)
        end
    end
end

---------------------------------------------------------------------
-- PAGE SETTINGS: tombol, hotkey terpusat, catatan
---------------------------------------------------------------------
sectionTitle(pages.settings, "SETTINGS", 0)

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

noteLabel(pages.settings, "Waypoint dan rekaman tersimpan per map; hotkey, pin, dan pengaturan tersimpan global di file executor (jika readfile/writefile tersedia). Semua hotkey diatur dari sini.", 999, T.muted, 56)

---------------------------------------------------------------------
-- TAB SIDEBAR + PENCARIAN FITUR
---------------------------------------------------------------------
local tabs = {}
local currentTab = "wp"

local function makeTab(id, text, order)
    local btn = make("TextButton", sidebar, {
        Size = UDim2.new(1, 0, 0, 38),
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
makeTab("route", "Route", 2)
makeTab("rec", "Record", 3)
makeTab("pinned", "Pinned", 4)
makeTab("settings", "Settings", 5)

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
local loadedOk, loadedA, loadedB = Storage.loadMap()
local migrated = Storage.migrateLegacy()

local initMsg = "ArchHub siap · B minimize · N route · R record · P replay"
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