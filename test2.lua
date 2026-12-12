-- ARCHHUB  ·  Cyber Blueprint
-- LOCAL ONLY. Session-only; no server manipulation.
--
-- Tab Waypoint : simpan / rename / favorite / delete / teleport (tombol atau klik 2x), delay per waypoint
-- Tab Route    : auto route antar waypoint (delay per waypoint, loop)
-- Tab Record   : rekam pergerakan + replay hibrid (Humanoid + koreksi CFrame)
-- Tab Operation: rekam dan replay interaksi kursor UI, klik mouse, dan keyboard (session-only)
-- Tab Pinned   : fitur yang kamu pin (klik ikon ☆ di baris fitur)
-- Tab Settings : pengaturan hotkey terpusat, minimize, teleport, animasi UI, Anti AFK
-- PENYIMPANAN  : waypoint disimpan per PlaceId; Record + Operation disimpan ke file executor.
--                 Hotkey dan pin tetap session-only.
--
-- HOTKEY KUSTOM: atur seluruh hotkey dari halaman Settings.
--   Esc = batal, Backspace = kosongkan saat mengatur hotkey di Settings.
-- Default: B = minimize, N = auto route, R = record, P = replay.

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

---------------------------------------------------------------------
-- TEMA (Cyber Blueprint)
---------------------------------------------------------------------
local T = {
    bg         = Color3.fromRGB(11, 18, 32),
    bg2        = Color3.fromRGB(14, 26, 48),
    panel      = Color3.fromRGB(17, 27, 46),
    panel2     = Color3.fromRGB(22, 35, 59),
    line       = Color3.fromRGB(30, 51, 80),
    accent     = Color3.fromRGB(31, 182, 255),
    accentDeep = Color3.fromRGB(20, 120, 212),
    text       = Color3.fromRGB(230, 241, 255),
    muted      = Color3.fromRGB(143, 166, 196),
    dark       = Color3.fromRGB(6, 16, 31),
    danger     = Color3.fromRGB(255, 92, 108),
    ok         = Color3.fromRGB(61, 220, 151),
    warn       = Color3.fromRGB(245, 185, 74),
    off        = Color3.fromRGB(34, 48, 74),
    selected   = Color3.fromRGB(27, 68, 104),
    running    = Color3.fromRGB(18, 72, 58),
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

-- Operation Recorder (input UI game; tidak merekam GUI ArchHub sendiri)
local operationRecords = {}
local operationSelected = nil
local operationCounter = 0
local operationRecording = false
local operationPaused = false
local operationPlaying = false
local operationLoop = false
local operationSpeed = 1
local operationEvents = nil
local operationStart = 0
local operationLastMove = nil
local operationPauseStarted = nil
local operationToken = 0
local operationRuntimeEnv = (type(getgenv) == "function" and getgenv()) or _G
operationRuntimeEnv.__ARCHHUB_OPERATION_TOKEN = (operationRuntimeEnv.__ARCHHUB_OPERATION_TOKEN or 0) + 1
local operationRuntimeId = operationRuntimeEnv.__ARCHHUB_OPERATION_TOKEN
local operationCaptureConnections = {}
local features -- forward declaration: input-capture callbacks refer to the feature registry
local operationVirtualInput = nil
pcall(function() operationVirtualInput = game:GetService("VirtualInputManager") end)

-- forward declaration
local toast, updateAllRows, showTab, refresh, refreshRec, rebuildPinned, refreshHotkeyRows, operationRefreshList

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
local MIN_SIZE = UDim2.fromOffset(NORMAL_W, HEADER_H)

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
        if recording or operationRecording then
            color = T.danger
        elseif routeRunning or playing or operationPlaying then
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
pages.operation = newScroll(pageHost)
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
noteLabel(recRight, "Rekaman otomatis disimpan ke file executor dan dimuat saat execute berikutnya. Membutuhkan readfile/writefile.", 104, T.muted, 42)
local saveRecordingsBtn = styledButton(recRight, "SAVE RECORDINGS NOW", T.panel2, T.accent, 30, 105)
stroke(saveRecordingsBtn, T.accent, 1, 0.35)

local function setRecStatus(text) recStatusLbl.Text = text end
local function setRecInfo(text) recInfoLbl.Text = text end

---------------------------------------------------------------------
-- PERSISTENT RECORDING STORAGE
-- Hanya memakai file API executor; tidak mengirim data ke server.
---------------------------------------------------------------------
local RecordingStorage = {}
do
    local HttpService = game:GetService("HttpService")
    local folderName = "ArchHub"
    local folderFile = folderName .. "/recordings_v1.json"
    local flatFile = "ArchHub_recordings_v1.json"
    local storageFile = flatFile
    local unpackValues = table.unpack or unpack

    -- Xeno/Delta tidak selalu menyediakan isfile/isfolder/makefolder.
    -- readfile + writefile saja cukup; bila folder tidak tersedia gunakan file datar.
    local function fileExists(path)
        if type(isfile) == "function" then
            local ok, result = pcall(isfile, path)
            if ok and result == true then return true end
        end
        local ok = pcall(readfile, path)
        return ok
    end

    local function storageAvailable()
        return type(readfile) == "function" and type(writefile) == "function"
    end

    local function chooseStoragePath()
        -- Jika file folder sudah ada, gunakan lokasi itu walau isfolder tidak tersedia.
        if fileExists(folderFile) then
            storageFile = folderFile
            return storageFile
        end
        if type(makefolder) == "function" then
            pcall(function()
                local exists = false
                if type(isfolder) == "function" then
                    local ok, result = pcall(isfolder, folderName)
                    exists = ok and result == true
                end
                if not exists then makefolder(folderName) end
                storageFile = folderFile
            end)
        end
        return storageFile
    end

    local function encodeMovementRecording(rec)
        local frames = {}
        for i, frame in ipairs(rec.frames or {}) do
            local cf = {frame.cf:GetComponents()}
            local move = frame.move or Vector3.zero
            frames[i] = {t=frame.t, cf=cf, move={move.X,move.Y,move.Z}, jump=frame.jump==true, ws=frame.ws or 16}
        end
        return {name=rec.name, duration=rec.duration, frames=frames}
    end

    local function decodeMovementRecording(rec)
        if type(rec) ~= "table" or type(rec.frames) ~= "table" then return nil end
        local frames = {}
        for _, frame in ipairs(rec.frames) do
            if type(frame) ~= "table" or type(frame.cf) ~= "table" or #frame.cf ~= 12 or type(frame.move) ~= "table" then return nil end
            local ok, decoded = pcall(function()
                return {t=tonumber(frame.t) or 0, cf=CFrame.new(unpackValues(frame.cf)),
                    move=Vector3.new(tonumber(frame.move[1]) or 0, tonumber(frame.move[2]) or 0, tonumber(frame.move[3]) or 0),
                    jump=frame.jump==true, ws=tonumber(frame.ws) or 16}
            end)
            if not ok then return nil end
            table.insert(frames, decoded)
        end
        if #frames < 2 then return nil end
        return {name=tostring(rec.name or "Rekaman"), duration=tonumber(rec.duration) or frames[#frames].t, frames=frames}
    end

    function RecordingStorage.save()
        if not storageAvailable() then
            setRecInfo("File storage tidak didukung executor ini (readfile/writefile).")
            return false
        end
        local payload = {version=1, recordings={}, operations={}}
        for i, rec in ipairs(recordings) do payload.recordings[i] = encodeMovementRecording(rec) end
        for i, rec in ipairs(operationRecords) do
            payload.operations[i] = {name=rec.name, duration=rec.duration, events=rec.events or {}}
        end
        local ok, encoded = pcall(function() return HttpService:JSONEncode(payload) end)
        if not ok then setRecInfo("Gagal encode data: " .. tostring(encoded)); return false end

        local path = chooseStoragePath()
        local writeOk, writeErr = pcall(writefile, path, encoded)
        if not writeOk and path == folderFile then
            storageFile = flatFile
            path = flatFile
            writeOk, writeErr = pcall(writefile, path, encoded)
        end
        if not writeOk then setRecInfo("Gagal menyimpan file: " .. tostring(writeErr)); return false end
        setRecInfo(string.format("Tersimpan: %d rekaman + %d operation", #recordings, #operationRecords))
        return true
    end

    function RecordingStorage.load()
        if not storageAvailable() then
            setRecInfo("Executor tanpa file API; rekaman hanya berlaku selama sesi.")
            return
        end
        local path = fileExists(folderFile) and folderFile or flatFile
        storageFile = path
        if not fileExists(path) then
            setRecInfo("Belum ada file rekaman. Rekaman baru akan disimpan otomatis.")
            return
        end
        local readOk, raw = pcall(readfile, path)
        if not readOk or type(raw) ~= "string" then setRecInfo("File rekaman tidak bisa dibaca."); return end
        local decodeOk, payload = pcall(function() return HttpService:JSONDecode(raw) end)
        if not decodeOk or type(payload) ~= "table" or payload.version ~= 1 then
            setRecInfo("Format file rekaman tidak valid / tidak didukung.")
            return
        end
        recordings, operationRecords = {}, {}
        for _, saved in ipairs(payload.recordings or {}) do
            local rec = decodeMovementRecording(saved)
            if rec then table.insert(recordings, rec) end
        end
        for _, saved in ipairs(payload.operations or {}) do
            if type(saved) == "table" and type(saved.events) == "table" then
                table.insert(operationRecords, {name=tostring(saved.name or "Operation"), duration=tonumber(saved.duration) or 0, events=saved.events})
            end
        end
        recCounter, operationCounter = #recordings, #operationRecords
        recSelected = #recordings > 0 and 1 or nil
        operationSelected = #operationRecords > 0 and 1 or nil
        setRecInfo(string.format("Dimuat: %d rekaman + %d operation", #recordings, #operationRecords))
        refreshRec()
        if operationRefreshList then operationRefreshList() end
    end
end

saveRecordingsBtn.MouseButton1Click:Connect(function()
    if RecordingStorage.save() then
        toast("Semua rekaman berhasil disimpan ke file", T.ok)
    else
        toast("Gagal menyimpan rekaman; cek dukungan executor", T.warn)
    end
end)


---------------------------------------------------------------------
-- PERSISTENT WAYPOINT STORAGE
-- File lokal executor, dipisahkan per PlaceId agar waypoint tiap map
-- tidak bercampur. Tidak mengirim data ke server.
---------------------------------------------------------------------
local WaypointStorage = {}
do
    local HttpService = game:GetService("HttpService")
    local folderName = "ArchHub"
    local mapId = tostring(game.PlaceId)
    local folderFile = folderName .. "/waypoints_" .. mapId .. "_v1.json"
    local flatFile = "ArchHub_waypoints_" .. mapId .. "_v1.json"
    local storageFile = flatFile
    local saveToken = 0

    local function storageAvailable()
        return type(readfile) == "function" and type(writefile) == "function"
    end

    local function fileExists(path)
        if type(isfile) == "function" then
            local ok, result = pcall(isfile, path)
            if ok and result == true then return true end
        end
        local ok = pcall(readfile, path)
        return ok
    end

    local function chooseStoragePath()
        if type(makefolder) == "function" then
            local folderReady = false
            if type(isfolder) == "function" then
                local ok, exists = pcall(isfolder, folderName)
                folderReady = ok and exists == true
            end
            if not folderReady then
                local ok = pcall(makefolder, folderName)
                folderReady = ok
            end
            if folderReady then
                storageFile = folderFile
                return storageFile
            end
        end
        storageFile = flatFile
        return storageFile
    end

    local function roundNumber(value, decimals)
        local factor = 10 ^ decimals
        return math.floor(value * factor + 0.5) / factor
    end

    local function encodeWaypoint(wp)
        local position = wp.cframe.Position
        local rx, ry, rz = wp.cframe:ToOrientation()
        return {
            name = tostring(wp.name or "Waypoint"),
            position = {
                roundNumber(position.X, 2),
                roundNumber(position.Y, 2),
                roundNumber(position.Z, 2)
            },
            rotation = {
                roundNumber(rx, 3),
                roundNumber(ry, 3),
                roundNumber(rz, 3)
            },
            favorite = wp.favorite == true,
            delay = tonumber(wp.delay) or DEFAULT_DELAY
        }
    end

    local function validNumbers(values, count)
        if type(values) ~= "table" then return false end
        for i = 1, count do
            local value = tonumber(values[i])
            if not value or value ~= value or value == math.huge or value == -math.huge then
                return false
            end
        end
        return true
    end

    local function decodeWaypoint(data)
        if type(data) ~= "table" then return nil end

        -- Format ini menyimpan posisi dan orientasi secara terpisah.
        if not validNumbers(data.position, 3) or not validNumbers(data.rotation, 3) then
            return nil
        end

        local ok, cf = pcall(function()
            return CFrame.new(
                tonumber(data.position[1]),
                tonumber(data.position[2]),
                tonumber(data.position[3])
            ) * CFrame.fromOrientation(
                tonumber(data.rotation[1]),
                tonumber(data.rotation[2]),
                tonumber(data.rotation[3])
            )
        end)
        if not ok then return nil end

        local delay = tonumber(data.delay) or DEFAULT_DELAY
        if delay ~= delay or delay == math.huge or delay == -math.huge then
            delay = DEFAULT_DELAY
        end

        return {
            name = type(data.name) == "string" and data.name or "Waypoint",
            cframe = cf,
            favorite = data.favorite == true,
            delay = math.clamp(delay, MIN_DELAY, MAX_DELAY)
        }
    end

    function WaypointStorage.save()
        if not storageAvailable() then
            return false, "File API readfile/writefile tidak tersedia"
        end

        local payload = {
            version = 1,
            placeId = game.PlaceId,
            waypoints = {}
        }

        for index, wp in ipairs(waypoints) do
            payload.waypoints[index] = encodeWaypoint(wp)
        end

        local okEncode, encoded = pcall(function()
            return HttpService:JSONEncode(payload)
        end)
        if not okEncode then
            return false, "Gagal mengubah waypoint menjadi JSON"
        end

        local targetPath = chooseStoragePath()
        local okWrite, writeError = pcall(writefile, targetPath, encoded)

        -- Jika folder tidak bisa ditulis, gunakan file datar sebagai fallback.
        if not okWrite and targetPath == folderFile then
            storageFile = flatFile
            targetPath = flatFile
            okWrite, writeError = pcall(writefile, targetPath, encoded)
        end

        if not okWrite then
            return false, tostring(writeError)
        end
        return true, targetPath
    end

    function WaypointStorage.scheduleSave()
        if not storageAvailable() then return end
        saveToken += 1
        local token = saveToken
        task.delay(0.8, function()
            if token ~= saveToken then return end
            local ok, result = WaypointStorage.save()
            if not ok then
                warn("[ArchHub] Gagal menyimpan waypoint: " .. tostring(result))
            end
        end)
    end

    function WaypointStorage.load()
        if not storageAvailable() then
            return false, "File API readfile/writefile tidak tersedia"
        end

        local targetPath
        if fileExists(folderFile) then
            targetPath = folderFile
        elseif fileExists(flatFile) then
            targetPath = flatFile
        else
            return false, "Belum ada file waypoint untuk map ini"
        end
        storageFile = targetPath

        local okRead, raw = pcall(readfile, targetPath)
        if not okRead or type(raw) ~= "string" or raw == "" then
            return false, "File waypoint tidak bisa dibaca"
        end

        local okDecode, payload = pcall(function()
            return HttpService:JSONDecode(raw)
        end)
        if not okDecode or type(payload) ~= "table"
            or payload.version ~= 1
            or tostring(payload.placeId) ~= mapId
            or type(payload.waypoints) ~= "table" then
            return false, "Format file waypoint tidak valid"
        end

        local loaded = {}
        for _, saved in ipairs(payload.waypoints) do
            local wp = decodeWaypoint(saved)
            if wp then
                table.insert(loaded, wp)
            end
        end

        waypoints = loaded
        selected = nil
        lastClickIndex = nil
        return true, #loaded
    end

    function WaypointStorage.getPath()
        return storageFile
    end
end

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
    WaypointStorage.scheduleSave()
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
        WaypointStorage.scheduleSave()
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
            WaypointStorage.scheduleSave()
        end
        refresh()
    end)
end)

favBtn.MouseButton1Click:Connect(function()
    if not selected or not waypoints[selected] then return end
    waypoints[selected].favorite = not waypoints[selected].favorite
    refresh()
    WaypointStorage.scheduleSave()
end)

deleteBtn.MouseButton1Click:Connect(function()
    if not selected or not waypoints[selected] then return end
    table.remove(waypoints, selected)
    selected = nil
    lastClickIndex = nil
    setInfo("Selected: none")
    refresh()
    WaypointStorage.scheduleSave()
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
        RecordingStorage.save()
        setRecInfo((message or "Ditambahkan") .. ": " .. rec.name .. " (" .. fmtDuration(rec.duration) .. ")")
        toast("Rekaman tersedia di sesi ini: " .. rec.name, T.ok)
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
        stopRecording("Selesai (sesi ini)")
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
            RecordingStorage.save()
            setRecInfo("Dipilih: " .. rec.name)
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
    RecordingStorage.save()
    setRecInfo("Rekaman dihapus")
    refreshRec()
end)

---------------------------------------------------------------------
-- OPERATION RECORDER: UI + INPUT CAPTURE + PLAYBACK
---------------------------------------------------------------------
local opStatus = noteLabel(pages.operation, "Status: IDLE", 1, T.ok, 20)
local opTimer = noteLabel(pages.operation, "00:00.00 · 0 actions", 2, T.text, 30)
noteLabel(pages.operation, "Merekam kursor UI game, klik kiri/kanan, dan tombol keyboard. GUI ArchHub dan kolom teks dikecualikan. Data disimpan ke file executor.", 3, T.muted, 42)

local opControlRow = make("Frame", pages.operation, {
    Size = UDim2.new(1, -6, 0, 34), LayoutOrder = 4,
    BackgroundTransparency = 1
})
make("UIListLayout", opControlRow, {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder
})
local function operationButton(text, order, color, textColor)
    local b = make("TextButton", opControlRow, {
        Size = UDim2.new(0.25, -4, 1, 0), LayoutOrder = order,
        BackgroundColor3 = color, Text = text, TextColor3 = textColor or T.text,
        Font = Enum.Font.GothamBold, TextSize = 10, AutoButtonColor = true
    })
    corner(b, 7)
    return b
end
local opRecordBtn = operationButton("● REC", 1, T.danger)
local opPauseBtn = operationButton("Ⅱ PAUSE", 2, T.panel2)
local opStopBtn = operationButton("■ STOP", 3, T.panel)
local opPlayBtn = operationButton("▶ PLAY", 4, T.running)

local opSettingsRow = make("Frame", pages.operation, {
    Size = UDim2.new(1, -6, 0, 38), LayoutOrder = 5,
    BackgroundColor3 = T.panel
})
corner(opSettingsRow, 8)
stroke(opSettingsRow, T.line, 1, 0)
make("TextLabel", opSettingsRow, {
    Size = UDim2.new(0.42, 0, 1, 0), Position = UDim2.fromOffset(10, 0),
    BackgroundTransparency = 1, Text = "Speed / Loop",
    TextColor3 = T.text, TextSize = 12, Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left
})
local opSpeedBox = make("TextBox", opSettingsRow, {
    Size = UDim2.fromOffset(56, 24), AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(0.67, 0, 0.5, 0), BackgroundColor3 = T.panel2,
    Text = "1x", TextColor3 = T.text, ClearTextOnFocus = false,
    Font = Enum.Font.Code, TextSize = 12
})
corner(opSpeedBox, 6)
stroke(opSpeedBox, T.line, 1, 0)
local opLoopBtn = make("TextButton", opSettingsRow, {
    Size = UDim2.fromOffset(64, 24), AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -8, 0.5, 0), BackgroundColor3 = T.off,
    Text = "LOOP OFF", TextColor3 = T.muted, Font = Enum.Font.Code,
    TextSize = 10, AutoButtonColor = true
})
corner(opLoopBtn, 6)

local opInfo = noteLabel(pages.operation, "Belum ada operation tersimpan.", 6, T.muted, 22)
sectionTitle(pages.operation, "SAVED OPERATIONS", 7)
local opList = make("ScrollingFrame", pages.operation, {
    Size = UDim2.new(1, -6, 0, 150), LayoutOrder = 8,
    BackgroundColor3 = T.panel, BorderSizePixel = 0,
    ScrollBarThickness = 3, ScrollBarImageColor3 = T.accent,
    CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y
})
corner(opList, 8)
stroke(opList, T.line, 1, 0)
make("UIListLayout", opList, {
    Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder
})
make("UIPadding", opList, {
    PaddingTop = UDim.new(0, 5), PaddingLeft = UDim.new(0, 5),
    PaddingRight = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5)
})

local function operationStatus(text, color)
    opStatus.Text = "Status: " .. text
    opStatus.TextColor3 = color or T.muted
end

operationRefreshList = function()
    for _, child in ipairs(opList:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    for i, rec in ipairs(operationRecords) do
        local b = make("TextButton", opList, {
            Size = UDim2.new(1, -4, 0, 28), LayoutOrder = i,
            BackgroundColor3 = operationSelected == i and T.selected or T.panel2,
            Text = string.format("%s  ·  %s  ·  %d events", rec.name, fmtDuration(rec.duration), #rec.events),
            TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.Gotham, TextSize = 11, AutoButtonColor = true
        })
        corner(b, 6)
        make("UIPadding", b, {PaddingLeft = UDim.new(0, 8)})
        b.MouseButton1Click:Connect(function()
            operationSelected = i
            opInfo.Text = "Selected: " .. rec.name
            operationRefreshList()
        end)
    end
    if #operationRecords == 0 then
        opInfo.Text = "Belum ada operation tersimpan."
    end
end

-- Muat rekaman lintas execute setelah kedua daftar recorder siap.
RecordingStorage.load()

local function isOverArchHub(x, y)
    local ok, objects = pcall(function() return playerGui:GetGuiObjectsAtPosition(x, y) end)
    if not ok or type(objects) ~= "table" then return false end
    for _, obj in ipairs(objects) do
        if obj == gui or obj:IsDescendantOf(gui) then return true end
    end
    return false
end

local function operationAddEvent(event)
    if not operationRecording or operationPaused or not operationEvents then return end
    event.t = math.max(0, os.clock() - operationStart)
    table.insert(operationEvents, event)
    opTimer.Text = string.format("%s · %d actions", fmtDuration(event.t), #operationEvents)
end

local function operationMousePosition()
    local p = UIS:GetMouseLocation()
    local cam = workspace.CurrentCamera
    local size = cam and cam.ViewportSize or Vector2.new(1280, 720)
    return math.clamp(p.X / math.max(size.X, 1), 0, 1), math.clamp(p.Y / math.max(size.Y, 1), 0, 1), p.X, p.Y
end

local function operationStartRecording()
    if operationRecording or operationPlaying then return end
    operationEvents = {}
    operationStart = os.clock()
    operationLastMove = nil
    operationPauseStarted = nil
    operationPaused = false
    operationRecording = true
    operationStatus("RECORDING", T.danger)
    opTimer.Text = "00:00.00 · 0 actions"
    toast("Operation Recorder mulai merekam", T.danger)
end

local function operationStopRecording()
    if not operationRecording then return end
    operationRecording = false
    operationPaused = false
    operationPauseStarted = nil
    local events = operationEvents or {}
    operationEvents = nil
    if #events > 0 then
        operationCounter += 1
        local duration = events[#events].t
        table.insert(operationRecords, {
            name = string.format("Operation_%03d", operationCounter),
            duration = duration, events = events
        })
        operationSelected = #operationRecords
        RecordingStorage.save()
        opInfo.Text = string.format("Saved permanently: Operation_%03d · %s · %d events", operationCounter, fmtDuration(duration), #events)
        operationRefreshList()
        toast("Operation disimpan ke file", T.ok)
    else
        opInfo.Text = "Tidak ada input yang terekam."
    end
    operationStatus("IDLE", T.ok)
end

local function operationSetPaused(value)
    if not operationRecording and not operationPlaying then return end
    if value and not operationPaused then
        operationPauseStarted = os.clock()
    elseif not value and operationPaused and operationRecording and operationPauseStarted then
        -- Hilangkan durasi pause dari timeline agar jeda manual tidak ikut diputar ulang.
        operationStart += os.clock() - operationPauseStarted
        operationPauseStarted = nil
    else
        operationPauseStarted = nil
    end
    operationPaused = value
    operationStatus(operationPaused and "PAUSED" or (operationRecording and "RECORDING" or "PLAYING"), operationPaused and T.warn or T.accent)
end

local function operationReleaseInputs(vim, heldKeys, heldMouse)
    if not vim then return end
    for keyName in pairs(heldKeys) do
        pcall(function() vim:SendKeyEvent(false, Enum.KeyCode[keyName], false, game) end)
    end
    for button, position in pairs(heldMouse) do
        local x, y = position.x, position.y
        pcall(function() vim:SendMouseButtonEvent(x, y, button, false, game, 0) end)
    end
end

local function operationSendEvent(vim, event, heldKeys, heldMouse)
    local cam = workspace.CurrentCamera
    local size = cam and cam.ViewportSize or Vector2.new(1280, 720)
    local x, y = event.x and event.x * size.X or 0, event.y and event.y * size.Y or 0
    if event.kind == "move" then
        if isOverArchHub(x, y) then return end
        vim:SendMouseMoveEvent(x, y, game)
    elseif event.kind == "mouse" then
        if isOverArchHub(x, y) then return end
        local button = event.button == "right" and 1 or 0
        vim:SendMouseMoveEvent(x, y, game)
        vim:SendMouseButtonEvent(x, y, button, event.down, game, 0)
        if event.down then heldMouse[button] = {x = x, y = y} else heldMouse[button] = nil end
    elseif event.kind == "key" then
        if UIS:GetFocusedTextBox() then return end
        local keyCode = Enum.KeyCode[event.key]
        if not keyCode then return end
        vim:SendKeyEvent(event.down, keyCode, false, game)
        if event.down then heldKeys[event.key] = true else heldKeys[event.key] = nil end
    end
end

local function operationStopPlayback(message)
    if not operationPlaying then return end
    operationPlaying = false
    operationPaused = false
    operationToken += 1
    operationStatus(message or "IDLE", T.ok)
end

local function operationStartPlayback()
    if operationRecording or operationPlaying then return end
    local rec = operationSelected and operationRecords[operationSelected]
    if not rec then
        toast("Pilih operation terlebih dahulu", T.warn)
        return
    end
    local vim = operationVirtualInput
    if not vim then
        pcall(function() vim = game:GetService("VirtualInputManager") end)
    end
    if not vim then
        toast("VirtualInputManager tidak tersedia; playback tidak didukung", T.danger)
        return
    end
    local okMethods = pcall(function()
        assert(type(vim.SendMouseMoveEvent) == "function")
        assert(type(vim.SendMouseButtonEvent) == "function")
        assert(type(vim.SendKeyEvent) == "function")
    end)
    if not okMethods then
        toast("API playback input tidak tersedia di executor ini", T.danger)
        return
    end

    operationPlaying = true
    operationPaused = false
    operationToken += 1
    local token = operationToken
    local heldKeys, heldMouse = {}, {}
    operationStatus("PLAYING", T.accent)
    toast("Operation playback dimulai", T.ok)

    task.spawn(function()
        local previousTime = 0
        repeat
            for _, event in ipairs(rec.events) do
                if not operationPlaying or operationToken ~= token or operationRuntimeEnv.__ARCHHUB_OPERATION_TOKEN ~= operationRuntimeId then break end
                local waitLeft = math.max(0, (event.t - previousTime) / operationSpeed)
                while waitLeft > 0 and operationPlaying and operationToken == token and operationRuntimeEnv.__ARCHHUB_OPERATION_TOKEN == operationRuntimeId do
                    local dt = RunService.Heartbeat:Wait()
                    if not operationPaused then waitLeft -= dt end
                end
                while operationPaused and operationPlaying and operationToken == token and operationRuntimeEnv.__ARCHHUB_OPERATION_TOKEN == operationRuntimeId do
                    RunService.Heartbeat:Wait()
                end
                if not operationPlaying or operationToken ~= token then break end
                local okSend, err = pcall(operationSendEvent, vim, event, heldKeys, heldMouse)
                opTimer.Text = string.format("%s · %d actions", fmtDuration(event.t), #rec.events)
                if not okSend then
                    operationStopPlayback("Playback error")
                    toast("Playback gagal: " .. tostring(err), T.danger)
                    break
                end
                previousTime = event.t
            end
            if operationLoop and operationPlaying and operationToken == token then
                previousTime = 0
            else
                break
            end
        until not operationPlaying or operationToken ~= token or operationRuntimeEnv.__ARCHHUB_OPERATION_TOKEN ~= operationRuntimeId
        operationReleaseInputs(vim, heldKeys, heldMouse)
        if operationPlaying and operationToken == token then
            operationStopPlayback("Playback selesai")
            toast("Operation playback selesai", T.ok)
        end
    end)
end

-- Capture pointer/click/keyboard events only while the player interacts with game UI.
table.insert(connections, UIS.InputChanged:Connect(function(input)
    if not operationRecording or operationPaused then return end
    if input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
    local nx, ny, px, py = operationMousePosition()
    if isOverArchHub(px, py) then return end
    local now = os.clock()
    local last = operationLastMove
    if not last or now - last.time >= 0.025 or math.abs(px - last.x) + math.abs(py - last.y) >= 3 then
        operationLastMove = {time = now, x = px, y = py}
        operationAddEvent({kind = "move", x = nx, y = ny})
    end
end))

table.insert(connections, UIS.InputBegan:Connect(function(input)
    if not operationRecording or operationPaused then return end
    if UIS:GetFocusedTextBox() then return end
    local nx, ny, px, py = operationMousePosition()
    if isOverArchHub(px, py) then return end
    local kind = input.UserInputType
    if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2 then
        operationAddEvent({kind = "mouse", button = kind == Enum.UserInputType.MouseButton2 and "right" or "left", down = true, x = nx, y = ny})
    elseif kind == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
        for _, def in ipairs(features) do
            if def.key == input.KeyCode then return end
        end
        operationAddEvent({kind = "key", key = input.KeyCode.Name, down = true})
    end
end))

table.insert(connections, UIS.InputEnded:Connect(function(input)
    if not operationRecording or operationPaused then return end
    if UIS:GetFocusedTextBox() then return end
    local nx, ny, px, py = operationMousePosition()
    if isOverArchHub(px, py) then return end
    local kind = input.UserInputType
    if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2 then
        operationAddEvent({kind = "mouse", button = kind == Enum.UserInputType.MouseButton2 and "right" or "left", down = false, x = nx, y = ny})
    elseif kind == Enum.UserInputType.Keyboard and input.KeyCode ~= Enum.KeyCode.Unknown then
        for _, def in ipairs(features) do
            if def.key == input.KeyCode then return end
        end
        operationAddEvent({kind = "key", key = input.KeyCode.Name, down = false})
    end
end))

opRecordBtn.MouseButton1Click:Connect(operationStartRecording)
opPauseBtn.MouseButton1Click:Connect(function()
    if not operationRecording and not operationPlaying then return end
    operationSetPaused(not operationPaused)
end)
opStopBtn.MouseButton1Click:Connect(function()
    if operationRecording then operationStopRecording() end
    if operationPlaying then operationStopPlayback("Playback dihentikan") end
end)
opPlayBtn.MouseButton1Click:Connect(operationStartPlayback)
opLoopBtn.MouseButton1Click:Connect(function()
    operationLoop = not operationLoop
    opLoopBtn.Text = operationLoop and "LOOP ON" or "LOOP OFF"
    opLoopBtn.BackgroundColor3 = operationLoop and T.running or T.off
    opLoopBtn.TextColor3 = operationLoop and T.ok or T.muted
end)
opSpeedBox.FocusLost:Connect(function()
    local value = tonumber((opSpeedBox.Text:gsub("[xX%s]", "")))
    if value and value > 0 then
        operationSpeed = math.clamp(value, 0.25, 4)
    end
    opSpeedBox.Text = string.format("%gx", operationSpeed)
end)

local opRenameBtn = styledButton(pages.operation, "RENAME SELECTED", T.panel2, T.text, 30, 9)
local opDeleteBtn = styledButton(pages.operation, "DELETE SELECTED", T.panel, T.danger, 30, 10)
stroke(opDeleteBtn, T.danger, 1, 0.5)
opRenameBtn.MouseButton1Click:Connect(function()
    local rec = operationSelected and operationRecords[operationSelected]
    if not rec then toast("Pilih operation dulu", T.warn) return end
    promptRename(pages.operation, rec.name, function(name)
        if name ~= "" then rec.name = name end
        RecordingStorage.save()
        operationRefreshList()
    end)
end)
opDeleteBtn.MouseButton1Click:Connect(function()
    if operationPlaying then operationStopPlayback("Playback dihentikan") end
    if not operationSelected or not operationRecords[operationSelected] then
        toast("Pilih operation dulu", T.warn) return
    end
    table.remove(operationRecords, operationSelected)
    operationSelected = nil
    RecordingStorage.save()
    operationRefreshList()
    toast("Operation dihapus dari penyimpanan", T.muted)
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

    local targetSize
    if mode == "max" then
        targetSize = MAX_SIZE
        minBtn.Text = "–"
    else
        targetSize = NORMAL_SIZE
        minBtn.Text = "–"
    end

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
        local camera = workspace.CurrentCamera
        local view = camera and camera.ViewportSize or Vector2.new(1280, 720)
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
        local minX, minY = getIconBounds()
        local camera = workspace.CurrentCamera
        local view = camera and camera.ViewportSize or Vector2.new(1280, 720)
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

-- close: hentikan semuanya, putus koneksi, hapus GUI
closeBtn.MouseButton1Click:Connect(function()
    routeRunning = false
    routeToken += 1
    stopRecording("Selesai (sesi ini)")
    stopPlayback("")
    if operationRecording then operationStopRecording() end
    if operationPlaying then operationStopPlayback("Playback dihentikan") end
    WaypointStorage.save()
    operationRuntimeEnv.__ARCHHUB_OPERATION_TOKEN = operationRuntimeEnv.__ARCHHUB_OPERATION_TOKEN + 1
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
    run = function() replayLoop = not replayLoop end
})
addFeature({
    id = "nearest", name = "Nearest Start", page = "rec", kind = "toggle",
    key = nil,
    get = function() return startMode == "nearest" end,
    run = function() startMode = (startMode == "start") and "nearest" or "start" end
})

-- Operation Recorder hotkeys (opsional; default tanpa hotkey)
addFeature({
    id = "operationRecord", name = "Operation Record", page = "operationHotkey", kind = "action",
    key = nil, run = operationStartRecording
})
addFeature({
    id = "operationPlayback", name = "Operation Playback", page = "operationHotkey", kind = "action",
    key = nil, run = operationStartPlayback
})
addFeature({
    id = "operationPause", name = "Operation Pause/Resume", page = "operationHotkey", kind = "action",
    key = nil, run = function()
        if operationRecording or operationPlaying then operationSetPaused(not operationPaused) end
    end
})
addFeature({
    id = "operationStop", name = "Operation Stop", page = "operationHotkey", kind = "action",
    key = nil, run = function()
        if operationRecording then operationStopRecording() end
        if operationPlaying then operationStopPlayback("Playback dihentikan") end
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
    end
})

-- Anti AFK
-- Roblox mengeluarkan player yang idle ~20 menit. player.Idled terpicu sekitar
-- 2 menit idle; kita balas dengan input virtual agar timer idle direset.
local VirtualUser = game:GetService("VirtualUser")
local antiAfkEnabled = true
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
local holders = {route = pages.route, rec = recRight, settings = pages.settings}
for _, def in ipairs(features) do
    if holders[def.page] then
        buildFeatureRow(holders[def.page], def, def.rowOrder or def.order)
    end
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

noteLabel(pages.settings, "Waypoint disimpan otomatis per map (PlaceId). Rekaman Record dan Operation juga tersimpan di file executor jika readfile/writefile tersedia. Pin dan hotkey tetap session-only.", 999, T.muted, 48)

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
makeTab("operation", "Operation", 4)
makeTab("pinned", "Pinned", 5)
makeTab("settings", "Settings", 6)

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

    updateAllRows()
    if refreshHotkeyRows then refreshHotkeyRows() end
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
local initMsg = "ArchHub siap · Rekaman persistent storage · hotkey di Settings"
local initColor = T.accent
showTab("wp")
local waypointLoaded, waypointCount = WaypointStorage.load()
if waypointLoaded then
    setInfo(string.format("Dimuat: %d waypoint dari file map ini", waypointCount))
elseif waypointCount then
    setInfo(waypointCount)
end
updateAllRows()
refresh()
refreshRec()
operationRefreshList()
toast(initMsg, initColor)