-- ARCHHUB  ·  Cyber Blueprint
-- LOCAL ONLY. Session-only; no server manipulation.
--
-- Tab Waypoint : simpan / rename / favorite / delete / teleport (tombol atau klik 2x), delay per waypoint
-- Tab Route    : auto route antar waypoint (delay per waypoint, loop)
-- Tab Record   : Movement Recorder dan Operation Recorder terpisah + replay masing-masing
-- Tab Pinned   : fitur yang kamu pin (klik ikon ☆ di baris fitur)
-- Tab Settings : pengaturan hotkey terpusat, minimize ikon, teleport, animasi UI, auto-save
-- PENYIMPANAN  : waypoint, rekaman, hotkey, dan pin disimpan otomatis ke file (writefile)
--                dan dimuat lagi saat script dieksekusi. Tersedia juga Export/Import kode.
--
-- HOTKEY KUSTOM: klik kotak hotkey di baris fitur, lalu tekan tombol baru.
--   Esc = batal, Backspace = kosongkan. Atur semua hotkey dari tab Settings.
-- Default: B = minimize, N = auto route, R/P = Movement Record/Replay, O/L = Operation Record/Replay.

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")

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
local MOUSE_MOVE_INTERVAL = 0.02 -- rekam hingga 50 titik mouse per detik
local CURSOR_CORRECTION_INTERVAL = 0 -- 0 = koreksi setiap RenderStep selama replay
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
local features = {} -- forward declaration untuk filter hotkey ArchHub dari rekaman operasi
local animEnabled = true
local autosaveEnabled = true

-- rute waypoint
local routeRunning = false
local routeToken = 0
local routeIndex = nil
local loopEnabled = false

-- recorder
local recordings = {}
local recSelected = nil
local operationRecording = false
local operationPlaying = false
local operationPlayToken = 0
local operationPlayBound = false
local operationElapsed = 0
local operationConn = nil
local currentOperationOnly = nil
local recCounter = 0
local recording = false
local playing = false
local paused = false
local playToken = 0
local replayLoop = false
local startMode = "start"     -- "start" | "nearest"
local replaySpeed = 1

-- forward declaration
local toast, updateAllRows, showTab, refresh, refreshRec, rebuildPinned, scheduleSave, saveNow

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

local gui = Instance.new("ScreenGui")
gui.Name = "ArchHub"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = player:WaitForChild("PlayerGui")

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

-- Ikon mini ArchHub: ditampilkan saat dashboard diminimalkan.
local miniIcon = make("TextButton", gui, {
    Name = "ArchHubMiniIcon",
    Size = UDim2.fromOffset(54, 54),
    Position = UDim2.fromOffset(20, 120),
    BackgroundColor3 = T.panel,
    Text = "A",
    TextColor3 = T.accent,
    Font = Enum.Font.GothamBlack,
    TextSize = 27,
    AutoButtonColor = false,
    Visible = false,
    ZIndex = 100
})
corner(miniIcon, 18)
stroke(miniIcon, T.accent, 2, 0.12)
make("UIGradient", miniIcon, {
    Color = ColorSequence.new(T.bg2, T.panel2),
    Rotation = 45
})
local miniDot = make("Frame", miniIcon, {
    Size = UDim2.fromOffset(7, 7),
    Position = UDim2.new(1, -12, 0, 8),
    BackgroundColor3 = T.ok,
    BorderSizePixel = 0,
    ZIndex = 101
})
corner(miniDot, 4)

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
local footer = make("Frame", body, {
    Size = UDim2.new(1, 0, 0, 22),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 0, 1, 0),
    BackgroundTransparency = 1
})

