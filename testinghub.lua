-- WAYPOINT MANAGER - LOCAL ONLY
-- Session-only; no server manipulation.
--
-- TAB WAYPOINT : save/rename/favorite/delete, search, teleport (tombol / klik 2x),
--                auto route dengan delay per waypoint (shortcut N)
-- TAB RECORD   : rekam pergerakan (shortcut R) dan replay (shortcut P) dengan metode HIBRID:
--                karakter digerakkan lewat Humanoid (gerak + lompat), lalu dikoreksi
--                ke jalur rekaman kalau melenceng.
-- Window       : minimize / maximize / close, shortcut B = minimize.

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local waypoints = {}
local selected = nil
local lastClickIndex, lastClickTime = nil, 0

---------------------------------------------------------------------
-- PENGATURAN
---------------------------------------------------------------------
local DEFAULT_DELAY = 5       -- detik (default delay tiap waypoint baru)
local MIN_DELAY = 0.5         -- detik
local MAX_DELAY = 86400       -- detik (24 jam)

local SAMPLE_INTERVAL = 0.1   -- rekam 10 titik per detik
local CORRECT_DIST = 4        -- stud; kalau selisih > ini, karakter di-snap ke jalur rekaman
local STEER_GAIN = 0.25       -- seberapa kuat Humanoid diarahkan kembali ke jalur
local LOOP_GAP = 2            -- detik jeda antar putaran replay
local MIN_SPEED, MAX_SPEED = 0.25, 3

local NORMAL_SIZE = UDim2.fromOffset(310, 555)
local MAX_SIZE = UDim2.fromOffset(420, 680)
local TITLE_H = 35
local MIN_SIZE = UDim2.fromOffset(310, TITLE_H)

local mode = "normal" -- "normal" | "max" | "min"
local connections = {}

-- state rute waypoint
local routeRunning = false
local routeToken = 0
local routeIndex = nil
local loopEnabled = false

-- state recorder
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

local gui = Instance.new("ScreenGui")
gui.Name = "WaypointManager"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local main = Instance.new("Frame")
main.Size = NORMAL_SIZE
main.Position = UDim2.new(0.5, -155, 0.5, -277)
main.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
main.BorderSizePixel = 0
main.ClipsDescendants = true
main.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = main

local function make(class, parent, props)
    local obj = Instance.new(class)
    for k, v in pairs(props) do
        obj[k] = v
    end
    obj.Parent = parent
    return obj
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
-- TITLE BAR
---------------------------------------------------------------------
local titleBar = make("Frame", main, {
    Size = UDim2.new(1, 0, 0, TITLE_H),
    BackgroundColor3 = Color3.fromRGB(22, 24, 31),
    BorderSizePixel = 0
})
make("UICorner", titleBar, {CornerRadius = UDim.new(0, 10)})

make("TextLabel", titleBar, {
    Size = UDim2.new(1, -110, 1, 0),
    Position = UDim2.fromOffset(12, 0),
    BackgroundTransparency = 1,
    Text = "WAYPOINT MANAGER",
    TextColor3 = Color3.new(1, 1, 1),
    TextSize = 15,
    TextXAlignment = Enum.TextXAlignment.Left,
    Font = Enum.Font.GothamBold
})

local function controlButton(text, offsetFromRight, color)
    return make("TextButton", titleBar, {
        Size = UDim2.fromOffset(26, 22),
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -offsetFromRight, 0.5, 0),
        BackgroundColor3 = color,
        Text = text,
        TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        AutoButtonColor = true
    })
end

local closeBtn = controlButton("✕", 8, Color3.fromRGB(170, 60, 60))
local maxBtn = controlButton("□", 40, Color3.fromRGB(60, 130, 90))
local minBtn = controlButton("–", 72, Color3.fromRGB(160, 120, 40))
for _, b in ipairs({closeBtn, maxBtn, minBtn}) do
    make("UICorner", b, {CornerRadius = UDim.new(0, 5)})
end

---------------------------------------------------------------------
-- CONTENT + TAB
---------------------------------------------------------------------
local content = make("Frame", main, {
    Size = UDim2.new(1, 0, 1, -TITLE_H),
    Position = UDim2.fromOffset(0, TITLE_H),
    BackgroundTransparency = 1,
    ClipsDescendants = true
})

