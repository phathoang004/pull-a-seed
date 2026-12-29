-- PullASeed.lua -- hub cho Pull a Seed (PlaceId 102393510184784)
--   loadstring(readfile("PullASeed/PullASeed.lua"))()
--
-- Moi hanh dong di qua mot RemoteFunction: ReplicatedStorage.PlantASeedNet.Act (NOTES muc 1-2).
-- So do trong game ngay 28/12/2026 (NOTES muc 7): mua tu xa duoc; trong / nho phai dung trong vuon,
-- khong can cam hat; Harvest ngay sau PullStart duoc; Choose ban ngay tai vuon; cam xo dung gan la tuoi.
--
-- Vong lap chinh (muc 6) la MOT luong duy nhat lam lan luot moi viec, de hai viec khong giat nhan vat.

local VERSION = "1.8"
local GAME_KEY, GAME_TITLE = "PAS", "Pull a Seed"
local GEN_KEY, SG_KEY = "__ZH_" .. GAME_KEY .. "_GEN", "__ZH_" .. GAME_KEY .. "_SG"
local READY_KEY = "ZH_" .. GAME_KEY .. "_CONFIG_READY"

---------------------------------------------------------------------
-- 0. GENERATION GUARD -- chiu duoc inject lai nhieu lan
---------------------------------------------------------------------
local genv = (typeof(getgenv) == "function") and getgenv() or _G
genv.PASH = genv.PASH or {}
local HUB = genv.PASH
if HUB.unload then
    pcall(HUB.unload)
    HUB.unload = nil
end
genv[GEN_KEY] = (tonumber(genv[GEN_KEY]) or 0) + 1
local MY_GEN = genv[GEN_KEY]
genv[READY_KEY] = false
local function alive()
    return genv[GEN_KEY] == MY_GEN
end
HUB.connections = {}

---------------------------------------------------------------------
-- 1. CONFIG -- ghi de bang getgenv().PASH_CONFIG = { khoa = gia tri }
---------------------------------------------------------------------
local Cfg = {
    seed = "auto",          -- "auto" = hat loi nhat theo cong thuc cua game; hoac Key hat, vd "Mossy"
    pullMode = "smart",     -- smart = nho luc loi nhat | ready = chin la nho | luck = du may man moi nho
    pullLuck = 100,         -- nguong cho pullMode = "luck"
    budgetPct = 80,         -- duoc chi tung nay % cua (xu dang co + thu nhap vuon trong horizonMin) vao hat
    horizonMin = 60,        -- tinh loi cho tung nay phut choi sap toi; dai hon thi chiu mua hat dat va nuoi lau hon
    maxGrowMin = 30,        -- che do smart khong de mot cay lau hon tung nay phut (gio that)
    autoGrow = 50,          -- tu chinh: nuoi moi cay toi da tung nay % tam nhin
    autoSave = 5,           -- tu chinh: de danh mua hat toi da tung nay % tam nhin
    autoWait = 25,          -- tu chinh: nhin de mua nang cap toi da tung nay % tam nhin
    saveMin = 3,            -- chiu de danh toi da tung nay phut thu nhap de mua hat tot hon, thay vi tieu ngay vao hat re
    upgradePct = 50,        -- nang cap / mo rong khi gia khong qua tung nay % so xu dang co
    keepRarity = 6,         -- tu do hiem nay thi luon giu, bang nguong cua chinh game (Config.lua:160)
    weatherMin = 10,        -- nguong cho "Cho thoi tiet"
    eggKind = "auto",       -- "auto" = trung dat nhat vua tui, va chi khi con co hoi ra pet tot hon pet dang deo
    eggPct = 50,            -- trung khong duoc dat hon tung nay % so xu
    eggHoles = 1,
    eggLuck = 5000,         -- may man trung len toi da chi mat 1 gio (6 phut neu tuoi 10x): dang cho
    petSellMax = 1,         -- ban pet tu do hiem nay tro xuong
    wildMin = 2,            -- bo qua su kien bai co co trai he so thap hon muc nay (2 = lam het)
    waterDist = 11,         -- do duoc: 11 studs con tuoi, 14 thi thoi (xo cap 2, tam 12)
    delay = 0.12,           -- nghi giua hai lenh
    tick = 0.25,
}
for k, v in pairs(genv.PASH_CONFIG or {}) do
    if Cfg[k] ~= nil then
        Cfg[k] = v
    end
end

-- Cong tac. farm la cong tac tong; cac viec con chi chay khi farm bat.
local ON = {
    farm = false,
    auto = true,            -- hub tu chinh horizonMin, maxGrowMin, saveMin va tu de danh cho nang cap (Plan.tune)
    buy = true, pull = true, water = true, equip = true, upgrade = true, sell = true,
    useBag = false,         -- hat Lucky / Gen la do hiem cua nguoi dung: khong tu dung khi chua cho phep
    gen = false,            -- trong hat Gen: hat tot nuoi nhu hat mua, hat re trong roi nho ngay cho sach tui
    sellBag = false,        -- ban ca tui la mat do: mac dinh tat
    weather = false,
    egg = false, sellPet = false,
    wild = true,            -- da chay that 29/12: Gale, Fireflies, Sunflare, Frost; cac loai khac chua gap
    feed = false,           -- cho an la mat trai, ma trai la do hiem: nguoi dung tu bat
    rewards = true, potion = false, zeph = false,
    antiAfk = true,
}

---------------------------------------------------------------------
-- 2. DICH VU, LOG
---------------------------------------------------------------------
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local LP = Players.LocalPlayer
local SELL_POS = Vector3.new(-203, 3, 22)       -- Layout.lua:154
local SEEDS_POS = Vector3.new(-203, 3, -22)

local S = {
    status = "chờ", events = {}, pulls = 0, sold = 0, soldCash = 0, kept = 0, hatched = 0, fed = 0, wildText = "Chưa gặp sự kiện nào",
    startedAt = os.clock(), best = nil, plan = nil, needEquip = false,
    goals = HUB.goals or {},    -- goals[ho] = { t0, e }: do lon da chot luc trong, giu qua lan inject sau
}

HUB.goals = S.goals

local function log(...)
    local parts = table.pack(...)
    for i = 1, parts.n do
        parts[i] = tostring(parts[i])
    end
    local line = table.concat(parts, " ", 1, parts.n)
    print("[PullASeed] " .. line)
    table.insert(S.events, os.date("%H:%M:%S") .. " " .. line)
    while #S.events > 8 do
        table.remove(S.events, 1)
    end
end

-- require module cua game co the ha quyen cua luong; lay lai truoc khi dung UI (BloxFruits, bai hoc 27/12).
local okIdent, IDENT = pcall(function() return getthreadidentity() end)
local function regain()
    if okIdent and IDENT then
        pcall(function() setthreadidentity(IDENT) end)
    end
end

-- Sai game thi bao ngay roi dung, khong cho 20 giay roi moi loi. Khac PlaceId ma van co remote thi van chay
-- (game co the mo them place).
if game.PlaceId ~= 102393510184784 and not RS:FindFirstChild("PlantASeedNet") then
    local text = "Script này chỉ dùng cho game Pull a Seed."
    warn("[PullASeed] " .. text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", { Title = "Pull a Seed", Text = text, Duration = 8 })
    end)
    return
end
local net = RS:WaitForChild("PlantASeedNet", 20)
local actRemote = net and net:WaitForChild("Act", 20)
local okMod, Mod = pcall(function()
    local shared = RS:WaitForChild("PlantASeed", 20)
    return {
        State = require(LP:WaitForChild("PlayerScripts"):WaitForChild("PlantASeedClient", 20):WaitForChild("State", 20)),
        Config = require(shared.Config),
        Formula = require(shared.Formula),
        EggKinds = require(shared.EggKinds),
        PetKinds = require(shared.PetKinds),
        SkyPlan = require(shared.SkyPlan),
        WildPlan = require(shared.WildPlan),
        Fruits = require(shared.Fruits),
    }
end)
regain()
if not actRemote or not okMod then
    warn("[PullASeed] Khong nap duoc module cua game: " .. tostring(Mod))
    return
end
local State, Config, Formula = Mod.State, Mod.Config, Mod.Formula
local EggKinds, PetKinds, SkyPlan = Mod.EggKinds, Mod.PetKinds, Mod.SkyPlan
local WildPlan, Fruits = Mod.WildPlan, Mod.Fruits
do
    local t0 = os.clock()
    while not State.Data and os.clock() - t0 < 20 do
        task.wait(0.2)
    end
    if not State.Data then
        warn("[PullASeed] Game chua gui du lieu. Vao han trong game roi chay lai.")
        return
    end
end

-- World.Busy = true khi nguoi choi dang tu tay nho cay (PullView.lua:1683): luc do hub dung yen.
local okWorld, World = pcall(function()
    return require(LP.PlayerScripts.PlantASeedClient.World)
end)
regain()

---------------------------------------------------------------------
-- 3. TIEN ICH
---------------------------------------------------------------------
local U = {}

function U.hrp()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end
function U.hum()
    local c = LP.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    return h and h.Health > 0 and h or nil
end
function U.dist(pos)
    local r = U.hrp()
    return r and (r.Position - pos).Magnitude or math.huge
end
function U.tele(pos)
    local c = LP.Character
    if c and U.hum() then
        c:PivotTo(CFrame.new(pos))
        task.wait(0.35)     -- cho server nhan vi tri moi
    end
end

-- Goi Act, toi da 10 giay. Luon tra ve bang co ok va msg.
function U.act(...)
    local args, res = table.pack(...), nil
    task.spawn(function()
        local ok, r = pcall(function()
            return actRemote:InvokeServer(table.unpack(args, 1, args.n))
        end)
        if ok and type(r) == "table" then
            res = r
        else
            res = { ok = false, msg = "loi goi: " .. tostring(r) }
        end
    end)
    local t0 = os.clock()
    while not res and os.clock() - t0 < 10 do
        task.wait()
    end
    task.wait(Cfg.delay)
    return res or { ok = false, msg = "server khong tra loi" }
end

function U.tools()
    local all = {}
    for _, place in ipairs({ LP.Character or false, LP:FindFirstChild("Backpack") or false }) do
        if place then
            for _, t in ipairs(place:GetChildren()) do
                if t:IsA("Tool") then
                    table.insert(all, t)
                end
            end
        end
    end
    return all
end
function U.tool(test)
    for _, t in ipairs(U.tools()) do
        if test(t) then
            return t
        end
    end
    return nil
end
function U.waitTool(test, sec)
    local t0 = os.clock()
    repeat
        local t = U.tool(test)
        if t then
            return t
        end
        task.wait(0.1)
    until os.clock() - t0 > sec
    return nil
end

local SUFFIX = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx" }
function U.money(n)
    n = tonumber(n) or 0
    local i = 1
    while math.abs(n) >= 1000 and i < #SUFFIX do
        n, i = n / 1000, i + 1
    end
    return string.format(i == 1 and "%.0f%s" or "%.2f%s", n, SUFFIX[i])
end
function U.clock(sec)
    sec = math.max(0, math.floor(sec))
    if sec >= 3600 then
        return string.format("%dh%02dm", math.floor(sec / 3600), math.floor(sec % 3600 / 60))
    end
    return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end
function U.data()
    return State.Data
end
function U.coins()
    return State.Data.coins or 0
end

---------------------------------------------------------------------
-- 4. VUON
---------------------------------------------------------------------
local Garden = {}

function Garden.plot()
    local n = State.Data.plot
    local map = workspace:FindFirstChild("Map")
    local plots = map and map:FindFirstChild("Plots")
    return n and plots and plots:FindFirstChild("Plot" .. n)
end
function Garden.soil(i)
    local p = Garden.plot()
    local h = p and p:FindFirstChild("Holes") and p.Holes:FindFirstChild("Hole" .. i)
    return h and h:FindFirstChild("Soil")
end
-- Hang trong bang holes la false khi trong, la bang khi co cay (do duoc 28/12).
function Garden.plant(i)
    local h = State.Data.holes and State.Data.holes[i]
    return type(h) == "table" and h or nil
end
function Garden.egg(i)
    local e = State.Data.pets and State.Data.pets.eggHoles
    local h = e and e[i]
    return type(h) == "table" and h or nil
end
function Garden.empty()
    local list = {}
    for i = 1, State.Data.holesUnlocked or 0 do
        if not Garden.plant(i) and not Garden.egg(i) and Garden.soil(i) then
            table.insert(list, i)
        end
    end
    return list
end
-- Cay hub duoc phep nho: moi cay tru cay Gen nguoi dung tu trong.
function Garden.mine(h, i)
    local set = S.goals[i]
    return not h.heir or ON.useBag or (set ~= nil and set.gen == true and set.t0 == h.t0)
