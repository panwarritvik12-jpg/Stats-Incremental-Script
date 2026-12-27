--[[
    Stats Incremental | Extras
    ==========================
    Main hosted script. The loader only downloads and runs this file.

    Layout:
      1. Services, lifecycle and Rayfield window
      2. Shared UI, teleport and worker helpers
      3. Shared game modules and upgrade helpers
      4. World 1
      5. World 2
      6. World 3
      7. World 4
      8. Christmas Event
      9. Extras
]]

--// 1. Services, lifecycle and window

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local player = Players.LocalPlayer

local env = getgenv()
if env.SN_StatsHubCleanup then pcall(env.SN_StatsHubCleanup) end
local runId = (env.SN_StatsHubRun or 0) + 1
env.SN_StatsHubRun = runId
local function alive() return env.SN_StatsHubRun == runId end

local connections, states, workers = {}, {}, {}
local function cleanup()
    env.SN_StatsHubRun = runId + 1
    if env.SN_FurnaceStop then pcall(env.SN_FurnaceStop) end
    for _, connection in ipairs(connections) do
        pcall(function() connection:Disconnect() end)
    end
end
env.SN_StatsHubCleanup = cleanup

local Rayfield = loadstring(game:HttpGet(
    "https://cdn.rblxscripts.net/ui-libraries/rayfield/677c3e8cee06bd8e.lua"
))()

local Window = Rayfield:CreateWindow({
    Name = "Stats Incremental | Extras",
    LoadingTitle = "Stats Incremental",
    LoadingSubtitle = "World, event and upgrade controls",
    ConfigurationSaving = {
        Enabled = true,
        FolderName = "StatsIncrementalExtras",
        FileName = "Config",
    },
})

local world1 = Window:CreateTab("World 1", 4483362458)
local world2 = Window:CreateTab("World 2", 4483362458)
local world3 = Window:CreateTab("World 3", 4483362458)
local world4 = Window:CreateTab("World 4", 4483362458)
local event = Window:CreateTab("Event", 4483362458)
local extra = Window:CreateTab("Extras", 4483362458)

--// 2. Shared UI and teleport helpers

local function notify(title, message)
    Rayfield:Notify({Title = title, Content = message, Duration = 3})
end

local function root()
    local character = player.Character
    return character and character:FindFirstChild("HumanoidRootPart")
end

local function tp(position)
    local character, humanoidRootPart = player.Character, root()
    if character and humanoidRootPart and typeof(position) == "Vector3" then
        character:PivotTo(CFrame.new(position + Vector3.new(0, 4, 0)))
        humanoidRootPart.AssemblyLinearVelocity = Vector3.zero
    end
end

local function findObject(area, name)
    local folder = workspace:FindFirstChild(area)
    return folder and folder:FindFirstChild(name)
end

local function addRune(tab, label, area)
    tab:CreateButton({Name = "TP to " .. label .. " Rune", Callback = function()
        local object = findObject(area, label .. "Rune")
        if object then tp(object:GetPivot().Position)
        else notify(label .. " Rune", "Not found in the loaded map") end
    end})
end

local function addWorld(tab, label, area, rune)
    tab:CreateButton({Name = "TP to " .. label, Callback = function()
        local object = findObject(area, rune)
        if object then tp(object:GetPivot().Position + Vector3.new(10, 2, 10))
        else notify(label, "Not found in the loaded map") end
    end})
end

addRune(world1, "Cash", "WORLD1")
addRune(world1, "Cubes", "WORLD1")
addRune(world1, "Skull", "WORLD1")
addWorld(world1, "World 1", "WORLD1", "CashRune")
world1:CreateButton({Name = "TP to Plasma board", Callback = function()
    local object = findObject("WORLD1", "PlasmaButton")
    if object then tp(object:GetPivot().Position)
    else notify("Plasma board", "Not found in the loaded map") end
end})