local tabBar = make("Frame", content, {
    Size = UDim2.new(1, -20, 0, 26),
    Position = UDim2.fromOffset(10, 4),
    BackgroundTransparency = 1
})
make("UIListLayout", tabBar, {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder
})

local function tabButton(text, order)
    local b = make("TextButton", tabBar, {
        Size = UDim2.new(0.5, -3, 1, 0),
        LayoutOrder = order,
        BackgroundColor3 = Color3.fromRGB(45, 47, 57),
        Text = text,
        TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.GothamBold,
        TextSize = 12
    })
    make("UICorner", b, {CornerRadius = UDim.new(0, 5)})
    return b
end

local wpTab = tabButton("WAYPOINT", 1)
local recTab = tabButton("RECORD", 2)

local wpPage = make("Frame", content, {
    Size = UDim2.new(1, 0, 1, -34),
    Position = UDim2.fromOffset(0, 34),
    BackgroundTransparency = 1,
    ClipsDescendants = true
})

local recPage = make("Frame", content, {
    Size = UDim2.new(1, 0, 1, -34),
    Position = UDim2.fromOffset(0, 34),
    BackgroundTransparency = 1,
    ClipsDescendants = true,
    Visible = false
})

local function showTab(name)
    wpPage.Visible = (name == "wp")
    recPage.Visible = (name == "rec")
    wpTab.BackgroundColor3 = (name == "wp") and Color3.fromRGB(65, 90, 130) or Color3.fromRGB(45, 47, 57)
    recTab.BackgroundColor3 = (name == "rec") and Color3.fromRGB(65, 90, 130) or Color3.fromRGB(45, 47, 57)
end

wpTab.MouseButton1Click:Connect(function() showTab("wp") end)
recTab.MouseButton1Click:Connect(function() showTab("rec") end)

---------------------------------------------------------------------
-- PAGE WAYPOINT: UI
---------------------------------------------------------------------
local saveBtn = make("TextButton", wpPage, {
    Size = UDim2.new(1, -20, 0, 35),
    Position = UDim2.fromOffset(10, 8),
    BackgroundColor3 = Color3.fromRGB(45, 125, 90),
    Text = "+ SAVE CURRENT POSITION",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 13
})

local search = make("TextBox", wpPage, {
    Size = UDim2.new(1, -20, 0, 30),
    Position = UDim2.fromOffset(10, 51),
    BackgroundColor3 = Color3.fromRGB(45, 47, 57),
    PlaceholderText = "Search waypoint...",
    Text = "",
    TextColor3 = Color3.new(1, 1, 1),
    PlaceholderColor3 = Color3.fromRGB(170, 170, 170),
    ClearTextOnFocus = false,
    Font = Enum.Font.Gotham,
    TextSize = 12
})

-- list memanjang mengikuti tinggi window (sisakan 208px di bawah untuk panel)
local list = make("ScrollingFrame", wpPage, {
    Size = UDim2.new(1, -20, 1, -(88 + 208)),
    Position = UDim2.fromOffset(10, 88),
    BackgroundColor3 = Color3.fromRGB(38, 40, 49),
    BorderSizePixel = 0,
    CanvasSize = UDim2.new(),
    ScrollBarThickness = 4
})

local layout = make("UIListLayout", list, {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder
})

local info = make("TextLabel", wpPage, {
    Size = UDim2.new(1, -20, 0, 18),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 10, 1, -184),
    BackgroundTransparency = 1,
    Text = "Selected: none",
    TextColor3 = Color3.fromRGB(210, 210, 210),
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    Font = Enum.Font.Gotham,
    TextSize = 11
})

local statusLabel = make("TextLabel", wpPage, {
    Size = UDim2.new(1, -20, 0, 18),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 10, 1, -164),
    BackgroundTransparency = 1,
    Text = "Rute: idle",
    TextColor3 = Color3.fromRGB(150, 210, 170),
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    Font = Enum.Font.GothamMedium,
    TextSize = 11
})

-- baris delay + loop
local routeRow = make("Frame", wpPage, {
    Size = UDim2.new(1, -20, 0, 28),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 10, 1, -132),
    BackgroundTransparency = 1
})

make("TextLabel", routeRow, {
    Size = UDim2.fromOffset(88, 28),
    BackgroundTransparency = 1,
    Text = "Delay WP dipilih:",
    TextColor3 = Color3.fromRGB(210, 210, 210),
    TextXAlignment = Enum.TextXAlignment.Left,
    Font = Enum.Font.Gotham,
    TextSize = 10
})

