-- MM2 key loader. Script is delivered only after server validation.
local API = "https://mm2-key-control.shinyblimp6.chatgpt.site"
local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local player = Players.LocalPlayer
if not player then return end
local send = request or http_request or (syn and syn.request)
local old = player.PlayerGui:FindFirstChild("MM2_KeyAccess")
if old then old:Destroy() end
local gui = Instance.new("ScreenGui")
gui.Name = "MM2_KeyAccess"
gui.ResetOnSpawn = false
gui.Parent = player.PlayerGui
local panel = Instance.new("Frame", gui)
panel.Size = UDim2.fromOffset(360, 250)
panel.Position = UDim2.new(0.5,-180,0.5,-125)
panel.BackgroundColor3 = Color3.fromRGB(17,22,30)
Instance.new("UICorner",panel).CornerRadius = UDim.new(0,16)
local function label(text,y,h)
    local t=Instance.new("TextLabel",panel)
    t.Size=UDim2.new(1,-40,0,h); t.Position=UDim2.fromOffset(20,y)
    t.BackgroundTransparency=1; t.Text=text; t.TextWrapped=true
    t.Font=Enum.Font.Gotham; t.TextSize=15; t.TextColor3=Color3.fromRGB(220,228,237)
    return t
end
label("MM2 · ДОСТУП ПО КЛЮЧУ",20,30)
local input=Instance.new("TextBox",panel)
input.Size=UDim2.new(1,-40,0,44); input.Position=UDim2.fromOffset(20,65)
input.BackgroundColor3=Color3.fromRGB(30,38,49); input.TextColor3=Color3.new(1,1,1)
input.PlaceholderText="Вставь ключ"; input.Text=""; input.ClearTextOnFocus=false
input.TextSize=14; input.Font=Enum.Font.Gotham
Instance.new("UICorner",input).CornerRadius=UDim.new(0,8)
local button=Instance.new("TextButton",panel)
button.Size=UDim2.new(1,-40,0,42); button.Position=UDim2.fromOffset(20,125)
button.BackgroundColor3=Color3.fromRGB(89,224,193); button.Text="Активировать"
button.TextSize=16; button.Font=Enum.Font.GothamBold
Instance.new("UICorner",button).CornerRadius=UDim.new(0,8)
local status=label("Срок начнётся при первом успешном запуске.",180,48)
local busy=false
local function api(path,key)
    if type(send)~="function" then return nil,"Исполнитель не поддерживает HTTP POST." end
    local ok,res=pcall(send,{Url=API..path,Method="POST",Headers={["Content-Type"]="application/json"},Body=Http:JSONEncode({key=key,userId=tostring(player.UserId)})})
    if not ok or type(res)~="table" then return nil,"Не удалось связаться с сервером." end
    local parsed,data=pcall(Http.JSONDecode,Http,res.Body or "")
    if not parsed or type(data)~="table" then return nil,"Сервер вернул неверный ответ." end
    if not data.ok then return nil,data.message or "Доступ запрещён." end
    return data
end
button.Activated:Connect(function()
    if busy then return end
    busy=true; button.Text="Проверка…"; status.Text=""
    local key=input.Text:match("^%s*(.-)%s*$")
    local data,err=api("/api/launch",key)
    if not data then status.Text=err; button.Text="Активировать"; busy=false; return end
    local fn,compileError=loadstring(data.script)
    if not fn then status.Text="Ошибка загружаемого скрипта."; button.Text="Повторить"; busy=false; return end
    local previous=player.PlayerGui:FindFirstChild("MM2_TriggerUI")
    if previous then previous:Destroy() end
    local ran=pcall(fn)
    if not ran then status.Text="Не удалось запустить скрипт."; button.Text="Повторить"; busy=false; return end
    local active=player.PlayerGui:FindFirstChild("MM2_TriggerUI")
    if not active then status.Text="Скрипт не создал интерфейс."; button.Text="Повторить"; busy=false; return end
    gui:Destroy()
    task.spawn(function()
        local deadline=os.clock()+math.max(0,data.expiresAt-data.serverTime)
        local nextCheck=os.clock()+15
        while active.Parent do
            task.wait(1)
            if os.clock()>=deadline then active:Destroy(); return end
            if os.clock()>=nextCheck then
                local checked=api("/api/check",key)
                if not checked then active:Destroy(); return end
                deadline=os.clock()+math.max(0,checked.expiresAt-checked.serverTime)
                nextCheck=os.clock()+15
            end
        end
    end)
end)
