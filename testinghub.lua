-- WAYPOINT MANAGER - LOCAL ONLY
-- Session-only; no server manipulation.

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")

local player = Players.LocalPlayer
local waypoints = {}
local selected = nil
local lastClickIndex, lastClickTime = nil, 0

local gui = Instance.new("ScreenGui")
gui.Name = "WaypointManager"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(310, 410)
main.Position = UDim2.new(0.5, -155, 0.5, -205)
main.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
main.BorderSizePixel = 0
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

local title = make("TextLabel", main, {
    Size = UDim2.new(1, -20, 0, 35),
    Position = UDim2.fromOffset(10, 5),
    BackgroundTransparency = 1,
    Text = "WAYPOINT MANAGER",
    TextColor3 = Color3.new(1,1,1),
    TextSize = 17,
    Font = Enum.Font.GothamBold
})

local saveBtn = make("TextButton", main, {
    Size = UDim2.new(1, -20, 0, 35),
    Position = UDim2.fromOffset(10, 45),
    BackgroundColor3 = Color3.fromRGB(45, 125, 90),
    Text = "+ SAVE CURRENT POSITION",
    TextColor3 = Color3.new(1,1,1),
    Font = Enum.Font.GothamBold,
    TextSize = 13
})

local search = make("TextBox", main, {
    Size = UDim2.new(1, -20, 0, 30),
    Position = UDim2.fromOffset(10, 88),
    BackgroundColor3 = Color3.fromRGB(45, 47, 57),
    PlaceholderText = "Search waypoint...",
    Text = "",
    TextColor3 = Color3.new(1,1,1),
    PlaceholderColor3 = Color3.fromRGB(170,170,170),
    ClearTextOnFocus = false,
    Font = Enum.Font.Gotham,
    TextSize = 12
})

local list = make("ScrollingFrame", main, {
    Size = UDim2.new(1, -20, 0, 165),
    Position = UDim2.fromOffset(10, 125),
    BackgroundColor3 = Color3.fromRGB(38, 40, 49),
    BorderSizePixel = 0,
    CanvasSize = UDim2.new(),
    ScrollBarThickness = 4
})

local layout = make("UIListLayout", list, {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder
})

local info = make("TextLabel", main, {
    Size = UDim2.new(1, -20, 0, 25),
    Position = UDim2.fromOffset(10, 295),
    BackgroundTransparency = 1,
    Text = "Selected: none",
    TextColor3 = Color3.fromRGB(210,210,210),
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
            TextColor3 = Color3.new(1,1,1),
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
-- Tombol teleport (lebar penuh)
local tpBtn = make("TextButton", main, {
    Size = UDim2.new(1, -20, 0, 34),
    Position = UDim2.fromOffset(10, 322),
    BackgroundColor3 = Color3.fromRGB(110, 80, 170),
    Text = "TELEPORT",
    TextColor3 = Color3.new(1,1,1),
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

local function actionButton(text, x, color, callback)
    local btn = make("TextButton", main, {
        Size = UDim2.fromOffset(90, 32),
        Position = UDim2.fromOffset(x, 366),
        BackgroundColor3 = color,
        Text = text,
        TextColor3 = Color3.new(1,1,1),
        Font = Enum.Font.GothamBold,
        TextSize = 11
    })
    btn.MouseButton1Click:Connect(callback)
end

actionButton("RENAME", 10, Color3.fromRGB(65,90,130), function()
    if not selected or not waypoints[selected] then return end

    local wp = waypoints[selected]
    local box = make("TextBox", main, {
        Size = UDim2.fromOffset(200, 35),
        Position = UDim2.fromOffset(55, 185),
        BackgroundColor3 = Color3.fromRGB(65,65,75),
        Text = wp.name,
        TextColor3 = Color3.new(1,1,1),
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

actionButton("FAVORITE", 110, Color3.fromRGB(145,110,45), function()
    if not selected or not waypoints[selected] then return end
    waypoints[selected].favorite = not waypoints[selected].favorite
    refresh()
end)

actionButton("DELETE", 210, Color3.fromRGB(145,60,60), function()
    if not selected or not waypoints[selected] then return end
    table.remove(waypoints, selected)
    selected = nil
    info.Text = "Selected: none"
    refresh()
end)

---------------------------------------------------------------------
-- DRAG WINDOW
---------------------------------------------------------------------
local dragging, dragStart, startPos

main.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = main.Position
    end
end)

UIS.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
    or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        main.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y
        )
    end
end)

UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

refresh()