local delayBox = make("TextBox", routeRow, {
    Size = UDim2.fromOffset(70, 28),
    Position = UDim2.fromOffset(90, 0),
    BackgroundColor3 = Color3.fromRGB(45, 47, 57),
    PlaceholderText = "5s / 2m",
    PlaceholderColor3 = Color3.fromRGB(150, 150, 150),
    Text = "",
    TextColor3 = Color3.new(1, 1, 1),
    ClearTextOnFocus = false,
    Font = Enum.Font.Gotham,
    TextSize = 12
})
make("UICorner", delayBox, {CornerRadius = UDim.new(0, 5)})

local loopBtn = make("TextButton", routeRow, {
    Size = UDim2.new(1, -168, 1, 0),
    Position = UDim2.fromOffset(168, 0),
    BackgroundColor3 = Color3.fromRGB(70, 72, 85),
    Text = "LOOP: OFF",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 11
})
make("UICorner", loopBtn, {CornerRadius = UDim.new(0, 5)})

local routeBtn = make("TextButton", wpPage, {
    Size = UDim2.new(1, -20, 0, 32),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 10, 1, -94),
    BackgroundColor3 = Color3.fromRGB(45, 125, 90),
    Text = "▶ START ROUTE  (N)",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 13
})
make("UICorner", routeBtn, {CornerRadius = UDim.new(0, 6)})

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

-- root hanya dianggap valid kalau karakter masih hidup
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

---------------------------------------------------------------------
-- TELEPORT
---------------------------------------------------------------------
local function teleportTo(wp)
    if not wp then
        info.Text = "Pilih waypoint dulu"
        return
    end

    local root = getRoot()
    if not root then
        info.Text = "Karakter tidak ditemukan"
        return
    end

    -- reset kecepatan agar tidak terlempar setelah pindah
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero

    -- naik 3 stud supaya tidak menyangkut di lantai
    root.CFrame = wp.cframe + Vector3.new(0, 3, 0)

    info.Text = "Teleported: " .. wp.name
end

---------------------------------------------------------------------
-- LIST WAYPOINT
---------------------------------------------------------------------
local function syncDelayBox()
    if delayBox:IsFocused() then return end
    local wp = selected and waypoints[selected]
    delayBox.Text = wp and fmtDuration(wp.delay) or ""
end

local function refresh()
    for _, child in ipairs(list:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end

    local filtered = {}
    local query = string.lower(search.Text)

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

        local color = Color3.fromRGB(52, 54, 65)
        if routeRunning and routeIndex == index then
            color = Color3.fromRGB(45, 110, 80)      -- waypoint yang sedang dijalankan rute
        elseif selected == index then
            color = Color3.fromRGB(65, 90, 130)
        end

        local btn = make("TextButton", list, {
            Size = UDim2.new(1, -8, 0, 30),
            LayoutOrder = order,
            BackgroundColor3 = color,
            Text = (wp.favorite and "★ " or "   ") .. wp.name .. "  ·  " .. fmtDuration(wp.delay),
            TextColor3 = Color3.new(1, 1, 1),
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.Gotham,
            TextSize = 12
        })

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
            info.Text = "Selected: " .. wp.name
            refresh()
        end)
    end

    list.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 5)
    syncDelayBox()
end

saveBtn.MouseButton1Click:Connect(function()
    local root = getRoot()
    if not root then return end

    local number = #waypoints + 1
    table.insert(waypoints, {
        name = "Waypoint " .. number,
        cframe = root.CFrame,
        favorite = false,
        delay = DEFAULT_DELAY
    })

    selected = #waypoints
    info.Text = "Saved: " .. waypoints[selected].name
    refresh()
end)

search:GetPropertyChangedSignal("Text"):Connect(refresh)

---------------------------------------------------------------------
-- DELAY PER WAYPOINT
---------------------------------------------------------------------
delayBox.FocusLost:Connect(function()
    local wp = selected and waypoints[selected]
    if not wp then
        info.Text = "Pilih waypoint dulu"
        delayBox.Text = ""
        return
    end

    local value = parseDuration(delayBox.Text)
    if value then
        wp.delay = value
        info.Text = wp.name .. " delay: " .. fmtDuration(value)
    else
        info.Text = "Delay tidak valid (contoh: 5, 30s, 2m, 1m30s)"
    end
    delayBox.Text = fmtDuration(wp.delay)
    refresh()
end)