addRune(world2, "Wood", "WORLD2")
addRune(world2, "Ice", "WORLD2")
addWorld(world2, "World 2", "WORLD2", "WoodRune")
addRune(world3, "Energy", "WORLD3")
addRune(world3, "Sphere", "WORLD3")
addWorld(world3, "World 3", "WORLD3", "EnergyRune")
addRune(world4, "Cactus", "WORLD4")
addWorld(world4, "World 4", "WORLD4", "CactusRune")
addRune(event, "Candy", "XMAS")
addRune(event, "Snow", "XMAS")
addWorld(event, "Christmas world", "XMAS", "CandyRune")

--// 3. Worker/toggle framework

local function setToggle(flag, value)
    local previous = states[flag]
    local workerInfo = workers[flag]
    if previous and not value and workerInfo and workerInfo.stop then
        pcall(workerInfo.stop)
    end

    local token = {}
    states[flag] = value and token or nil
    if not (value and workerInfo and workerInfo.worker) then return end

    task.spawn(function()
        local failures = 0
        while alive() and states[flag] == token do
            local ok, err = pcall(workerInfo.worker)
            if ok then
                failures = 0
            else
                failures += 1
                warn("[SN] " .. workerInfo.label .. ": " .. tostring(err))
                if failures >= 5 then
                    states[flag] = nil
                    if workerInfo.stop then pcall(workerInfo.stop) end
                    warn("[SN] stopped " .. workerInfo.label .. " after repeated errors")
                    break
                end
                task.wait(2)
            end
            task.wait(workerInfo.interval or 1)
        end
    end)
end

local function makeToggle(tab, label, flag, worker, interval, stop, currentValue)
    workers[flag] = {label = label, worker = worker, interval = interval, stop = stop}
    tab:CreateToggle({Name = label, CurrentValue = currentValue == true, Flag = flag, Callback = function(value)
        setToggle(flag, value)
    end})
end

--// 4. Shared game modules and upgrade helpers

local UpgradeConfig = require(RS:WaitForChild("UpgradeConfig"))
local UpgradeInput = require(RS:WaitForChild("UpgradePurchaseInput"))
local CurrencyConfig = require(RS:WaitForChild("CurrencyConfig"))

local function buySet(setName)
    local set = UpgradeConfig.UpgradeSets and UpgradeConfig.UpgradeSets[setName]
    assert(set and set.Order, "upgrade set unavailable: " .. tostring(setName))
    for _, key in ipairs(set.Order) do
        if not alive() then return end
        UpgradeInput.request({}, setName, key, "AutoMax")
        task.wait(0.12)
    end
end

local function tryBuySet(setName)
    local set = UpgradeConfig.UpgradeSets and UpgradeConfig.UpgradeSets[setName]
    if set and set.Order then buySet(setName) end
end

local function buyFirstAvailableSet(names)
    for _, setName in ipairs(names) do
        local set = UpgradeConfig.UpgradeSets and UpgradeConfig.UpgradeSets[setName]
        if set and set.Order then
            buySet(setName)
            return true
        end
    end
    return false
end

local function remoteAny(names)
    for _, name in ipairs(names) do
        local remote = RS:FindFirstChild(name)
        if remote then return remote end
    end
end

--// 5. World 1
world1:CreateSection("World 1 auto farm")
makeToggle(world1, "Auto upgrade Cash board", "SN_CashBoard", function() buySet("Cash") end, 1)
makeToggle(world1, "Auto Cash tiers", "SN_CashTier", function()
    local tier = UpgradeConfig.GetTier(player)
    local maxTier = UpgradeConfig.HasNewCashTiers(player) and UpgradeConfig.MaxTier or 5
    local nextTier = UpgradeConfig.Tiers[tier + 1]
    if tier < maxTier and nextTier and CurrencyConfig.Get("Cash").Get(player) >= nextTier.Cost then
        local remote = RS:FindFirstChild("RankUp")
        if remote then remote:FireServer() end
    end
end, 1)
makeToggle(world1, "Auto Prestige", "SN_Prestige", function()
    local prestige = math.clamp(math.floor(player:GetAttribute("Prestige") or 0), 0, UpgradeConfig.MaxPrestige)
    local cost = UpgradeConfig.GetPrestigeCost(prestige)
    if prestige < UpgradeConfig.MaxPrestige and CurrencyConfig.Get("Cash").Get(player) >= cost then
        local remote = RS:FindFirstChild("PrestigeReset")
        if remote then remote:FireServer() end
    end
end, 2)

