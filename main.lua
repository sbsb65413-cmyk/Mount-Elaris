-- ============================================================
--  讯脚本 | WindUI 全功能增强版
--  保留旧功能 + 新增天空/时间/缩放/拖尾/保存点/重力/冻结等
-- ============================================================

local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TP = game:GetService("TeleportService")
local VU = game:GetService("VirtualUser")
local WS = game:GetService("Workspace")
local PS = game:GetService("PhysicsService")
local LP = Players.LocalPlayer
local Cam = WS.CurrentCamera

local State = {
    Speed = 16, JumpPower = 50,
    InfJump = false, Noclip = false, AntiAfk = false,
    Fullbright = false, ESP = false,
    ShirtID = "", TitleEnabled = false
}
local SurviveState = { GodMode = false, InfStamina = false }
local LagState = { Enabled = false, Conn = nil, Original = nil }

local NotifyLog = {}
local function notify(title, content, icon)
    pcall(function()
        table.insert(NotifyLog, 1, {
            t = os.date("%H:%M:%S"),
            title = tostring(title),
            content = tostring(content)
        })
        if #NotifyLog > 50 then table.remove(NotifyLog) end
    end)
    WindUI:Notify({ Title = title, Content = content, Duration = 4, Icon = icon or "info" })
end

-- 界面扩展功能状态（性能监视条 / 屏幕准星），具体实现在脚本末尾
local UiExtras = {
    Perf = { Enabled = false, Pos = "右上" },
    Cross = false
}

local function getHum()
    local c = LP.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function getRoot()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end
local function isLagEffect(o)
    return o:IsA("ParticleEmitter") or o:IsA("Fire") or o:IsA("Smoke")
        or o:IsA("Sparkles") or o:IsA("Trail") or o:IsA("Beam")
        or o:IsA("Explosion") or o:IsA("SelectionBox")
end
local function applyLagFix()
    pcall(function()
        local ugs = UserSettings():GetService("UserGameSettings")
        LagState.Original = ugs.SavedQualityLevel
        ugs.SavedQualityLevel = Enum.SavedQualitySetting.QualityLevel1
    end)
    pcall(function()
        for _, v in ipairs(Lighting:GetChildren()) do
            if v:IsA("PostEffect") then v.Enabled = false end
        end
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 100000
    end)
    for _, obj in ipairs(WS:GetDescendants()) do
        if isLagEffect(obj) then pcall(function() obj.Enabled = false end) end
    end
end

-- ============================================================
-- 主窗口
-- ============================================================
local Window = WindUI:CreateWindow({
    Title = "讯脚本",
    Icon = "rbxassetid://77720091829416",
    Author = "訊讓（3fplayer）",
    Folder = "XunScript",
    Size = UDim2.fromOffset(620, 480),
    Transparent = true,
    Theme = "Dark",
    SideBarWidth = 170,
    HasOutline = true,
    -- 主界面背景图片（73481051640227）+ 平移缩放 + 缓慢眨眼
    Background = "rbxassetid://73481051640227",
    BackgroundImageTransparency = 0,
    User = { Enabled = true, Anonymous = false }
})

-- ============================================================
-- 界面背景：视频背景 88695825888294（VideoFrame 循环播放）
-- 说明：Background = "video:rbxassetid://..." 时 WindUI 会创建 VideoFrame，
--       这里负责等视频加载完成后可靠地 Play，并保留“缓慢眨眼”的透明度动画。
--       （若以后把 Background 改回图片，则自动走下面的图片分支：平移 + 缩放 + 眨眼）
-- ============================================================
-- Speed = 图片模式平移缩放走完一趟（单程）的秒数
-- Blink = 是否开启眨眼（透明度慢淡出再淡入）；BlinkSpeed = 眨一次（单程）的秒数；BlinkTo = 淡到的最透明度
local BgAnim = { Enabled = true, Speed = 12, Blink = true, BlinkSpeed = 3, BlinkTo = 0.85, Img = nil, TransProp = "Transparency", Video = nil }