---------------------------------------------------------------------
-- TOMBOL AKSI WAYPOINT
---------------------------------------------------------------------
local tpBtn = make("TextButton", wpPage, {
    Size = UDim2.new(1, -20, 0, 34),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 10, 1, -52),
    BackgroundColor3 = Color3.fromRGB(110, 80, 170),
    Text = "TELEPORT",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 13
})
make("UICorner", tpBtn, {CornerRadius = UDim.new(0, 6)})

tpBtn.MouseButton1Click:Connect(function()
    if not selected or not waypoints[selected] then
        info.Text = "Pilih waypoint dulu"
        return
    end
    teleportTo(waypoints[selected])
end)

local actionRow = make("Frame", wpPage, {
    Size = UDim2.new(1, -20, 0, 32),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 10, 1, -10),
    BackgroundTransparency = 1
})
make("UIListLayout", actionRow, {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder
})

local function actionButton(text, order, color, callback)
    local btn = make("TextButton", actionRow, {
        Size = UDim2.new(1/3, -4, 1, 0),
        LayoutOrder = order,
        BackgroundColor3 = color,
        Text = text,
        TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.GothamBold,
        TextSize = 11
    })
    btn.MouseButton1Click:Connect(callback)
end

actionButton("RENAME", 1, Color3.fromRGB(65, 90, 130), function()
    if not selected or not waypoints[selected] then return end

    local wp = waypoints[selected]
    local box = make("TextBox", wpPage, {
        Size = UDim2.fromOffset(200, 35),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.4),
        BackgroundColor3 = Color3.fromRGB(65, 65, 75),
        Text = wp.name,
        TextColor3 = Color3.new(1, 1, 1),
        ClearTextOnFocus = false,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        ZIndex = 5
    })

    box.FocusLost:Connect(function()
        if box.Text ~= "" then
            wp.name = box.Text
            info.Text = "Selected: " .. wp.name
        end
        box:Destroy()
        refresh()
    end)
    box:CaptureFocus()
end)

actionButton("FAVORITE", 2, Color3.fromRGB(145, 110, 45), function()
    if not selected or not waypoints[selected] then return end
    waypoints[selected].favorite = not waypoints[selected].favorite
    refresh()
end)

actionButton("DELETE", 3, Color3.fromRGB(145, 60, 60), function()
    if not selected or not waypoints[selected] then return end
    table.remove(waypoints, selected)
    selected = nil
    lastClickIndex = nil
    info.Text = "Selected: none"
    refresh()
end)

---------------------------------------------------------------------
-- AUTO ROUTE (WAYPOINT)
---------------------------------------------------------------------
local function setStatus(text)
    statusLabel.Text = text
end

local function updateRouteButton()
    if routeRunning then
        routeBtn.Text = "■ STOP ROUTE  (N)"
        routeBtn.BackgroundColor3 = Color3.fromRGB(170, 60, 60)
    else
        routeBtn.Text = "▶ START ROUTE  (N)"
        routeBtn.BackgroundColor3 = Color3.fromRGB(45, 125, 90)
    end
end

local function updateLoopButton()
    loopBtn.Text = loopEnabled and "LOOP: ON" or "LOOP: OFF"
    loopBtn.BackgroundColor3 = loopEnabled
        and Color3.fromRGB(60, 130, 160)
        or Color3.fromRGB(70, 72, 85)
end

local function stopRoute(message)
    if not routeRunning then return end
    routeRunning = false
    routeToken += 1          -- membatalkan thread rute yang sedang berjalan
    routeIndex = nil
    setStatus(message or "Rute dihentikan")
    updateRouteButton()
    refresh()
end

local function startRoute()
    if routeRunning then return end
    if recording or playing then
        setStatus("Hentikan rekaman/replay dulu")
        return
    end
    if #waypoints == 0 then
        setStatus("Belum ada waypoint untuk dijalankan")
        return
    end

    routeRunning = true
    routeToken += 1
    local token = routeToken
    updateRouteButton()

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
                            "WP %d/%d: %s  ·  lanjut dalam %s",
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
            updateRouteButton()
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

routeBtn.MouseButton1Click:Connect(toggleRoute)

loopBtn.MouseButton1Click:Connect(function()
    loopEnabled = not loopEnabled
    updateLoopButton()
end)