world1:CreateSection("Mushrooms, skulls, eggs and cubes")
local mushroomDelay = 0.4
world1:CreateSlider({Name = "Mushroom TP delay", Range = {0.1, 3}, Increment = 0.1, Suffix = "s", CurrentValue = 0.4, Flag = "SN_MushroomTpDelay", Callback = function(value)
    mushroomDelay = value
end})
makeToggle(world1, "Auto collect Mushrooms", "SN_MushroomCollect", function()
    local active = workspace:FindFirstChild("ActiveMushrooms")
    local remote = RS:FindFirstChild("CollectMushroom")
    if not (active and remote) then return end
    for _, mushroom in ipairs(active:GetChildren()) do
        if mushroom:IsA("Model") and mushroom:GetAttribute("OwnerUserId") == player.UserId and not mushroom:GetAttribute("Collected") then
            if not states.SN_MushroomCollect then return end
            local hitbox = mushroom:FindFirstChild("hitbox", true)
            if hitbox and hitbox:IsA("BasePart") then
                tp(hitbox.Position - Vector3.new(0, 2, 0))
                task.wait(0.1)
            end
            mushroom:SetAttribute("Collected", true)
            remote:FireServer(mushroom)
            task.wait(mushroomDelay)
        end
    end
end, 1)
for _, data in ipairs({
    {"Auto upgrade Mushrooms board", "SN_MushroomUpgrades", "Mushrooms"},
    {"Auto upgrade Skulls board", "SN_SkullUpgrades", "Skulls"},
    {"Auto upgrade Eggs board", "SN_EggUpgrades", "Eggs"},
    {"Auto upgrade Cubes board", "SN_CubeUpgrades", "Cubes"},
}) do
    makeToggle(world1, data[1], data[2], function() buySet(data[3]) end, 1)
end
makeToggle(world1, "Auto click Chicken", "SN_Chicken", function()
    local remote = RS:FindFirstChild("ChickenClick")
    if remote then remote:FireServer() end
end, 0.15)
makeToggle(world1, "Auto Cake reset", "SN_CakeReset", function()
    local config = require(RS:WaitForChild("CakeConfig"))
    local purchases = math.max(0, math.floor(player:GetAttribute("CakePurchases") or 0))
    local mushrooms, eggs = config.GetResetCost(purchases)
    if CurrencyConfig.Get("Mushrooms").Get(player) >= mushrooms and CurrencyConfig.Get("Eggs").Get(player) >= eggs then
        local remote = RS:FindFirstChild("BuyCake")
        if remote then remote:FireServer() end
    end
end, 2)

