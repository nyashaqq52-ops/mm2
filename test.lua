-- MM2 Trigger UI 2.5 + Silent TEST 1: кнопки управления; L скрывает и возвращает интерфейс.
-- Включён после запуска; фокус окна, чат и меню временно приостанавливают работу.
-- Predict выбирает момент пересечения цели с прицелом; камера и курсор не перемещаются.
-- Сообщения скрипта доступны только в интерфейсе.
-- По умолчанию цель должна держать Knife. Упреждение приблизительное и регулируется.
local CONFIG = {GunName = "Gun", KnifeName = "Knife", Range = 1000}
if not game:IsLoaded() then game.Loaded:Wait() end
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local player = assert(Players.LocalPlayer, "Запусти скрипт на клиенте Roblox")
local playerGui = player:WaitForChild("PlayerGui")
local mouse = player:GetMouse()
local click = type(mouse1click) == "function" and mouse1click or nil
local press = type(mouse1press) == "function" and mouse1press or nil
local release = type(mouse1release) == "function" and mouse1release or nil
local clipboard = type(setclipboard) == "function" and setclipboard or nil
local activeCheck = type(isrbxactive) == "function" and isrbxactive or nil
local modes = {}
if click then modes[#modes + 1] = {id = "click", label = "Клик"} end
if press and release then modes[#modes + 1] = {id = "press", label = "Нажатие"} end
modes[#modes + 1] = {id = "tool", label = "Tool"}

local enabled, onlyKnife, focused = true, true, false
local stopped, busy, held, expanded = false, false, false, false
local interval, modeIndex, attempts = 0.35, 1, 0
local predictionEnabled, predictionStrength = true, 1
local predictionNote, cachedLead, lastPingAt = "Ожидание цели", 0.08, -math.huge
local lastAttempt, lastError, lastGun = -math.huge, "", "не найдено"
local heldTool, dragStart, dragPosition, dragInput
local connections, inputGeneration = {}, 0
local testCleanup
for _, name in ipairs({"MM2_TriggerBot_Rebuilt", "MM2_TriggerUI"}) do
    local old = playerGui:FindFirstChild(name)
    if old then old:Destroy() end
end

local C = {
    bg = Color3.fromRGB(16, 23, 34), card = Color3.fromRGB(24, 34, 48),
    line = Color3.fromRGB(45, 61, 78), text = Color3.fromRGB(238, 245, 251),
    muted = Color3.fromRGB(145, 162, 182), accent = Color3.fromRGB(74, 225, 191),
    dark = Color3.fromRGB(12, 45, 41), red = Color3.fromRGB(255, 123, 134),
    amber = Color3.fromRGB(247, 197, 111),
}
local function make(class, parent, props)
    local item = Instance.new(class)
    for key, value in pairs(props or {}) do item[key] = value end
    item.Parent = parent
    return item
end
local function round(item, radius)
    make("UICorner", item, {CornerRadius = UDim.new(0, radius or 12)})
end
local function text(parent, name, content, x, y, w, h, size, color)
    return make("TextLabel", parent, {Name = name, Text = content,
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundTransparency = 1, TextColor3 = color or C.text,
        Font = Enum.Font.Gotham, TextSize = size or 14,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
        AutoLocalize = false})
end
local function button(parent, name, content, x, y, w, h)
    local b = make("TextButton", parent, {Name = name, Text = content,
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = C.card, BorderSizePixel = 0, TextColor3 = C.text,
        Font = Enum.Font.GothamMedium, TextSize = 13, AutoButtonColor = true,
        AutoLocalize = false})
    round(b, 10)
    return b
end
local gui = make("ScreenGui", playerGui, {Name = "MM2_TriggerUI", ResetOnSpawn = false, Enabled = true,
    IgnoreGuiInset = true, DisplayOrder = 100, ZIndexBehavior = Enum.ZIndexBehavior.Sibling})
local panel = make("Frame", gui, {Name = "Panel", Position = UDim2.fromOffset(24, 92),
    Size = UDim2.fromOffset(360, 830), BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true})
round(panel, 18)
make("UIStroke", panel, {Color = C.line, Thickness = 1, Transparency = 0.15})
local scale = make("UIScale", panel, {Scale = 1})
local header = make("Frame", panel, {Name = "DragHandle", Position = UDim2.fromOffset(0, 0),
    Size = UDim2.fromOffset(264, 64), BackgroundTransparency = 1, Active = true})
text(header, "Title", "TRIGGER", 20, 15, 190, 24, 22)
text(header, "Subtitle", "MM2  /  L: СКРЫТЬ ОКНО", 21, 42, 220, 16, 10, C.muted)
local minimize = button(panel, "Minimize", "−", 276, 19, 28, 28)
local close = button(panel, "Close", "×", 312, 19, 28, 28)
close.TextColor3 = C.muted
local statusBox = make("Frame", panel, {Name = "StatusCard", Position = UDim2.fromOffset(20, 78),
    Size = UDim2.fromOffset(320, 86), BackgroundColor3 = C.card, BorderSizePixel = 0})
round(statusBox, 12)
local dot = make("Frame", statusBox, {Name = "StatusDot", Position = UDim2.fromOffset(14, 18),
    Size = UDim2.fromOffset(7, 7), BackgroundColor3 = C.accent, BorderSizePixel = 0})
round(dot, 8)
local statusTitle = text(statusBox, "StatusTitle", "Готов к работе", 32, 10, 274, 24, 16)
local statusDetail = text(statusBox, "StatusDetail", "Вернись в окно Roblox и возьми пистолет.", 14, 37, 292, 38, 12, C.muted)
statusDetail.TextWrapped = true
statusDetail.TextYAlignment = Enum.TextYAlignment.Top
local toggle = button(panel, "Toggle", "ПРИОСТАНОВИТЬ", 20, 180, 320, 48)
toggle.Font = Enum.Font.GothamBold
toggle.TextSize = 14
text(panel, "TargetHeading", "ЦЕЛЬ", 21, 244, 180, 14, 10, C.muted)
local knifeButton = button(panel, "KnifeTarget", "С ножом", 20, 268, 154, 34)
local anyButton = button(panel, "AnyTarget", "Любой игрок", 186, 268, 154, 34)
text(panel, "ModeHeading", "Способ выстрела", 21, 322, 160, 24, 12, C.muted)
local modeButton = button(panel, "FireMode", "", 186, 317, 154, 34)
text(panel, "DelayHeading", "Интервал попыток", 21, 370, 160, 24, 12, C.muted)
local minus = button(panel, "DelayMinus", "−", 211, 366, 30, 32)
local delayLabel = text(panel, "DelayValue", "", 241, 366, 69, 32, 13)
delayLabel.TextXAlignment = Enum.TextXAlignment.Center
local plus = button(panel, "DelayPlus", "+", 310, 366, 30, 32)
text(panel, "PredictHeading", "Упреждение", 21, 418, 160, 24, 12, C.muted)
local predictButton = button(panel, "PredictToggle", "Predict: ВКЛ", 186, 413, 154, 34)
text(panel, "StrengthHeading", "Сила Predict", 21, 466, 160, 24, 12, C.muted)
local predictMinus = button(panel, "PredictMinus", "−", 211, 462, 30, 32)
local strengthLabel = text(panel, "PredictStrength", "1,00×", 241, 462, 69, 32, 13)
strengthLabel.TextXAlignment = Enum.TextXAlignment.Center
local predictPlus = button(panel, "PredictPlus", "+", 310, 462, 30, 32)
local detailsButton = button(panel, "Details", "Диагностика  +", 20, 795, 156, 22)
detailsButton.BackgroundTransparency = 1
detailsButton.TextColor3 = C.muted
detailsButton.TextSize = 11
detailsButton.TextXAlignment = Enum.TextXAlignment.Left
local countLabel = text(panel, "AttemptCount", "Попыток: 0", 182, 795, 158, 22, 11, C.muted)
countLabel.TextXAlignment = Enum.TextXAlignment.Right
local details = make("Frame", panel, {Name = "Diagnostics", Position = UDim2.fromOffset(20, 834),
    Size = UDim2.fromOffset(320, 132), BackgroundColor3 = C.card, BorderSizePixel = 0,
    Visible = false, ClipsDescendants = true})
round(details, 12)
local diagnosticsText = text(details, "DiagnosticsText", "", 12, 8, 296, 90, 11, C.muted)
diagnosticsText.TextWrapped = true
diagnosticsText.TextYAlignment = Enum.TextYAlignment.Top
local copyButton = button(details, "CopyDiagnostics", "Скопировать диагностику", 10, 101, 300, 24)
copyButton.TextSize = 11
local restore = button(gui, "Restore", "●  TRIGGER  ·  открыть", 24, 92, 218, 42)
restore.Visible = false
restore.TextColor3 = C.accent
make("UIStroke", restore, {Color = C.line, Thickness = 1})

local function connect(event, callback)
    connections[#connections + 1] = event:Connect(callback)
end
local function releaseInputs()
    inputGeneration = inputGeneration + 1
    if held then held = false; pcall(release) end
    local tool = heldTool
    heldTool = nil
    if tool then pcall(function() tool:Deactivate() end) end
    busy = false
end
local function stop()
    if stopped then return end
    stopped, enabled = true, false
    if testCleanup then testCleanup() end
    releaseInputs()
    for _, connection in ipairs(connections) do connection:Disconnect() end
    gui:Destroy()
end
local function status(title, detail, color)
    statusTitle.Text, statusDetail.Text = title, detail
    dot.BackgroundColor3 = color or C.accent
end
local function diagnosticReport()
    return string.format("MM2 Trigger UI 2.5 + Silent TEST 1\nСтатус: %s\n%s\nОружие: %s\nСпособ: %s\nmouse1click: %s; press/release: %s\nПопыток: %d\nОшибка: %s",
        statusTitle.Text, statusDetail.Text, lastGun, modes[modeIndex].label,
        tostring(click ~= nil), tostring(press ~= nil and release ~= nil), attempts,
        lastError ~= "" and lastError or "нет")
        .. string.format("\nPredict: %s; %.2fx\n%s", predictionEnabled and "ВКЛ" or "ВЫКЛ", predictionStrength, predictionNote)
end
local function refresh()
    toggle.Text = enabled and "ПРИОСТАНОВИТЬ" or "ВКЛЮЧИТЬ"
    toggle.BackgroundColor3 = enabled and C.accent or C.card
    toggle.TextColor3 = enabled and C.dark or C.text
    knifeButton.BackgroundColor3 = onlyKnife and C.dark or C.card
    knifeButton.TextColor3 = onlyKnife and C.accent or C.muted
    anyButton.BackgroundColor3 = onlyKnife and C.card or C.dark
    anyButton.TextColor3 = onlyKnife and C.muted or C.accent
    modeButton.Text = modes[modeIndex].label .. (#modes > 1 and "  ›" or "")
    delayLabel.Text = string.format("%.2f с", interval):gsub("%.", ",")
    predictButton.Text = predictionEnabled and "Predict: ВКЛ" or "Predict: ВЫКЛ"
    predictButton.BackgroundColor3 = predictionEnabled and C.dark or C.card
    predictButton.TextColor3 = predictionEnabled and C.accent or C.muted
    strengthLabel.Text = string.format("%.2f×", predictionStrength):gsub("%.", ",")
    countLabel.Text = "Попыток: " .. attempts
    restore.Text = enabled and "●  TRIGGER  ·  открыть" or "○  ПАУЗА  ·  открыть"
    if expanded then diagnosticsText.Text = diagnosticReport() end
end
local function fitPanel()
    local camera = workspace.CurrentCamera
    if not camera then return end
    local view = camera.ViewportSize
    local height = expanded and 982 or 830
    scale.Scale = math.max(0.45, math.min(1, (view.X - 32) / 360, (view.Y - 80) / height))
    panel.Position = UDim2.fromOffset(
        math.max(8, math.min(panel.Position.X.Offset, view.X - 360 * scale.Scale - 8)),
        math.max(60, math.min(panel.Position.Y.Offset, view.Y - height * scale.Scale - 8)))
end
local function windowActive()
    if activeCheck then
        local ok, value = pcall(activeCheck)
        if ok and type(value) == "boolean" then return value end
    end
    return focused
end
local function overOwnUI()
    if not gui.Enabled then return false end
    local pos = Input:GetMouseLocation()
    local widget = panel.Visible and panel or restore
    local origin, size = widget.AbsolutePosition, widget.AbsoluteSize
    return widget.Visible and pos.X >= origin.X and pos.X <= origin.X + size.X
        and pos.Y >= origin.Y and pos.Y <= origin.Y + size.Y
end
local function blockedByUI()
    if overOwnUI() then return true end
    local pos = Input:GetMouseLocation()
    for _, object in ipairs(playerGui:GetGuiObjectsAtPosition(pos.X, pos.Y)) do
        if not object:IsDescendantOf(gui) and object.Visible
            and (object:IsA("GuiButton") or object:IsA("TextBox")) then return true end
    end
    return false
end
local function characterFromPart(part)
    local current = part
    while current and current ~= workspace do
        if current:IsA("Model") then
            local owner = Players:GetPlayerFromCharacter(current)
            if owner then return current, owner end
        end
        current = current.Parent
    end
end
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true
local predictParams = RaycastParams.new()
predictParams.FilterType = Enum.RaycastFilterType.Exclude
predictParams.IgnoreWater = true
local bodyNames = {"UpperTorso", "LowerTorso", "Torso", "Head"}
local function leadSeconds()
    if os.clock() - lastPingAt >= 1 then
        lastPingAt = os.clock()
        local ok, ping = pcall(function() return player:GetNetworkPing() end)
        if ok and type(ping) == "number" and ping >= 0 and ping < math.huge then
            cachedLead = math.max(0.02, math.min(0.2, ping * 0.5 + 0.02))
        else
            cachedLead = 0.08
        end
    end
    return math.min(0.25, cachedLead * predictionStrength)
end
local function eligibleTarget(target, owner)
    if not target or owner == player then return false end
    local human = target:FindFirstChildOfClass("Humanoid")
    if not human or human.Health <= 0 or target:FindFirstChildOfClass("ForceField") then return false end
    if onlyKnife then
        local knife = target:FindFirstChild(CONFIG.KnifeName)
        if not knife or not knife:IsA("Tool") then return false end
    end
    return true
end
local function rayBoxDistance(ray, part, offset)
    local origin = part.CFrame:PointToObjectSpace(ray.Origin - offset)
    local direction = part.CFrame:VectorToObjectSpace(ray.Direction)
    local half = part.Size * 0.45 -- Чуть меньше габаритов: не стреляем на самом краю.
    local near, far = 0, CONFIG.Range
    for _, axis in ipairs({"X", "Y", "Z"}) do
        local o, d, h = origin[axis], direction[axis], half[axis]
        if math.abs(d) < 0.000001 then
            if o < -h or o > h then return nil end
        else
            local a, b = (-h - o) / d, (h - o) / d
            if a > b then a, b = b, a end
            near, far = math.max(near, a), math.min(far, b)
            if near > far then return nil end
        end
    end
    return near
end
local function predictedTarget(ray, character, gun, hit, currentTarget, currentOwner)
    local seconds = leadSeconds()
    local bestTarget, bestOwner, bestPoint, bestDistance, bestForecast
    predictionNote = string.format("Упреждение %.0f мс; жду пересечения прицела", seconds * 1000)
    for _, owner in ipairs(Players:GetPlayers()) do
        local target = owner.Character
        if eligibleTarget(target, owner) then
            local root = target:FindFirstChild("HumanoidRootPart")
                or target:FindFirstChild("UpperTorso") or target:FindFirstChild("Torso")
            local velocity = root and root:IsA("BasePart") and root.AssemblyLinearVelocity
            local distance, usedForecast
            if velocity and velocity.Magnitude == velocity.Magnitude and velocity.Magnitude < math.huge then
                usedForecast = true
                local offset = velocity * seconds
                if offset.Magnitude > 3 then offset = offset.Unit * 3 end
                local foundBody = false
                for _, name in ipairs(bodyNames) do
                    local part = target:FindFirstChild(name)
                    if part and part:IsA("BasePart") then
                        foundBody = true
                        local d = rayBoxDistance(ray, part, offset)
                        if d and (not distance or d < distance) then distance = d end
                    end
                end
                if not foundBody and root then distance = rayBoxDistance(ray, root, offset) end
            elseif target == currentTarget and owner == currentOwner and hit then
                -- При отсутствии данных движения сохраняем обычное срабатывание.
                distance = (hit.Position - ray.Origin).Magnitude
            end
            if distance and distance <= CONFIG.Range and (not bestDistance or distance < bestDistance) then
                local point = ray.Origin + ray.Direction * distance
                predictParams.FilterDescendantsInstances = {character, target}
                local wall = workspace:Raycast(ray.Origin, ray.Direction * distance, predictParams)
                local handle = gun:FindFirstChild("Handle")
                local muzzleWall
                if handle and handle:IsA("BasePart") then
                    muzzleWall = workspace:Raycast(handle.Position, point - handle.Position, predictParams)
                end
                if not wall and not muzzleWall then
                    bestTarget, bestOwner, bestPoint, bestDistance, bestForecast = target, owner, point, distance, usedForecast
                end
            end
        end
    end
    if bestTarget then
        predictionNote = bestForecast
            and string.format("%s: пересечение прицела примерно через %.0f мс", bestOwner.Name, seconds * 1000)
            or "Нет данных движения: обычное срабатывание по текущей цели"
    end
    return bestTarget, bestOwner, bestPoint
end
-- Experimental radius-limited redirection. Does not move the camera or cursor.
local silentEnabled, hookReady, silentRadius = false, false, 35
local pendingShot, rewritten, testMessage = nil, 0, "ТЕСТ · выключен"
local silentButton = button(panel, "SilentTest", "Silent · ТЕСТ: ВЫКЛ", 20, 644, 320, 34)
text(panel, "RadiusHeading", "Радиус у прицела", 21, 690, 170, 24, 12, C.muted)
local radiusMinus = button(panel, "RadiusMinus", "−", 211, 686, 30, 32)
local radiusLabel = text(panel, "RadiusValue", "35 px", 241, 686, 69, 32, 13)
radiusLabel.TextXAlignment = Enum.TextXAlignment.Center
local radiusPlus = button(panel, "RadiusPlus", "+", 310, 686, 30, 32)
local testLabel = text(panel, "TestState", testMessage, 20, 730, 320, 50, 11, C.muted)
testLabel.TextWrapped = true
local circle = make("Frame", gui, {Name = "TestRadius", AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundTransparency = 1, Size = UDim2.fromOffset(70, 70), Visible = false})
round(circle, 1000)
make("UIStroke", circle, {Color = C.accent, Thickness = 1, Transparency = 0.3})
local function testState(message)
    testMessage = message
    testLabel.Text = message
end
local function validTarget(owner, target)
    return owner and owner ~= player and owner.Character == target and eligibleTarget(target, owner)
end
local function targetPoint(target)
    return target:FindFirstChild("UpperTorso") or target:FindFirstChild("Torso")
        or target:FindFirstChild("HumanoidRootPart") or target:FindFirstChild("Head")
end
local function screenDistance(part)
    local camera = workspace.CurrentCamera
    if not camera then return nil end
    local projected, visible = camera:WorldToViewportPoint(part.Position)
    if not visible or projected.Z <= 0 then return nil end
    local inset = GuiService:GetGuiInset()
    local cursor = Input:GetMouseLocation() - inset
    return (Vector2.new(projected.X, projected.Y) - cursor).Magnitude
end
local silentParams = RaycastParams.new()
silentParams.FilterType = Enum.RaycastFilterType.Exclude
silentParams.IgnoreWater = true
local function clearPath(target, gun, point)
    local camera = workspace.CurrentCamera
    local handle = gun:FindFirstChild("Handle")
    if not camera or not handle or not handle:IsA("BasePart") then return false end
    silentParams.FilterDescendantsInstances = {player.Character, target}
    return not workspace:Raycast(camera.CFrame.Position, point - camera.CFrame.Position, silentParams)
        and not workspace:Raycast(handle.Position, point - handle.Position, silentParams)
end
local function selectSilentTarget(gun)
    local best, ownerBest, pointBest, bestDistance = nil, nil, nil, silentRadius
    for _, owner in ipairs(Players:GetPlayers()) do
        local target = owner.Character
        if validTarget(owner, target) then
            local part = targetPoint(target)
            if part and part:IsA("BasePart") then
                local distance = screenDistance(part)
                if distance and distance <= bestDistance and clearPath(target, gun, part.Position) then
                    local point = part.Position
                    if predictionEnabled then
                        local velocity = part.AssemblyLinearVelocity
                        if velocity.Magnitude == velocity.Magnitude and velocity.Magnitude < 80 then
                            local offset = velocity * math.min(0.1, leadSeconds())
                            if offset.Magnitude > 1 then offset = offset.Unit end
                            point = point + offset
                        end
                    end
                    if clearPath(target, gun, point) then
                        best, ownerBest, pointBest, bestDistance = target, owner, point, distance
                    end
                end
            end
        end
    end
    return best, ownerBest, pointBest
end
local function rewriteShot(object, method, args)
    local shot = pendingShot
    if not shot or shot.used or os.clock() > shot.expires or stopped or not enabled or not silentEnabled then return end
    if method ~= "InvokeServer" or typeof(object) ~= "Instance" or object.Name ~= "ShootGun"
        or not object:IsA("RemoteFunction") or not object:IsDescendantOf(shot.gun)
        or typeof(args[2]) ~= "Vector3" then return end
    if not windowActive() or Input:GetFocusedTextBox() or GuiService.MenuIsOpen or blockedByUI() then return end
    if shot.gun.Parent ~= player.Character or not validTarget(shot.owner, shot.target) then return end
    local part = targetPoint(shot.target)
    if not part then return end
    local distance = screenDistance(part)
    if not distance or distance > silentRadius or not clearPath(shot.target, shot.gun, shot.point) then return end
    args[2] = shot.point
    shot.used = true
    rewritten = rewritten + 1
    -- The diagnostic confirms rewriting, never claims that the server registered a hit.
end
local function installSilentHook()
    if hookReady then return true end
    if type(getnamecallmethod) ~= "function" then return false, "Нет getnamecallmethod в исполнителе" end
    local oldNamecall
    local wrapper = function(object, ...)
        local method = getnamecallmethod()
        local args = table.pack(...)
        local ok = pcall(rewriteShot, object, method, args)
        if not ok then silentEnabled = false; pendingShot = nil end
        return oldNamecall(object, table.unpack(args, 1, args.n))
    end
    if type(newcclosure) == "function" then
        local ok, wrapped = pcall(newcclosure, wrapper)
        if not ok then return false, "Не удалось создать обработчик" end
        wrapper = wrapped
    end
    if type(hookmetamethod) == "function" then
        local ok, old = pcall(hookmetamethod, game, "__namecall", wrapper)
        if not ok then return false, "Исполнитель отклонил hookmetamethod" end
        oldNamecall = old
    elseif type(getrawmetatable) == "function" and type(setreadonly) == "function" then
        local ok, meta = pcall(getrawmetatable, game)
        if not ok or type(meta) ~= "table" or type(meta.__namecall) ~= "function" then
            return false, "Нет доступа к обработчику вызовов"
        end
        oldNamecall = meta.__namecall
        local changed = false
        local installed = pcall(function()
            setreadonly(meta, false)
            meta.__namecall = wrapper
            changed = true
        end)
        pcall(setreadonly, meta, true)
        if not installed or not changed then return false, "Исполнитель запрещает замену обработчика" end
    else
        return false, "Исполнитель не поддерживает необходимые функции"
    end
    if type(oldNamecall) ~= "function" then return false, "Не получен исходный обработчик" end
    hookReady = true
    return true
end
local function testOff(reason)
    silentEnabled, pendingShot = false, nil
    circle.Visible = false
    silentButton.Text = "Silent · ТЕСТ: ВЫКЛ"
    silentButton.TextColor3 = C.muted
    testState(reason or "ТЕСТ · выключен")
end
testCleanup = function()
    -- Leave a pass-through wrapper instead of overwriting another script's later hook.
    silentEnabled, pendingShot = false, nil
end
connect(silentButton.Activated, function()
    if silentEnabled then testOff(); return end
    local ok, reason = installSilentHook()
    if not ok then testOff(reason); return end
    silentEnabled = true
    silentButton.Text = "Silent · ТЕСТ: ВКЛ"
    silentButton.TextColor3 = C.accent
    testState("Ожидание цели в круге. Первый выстрел проверит совместимость.")
end)
connect(radiusMinus.Activated, function() silentRadius = math.max(10, silentRadius - 5) end)
connect(radiusPlus.Activated, function() silentRadius = math.min(100, silentRadius + 5) end)
connect(Run.RenderStepped, function()
    if stopped then return end
    local cursor = Input:GetMouseLocation()
    circle.Position = UDim2.fromOffset(cursor.X, cursor.Y)
    circle.Size = UDim2.fromOffset(silentRadius * 2, silentRadius * 2)
    circle.Visible = silentEnabled and panel.Visible
    radiusLabel.Text = tostring(silentRadius) .. " px"
end)

local function fail(err)
    lastError = tostring(err)
    enabled = false
    releaseInputs()
    status("Ошибка выполнения", "Открой диагностику. Можно выбрать другой способ выстрела.", C.red)
    refresh()
end
local function fire(gun)
    busy = true
    local chosen, generation = modes[modeIndex].id, inputGeneration
    local function finish()
        if not stopped and inputGeneration == generation then releaseInputs() end
    end
    local ok, err = pcall(function()
        if chosen == "click" then click(); busy = false
        elseif chosen == "press" then
            held = true
            press()
            task.delay(0.04, finish)
        else
            heldTool = gun
            gun:Activate()
            task.delay(0.04, finish)
        end
    end)
    if not ok then fail(err) end
end
local function silentStep(gun)
    if pendingShot then
        if pendingShot.used then
            testState("Перенаправлений: " .. rewritten .. ". Попадание проверяй в игре.")
            pendingShot = nil
        elseif os.clock() > pendingShot.expires then
            testOff("ShootGun не подтверждён: тест остановлен. Нажми «Включить» для обычного триггера.")
            enabled = false
            releaseInputs()
            refresh()
            return
        else
            return
        end
    end
    local target, owner, point = selectSilentTarget(gun)
    if not target then status("ТЕСТ · ожидание", "Нужна подходящая цель в круге без препятствий."); return end
    if Input:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then return end
    if os.clock() - lastAttempt < interval then return end
    pendingShot = {target = target, owner = owner, gun = gun, point = point, expires = os.clock() + 0.6}
    lastAttempt = os.clock()
    attempts = attempts + 1
    fire(gun)
    status("ТЕСТ: " .. owner.Name, "Проверяю перенаправление выстрела.")
end
local function step()
    if stopped then return end
    if gui.Parent ~= playerGui then stop(); return end
    if not enabled then
        if lastError == "" then status("Пауза", "Нажми «Включить» в этом окне.", C.muted) end
        return
    end
    if not windowActive() or Input:GetFocusedTextBox() or GuiService.MenuIsOpen then
        releaseInputs()
        status("Ожидание игры", "Вернись в Roblox и закрой чат или меню.", C.amber)
        return
    end
    if busy then return end
    local character = player.Character
    local human = character and character:FindFirstChildOfClass("Humanoid")
    if not human or human.Health <= 0 then
        lastGun = "не найдено"
        status("Ожидание персонажа", "Скрипт продолжит работу после появления персонажа.", C.amber)
        return
    end
    local gun = character:FindFirstChild(CONFIG.GunName)
    lastGun = gun and gun.Name or "не найдено"
    if not gun or not gun:IsA("Tool") then
        status("Нужен пистолет", "Возьми " .. CONFIG.GunName .. " в руки.", C.amber)
        return
    end
    if not gun.Enabled then status("Оружие недоступно", "Ожидание готовности пистолета.", C.amber); return end
    if blockedByUI() then status("Курсор над меню", "Перемести курсор с интерфейса на игровое поле.", C.muted); return end
    if silentEnabled then silentStep(gun); return end
    params.FilterDescendantsInstances = {character}
    local ray = mouse.UnitRay
    local hit = workspace:Raycast(ray.Origin, ray.Direction * CONFIG.Range, params)
    local target, owner
    if hit then target, owner = characterFromPart(hit.Instance) end
    local aimPoint = hit and hit.Position
    if predictionEnabled then
        target, owner, aimPoint = predictedTarget(ray, character, gun, hit, target, owner)
        if not target then
            status("Predict: ожидание", "Жду, когда подходящая цель пересечёт прицел. Камера остаётся под твоим управлением.")
            return
        end
    else
        predictionNote = "Predict выключен — обычное наведение"
    end
    if not target or owner == player then status("Ожидание цели", "Наведи курсор на игрока."); return end
    local targetHuman = target:FindFirstChildOfClass("Humanoid")
    if not targetHuman or targetHuman.Health <= 0 or target:FindFirstChildOfClass("ForceField") then
        status("Цель недоступна", "Игрок не жив или защищён.", C.muted)
        return
    end
    if onlyKnife then
        local knife = target:FindFirstChild(CONFIG.KnifeName)
        if not knife or not knife:IsA("Tool") then
            status("У цели нет ножа", "«С ножом» требует Knife в руках. Скрытый нож не определяется.", C.amber)
            return
        end
    end
    local handle = gun:FindFirstChild("Handle")
    if not predictionEnabled and handle and handle:IsA("BasePart") then
        local obstruction = workspace:Raycast(handle.Position, aimPoint - handle.Position, params)
        if obstruction and not obstruction.Instance:IsDescendantOf(target) then
            status("Путь перекрыт", "Между пистолетом и целью есть препятствие.", C.amber)
            return
        end
    end
    if Input:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
        status("Ручной выстрел", "Отпусти левую кнопку мыши.")
        return
    end
    status("Цель: " .. owner.Name, onlyKnife and "Игрок держит нож. Проверяю готовность." or "Любой игрок: роль не проверяется, включая невиновных.")
    if os.clock() - lastAttempt < interval then return end
    lastAttempt = os.clock()
    attempts = attempts + 1
    fire(gun)
    if enabled then status("Цель: " .. owner.Name, "Попытка выстрела отправлена. Это не подтверждение попадания.") end
end

-- Visual settings are local and start disabled.
local headless, korblox, espEnabled = false, false, false
local headSaved, legSaved, legCopies, espItems = {}, {}, {}, {}
local cosmeticGeneration = 0
local visualFolder = make("Folder", workspace, {Name = "MM2_LocalVisuals"})
local headButton = button(panel, "Headless", "Headless: ВЫКЛ", 20, 510, 320, 34)
local legButton = button(panel, "Korblox", "Korblox: ВЫКЛ", 20, 554, 320, 34)
local espButton = button(panel, "ESP", "ESP · роли: ВЫКЛ", 20, 598, 320, 34)
local function restoreVisuals(saved)
    for object, values in pairs(saved) do
        if object.Parent then
            for property, value in pairs(values) do
                pcall(function() object[property] = value end)
            end
        end
        saved[object] = nil
    end
end
local function hidePart(part, saved)
    if not saved[part] then saved[part] = {LocalTransparencyModifier = part.LocalTransparencyModifier} end
    part.LocalTransparencyModifier = 1
    for _, child in ipairs(part:GetDescendants()) do
        if child:IsA("Decal") or child:IsA("Texture") then
            if not saved[child] then saved[child] = {Transparency = child.Transparency} end
            child.Transparency = 1
        end
    end
end
local function clearLeg()
    cosmeticGeneration = cosmeticGeneration + 1
    for _, copy in ipairs(legCopies) do copy:Destroy() end
    legCopies = {}
    restoreVisuals(legSaved)
end
local function refreshVisualButtons()
    headButton.Text = headless and "Headless: ВКЛ" or "Headless: ВЫКЛ"
    espButton.Text = espEnabled and "ESP · роли: ВКЛ" or "ESP · роли: ВЫКЛ"
    headButton.TextColor3 = headless and C.accent or C.muted
    legButton.TextColor3 = korblox and C.accent or C.muted
    espButton.TextColor3 = espEnabled and C.accent or C.muted
end
local function applyLeg(character)
    clearLeg()
    if not korblox or not character then return end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if not humanoid then return end
    if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
        korblox = false
        legButton.Text = "Korblox: нужен персонаж R15"
        refreshVisualButtons()
        return
    end
    local generation = cosmeticGeneration
    legButton.Text = "Korblox: загрузка…"
    task.spawn(function()
        local donor, description
        local ok = pcall(function()
            description = humanoid:GetAppliedDescription()
            description.RightLeg = 139607718
            -- Build an isolated donor and copy only its right-leg visuals.
            donor = Players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
            if stopped or not korblox or generation ~= cosmeticGeneration or player.Character ~= character then return end
            for _, name in ipairs({"RightUpperLeg", "RightLowerLeg", "RightFoot"}) do
                local original, source = character:FindFirstChild(name), donor:FindFirstChild(name)
                assert(original and source and original:IsA("BasePart") and source:IsA("BasePart"), "No leg parts")
                local copy = source:Clone()
                for _, object in ipairs(copy:GetDescendants()) do
                    if object:IsA("JointInstance") or object:IsA("Constraint") or object:IsA("LuaSourceContainer") or object:IsA("Attachment") then object:Destroy() end
                end
                copy.Name = "LocalKorblox_" .. name
                copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery = false, false, false, false
                copy.Massless = true
                copy.LocalTransparencyModifier = 0
                copy.CFrame = original.CFrame
                copy.Parent = visualFolder
                legCopies[#legCopies + 1] = copy
                make("WeldConstraint", copy, {Part0 = original, Part1 = copy})
                hidePart(original, legSaved)
            end
        end)
        if donor then donor:Destroy() end
        if description then description:Destroy() end
        if stopped or generation ~= cosmeticGeneration then return end
        if not ok then
            clearLeg()
            korblox = false
            legButton.Text = "Korblox: не удалось загрузить"
        else
            legButton.Text = korblox and "Korblox: ВКЛ" or "Korblox: ВЫКЛ"
        end
        refreshVisualButtons()
    end)
end
local roleNames = {murderer = "Убийца", sheriff = "Шериф", hero = "Герой", innocent = "Невиновный"}
local roleColors = {murderer = C.red, sheriff = Color3.fromRGB(100, 175, 255), hero = C.amber, innocent = C.accent}
local function observedRole(owner, character)
    -- Use replicated role attributes if the game actually publishes them.
    for _, object in ipairs({owner, character}) do
        local value = object:GetAttribute("Role") or object:GetAttribute("RoleName")
        if type(value) == "string" and roleNames[value:lower()] then
            local role = value:lower()
            return roleNames[role], roleColors[role]
        end
    end
    local function hasTool(name)
        for _, container in ipairs({character, owner:FindFirstChildOfClass("Backpack")}) do
            local item = container:FindFirstChild(name)
            if item and item:IsA("Tool") then return true end
        end
        return false
    end
    if hasTool(CONFIG.KnifeName) then return "Убийца · виден нож", C.red end
    if hasTool(CONFIG.GunName) then return "Шериф / герой · пистолет", Color3.fromRGB(100,175,255) end
    return "Роль неизвестна", C.muted
end
local function clearESP(owner)
    local entry = espItems[owner]
    if entry then entry.highlight:Destroy(); entry.billboard:Destroy(); espItems[owner] = nil end
end
local function updateESP()
    local seen = {}
    for _, owner in ipairs(Players:GetPlayers()) do
        local character = owner.Character
        local human = character and character:FindFirstChildOfClass("Humanoid")
        local anchor = character and (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart"))
        if owner ~= player and character and human and human.Health > 0 and anchor then
            seen[owner] = true
            local entry = espItems[owner]
            if entry and entry.character ~= character then clearESP(owner); entry = nil end
            if not entry then
                local highlight = make("Highlight", visualFolder, {Adornee = character, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, FillTransparency = 0.75, OutlineTransparency = 0.1})
                local billboard = make("BillboardGui", visualFolder, {Adornee = anchor, AlwaysOnTop = true, Size = UDim2.fromOffset(230, 48), StudsOffset = Vector3.new(0, 2.7, 0), MaxDistance = 1500})
                local label = text(billboard, "Role", "", 0, 0, 230, 48, 13)
                label.TextXAlignment = Enum.TextXAlignment.Center
                label.TextStrokeTransparency = 0.25
                label.TextWrapped = true
                entry = {character = character, highlight = highlight, billboard = billboard, label = label}
                espItems[owner] = entry
            end
            local role, color = observedRole(owner, character)
            entry.billboard.Adornee = anchor
            entry.label.Text = owner.DisplayName .. " (@" .. owner.Name .. ")\n" .. role
            entry.label.TextColor3 = color
            entry.highlight.FillColor, entry.highlight.OutlineColor = color, color
        end
    end
    for owner in pairs(espItems) do if not seen[owner] then clearESP(owner) end end
end
connect(headButton.Activated, function()
    headless = not headless
    if not headless then restoreVisuals(headSaved) end
    refreshVisualButtons()
end)
connect(legButton.Activated, function()
    korblox = not korblox
    legButton.Text = korblox and "Korblox: ВКЛ" or "Korblox: ВЫКЛ"
    applyLeg(player.Character)
    refreshVisualButtons()
end)
connect(espButton.Activated, function()
    espEnabled = not espEnabled
    if not espEnabled then for owner in pairs(espItems) do clearESP(owner) end end
    refreshVisualButtons()
end)
connect(player.CharacterAdded, function(character)
    restoreVisuals(headSaved)
    clearLeg()
    task.spawn(function()
        character:WaitForChild("Humanoid", 10)
        character:WaitForChild("RightUpperLeg", 10)
        if not stopped and player.Character == character then applyLeg(character) end
    end)
end)
connect(player.CharacterAppearanceLoaded, function(character)
    if not stopped and character == player.Character and korblox then applyLeg(character) end
end)
connect(player.CharacterRemoving, function()
    restoreVisuals(headSaved)
    clearLeg()
end)
connect(Run.RenderStepped, function()
    if stopped then return end
    if headless then
        local character = player.Character
        local head = character and character:FindFirstChild("Head")
        if head and head:IsA("BasePart") then hidePart(head, headSaved) end
    end
    for part in pairs(legSaved) do
        if part.Parent and part:IsA("BasePart") then part.LocalTransparencyModifier = 1 end
    end
end)
local lastESP = 0
connect(Run.Heartbeat, function()
    if stopped or not espEnabled or os.clock() - lastESP < 0.2 then return end
    lastESP = os.clock()
    local ok = pcall(updateESP)
    if not ok then
        espEnabled = false
        for owner in pairs(espItems) do clearESP(owner) end
        refreshVisualButtons()
        espButton.Text = "ESP: ошибка данных"
    end
end)
connect(gui.Destroying, function()
    clearLeg()
    restoreVisuals(headSaved)
    for owner in pairs(espItems) do clearESP(owner) end
    visualFolder:Destroy()
end)
refreshVisualButtons()

connect(gui.Destroying, stop)
connect(Input.WindowFocused, function() focused = true end)
connect(Input.WindowFocusReleased, function() focused = false; dragStart = nil; releaseInputs() end)
connect(Input.InputBegan, function(input, processed)
    focused = true
    if stopped or gui.Parent ~= playerGui then return end
    if processed or Input:GetFocusedTextBox() or GuiService.MenuIsOpen then return end
    if input.KeyCode == Enum.KeyCode.L then
        gui.Enabled = not gui.Enabled
        dragStart = nil
    end
end)
connect(Input.InputChanged, function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        focused = true
        if dragStart and (input.UserInputType == Enum.UserInputType.MouseMovement or input == dragInput) then
            local delta = input.Position - dragStart
            panel.Position = UDim2.fromOffset(dragPosition.X.Offset + delta.X, dragPosition.Y.Offset + delta.Y)
            fitPanel()
        end
    end
end)
connect(Input.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input == dragInput then dragStart = nil end
end)
connect(header.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        focused, dragStart, dragPosition, dragInput = true, input.Position, panel.Position, input
    end
end)
connect(toggle.Activated, function()
    focused, enabled = true, not enabled
    releaseInputs()
    if enabled then lastError = ""; lastAttempt = -math.huge end
    refresh()
end)
connect(knifeButton.Activated, function() focused = true; onlyKnife = true; refresh() end)
connect(anyButton.Activated, function() focused = true; onlyKnife = false; refresh() end)
connect(modeButton.Activated, function()
    focused = true
    releaseInputs()
    modeIndex = modeIndex % #modes + 1
    if lastError ~= "" then lastError = ""; enabled = true end
    refresh()
end)
connect(minus.Activated, function() interval = math.max(0.15, interval - 0.05); refresh() end)
connect(plus.Activated, function() interval = math.min(1.5, interval + 0.05); refresh() end)
connect(predictButton.Activated, function()
    predictionEnabled = not predictionEnabled
    predictionNote = predictionEnabled and "Ожидание пересечения прицела" or "Predict выключен"
    refresh()
end)
connect(predictMinus.Activated, function() predictionStrength = math.max(0.25, predictionStrength - 0.25); refresh() end)
connect(predictPlus.Activated, function() predictionStrength = math.min(2, predictionStrength + 0.25); refresh() end)
connect(detailsButton.Activated, function()
    expanded = not expanded
    details.Visible = expanded
    panel.Size = UDim2.fromOffset(360, expanded and 982 or 830)
    detailsButton.Text = expanded and "Диагностика  −" or "Диагностика  +"
    fitPanel(); refresh()
end)
connect(copyButton.Activated, function()
    local report = diagnosticReport()
    local ok = clipboard and pcall(clipboard, report)
    copyButton.Text = ok and "Скопировано" or "Копирование недоступно"
    task.delay(1.5, function() if not stopped then copyButton.Text = "Скопировать диагностику" end end)
end)
connect(minimize.Activated, function() panel.Visible = false; restore.Visible = true; dragStart = nil end)
connect(restore.Activated, function() panel.Visible = true; restore.Visible = false; focused = true; fitPanel() end)
connect(close.Activated, stop)
local lastLayout = 0
connect(Run.Heartbeat, function()
    if stopped then return end
    local ok, err = pcall(function()
        step()
        if stopped then return end
        refresh()
        if os.clock() - lastLayout > 1 then lastLayout = os.clock(); fitPanel() end
    end)
    if not ok and not stopped then fail(err) end
end)
fitPanel(); refresh()