task.spawn(function()
    local TweenService = game:GetService("TweenService")
    local main = Window.UIElements and Window.UIElements.Main
    local bgFrame = main and main:FindFirstChild("Background")
    if not bgFrame then return end

    -- 找 WindUI 用 Background="video:..." 创建的 VideoFrame
    local video
    for _, d in ipairs(bgFrame:GetDescendants()) do
        if d:IsA("VideoFrame") then
            video = d
            break
        end
    end

    -- 通用的“缓慢眨眼”循环：对指定元素的透明度属性来回过渡
    local function startBlink(img, transProp)
        task.spawn(function()
            while img.Parent do
                if BgAnim.Blink then
                    local dur = math.max(0.3, math.min(20, tonumber(BgAnim.BlinkSpeed) or 3))
                    local to = math.clamp(tonumber(BgAnim.BlinkTo) or 0.85, 0, 1)
                    local t = TweenService:Create(
                        img,
                        TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
                        { [transProp] = to }
                    )
                    t:Play()
                    t.Completed:Wait()
                    if img.Parent and BgAnim.Blink then
                        t = TweenService:Create(
                            img,
                            TweenInfo.new(dur, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
                            { [transProp] = 0 }
                        )
                        t:Play()
                        t.Completed:Wait()
                    end
                else
                    task.wait(0.2)
                end
            end
        end)
    end

    -- ============================ 视频分支 ============================
    if video then
        BgAnim.Img = video
        BgAnim.TransProp = "Transparency"
        BgAnim.Video = video

        pcall(function()
            video.AnchorPoint = Vector2.new(0, 0)
            video.Position = UDim2.fromScale(0, 0)
            video.Size = UDim2.fromScale(1, 1)
            video.ZIndex = 50          -- 盖在窗口底色/装饰上方，但低于内容层(97)
            video.Visible = true
            video.Looped = true        -- 循环播放
            video.Volume = 0           -- 静音
            video.Transparency = 0
        end)

        local started = false
        local function startVideo()
            if started or not video.Parent then return end
            started = true
            pcall(function()
                video.Visible = true
                video.Playing = true
                video:Play()
            end)
            -- 有些执行器在刚加载完时 Play 不生效，隔几帧再补几次
            task.spawn(function()
                for _ = 1, 8 do
                    task.wait(0.4)
                    if not video.Parent then return end
                    pcall(function()
                        if video.IsLoaded and not video.Playing then
                            video.Playing = true
                            video:Play()
                        end
                    end)
                end
            end)
        end

        local function watch()
            if video.IsLoaded then
                startVideo()
                return
            end
            pcall(function()
                video:GetPropertyChangedSignal("IsLoaded"):Connect(function()
                    if video.IsLoaded then startVideo() end
                end)
                video.Loaded:Connect(startVideo)
            end)
        end
        watch()

        -- 立即重新发起一次视频加载请求（视频审核通过后无需重进游戏即可生效）
        local VIDEO_ID = "rbxassetid://88695825888294"
        local function retryVideo()
            if started or not video.Parent then return end
            pcall(function()
                video.Video = ""
                task.wait()
                video.Video = VIDEO_ID
                video.Looped = true
                video.Volume = 0
                video.Playing = true
                video:Play()
            end)
        end
        BgAnim.RetryVideo = retryVideo

        -- 未加载成功时定时重试，间隔逐步拉长，避免频繁打断正在进行的加载
        task.spawn(function()
            local t0 = os.clock()
            local warned = false
            local nextRetry = 20
            while video.Parent and not started do
                task.wait(1)
                if video.IsLoaded then
                    startVideo()
                    break
                end
                local elapsed = os.clock() - t0
                if not warned and elapsed >= 15 then
                    warned = true
                    pcall(function()
                        notify("背景视频", "视频仍在审核/未开放使用，通过后会自动切换（设置里可手动重试）", "film")
                    end)
                end
                if elapsed >= nextRetry then
                    nextRetry = math.min(nextRetry + 20, 120)
                    retryVideo()
                end
            end
        end)

        startBlink(video, "Transparency")
        return
    end

    -- ============================ 图片分支 ============================
    -- 没有视频时才走这里：旧背景图片 73481051640227 + CanvasGroup 平移缩放
    local img
    for _, d in ipairs(bgFrame:GetDescendants()) do
        if d:IsA("ImageLabel") and type(d.Image) == "string" and string.find(d.Image, "73481051640227", 1, true) then
            img = d
            break
        end
    end
    if not img then return end
    BgAnim.Img = img
    BgAnim.TransProp = "ImageTransparency"

    local cg = Instance.new("CanvasGroup")
    cg.Name = "XunBgAnim"
    cg.Size = UDim2.fromScale(1, 1)
    cg.Position = UDim2.fromScale(0, 0)
    cg.BackgroundTransparency = 1
    cg.BorderSizePixel = 0
    cg.ClipsDescendants = true
    cg.ZIndex = 0
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 16)
    corner.Parent = cg
    cg.Parent = bgFrame

    img.Parent = cg
    img.AnchorPoint = Vector2.new(0.5, 0.5)
    img.Position = UDim2.fromScale(0.5, 0.5)
    img.Size = UDim2.fromScale(1.16, 1.16)

    local far = { Position = UDim2.fromScale(0.45, 0.45), Size = UDim2.fromScale(1.24, 1.24) }
    local near = { Position = UDim2.fromScale(0.55, 0.55), Size = UDim2.fromScale(1.16, 1.16) }

    local function play(state, duration)
        local t = TweenService:Create(img, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), state)
        t:Play()
        return t
    end

    task.spawn(function()
        while img.Parent do
            if BgAnim.Enabled then
                local dur = math.max(1, math.min(60, tonumber(BgAnim.Speed) or 12))
                local t = play(far, dur)
                t.Completed:Wait()
                if img.Parent and BgAnim.Enabled then
                    t = play(near, dur)
                    t.Completed:Wait()
                end
            else
                task.wait(0.3)
            end
        end
    end)

    startBlink(img, "ImageTransparency")