world1:CreateSection("Warrior and passive key")
local changeStage = RS:WaitForChild("ChangeStage")
makeToggle(world1, "Auto set stage (one-hit damage)", "SN_AutoStage", function()
    local highStage = math.max(0, math.floor(player:GetAttribute("HighStage") or 0))
    if highStage < 1 then return end
    local damage = UpgradeConfig.GetWarriorDamage(player):toNumber()
    local best = 1
    for stage = 1, highStage do
        if damage >= UpgradeConfig.GetWarriorMaxHP(stage) then best = stage else break end
    end
    if math.floor(player:GetAttribute("Stage") or 0) ~= best then changeStage:FireServer("set", best) end
end, 1)
local PassiveConfig = require(RS:WaitForChild("PassiveConfig"))
local PassiveRoll = RS:WaitForChild("PassiveRoll")
local passiveTier = "T1"
world1:CreateDropdown({Name = "Passive roll tier", Options = {"T1", "T2"}, CurrentOption = {"T1"}, MultipleOptions = false, Flag = "SN_PassiveRollTier", Callback = function(option)
    passiveTier = type(option) == "table" and option[1] or option
end})
makeToggle(world1, "Auto convert Passive Key", "SN_PassiveConvert", function()
    local remote = RS:FindFirstChild("PassiveConvert")
    if remote then remote:FireServer() end
end, 5)
makeToggle(world1, "Auto roll Passive", "SN_PassiveRoll", function()
    local attribute = passiveTier == "T2" and "T2PassiveKeyCount" or "PassiveKeyCount"
    if math.floor(player:GetAttribute(attribute) or 0) >= PassiveConfig.RollCost then PassiveRoll:FireServer(passiveTier) end
end, PassiveConfig.RollDelay)
world1:CreateSection("Master control")
world1:CreateToggle({Name = "Auto farm all World 1 boards", CurrentValue = false, Flag = "SN_World1All", Callback = function(enabled)
    for _, flag in ipairs({
        "SN_CashBoard", "SN_CashTier", "SN_Prestige", "SN_MushroomCollect",
        "SN_MushroomUpgrades", "SN_SkullUpgrades", "SN_EggUpgrades", "SN_Chicken",
        "SN_CakeReset", "SN_CubeUpgrades", "SN_AutoStage", "SN_PassiveConvert", "SN_PassiveRoll",
    }) do
        setToggle(flag, enabled)
    end
end})

--// 6. World 2
world2:CreateSection("World 2 boards")
for _, data in ipairs({
    {"Auto upgrade Wood board", "SN_WoodUpgrades", "Wood"},
    {"Auto upgrade Fish board", "SN_FishUpgrades", "Fish"},
    {"Auto upgrade Fire board", "SN_FireUpgrades", "Fire"},
}) do
    makeToggle(world2, data[1], data[2], function() buySet(data[3]) end, 1)
end
local FireConfig = require(RS:WaitForChild("FireConfig"))
local woodCurrency = CurrencyConfig.Get("Wood")
makeToggle(world2, "Auto upgrade Campfire milestones", "SN_Campfire", function()
    if UpgradeConfig.HasFireAccess(player) and woodCurrency.Get(player) >= FireConfig.GetCost(FireConfig.GetLevel(player)) then
        local remote = RS:FindFirstChild("UpgradeCampfire")
        if remote then remote:FireServer() end
    end
end, 0.5)
local RingConfig = require(RS:WaitForChild("RingConfig"))
makeToggle(world2, "Auto buy affordable Rings", "SN_RingBuy", function()
    local remote = RS:FindFirstChild("BuyRing")
    if not remote then return end
    for _, ringId in ipairs(RingConfig.Order) do
        if RingConfig.IsUnlocked(player, ringId) and not RingConfig.GetOwned(player, ringId) and RingConfig.CanAfford(player, ringId) then
            remote:FireServer(ringId)
            return
        end
    end
end, 1)

--// 7. World 3
world3:CreateSection("World 3 boards")
for _, data in ipairs({
    {"Auto upgrade Sphere board", "SN_SphereUpgrades", "Sphere"},
    {"Auto upgrade Star board", "SN_StarUpgrades", "Star"},
    {"Auto upgrade Cosmic Dust board", "SN_CosmicUpgrades", "CosmicDust"},
    {"Auto upgrade Cosmic board", "SN_CosmicBoardUpgrades", "Cosmic"},
}) do
    makeToggle(world3, data[1], data[2], function() tryBuySet(data[3]) end, 1)
end

local function callReset(names)
    local remote = remoteAny(names)
    if remote then remote:FireServer() end
end