end
-- Cac ho hub duoc dung de trong hat: tru trung va cay Gen dang giu.
function Garden.farmable()
    local list = {}
    for i = 1, State.Data.holesUnlocked or 0 do
        local h = Garden.plant(i)
        if not Garden.egg(i) and not (h and not Garden.mine(h, i)) then
            table.insert(list, i)
        end
    end
    return list
end
function Garden.elapsed(h)
    return Formula.Elapsed(h, State.Now(), State.Data.growMult or 1)
end
function Garden.near(i)
    local soil = Garden.soil(i)
    if soil then
        U.tele(soil.Position + Vector3.new(6, 4, 0))
    end
end
-- Lenh can dung trong vuon. O xa server tra "Go to your garden..." (do duoc): khi do tele lai roi goi lai.
function Garden.act(i, ...)
    local soil = Garden.soil(i)
    if not soil then
        return { ok = false, msg = "khong thay ho " .. i }
    end
    if U.dist(soil.Position) > 60 then
        Garden.near(i)
    end
    local r = U.act(...)
    if not r.ok and string.find(string.lower(tostring(r.msg)), "garden", 1, true) then
        Garden.near(i)
        r = U.act(...)
    end
    return r
end

-- Thu nhap / giay cua o vuon kem nhat; 0 neu con o trong.
function Garden.worstBed()
    local worst = nil
    for i = 1, State.Data.bedsUnlocked or 0 do
        local b = State.Data.beds and State.Data.beds[i]
        if type(b) ~= "table" then
            return 0
        end
        local r = tonumber(b.rate) or 0
        if not worst or r < worst then
            worst = r
        end
    end
    return worst or 0
end
function Garden.income()
    local sum = 0
    for _, b in pairs(State.Data.beds or {}) do
        if type(b) == "table" then
            sum = sum + (tonumber(b.rate) or 0)
        end
    end
    return sum
end

---------------------------------------------------------------------
-- 5. TINH LOI -- dung dung cong thuc cua game (Formula.lua)
---------------------------------------------------------------------
local Plan = {}
-- Thong so dang dung: so hub tu tinh khi bat tu chinh, neu khong thi so tren thanh keo.
function Plan.knob(key)
    local tuned = ON.auto and S.auto
    return tuned and tuned[key] or Cfg[key]
end
local GROW = {}
do
    local e = 15
    while e < 400000 do
        table.insert(GROW, e)
        e = e * 1.5
    end
end

function Plan.boosts()
    local d = State.Data                                        -- UI_Panels_Odds.lua:152-159
    return {
        passLuck = d.passes ~= nil and d.passes.LuckyGloves == true,
        serverLuck = State.Now() < (d.serverLuckUntil or 0),
        potionLuck = d.potions ~= nil and State.Now() < (d.potions.Luck or 0),
        petLuck = d.pets and d.pets.bonus and d.pets.bonus.PullLuck,
    }
end

-- Moi kieu cay = do hiem x kich co x bien the. He so tien va thu nhap cua tung kieu khong doi, chi xac suat doi.
local KINDS = {}
do
    -- Trung binh cua x^1.5 voi x deu trong Config.KgJitter {0.75, 1.35} (Formula.lua:1004-1006, 1057)
    local JITTER = 1.087
    for r, rarity in ipairs(Config.Rarities) do
        for s, size in ipairs(Config.Sizes) do
            for v, var in ipairs(Config.Variants) do
                local value = rarity.Mult * (size.KgMult ^ Config.ValueKgPow) * JITTER * var.Mult
                table.insert(KINDS, { r = r, s = s, v = v, value = value, rate = value * rarity.Income / 3600 })
            end
        end
    end
    table.sort(KINDS, function(a, b) return a.rate > b.rate end)
end

-- Xu moi giay tang them cho vuon neu trong ctx.H giay toi chi trong hat `tier` va nho o do lon `e`.
-- Vuon chi co ctx.slots o, nen chi nhung cay TOT NHAT trong N lan nho moi them thu nhap. Ban 1.0 tinh nhu moi
-- lan nho deu duoc mot o, thanh ra thich nho that nhieu cay re (CLAUDE.md A3).
function Plan.gain(tier, e, price, ctx)
    local layer = Formula.SeedLayer(tier)
    local bv = Config.BiomeValue[layer]
    if not bv then
        return -math.huge, 0
    end
    local n = ctx.holes * ctx.H / (e / ctx.speed + 3)       -- 3 giay cho cac lenh cua mot vong
    if price > 0 then
        n = math.min(n, ctx.money / price)
    end
    local luck = Config.Seeds[tier].Lucky and Config.Luck.Max or Formula.GrowLuck(layer, e)
    local power = Formula.RollLuck(luck, ctx.boosts)
    local rar = Formula.Chances(Config.Rarities, power)
    local siz = Formula.Chances(Config.Sizes, power)
    local var = Formula.Chances(Config.Variants, power)

    -- Quet tu kieu xin nhat xuong: `count` = so cay ky vong tot hon muc x. Tong thu nhap cua vuon = dien tich duoi
    -- min(slots, count(x)). Kieu qua hiem (ky vong duoi ctx.risk cay) thi khong tinh: khong dat cuoc vao trung so.
    local income, chance, value, bed, level = 0, 0, 0, 1, nil
    local function step(x)
        if level then
            local hits = n * chance
            local count = math.min(ctx.slots, (hits >= ctx.risk and hits or 0) + bed - 1)
            income = income + (level - x) * count
        end
        level = x
    end
    for _, k in ipairs(KINDS) do
        local rate = bv * k.rate
        while ctx.beds[bed] and ctx.beds[bed] > rate do
            step(ctx.beds[bed])
            bed = bed + 1
        end
        step(rate)
        local p = rar[k.r] * siz[k.s] * var[k.v]
        chance = chance + p
        value = value + p * bv * k.value
    end
    while ctx.beds[bed] do
        step(ctx.beds[bed])
        bed = bed + 1
    end
    step(0)
    -- Muc tieu la xu MOI GIAY cua vuon (nguoi dung chot 28/12). Tien ban cay chi de phan dinh khi vuon khong hon duoc:
    -- luc do gia hat moi tinh vao. Con gia hat da bi chan boi ctx.money o tren.
    local more = ON.equip and math.max(0, income - ctx.income) or 0
    return more + n * (value - price) * 1e-9, more