end)

-- ============================================================
-- 侧边栏标签登记（用于给每个选项旁边加图片）
-- ============================================================
local AllTabs = {}
local function newTab(cfg)
    local tab = Window:Tab(cfg)
    table.insert(AllTabs, tab)
    return tab
end

-- ============================================================
-- 主页
-- ============================================================
local HomeTab = newTab({ Title = "主页", Icon = "home" })
HomeTab:Paragraph({
    Title = "讯脚本 · WindUI 增强版",
    Desc = "作者：訊讓（3fplayer）\n旧功能全部保留，新增天空/时间/缩放/拖尾/保存点/重力/冻结/追踪等",
    Image = "rbxassetid://7733779610",
    ImageSize = 40
})
HomeTab:Section({ Title = "快捷操作" })
HomeTab:Button({
    Title = "重新加入服务器", Desc = "断开并重连", Icon = "refresh-cw",
    Callback = function()
        notify("重新加入", "正在重连...", "refresh-cw")
        task.wait(0.5)
        pcall(function() TP:Teleport(game.PlaceId, LP) end)
    end
})
HomeTab:Button({
    Title = "重置角色", Desc = "立即重生", Icon = "user-x",
    Callback = function()
        local hum = getHum()
        if hum then hum.Health = 0; notify("已重置", "角色已重生", "check")
        else notify("失败", "未找到角色", "alert-circle") end
    end
})
HomeTab:Button({
    Title = "复制服务器 JobId", Icon = "clipboard",
    Callback = function()
        if setclipboard then setclipboard(game.JobId); notify("已复制", "JobId", "clipboard") end
    end
})
HomeTab:Section({ Title = "挂机防护" })
HomeTab:Toggle({
    Title = "反挂机 (Anti-AFK)", Desc = "20 分钟不会被踢", Default = false,
    Callback = function(s) State.AntiAfk = s end
})

-- ============================================================
-- 角色
-- ============================================================
local MoveTab = newTab({ Title = "角色", Icon = "person-standing" })

MoveTab:Section({ Title = "移动速度" })
MoveTab:Slider({
    Title = "行走速度", Step = 1, Value = { Min = 8, Max = 500, Default = 16 },
    Callback = function(v)
        State.Speed = v
        local hum = getHum()
        if hum then hum.WalkSpeed = v end
    end
})
MoveTab:Slider({
    Title = "跳跃力", Step = 1, Value = { Min = 50, Max = 500, Default = 50 },
    Callback = function(v)
        State.JumpPower = v
        local hum = getHum()
        if hum then pcall(function() hum.UseJumpPower = true end); hum.JumpPower = v end
    end
})

MoveTab:Section({ Title = "特殊移动" })
MoveTab:Toggle({ Title = "无限跳跃", Desc = "按住跳跃键才持续跳", Default = false, Callback = function(s) State.InfJump = s end })
MoveTab:Toggle({ Title = "穿墙模式 (Noclip)", Desc = "关闭角色碰撞", Default = false, Callback = function(s) State.Noclip = s end })