makeToggle(world3, "Auto reset Spheres for Stars", "SN_SphereReset", function()
    callReset({"SphereReset", "ResetSpheres", "StarResetSpheres", "SphereToStar"})
end, 2)
makeToggle(world3, "Auto reset Stars + Spheres for Cosmic Dust", "SN_StarSphereReset", function()
    callReset({"CosmicDustReset", "ResetStarsAndSpheres", "StarSphereReset", "CosmicReset"})
end, 2)
makeToggle(world3, "Auto level affordable planets", "SN_PlanetLevel", function()
    local planets = RS:FindFirstChild("PlanetConfig")
    local remote = remoteAny({"LevelPlanet", "UpgradePlanet", "PlanetLevelUp"})
    if not (planets and remote) then return end
    local order = planets.Order or {"Mercury", "Venus", "Earth", "Mars", "Jupiter", "Saturn", "Uranus", "Neptune"}
    local dust = CurrencyConfig.Get("CosmicDust")
    for _, name in ipairs(order) do
        local config = planets[name] or (planets.Planets and planets.Planets[name])
        if config then
            local level = math.floor(player:GetAttribute(name .. "Level") or player:GetAttribute("Planet" .. name .. "Level") or 0)
            local cost = config.GetCost and config.GetCost(level) or config.Cost and config.Cost[level + 1]
            if cost and dust.Get(player) >= cost then
                remote:FireServer(name)
                return
            end
        end
    end
end, 1)
makeToggle(world3, "Auto Multiverse", "SN_Multiverse", function()
    local remote = remoteAny({"MultiverseReset", "Multiverse", "ResetMultiverse"})
    if remote then remote:FireServer() end
end, 3)

--// 8. World 4
world4:CreateSection("World 4")
makeToggle(world4, "Auto daily chest", "SN_Chest", function()
    local chest = workspace:FindFirstChild("WORLD4") and workspace.WORLD4:FindFirstChild("DailyChest")
    if not chest or typeof(fireproximityprompt) ~= "function" then return end
    for _, descendant in ipairs(chest:GetDescendants()) do
        if descendant:IsA("ProximityPrompt") then fireproximityprompt(descendant); task.wait(0.2) end
    end
end, 60)

--// 9. Christmas Event
event:CreateSection("Christmas boards")
for _, data in ipairs({
    {"Auto Gingerbread upgrades", "SN_GingerbreadUpgrades", "Gingerbread"},
    {"Auto Christmas Cash upgrades", "SN_CCashUpgrades", "CCash"},
    {"Auto Snow upgrades", "SN_SnowUpgrades", "Snow"},
    {"Auto Candy Cane upgrades", "SN_CandyUpgrades", "Candy"},
}) do
    makeToggle(event, data[1], data[2], function()
        if data[3] == "Snow" then
            buyFirstAvailableSet({"Snow", "Snowman", "Snowmans"})
        else
            tryBuySet(data[3])
        end
    end, 1)
end

local StockingConfig = RS:FindFirstChild("StockingConfig") and require(RS.StockingConfig)
local stockingRemote = RS:FindFirstChild("ChristmasStockingFill")
local candyCurrency = CurrencyConfig.Get("Candy")
makeToggle(event, "Auto fill Christmas Stocking", "SN_StockingFill", function()
    if StockingConfig and stockingRemote and (player:GetAttribute("XMASPrestige") or 0) >= 1 then
        local level = StockingConfig.GetLevel(player)
        if level < StockingConfig.MaxLevel and candyCurrency.Get(player):gteRaw(1) then stockingRemote:FireServer() end
    end
end, 0.3)

