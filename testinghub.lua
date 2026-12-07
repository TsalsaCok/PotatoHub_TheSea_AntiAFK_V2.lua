-- WAYPOINT MANAGER - LOCAL ONLY
-- Session-only; no server manipulation.
-- Fitur: save/rename/favorite/delete, search, teleport (tombol / klik 2x),
--        minimize / maximize / close, shortcut B untuk minimize.

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local waypoints = {}
local selected = nil
local lastClickIndex, lastClickTime = nil, 0

local NORMAL_SIZE = UDim2.fromOffset(310, 410)
local MAX_SIZE = UDim2.fromOffset(420, 560)
local TITLE_H = 35
local MIN_SIZE = UDim2.fromOffset(310, TITLE_H)

local mode = "normal" -- "normal" | "max" | "min"
local connections = {}

local gui = Instance.new("ScreenGui")
gui.Name = "WaypointManager"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local main = Instance.new("Frame")
main.Size = NORMAL_SIZE
main.Position = UDim2.new(0.5, -155, 0.5, -205)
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
-- CONTENT (semua isi window ada di sini)
---------------------------------------------------------------------
local content = make("Frame", main, {
    Size = UDim2.new(1, 0, 1, -TITLE_H),
    Position = UDim2.fromOffset(0, TITLE_H),
    BackgroundTransparency = 1,
    ClipsDescendants = true
})

local saveBtn = make("TextButton", content, {
    Size = UDim2.new(1, -20, 0, 35),
    Position = UDim2.fromOffset(10, 8),
    BackgroundColor3 = Color3.fromRGB(45, 125, 90),
    Text = "+ SAVE CURRENT POSITION",
    TextColor3 = Color3.new(1, 1, 1),
    Font = Enum.Font.GothamBold,
    TextSize = 13
})

local search = make("TextBox", content, {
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

-- list memanjang mengikuti tinggi window
local list = make("ScrollingFrame", content, {
    Size = UDim2.new(1, -20, 1, -(88 + 118)),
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

local info = make("TextLabel", content, {
    Size = UDim2.new(1, -20, 0, 25),
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 10, 1, -90),
    BackgroundTransparency = 1,
    Text = "Selected: none",
    TextColor3 = Color3.fromRGB(210, 210, 210),
    TextXAlignment = Enum.TextXAlignment.Left,
    Font = Enum.Font.Gotham,
    TextSize = 11
})

local function getRoot()
    local char = player.Character
    return char and char:FindFirstChild("HumanoidRootPart")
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
-- LIST
---------------------------------------------------------------------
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

        local btn = make("TextButton", list, {
            Size = UDim2.new(1, -8, 0, 30),
            LayoutOrder = order,
            BackgroundColor3 = selected == index
                and Color3.fromRGB(65, 90, 130)
                or Color3.fromRGB(52, 54, 65),
            Text = (wp.favorite and "★ " or "   ") .. wp.name,
            TextColor3 = Color3.new(1, 1, 1),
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
end

saveBtn.MouseButton1Click:Connect(function()
    local root = getRoot()
    if not root then return end

    local number = #waypoints + 1
    table.insert(waypoints, {
        name = "Waypoint " .. number,
        cframe = root.CFrame,
        favorite = false
    })

    selected = #waypoints
    info.Text = "Saved: " .. waypoints[selected].name
    refresh()
end)

search:GetPropertyChangedSignal("Text"):Connect(refresh)

---------------------------------------------------------------------
-- TOMBOL AKSI
---------------------------------------------------------------------
local tpBtn = make("TextButton", content, {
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

local actionRow = make("Frame", content, {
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
    local box = make("TextBox", content, {
        Size = UDim2.fromOffset(200, 35),
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.45),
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
    info.Text = "Selected: none"
    refresh()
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
        end
    end)
    tween:Play()
end

-- minimize: toggle antara minimize dan normal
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

-- close: hapus GUI dan putus semua koneksi
closeBtn.MouseButton1Click:Connect(function()
    for _, c in ipairs(connections) do
        c:Disconnect()
    end
    gui:Destroy()
end)

-- shortcut keyboard: tekan B untuk minimize / restore
table.insert(connections, UIS.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end                 -- abaikan kalau input sudah dipakai game/chat
    if UIS:GetFocusedTextBox() then return end       -- abaikan saat sedang mengetik (search / rename)
    if input.KeyCode == Enum.KeyCode.B then
        toggleMinimize()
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

refresh()