-- 坐着
local SitState = { Enabled = false }
MoveTab:Section({ Title = "动作功能" })
MoveTab:Toggle({
    Title = "坐着", Desc = "开启后人物坐在地上", Default = false,
    Callback = function(s)
        SitState.Enabled = s
        local hum = getHum()
        if not hum then notify("坐着", "没有找到角色", "alert-circle"); return end
        if s then hum.Sit = true; notify("坐着", "已开启", "check")
        else hum.Sit = false; hum:ChangeState(Enum.HumanoidStateType.GettingUp); notify("坐着", "已关闭", "check") end
    end
})

-- 冒烟
local SmokeState = { Enabled = false, Emitters = {} }
local function attachSmoke(char)
    if not char then return end
    for _, e in ipairs(SmokeState.Emitters) do if e and e.Parent then e:Destroy() end end
    SmokeState.Emitters = {}
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") and not part:FindFirstChild("XunSmoke") then
            local em = Instance.new("ParticleEmitter")
            em.Name = "XunSmoke"; em.Texture = "rbxassetid://133619974"
            em.Rate = 25; em.Lifetime = NumberRange.new(1, 1.6)
            em.Speed = NumberRange.new(2, 5); em.SpreadAngle = Vector2.new(15, 15)
            em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1.8) })
            em.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
            em.Color = ColorSequence.new(Color3.fromRGB(200, 200, 200))
            em.Parent = part
            table.insert(SmokeState.Emitters, em)
        end
    end
end
local function clearSmoke()
    for _, e in ipairs(SmokeState.Emitters) do if e and e.Parent then e:Destroy() end end
    SmokeState.Emitters = {}
end

MoveTab:Section({ Title = "特效" })
MoveTab:Toggle({
    Title = "全身冒烟", Default = false,
    Callback = function(s)
        SmokeState.Enabled = s
        if s then attachSmoke(LP.Character) else clearSmoke() end
    end
})

-- 衬衫
MoveTab:Section({ Title = "自定义衬衫" })
MoveTab:Input({
    Title = "T 恤 ID", Desc = "纯数字 ID", Value = "", Placeholder = "例如：1234567890",
    Callback = function(text) State.ShirtID = text and text:gsub("%D", "") or "" end
})
local function applyShirt(char)
    if not char or not State.ShirtID or State.ShirtID == "" then return end
    local old = char:FindFirstChildOfClass("Shirt")
    if old then old:Destroy() end
    local s = Instance.new("Shirt")
    s.Name = "XunCustomShirt"
    s.ShirtTemplate = "rbxassetid://" .. State.ShirtID
    s.Parent = char
end
MoveTab:Button({
    Title = "穿上衬衫", Icon = "shirt",
    Callback = function()
        if not State.ShirtID or State.ShirtID == "" then notify("衬衫", "请先填 T 恤 ID", "alert-circle"); return end
        applyShirt(LP.Character); notify("衬衫", "已穿上", "check")
    end
})
MoveTab:Button({
    Title = "脱下衬衫", Icon = "x",
    Callback = function()
        local c = LP.Character
        if c then local old = c:FindFirstChildOfClass("Shirt"); if old then old:Destroy() end end
        notify("衬衫", "已脱下", "check")
    end
})

-- 防延迟
MoveTab:Section({ Title = "防延迟" })
MoveTab:Toggle({
    Title = "防延迟", Desc = "自动降画质、关特效", Default = false,
    Callback = function(s)
        LagState.Enabled = s
        if s then
            applyLagFix()
            if LagState.Conn then LagState.Conn:Disconnect() end
            LagState.Conn = WS.DescendantAdded:Connect(function(obj)
                if not LagState.Enabled then return end
                if isLagEffect(obj) then task.wait(0.1); pcall(function() obj.Enabled = false end) end
            end)
            notify("防延迟", "已开启", "zap")
        else
            if LagState.Conn then LagState.Conn:Disconnect(); LagState.Conn = nil end
            pcall(function()
                local ugs = UserSettings():GetService("UserGameSettings")
                if LagState.Original then ugs.SavedQualityLevel = LagState.Original end
            end)
            notify("防延迟", "已关闭", "x")
        end
    end
})
MoveTab:Button({
    Title = "防摔", Desc = "加载防摔脚本", Icon = "shield",
    Callback = function()
        notify("防摔", "正在加载...", "loader")
        local ok, err = pcall(function()
            loadstring(game:HttpGet("https://raw.githubusercontent.com/cytj777i/Fall-injury/main/防止摔落伤害"))()
        end)
        if ok then notify("防摔", "已加载", "check") else notify("防摔", "失败：" .. tostring(err), "alert-circle") end
    end
})