makeToggle(event, "Auto candy tier", "SN_CandyTier", function()
    local remote = RS:FindFirstChild("CandyRankUp")
    if remote then remote:FireServer() end
end, 2)
makeToggle(event, "Auto Xmas prestige", "SN_XmasPrestige", function()
    local costs = UpgradeConfig.XMASPrestigeCosts
    local getPrestige = UpgradeConfig.GetXMASPrestige
    local logNumber = RS:FindFirstChild("LogNumber") and require(RS.LogNumber)
    if not (costs and getPrestige and logNumber) then return end
    local cost = costs[getPrestige(player) + 1]
    if cost and candyCurrency.Get(player) >= logNumber.new(cost) then
        local remote = RS:FindFirstChild("XMASPrestigeReset")
        if remote then remote:FireServer() end
    end
end, 3)

-- Snowman targeting uses the game's client state event.
-- No undocumented server attack remote is fabricated here.
event:CreateSection("Snowman combat")
local snowmanHp = {}
local snowmanEvent = RS:FindFirstChild("SnowmanPersonalEvent")
if snowmanEvent and snowmanEvent:IsA("RemoteEvent") then
    table.insert(connections, snowmanEvent.OnClientEvent:Connect(function(kind, id, hp)
        if (kind == "state" or kind == "hit") and id ~= nil and type(hp) == "number" then
            snowmanHp[tostring(id)] = hp
        end
    end))
end

local function readSnowmanHp(model)
    local cached = snowmanHp[model.Name] or snowmanHp[tostring(model:GetAttribute("SnowmanId"))]
    if type(cached) == "number" then return cached end
    local gui = model:FindFirstChild("HPBar")
    local frame = gui and gui:FindFirstChild("HPBar")
    local label = frame and frame:FindFirstChildWhichIsA("TextLabel", true)
    local current = label and tonumber((label.Text or ""):match("^%s*([%d%.]+)"))
    return current
end

local function snowmanDamage()
    local getter = UpgradeConfig.GetSnowmanDamage
    if type(getter) == "function" then
        local ok, value = pcall(getter, player)
        if ok then
            if type(value) == "table" and type(value.toNumber) == "function" then return value:toNumber() end
            return tonumber(value)
        end
    end
    return tonumber(player:GetAttribute("SnowmanDamage") or player:GetAttribute("SnowDamage"))
end

local function lowestSnowman()
    local folder = workspace:FindFirstChild("LocalSnowmans")
    if not folder then return end
    local best, bestHp, bestDistance
    local playerRoot = root()
    for _, model in ipairs(folder:GetChildren()) do
        if model:IsA("Model") and model.Parent == folder then
            local hp = readSnowmanHp(model)
            local maxHp = tonumber(model:GetAttribute("SnowMaxHp")) or math.huge
            if hp and hp > 0 and hp <= maxHp then
                local distance = playerRoot and (playerRoot.Position - model:GetPivot().Position).Magnitude or 0
                if not bestHp or hp < bestHp or (hp == bestHp and distance < bestDistance) then
                    best, bestHp, bestDistance = model, hp, distance
                end
            end
        end
    end
    return best, bestHp
end

local function normalClick()
    local click = rawget(getgenv(), "mouse1click") or rawget(_G, "mouse1click")
    if type(click) == "function" then
        pcall(click)
    else
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton1(Vector2.zero)
        end)
    end
end

local warnedSnowmanDamage = false
makeToggle(event, "Auto attack lowest-HP Snowman", "SN_SnowmanAttack", function()
    local damage = snowmanDamage()
    local target, hp = lowestSnowman()
    if not (target and hp) then return end
    if not (damage and damage > 0) then
        if not warnedSnowmanDamage then
            warnedSnowmanDamage = true
            notify("Snowman attack", "Snowman damage could not be read; attack stopped")
        end
        return
    end
    tp(target:GetPivot().Position)
    task.wait(0.12)
    local hits = math.clamp(math.ceil(hp / damage), 1, 25)
    for _ = 1, hits do
        if not alive() or not states.SN_SnowmanAttack then return end
        normalClick()
        task.wait(0.08)
    end
end, 0.35)