end
-- Toc do lon trung binh moi ho khi hub cam xo di tuoi.
function Plan.speed(more)
    more = more or {}
    local d = State.Data
    local base = d.growMult or 1
    if d.passes and d.passes.Sprinkler then
        return base * Config.Water.Mult
    end
    if not ON.water then
        return base
    end
    local lv = math.min((d.bucket or 0) + 1 + (more.bucket or 0), #Config.Bucket.Speed)
    local holes = math.max(1, (d.holesUnlocked or 1) + (more.holes or 0))
    local share = math.min(1, Config.Bucket.Plants[lv] / holes)
    return base * (1 + (Config.Bucket.Speed[lv] - 1) * share)
end

function Plan.price(tier)
    local seed = Config.Seeds[tier]
    local price = Config.SeedPrices[tier]
    if not seed or not price or seed.Lucky or not Config.OnSale(seed, State.Now()) then
        return nil
    end
    return price
end

-- Thu moi cap (hat, do lon luc nho) mua duoc bang so xu dang co, chon cap loi nhat trong horizonMin toi.
-- opt: horizonMin, maxGrowMin, saveMin; spend = tien se tieu truoc vao nang cap; bucket / holes / beds = so cap, ho, o them.
function Plan.compute(opt)
    opt = opt or {}
    local d = State.Data
    local ctx = { H = (opt.horizonMin or Plan.knob("horizonMin")) * 60, speed = Plan.speed(opt), boosts = Plan.boosts(), income = 0, beds = {},
        slots = (d.bedsUnlocked or 4) + (opt.beds or 0), holes = math.max(1, #Garden.farmable() + (opt.holes or 0)) }
    local growSec = (opt.maxGrowMin or Plan.knob("maxGrowMin")) * 60
    for _, b in pairs(d.beds or {}) do
        if type(b) == "table" then
            table.insert(ctx.beds, tonumber(b.rate) or 0)
            ctx.income = ctx.income + (tonumber(b.rate) or 0)
        end
    end
    table.sort(ctx.beds, function(a, b) return a > b end)
    local coins = U.coins() - (opt.spend or 0)
    ctx.money = math.max(0, coins + ctx.income * ctx.H) * Cfg.budgetPct / 100

    -- Hat chua du tien nhung de danh vai phut la mua duoc thi van tinh. Log 28/12 23:00: vuon ra 1.29M/giay ma hub
    -- tieu sach vao hat vua tien, 130 cay nho ra khong cay nao hon vuon.
    local reach = math.min(ctx.money, coins + ctx.income * (opt.saveMin or Plan.knob("saveMin")) * 60)
    local best, target, options
    -- Vuon da xin thi kho co cay nao ky vong hon: ha dan muc chac chan toi khi con thay duong tang.
    for _, risk in ipairs({ 0.3, 0.1, 0.03 }) do
        ctx.risk, best, target, options = risk, nil, {}, {}
        for tier = 1, #Config.Seeds do
            local price = Plan.price(tier)
            local top = nil
            for _, e in ipairs(GROW) do
                if e == GROW[1] or e / ctx.speed <= growSec then
                    local gain, more = Plan.gain(tier, e, price or 0, ctx)
                    if not top or gain > top.gain then
                        top = { tier = tier, e = e, gain = gain, more = more, price = price }
                    end
                end
            end
            target[tier] = top and top.e or 15
            if top and price then
                table.insert(options, top)
                if (price <= reach or tier == 1) and (not best or top.gain > best.gain) then
                    best = top
                end
            end
        end
        if best and best.more > 0 then
            break
        end
    end
    table.sort(options, function(a, b) return a.gain > b.gain end)
    return { best = best, target = target, speed = ctx.speed, options = options, reach = reach, at = os.clock() }
end
-- Gia theo so hang hien co: moi hang 2 o (Config.lua:540-541, Pens.lua:75).
function Plan.upgrades()
    local d = State.Data
    return {
        { name = "mo them ho", price = Config.SeedPenPrices[math.floor((d.holesUnlocked or 4) / 2) + 1], act = "GrowPen", side = "Seeds", holes = 2 },
        { name = "nang xo nuoc", price = Config.Bucket.Prices[(d.bucket or 0) + 1], act = "UpgradeBucket", bucket = 1 },
        { name = "mo them o vuon", price = Config.KeepPenPrices[math.floor((d.bedsUnlocked or 4) / 2) + 1], act = "GrowPen", side = "Keep", beds = 2 },
    }
end

-- TU CHINH. Voi moi tam nhin H phut, tinh vuon se len bao nhieu; chon H cho toc do tang truong moi phut cao nhat:
-- log(1 + tang / thu nhap) / H. Vuon ngheo tu ra H ngan, vuon giau tu ra H dai, khong can moc cung theo so xu.
function Plan.tune()
    local income = math.max(1, Garden.income())
    local now, best = S.auto, nil
    for _, H in ipairs({ 30, 60, 120, 240 }) do
        local try = { horizonMin = H, maxGrowMin = H * Cfg.autoGrow / 100, saveMin = H * Cfg.autoSave / 100 }
        local plan = Plan.compute(try)
        try.more = plan.best and plan.best.more or 0
        try.rate = math.log(1 + try.more / income) / H
        if now and now.horizonMin == H then
            try.rate = try.rate * 1.1       -- khong nhay qua lai giua hai muc gan bang nhau
        end
        if not best or try.rate >= best.rate then     -- deu bang 0 (vuon qua xin) thi nhin xa nhat
            best = try
        end
        task.wait()                         -- chia nho de khong lam giat game
    end
    -- Nhin mua hat de danh cho nang cap neu tru ca tien lan thoi gian cho ma van loi hon.
    local gainAt = best.more * 1.1
    for _, u in ipairs(Plan.upgrades()) do
        local wait = u.price and math.max(0, u.price - U.coins()) / income / 60 or math.huge
        if wait <= best.horizonMin * Cfg.autoWait / 100 then
            local plan = Plan.compute({ horizonMin = best.horizonMin - wait, maxGrowMin = best.maxGrowMin, saveMin = best.saveMin,
                spend = u.price - income * wait * 60, bucket = u.bucket, holes = u.holes, beds = u.beds })
            local more = plan.best and plan.best.more or 0
            if more > gainAt then
                gainAt, best.up, best.upPrice = more, u.name, u.price
            end
            task.wait()
        end
    end
    S.auto, S.plan = best, nil
end
-- Dang de danh cho nang cap thi khong mua mon nay (mon re hon 2% thi khong dang ke).
function Plan.holding(price)
    local a = ON.auto and ON.upgrade and S.auto
    return a and a.up ~= nil and price > a.upPrice * 0.02 and U.coins() - price < a.upPrice
end
function Plan.get()
    if not S.plan or os.clock() - S.plan.at > 15 then
        S.plan = Plan.compute()
    end
    return S.plan
end

function Plan.seed()
    if Cfg.seed ~= "auto" then
        return Formula.SeedIndex(Cfg.seed)
    end
    local best = Plan.get().best
    return best and best.tier or 1
end

function Plan.weatherMult()
    local key = workspace:GetAttribute("Weather")
    for _, w in ipairs(Config.Weathers) do
        if w.Key == key and State.Now() < (workspace:GetAttribute("WeatherEnds") or 0) then
            local m = Formula.MutByKey[w.Mutation]
            return m and m.Mult or 1, w.Name
        end
    end
    return 1, "trời quang"
end

-- Tra ve: da den luc nho chua, con bao nhieu giay lon nua (chua chia cho toc do tuoi).
function Plan.due(h, i)
    local seed = Config.Seeds[h.tier]
    if not seed then
        return false, math.huge
    end
    local e = Garden.elapsed(h)
    local goal = seed.Ready
    if not seed.Lucky then
        if Cfg.pullMode == "luck" then
            goal = math.max(goal, Formula.LuckTime(Formula.HoleLayer(h), Cfg.pullLuck))
        elseif Cfg.pullMode == "smart" then
            -- Cay hub trong thi theo muc da chot luc trong: ke hoach doi theo so xu, doi theo no la nho non.
            local set = S.goals[i]
            goal = math.max(goal, set and set.t0 == h.t0 and set.e or Plan.get().target[h.tier] or goal)
            -- Thoi tiet dang manh thi nho som neu loi hon: 25% dinh dot bien x mult (Config.lua:82), con gia tri cay
            -- tang xap xi do lon ^ 1.6 (uoc luong tu Plan.gain).
            local mult = Plan.weatherMult()
            if mult >= 10 and e > 60 and (e / goal) ^ 1.6 * (1 + 0.25 * (mult - 1)) >= 1.2 then
                return true, 0
            end
        end
    end
    goal = goal + 1         -- dong ho client nhanh hon server mot chut: "Not ready yet" lap lai trong log 28/12
    return e >= goal, math.max(0, goal - e)
end

---------------------------------------------------------------------
-- 6. CAC VIEC -- moi ham tra true neu vua lam gi do
---------------------------------------------------------------------
local Do = {}
local again = {}        -- viec bi tu choi thi nghi mot luc moi thu lai: again[ten] = os.clock() duoc thu lai

local function ready(key)
    return os.clock() >= (again[key] or 0)
end
local function rest(key, sec)
    again[key] = os.clock() + sec
end

-- 6.1 Nho roi giu / ban ------------------------------------------------
function Do.resolve(rec)
    local r = U.act("Offer", rec.uid)
    local offer = r.ok and r.offer
    if not offer then
        log("khong lay duoc gia cay", rec.uid, r.msg)
        return
    end
    local keep = not ON.sell or (tonumber(rec.rarity) or 7) >= Cfg.keepRarity
    if not keep and ON.equip then
        keep = not offer.full or (tonumber(offer.rate) or 0) > Garden.worstBed()
    end
    local c = U.act("Choose", rec.uid, keep and "keep" or "sell")
    if not c.ok then
        log("Choose bi tu choi:", c.msg)
        return
    end
    local rarity = Config.Rarities[rec.rarity]
    local text = string.format("%s %s (%s)", rarity and rarity.Name or "?", tostring(rec.sp), U.money(offer.value))
    if keep then
        S.kept = S.kept + 1
        if offer.full then
            S.needEquip = true
        end
        log("giu", text)
    else
        S.sold = S.sold + 1
        S.soldCash = S.soldCash + (tonumber(c.total) or 0)
    end
    if not S.best or (tonumber(offer.value) or 0) > S.best.value then
        S.best = { value = tonumber(offer.value) or 0, text = text }
    end
end

-- Ho i nho duoc ngay bay gio khong.
function Do.canPull(i)
    if not ON.pull or (ON.weather and Plan.weatherMult() < Cfg.weatherMin) then
        return false
    end
    local h = Garden.plant(i)
    -- Cay trong tu hat Gen (heir) la do nguoi dung nuoi lau: chi nho khi cho dung hat trong tui.
    return h ~= nil and Garden.mine(h, i) and ready("pull" .. i) and (Plan.due(h, i)) or false
end

function Do.pull()
    for i = 1, State.Data.holesUnlocked or 0 do
        if Do.canPull(i) then
            S.status = "nhổ hố " .. i
            local r = Garden.act(i, "PullStart", i)
            if r.ok then
                r = U.act("Harvest", i)
                if not r.ok then
                    U.act("PullCancel")
                end
            end
            if r.ok and r.rec then
                S.pulls = S.pulls + 1
                task.spawn(U.act, "PullSeen")
                Do.resolve(r.rec)
            else
                -- Log that 28/12: PullStart khong co tra loi, sau do server bao "One harvest at a time" cho moi ho.
                -- Huy lan nho dang treo roi moi thu lai.
                log("nho ho", i, "bi tu choi:", r.msg)
                U.act("PullCancel")
                rest("pull" .. i, 3)
            end
            return true
        end
    end
    return false
end

-- 6.2 Trong ------------------------------------------------------------
local function isPlain(t, tier)
    return t:GetAttribute("SeedRef") ~= nil and t:GetAttribute("Tier") == tier and t:GetAttribute("Heir") ~= true
end

-- Hat Gen: game tang moi khi ban cay tu Rare tro len (Config.lua:149), khong co lenh ban hat.
-- Tra ve: tong so, danh sach hat tot (xin nhat truoc), danh sach hat re. Hat o giua va hat co gene thi de yen.
function Do.gens()
    local tier = Plan.seed()
    local floor = tier and Config.BiomeValue[Formula.SeedLayer(tier)] or 0
    local n, good, junk = 0, {}, {}
    for _, t in ipairs(U.tools()) do
        if t:GetAttribute("Heir") == true and t:GetAttribute("SeedRef") ~= nil then
            n = n + 1
            local muts = {}
            for key in string.gmatch(tostring(t:GetAttribute("Muts") or ""), "[^,]+") do
                table.insert(muts, key)
            end
            -- Moi dot bien co 50% duoc ke thua (Config.InheritChance); moi doi Gen them 20% thu nhap.
            local gen = tonumber(t:GetAttribute("Gen")) or 1
            local worth = (Config.BiomeValue[Formula.SeedLayer(t:GetAttribute("Tier") or 1)] or 0)
                * (1 + (Config.InheritChance or 0.5) * (Formula.MutMult(muts) - 1)) * (1 + (Config.HeirloomGenIncome or 0.2) * gen)
            local genes = tostring(t:GetAttribute("Traits") or "")
            if worth >= floor then
                table.insert(good, { tool = t, worth = worth })
            elseif worth < floor * 0.5 and gen <= 1 and genes == "" then
                table.insert(junk, { tool = t, worth = worth })
            end
        end
    end
    table.sort(good, function(a, b) return a.worth > b.worth end)
    return n, good, junk
end
-- Hat Gen nen trong luc nay, va co phai hat re khong. Hat re chi chiem mot ho mot luc.
function Do.pickGen()
    local _, good, junk = Do.gens()
    if good[1] then
        return good[1].tool, false
    end
    for i = 1, State.Data.holesUnlocked or 0 do
        local h, set = Garden.plant(i), S.goals[i]
        if h and set and set.junk and set.t0 == h.t0 then
            return nil, false
        end
    end
    return junk[1] and junk[1].tool or nil, true
end

function Do.plant()
    if not ready("plant") then
        return false
    end
    local free = Garden.empty()
    if #free == 0 then
        return false
    end
    -- Chua cho cho trung truoc khi trong hat.
    if ON.egg then
        local eggs = 0
        for i = 1, State.Data.holesUnlocked or 0 do
            if Garden.egg(i) then
                eggs = eggs + 1
            end
        end
        if eggs < Cfg.eggHoles and Do.plantEgg(free[1]) then
            return true
        end
    end
    local i = free[1]
    local seed, isJunk = ON.useBag and U.tool(function(t) return t:GetAttribute("SeedRef") ~= nil end) or nil, false
    if not seed and ON.gen then
        seed, isJunk = Do.pickGen()
    end
    if not seed and not ON.buy then
        return false
    end
    local isGen = seed ~= nil and seed:GetAttribute("Heir") == true
    if not seed then
        local tier = Plan.seed()
        local price = tier and Plan.price(tier)
        if not tier or not price then
            S.status = "hạt đã chọn không bán"
            rest("plant", 10)
            return false
        end
        local function match(t)
            return isPlain(t, tier)
        end
        seed = U.tool(match)
        if not seed then
            if Plan.holding(price) then
                S.status = string.format("để dành nâng cấp (%s)", U.money(S.auto.upPrice))
                rest("plant", 3)
                return false
            end
            if U.coins() < price then
                S.status = string.format("để dành mua %s (%s)", Config.Seeds[tier].Name, U.money(price))
                rest("plant", 3)
                return false
            end
            S.status = "mua hạt " .. Config.Seeds[tier].Name
            local r = U.act("BuySeed", Config.Seeds[tier].Key, 1)
            if not r.ok then
                log("mua hat bi tu choi:", r.msg)
                rest("plant", 5)
                return false
            end
            seed = U.waitTool(match, 3)
        end
    end
    if not seed then
        log("mua roi ma khong thay hat trong tui")
        rest("plant", 5)
        return false
    end
    S.status = "trồng hố " .. i
    local r = Garden.act(i, "Plant", i, seed:GetAttribute("SeedRef"))
    if not r.ok then
        log("trong ho", i, "bi tu choi:", r.msg)
        rest("plant", 3)
        return false
    end
    -- Doi du lieu ve de vong sau khong trong de len dung ho nay.
    local t0 = os.clock()
    while not Garden.plant(i) and os.clock() - t0 < 2 do
        task.wait()
    end
    local h = Garden.plant(i)
    if h then
        S.goals[i] = { t0 = h.t0, e = isJunk and 15 or Plan.get().target[h.tier] or 15, gen = isGen, junk = isJunk }
    end
    return true
end

-- 6.3 Trung, pet ---------------------------------------------------------
-- Loai trung nen mua luc nay; nil va ly do neu khong nen.
function Do.pickEgg()
    if Cfg.eggKind ~= "auto" then
        return EggKinds.ById[Cfg.eggKind], "do bạn chọn"
    end
    local kind, nextUp = nil, nil
    for _, e in ipairs(EggKinds.List) do
        if e.Price and Config.OnSale(e, State.Now()) then
            if e.Price <= U.coins() * Cfg.eggPct / 100 then
                if not kind or e.Price > kind.Price then
                    kind = e
                end
            elseif not nextUp or e.Price < nextUp.Price then
                nextUp = e
            end
        end
    end
    local wait = nextUp and string.format(", %s cần có %s xu", nextUp.Name, U.money(nextUp.Price * 100 / Cfg.eggPct)) or ""
    if not kind then
        return nil, "Chưa đủ xu" .. wait
    end
    -- Pet dang deo kem nhat (theo do hiem) va gia trung cua no.
    local pets = State.Data.pets or {}
    local byUid, worn, low = {}, 0, nil
    for _, p in pairs(pets.list or {}) do
        byUid[p.uid] = PetKinds.ById[p.id]
    end
    for _, uid in pairs(pets.on or {}) do
        local def = byUid[uid]
        if def then
            worn = worn + 1
            if not low or def.Rarity < low.Rarity then
                low = def
            end
        end
    end
    local lowEgg = low and EggKinds.ById[low.Egg]
    if worn < (pets.slots or 3) or not low or (lowEgg and lowEgg.Price or 0) < kind.Price then
        return kind, "Còn chỗ cho pet tốt hơn"
    end
    local odds, better = PetKinds.Chances(kind.Id, Cfg.eggLuck, 1).pets, 0
    for k, entry in ipairs(PetKinds.RollList(kind.Id)) do
        if entry.Def.Rarity > low.Rarity then
            better = better + (odds[k] or 0)
        end
    end
    if better < 0.05 then
        return nil, string.format("%s chỉ còn %.1f%% ra pet hơn%s", kind.Name, better * 100, wait)
    end
    return kind, string.format("%.0f%% ra pet hơn%s", better * 100, wait)
end

function Do.plantEgg(i)
    if not ready("egg") or #(State.Data.pets and State.Data.pets.list or {}) >= 195 then
        return false        -- PetKinds.MaxOwned = 200
    end
    local kind = Do.pickEgg()
    if not kind then
        return false
    end
    local function match(t)
        return t:GetAttribute("EggKind") == kind.Id
    end
    local tool = U.tool(match)
    if not tool then
        if not kind.Price or U.coins() < kind.Price or Plan.holding(kind.Price) then
            return false
        end
        local r = U.act("BuyEgg", kind.Id)
        if not r.ok then
            log("mua trung bi tu choi:", r.msg)
            rest("egg", 30)
            return false
        end
        tool = U.waitTool(match, 3)
    end
    if not tool then
        rest("egg", 10)
        return false
    end
    S.status = "đặt trứng hố " .. i
    local r = Garden.act(i, "PlantEgg", i, kind.Id)
    if not r.ok then
        log("dat trung bi tu choi:", r.msg)
        rest("egg", 10)
        return false
    end
    local t0 = os.clock()
    while not Garden.egg(i) and os.clock() - t0 < 2 do
        task.wait()
    end
    return true
end

function Do.hatch()
    for i = 1, State.Data.holesUnlocked or 0 do
        local h = Garden.egg(i)
        local kind = h and EggKinds.ById[h.kind]
        if kind and ready("hatch" .. i) then
            local e = Garden.elapsed(h)
            if e >= kind.Ready and (kind.Lucky or EggKinds.Luck(h.kind, e) >= Cfg.eggLuck) then
                S.status = "ấp trứng hố " .. i
                local r = Garden.act(i, "Hatch", i)
                if r.ok then
                    S.hatched = S.hatched + 1
                    log("no pet:", type(r.pet) == "table" and tostring(r.pet.id) or "?")
                    U.act("EquipBestPets")
                    if ON.sellPet then
                        Do.sellPets()
                    end
                else
                    log("ap trung bi tu choi:", r.msg)
                    rest("hatch" .. i, 10)
                end
                return true
            end
        end
    end
    return false
end

function Do.sellPets()
    local pets = State.Data.pets
    local worn, uids = {}, {}
    for _, uid in pairs(pets and pets.on or {}) do
        worn[uid] = true
    end
    for _, p in pairs(pets and pets.list or {}) do
        local def = PetKinds.ById[p.id]
        if def and not worn[p.uid] and not p.locked and def.Rarity <= Cfg.petSellMax and (tonumber(p.variant) or 1) <= 1 then
            table.insert(uids, p.uid)
        end
    end
    if #uids > 0 then
        local r = U.act("SellPets", uids)
        log("ban", #uids, "pet:", r.ok and "xong" or r.msg)
    end
end

-- 6.4 Vuon, nang cap, ban tui --------------------------------------------
function Do.equip()
    if not S.needEquip or not ready("equip") then
        return false
    end
    rest("equip", 20)
    local view = U.act("EquipBest")
    if view.ok and (tonumber(view.gain) or 0) <= 0 then
        S.needEquip = false
        return true
    end
    S.status = "xếp lại vườn"
    local r = Garden.act(1, "EquipBest", "apply")
    if r.ok then
        S.needEquip = false
        log("xep lai vuon: +" .. U.money(view.gain) .. "/giay")
    else
        log("xep vuon bi tu choi:", r.msg)
    end
    return true
end

function Do.upgrade()
    if not ready("upgrade") then
        return false
    end
    rest("upgrade", 5)
    local auto = ON.auto and S.auto
    for _, u in ipairs(Plan.upgrades()) do
        local price, name = u.price, u.name
        local most = auto and auto.up == name and U.coins() or U.coins() * Cfg.upgradePct / 100
        if price and price <= most and ready(name) then
            S.status = name
            local r = Garden.act(1, u.act, u.side)
            log(name, "gia", U.money(price) .. ":", r.ok and "xong" or r.msg)
            rest(name, r.ok and 3 or 60)
            if auto and auto.up == name then
                auto.up = nil
            end
            S.plan = nil
            return true
        end
    end
    return false
end

function Do.sellBag()
    if not ready("sellBag") or (State.Data.sellAllValue or 0) <= 0 then
        return false
    end
    rest("sellBag", 60)
    S.status = "bán túi"
    local r = U.act("Sell", "all")
    if not r.ok and r.msg ~= "Nothing to sell" then     -- chua do: co the phai dung canh quay
        U.tele(SELL_POS)
        r = U.act("Sell", "all")
    end
    log("ban tui:", r.ok and ("+" .. U.money(r.total)) or r.msg)
    return true
end

-- 6.5 Zeph (CHUA DO trong game) --------------------------------------------
local ZEPH = { "Pull5", "Plant5", "Sell3", "Water2", "Luck150", "Pull10", "Pull20", "SellPlant", "Luck600",
    "Rare2", "Big3", "Kinds6", "Rare4", "Epic1", "Mutated1" }
function Do.zeph()
    if not ready("zeph") then
        return false
    end
    rest("zeph", 10)
    local _, from, to = SkyPlan.Read(workspace:GetAttribute("PAS_Sky"))
    local now = workspace:GetServerTimeNow()
    if not from or now < from + SkyPlan.Fly or now > to then
        return false
    end
    local sky = State.Data.sky or {}
    if not sky.done and sky.q then
        return false        -- dang lam do nhiem vu
    end
    S.status = "gặp Zeph"
    U.tele(SkyPlan.Stand + Vector3.new(0, 3, 0))
    local talk = U.act("SkyTalk")
    if sky.done then
        local r = U.act("SkyClaim")
        log("Zeph tra thuong:", r.ok and "xong" or r.msg)
        rest("zeph", r.ok and 3 or 60)
        return true
    end
    local offers = {}
    for _, key in pairs(talk.offers or {}) do
        offers[key] = true
    end
    for _, key in ipairs(ZEPH) do
        if offers[key] then
            local r = U.act("SkyTake", key)
            log("nhan nhiem vu Zeph", key .. ":", r.ok and "xong" or r.msg)
            return true
        end
    end
    log("Zeph khong co nhiem vu hub lam duoc:", talk.msg)
    rest("zeph", 120)
    return true
end

-- So cay dang duoc tuoi that: server ghi wu = tuoi toi luc nao (World.lua:375).
function Garden.wet()
    local n = 0
    for i = 1, State.Data.holesUnlocked or 0 do
        local h = Garden.plant(i) or Garden.egg(i)
        if h and State.Now() < (tonumber(h.wu) or 0) then
            n = n + 1
        end
    end
    return n
end
-- 6.6 Tuoi: cam xo dung giua cac cay con can lon -----------------------------
function Do.water()
    local d = State.Data
    if d.passes and d.passes.Sprinkler then
        return false
    end
    local lv = math.min((d.bucket or 0) + 1, #Config.Bucket.Plants)
    local range = math.max(Cfg.waterDist, Config.Bucket.Range[lv] - 1)
    local need, spots = {}, {}
    for i = 1, d.holesUnlocked or 0 do
        local soil, left = Garden.soil(i), nil
        if soil then
            table.insert(spots, soil.Position)
        end
        local h, egg = Garden.plant(i), Garden.egg(i)
        if h then
            local due, sec = Plan.due(h, i)
            left = (not due or not Garden.mine(h, i)) and math.max(sec, 1) or nil
            if not Garden.mine(h, i) then
                left = 1e9      -- cay Gen: van tuoi neu ranh, sau cung
            end
        elseif egg and ON.egg and EggKinds.ById[egg.kind] then
            left = EggKinds.LuckTime(egg.kind, Cfg.eggLuck) - Garden.elapsed(egg)
            left = left > 0 and left or nil
        end
        if soil and left then
            table.insert(need, { pos = soil.Position, left = left })
        end
    end
    if #need == 0 then
        return false
    end
    -- Cho dung: canh tung cay va trung diem moi cap ho. Tam xo tinh rieng tung cap; ho cach nhau 18 studs nen 6 cay
    -- can dung giua khoi 2x3, goc xa 20.1 (Layout.lua:24-26). Uu tien phu duoc nhieu cay, roi toi cay sap xong.
    local best = nil
    local function try(pos)
        local n, soon = 0, math.huge
        for _, p in ipairs(need) do
            if ((p.pos - pos) * Vector3.new(1, 0, 1)).Magnitude <= range then
                n = n + (p.left < 1e9 and 1 or 0.01)
                soon = math.min(soon, p.left)
            end
        end
        n = math.min(n, Config.Bucket.Plants[lv])
        if not best or n > best.n or (n == best.n and soon < best.soon) then
            best = { pos = pos, n = n, soon = soon }
        end
    end
    for a = 1, #need do
        try(need[a].pos + Vector3.new(5, 0, 0))
    end
    for a = 1, #spots do
        for b = a + 1, #spots do
            try((spots[a] + spots[b]) * 0.5)
        end
    end
    if not best then
        return false
    end
    S.wetGoal = math.floor(best.n + 0.5)
    local stand = best.pos + Vector3.new(0, 3, 0)
    local root = U.hrp()
    if root and ((root.Position - stand) * Vector3.new(1, 0, 1)).Magnitude > 1 then
        U.tele(stand)
    end
    local bucket = U.tool(function(t) return t:GetAttribute("Bucket") ~= nil end)
    local hum = U.hum()
    if not bucket or not hum then
        S.status = "không thấy xô nước"
        return false
    end
    if bucket.Parent ~= LP.Character then
        hum:EquipTool(bucket)
    end
    S.status = string.format("tưới nước %d/%d cây", Garden.wet(), S.wetGoal)
    return false        -- khong tinh la "vua lam gi": vong lap van nghi binh thuong
end

-- 6.7 Trai dot bien ---------------------------------------------------------
-- Tool co attribute Fruit; so luong nam trong ten " x3" (UI_Panels_Inventory.lua:761).
function U.fruits()
    local n, list = 0, {}
    for _, t in ipairs(U.tools()) do
        local def = Fruits.ByKey[t:GetAttribute("Fruit") or ""]
        if def then
            n = n + (tonumber(string.match(t.Name, " x(%d+)$")) or 1)
            local mut = Formula.MutByKey[def.Key]
            table.insert(list, { tool = t, key = def.Key, name = def.Name, worth = def.Chance * ((mut and mut.Mult or 1) - 1) })
        end
    end
    table.sort(list, function(a, b) return a.worth > b.worth end)
    return n, list
end

-- Trai la do hiem: chi cho cay it nhat bang hat hub dang nham toi, khong phi vao cay re trong tam.
function Do.feed()
    if not ready("feed") then
        return false
    end
    rest("feed", 3)
    local _, list = U.fruits()
    local seed = #list > 0 and Plan.seed()
    if not seed then
        return false
    end
    local floor = Config.BiomeValue[Formula.SeedLayer(seed)] or 0
    for _, f in ipairs(list) do
        local best, top = nil, nil
        for i = 1, State.Data.holesUnlocked or 0 do
            local h = Garden.plant(i)
            local value = h and Config.BiomeValue[Formula.HoleLayer(h)] or 0
            if h and value >= floor and Garden.mine(h, i) and Fruits.Fits(h, f.key) and (not top or value > top) then
                best, top = i, value
            end
        end
        if best then
            S.status = "cho hố " .. best .. " ăn " .. f.name
            local had = #(Garden.plant(best).fruit or {})
            local r, held = Garden.act(best, "FeedFruit", best, f.key), ""
            local hum = U.hum()
            if not r.ok and hum and f.tool.Parent then     -- chua do server co doi cam trai tren tay khong
                hum:EquipTool(f.tool)
                task.wait(0.3)
                r, held = U.act("FeedFruit", best, f.key), " (cam tay)"
            end
            log("cho ho", best, "an", f.name .. held .. ":", r.ok and "xong" or r.msg)
            if not r.ok then
                rest("feed", 60)
                return true
            end
            S.fed = S.fed + 1
            local t0 = os.clock()
            while os.clock() - t0 < 2 do    -- doi du lieu ve de khong cho an lap
                local h = Garden.plant(best)
                if not h or #(h.fruit or {}) > had then
                    break
                end
                task.wait()
            end
            return true
        end
    end
    return false
end

-- 6.8 Su kien thoi tiet tren bai co (Wild) -- CHUA DO trong game ----------------
-- workspace.PAS_Wild = "thoi tiet;seed;mode;t;got", PAS_WildThings = cac vat tren bai (WildPlan.lua:72-126).
-- Client goc bo qua ket qua cua WildHit, nen tien do chi tin theo so `got`.
local Wild = { cur = nil, H = {} }

function Wild.now()
    return workspace:GetServerTimeNow()
end
function Wild.flat(a, b)
    return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end
function Wild.read()
    local key, seed, mode, _, got = WildPlan.Read(workspace:GetAttribute("PAS_Wild"))
    return key, seed, mode, got or 0
end
function Wild.on()
    local _, seed, mode, got = Wild.read()
    local cur = Wild.cur
    if not cur or seed ~= cur.seed or mode ~= "on" or not (alive() and ON.wild and ON.farm and U.hum() and U.hrp()) then
        return false
    end
    if got > cur.got then
        cur.got, cur.gotAt, cur.miss = got, os.clock(), 0
    end
    return true
end
function Wild.things()
    return WildPlan.Things(workspace:GetAttribute("PAS_WildThings"))
end
function Wild.find(id)
    for _, th in ipairs(Wild.things()) do
        if th.id == id then
            return th
        end
    end
    return nil
end
-- Vat gan nhat cua loai `kind` thoa test(th, so giay da qua).
function Wild.pick(kind, test)
    local best, near = nil, math.huge
    local root, now = U.hrp(), Wild.now()
    for _, th in ipairs(Wild.things()) do
        if root and th.kind == kind and (not test or test(th, now - th.t0)) then
            local d = Wild.flat(root.Position, (WildPlan.At(th, now)))
            if d < near then
                best, near = th, d
            end
        end
    end
    return best
end
-- Dung yen (hoac bam theo) vi tri where() trong sec giay. false = su kien het giua chung.
function Wild.stay(sec, where)
    local t0 = os.clock()
    repeat
        local root, c = U.hrp(), LP.Character
        if not Wild.on() or not root or not c then
            return false
        end
        c:PivotTo(CFrame.new(where()))
        root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        task.wait()
    until os.clock() - t0 >= sec
    return true
end
-- Cho dung canh mot vat: lech `off` studs, cao `y`.
function Wild.by(th, off, y)
    return function()
        return (WildPlan.At(th, Wild.now())) + Vector3.new(off or 0, y or 3.5, 0)
    end
end
function Wild.hit(th)
    local cur = Wild.cur
    cur.hits, cur.miss = cur.hits + 1, cur.miss + 1
    local r = U.act("WildHit", th.id)
    if not r.ok and cur.msg ~= r.msg then
        cur.msg = r.msg
        log("su kien", cur.key, "WildHit khong ok:", r.msg)
    end
    return r.ok
end
function Wild.hold(name, v)
    Wild.cur[name] = v or nil
    return U.act(name, v)
end
function Wild.bucket()
    local tool, hum = U.tool(function(t) return t:GetAttribute("Bucket") ~= nil end), U.hum()
    if tool and hum and tool.Parent ~= LP.Character then
        hum:EquipTool(tool)
    end
    return tool ~= nil
end
function Wild.pullDue()
    for i = 1, State.Data.holesUnlocked or 0 do
        if Do.canPull(i) then
            return true
        end
    end
    return false
end
-- Cham vao vat roi bao server (Wild.lua:4560-4634).
function Wild.touch(th, y)
    if not th or not Wild.stay(0.35, Wild.by(th, 0, y)) then
        return false
    end
    Wild.hit(th)
    return true
end

-- Moi loai: tra true neu vua lam gi, false neu chua co viec.
function Wild.H.flame()         -- hat nuoc, xo day lai sau 0.6 giay
    local th = Wild.pick("flame", function(th, v) return v > 0 and v < th.dur - 0.8 end)
    if not th or not Wild.bucket() or not Wild.stay(0.4, Wild.by(th, 4)) then
        return false
    end
    Wild.hit(th)
    task.wait(WildPlan.Refill - 0.4)
    return true
end
function Wild.H.crack()
    local th = Wild.pick("crack", function(th, v) return v > 0 and v < th.life - 0.9 end)
    if not th or not Wild.stay(0.55, Wild.by(th, 3)) then
        return false
    end
    Wild.hit(th)
    return true
end
-- Server co dang tinh minh la nguoi cam day / cuoi ong khong: PAS_WildPull = "u;userId,userId" (Wild.lua:4477-4485).
function Wild.roped()
    local ids = string.match(workspace:GetAttribute("PAS_WildPull") or "", "^[%d%.]+;(.*)$")
    for id in string.gmatch(ids or "", "%-?%d+") do
        if tonumber(id) == LP.UserId then
            return true
        end
    end
    return false
end
-- Giu / tha phim E that tren prompt cua game (Wild.lua:4105-4145).
function Wild.press(down)
    local spot = workspace:FindFirstChild("PAS_WildSpot")
    local prompt = spot and spot:FindFirstChild("WildPrompt")
    if not prompt or (down and not prompt.Enabled) then
        return false
    end
    return (pcall(function()
        if down then
            prompt:InputHoldBegin()
        else
            prompt:InputHoldEnd()
        end
    end))
end
-- Giu day va chay theo; buong ra khi vuon co cay can nho. Chi tin PAS_WildPull: roi day thi cam lai.
-- Lan 1 gui lenh thang; server khong nhan thi cac lan sau giu E that.
function Wild.H.balloon()
    local cur, th = Wild.cur, Wild.pick("balloon")
    if not th or not Wild.stay(0.35, Wild.by(th, 5)) then
        return false
    end
    local t0, last, lost, pressed = os.clock(), os.clock(), -9, false
    while os.clock() - t0 < 25 and th and not Wild.pullDue() do
        local now = os.clock()
        if Wild.roped() then
            cur.rope, lost, cur.way = (cur.rope or 0) + now - last, now, pressed and "giữ E" or "lệnh thẳng"
        elseif now - lost > 1 then
            lost, cur.grabs = now, (cur.grabs or 0) + 1
            if pressed then
                Wild.press(false)
                pressed = false
            end
            if cur.grabs > 1 and cur.way ~= "lệnh thẳng" then
                task.wait(0.1)
                pressed = Wild.press(true)
            end
            if not pressed then
                local r = Wild.hold("WildHold", true)
                if not r.ok and cur.msg ~= r.msg then
                    cur.msg = r.msg
                    log("giu day bi tu choi:", r.msg)
                end
            end
        end
        last = now
        if not Wild.stay(0.1, Wild.by(th, 5)) then
            break
        end
        th = Wild.find(th.id)
    end
    if pressed then
        Wild.press(false)
    end
    return true
end
function Wild.H.bee()           -- treo len luc no dau hoa roi bay theo
    local th = Wild.pick("bee", function(th, v) return th.flag ~= 1 and v > th.dur and v < th.dur + th.life - 0.7 end)
    if not th or not Wild.stay(0.5, Wild.by(th, 4)) then
        return false
    end
    Wild.hit(th)
    -- Len duoc roi thi client goc tu dat nhan vat ngoi tren lung ong (Wild.lua:1099-1149): hub khong giat vi tri nua.
    local t0, last = os.clock(), os.clock()
    while os.clock() - t0 < 20 and Wild.on() and (Wild.roped() or os.clock() - t0 < 1) do
        local now = os.clock()
        Wild.cur.rope, last = (Wild.cur.rope or 0) + (Wild.roped() and now - last or 0), now
        task.wait(0.1)
    end
    Wild.hold("WildHold", false)
    return true
end
function Wild.H.fly()
    return Wild.touch(Wild.pick("fly", function(th) return WildPlan.Open(th, Wild.now() + 0.5) and WildPlan.Open(th, Wild.now()) end))
end
function Wild.H.crab()          -- chi do nuoc duoc khi no ngua bung (flag 1)
    local th = Wild.pick("crab", function(th) return th.flag == 1 end)
    if not th or not Wild.bucket() or not Wild.stay(0.3, Wild.by(th, 11)) then
        return false
    end
    Wild.hold("WildPour", true)
    if Wild.stay(1, Wild.by(th, 11)) then
        Wild.hit(th)
    end
    return true
end
function Wild.H.mole()          -- roi tu tren cao xuong mu
    local up = WildPlan.MoleUp
    local th = Wild.pick("mole", function(th, v) return v > th.dur + up and v < th.dur + up + th.life - 0.8 end)
    if not th or not Wild.stay(0.3, Wild.by(th, 0, 13)) then
        return false
    end
    local t0, root = os.clock(), U.hrp()
    while root and root.Position.Y > 9.5 and os.clock() - t0 < 1 do
        task.wait()
    end
    Wild.hit(th)
    return true
end
function Wild.H.bat()           -- chi toi gan khi no con ngu du lau, va dung yen
    local th = Wild.pick("bat", function(th, v) return v > th.dur + th.life or v < th.dur - WildPlan.BatStir - 2 end)
    if not th or not Wild.stay(1.6, Wild.by(th, 9)) then
        return false
    end
    Wild.hit(th)
    return true
end
function Wild.H.star()          -- dung san o vong vang truoc khi sao cham dat
    local th = Wild.pick("star", function(th, v) return v > th.dur - 1.5 and v < th.dur + th.life - 0.6 end)
    if not th then
        return false
    end
    local spot = th.b + Vector3.new(0, 3.5, 0)
    if Wild.stay(math.max(0.35, th.t0 + th.dur + 0.05 - Wild.now()), function() return spot end) then
        Wild.hit(th)
    end
    return true
end
function Wild.H.ring()          -- vong tren cao doi Y > 6.6 (Wild.lua:4620-4627)
    local th = Wild.pick("ring", function(th) return th.flag == 1 end)
    return Wild.touch(th, th and th.life ~= 0 and 8 or 3.5)
end
function Wild.H.part()          -- nhat manh, mang ve canh dia bay
    local mine = Wild.pick("part", function(th) return th.flag == LP.UserId end)
    if mine then
        if Wild.stay(0.4, function() return WildPlan.Mid + Vector3.new(10, 3.5, 0) end) then
            Wild.hit(mine)
        end
        return true
    end
    return Wild.touch(Wild.pick("part", function(th) return th.flag == 0 end))
end
function Wild.H.orb()
    return Wild.touch(Wild.pick("orb", function(th, v) return v > 0 and v < th.dur - 0.7 end))
end
function Wild.H.shroom()        -- nam chay tron nguoi: dung phia ngoai de no chay vao vong o giua bai
    local mid = WildPlan.Mid
    local th = Wild.pick("shroom", function(th) return Wild.flat(th.b, mid) > WildPlan.Ring end)
    if not th then
        return false
    end
    return Wild.stay(0.4, function()
        local at = WildPlan.At(th, Wild.now())
        return at + (at - mid).Unit * 6 + Vector3.new(0, 3.5, 0)
    end)
end
function Wild.H.rod()           -- may danh vao nguoi: dung canh cot thu loi
    local th = Wild.pick("rod", function(th) return th.flag == 0 end)
    return th ~= nil and Wild.stay(0.5, Wild.by(th, 5))
end
function Wild.H.shade()         -- bong duoi theo nguoi: dung ben kia vung sang de no di qua
    local th, beam = Wild.pick("shade", function(th) return th.flag == 0 end), Wild.pick("beam")
    if not th or not beam then
        return false
    end
    return Wild.stay(0.4, function()
        local now = Wild.now()
        local light, dark = WildPlan.At(beam, now), WildPlan.At(th, now)
        local away = light - dark
        return light + (away.Magnitude > 1 and away.Unit or Vector3.new(1, 0, 0)) * 5 + Vector3.new(0, 3.5, 0)
    end)
end
Wild.KIND = { Sunflare = "flame", Gale = "balloon", PollenDrift = "bee", Frost = "crack", SporeBloom = "shroom", Fireflies = "fly",
    EmberShower = "crab", Tremor = "mole", Thunderstorm = "rod", BloodMoon = "bat", Starfall = "star", Eclipse = "shade",
    Aurora = "ring", Meteor = "part", VoidStorm = "orb" }

function Wild.finish()
    local cur = Wild.cur
    if not cur.endAt then
        cur.endAt = os.clock()
    elseif os.clock() - cur.endAt > 6 then      -- trai bay ve sau ~2.4 giay (WildPlan.FruitAt + FruitFly)
        Wild.cur = nil
        S.wildText = string.format("%s: tiến độ %d/%d, đánh %d lần, được %d trái", cur.key, cur.got, cur.need, cur.hits,
            U.fruits() + S.fed - cur.fruits)
        if cur.key == "Gale" or cur.key == "PollenDrift" then
            S.wildText = S.wildText .. string.format(", server nhận đang giữ %.0f giây (cầm %d lần, %s)", cur.rope or 0,
                cur.grabs or cur.hits, cur.way or "-")
        end
        log("su kien " .. S.wildText)
    end
end

function Do.wild()
    local key, seed, mode, got = Wild.read()
    local cur = Wild.cur
    if cur and (seed ~= cur.seed or mode ~= "on") then
        if seed == cur.seed then
            cur.got = math.max(cur.got, got)
        end
        Wild.finish()
        return false
    end
    local spec = key and WildPlan.ByKey[key]
    local kind = Wild.KIND[key or ""]
    if not spec or not kind or mode ~= "on" or not ready("wild") then
        return false
    end
    if not cur then
        local mut = Formula.MutByKey[spec.Fruit]
        if (mut and mut.Mult or 1) < Cfg.wildMin then
            return false
        end
        cur = { key = key, seed = seed, need = spec.Need, got = got, gotAt = os.clock(), hits = 0, miss = 0,
            fruits = U.fruits() + S.fed, idle = os.clock() }
        Wild.cur = cur
        log("su kien", key, "bat dau:", got .. "/" .. spec.Need)
    end
    if cur.quit or not Wild.on() then
        return false
    end
    S.wildText = string.format("%s: tiến độ %d/%d", key, cur.got, cur.need)
    if cur.miss >= 25 or os.clock() - cur.gotAt > 60 then
        cur.quit = true
        log("su kien", key, "khong tien trien, bo qua. Tien do", cur.got .. "/" .. cur.need, "sau", cur.hits, "lan danh")
        return false
    end
    local ok, res = pcall(Wild.H[kind])
    for _, name in ipairs({ "WildHold", "WildPour" }) do    -- khong bao gio de treo day / xo khi roi bai
        if cur[name] then
            Wild.hold(name, false)
        end
    end
    if not ok then
        cur.quit = true
        error(res, 0)
    end
    if res then
        S.status = "sự kiện " .. key
        cur.idle = os.clock()
    elseif os.clock() - cur.idle > 8 then       -- lau khong co viec: ve tuoi mot luc
        cur.idle = os.clock()
        rest("wild", 3)
        return false
    end
    return true
end

-- 6.9 Vong lap ------------------------------------------------------------
-- Moi vong lap deu tao o day. SaveManager goi Callback cua cong tac TRUOC khi nap xong o chon, nen cho READY_KEY roi moi
-- chay; qua 10 giay thi chay luon, cham con hon liet. Moi lan bat co mot the rieng: tat roi bat nhanh khong thanh hai vong.
local loops = {}
local function makeLoop(key, fn, interval)
    return function(on)
        local mine = on == true and {} or nil
        loops[key] = mine
        if not mine then
            return
        end
        task.spawn(function()
            local waited, last, lastAt = 0, nil, 0
            while alive() and not rawget(genv, READY_KEY) and waited < 10 do
                task.wait(0.1)
                waited = waited + 0.1
            end
            while alive() and loops[key] == mine do
                local ok, err = pcall(fn)
                if not ok and (err ~= last or os.clock() - lastAt > 60) then
                    last, lastAt = err, os.clock()
                    log("loi vong " .. key .. ":", err)
                end
                task.wait(interval)
            end
        end)
    end
end
local JOBS = {      -- { cong tac, ham, chi chay khi farm bat }
    { "pull", Do.pull, true }, { "egg", Do.hatch, true }, { "equip", Do.equip, true }, { "upgrade", Do.upgrade, true },
    { "zeph", Do.zeph, false }, { "sellBag", Do.sellBag, false }, { false, Do.plant, true },
    { "feed", Do.feed, true }, { "wild", Do.wild, true }, { "water", Do.water, true },
}
-- Moi viec co di chuyen nam trong MOT vong, de hai viec khong giat nhan vat qua lai.
makeLoop("chinh", function()
    if not U.hum() or not U.hrp() then
        S.status = "chờ nhân vật"
        return
    end
    if okWorld and type(World) == "table" and World.Busy then
        S.status = "bạn đang tự nhổ, hub chờ"
        return
    end
    if not ON.farm then
        S.status = "đang tắt"
    end
    -- Lan dau bat FARM: tinh thong so xong moi trong / nho, khong thi phut dau nho non theo so mac dinh.
    if ON.farm and ON.auto and not S.auto and ready("tune") then
        S.status = "đang tính thông số"
        rest("tune", 60)
        Plan.tune()
    end
    for _, job in ipairs(JOBS) do
        if not alive() then
            return
        end
        if (job[1] == false or ON[job[1]]) and (ON.farm or not job[3]) and job[2]() then
            return
        end
    end
end, Cfg.tick)(true)

---------------------------------------------------------------------
-- 7. THUONG, THUOC, CHONG AFK -- khong can di chuyen nen chay luong rieng
---------------------------------------------------------------------
local function every(key, sec, fn)
    makeLoop(key, fn, sec)(true)
end

every("tu chinh", 2, function()
    if ON.auto and ON.farm and ready("tune") then
        rest("tune", 60)
        Plan.tune()
    end
end)

local triedCommunity = false
every("qua", 10, function()
    if not ON.rewards then
        return
    end
    local d = State.Data
    local daily = d.daily or {}
    if ready("daily") and (daily.last or 0) + Config.Daily.Gap <= State.Now() then      -- UI_Panels_Rewards.lua:81
        local r = U.act("ClaimDaily")
        log("qua hang ngay:", r.ok and tostring(r.text) or r.msg)
        rest("daily", 300)
    end
    if ready("season") then
        local r = U.act("SeasonClaim")
        if r.ok then
            log("nhan thuong Bloom Pass")
        end
        rest("season", 300)
    end
    if not d.community and not triedCommunity then
        triedCommunity = true
        local r = U.act("ClaimCommunity")
        log("qua cong dong:", r.ok and "xong" or r.msg)
    end
end)

every("thuoc", 5, function()
    if not ON.potion or not ON.farm then
        return
    end
    local d = State.Data
    for id, n in pairs(d.bottles or {}) do                      -- khoa dang "Sky:600"
        local key, sec = string.match(tostring(id), "^(%a+):(%d+)$")
        local untilAt = key and d.potions and d.potions[key] or 0
        if key and (tonumber(n) or 0) > 0 and untilAt <= State.Now() and ready("potion" .. key) then
            local r = U.act("PotionDrink", key, tonumber(sec))
            log("uong thuoc", key, sec .. "s:", r.ok and "xong" or r.msg)
            rest("potion" .. key, r.ok and tonumber(sec) or 60)
        end
    end
end)

pcall(function()
    local vu = game:GetService("VirtualUser")
    table.insert(HUB.connections, LP.Idled:Connect(function()
        if ON.antiAfk then
            pcall(function()
                vu:CaptureController()
                vu:ClickButton2(Vector2.new())
            end)
        end
    end))
end)

-- So lieu moi phut, ghi thang ra console (Volt luu console xuong dia) de so voi du tinh; khong day vao nhat ky menu.
every("so lieu", 60, function()
    if ON.farm then
        local best = Plan.get().best
        print(string.format("[PullASeed] SO LIEU xu=%.0f vuon=%.0f/s nho=%d giu=%d ban=%d pet=%d hat=%s nuoi=%.0fs dutinh=+%.0f/s tam=%.0f/%.0fp danh=%s | %s",
            U.coins(), Garden.income(), S.pulls, S.kept, S.sold, S.hatched, best and Config.Seeds[best.tier].Key or "?",
            best and best.e / S.plan.speed or 0, best and best.more or 0, Plan.knob("horizonMin"), Plan.knob("maxGrowMin"),
            ON.auto and S.auto and S.auto.up or "-", S.status))
    end
end)
---------------------------------------------------------------------
-- 8. TAT HUB
---------------------------------------------------------------------
local function shutdown()
    if alive() then
        genv[GEN_KEY] = MY_GEN + 1
    end
    for _, c in ipairs(HUB.connections) do
        pcall(function() c:Disconnect() end)
    end
    HUB.connections = {}
end
HUB.unload = shutdown
HUB.ON, HUB.Cfg, HUB.S = ON, Cfg, S
HUB.api = { U = U, Garden = Garden, Plan = Plan, Do = Do, Wild = Wild }

log(string.format("v%s | %s xu | ho %s | o vuon %s", VERSION, U.money(U.coins()),
    tostring(State.Data.holesUnlocked), tostring(State.Data.bedsUnlocked)))

---------------------------------------------------------------------
-- 9. UI (ZoneHubUI, ban rut gon cua Obsidian -- khong can key). Chu hien tren menu co dau, comment thi khong.
---------------------------------------------------------------------
-- Khung theo ZoneHub_Menu_Template.lua: nut tron, theme, cua so, tab Settings giu y ban mau.
local conns = {}
local function addConn(name, conn)
    if conns[name] then
        pcall(function() conns[name]:Disconnect() end)
    end
    conns[name] = conn
end

local function clearConns()
    for k, c in pairs(conns) do
        pcall(function() c:Disconnect() end)
        conns[k] = nil
    end
end

local function resolveGuiParent()
    local ok, p = pcall(function()
        if type(gethui) == "function" then
            return gethui()
        end
        return game:GetService("CoreGui")
    end)
    if ok and typeof(p) == "Instance" then
        return p
    end
    local lp = Players.LocalPlayer
    return lp and (lp:FindFirstChildOfClass("PlayerGui") or lp:FindFirstChild("PlayerGui")) or nil
end

pcall(function()
    local oldSg = genv[SG_KEY]
    if typeof(oldSg) == "Instance" then
        oldSg:Destroy()
    end
    genv[SG_KEY] = nil
end)

pcall(function()
    local p = resolveGuiParent()
    if typeof(p) == "Instance" then
        local oldLogo = p:FindFirstChild("ZoneHubLiteLogoToggle")
        if oldLogo then oldLogo:Destroy() end
    end
end)

regain()
local ZONEHUB_UI_BASE = "https://raw.githubusercontent.com/int7247/ZoneHubUI/main/"
local function loadLib(url, label)
    local lastErr = "unknown"
    for attempt = 1, 5 do
        regain()
        local ok, body = pcall(function()
            return game:HttpGet(url)
        end)
        if ok and type(body) == "string" and #body > 100 then
            local head = body:sub(1, 120):lower()
            if head:find("<!doctype", 1, true) or head:find("<html", 1, true) then
                lastErr = "server returned HTML"
            else
                local fn, compErr = loadstring(body)
                if type(fn) == "function" then
                    local ran, lib = pcall(fn)
                    if ran and lib ~= nil then
                        return lib
                    end
                    lastErr = tostring(lib)
                else
                    lastErr = tostring(compErr)
                end
            end
        else
            lastErr = tostring(body)
        end
        task.wait(0.4 * attempt)
    end
    error("[ZoneHub] Khong tai duoc " .. tostring(label) .. ": " .. lastErr)
end
local okLib, Library, ThemeManager, SaveManager = pcall(function()
    return loadLib(ZONEHUB_UI_BASE .. "ZoneHubUI.lua", "ZoneHubUI.lua"), loadLib(ZONEHUB_UI_BASE .. "ThemeManager.lua", "ThemeManager.lua"),
        loadLib(ZONEHUB_UI_BASE .. "SaveManager.lua", "SaveManager.lua")
end)
if not alive() then
    return      -- trong luc cho mang, nguoi dung da chay ban khac
end
if not okLib then
    genv[READY_KEY] = true
    warn("[PullASeed] " .. tostring(Library))
    warn("[PullASeed] Hub van chay. Bat bang getgenv().PASH.ON.farm = true")
    return
end
regain()
Library.ForceCheckbox = false
Library.ShowToggleFrameInKeybinds = true

local THEME_NAME = "Pastel Orchid"
local LOGO_ICON = "rbxthumb://type=Asset&id=138178367131767&w=150&h=150"
local THEME = {
    FontColor = "fff7fc", MainColor = "231d2a", AccentColor = "ffb7e6", BackgroundColor = "1b1622", OutlineColor = "e29aff",
    FontFace = "RobotoMono",
}
ThemeManager:SetLibrary(Library)
ThemeManager.BuiltInThemes[THEME_NAME] = { 19, THEME }
-- Ban mau dat ThemeManager.DefaultTheme nhung thu vien khong doc truong do, nen mau khong len. Dat thang vao Scheme truoc
-- CreateWindow (nut tron cung lay mau tu day), roi chon trong danh sach theme o tab Settings.
for key, hex in pairs(THEME) do
    if key ~= "FontFace" then
        Library.Scheme[key] = Color3.fromHex(hex)
    end
end
local COLOR = { good = "#A6E3A1", money = "#F9E2AF", info = "#89DCEB", dim = "#A99FB3", bad = "#F38BA8" }
local function paint(color, text)
    return '<font color="' .. COLOR[color] .. '">' .. tostring(text) .. "</font>"
end
local function bold(text)
    return "<b>" .. tostring(text) .. "</b>"
end

local Window = Library:CreateWindow({
    Title = "ZoneHub | " .. GAME_TITLE,
    Footer = "discord.gg/zonehub | " .. GAME_TITLE .. " v" .. VERSION,
    Icon = LOGO_ICON,
    AutoShow = true,
    Center = true,
    Size = UDim2.fromOffset(760, 600),
    ToggleKeybind = Enum.KeyCode.RightControl,
    NotifySide = "Right",
    ShowCustomCursor = true,
    Resizable = true,
    ShowMobileButtons = false,
    MobileButtonsSide = "Right",
    DisableSearch = true,   -- BAT BUOC voi fork ZoneHubUI
    GlobalSearch = false,   -- BAT BUOC voi fork ZoneHubUI
    UnlockMouseWhileOpen = true,
    EnableSidebarResize = true,
    EnableCompacting = true,
    MinSidebarWidth = 148,
    SidebarCompactWidth = 58,
    SidebarCompacted = false,
    CornerRadius = 8,
    Font = Enum.Font.RobotoMono,
})
genv[SG_KEY] = Library.ScreenGui
task.defer(function() pcall(function() Window:SetCompact(true) end) end)
HUB.unload = function()
    shutdown()
    regain()
    pcall(function() Library:Unload() end)
end
Library:OnUnload(function()
    shutdown()
    for key in pairs(loops) do
        loops[key] = nil
    end
    clearConns()
    pcall(function()
        local old = resolveGuiParent():FindFirstChild("ZoneHubLiteLogoToggle")
        if old then
            old:Destroy()
        end
    end)
end)

-- Nut logo tron keo-tha de an/hien menu
local function ensureLogoToggle(window)
    local parent = resolveGuiParent()
    if typeof(parent) ~= "Instance" then return end

    local existing = parent:FindFirstChild("ZoneHubLiteLogoToggle")
    if existing then pcall(function() existing:Destroy() end) end

    local LOGO_MAIN   = Library.Scheme.MainColor
    local LOGO_HOVER  = Library:GetBetterColor(Library.Scheme.MainColor, 5)
    local LOGO_ACCENT = Library.Scheme.AccentColor
    local LOGO_SOFT   = Library.Scheme.OutlineColor

    local gui = Instance.new("ScreenGui")
    gui.Name = "ZoneHubLiteLogoToggle"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 2147482600
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = parent

    local holder = Instance.new("Frame")
    holder.Name = "Holder"
    holder.AnchorPoint = Vector2.new(0.5, 0)
    holder.Position = UDim2.new(0.5, 0, 0, 60)
    holder.Size = UDim2.fromOffset(62, 62)
    holder.BackgroundTransparency = 1
    holder.BorderSizePixel = 0
    holder.ZIndex = 80
    holder.Parent = gui

    local shadow = Instance.new("Frame")
    shadow.Position = UDim2.fromOffset(3, 5)
    shadow.Size = UDim2.fromOffset(56, 56)
    shadow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    shadow.BackgroundTransparency = 0.35
    shadow.BorderSizePixel = 0
    shadow.ZIndex = 80
    shadow.Parent = holder
    local sc = Instance.new("UICorner")
    sc.CornerRadius = UDim.new(1, 0)
    sc.Parent = shadow

    local button = Instance.new("TextButton")
    button.Name = "ZoneHubLogoButton"
    button.Position = UDim2.fromOffset(3, 1)
    button.Size = UDim2.fromOffset(56, 56)
    button.BackgroundColor3 = LOGO_MAIN
    button.BorderSizePixel = 0
    button.AutoButtonColor = false
    button.ClipsDescendants = true
    button.Text = ""
    button.ZIndex = 82
    button.Parent = holder
    local bc = Instance.new("UICorner")
    bc.CornerRadius = UDim.new(1, 0)
    bc.Parent = button

    local img = Instance.new("ImageLabel")
    img.AnchorPoint = Vector2.new(0.5, 0.5)
    img.Position = UDim2.fromScale(0.5, 0.5)
    img.Size = UDim2.fromOffset(40, 40)
    img.BackgroundTransparency = 1
    img.Image = LOGO_ICON
    img.ScaleType = Enum.ScaleType.Fit
    img.ZIndex = 84
    img.Parent = button

    local stroke = Instance.new("UIStroke")
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Color = LOGO_ACCENT
    stroke.Thickness = 2
    stroke.Transparency = 0.04
    stroke.Parent = button

    local ring = Instance.new("Frame")
    ring.AnchorPoint = Vector2.new(0.5, 0.5)
    ring.Position = UDim2.fromScale(0.5, 0.5)
    ring.Size = UDim2.fromOffset(44, 44)
    ring.BackgroundTransparency = 1
    ring.BorderSizePixel = 0
    ring.ZIndex = 83
    ring.Parent = button
    local rc = Instance.new("UICorner")
    rc.CornerRadius = UDim.new(1, 0)
    rc.Parent = ring
    local rs = Instance.new("UIStroke")
    rs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    rs.Color = LOGO_SOFT
    rs.Thickness = 1
    rs.Transparency = 0.35
    rs.Parent = ring

    local dragging, dragMoved = false, false
    local dragStart, startPos, dragInput = nil, nil, nil
    local suppressUntil = 0

    addConn("logoClick", button.Activated:Connect(function()
        if dragMoved or os.clock() < suppressUntil then return end
        local ok = pcall(window.Toggle, window)
        if not ok then
            local main = Library.ScreenGui and Library.ScreenGui:FindFirstChild("Main", true)
            if main and main:IsA("GuiObject") then
                main.Visible = not main.Visible
            end
        end
    end))

    addConn("logoBegan", button.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1
            and input.UserInputType ~= Enum.UserInputType.Touch then
            return
        end
        dragging = true
        dragMoved = false
        dragStart = input.Position
        startPos = holder.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                if dragMoved then suppressUntil = os.clock() + 0.25 end
                dragging = false
                dragInput = nil
                task.delay(0.08, function() dragMoved = false end)
            end
        end)
    end))

    addConn("logoChanged", button.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end))

    addConn("logoGlobal", UserInputService.InputChanged:Connect(function(input)
        if not dragging or input ~= dragInput or not dragStart or not startPos then return end
        local delta = input.Position - dragStart
        if math.abs(delta.X) > 4 or math.abs(delta.Y) > 4 then
            dragMoved = true
        end
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1920, 1080)
        local x = math.clamp(startPos.X.Scale * vp.X + startPos.X.Offset + delta.X, 31, math.max(31, vp.X - 31))
        local y = math.clamp(startPos.Y.Scale * vp.Y + startPos.Y.Offset + delta.Y, 0, math.max(0, vp.Y - 62))
        holder.Position = UDim2.fromOffset(x, y)
    end))

    addConn("logoEnter", button.MouseEnter:Connect(function()
        pcall(function()
            TweenService:Create(button, TweenInfo.new(0.12), { BackgroundColor3 = LOGO_HOVER }):Play()
            TweenService:Create(stroke, TweenInfo.new(0.12), { Transparency = 0 }):Play()
        end)
    end))
    addConn("logoLeave", button.MouseLeave:Connect(function()
        pcall(function()
            TweenService:Create(button, TweenInfo.new(0.12), { BackgroundColor3 = LOGO_MAIN }):Play()
            TweenService:Create(stroke, TweenInfo.new(0.12), { Transparency = 0.04 }):Play()
        end)
    end))
end

-- Moi phan cua menu dung rieng: mot phan loi thi cac phan sau van hien.
local function section(name, fn)
    regain()
    local ok, err = pcall(fn)
    if not ok then
        log("UI loi o phan " .. name .. ": " .. tostring(err))
    end
end
-- Goi ham cua game xong thi luong mat quyen dung UI, ke ca giua chung mot phan menu (log 28/12 22:27:34): ban 1.0
-- mat het o chon hat vi vay. Nen moi lan them widget deu lay lai quyen truoc.
local lbl, shown = {}, {}
local function label(box, key)
    regain()
    lbl[key] = box:AddLabel({ Text = "-", DoesWrap = true, Size = 14 })
end
local function put(key, text)
    if lbl[key] and shown[key] ~= text then     -- chu khong doi thi khong ve lai, do ton may
        shown[key] = text
        lbl[key]:SetText(text)
    end
end
local function toggle(box, id, text, key, tip)
    regain()
    box:AddToggle(id, {
        Text = text, Default = ON[key] == true, Tooltip = tip,
        Callback = function(v)
            ON[key] = v
            S.plan = nil
        end,
    })
end
local function slider(box, id, text, key, min, max, suffix, tip)
    regain()
    box:AddSlider(id, {
        Text = text, Default = Cfg[key], Min = min, Max = max, Rounding = 0, Suffix = suffix or "", Tooltip = tip,
        Callback = function(v)
            Cfg[key] = v
            S.plan = nil
        end,
    })
end
-- values: danh sach { chu hien, gia tri }
local function dropdown(box, id, text, key, values, tip)
    local names, map, default = {}, {}, nil
    for _, v in ipairs(values) do
        table.insert(names, v[1])
        map[v[1]] = v[2]
        if v[2] == Cfg[key] then
            default = v[1]
        end
    end
    regain()
    box:AddDropdown(id, {
        Text = text, Values = names, Default = default or names[1], Tooltip = tip,
        Callback = function(v)
            if v ~= nil and map[v] ~= nil then
                Cfg[key] = map[v]
                S.plan = nil
            end
        end,
    })
end
-- Cac o trong `ids` chi hien khi o `id` dang co gia tri `value`. ZoneHubUI khong co DependencyBox nen tu an / hien.
local function only(store, id, value, ids)
    regain()
    local main = Library[store][id]
    local function show()
        regain()
        for _, k in ipairs(ids) do
            Library.Options[k]:SetVisible(main.Value == value)
        end
    end
    main:OnChanged(show)
    show()
end
local tabs = {}
for _, t in ipairs({
    { "home", "Home", "house", "Bật tắt nhanh và theo dõi vườn" },
    { "farm", "Farm", "sword", "Hạt giống, nhổ cây, giữ và bán" },
    { "pet", "Pet", "egg", "Ấp trứng và đeo pet" },
    { "event", "Event", "cloud-lightning", "Thời tiết và trái đột biến" },
    { "misc", "Misc", "gift", "Quà, code, dịch chuyển, nhật ký" },
    { "set", "Settings", "settings", "Lưu cấu hình và đổi màu menu" },
}) do
    section("tab " .. t[1], function() tabs[t[1]] = Window:AddTab(t[2], t[3], t[4]) end)
end
local rarities = {}
for i, r in ipairs(Config.Rarities) do
    table.insert(rarities, { r.Name, i })
end

section("Tong quan", function()
    local g = tabs.home:AddLeftGroupbox("Tự động", "bot")
    g:AddDivider("Trạng thái")
    label(g, "status")
    label(g, "plan")
    label(g, "auto")
    g:AddDivider("Chế độ")
    toggle(g, "PASFarm", "BẬT FARM", "farm", "Mua hạt, trồng, tưới, nhổ, giữ cây xịn, bán cây còn lại.")
    toggle(g, "PASAuto", "Tự chỉnh thông số", "auto", "Nên bật. Hub tính lại mỗi phút theo độ giàu của vườn.")
    toggle(g, "PASWild", "Sự kiện thời tiết", "wild", "Cần bật FARM. Ra bãi cỏ làm sự kiện để lấy trái, có cây chín thì về nhổ.")
    toggle(g, "PASZeph", "Nhiệm vụ Zeph (thử)", "zeph", "Tự nhận và trả nhiệm vụ khi Zeph ghé, 15 phút một lần.")

    local n = tabs.home:AddRightGroupbox("Vườn của bạn", "coins")
    label(n, "money")
    label(n, "count")
    label(n, "best")
    label(n, "weather")

    local h = tabs.home:AddRightGroupbox("Các hố", "shovel")
    label(h, "holes")
    local o = tabs.home:AddLeftGroupbox("Dự tính lời", "trending-up")
    label(o, "options")
    local i = tabs.home:AddRightGroupbox("ZoneHub Info", "info")
    i:AddLabel("Game: " .. GAME_TITLE, true)
    i:AddLabel("Discord: discord.gg/zonehub", true)
    i:AddButton({ Text = "Copy Discord", Func = function()
        if type(setclipboard) == "function" then
            setclipboard("https://discord.gg/zonehub")
            Library:Notify({ Title = "ZoneHub", Description = "Đã copy link Discord", Time = 3 })
        end
    end })
end)
section("Trong cay", function()
    local g = tabs.farm:AddLeftGroupbox("Hạt giống", "sprout")
    local seeds = { { "Tự chọn (lời nhất)", "auto" } }
    for tier, s in ipairs(Config.Seeds) do
        local price = Plan.price(tier)
        if price then
            table.insert(seeds, { s.Name .. " - " .. U.money(price), s.Key })
        end
    end
    toggle(g, "PASBuy", "Tự mua và trồng hạt", "buy")
    dropdown(g, "PASSeed", "Loại hạt", "seed", seeds)
    slider(g, "PASBudget", "Tiền dành cho hạt", "budgetPct", 5, 100, "%", "Dùng khi để Tự chọn.")
    toggle(g, "PASWater", "Tự tưới nước", "water", "Nhân vật đứng trong vườn cầm xô.")
    slider(g, "PASHorizon", "Định treo máy", "horizonMin", 20, 480, " phút", "Treo lâu thì mua hạt đắt hơn và nuôi lâu hơn.")
    slider(g, "PASGrow", "Nuôi mỗi cây tối đa", "maxGrowMin", 1, 480, " phút")
    slider(g, "PASSave", "Để dành mua hạt", "saveMin", 0, 60, " phút", "Tính theo số phút thu nhập. 0 = có bao nhiêu mua bấy nhiêu.")
    only("Toggles", "PASAuto", false, { "PASHorizon", "PASGrow", "PASSave" })     -- dang tu chinh thi 3 thanh nay khong co tac dung
    local x = tabs.farm:AddLeftGroupbox("Hạt Gen trong túi", "dna")
    label(x, "gens")
    toggle(x, "PASGen", "Tự trồng / dọn hạt Gen", "gen",
        "Hạt tốt thì nuôi, hạt rẻ thì trồng rồi nhổ ngay cho sạch túi. Trồng rồi là mất hạt.")
    toggle(x, "PASUseBag", "Trồng mọi hạt trong túi", "useBag", "Gồm cả hạt Lucky và Gen. Cây Gen bạn tự trồng cũng sẽ bị nhổ.")

    local p = tabs.farm:AddRightGroupbox("Nhổ cây", "shovel")
    toggle(p, "PASPull", "Tự nhổ", "pull", "Nhổ cả cây bạn tự trồng, trừ cây Gen.")
    dropdown(p, "PASMode", "Khi nào nhổ", "pullMode",
        { { "Thông minh (lời nhất)", "smart" }, { "Chín là nhổ", "ready" }, { "Đủ may mắn", "luck" } })
    slider(p, "PASLuck", "May mắn tối thiểu", "pullLuck", 1, 10000)
    only("Options", "PASMode", "Đủ may mắn", { "PASLuck" })
    toggle(p, "PASWeather", "Chờ thời tiết đột biến", "weather", "Chỉ nhổ khi thời tiết đủ mạnh.")
    slider(p, "PASWeatherMin", "Hệ số tối thiểu", "weatherMin", 2, 80, "x")
    only("Toggles", "PASWeather", true, { "PASWeatherMin" })
    local k = tabs.farm:AddRightGroupbox("Giữ và bán", "scale")
    toggle(k, "PASEquip", "Giữ cây ra nhiều tiền hơn", "equip", "Cây hơn ô vườn kém nhất thì giữ và thay vào.")
    toggle(k, "PASSell", "Bán cây còn lại", "sell", "Tắt: mọi cây nhổ ra đều giữ.")
    dropdown(k, "PASKeep", "Luôn giữ từ độ hiếm", "keepRarity", rarities)
    toggle(k, "PASSellBag", "Bán cả túi mỗi phút", "sellBag",
        "CẨN THẬN: bán mọi cây chưa khóa. Game chỉ tự giữ Mythic, Secret và Prismatic.")

    local u = tabs.farm:AddRightGroupbox("Nâng cấp", "hammer")
    toggle(u, "PASUp", "Tự mở hố, ô vườn, xô nước", "upgrade", "Chỉ tiêu xu trong game, không dùng Robux.")
    slider(u, "PASUpPct", "Chi tối đa", "upgradePct", 5, 100, "% số xu")
end)

section("Pet", function()
    local g = tabs.pet:AddLeftGroupbox("Trứng", "egg")
    toggle(g, "PASEgg", "Tự mua, đặt và ấp trứng", "egg", "Cần bật FARM. Nở xong tự đeo pet tốt nhất.")
    local eggs = { { "Tự chọn (theo số xu)", "auto" } }
    for _, e in ipairs(EggKinds.List) do
        if e.Price and Config.OnSale(e, State.Now()) then
            table.insert(eggs, { e.Name .. " - " .. U.money(e.Price), e.Id })
        end
    end
    dropdown(g, "PASEggKind", "Loại trứng", "eggKind", eggs)
    slider(g, "PASEggPct", "Giá trứng tối đa", "eggPct", 5, 100, "% số xu", "Dùng khi để Tự chọn.")
    slider(g, "PASEggHoles", "Số hố dành cho trứng", "eggHoles", 1, 12)
    slider(g, "PASEggLuck", "Ấp khi may mắn từ", "eggLuck", 1, 10000)
    label(g, "egg")
    local p = tabs.pet:AddRightGroupbox("Pet", "paw-print")
    p:AddButton({ Text = "Đeo pet tốt nhất", Func = function()
        local r = U.act("EquipBestPets")
        log("deo pet tot nhat:", r.ok and "xong" or r.msg)
    end })
    toggle(p, "PASSellPet", "Bán pet rác sau khi nở", "sellPet", "Không bán pet đang đeo, đã khóa, Golden, Prismatic.")
    dropdown(p, "PASPetMax", "Bán từ độ hiếm này trở xuống", "petSellMax", rarities)
end)

section("Su kien", function()
    local w = tabs.event:AddLeftGroupbox("Thời tiết trên bãi cỏ", "cloud-lightning")
    label(w, "wild")
    slider(w, "PASWildMin", "Chỉ làm khi trái từ", "wildMin", 2, 80, "x", "2 = làm hết. 15 = từ Blood Moon trở lên.")
    local f = tabs.event:AddRightGroupbox("Trái đột biến", "apple")
    label(f, "fruit")
    toggle(f, "PASFeed", "Tự cho cây ăn trái", "feed", "Dùng trái trong túi cho cây đắt nhất. Cho ăn là mất trái.")
end)

section("Tien ich", function()
    local g = tabs.misc:AddLeftGroupbox("Quà và thuốc", "gift")
    toggle(g, "PASRewards", "Tự nhận quà", "rewards", "Quà hằng ngày, Bloom Pass, cộng đồng (cần vào nhóm Roblox của game).")
    toggle(g, "PASPotion", "Tự uống thuốc", "potion", "Uống từng chai, hết tác dụng mới uống tiếp.")
    regain()
    g:AddInput("PASCode", { Text = "Nhập code", Placeholder = "Dán code rồi Enter", Finished = true, ClearTextOnFocus = true,
        Callback = function(text)
            if text and text ~= "" then
                task.spawn(function()
                    local r = U.act("RedeemCode", text)
                    log("code", text .. ":", r.ok and "xong" or r.msg)
                end)
            end
        end })
    local t = tabs.misc:AddRightGroupbox("Dịch chuyển", "map-pin")
    t:AddButton({ Text = "Vườn của bạn", Func = function() Garden.near(1) end })
    t:AddButton({ Text = "Quầy hạt", Func = function() U.tele(SEEDS_POS) end })
    t:AddButton({ Text = "Quầy bán", Func = function() U.tele(SELL_POS) end })
    local m = tabs.misc:AddRightGroupbox("Khác", "settings")
    toggle(m, "PASAfk", "Chống AFK", "antiAfk")
    regain()
    m:AddLabel("Ẩn / hiện menu: Ctrl phải")
    m:AddButton({ Text = "Tắt hub", Func = function() HUB.unload() end })
    local l = tabs.misc:AddLeftGroupbox("Nhật ký", "scroll-text")
    label(l, "log", 13)
end)

section("nut tron", function() ensureLogoToggle(Window) end)

local UP_NAME = { ["mo them ho"] = "mở thêm hố", ["nang xo nuoc"] = "nâng xô nước", ["mo them o vuon"] = "mở thêm ô vườn" }
local MODE_NAME = { ready = "chín là nhổ", luck = "chờ đủ may mắn" }
every("menu", 0.5, function()
    -- Tinh het chu truoc (co goi ham cua game), lay lai quyen, roi moi dung toi UI.
    local text = { status = paint(ON.farm and "good" or "dim", bold(UP_NAME[S.status] or S.status)) }
    local plan, tier = Plan.get(), Plan.seed() or 1
    text.plan = string.format("Hạt: %s  •  %s", bold(Config.Seeds[tier].Name),
        Cfg.pullMode == "smart" and "nhổ sau ~" .. U.clock((plan.target[tier] or 15) / plan.speed) or MODE_NAME[Cfg.pullMode] or Cfg.pullMode)
    local a = ON.auto and S.auto
    text.auto = a and string.format("Tự chỉnh: nhìn trước %d phút, nuôi tối đa %d phút", a.horizonMin, a.maxGrowMin)
        .. (a.up and "\n" .. paint("money", "Để dành " .. (UP_NAME[a.up] or a.up) .. " (" .. U.money(a.upPrice) .. ")") or "")
        or paint("dim", ON.auto and "Tự chỉnh: chờ bật FARM" or "Tự chỉnh: tắt")
    local top = {}
    for k = 1, math.min(3, #plan.options) do
        local o = plan.options[k]
        table.insert(top, string.format("%d. %s (%s)  %s%s", k, Config.Seeds[o.tier].Name, U.money(o.price),
            paint("good", "+" .. U.money(o.more) .. "/giây"),
            paint("dim", o.price > plan.reach and "  còn xa" or o.price > U.coins() and "  đang để dành" or "")))
    end
    text.options = paint("dim", "Vườn tăng thêm sau " .. Plan.knob("horizonMin") .. " phút:") .. "\n" .. table.concat(top, "\n")
    text.money = paint("money", bold(U.money(U.coins()) .. " xu")) .. "\n" .. paint("good", bold("+" .. U.money(Garden.income()) .. "/giây"))
    text.count = string.format("Nhổ %d  •  giữ %d  •  bán %d  •  pet %d", S.pulls, S.kept, S.sold, S.hatched)
    text.best = "Xịn nhất: " .. (S.best and paint("money", S.best.text) or paint("dim", "chưa có"))
    local mult, name = Plan.weatherMult()
    text.weather = "Thời tiết: " .. (mult > 1 and paint("info", string.format("%s x%d", name, mult)) or paint("dim", "trời quang"))
    local gn, gg, gj = Do.gens()
    text.gens = string.format("Có %s hạt: %s, %s", bold(gn), paint("good", #gg .. " tốt"), paint("dim", #gj .. " rẻ"))
    text.wild = S.wildText
    text.fruit = string.format("Trong túi: %s  •  đã cho ăn: %d", bold((U.fruits())), S.fed)
    local kind, why = Do.pickEgg()
    text.egg = (kind and "Sẽ mua " .. bold(kind.Name) or paint("dim", "Chưa mua trứng")) .. "\n" .. paint("dim", why)
    local rows = {}
    for i = 1, State.Data.holesUnlocked or 0 do
        local h, egg = Garden.plant(i), Garden.egg(i)
        if h then
            local due, left = Plan.due(h, i)
            table.insert(rows, string.format("%d. %s  %s  %s", i, Config.Seeds[h.tier] and Config.Seeds[h.tier].Key or "?",
                paint("info", "x" .. Formula.GrowLuck(Formula.HoleLayer(h), Garden.elapsed(h))),
                not Garden.mine(h, i) and paint("dim", "cây Gen, giữ") or due and paint("good", "nhổ được") or "còn " .. U.clock(left / plan.speed)))
        elseif egg then
            table.insert(rows, string.format("%d. Trứng  %s", i, paint("info", "x" .. EggKinds.Luck(egg.kind, Garden.elapsed(egg)))))
        else
            table.insert(rows, paint("dim", i .. ". Trống"))
        end
    end
    text.holes = table.concat(rows, "\n")
    text.log = #S.events > 0 and table.concat(S.events, "\n") or paint("dim", "Chưa có gì")
    regain()
    for key, value in pairs(text) do
        put(key, value)
    end
end)
section("Settings", function()
    SaveManager:SetLibrary(Library)
    SaveManager:IgnoreThemeSettings()
    SaveManager:SetIgnoreIndexes({ "MenuKeybind", "PASFarm", "PASCode" })
    SaveManager:SetFolder("ZoneHub/" .. GAME_KEY)
    SaveManager:BuildConfigSection(tabs.set)
    ThemeManager:ApplyToTab(tabs.set)
    local _, saved = ThemeManager:GetDefaultTheme()
    if not saved then       -- nguoi dung da luu theme rieng thi de yen
        Library.Options.ThemeManager_ThemeList:SetValue(THEME_NAME)
    end
end)
section("nap cau hinh", function() SaveManager:LoadAutoloadConfig() end)
task.defer(function() genv[READY_KEY] = true end)

regain()
pcall(function()
    Library:Notify({ Title = "ZoneHub", Description = GAME_TITLE .. " đã tải xong! Gạt BẬT FARM để bắt đầu.", Time = 6 })
end)