-- 旋转
local SpinState = { Fast = false, Light = false, FastConn = nil, LightConn = nil }
MoveTab:Section({ Title = "旋转" })
MoveTab:Toggle({
    Title = "快速旋转", Default = false,
    Callback = function(s)
        SpinState.Fast = s
        if s then
            if SpinState.Light then
                SpinState.Light = false
                if SpinState.LightConn then SpinState.LightConn:Disconnect(); SpinState.LightConn = nil end
            end
            if SpinState.FastConn then SpinState.FastConn:Disconnect() end
            SpinState.FastConn = RunService.Heartbeat:Connect(function(dt)
                if not SpinState.Fast then return end
                local r = getRoot()
                if r then r.CFrame = r.CFrame * CFrame.Angles(0, math.rad(720) * dt, 0) end
            end)
            notify("旋转", "快速旋转已开启", "rotate-cw")
        else
            if SpinState.FastConn then SpinState.FastConn:Disconnect(); SpinState.FastConn = nil end
            notify("旋转", "快速旋转已关闭", "x")
        end
    end
})
MoveTab:Toggle({
    Title = "光速旋转", Default = false,
    Callback = function(s)
        SpinState.Light = s
        if s then
            if SpinState.Fast then
                SpinState.Fast = false
                if SpinState.FastConn then SpinState.FastConn:Disconnect(); SpinState.FastConn = nil end
            end
            if SpinState.LightConn then SpinState.LightConn:Disconnect() end
            SpinState.LightConn = RunService.Heartbeat:Connect(function(dt)
                if not SpinState.Light then return end
                local r = getRoot()
                if r then r.CFrame = r.CFrame * CFrame.Angles(0, math.rad(9999) * dt, 0) end
            end)
            notify("旋转", "光速旋转已开启", "zap")
        else
            if SpinState.LightConn then SpinState.LightConn:Disconnect(); SpinState.LightConn = nil end
            notify("旋转", "光速旋转已关闭", "x")
        end
    end
})

-- 旋转上天（慢速版）
local FlySpin = { Enabled = false, BV = nil, BAV = nil }
MoveTab:Toggle({
    Title = "旋转上天 (慢速)", Desc = "缓慢升空并旋转", Default = false,
    Callback = function(s)
        FlySpin.Enabled = s
        local hum = getHum()
        local hrp = getRoot()
        if s then
            if not hum or not hrp then return end
            hum.PlatformStand = true
            if FlySpin.BV then FlySpin.BV:Destroy() end
            if FlySpin.BAV then FlySpin.BAV:Destroy() end
            local bv = Instance.new("BodyVelocity")
            bv.Velocity = Vector3.new(0, 10, 0)
            bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
            bv.Parent = hrp; FlySpin.BV = bv
            local bav = Instance.new("BodyAngularVelocity")
            bav.AngularVelocity = Vector3.new(0, 3, 0)
            bav.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
            bav.Parent = hrp; FlySpin.BAV = bav
            notify("旋转上天", "已开启", "wind")
        else
            if hum then hum.PlatformStand = false end
            if FlySpin.BV then FlySpin.BV:Destroy(); FlySpin.BV = nil end
            if FlySpin.BAV then FlySpin.BAV:Destroy(); FlySpin.BAV = nil end
            notify("旋转上天", "已关闭", "x")
        end
    end
})

-- 自瞄
local AimState = { Enabled = false, Smooth = 0.25, MaxDist = 500, Conn = nil }
local function getAimTarget()
    local myRoot = getRoot(); if not myRoot then return nil end
    local cam = WS.CurrentCamera; if not cam then return nil end
    local center = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
    local closest, bestDist = nil, math.huge
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local head = plr.Character:FindFirstChild("Head")
            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
            if head and hum and hum.Health > 0 then
                local d3 = (head.Position - myRoot.Position).Magnitude
                if d3 <= AimState.MaxDist then
                    local sp, onScreen = cam:WorldToViewportPoint(head.Position)
                    if onScreen then
                        local d2 = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                        if d2 < bestDist then closest, bestDist = head, d2 end
                    end
                end
            end
        end
    end
    return closest
