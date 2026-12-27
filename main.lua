-- Stats Incremental helper UI
-- Loads Rayfield from the hosted library URL documented by ScriptNow.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer

-- End loops and connections from an earlier run of this script.
local env = getgenv()
if env.SN_StatsHubCleanup then pcall(env.SN_StatsHubCleanup) end
local runId = (env.SN_StatsHubRun or 0) + 1
env.SN_StatsHubRun = runId
local function alive() return env.SN_StatsHubRun == runId end
local connections = {}
local states = {}
local function cleanup()
    env.SN_StatsHubRun = runId + 1
    if env.SN_FurnaceStop then pcall(env.SN_FurnaceStop) end
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
end
env.SN_StatsHubCleanup = cleanup

local Rayfield = loadstring(game:HttpGet("https://cdn.rblxscripts.net/ui-libraries/rayfield/677c3e8cee06bd8e.lua"))()
local Window = Rayfield:CreateWindow({
    Name = "Stats Incremental | Extras",
    LoadingTitle = "Stats Incremental",
    LoadingSubtitle = "World, event and upgrade controls",
    ConfigurationSaving = { Enabled = true, FolderName = "StatsIncrementalExtras", FileName = "Config" },
})

local world1 = Window:CreateTab("World 1", 4483362458)
local world2 = Window:CreateTab("World 2", 4483362458)
local world3 = Window:CreateTab("World 3", 4483362458)
local world4 = Window:CreateTab("World 4", 4483362458)
local event = Window:CreateTab("Event", 4483362458)
local extra = Window:CreateTab("Extras", 4483362458)

local function root()
    local char = player.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end
local function tp(pos)
    local char, r = player.Character, root()
    if char and r and typeof(pos) == "Vector3" then
        char:PivotTo(CFrame.new(pos + Vector3.new(0, 4, 0)))
        r.AssemblyLinearVelocity = Vector3.zero
    end
end
local function target(area, name)
    local folder = workspace:FindFirstChild(area)
    return folder and folder:FindFirstChild(name)
end
local function notify(title, message)
    Rayfield:Notify({ Title = title, Content = message, Duration = 3 })
end

local function addRune(tab, label, area)
    tab:CreateButton({ Name = "TP to " .. label .. " Rune", Callback = function()
        local obj = target(area, label .. "Rune")
        if obj then tp(obj:GetPivot().Position) else notify(label .. " Rune", "Not found in the loaded map") end
    end })
end
local function addWorld(tab, label, area, rune)
    tab:CreateButton({ Name = "TP to " .. label, Callback = function()
        local obj = target(area, rune)
        if obj then tp(obj:GetPivot().Position + Vector3.new(10, 2, 10)) else notify(label, "Not found in the loaded map") end
    end })
end
addRune(world1, "Cash", "WORLD1")
addRune(world1, "Cubes", "WORLD1")
addRune(world1, "Skull", "WORLD1")
addWorld(world1, "World 1", "WORLD1", "CashRune")
world1:CreateButton({ Name = "TP to Plasma board", Callback = function()
    local obj = target("WORLD1", "PlasmaButton")
    if obj then tp(obj:GetPivot().Position) else notify("Plasma board", "Not found in the loaded map") end
end })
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