---------------------------------------------------------------------
-- PAGE RECORD: UI
---------------------------------------------------------------------
local recBtn = make("TextButton", recPage, {
    Size = UDim2.new(1, -20, 0, 35),
    Position = UDim2.fromOffset(10, 8),
    BackgroundColor3 = Color3.fromRGB(150, 55, 55),
    Text = "● RECORD  (R)",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 13
})
make("UICorner", recBtn, {CornerRadius = UDim.new(0, 6)})

local recList = make("ScrollingFrame", recPage, {
    Size = UDim2.new(1, -20, 1, -(51 + 166)),
    Position = UDim2.fromOffset(10, 51),
    BackgroundColor3 = Color3.fromRGB(38, 40, 49),
    BorderSizePixel = 0,
    CanvasSize = UDim2.new(),
    ScrollBarThickness = 4
})
local recLayout = make("UIListLayout", recList, {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder
})

local recInfo = make("TextLabel", recPage, {
    Size = UDim2.new(1, -20, 0, 18),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 10, 1, -142),
    BackgroundTransparency = 1,
    Text = "Belum ada rekaman",
    TextColor3 = Color3.fromRGB(210, 210, 210),
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    Font = Enum.Font.Gotham,
    TextSize = 11
})

local recStatus = make("TextLabel", recPage, {
    Size = UDim2.new(1, -20, 0, 18),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 10, 1, -122),
    BackgroundTransparency = 1,
    Text = "Idle",
    TextColor3 = Color3.fromRGB(150, 210, 170),
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    Font = Enum.Font.GothamMedium,
    TextSize = 11
})

-- baris speed + loop
local speedRow = make("Frame", recPage, {
    Size = UDim2.new(1, -20, 0, 28),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 10, 1, -90),
    BackgroundTransparency = 1
})

make("TextLabel", speedRow, {
    Size = UDim2.fromOffset(45, 28),
    BackgroundTransparency = 1,
    Text = "Speed:",
    TextColor3 = Color3.fromRGB(210, 210, 210),
    TextXAlignment = Enum.TextXAlignment.Left,
    Font = Enum.Font.Gotham,
    TextSize = 11
})

local speedBox = make("TextBox", speedRow, {
    Size = UDim2.fromOffset(60, 28),
    Position = UDim2.fromOffset(48, 0),
    BackgroundColor3 = Color3.fromRGB(45, 47, 57),
    Text = "1x",
    PlaceholderText = "1x",
    TextColor3 = Color3.new(1, 1, 1),
    ClearTextOnFocus = false,
    Font = Enum.Font.Gotham,
    TextSize = 12
})
make("UICorner", speedBox, {CornerRadius = UDim.new(0, 5)})

local replayLoopBtn = make("TextButton", speedRow, {
    Size = UDim2.new(1, -116, 1, 0),
    Position = UDim2.fromOffset(116, 0),
    BackgroundColor3 = Color3.fromRGB(70, 72, 85),
    Text = "LOOP: OFF",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 11
})
make("UICorner", replayLoopBtn, {CornerRadius = UDim.new(0, 5)})

-- baris play + pause
local playRow = make("Frame", recPage, {
    Size = UDim2.new(1, -20, 0, 34),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 10, 1, -48),
    BackgroundTransparency = 1
})
make("UIListLayout", playRow, {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 6),
    SortOrder = Enum.SortOrder.LayoutOrder
})

local playBtn = make("TextButton", playRow, {
    Size = UDim2.new(2/3, -3, 1, 0),
    LayoutOrder = 1,
    BackgroundColor3 = Color3.fromRGB(45, 125, 90),
    Text = "▶ PLAY  (P)",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 13
})
make("UICorner", playBtn, {CornerRadius = UDim.new(0, 6)})

local pauseBtn = make("TextButton", playRow, {
    Size = UDim2.new(1/3, -3, 1, 0),
    LayoutOrder = 2,
    BackgroundColor3 = Color3.fromRGB(70, 72, 85),
    Text = "PAUSE",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 12
})
make("UICorner", pauseBtn, {CornerRadius = UDim.new(0, 6)})

-- baris aksi rekaman
local recActionRow = make("Frame", recPage, {
    Size = UDim2.new(1, -20, 0, 32),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 10, 1, -10),
    BackgroundTransparency = 1
})
make("UIListLayout", recActionRow, {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder
})

local function recActionButton(text, order, color, textSize)
    return make("TextButton", recActionRow, {
        Size = UDim2.new(1/3, -4, 1, 0),
        LayoutOrder = order,
        BackgroundColor3 = color,
        Text = text,
        TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.GothamBold,
        TextSize = textSize or 11
    })