local footerLabel = make("TextLabel", footer, {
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
noteLabel(recRight, "MODE: TERPISAH · [MOVE] hanya jalur karakter. [OP] hanya keyboard/mouse. Pilih rekaman lalu tekan Replay yang sesuai; Operation memerlukan VirtualInputManager.", 103, T.accent, 42)

sectionTitle(recRight, "STORAGE", 104)
local storageStatus = noteLabel(recRight, "Storage: memeriksa...", 105, T.muted, 44)

-- kolom tempel kode import
local importRow = make("Frame", recRight, {
    Size = UDim2.new(1, -6, 0, 34),
    LayoutOrder = 113,
    BackgroundColor3 = T.panel
})
corner(importRow, 8)
stroke(importRow, T.line, 1, 0)
local importBox = make("TextBox", importRow, {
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
            Text = (rec.type == "operation" and "[OP] " or (rec.type == "combined" and "[LEGACY COMBO] " or "[MOVE] ")) .. rec.name .. "  ·  " .. fmtDuration(rec.duration) .. (rec.type == "operation" and (" · " .. tostring(#(rec.operations or {})) .. " aksi") or ""),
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
local currentOperations = nil
local recElapsed, recLastSample, recJumpFlag = 0, 0, false
local recConn, recStateConn = nil, nil
local lastMouseSample = 0

local function pointerOverArchHub(x, y)
    if not main or not main.Visible then return false end
    local p, z = main.AbsolutePosition, main.AbsoluteSize
    return x >= p.X and x <= p.X + z.X and y >= p.Y and y <= p.Y + z.Y
end

-- Koordinat mouse disimpan relatif terhadap viewport game (0..1), bukan
-- pixel absolut. Ini menghindari offset titlebar/window dan perubahan ukuran.
local function getViewportMetrics()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local inset = Vector2.zero
    pcall(function()
        local topLeft = GuiService:GetGuiInset()
        inset = topLeft
    end)
    return vp, inset
end

local function normalizeMousePosition(x, y)
    local vp, inset = getViewportMetrics()
    local nx = math.clamp((tonumber(x) or 0) - inset.X, 0, math.max(vp.X - 1, 1)) / math.max(vp.X, 1)
    local ny = math.clamp((tonumber(y) or 0) - inset.Y, 0, math.max(vp.Y - 1, 1)) / math.max(vp.Y, 1)
    return nx, ny
end

local function denormalizeMousePosition(op)
    -- Rekaman lama tidak memiliki nx/ny; tetap diputar menggunakan pixel lama.
    if type(op.nx) ~= "number" or type(op.ny) ~= "number" then
        return tonumber(op.x) or 0, tonumber(op.y) or 0
    end
    local vp, inset = getViewportMetrics()
    local x = inset.X + math.clamp(op.nx, 0, 1) * math.max(vp.X - 1, 1)
    local y = inset.Y + math.clamp(op.ny, 0, 1) * math.max(vp.Y - 1, 1)
    return math.floor(x + 0.5), math.floor(y + 0.5)
end

local function addOperation(op)
    if not operationRecording or not currentOperationOnly then return end
    op.t = math.max(0, operationElapsed)
    table.insert(currentOperationOnly, op)
end

local function addMouseOperation(op, x, y)
    op.x, op.y = x, y -- simpan raw untuk kompatibilitas/diagnostik
    op.nx, op.ny = normalizeMousePosition(x, y)
    addOperation(op)
end

-- Tangkap input yang benar-benar diterima game; input UI ArchHub dan text box diabaikan.
table.insert(connections, UIS.InputBegan:Connect(function(input, gameProcessed)
    if not operationRecording or gameProcessed or UIS:GetFocusedTextBox() then return end
    local typ = input.UserInputType
    if typ == Enum.UserInputType.Keyboard then
        local isArchHubHotkey = false
        for _, def in ipairs(features) do
            if def.key and def.key == input.KeyCode then isArchHubHotkey = true break end
        end
        if not isArchHubHotkey and input.KeyCode ~= Enum.KeyCode.Unknown then
            addOperation({k = "key", key = input.KeyCode.Name, down = true})
        end
    elseif typ == Enum.UserInputType.MouseButton1 or typ == Enum.UserInputType.MouseButton2 then
        local pos = UIS:GetMouseLocation()
        if not pointerOverArchHub(pos.X, pos.Y) then
            addMouseOperation({k = "button", button = (typ == Enum.UserInputType.MouseButton1) and 0 or 1, down = true}, pos.X, pos.Y)
        end
    end
end))

table.insert(connections, UIS.InputEnded:Connect(function(input, gameProcessed)
    if not operationRecording or UIS:GetFocusedTextBox() then return end
    local typ = input.UserInputType
    if typ == Enum.UserInputType.Keyboard then
        local isArchHubHotkey = false
        for _, def in ipairs(features) do
            if def.key and def.key == input.KeyCode then isArchHubHotkey = true break end
        end
        if not isArchHubHotkey and input.KeyCode ~= Enum.KeyCode.Unknown then
            addOperation({k = "key", key = input.KeyCode.Name, down = false})
        end
    elseif typ == Enum.UserInputType.MouseButton1 or typ == Enum.UserInputType.MouseButton2 then
        local pos = UIS:GetMouseLocation()
        if not pointerOverArchHub(pos.X, pos.Y) then
            addMouseOperation({k = "button", button = (typ == Enum.UserInputType.MouseButton1) and 0 or 1, down = false}, pos.X, pos.Y)
        end
    end
end))

table.insert(connections, UIS.InputChanged:Connect(function(input, gameProcessed)
    if not operationRecording then return end
    local typ = input.UserInputType
    if typ == Enum.UserInputType.MouseMovement then
        local pos = UIS:GetMouseLocation()
        if not pointerOverArchHub(pos.X, pos.Y) and operationElapsed - lastMouseSample >= MOUSE_MOVE_INTERVAL then
            lastMouseSample = operationElapsed
            addMouseOperation({k = "move"}, pos.X, pos.Y)
        end
    elseif typ == Enum.UserInputType.MouseWheel then
        local pos = UIS:GetMouseLocation()
        if not pointerOverArchHub(pos.X, pos.Y) then
            addMouseOperation({k = "scroll", delta = input.Position.Z}, pos.X, pos.Y)
        end
    end
end))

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
    currentOperations = nil

    if frames and #frames >= 2 then
        recCounter += 1
        local rec = {
            name = "Rekaman " .. recCounter,
            type = "movement",
            frames = frames,
            operations = {},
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
    if operationRecording or operationPlaying then
        toast("Hentikan Operation Recorder/replay dulu", T.warn)
        return
    end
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
    currentOperations = nil
    recElapsed, recLastSample, recJumpFlag = 0, 0, false
    lastMouseSample = 0

    -- tandai lompatan lewat perubahan state Humanoid
    recStateConn = hum.StateChanged:Connect(function(_, newState)
        if newState == Enum.HumanoidStateType.Jumping then
            recJumpFlag = true
        end
    end)

    sampleFrame(0)
    updateAllRows()
    setRecInfo("Merekam Movement saja...")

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
-- OPERATION RECORDER: TERPISAH DARI MOVEMENT
---------------------------------------------------------------------
local fireRecordedOperation

local function stopOperationRecording(message)
    if not operationRecording then return end
    operationRecording = false
    if operationConn then operationConn:Disconnect() operationConn = nil end

    local ops = currentOperationOnly or {}
    currentOperationOnly = nil
    local duration = operationElapsed
    if #ops > 0 then
        recCounter += 1
        local rec = {
            type = "operation",
            name = "Operation " .. recCounter,
            frames = {},
            operations = ops,
            duration = duration
        }
        table.insert(recordings, rec)
        recSelected = #recordings
        setRecInfo((message or "Operation tersimpan") .. ": " .. rec.name .. " (" .. fmtDuration(duration) .. ")")
        toast("Operation tersimpan: " .. rec.name, T.ok)
        scheduleSave()
    else
        setRecInfo("Operation kosong, tidak disimpan")
    end
    setRecStatus("Idle")
    updateAllRows()
    refreshRec()
end

local function startOperationRecording()
    if operationRecording then return end
    if recording or playing or operationPlaying then
        toast("Hentikan recorder/replay lain dulu", T.warn)
        return
    end
    if routeRunning then
        toast("Hentikan rute waypoint dulu", T.warn)
        return
    end
    operationRecording = true
    currentOperationOnly = {}
    operationElapsed = 0
    lastMouseSample = 0
    operationConn = RunService.Heartbeat:Connect(function(dt)
        if not operationRecording then return end
        operationElapsed += dt
        setRecStatus(string.format("● Operation %s · %d aksi", fmtDuration(operationElapsed), #currentOperationOnly))
    end)
    setRecInfo("Merekam Operation saja: keyboard + mouse")
    setRecStatus("● Operation Recording")
    updateAllRows()
end

local function toggleOperationRecording()
    if operationRecording then
        stopOperationRecording("Operation tersimpan")
    else
        startOperationRecording()
    end
end

local function stopOperationPlayback(message)
    if not operationPlaying then return end
    operationPlaying = false
    operationPlayToken += 1
    if operationPlayBound then
        operationPlayBound = false
        RunService:UnbindFromRenderStep("ArchHubOperationReplay")
    end
    setRecStatus(message or "Operation replay dihentikan")
    updateAllRows()
end

local function startOperationPlayback(rec)
    if operationPlaying or playing or recording or operationRecording then
        toast("Hentikan aktivitas recorder/replay lain dulu", T.warn)
        return
    end
    if routeRunning then
        toast("Hentikan rute waypoint dulu", T.warn)
        return
    end
    local ops = rec.operations or {}
    if #ops == 0 then
        toast("Rekaman Operation kosong", T.warn)
        return
    end
    local vimgr
    pcall(function() vimgr = game:GetService("VirtualInputManager") end)
    if not vimgr then
        toast("VirtualInputManager tidak tersedia", T.danger)
        return
    end

    operationPlaying = true
    operationPlayToken += 1
    local token = operationPlayToken
    local elapsed, opIndex, cursorIndex = 0, 1, 1
    local cursorMoves = {}
    for _, op in ipairs(ops) do
        if op.k == "move" then table.insert(cursorMoves, op) end
    end

    local function step(dt)
        if not operationPlaying or token ~= operationPlayToken then return end
        if paused then return end
        elapsed += dt * replaySpeed

        while opIndex <= #ops and ops[opIndex].t <= elapsed do
            local op = ops[opIndex]
            if op.k ~= "move" then fireRecordedOperation(op) end
            opIndex += 1
        end

        if #cursorMoves > 0 then
            while cursorIndex < #cursorMoves and cursorMoves[cursorIndex + 1].t <= elapsed do
                cursorIndex += 1
            end
            local a, b = cursorMoves[cursorIndex], cursorMoves[cursorIndex + 1]
            if a then
                local target = a
                if b and type(a.nx) == "number" and type(b.nx) == "number" then
                    local span = b.t - a.t
                    local alpha = span > 0 and math.clamp((elapsed - a.t) / span, 0, 1) or 0
                    target = {nx = a.nx + (b.nx - a.nx) * alpha, ny = a.ny + (b.ny - a.ny) * alpha}
                end
                local x, y = denormalizeMousePosition(target)
                pcall(function() vimgr:SendMouseMoveEvent(x, y, game) end)
            end
        end

        setRecStatus(string.format("▶ Operation %s / %s · %gx", fmtDuration(elapsed), fmtDuration(rec.duration), replaySpeed))
        if elapsed >= rec.duration and opIndex > #ops then
            if replayLoop then
                elapsed, opIndex, cursorIndex = 0, 1, 1
            else
                stopOperationPlayback("Operation replay selesai")
            end
        end
    end

    setRecInfo("Operation Replay: " .. rec.name)
    updateAllRows()
    operationPlayBound = true
    RunService:BindToRenderStep("ArchHubOperationReplay", Enum.RenderPriority.Input.Value + 1, step)
end

local function toggleOperationPlayback()
    if operationPlaying then
        stopOperationPlayback("Operation replay dihentikan")
        return
    end
    local rec = recSelected and recordings[recSelected]
    if not rec or rec.type ~= "operation" then
        toast("Pilih rekaman [OP] terlebih dahulu", T.warn)
        return
    end
    startOperationPlayback(rec)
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

fireRecordedOperation = function(op)
    local vimgr
    pcall(function() vimgr = game:GetService("VirtualInputManager") end)
    if not vimgr then return false end
    local x, y = denormalizeMousePosition(op)
    local ok = false
    if op.k == "key" and type(op.key) == "string" then
        local keyCode = Enum.KeyCode[op.key]
        if keyCode then ok = pcall(function() vimgr:SendKeyEvent(op.down == true, keyCode, false, game) end) end
    elseif op.k == "button" then
        ok = pcall(function() vimgr:SendMouseButtonEvent(x, y, tonumber(op.button) or 0, op.down == true, game, 0) end)
    elseif op.k == "move" then
        ok = pcall(function() vimgr:SendMouseMoveEvent(x, y, game) end)
    elseif op.k == "scroll" then
        ok = pcall(function() vimgr:SendMouseWheelEvent(x, y, tonumber(op.delta) or 0, game) end)
    end
    return ok
end

local function startPlayback()
    local selectedRec = recSelected and recordings[recSelected]
    if selectedRec and selectedRec.type == "operation" then
        toast("Pilih rekaman [MOVE] untuk Movement Replay. Gunakan Operation Replay untuk [OP].", T.warn)
        return
    end
    if playing then return end
    if recording or operationRecording or operationPlaying then
        toast("Hentikan rekaman/replay Operation dulu", T.warn)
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
    local operations = rec.operations or {}
    local opIndex = 1
    local cursorMoves = {}
    for _, operation in ipairs(operations) do
        if operation.k == "move" then table.insert(cursorMoves, operation) end
    end
    local cursorIndex = 1
    local lastCursorCorrection = 0
    local state = "run"          -- "run" | "wait" | "gap"
    local timer = 0
    local firstRun = true

    -- siapkan awal putaran: teleport ke titik awal, atau mulai dari titik terdekat
    local function beginRun()
        local root = getAliveRoot()
        if not root then return false end

        idx, elapsed = 1, 0
        opIndex = 1
        cursorIndex = 1
        lastCursorCorrection = 0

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
            while opIndex <= #operations and operations[opIndex].t < elapsed do opIndex += 1 end
            while cursorIndex < #cursorMoves and cursorMoves[cursorIndex + 1].t <= elapsed do cursorIndex += 1 end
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
        while opIndex <= #operations and operations[opIndex].t <= elapsed do
            local operation = operations[opIndex]
            if operation.k ~= "move" then
                fireRecordedOperation(operation)
            end
            opIndex += 1
        end

        -- Cursor correction: interpolasi antar titik mouse dan kirim ulang setiap
        -- RenderStep. Gerakan mouse manual pengguna akan dikoreksi kembali ke jalur.
        if #cursorMoves > 0 then
            while cursorIndex < #cursorMoves and cursorMoves[cursorIndex + 1].t <= elapsed do
                cursorIndex += 1
            end
            local currentMove = cursorMoves[cursorIndex]
            local nextMove = cursorMoves[cursorIndex + 1]
            if currentMove then
                local cursorOp = currentMove
                if nextMove and type(currentMove.nx) == "number" and type(nextMove.nx) == "number" then
                    local spanMove = nextMove.t - currentMove.t
                    local blend = spanMove > 0 and math.clamp((elapsed - currentMove.t) / spanMove, 0, 1) or 0
                    cursorOp = {nx = currentMove.nx + (nextMove.nx - currentMove.nx) * blend,
                                ny = currentMove.ny + (nextMove.ny - currentMove.ny) * blend}
                end
                local nowClock = os.clock()
                if CURSOR_CORRECTION_INTERVAL <= 0 or nowClock - lastCursorCorrection >= CURSOR_CORRECTION_INTERVAL then
                    local cx, cy = denormalizeMousePosition(cursorOp)
                    local vimgr
                    pcall(function() vimgr = game:GetService("VirtualInputManager") end)
                    if vimgr then pcall(function() vimgr:SendMouseMoveEvent(cx, cy, game) end) end
                    lastCursorCorrection = nowClock
                end
            end
        end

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
    if playing then stopPlayback("Replay dihentikan") end
    if operationPlaying then stopOperationPlayback("Operation replay dihentikan") end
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
    if newMode == "min" then
        if mode == "min" then return end
        mode = "min"
        local abs = main.AbsolutePosition
        local size = main.AbsoluteSize
        miniIcon.Position = UDim2.fromOffset(
            abs.X + size.X / 2 - 27,
            abs.Y + size.Y / 2 - 27
        )
        miniIcon.Size = UDim2.fromOffset(8, 8)
        miniIcon.Visible = true
        main.Visible = false
        TweenService:Create(
            miniIcon,
            TweenInfo.new(animEnabled and 0.18 or 0, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
            {Size = UDim2.fromOffset(54, 54)}
        ):Play()
        minBtn.Text = "–"
        return
    end

    mode = newMode
    local targetSize = (mode == "max") and MAX_SIZE or NORMAL_SIZE
    body.Visible = true
    main.Visible = true
    miniIcon.Visible = false
    main.Size = UDim2.fromOffset(48, HEADER_H)
    minBtn.Text = "–"

    local tween = TweenService:Create(
        main,
        TweenInfo.new(animEnabled and 0.22 or 0, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        {Size = targetSize}
    )
    tween.Completed:Connect(function()
        if main.Visible and mode ~= "min" then
            refresh()
            refreshRec()
        end
    end)
    tween:Play()
end

-- Minimize menyembunyikan seluruh dashboard; ikon A kecil menjadi tombol restore.
local function toggleMinimize()
    if mode == "min" then
        applyMode("normal")
    else
        applyMode("min")
    end
end

minBtn.MouseButton1Click:Connect(toggleMinimize)
miniIcon.MouseButton1Click:Connect(function()
    if mode == "min" then applyMode("normal") end
end)

-- maximize: toggle antara maximize dan normal (kalau sedang minimize -> normal)
maxBtn.MouseButton1Click:Connect(function()
    if mode == "normal" then
        applyMode("max")
    else
        applyMode("normal")
    end
end)

-- close: hentikan semuanya, putus koneksi, hapus GUI
closeBtn.MouseButton1Click:Connect(function()
    routeRunning = false
    routeToken += 1
    stopRecording("Tersimpan")
    stopOperationRecording("Tersimpan")
    stopOperationPlayback("")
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
features = {}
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
    run = function() loopEnabled = not loopEnabled end
})

-- Record
addFeature({
    id = "record", name = "Record", page = "rec", kind = "toggle",
    key = Enum.KeyCode.R,
    get = function() return recording end,
    run = toggleRecording
})
addFeature({
    id = "operationRecord", name = "Operation Record", page = "rec", kind = "toggle",
    key = Enum.KeyCode.O,
    get = function() return operationRecording end,
    run = toggleOperationRecording
})
addFeature({
    id = "operationReplay", name = "Operation Replay", page = "rec", kind = "toggle",
    key = Enum.KeyCode.L,
    get = function() return operationPlaying end,
    run = toggleOperationPlayback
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
        if not playing and not operationPlaying then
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
    run = function() replayLoop = not replayLoop end
})
addFeature({
    id = "nearest", name = "Nearest Start", page = "rec", kind = "toggle",
    key = nil,
    get = function() return startMode == "nearest" end,
    run = function() startMode = (startMode == "start") and "nearest" or "start" end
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
    for i = #rowUpdaters, 1, -1 do
        local r = rowUpdaters[i]
        if not r.frame.Parent then
            table.remove(rowUpdaters, i)
        else
            r.update()
        end
    end
end

-- baris fitur: [nama] [pin] [hotkey] [switch / RUN]
local function buildFeatureRow(parent, def, layoutOrder)
    local row = make("Frame", parent, {
        Size = UDim2.new(1, -6, 0, 40),
        LayoutOrder = layoutOrder,
        BackgroundColor3 = T.panel
    })
    corner(row, 8)
    stroke(row, T.line, 1, 0)

    make("TextLabel", row, {
        Size = UDim2.new(1, -82, 1, 0),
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

    local keyBox = make("TextButton", row, {
        Size = UDim2.fromOffset(56, 24),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -58, 0.5, 0),
        BackgroundColor3 = T.panel2,
        Text = "—",
        TextColor3 = T.text,
        Font = Enum.Font.Code,
        TextSize = 10,
        TextTruncate = Enum.TextTruncate.AtEnd,
        AutoButtonColor = true
    })
    corner(keyBox, 6)
    stroke(keyBox, T.line, 1, 0)
    keyBox.Visible = false -- hotkey dikelola terpusat dari tab Settings

    local pin = make("TextButton", row, {
        Size = UDim2.fromOffset(24, 24),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -54, 0.5, 0),
        BackgroundTransparency = 1,
        Text = "☆",
        TextColor3 = T.muted,
        Font = Enum.Font.GothamBold,
        TextSize = 16
    })

    local function update()
        if listening and listening.def == def then
            keyBox.Text = "..."
            keyBox.TextColor3 = T.accent
        else
            keyBox.Text = def.key and def.key.Name or "—"
            keyBox.TextColor3 = def.key and T.text or T.muted
        end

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

    keyBox.MouseButton1Click:Connect(function()
        local tb = UIS:GetFocusedTextBox()
        if tb then tb:ReleaseFocus() end
        listening = {def = def}
        toast("Tekan tombol baru untuk \"" .. def.name .. "\"  (Esc batal, Backspace kosongkan)", T.accent)
        updateAllRows()
    end)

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

---------------------------------------------------------------------
-- PENYIMPANAN (writefile / readfile) + EXPORT / IMPORT
---------------------------------------------------------------------
local FOLDER = "ArchHub"
local EXPORT_PREFIX = "ARCHHUB1:"

local canWrite = type(writefile) == "function" and type(readfile) == "function"
local clipboardFn = (type(setclipboard) == "function" and setclipboard)
    or (type(toclipboard) == "function" and toclipboard)
    or nil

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
        return ok and res == true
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
    for i, f in ipairs(rec.frames or {}) do
        frames[i] = encodeFrame(f)
    end
    local operations = {}
    for i, op in ipairs(rec.operations or {}) do
        local kind = op.k
        if kind == "key" then
            operations[i] = {rnd(op.t or 0, 3), 1, tostring(op.key or ""), op.down and 1 or 0}
        elseif kind == "button" then
            operations[i] = {rnd(op.t or 0, 3), 2, tonumber(op.button) or 0, op.down and 1 or 0, rnd(op.x or 0, 1), rnd(op.y or 0, 1), op.nx and rnd(op.nx, 5) or nil, op.ny and rnd(op.ny, 5) or nil}
        elseif kind == "move" then
            operations[i] = {rnd(op.t or 0, 3), 3, rnd(op.x or 0, 1), rnd(op.y or 0, 1), op.nx and rnd(op.nx, 5) or nil, op.ny and rnd(op.ny, 5) or nil}
        elseif kind == "scroll" then
            operations[i] = {rnd(op.t or 0, 3), 4, rnd(op.x or 0, 1), rnd(op.y or 0, 1), rnd(op.delta or 0, 1), op.nx and rnd(op.nx, 5) or nil, op.ny and rnd(op.ny, 5) or nil}
        end
    end
    return {n = rec.name, ty = rec.type or "movement", fr = frames, op = operations}
end

local function decodeRecording(obj)
    if type(obj) ~= "table" then return nil end

    local frames = {}
    local lastT = -1
    for _, a in ipairs(type(obj.fr) == "table" and obj.fr or {}) do
        local frame = decodeFrame(a)
        if frame and frame.t >= lastT then
            lastT = frame.t
            table.insert(frames, frame)
        end
    end
    local rawOps = type(obj.op) == "table" and obj.op or {}
    if #frames < 2 and #rawOps == 0 then return nil end

    local operations = {}
    if type(obj.op) == "table" then
        for _, a in ipairs(obj.op) do
            if type(a) == "table" and type(a[1]) == "number" and a[1] >= 0 then
                if a[2] == 1 and type(a[3]) == "string" and #a[3] <= 40 then
                    table.insert(operations, {t = a[1], k = "key", key = a[3], down = a[4] == 1})
                elseif a[2] == 2 and type(a[3]) == "number" and type(a[5]) == "number" and type(a[6]) == "number" then
                    table.insert(operations, {t = a[1], k = "button", button = math.clamp(a[3], 0, 1), down = a[4] == 1, x = a[5], y = a[6], nx = type(a[7]) == "number" and a[7] or nil, ny = type(a[8]) == "number" and a[8] or nil})
                elseif a[2] == 3 and type(a[3]) == "number" and type(a[4]) == "number" then
                    table.insert(operations, {t = a[1], k = "move", x = a[3], y = a[4], nx = type(a[5]) == "number" and a[5] or nil, ny = type(a[6]) == "number" and a[6] or nil})
                elseif a[2] == 4 and type(a[3]) == "number" and type(a[4]) == "number" and type(a[5]) == "number" then
                    table.insert(operations, {t = a[1], k = "scroll", x = a[3], y = a[4], delta = a[5], nx = type(a[6]) == "number" and a[6] or nil, ny = type(a[7]) == "number" and a[7] or nil})
                end
            end
        end
    end
    table.sort(operations, function(a, b) return a.t < b.t end)

    local maxOpT = 0
    for _, op in ipairs(operations) do maxOpT = math.max(maxOpT, op.t or 0) end
    local recType = obj.ty
    if recType ~= "operation" and recType ~= "movement" then
        recType = (#frames >= 2) and ((#operations > 0) and "combined" or "movement") or "operation"
    end
    return {
        type = recType,
        name = type(obj.n) == "string" and obj.n or "Rekaman",
        frames = frames,
        operations = operations,
        duration = (#frames >= 2) and math.max(frames[#frames].t, maxOpT) or maxOpT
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
        version = 3,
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
local function loadMap()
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

local function loadSettings()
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
    if type(data.routeLoop) == "boolean" then loopEnabled = data.routeLoop end
    if type(data.replayLoop) == "boolean" then replayLoop = data.replayLoop end
    if type(data.nearest) == "boolean" then startMode = data.nearest and "nearest" or "start" end

    local sp = tonumber(data.speed)
    if sp and sp == sp then
        replaySpeed = math.clamp(sp, MIN_SPEED, MAX_SPEED)
        speedBox.Text = string.format("%gx", replaySpeed)
    end
end

local function updateStorageStatus()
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
        if routeRunning or recording or playing or operationRecording or operationPlaying then
            toast("Hentikan rute/rekaman/replay dulu", T.warn)
            return
        end
        local ok, a, b = loadMap()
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
    id = "autosave", name = "Auto-Save", page = "settings", kind = "toggle", rowOrder = 11,
    key = nil,
    get = function() return autosaveEnabled end,
    run = function()
        autosaveEnabled = not autosaveEnabled
        updateStorageStatus()
        if canWrite then
            saveNow() -- simpan status toggle ini supaya tidak hilang
        end
        toast(autosaveEnabled and "Auto-save: ON" or "Auto-save: OFF (gunakan Save Now)", T.muted)
    end
})

-- isi baris fitur ke tiap halaman
local holders = {route = pages.route, rec = recRight, settings = pages.settings}
for _, def in ipairs(features) do
    buildFeatureRow(holders[def.page], def, def.rowOrder or def.order)
end

-- Semua hotkey dikumpulkan di Settings agar halaman fitur tetap ringkas.
sectionTitle(pages.settings, "HOTKEY BINDINGS", 20)
local hotkeyOrder = 21
for _, def in ipairs(features) do
    local row = make("Frame", pages.settings, {
        Size = UDim2.new(1, -6, 0, 36),
        LayoutOrder = hotkeyOrder,
        BackgroundColor3 = T.panel
    })
    corner(row, 8)
    stroke(row, T.line, 1, 0)
    make("TextLabel", row, {
        Size = UDim2.new(1, -112, 1, 0),
        Position = UDim2.fromOffset(12, 0),
        BackgroundTransparency = 1,
        Text = def.name,
        TextColor3 = T.text,
        TextSize = 12,
        Font = Enum.Font.Gotham,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd
    })
    local keyBox = make("TextButton", row, {
        Size = UDim2.fromOffset(82, 24),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        BackgroundColor3 = T.panel2,
        Text = def.key and def.key.Name or "—",
        TextColor3 = def.key and T.text or T.muted,
        Font = Enum.Font.Code,
        TextSize = 11,
        AutoButtonColor = true
    })
    corner(keyBox, 6)
    stroke(keyBox, T.line, 1, 0)

    local function updateHotkeyRow()
        if listening and listening.def == def then
            keyBox.Text = "PRESS KEY..."
            keyBox.TextColor3 = T.accent
        else
            keyBox.Text = def.key and def.key.Name or "—"
            keyBox.TextColor3 = def.key and T.text or T.muted
        end
    end
    keyBox.MouseButton1Click:Connect(function()
        local tb = UIS:GetFocusedTextBox()
        if tb then tb:ReleaseFocus() end
        listening = {def = def}
        toast("Tekan tombol baru untuk \"" .. def.name .. "\" (Esc batal, Backspace kosongkan)", T.accent)
        updateAllRows()
    end)
    table.insert(rowUpdaters, {frame = row, update = updateHotkeyRow})
    updateHotkeyRow()
    hotkeyOrder += 1
end

-- halaman settings: tombol & catatan tambahan
sectionTitle(pages.settings, "SETTINGS", 0)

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

noteLabel(pages.settings, "Ubah hotkey dari daftar HOTKEY BINDINGS di atas. Esc = batal, Backspace = kosongkan. Hotkey tidak aktif saat kamu sedang mengetik di kolom teks. Minimize akan menyisakan ikon A ArchHub; klik ikon untuk membuka kembali.", 101, T.muted, 56)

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
    elseif code == Enum.KeyCode.Unknown then
        toast("Tombol tidak dikenali", T.warn)
    else
        local other = keyOwner(code, def)
        if other then
            toast("Tombol " .. code.Name .. " sudah dipakai: " .. other.name, T.warn)
        else
            def.key = code
            toast(def.name .. " → " .. code.Name, T.ok)
        end
    end

    scheduleSave()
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

---------------------------------------------------------------------
-- INIT
---------------------------------------------------------------------
loadSettings()
local loadedOk, loadedA, loadedB = loadMap()

local initMsg = "ArchHub siap · B minimize · N route · R/P movement · O/L operation"
local initColor = T.accent
if loadedOk then
    initMsg = string.format("Dimuat: %d waypoint, %d rekaman · ArchHub siap", loadedA, loadedB)
    initColor = T.ok
elseif not canWrite then
    initMsg = "writefile/readfile tidak tersedia · pakai Export/Import untuk rekaman"
    initColor = T.warn
elseif loadedA == "corrupt" or loadedA == "read" then
    initMsg = "File simpan tidak terbaca, dilewati"
    initColor = T.warn
end

updateStorageStatus()
showTab("wp")
updateAllRows()
refresh()
refreshRec()
toast(initMsg, initColor)