event:CreateButton({Name = "TP to Christmas Furnace", Callback = function()
    local xmas = workspace:FindFirstChild("XMAS")
    local furnace = xmas and xmas:FindFirstChild("Furnace")
    local point = furnace and furnace:FindFirstChild("BottomEnchants", true)
    if point and point:IsA("BasePart") then tp(point.Position)
    else notify("Christmas Furnace", "Not found in the loaded map") end
end})

local FurnaceConfig = RS:FindFirstChild("XMASFurnaceConfig") and require(RS.XMASFurnaceConfig)
local furnaceHolding = false
local function furnaceButton()
    local gui = player:FindFirstChild("PlayerGui")
    local screen = gui and gui:FindFirstChild("XMASFurnace")
    local panel = screen and screen:FindFirstChild("XMASFurnace")
    return panel and panel:FindFirstChild("Heat"), panel
end
local function setFurnaceHolding(hold)
    if furnaceHolding == hold then return end
    local button, panel = furnaceButton()
    if hold and button and panel and panel.Visible then
        firesignal(button.MouseButton1Down)
        furnaceHolding = true
    elseif not hold then
        if button then firesignal(button.MouseButton1Up) end
        furnaceHolding = false
    end
end
env.SN_FurnaceStop = function() setFurnaceHolding(false) end
makeToggle(event, "Auto Heat Furnace at 4x", "SN_FurnaceHeat", function()
    if not FurnaceConfig then return end
    local xmas = workspace:FindFirstChild("XMAS")
    local point = xmas and xmas:FindFirstChild("BottomEnchants", true)
    local humanoidRootPart = root()
    if not (point and point:IsA("BasePart") and humanoidRootPart) then setFurnaceHolding(false); return end
    local delta = humanoidRootPart.Position - point.Position
    if Vector2.new(delta.X, delta.Z).Magnitude > (FurnaceConfig.FurnaceRadius or 20) then setFurnaceHolding(false); return end
    local _, panel = furnaceButton()
    local fill = panel and panel:FindFirstChild("HeatProgress", true)
    fill = fill and fill:FindFirstChild("Fill")
    if not (panel and panel.Visible and fill) then setFurnaceHolding(false); return end
    if fill.Size.X.Scale >= 0.70 then setFurnaceHolding(false) else setFurnaceHolding(true) end
end, 0.1, function() setFurnaceHolding(false) end)

local deliveryResetRemote = RS:FindFirstChild("DeliveryReset")
local DeliveryConfig = RS:FindFirstChild("DeliveryConfig") and require(RS.DeliveryConfig)
local PresentNumber = RS:FindFirstChild("PresentNumber") and require(RS.PresentNumber)
local gingerbreadCurrency = CurrencyConfig.Get("Gingerbread")
event:CreateButton({Name = "TP to Christmas Delivery", Callback = function()
    local xmas = workspace:FindFirstChild("XMAS")
    local point = xmas and xmas:FindFirstChild("DeliveryClaim", true)
    point = point and point:FindFirstChild("BottomEnchants", true) or point
    if point and point:IsA("BasePart") then tp(point.Position)
    else notify("Christmas Delivery", "Not found in the loaded map") end
end})
makeToggle(event, "Auto deliver Christmas presents", "SN_AutoDeliver", function()
    local target = player:GetAttribute("DeliveryTarget")
    local xmas = workspace:FindFirstChild("XMAS")
    local position = type(target) == "number" and xmas and xmas:GetAttribute("DeliveryTargetPosition" .. target)
    if player:GetAttribute("CarryingPresent") == true and typeof(position) == "Vector3" then tp(position) end
end, 0.4)
makeToggle(event, "Auto reset Christmas delivery", "SN_DeliveryReset", function()
    if deliveryResetRemote and DeliveryConfig and PresentNumber and PresentNumber.IsPositive(DeliveryConfig.GetPresents(gingerbreadCurrency.Get(player))) then
        deliveryResetRemote:FireServer()
    end
end, 3)
makeToggle(event, "Auto submit baubles to tree", "SN_TreeRoll", function()
    local remote = RS:FindFirstChild("XMASTreeRoll")
    if remote and remote:IsA("RemoteFunction") then remote:InvokeServer() end
end, 5)