end
MoveTab:Section({ Title = "自瞄" })
MoveTab:Toggle({
    Title = "自瞄", Default = false,
    Callback = function(s)
        AimState.Enabled = s
        if s then
            if AimState.Conn then AimState.Conn:Disconnect() end
            AimState.Conn = RunService.RenderStepped:Connect(function()
                if not AimState.Enabled then return end
                local cam = WS.CurrentCamera; if not cam then return end
                local target = getAimTarget()
                if target then
                    local desired = CFrame.new(cam.CFrame.Position, target.Position)
                    cam.CFrame = cam.CFrame:Lerp(desired, AimState.Smooth)
                end
            end)
            notify("自瞄", "已开启", "crosshair")
        else
            if AimState.Conn then AimState.Conn:Disconnect(); AimState.Conn = nil end
            notify("自瞄", "已关闭", "x")
        end
    end
})
MoveTab:Slider({ Title = "自瞄平滑度", Step = 0.05, Value = { Min = 0.05, Max = 1, Default = 0.25 }, Callback = function(v) AimState.Smooth = v end })
MoveTab:Slider({ Title = "自瞄距离", Step = 10, Value = { Min = 50, Max = 2000, Default = 500 }, Callback = function(v) AimState.MaxDist = v end })

-- 自动连射
local AutoFire = { Enabled = false }
MoveTab:Section({ Title = "自动连射" })
MoveTab:Toggle({
    Title = "自动连射 (需手持武器)", Desc = "持续调用 Tool:Activate()", Default = false,
    Callback = function(s)
        AutoFire.Enabled = s
        notify("自动连射", s and "已开启" or "已关闭", s and "crosshair" or "x")
    end
})

-- 收集物品
local CollectState = { Enabled = false, Thread = nil, Delay = 0.15, MaxDist = 2000 }
local function isCollectible(obj)
    if not obj or not obj.Parent then return false end
    if obj:IsA("Tool") then return true end
    if obj:IsA("BasePart") then
        if obj:FindFirstChildOfClass("ProximityPrompt") or obj:FindFirstChildOfClass("ClickDetector") then return true end
    end
    return false
end
local function collectObject(obj)
    local root = getRoot(); if not root then return end
    local targetPart
    if obj:IsA("Tool") then
        targetPart = obj:FindFirstChild("Handle") or obj:FindFirstChildWhichIsA("BasePart")
    elseif obj:IsA("BasePart") then
        targetPart = obj
    end
    if not targetPart then return end
    pcall(function() root.CFrame = targetPart.CFrame + Vector3.new(0, 2, 0) end)
    task.wait(0.05)
    if obj:IsA("Tool") then
        pcall(function()
            local hum = getHum()
            if hum then obj.Parent = LP.Character end
        end)
    end
    local prompt = obj:FindFirstChildOfClass("ProximityPrompt")
    if prompt then
        pcall(function()
            prompt:InputHoldBegin()
            task.wait(prompt.HoldDuration + 0.05)
            prompt:InputHoldEnd()
        end)
    end
    local cd = obj:FindFirstChildOfClass("ClickDetector")
    if cd then pcall(function() fireclickdetector(cd) end) end
end
local function collectAll()
    local root = getRoot(); if not root then return end
    local items = {}
    for _, obj in ipairs(WS:GetDescendants()) do
        if isCollectible(obj) then
            local part = obj:IsA("Tool") and (obj:FindFirstChild("Handle") or obj:FindFirstChildWhichIsA("BasePart")) or obj
            if part then
                local d = (part.Position - root.Position).Magnitude
                if d <= CollectState.MaxDist then table.insert(items, { obj = obj, dist = d }) end
            end
        end
        if not CollectState.Enabled then break end
    end
    table.sort(items, function(a, b) return a.dist < b.dist end)
    for _, item in ipairs(items) do
        if not CollectState.Enabled then break end
        if item.obj and item.obj.Parent then pcall(collectObject, item.obj) end
        task.wait(CollectState.Delay)
    end
end
MoveTab:Section({ Title = "收集物品" })
MoveTab:Toggle({
    Title = "收集所有物品", Default = false,
    Callback = function(s)
        CollectState.Enabled = s
        if s then
            if CollectState.Thread then pcall(function() task.cancel(CollectState.Thread) end) end
            CollectState.Thread = task.spawn(function()
                while CollectState.Enabled do collectAll(); task.wait(1) end
            end)
            notify("收集物品", "已开启", "package")
        else
            if CollectState.Thread then pcall(function() task.cancel(CollectState.Thread) end) end
            notify("收集物品", "已关闭", "x")
        end
    end
})
MoveTab:Button({
    Title = "立刻收集一次", Icon = "package",
    Callback = function()
        notify("收集物品", "正在收集...", "loader")
        task.spawn(function() collectAll(); notify("收集物品", "完成", "check") end)
    end
})