end

local recRenameBtn = recActionButton("RENAME", 1, Color3.fromRGB(65, 90, 130))
local recDeleteBtn = recActionButton("DELETE", 2, Color3.fromRGB(145, 60, 60))
local startModeBtn = recActionButton("MULAI: AWAL", 3, Color3.fromRGB(80, 80, 110), 10)

local function setRecStatus(text) recStatus.Text = text end
local function setRecInfo(text) recInfo.Text = text end

---------------------------------------------------------------------
-- RECORDER: LIST & TOMBOL
---------------------------------------------------------------------
local function refreshRec()
    for _, child in ipairs(recList:GetChildren()) do
        if child:IsA("TextButton") then
            child:Destroy()
        end
    end

    for i, rec in ipairs(recordings) do
        local btn = make("TextButton", recList, {
            Size = UDim2.new(1, -8, 0, 30),
            LayoutOrder = i,
            BackgroundColor3 = (recSelected == i)
                and Color3.fromRGB(65, 90, 130)
                or Color3.fromRGB(52, 54, 65),
            Text = "   " .. rec.name .. "  ·  " .. fmtDuration(rec.duration),
            TextColor3 = Color3.new(1, 1, 1),
            TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.Gotham,
            TextSize = 12
        })

        btn.MouseButton1Click:Connect(function()
            recSelected = i
            setRecInfo("Dipilih: " .. rec.name)
            refreshRec()
        end)
    end

    recList.CanvasSize = UDim2.fromOffset(0, recLayout.AbsoluteContentSize.Y + 5)
end

local function updateRecButton()
    if recording then
        recBtn.Text = "■ STOP REC  (R)"
        recBtn.BackgroundColor3 = Color3.fromRGB(200, 120, 40)
    else
        recBtn.Text = "● RECORD  (R)"
        recBtn.BackgroundColor3 = Color3.fromRGB(150, 55, 55)
    end
end

local function updatePlayButtons()
    if playing then
        playBtn.Text = "■ STOP  (P)"
        playBtn.BackgroundColor3 = Color3.fromRGB(170, 60, 60)
    else
        playBtn.Text = "▶ PLAY  (P)"
        playBtn.BackgroundColor3 = Color3.fromRGB(45, 125, 90)
    end
    pauseBtn.Text = paused and "RESUME" or "PAUSE"
    pauseBtn.BackgroundColor3 = paused
        and Color3.fromRGB(160, 120, 40)
        or Color3.fromRGB(70, 72, 85)
end

local function updateReplayLoopButton()
    replayLoopBtn.Text = replayLoop and "LOOP: ON" or "LOOP: OFF"
    replayLoopBtn.BackgroundColor3 = replayLoop
        and Color3.fromRGB(60, 130, 160)
        or Color3.fromRGB(70, 72, 85)
end

local function updateStartModeButton()
    startModeBtn.Text = (startMode == "start") and "MULAI: AWAL" or "MULAI: TERDEKAT"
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
    else
        setRecInfo("Rekaman terlalu pendek, dibuang")
    end

    setRecStatus("Idle")
    updateRecButton()
    refreshRec()
end