local workers = {}
local function setToggle(flag, value)
    local previous = states[flag]
    local previousInfo = workers[flag]
    if previous and not value and previousInfo and previousInfo.stop then
        pcall(previousInfo.stop)
    end
    local workerInfo = workers[flag]
    local token = {}
    states[flag] = value and token or nil
    if not (value and workerInfo and workerInfo.worker) then return end
    task.spawn(function()
        local failures = 0
        while alive() and states[flag] == token do
            local ok, err = pcall(workerInfo.worker)
            if ok then failures = 0 else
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
    workers[flag] = { label = label, worker = worker, interval = interval, stop = stop }
    tab:CreateToggle({ Name = label, CurrentValue = currentValue == true, Flag = flag, Callback = function(value)
        setToggle(flag, value)
    end })
end

local UpgradeConfig = require(RS:WaitForChild("UpgradeConfig"))
local UpgradeInput = require(RS:WaitForChild("UpgradePurchaseInput"))
local CurrencyConfig = require(RS:WaitForChild("CurrencyConfig"))
local function buySet(setName)
    local set = UpgradeConfig.UpgradeSets[setName]
    assert(set and set.Order, "upgrade set unavailable: " .. setName)
    for _, key in ipairs(set.Order) do
        if not alive() then return end
        UpgradeInput.request({}, setName, key, "AutoMax")
        task.wait(0.12)
    end
end

world2:CreateSection("World 2 boards")
makeToggle(world2, "Auto upgrade Wood board", "SN_WoodUpgrades", function() buySet("Wood") end, 1)
makeToggle(world2, "Auto upgrade Fish board", "SN_FishUpgrades", function() buySet("Fish") end, 1)
makeToggle(world2, "Auto upgrade Fire board", "SN_FireUpgrades", function() buySet("Fire") end, 1)
local FireConfig = require(RS:WaitForChild("FireConfig"))
local campfireUpgradeRemote = RS:WaitForChild("UpgradeCampfire")
local woodCurrency = CurrencyConfig.Get("Wood")
makeToggle(world2, "Auto upgrade Campfire milestones", "SN_Campfire", function()
    if UpgradeConfig.HasFireAccess(player) then
        local level = FireConfig.GetLevel(player)
        local cost = FireConfig.GetCost(level)
        if woodCurrency.Get(player) >= cost then
            campfireUpgradeRemote:FireServer()
        end
    end
end, 0.5)
local RingConfig = require(RS:WaitForChild("RingConfig"))
local buyRingRemote = RS:WaitForChild("BuyRing")
makeToggle(world2, "Auto buy affordable Rings", "SN_RingBuy", function()
    for _, ringId in ipairs(RingConfig.Order) do
        if RingConfig.IsUnlocked(player, ringId) and not RingConfig.GetOwned(player, ringId) and RingConfig.CanAfford(player, ringId) then
            buyRingRemote:FireServer(ringId)
            return
        end
    end
end, 1)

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

world1:CreateSection("Mushrooms, Skulls and Eggs")
local mushroomTpDelay = 0.4
world1:CreateSlider({ Name = "Mushroom TP delay", Range = { 0.1, 3 }, Increment = 0.1, Suffix = "s", CurrentValue = 0.4, Flag = "SN_MushroomTpDelay", Callback = function(value)
    mushroomTpDelay = value
end })
makeToggle(world1, "Auto collect Mushrooms", "SN_MushroomCollect", function()
    local active = workspace:FindFirstChild("ActiveMushrooms")
    local remote = RS:FindFirstChild("CollectMushroom")
    if not (active and remote) then return end
    for _, mushroom in ipairs(active:GetChildren()) do
        if mushroom:IsA("Model") and mushroom:GetAttribute("OwnerUserId") == player.UserId and not mushroom:GetAttribute("Collected") then
            if not alive() or not states.SN_MushroomCollect then return end
            local hitbox = mushroom:FindFirstChild("hitbox", true)
            if hitbox and hitbox:IsA("BasePart") then
                tp(hitbox.Position - Vector3.new(0, 2, 0))
                task.wait(0.1)
            end
            mushroom:SetAttribute("Collected", true)
            remote:FireServer(mushroom)
            task.wait(mushroomTpDelay)
        end
    end
end, 1)
makeToggle(world1, "Auto upgrade Mushrooms board", "SN_MushroomUpgrades", function() buySet("Mushrooms") end, 1)
makeToggle(world1, "Auto upgrade Skulls board", "SN_SkullUpgrades", function() buySet("Skulls") end, 1)
makeToggle(world1, "Auto upgrade Eggs board", "SN_EggUpgrades", function() buySet("Eggs") end, 1)
makeToggle(world1, "Auto click Chicken", "SN_Chicken", function()
    local remote = RS:FindFirstChild("ChickenClick")
    if remote then remote:FireServer() end
end, 0.15)

world1:CreateSection("Cakes and Cubes")
makeToggle(world1, "Auto Cake reset", "SN_CakeReset", function()
    local cakeConfig = require(RS:WaitForChild("CakeConfig"))
    local purchases = math.max(0, math.floor(player:GetAttribute("CakePurchases") or 0))
    local needMushrooms, needEggs = cakeConfig.GetResetCost(purchases)
    if CurrencyConfig.Get("Mushrooms").Get(player) >= needMushrooms and CurrencyConfig.Get("Eggs").Get(player) >= needEggs then
        local remote = RS:FindFirstChild("BuyCake")
        if remote then remote:FireServer() end
    end
end, 2)
makeToggle(world1, "Auto upgrade Cubes board", "SN_CubeUpgrades", function() buySet("Cubes") end, 1)
world1:CreateLabel("Plasma gain and milestones run passively in the game.")
world1:CreateSection("Warrior stage")
local changeStageRemote = RS:WaitForChild("ChangeStage")
makeToggle(world1, "Auto set stage (one-hit damage)", "SN_AutoStage", function()
    local highStage = math.max(0, math.floor(player:GetAttribute("HighStage") or 0))
    if highStage < 1 then return end
    local damage = UpgradeConfig.GetWarriorDamage(player):toNumber()
    local bestStage = 1
    for stage = 1, highStage do
        if damage >= UpgradeConfig.GetWarriorMaxHP(stage) then
            bestStage = stage
        else
            break
        end
    end
    if math.floor(player:GetAttribute("Stage") or 0) ~= bestStage then
        changeStageRemote:FireServer("set", bestStage)
    end
end, 1)
world1:CreateSection("Passive key")
makeToggle(world1, "Auto convert Passive Key", "SN_PassiveConvert", function()
    local remote = RS:FindFirstChild("PassiveConvert")
    if remote then remote:FireServer() end
end, 5)
local PassiveConfig = require(RS:WaitForChild("PassiveConfig"))
local PassiveRoll = RS:WaitForChild("PassiveRoll")
local passiveRollTier = "T1"
world1:CreateDropdown({ Name = "Passive roll tier", Options = { "T1", "T2" }, CurrentOption = { "T1" }, MultipleOptions = false, Flag = "SN_PassiveRollTier", Callback = function(option)
    passiveRollTier = type(option) == "table" and option[1] or option
end })
makeToggle(world1, "Auto roll Passive", "SN_PassiveRoll", function()
    local keyAttribute = passiveRollTier == "T2" and "T2PassiveKeyCount" or "PassiveKeyCount"
    local keys = math.max(0, math.floor(player:GetAttribute(keyAttribute) or 0))
    if keys >= PassiveConfig.RollCost then
        PassiveRoll:FireServer(passiveRollTier)
    end
end, PassiveConfig.RollDelay)
local allWorld1Flags = {
    "SN_CashBoard", "SN_CashTier", "SN_Prestige", "SN_MushroomCollect",
    "SN_MushroomUpgrades", "SN_SkullUpgrades", "SN_EggUpgrades", "SN_Chicken",
    "SN_CakeReset", "SN_CubeUpgrades", "SN_AutoStage", "SN_PassiveConvert", "SN_PassiveRoll",
}
world1:CreateSection("Master control")
world1:CreateToggle({ Name = "Auto farm all World 1 boards", CurrentValue = false, Flag = "SN_World1All", Callback = function(enabled)
    for _, flag in ipairs(allWorld1Flags) do setToggle(flag, enabled) end
end })
event:CreateSection("Christmas event")
local StockingConfig = require(RS:WaitForChild("StockingConfig"))
local stockingRemote = RS:WaitForChild("ChristmasStockingFill")
local candyCurrency = CurrencyConfig.Get("Candy")
makeToggle(event, "Auto Gingerbread upgrades", "SN_GingerbreadUpgrades", function() buySet("Gingerbread") end, 1)
makeToggle(event, "Auto Christmas Cash upgrades", "SN_CCashUpgrades", function() buySet("CCash") end, 1)
makeToggle(event, "Auto fill Christmas Stocking", "SN_StockingFill", function()
    local level = StockingConfig.GetLevel(player)
    if (player:GetAttribute("XMASPrestige") or 0) >= 1 and level < StockingConfig.MaxLevel and candyCurrency.Get(player):gteRaw(1) then
        stockingRemote:FireServer()
    end
end, 0.3)
local FurnaceConfig = require(RS:WaitForChild("XMASFurnaceConfig"))
local furnaceRemote = RS:WaitForChild("XMASFurnaceHeat")
local furnaceHolding = false
local boost4Start, boost4End
for i, boost in ipairs(FurnaceConfig.Boosts) do
    if boost.Multiplier == 4 then
        boost4Start = boost.From
        boost4End = FurnaceConfig.Boosts[i + 1] and FurnaceConfig.Boosts[i + 1].From or 1
        break
    end
end
local boost4Low = (boost4Start or 0.58) + 0.02
local boost4High = (boost4End or 0.73) - 0.02
local function getFurnaceHeatButton()
    local gui = player:FindFirstChild("PlayerGui")
    local screen = gui and gui:FindFirstChild("XMASFurnace")
    local panel = screen and screen:FindFirstChild("XMASFurnace")
    return panel and panel:FindFirstChild("Heat"), panel
end
local function setFurnaceHolding(hold)
    if furnaceHolding ~= hold then
        local button, panel = getFurnaceHeatButton()
        if hold then
            if button and panel and panel.Visible then
                firesignal(button.MouseButton1Down)
                furnaceHolding = true
            end
        else
            if button then
                firesignal(button.MouseButton1Up)
            else
                furnaceRemote:FireServer(false)
            end
            furnaceHolding = false
        end
    end
end
env.SN_FurnaceStop = function() setFurnaceHolding(false) end
event:CreateButton({ Name = "TP to Christmas Furnace", Callback = function()
    local xmas = workspace:FindFirstChild("XMAS")
    local furnace = xmas and xmas:FindFirstChild("Furnace")
    local enchants = furnace and furnace:FindFirstChild("Enchantments")
    local point = enchants and enchants:FindFirstChild("BottomEnchants")
    if point and point:IsA("BasePart") then tp(point.Position) else notify("Christmas Furnace", "Not found in the loaded map") end
end })
makeToggle(event, "Auto Heat Furnace at 4x", "SN_FurnaceHeat", function()
    local unlocked = UpgradeConfig.GetXMASPrestige(player) >= 2 or StockingConfig.Has(player, 2)
    local xmas = workspace:FindFirstChild("XMAS")
    local furnace = xmas and xmas:FindFirstChild("Furnace")
    local enchants = furnace and furnace:FindFirstChild("Enchantments")
    local point = enchants and enchants:FindFirstChild("BottomEnchants")
    local r = root()
    if not (unlocked and point and point:IsA("BasePart") and r) then
        setFurnaceHolding(false)
        return
    end
    local delta = r.Position - point.Position
    local inRange = Vector2.new(delta.X, delta.Z).Magnitude <= FurnaceConfig.FurnaceRadius and math.abs(delta.Y) <= FurnaceConfig.FurnaceHeight
    if not inRange then setFurnaceHolding(false); return end
    local _, panel = getFurnaceHeatButton()
    local progress = panel and panel:FindFirstChild("HeatProgress")
    local fill = progress and progress:FindFirstChild("Fill")
    if not (panel and panel.Visible and fill) then setFurnaceHolding(false); return end
    local value = fill.Size.X.Scale
    if furnaceHolding then
        if value >= boost4High then setFurnaceHolding(false) end
    elseif value <= boost4Low or (value > boost4Low and value < boost4High) then
        setFurnaceHolding(true)
    end
end, 0.1, function() setFurnaceHolding(false) end)
local tpDelay = 0.4
event:CreateSlider({ Name = "Collect teleport delay", Range = { 0.1, 3 }, Increment = 0.1, Suffix = "s", CurrentValue = 0.4, Flag = "SN_TpDelay", Callback = function(v) tpDelay = v end })

local stormPos, baublePos
local candyEvent = RS:FindFirstChild("CandyPersonalEvent")
if candyEvent then
    table.insert(connections, candyEvent.OnClientEvent:Connect(function(kind, a, b)
        local pos = typeof(b) == "CFrame" and b.Position or b
        if kind == "stormSpawn" then stormPos = typeof(pos) == "Vector3" and pos or nil
        elseif kind == "stormCollect" then stormPos = nil
        elseif kind == "baubleSpawn" then baublePos = typeof(pos) == "Vector3" and pos or nil
        elseif kind == "clear" then stormPos, baublePos = nil, nil end
    end))
end

local visited = setmetatable({}, { __mode = "k" })
local function nearestCandy()
    local all = workspace:FindFirstChild("LocalCandyCanes")
    local folder = all and all:FindFirstChild(tostring(player.UserId))
    local r = root()
    if not (folder and r) then return nil end
    local best, bestDist
    for _, item in ipairs(folder:GetChildren()) do
        if item:IsA("BasePart") and item:GetAttribute("CandyId") and os.clock() - (visited[item] or 0) > 3 then
            local d = (r.Position - item.Position).Magnitude
            if not bestDist or d < bestDist then best, bestDist = item, d end
        end
    end
    return best
end
makeToggle(event, "Auto TP to candy canes", "SN_Candy", nil)
makeToggle(event, "Auto claim candy storm", "SN_Storm", nil)
makeToggle(event, "Auto collect baubles", "SN_Baubles", nil)
task.spawn(function()
    while alive() do
        local target = player:GetAttribute("DeliveryTarget")
        local xmas = workspace:FindFirstChild("XMAS")
        local deliveryPosition = type(target) == "number" and xmas and xmas:GetAttribute("DeliveryTargetPosition" .. target)
        if states.SN_AutoDeliver and player:GetAttribute("CarryingPresent") == true and typeof(deliveryPosition) == "Vector3" then
            tp(deliveryPosition)
        elseif states.SN_Storm and stormPos then
            tp(stormPos)
        elseif states.SN_Baubles and baublePos then
            tp(baublePos)
            baublePos = nil
        elseif states.SN_Candy then
            local c = nearestCandy()
            if c then visited[c] = os.clock(); tp(c.Position - Vector3.new(0, 2, 0)) end
        end
        task.wait(tpDelay)
    end
end)

makeToggle(event, "Auto candy cane upgrades", "SN_CandyUpgrades", function() buySet("Candy") end, 1)
makeToggle(event, "Auto candy tier", "SN_CandyTier", function()
    local remote = RS:FindFirstChild("CandyRankUp")
    if remote then remote:FireServer() end
end, 2)
makeToggle(event, "Auto Xmas prestige", "SN_XmasPrestige", function()
    local costs = UpgradeConfig.XMASPrestigeCosts
    local getPrestige = UpgradeConfig.GetXMASPrestige
    local currencyConfig = require(RS:WaitForChild("CurrencyConfig"))
    local logNumber = require(RS:WaitForChild("LogNumber"))
    if not (costs and getPrestige) then return end
    local cost = costs[getPrestige(player) + 1]
    local candy = currencyConfig.Get("Candy")
    if cost and candy.Get(player) >= logNumber.new(cost) then
        local remote = RS:FindFirstChild("XMASPrestigeReset")
        if remote then remote:FireServer() end
    end
end, 3)
local DeliveryConfig = require(RS:WaitForChild("DeliveryConfig"))
local PresentNumber = require(RS:WaitForChild("PresentNumber"))
local gingerbreadCurrency = CurrencyConfig.Get("Gingerbread")
local deliveryResetRemote = RS:WaitForChild("DeliveryReset")
event:CreateButton({ Name = "TP to Christmas Delivery", Callback = function()
    local xmas = workspace:FindFirstChild("XMAS")
    local delivery = xmas and xmas:FindFirstChild("DeliveryClaim")
    local enchants = delivery and delivery:FindFirstChild("Enchantments")
    local point = enchants and enchants:FindFirstChild("BottomEnchants")
    if point and point:IsA("BasePart") then tp(point.Position) else notify("Christmas Delivery", "Not found in the loaded map") end
end })
makeToggle(event, "Auto deliver Christmas presents", "SN_AutoDeliver", nil)
makeToggle(event, "Auto reset Christmas delivery", "SN_DeliveryReset", function()
    if UpgradeConfig.GetXMASPrestige(player) >= 2 and PresentNumber.IsPositive(DeliveryConfig.GetPresents(gingerbreadCurrency.Get(player))) then
        deliveryResetRemote:FireServer()
    end
end, 3)
makeToggle(event, "Auto submit baubles to tree", "SN_TreeRoll", function()
    local remote = RS:FindFirstChild("XMASTreeRoll")
    if remote and remote:IsA("RemoteFunction") then remote:InvokeServer() end
end, 5)

makeToggle(world4, "Auto daily chest", "SN_Chest", function()
    local world = workspace:FindFirstChild("WORLD4")
    local chest = world and world:FindFirstChild("DailyChest")
    if not chest then return end
    for _, d in ipairs(chest:GetDescendants()) do
        if d:IsA("ProximityPrompt") and typeof(fireproximityprompt) == "function" then
            fireproximityprompt(d)
            task.wait(0.2)
        end
    end
end, 60)

makeToggle(extra, "Auto join community reward", "SN_Community", function()
    local remote = RS:FindFirstChild("JoinCommunityAction")
    if remote then remote:FireServer("check"); task.wait(2); if alive() then remote:FireServer("claim") end end
end, 30)
extra:CreateSection("Code redemption")
local redeemCodeRemote = RS:WaitForChild("RedeemCode")
local defaultRedeemCodes = { "Sand", "World4pt1", "1KLikes", "2KLikes", "3.25KLikes", "750CCu", "1KCCu", "50KVisits", "100KVisits", "250KVisits" }
local redeemCodeList = table.clone(defaultRedeemCodes)
local attemptedRedeemCodes = {}
extra:CreateInput({ Name = "Codes (comma-separated)", CurrentValue = table.concat(defaultRedeemCodes, ", "), PlaceholderText = "Paste codes separated by commas", RemoveTextAfterFocusLost = false, Flag = "SN_RedeemCodeListV2", Callback = function(value)
    table.clear(redeemCodeList)
    table.clear(attemptedRedeemCodes)
    local seen = {}
    for rawCode in tostring(value):gmatch("[^,]+") do
        local code = rawCode:match("^%s*(.-)%s*$")
        if code ~= "" and not seen[code] then
            seen[code] = true
            table.insert(redeemCodeList, code)
        end
    end
end })
makeToggle(extra, "Auto redeem all entered codes", "SN_RedeemAllCodes", function()
    for _, code in ipairs(redeemCodeList) do
        if not alive() or not states.SN_RedeemAllCodes then return end
        if not attemptedRedeemCodes[code] then
            local ok, result = pcall(function() return redeemCodeRemote:InvokeServer(code) end)
            if not ok then error(result) end
            attemptedRedeemCodes[code] = true
            if type(result) == "table" and result.Success then
                notify("Code redeemed", tostring(result.Message or code))
            end
            return
        end
    end
end, 1.5, nil, true)
local virtualUser = game:GetService("VirtualUser")
local antiAfk = player.Idled:Connect(function()
    if states.SN_AntiAfk then
        local vu = virtualUser
        pcall(function() vu:CaptureController(); vu:ClickButton2(Vector2.zero) end)
    end
end)
table.insert(connections, antiAfk)
makeToggle(extra, "Anti AFK", "SN_AntiAfk", nil)

Rayfield:LoadConfiguration()
print("[SN] Stats Incremental Rayfield UI loaded")