-- 无限罗宝
MoveTab:Section({ Title = "恶搞" })
MoveTab:Button({
    Title = "无限罗宝", Desc = "全屏「网络错误」", Icon = "wifi-off",
    Callback = function()
        if LP:WaitForChild("PlayerGui"):FindFirstChild("XunIRGui") then return end
        local sg = Instance.new("ScreenGui")
        sg.Name = "XunIRGui"; sg.ResetOnSpawn = false; sg.IgnoreGuiInset = true; sg.DisplayOrder = 99999
        local okC, cg = pcall(function() return game:GetService("CoreGui") end)
        sg.Parent = (okC and cg) or LP:WaitForChild("PlayerGui")
        local bg = Instance.new("Frame")
        bg.Size = UDim2.new(1,0,1,0); bg.BackgroundColor3 = Color3.fromRGB(0,88,180)
        bg.BorderSizePixel = 0; bg.Parent = sg
        local t1 = Instance.new("TextLabel")
        t1.Size = UDim2.new(1,0,0,80); t1.Position = UDim2.new(0,0,0.35,0)
        t1.BackgroundTransparency = 1; t1.Text = "网络错误"
        t1.TextColor3 = Color3.fromRGB(255,255,255)
        t1.Font = Enum.Font.GothamBold; t1.TextSize = 60; t1.Parent = sg
        pcall(function() game:GetService("StarterGui"):SetCore("TopbarEnabled", false) end)
        bg.BackgroundTransparency = 1
        for i = 1, 10 do bg.BackgroundTransparency = bg.BackgroundTransparency - 0.1; task.wait(0.03) end
        task.wait(1.2)
        pcall(function() LP:Kick("网络错误") end)
    end
})

-- 专属称号
local AUTHOR_TEXT, USER_TEXT = "訊讓（3fplayer）", "讯脚本用户"
local activeTitles = {}
local titleAnimConn = nil
local function startTitleAnim()
    if titleAnimConn then return end
    titleAnimConn = RunService.Heartbeat:Connect(function()
        local t = tick()
        for bb, data in pairs(activeTitles) do
            if not bb.Parent then activeTitles[bb] = nil
            elseif data.grad then data.grad.Offset = Vector2.new((t * 0.35) % 1, 0) end
        end
    end)
end
local function makeTitle(head, style)
    if head:FindFirstChild("XunFriendTitle") then return end
    local bb = Instance.new("BillboardGui")
    bb.Name = "XunFriendTitle"
    bb.Size = UDim2.new(0, 220, 0, 44)
    bb.StudsOffset = Vector3.new(0, 3.2, 0)
    bb.AlwaysOnTop = true; bb.LightInfluence = 0; bb.Parent = head
    local text = (style == "author") and AUTHOR_TEXT or USER_TEXT
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1,0,1,0); label.BackgroundTransparency = 1
    label.TextSize = 36; label.Font = Enum.Font.GothamBlack
    label.Text = text
    label.TextColor3 = (style == "author") and Color3.new(1,1,1) or Color3.fromRGB(0,0,0)
    label.TextStrokeTransparency = 0
    label.TextStrokeColor3 = (style == "author") and Color3.new(0,0,0) or Color3.new(1,1,1)
    label.Parent = bb
    local data = {}
    if style == "author" then
        local grad = Instance.new("UIGradient")
        grad.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255,90,90)),
            ColorSequenceKeypoint.new(0.20, Color3.fromRGB(255,210,70)),
            ColorSequenceKeypoint.new(0.40, Color3.fromRGB(120,255,130)),
            ColorSequenceKeypoint.new(0.60, Color3.fromRGB(80,210,255)),
            ColorSequenceKeypoint.new(0.80, Color3.fromRGB(190,130,255)),
            ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255,90,90))
        })
        grad.Parent = label; data.grad = grad
    end
    activeTitles[bb] = data; startTitleAnim()
end
local function removeTitleGui(plr)
    local char = plr.Character; if not char then return