-- Event collection and delivery helpers
local candyEvent = RS:FindFirstChild("CandyPersonalEvent")
local stormPos, baublePos
if candyEvent and candyEvent:IsA("RemoteEvent") then
    table.insert(connections, candyEvent.OnClientEvent:Connect(function(kind, _, value)
        local position = typeof(value) == "CFrame" and value.Position or value
        if kind == "stormSpawn" then stormPos = position
        elseif kind == "stormCollect" then stormPos = nil
        elseif kind == "baubleSpawn" then baublePos = position
        elseif kind == "clear" then stormPos, baublePos = nil, nil end
    end))
end
local visitedCandy = setmetatable({}, {__mode = "k"})
local function nearestCandy()
    local all = workspace:FindFirstChild("LocalCandyCanes")
    local folder = all and all:FindFirstChild(tostring(player.UserId))
    local humanoidRootPart = root()
    if not (folder and humanoidRootPart) then return end
    local best, bestDistance
    for _, item in ipairs(folder:GetChildren()) do
        if item:IsA("BasePart") and item:GetAttribute("CandyId") and os.clock() - (visitedCandy[item] or 0) > 3 then
            local distance = (humanoidRootPart.Position - item.Position).Magnitude
            if not bestDistance or distance < bestDistance then best, bestDistance = item, distance end
        end
    end
    return best
end
makeToggle(event, "Auto TP to candy canes", "SN_Candy", function()
    local candy = nearestCandy()
    if candy then visitedCandy[candy] = os.clock(); tp(candy.Position - Vector3.new(0, 2, 0)) end
end, 0.4)
makeToggle(event, "Auto claim candy storm", "SN_Storm", function()
    if stormPos then tp(stormPos) end
end, 0.4)
makeToggle(event, "Auto collect baubles", "SN_Baubles", function()
    if baublePos then tp(baublePos); baublePos = nil end
end, 0.4)

--// 10. Extras
makeToggle(extra, "Auto join community reward", "SN_Community", function()
    local remote = RS:FindFirstChild("JoinCommunityAction")
    if remote then remote:FireServer("check"); task.wait(2); if alive() then remote:FireServer("claim") end end
end, 30)
extra:CreateSection("Code redemption")
local redeem = RS:FindFirstChild("RedeemCode")
local codes = {"Sand", "World4pt1", "1KLikes", "2KLikes", "3.25KLikes", "750CCu", "1KCCu", "50KVisits", "100KVisits", "250KVisits"}
local attempted = {}
extra:CreateInput({Name = "Codes (comma-separated)", CurrentValue = table.concat(codes, ", "), PlaceholderText = "Paste codes separated by commas", RemoveTextAfterFocusLost = false, Flag = "SN_RedeemCodeList", Callback = function(value)
    table.clear(codes); table.clear(attempted)
    for raw in tostring(value):gmatch("[^,]+") do
        local code = raw:match("^%s*(.-)%s*$")
        if code ~= "" then table.insert(codes, code) end
    end
end})
makeToggle(extra, "Auto redeem all entered codes", "SN_RedeemAllCodes", function()
    if not redeem then return end
    for _, code in ipairs(codes) do
        if not attempted[code] then
            attempted[code] = true
            pcall(function() redeem:InvokeServer(code) end)
            return
        end
    end
end, 1.5)

local antiAfk = player.Idled:Connect(function()
    if states.SN_AntiAfk then
        pcall(function() VirtualUser:CaptureController(); VirtualUser:ClickButton2(Vector2.zero) end)
    end
end)
table.insert(connections, antiAfk)
makeToggle(extra, "Anti AFK", "SN_AntiAfk", nil)

Rayfield:LoadConfiguration()
print("[SN] main.lua loaded")