local function startRecording()
    if recording then return end
    if playing then
        setRecInfo("Hentikan replay dulu")
        return
    end
    if routeRunning then
        setRecInfo("Hentikan rute waypoint dulu")
        return
    end

    local hum = getHumanoid()
    if not getAliveRoot() or not hum then
        setRecInfo("Karakter tidak ditemukan")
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
    updateRecButton()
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
            setRecStatus(string.format("● Merekam  %s  ·  %d titik", fmtDuration(recElapsed), #currentFrames))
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

recBtn.MouseButton1Click:Connect(toggleRecording)

---------------------------------------------------------------------
-- RECORDER: REPLAY HIBRID
-- Humanoid:Move() + lompat mengikuti rekaman, lalu koreksi ke jalur:
--   * selisih kecil  -> Humanoid diarahkan (steer) kembali ke jalur
--   * selisih > CORRECT_DIST -> karakter di-snap ke posisi rekaman
---------------------------------------------------------------------
local PLAY_BIND = "WaypointManagerReplay"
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
    updatePlayButtons()
end

local function startPlayback()
    if playing then return end
    if recording then
        setRecInfo("Hentikan rekaman dulu")
        return
    end
    if routeRunning then
        setRecInfo("Hentikan rute waypoint dulu")
        return
    end

    local rec = recSelected and recordings[recSelected]
    if not rec then
        setRecInfo("Pilih rekaman dulu")
        return
    end

    playing = true
    paused = false
    playToken += 1
    local token = playToken
    updatePlayButtons()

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
            setRecStatus(string.format("⏸ Pause  %s / %s", fmtDuration(elapsed), fmtDuration(duration)))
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

        setRecStatus(string.format("▶ %s / %s  ·  %gx", fmtDuration(elapsed), fmtDuration(duration), replaySpeed))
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

playBtn.MouseButton1Click:Connect(togglePlayback)

pauseBtn.MouseButton1Click:Connect(function()
    if not playing then return end
    paused = not paused
    updatePlayButtons()
end)

replayLoopBtn.MouseButton1Click:Connect(function()
    replayLoop = not replayLoop
    updateReplayLoopButton()
end)

startModeBtn.MouseButton1Click:Connect(function()
    startMode = (startMode == "start") and "nearest" or "start"
    updateStartModeButton()
end)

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

---------------------------------------------------------------------
-- RECORDER: RENAME & DELETE
---------------------------------------------------------------------
recRenameBtn.MouseButton1Click:Connect(function()
    if not recSelected or not recordings[recSelected] then
        setRecInfo("Pilih rekaman dulu")
        return
    end

    local rec = recordings[recSelected]
    local box = make("TextBox", recPage, {
        Size = UDim2.fromOffset(200, 35),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.35),
        BackgroundColor3 = Color3.fromRGB(65, 65, 75),
        Text = rec.name,
        TextColor3 = Color3.new(1, 1, 1),
        ClearTextOnFocus = false,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        ZIndex = 5
    })

    box.FocusLost:Connect(function()
        if box.Text ~= "" then
            rec.name = box.Text
            setRecInfo("Dipilih: " .. rec.name)
        end
        box:Destroy()
        refreshRec()
    end)
    box:CaptureFocus()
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
end)

---------------------------------------------------------------------
-- WINDOW CONTROLS: MINIMIZE / MAXIMIZE / CLOSE
---------------------------------------------------------------------
local tweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function applyMode(newMode)
    mode = newMode

    local targetSize
    if mode == "min" then
        targetSize = MIN_SIZE
        minBtn.Text = "▢"
    elseif mode == "max" then
        targetSize = MAX_SIZE
        content.Visible = true
        minBtn.Text = "–"
    else
        targetSize = NORMAL_SIZE
        content.Visible = true
        minBtn.Text = "–"
    end

    local tween = TweenService:Create(main, tweenInfo, {Size = targetSize})
    tween.Completed:Connect(function()
        if mode == "min" then
            content.Visible = false -- layout disembunyikan, title bar tetap
        else
            refresh()
            refreshRec()
        end
    end)
    tween:Play()
end

-- minimize: toggle antara minimize dan normal (rute/replay tetap berjalan saat minimize)
local function toggleMinimize()
    if mode == "min" then
        applyMode("normal")
    else
        applyMode("min")
    end
end

minBtn.MouseButton1Click:Connect(toggleMinimize)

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
    stopPlayback("")
    for _, c in ipairs(connections) do
        c:Disconnect()
    end
    gui:Destroy()
end)

-- shortcut keyboard:
--   B = minimize / restore, N = start/stop rute waypoint,
--   R = record / stop record, P = play / stop replay
table.insert(connections, UIS.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end                 -- abaikan kalau input sudah dipakai game/chat
    if UIS:GetFocusedTextBox() then return end       -- abaikan saat sedang mengetik
    local key = input.KeyCode
    if key == Enum.KeyCode.B then
        toggleMinimize()
    elseif key == Enum.KeyCode.N then
        toggleRoute()
    elseif key == Enum.KeyCode.R then
        toggleRecording()
    elseif key == Enum.KeyCode.P then
        togglePlayback()
    end
end))

---------------------------------------------------------------------
-- DRAG WINDOW (hanya lewat title bar)
---------------------------------------------------------------------
local dragging, dragStart, startPos

titleBar.InputBegan:Connect(function(input)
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
showTab("wp")
updateRouteButton()
updateLoopButton()
updateRecButton()
updatePlayButtons()
updateReplayLoopButton()
updateStartModeButton()
refresh()
refreshRec()