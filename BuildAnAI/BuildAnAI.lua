-- BuildAnAI.lua -- hub cho Build an AI (PlaceId 125668991074299)
--   loadstring(readfile("BuildAnAI/BuildAnAI.lua"))()
--
-- Moi hanh dong di qua RemoteFunction "RF/<Ten>" trong ReplicatedStorage.Shared.RBXUtil.Net, tra ve ok, ma, chu
-- (MonitorController:493-592). Hub hoi truoc bang ham kiem tra cua chinh game roi moi goi server.
-- Viet tu dump 29/12/2026, chay that lan dau cung ngay: xem BUILDANAI_NOTES.md muc "Da do" va "Chua do".

local VERSION = "0.21"
local GAME_KEY, GAME_TITLE = "BAI", "Build an AI"
local GEN_KEY, SG_KEY = "__ZH_" .. GAME_KEY .. "_GEN", "__ZH_" .. GAME_KEY .. "_SG"
local READY_KEY = "ZH_" .. GAME_KEY .. "_CONFIG_READY"

---------------------------------------------------------------------
-- 0. GENERATION GUARD -- chiu duoc inject lai nhieu lan
---------------------------------------------------------------------
local genv = (typeof(getgenv) == "function") and getgenv() or _G
genv.BAIH = genv.BAIH or {}
local HUB = genv.BAIH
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
-- 1. CONFIG -- ghi de bang getgenv().BAIH_CONFIG = { khoa = gia tri }
---------------------------------------------------------------------
local Cfg = {
    dealLen = "auto",       -- "auto" = hop dong them nhieu tien nhat; hoac Quick / Standard / Long
    buyGroup = "Gpu",
    buyItem = "",
    buyQty = 1,
    jobPct = 50,            -- tho dien: chi goi khi gia khong qua tung nay % tien
    santaPct = 50,          -- mon cua Santa: chi mua khi gia khong qua tung nay % tien
    santaKind = "card",     -- card = chi card giang sinh | deal = ca do giam gia | all = moi thu
    upPct = 50,             -- nang card: chi mua khi gia khong qua tung nay % tien
    keepCash = 0,           -- nghin do luon giu lai, hub khong bao gio tieu toi
    sellMax = 0,            -- nghin do: khong tu ban linh kien dat hon muc nay; 0 = khong gioi han
    maxRigs = 0,            -- so may toi da; 0 = khong gioi han
    trainBack = 10,         -- gio: chi huan luyen khi tien mat di vi huan luyen duoc doi moi bu lai trong tung nay gio
    buildPct = 80,          -- rap may moi: tieu toi da tung nay % tien cho mot dan
    workEvery = 3,          -- xuong Santa: ra ngoai roi thi tung nay phut quay lai mot lan
    workWait = 45,          -- xuong Santa: chiu cho toi da tung nay giay de mua mon loi hon
    frostBuy = "auto",      -- Frost Shop: auto = 2 card Ice Halo truoc (gioi han 2 lan ca mua), roi 5 phut thu nhap; hoac Cards / Cash5 / Crate
}
for k, v in pairs(genv.BAIH_CONFIG or {}) do
    if Cfg[k] ~= nil then
        Cfg[k] = v
    end
end

-- Cong tac. farm la cong tac tong; rewards va antiAfk chay ca khi farm tat.
local Pick = {
    farm = false,
    smart = true,           -- FARM tu lo het: bat kem moi viec trong AUTO, khong can gat tung nut (nguoi dung yeu cau 29/12)
    train = true, glitch = true, power = true, breaker = true, dealTake = true, dealSign = true,
    dealSkip = false,       -- bo thu khong du diem: game doi thu moi sau 5 phut
    openBox = false,        -- mo thung la do bay ra san: nguoi dung tu bat
    flat = false,
    sell = false,           -- ban la mat do: mac dinh tat
    move = false,           -- tu chuyen nha khi du tien: ton nhieu tien, moi day bi rut, nguoi dung tu bat
    job = false,            -- goi tho dien ton tien va lam ban lo dien trong luc lam
    wire = true,            -- cam day dien, day mang con ho cho may
    wireBuy = true,         -- day ngan qua / het day thi mua 1 soi (6-18 do): thieu day la ca nha khong ra tien
    door = true,            -- mo cua ban cong / cua garage khi may sap lam nong phong
    swapOld = false,        -- ban may yeu de lay dien va nhiet cho may chu N4: mat do, nguoi dung tu bat
    build = false,          -- tu mua va rap ca dan may: ton nhieu tien, nguoi dung tu bat
    row = false,            -- tu xep may thang hang: moi may bi be phai cam lai day, tat khoang mot phut
    cash = true,            -- dang de danh mua may thi tam dung huan luyen: ca suc may phuc vu khach, thu gap doi
    upgrade = false,        -- mua va lap card: chuoi lap chua do trong game, nguoi dung tu bat
    work = true,            -- xuong Santa dung tien rieng (Cheer), khong dung tien nha
    workStay = false,
    santa = false,          -- tieu tien that cua nha: nguoi dung tu bat
    rewards = true,
    quest = true,           -- nhiem vu Frost Pass: moi lan mua khong qua 3% tien, xong ban lai
    frost = false,          -- tieu Frostbytes: moi nguoi muon mua mot kieu, tu bat
    antiAfk = true,
}
-- Doc ON.x: nut rieng dang bat, hoac FARM + "Tu toi uu tat ca" dang bat va x nam trong AUTO. Ghi ON.x: chi doi nut rieng.
local AUTO = { build = true, upgrade = true, swapOld = true, sell = true, flat = true, job = true, move = true, frost = true, codes = true }
local ON = setmetatable({}, {
    __index = function(_, k)
        return Pick[k] or AUTO[k] and Pick.farm and Pick.smart or false
    end,
    __newindex = function(_, k, v)
        Pick[k] = v
    end,
})

---------------------------------------------------------------------
-- 2. DICH VU, LOG
---------------------------------------------------------------------
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local LP = Players.LocalPlayer

local S = {
    status = "chờ", events = {}, runs = 0, fixed = 0, deals = 0, dealCash = 0, levels = 0, letters = 0, sold = 0,
    workText = "Chưa vào xưởng", dealText = "Chưa có thư", startedAt = os.clock(), rest = {}, tries = {},
}

local function log(...)
    local parts = table.pack(...)
    for i = 1, parts.n do
        parts[i] = tostring(parts[i])
    end
    local line = table.concat(parts, " ", 1, parts.n)
    print("[BuildAnAI] " .. line)
    table.insert(S.events, os.date("%H:%M:%S") .. " " .. line)
    while #S.events > 9 do
        table.remove(S.events, 1)
    end
end

-- require module / goi ham cua game co the ha quyen cua luong; lay lai truoc khi dung UI.
local okIdent, IDENT = pcall(function() return getthreadidentity() end)
local function regain()
    if okIdent and IDENT then
        pcall(function() setthreadidentity(IDENT) end)
    end
end

local netFolder = RS:FindFirstChild("Shared") and RS.Shared:FindFirstChild("RBXUtil") and RS.Shared.RBXUtil:FindFirstChild("Net")
if game.PlaceId ~= 125668991074299 and not (netFolder and netFolder:FindFirstChild("RF/TrainingIntent")) then
    local text = "Script này chỉ dùng cho game Build an AI."
    warn("[BuildAnAI] " .. text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", { Title = GAME_TITLE, Text = text, Duration = 8 })
    end)
    return
end
local okMod, Mod = pcall(function()
    local shared = RS:WaitForChild("Shared", 20):WaitForChild("Core", 20)
    local balance = RS:WaitForChild("Balancing", 20):WaitForChild("Core", 20)
    local init = LP:WaitForChild("PlayerScripts"):WaitForChild("Client", 20):WaitForChild("Init", 20)
    return {
        init = init,
        Data = require(init.Data.DataController),
        Sites = require(init.UI.Hud.HudSites),
        Training = require(shared.Training),
        Deals = require(shared.Deals),
        Economy = require(shared.Economy),
        Machine = require(shared.Machine),
        SellList = require(shared.SellList),
        LotAccess = require(shared.LotAccess),
        Contractor = require(shared.Contractor),
        Moving = require(shared.Moving),
        MoveData = require(balance.Moving),
        DealData = require(balance.Deals),
        Codes = require(balance.Codes),
        Leads = require(balance.Cables).Cables,
        Groups = require(balance.Shop).Groups,
        Heat = require(balance.Heat),
        Handling = require(shared.Handling),
    }
end)
regain()
if not okMod then
    warn("[BuildAnAI] Khong nap duoc module cua game: " .. tostring(Mod))
    return
end
-- Cac phan su kien co the bi go khoi game sau mua le: thieu thi chi tat phan do.
local function optional(name, fn)
    local ok, m = pcall(fn)
    regain()
    if not ok then
        log("khong co phan " .. name .. " trong ban game nay")
        return nil
    end
    return m
end
Mod.Workshop = optional("xuong Santa", function() return require(RS.Shared.Core.Workshop) end)
Mod.Rack = optional("tu may chu", function() return require(RS.Shared.Core.Rack) end)
Mod.WorkWorld = optional("ban do xuong", function() return require(RS.Balancing.Core.WorkshopWorld) end)
Mod.WorkCtl = optional("cua xuong", function() return require(Mod.init.World.WorkshopController) end)
Mod.Season = optional("Frost Pass", function() return require(RS.Shared.Core.Season) end)
Mod.DecorLine = optional("den trang tri", function() return require(RS.Shared.Core.DecorLine) end)
Mod.Santa = optional("Santa", function() return require(RS.Shared.Core.Santa) end)
local Training, Deals, Economy, Machine = Mod.Training, Mod.Deals, Mod.Economy, Mod.Machine

---------------------------------------------------------------------
-- 3. TIEN ICH
---------------------------------------------------------------------
local U = {}

function U.save()
    local ok, r = pcall(function() return Mod.Data:GetLocalData() end)
    return ok and r and r.Data or nil
end
do
    local t0 = os.clock()
    while not U.save() and os.clock() - t0 < 20 do
        task.wait(0.3)
    end
    regain()
    if not U.save() then
        warn("[BuildAnAI] Game chua gui du lieu. Vao han trong game roi chay lai.")
        return
    end
end

function U.attr(name)
    return LP:GetAttribute(name)
end
function U.num(name)
    return tonumber(LP:GetAttribute(name)) or 0
end
function U.now()
    return workspace:GetServerTimeNow()
end
function U.cash()
    local d = U.save()
    return d and d.Economy and tonumber(d.Economy.Cash) or 0
end
function U.tier()
    return Mod.Sites.StreetTier(U.save())
end
function U.home()
    return Mod.LotAccess.HomeId()
end
function U.train()
    local d = U.save()
    return Training.Read(d and d.Training)
end

-- Nghi giua cac viec: rest(viec, giay) thi ready(viec) la false cho toi het gio.
local function ready(key)
    return (S.rest[key] or 0) <= os.clock()
end
local function rest(key, sec)
    S.rest[key] = os.clock() + sec
end

-- Goi RF/<name>, toi da 10 giay. Tra ve ok, ma hoac du lieu, chu bao loi.
function U.call(name, ...)
    local remote = netFolder and netFolder:FindFirstChild("RF/" .. name)
    if not remote then
        return false, "Missing", "game khong co " .. name
    end
    local args, res = table.pack(...), nil
    task.spawn(function()
        res = table.pack(pcall(function()
            return remote:InvokeServer(table.unpack(args, 1, args.n))
        end))
    end)
    local t0 = os.clock()
    while not res and os.clock() - t0 < 10 do
        task.wait()
    end
    task.wait(0.15)
    if not res then
        return false, "NoAnswer", "server khong tra loi"
    end
    if not res[1] then
        return false, "Error", tostring(res[2])
    end
    if type(res[2]) == "table" then     -- CrateIntent, RedeemCodeRF tra thang mot bang
        return res[2].Ok == true or res[2].ok == true or res[2].Success == true, res[2], res[2].Code
    end
    if res[2] ~= true and res[3] == "HandsFull" then       -- Do.tidy tim mon dang cam va dat xuong
        S.full = S.full or os.clock()
    end
    return res[2] == true, res[3], res[4]
end
function U.why(code, text)
    if type(text) == "string" and text ~= "" then
        return text
    end
    return type(code) == "table" and "bi tu choi" or tostring(code)
end

function U.hrp()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end
-- Dang ngoi may, lai xe hay cam do thi hub khong giat nhan vat di.
function U.busy()
    local c = LP.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    if not h or h.Health <= 0 then
        return "Dead"
    end
    return h.SeatPart and "Seat" or U.attr("InDrive") ~= nil and "InDrive" or U.attr("InScreen") == true and "InScreen" or U.attr("InFrame") == true and "InFrame"
        or U.attr("InFocus") ~= nil and "InFocus" or nil
end
function U.free()
    return U.busy() == nil
end
function U.tele(pos)
    if not U.free() then
        return false
    end
    LP.Character:PivotTo(CFrame.new(pos))
    task.wait(0.35)     -- cho server nhan vi tri moi
    return true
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
    sec = math.max(0, math.floor(tonumber(sec) or 0))
    if sec >= 3600 then
        return string.format("%dh%02dm", math.floor(sec / 3600), math.floor(sec % 3600 / 60))
    end
    return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

-- Moi mon do cua minh: the "Part" + attribute Owner (Store_Sell:356-459).
function U.parts(test)
    local list, me = {}, U.home()
    for _, m in ipairs(CollectionService:GetTagged("Part")) do
        if m:GetAttribute("Owner") == me and type(m:GetAttribute("Uid")) == "string" and (not test or test(m)) then
            table.insert(list, m)
        end
    end
    return list
end
function U.purse()        -- tien duoc phep tieu
    return math.max(0, U.cash() - (tonumber(Cfg.keepCash) or 0) * 1000)
end
function U.shopCtx()
    local d = U.save()
    return { Gen = U.train().Gen, Premises = U.tier(), Cash = U.cash(), Pending = #(d.Economy.Orders or {}), HandBuilt = d.HandBuilt or {},
        Orbit = U.attr("OrbitOpen") == true or nil }
end

---------------------------------------------------------------------
-- 4. XUONG SANTA (WorkshopIntent) -- mini game treo may, tien rieng la Cheer
---------------------------------------------------------------------
local Work = {}

function Work.raw()
    local d = U.save()
    return Mod.Workshop and Mod.Workshop.Read(type(d.Workshop) == "table" and d.Workshop["W26"] or nil)
end
function Work.view()
    if not (Mod.Workshop and Mod.WorkCtl and Mod.WorkWorld) then
        return nil
    end
    return Mod.Workshop.View(Work.raw(), { Now = Mod.WorkCtl.Now(), On = Mod.WorkCtl.IsOn(), UserId = LP.UserId,
        Building = U.attr("WorkshopBuilding"), Open = U.attr("WorkshopOpen"), Holding = false })
end
function Work.inside()
    return Mod.WorkCtl ~= nil and Mod.WorkCtl.State() == "In"
end
function Work.enter()
    if Work.inside() then
        return true
    end
    if not U.free() then
        return false
    end
    Mod.WorkCtl.Enter("Door")
    local t0 = os.clock()
    while not Work.inside() and os.clock() - t0 < 15 and alive() do
        task.wait(0.25)
    end
    task.wait(0.5)
    return Work.inside()
end
function Work.leave()
    if not Work.inside() then
        return
    end
    Mod.WorkCtl.Leave()
    local t0 = os.clock()
    while Mod.WorkCtl.State() ~= "Out" and os.clock() - t0 < 20 and alive() do
        task.wait(0.25)
    end
    task.wait(1)        -- server dua nhan vat ve nha cham hon trang thai (log 29/12 17:10:06 "Too far away")
end
-- Diem dung trong phong, toa do goc la cho cua minh (WorkshopWorld.Slots). Server chi nhan trong 24 studs.
function Work.stand(p)
    local slot = Mod.WorkWorld.Slots[U.attr("WorkshopSlot") or 0]
    local r = U.hrp()
    if not slot or not r then
        return
    end
    local pos = Vector3.new(slot[1] + p[1], slot[2] + 3.2, slot[3] + p[3])
    if (r.Position - pos).Magnitude > 9 then
        U.tele(pos)
    end
end
function Work.bay(i)
    local b = Mod.WorkWorld.Bays[i]
    return { b.At[1] + b.Front[1] * 5, 0, b.At[3] + b.Front[3] * 5 }
end

-- Viec nen lam tiep: { ten lenh, tham so..., at = cho dung, key = khoa nghi khi bi tu choi }
function Work.next(v)
    local W = Mod.WorkWorld
    local function take(job)
        job.key = "work" .. job[1] .. tostring(job[2])
        return ready(job.key) and job or nil
    end
    local job
    if v.Goal.Ready then
        local b = W.Bells[v.Goal.K]
        job = take({ "Ring", v.Goal.K, at = { b[1], 0, b[3] - 4 } })
        if job then return job end
    end
    if v.Phase ~= "Live" then       -- het dot thi chi con nhan qua
        return v.SockReady and take({ "Sock", v.SockReady, at = { 10, 0, 23 } }) or nil
    end
    if (v.Crate or 0) ~= 0 then
        job = take({ "Set", v.Crate, at = Work.bay(v.Crate) })
        if job then return job end
    end
    if v.Desk.Open and v.Desk.N > 0 then
        -- Deck tra thu tu ba mon qua; mon so 1 trong WorkshopLetters la mon dung nguoi viet thu xin.
        local _, order = Mod.Workshop.Deck(LP.UserId, v.Desk.Done)
        job = take({ "Answer", v.Desk.Done, table.find(order, 1), at = { -10.5, 0, 6 } })
        if job then return job end
    end
    local sock = v.SockReady and take({ "Sock", v.SockReady, at = { 10, 0, 23 } })     -- tat co the do them thu, nen doc thu truoc
    if sock then return sock end
    for _, b in ipairs(v.Board) do
        -- Yeu tinh coi phong lam ca phong nhanh gap doi: thue ngay. Do phu chi mua khi re so voi tien dang co.
        -- Foreman chi de bam mot nut nang ca phong, hub khong can.
        if b.State == "Buy" and b.Id ~= "Foreman" and (string.find(tostring(b.Does), "twice", 1, true) or b.Price <= v.Cheer * 0.25) then
            job = take({ "Hire", b.Id, at = { -8, 0, 25 } })
            if job then return job end
        end
    end
    -- Rate tinh theo phut (Workshop.lua Text.Rate "a minute"). Mua may moi / nang cap: mon nao hoan von nhanh nhat. Chua du tien ma sap du thi cho.
    local best, now = nil, nil
    local function weigh(j, cost, gain)
        if not (cost and gain and cost > 0 and gain > 0) or not take(j) then
            return
        end
        j.roi, j.cost = gain / cost, cost
        if not best or j.roi > best.roi then best = j end
        if cost <= v.Cheer and (not now or j.roi > now.roi) then now = j end
    end
    for h, hall in ipairs(v.Halls) do
        if hall.Open then
            if hall.Order.Can or hall.Order.Why == "Short" then
                local p = W.Posts[h]
                weigh({ "Order", h, at = { p[1], 0, p[3] - 3 } }, hall.Order.Cost, Mod.Workshop.MachineRate(h, 1) * hall.Mult)
            end
            for _, b in ipairs(hall.Bays) do
                if b.Up.Can or b.Up.Why == "Short" then
                    weigh({ "Level", b.Bay, b.Level, at = Work.bay(b.Bay) }, b.Up.Cost, b.Up.Gain)
                end
            end
        end
    end
    if best and best ~= now and (best.cost - v.Cheer) / math.max(v.Rate / 60, 0.001) <= Cfg.workWait then
        return nil, best
    end
    return now, best
end

local WORK_NAME = { Ring = "rung chuông", Sock = "mở tất quà", Set = "đặt máy", Answer = "trả lời thư", Hire = "thuê yêu tinh", Order = "mua máy",
    Level = "nâng máy" }
function Work.act(job)
    Work.stand(job.at)
    local ok, code, text = U.call("WorkshopIntent", table.unpack(job, 1, 3))
    if ok then
        S.status = "xưởng Santa: " .. WORK_NAME[job[1]]
        if job[1] == "Level" then
            S.levels = S.levels + 1
        elseif job[1] == "Answer" then
            S.letters = S.letters + 1
        else
            log("xuong:", job[1], job[2])
        end
    elseif code == "Busy" then
        task.wait(1)
    else
        rest(job.key, 20)
        log("xuong:", job[1], job[2], "tu choi:", U.why(code, text))
    end
    return ok, code
end

function Work.run()
    if not ON.work or not ready("work") or not Mod.WorkCtl or not Mod.WorkCtl.IsOn() then
        return
    end
    local v = Work.view()
    if not v or v.Phase ~= "Live" and v.Phase ~= "Claim" then
        S.workText = "Xưởng đang đóng"
        rest("work", 60)
        return
    end
    if not v.Fresh and not Work.next(v) and not (ON.workStay and not Work.inside()) then
        if Work.inside() and not ON.workStay and ready("workIn") then
            Work.leave()
            rest("work", Cfg.workEvery * 60)
        end
        return
    end
    if not Work.inside() then       -- dung ngoai thi server tra NotIn (do 29/12)
        S.status = "vào xưởng Santa"
        if not Work.enter() then
            rest("work", 120)
            log("khong vao duoc xuong Santa, thu lai sau 2 phut")
            return
        end
        rest("workIn", 45)      -- vao roi thi o lai it nhat 45 giay, khong ra vao lien tuc
    end
    local t0 = os.clock()
    while alive() and ON.farm and ON.work and os.clock() - t0 < 30 and (U.attr("Glitch") or "") == "" do
        v = Work.view()
        local job = v and Work.inside() and Work.next(v)
        if not job then
            break
        end
        Work.act(job)
        task.wait(0.25)
    end
end

---------------------------------------------------------------------
-- 5. VIEC O NHA
---------------------------------------------------------------------
local Do = {}

-- Goi lenh; server bao dung xa thi lai gan mon do, goi lai mot lan roi ve cho cu.
function Do.near(model, name, ...)
    local ok, code, text = U.call(name, ...)
    if ok or (code ~= "TooFar" and code ~= "Far") or not model or not model.Parent or not U.free() then
        return ok, code, text
    end
    Work.leave()
    local r = U.hrp()
    local back = r and r.Position
    for _ = 1, 3 do
        if not back or not U.tele(model:GetPivot().Position + Vector3.new(0, 3, 4)) then
            break
        end
        ok, code, text = U.call(name, ...)
        if ok or (code ~= "TooFar" and code ~= "Far") then
            break
        end
        task.wait(1)
    end
    if back then
        U.tele(back)
    end
    return ok, code, text
end

function Do.trainCtx()
    local d = U.save()
    return { Tier = U.tier(), Tiers = Mod.Sites.Tiers(LP, d), Order = Mod.MoveData.Order, Orbit = U.attr("OrbitOpen") == true or nil }
end
-- Luc huan luyen, nua suc may khong ra tien (Training.Rates:788-805). Con dang gom tien mua may va dot nay con lau (hon 1 gio)
-- thi dung lai cho ca suc may di phuc vu khach.
function Do.hold(tr)
    local c = U.num("SiteCompute")
    S.trainHold, S.trainHome = nil, nil
    if not ON.cash or c <= 0 then
        return false
    end
    local function rates(paused)
        local t = table.clone(tr)
        t.Run = table.clone(tr.Run)
        t.Run.Paused = paused
        return Training.Rates(t, { Compute = c })
    end
    local go, stop = rates(false), rates(true)
    if (go.SecondsLeft or 0) <= 3600 then
        return false
    elseif (S.build or S.saving or S.upSaving or S.needPower and S.splitWhy) and stop.IncomePerMinute > go.IncomePerMinute * 1.3 then
        return true
    end
    -- Dang gom tien mua Hall 9 va con khong qua 2 gio: don ca suc may ra tien, sang nha moi may manh hon nhieu thi huan luyen cung nhanh hon.
    -- Do 30/12: huan luyen 553K/phut, tam dung 1,32M/phut. Tu 50.000 TF (gap doi tran Gen 5) thi go = stop, huan luyen mien phi nen lai chay.
    local tier, price = nil, nil
    if ON.move then
        tier, price = Do.nextHome()
    end
    local short = tier == "BigWarehouse" and price and price + 25e6 - U.purse() or 0
    if short > 0 and stop.IncomePerMinute > go.IncomePerMinute * 1.05 and short / stop.IncomePerMinute <= 120 then
        S.trainHome = true
        return true
    end
    -- Hoa von: tien mat di trong ca dot / tien them moi phut khi xong doi moi. Do 30/12: Gen 6 o 22.761 TF mat 9 gio, phai hon 30 gio moi hoa.
    -- Suc may vuot tran cua doi hien tai thi phan du huan luyen mien phi (Training.Rates:794), nen may cang nhieu cang som dang.
    local t = table.clone(tr)
    t.Gen, t.Run = tr.Run.Gen or tr.Gen + 1, table.clone(tr.Run)
    t.Run.Active = false
    local cost = (stop.IncomePerMinute - go.IncomePerMinute) * go.SecondsLeft / 60
    local gain = Training.Rates(t, { Compute = c }).IncomePerMinute - stop.IncomePerMinute
    if cost <= 0 or gain <= 0 then
        return false
    end
    local hours = cost / gain / 60
    if hours > Cfg.trainBack * (tr.Run.Paused and 0.9 or 1) then       -- 0.9: khoi bat tat lien tuc quanh nguong
        S.trainHold = hours
        return true
    end
    return false
end
function Do.train()
    if not ON.train or not ready("train") then
        return
    end
    rest("train", 3)
    local tr = U.train()
    if tr.Run.Active then
        local hold = Do.hold(tr)
        if hold ~= (tr.Run.Paused == true) then
            local ok, code, text = U.call("TrainingIntent", "PauseRun", hold)
            log(hold and (S.trainHold and string.format("tam dung huan luyen, phai %.0f gio moi hoa von:", S.trainHold) or S.trainHome and "tam dung huan luyen de gom tien mua Hall 9:" or "tam dung huan luyen de gom tien mua may:") or "chay tiep huan luyen" .. (ON.cash and ":" or " (nut tam dung dang tat):"), ok and "xong" or U.why(code, text))
            rest("train", 60)
        end
        return
    end
    local can, code, text = Training.CanStart(tr, Do.trainCtx())
    if not can then
        S.trainWait = code == "Waits" and tostring(text) or nil
        rest("train", 20)
        return
    end
    S.trainWait = nil
    if U.num("SiteCompute") <= 0 then
        rest("train", 10)       -- chua co may nao chay thi dung bat dau
        return
    end
    local ok, code2, text2 = U.call("TrainingIntent", "StartRun")
    if ok then
        S.runs = S.runs + 1
        log("bat dau huan luyen Gen " .. (tr.Gen + 1))
    else
        log("chua huan luyen duoc:", U.why(code2, text2))
    end
    rest("train", ok and 5 or 30)
end

function Do.panels()
    local list, me = {}, U.home()
    for _, m in ipairs(CollectionService:GetTagged("Interactable")) do
        if m:GetAttribute("Kind") == "Panel" and m:GetAttribute("Owner") == me then
            table.insert(list, m)
        end
    end
    return list
end
-- Su co luc thi: sua trong 25 giay thi diem len (Training.lua:1031-1057).
function Do.glitch()
    local kind = U.attr("Glitch")
    if kind == nil or kind == "" or not ON.glitch or not ready("glitch") then
        return
    end
    rest("glitch", 1.5)
    if kind == "PowerBlip" then
        local target = tonumber(U.attr("GlitchTarget"))
        local panel = Do.panels()[1]
        for _, p in ipairs(Do.panels()) do
            if target and p:GetAttribute("Breaker" .. target .. "On") ~= nil then
                panel = p
            end
        end
        S.status = "sửa cầu dao"
        local ok, code, text = Do.near(panel, "BreakerIntent", target, true)
        if ok then
            S.fixed = S.fixed + 1
        end
        log("su co cau dao " .. tostring(target) .. ":", ok and "da bat lai" or U.why(code, text))
    elseif S.cordAt ~= U.attr("GlitchAt") then
        -- Thu tu cam lai; khong duoc thi dua nguoi choi toi noi va bao.
        S.cordAt = U.attr("GlitchAt")
        S.rest.wire = nil
        if ON.wire and Do.wire() then
            S.fixed = S.fixed + 1
            log("su co day long: da cam lai")
            return
        end
        local plug = U.parts(function(m) return m:GetAttribute("Kind") == "Plug" and m:GetAttribute("Glitch") == true end)[1]
        log("su co: day bi long, cam lai trong 25 giay de len diem", plug and "" or "(khong thay dau day)")
        S.shout = "Có dây bị lỏng! Cắm lại trong 25 giây để lên điểm."
        if plug and U.free() then
            Work.leave()
            U.tele(plug:GetPivot().Position + Vector3.new(0, 3, 4))
        end
    end
end

-- Cau dao nhay: bat lai. Bat 3 lan ma van nhay la qua tai that, thoi khong co nua.
function Do.breakers()
    if not ON.breaker or not ready("breaker") then
        return
    end
    rest("breaker", 5)
    for _, p in ipairs(Do.panels()) do
        for name, value in pairs(p:GetAttributes()) do
            local id = tonumber(string.match(name, "^Breaker(%d+)On$"))
            local key = id and "cb" .. tostring(p:GetAttribute("Lot") or "") .. id
            if id and value == false and ready(key) and (S.tries[key] or 0) < 3 then
                S.tries[key] = (S.tries[key] or 0) + 1
                rest(key, 100)      -- game bat cho nguoi 90 giay (Premises.lua)
                local ok, code, text = Do.near(p, "BreakerIntent", id, true)
                log("bat lai cau dao " .. id .. ":", ok and "xong" or U.why(code, text))
                if S.tries[key] == 3 then
                    log("cau dao " .. id .. " nhay 3 lan: dang qua tai, hay bot may tren mach nay")
                end
            end
        end
    end
end

-- "Power" la nut dao: bam khi may dang chay se tat may. Chi bam khi may da tat lien tuc 20 giay.
function Do.power()
    if not ON.power or not ready("power") then
        return
    end
    rest("power", 4)
    S.off = S.off or {}
    local seen, now = {}, os.clock()
    for _, m in ipairs(U.parts(function(x) return x:GetAttribute("Kind") == "Case" end)) do
        local uid = m:GetAttribute("Uid")
        local bare = false      -- may trong tu Hall 9 chua du day: bam cung vo ich
        for _, p in ipairs(m:GetAttribute("Running") ~= true and m:GetAttribute("Rail") and Do.hall() and Do.ports(m) or {}) do
            bare = bare or p.role == "Sink" and not p.plug
        end
        if bare then
            S.tries["pw" .. uid] = nil
        elseif m:GetAttribute("Running") ~= true and not (S.build and S.build.uid == uid) and not (Do.isNode(m) and not m:GetAttribute("Rail")) then
            seen[uid] = S.off[uid] or now
            local key = "pw" .. uid
            if now - seen[uid] >= 20 and ready(key) then
                S.tries[key] = (S.tries[key] or 0) + 1
                -- Ca nha dang tat (vua chuyen nha) thi thu lai moi phut, de cam day xong la may len ngay.
                rest(key, U.num("SiteCompute") <= 0 and 60 or math.min(1800, 60 * 2 ^ S.tries[key]))
                if m:GetAttribute("Running") ~= true then
                    local ok, code, text = Do.near(m, "PartIntent", "Power", uid)
                    if not ok and string.find(tostring(text), "Too hot") then      -- phong nguoi la bat duoc, khong tinh la hong
                        S.tries[key] = S.tries[key] - 1
                        rest(key, 20)
                        if ready("hotLog") then
                            rest("hotLog", 120)
                            log("phong qua nong, cho nguoi roi bat may lai")
                        end
                    elseif code == "TooFar" or code == "Far" then      -- nguoi choi dang mo man hinh nen hub khong di toi duoc: khong phai loi cua may (do 30/12 00:27)
                        S.tries[key] = S.tries[key] - 1
                        rest(key, 15)
                    elseif ok then
                        log("bat may " .. tostring(m:GetAttribute("PartId")))
                    elseif S.tries[key] == 1 then
                        log("may " .. tostring(m:GetAttribute("PartId")) .. " chua bat duoc:", U.why(code, text))
                    end
                end
            end
        else
            S.tries["pw" .. uid] = nil      -- dang chay, hoac dang rap do
        end
    end
    S.off = seen
end

function Do.dealCtx(tr, state)
    local compute = U.num("SiteCompute")
    local r = Training.Rates(tr, { Compute = compute })
    return { Now = U.now(), Gen = tr.Gen, Grade = tr.Grade, Compute = compute, BasePay = r.BasePay, Cap = r.Cap, HasPass = false, Active = #state.Active }
end
-- Tien them moi phut neu ky: tien hop dong tru phan phuc vu bi muon mat (Postbox_Model:414-428).
function Do.dealGain(tr, state, quote)
    local compute, taken = U.num("SiteCompute"), Deals.Total(state.Active)
    local before = Training.Rates(tr, { Compute = compute, DealTF = taken })
    local after = Training.Rates(tr, { Compute = compute, DealTF = taken + quote.Size })
    return quote.Size * quote.Rate + after.IncomePerMinute - before.IncomePerMinute
end
function Do.deals()
    if not ready("deals") then
        return
    end
    rest("deals", 4)
    local tr = U.train()
    if not Deals.Unlocked(tr.Gen) then
        S.dealText = "Mở khi xong Gen " .. Mod.DealData.UnlockGen
        return
    end
    local state = Deals.Read(U.save().Deals)
    if ON.dealTake then
        for _, d in ipairs(state.Active) do
            if Deals.Done(d) and ready("deal" .. tostring(d.Id)) then
                rest("deal" .. tostring(d.Id), 30)
                local before = U.cash()
                local ok, code, text = U.call("DealIntent", "Collect", d.Id)
                if ok then
                    task.wait(0.5)
                    S.deals = S.deals + 1
                    S.dealCash = S.dealCash + math.max(0, U.cash() - before)
                end
                log("nhan tien hop dong:", ok and "+" .. U.money(U.cash() - before) or U.why(code, text))
                return
            end
        end
    end
    local ctx = Do.dealCtx(tr, state)
    local best, bestGain, open = nil, 0, 0
    for _, key in ipairs(Mod.DealData.Order) do
        local offer = state.Offers[key]
        if type(offer) == "table" then
            local can, code = Deals.CanSign(offer, ctx)
            if can then
                open = open + 1
                local gain = Do.dealGain(tr, state, Deals.Quote(offer, ctx))
                if (Cfg.dealLen == "auto" or Cfg.dealLen == key) and gain > bestGain and ready("sign" .. tostring(offer.N)) then
                    best, bestGain = offer, gain
                end
            elseif code == "Score" and ON.dealSkip and ready("skip" .. tostring(offer.N)) then
                rest("skip" .. tostring(offer.N), 120)
                local ok, c, text = U.call("DealIntent", "Skip", offer.N)
                log("bo thu khong du diem:", ok and "xong" or U.why(c, text))
                return
            end
        end
    end
    S.dealText = string.format("Đang làm %d/%d  •  %d thư ký được", #state.Active, Deals.Slots(false), open)
    if best and ON.dealSign then
        rest("sign" .. tostring(best.N), 60)
        local ok, code, text = U.call("DealIntent", "Sign", best.N)
        log("ky hop dong " .. tostring(best.Length) .. ":", ok and "them ~" .. U.money(bestGain) .. "/phut" or U.why(code, text))
    end
end

function Do.boxes()
    if not (ON.openBox or ON.flat) or not ready("boxes") or S.build then       -- dang rap thi de hub tu mo dung thung can
        return
    end
    rest("boxes", 6)
    local covered = {}
    for _, m in ipairs(U.parts()) do
        if type(m:GetAttribute("On")) == "string" then
            covered[m:GetAttribute("On")] = true
        end
    end
    for _, uid in ipairs(ON.sell and Do.sellList() or {}) do      -- sap ban nguyen thung, khoi mo
        covered[uid] = true
    end
    local done = 0
    for _, m in ipairs(U.parts(function(x) return x:GetAttribute("Kind") == "Box" and x:GetAttribute("State") == "Loose" and x:GetAttribute("Flat") ~= true end)) do
        local uid = m:GetAttribute("Uid")
        -- Den trang tri, cuon cap: phai mang toi tuong / dau day moi mo duoc (Handling.lua DecorBox, FiberDrum).
        local inner = Machine.Part(tostring(m:GetAttribute("Contains")))
        local sealed = inner and (inner.Kind == "Decor" or inner.Kind == "Fiber" or inner.Kind == "Furnish")
        local verb = m:GetAttribute("Open") ~= true and ON.openBox and not sealed and "OpenBox" or m:GetAttribute("Open") == true and ON.flat and (tonumber(m:GetAttribute("Count")) or 0) <= 0 and (m:GetAttribute("Content") or "") == "" and "Flatten" or nil
        if verb and not covered[uid] and done < 4 and ready("box" .. uid) and not string.find(tostring(m:GetAttribute("PartId")), "Container") then
            done = done + 1
            rest("box" .. uid, 120)
            local ok, code, text = Do.near(m, "PartIntent", verb, uid)
            if code == "TooFar" then
                rest("box" .. uid, 15)
            end
            log(verb == "OpenBox" and "mo thung" or "gap thung", tostring(m:GetAttribute("Contains") or m:GetAttribute("PartId")) .. ":", ok and "xong" or U.why(code, text))
        end
    end
end

-- Hall 9: don lon ve trong container o ben xe, ben trong co kien boc nilon. Chua mo lop ngoai thi server tu choi moi mon ben trong
-- ("Open the container first", GrabController:8415-8454, 9494-9563). Mo bang OpenBox gui dung uid cua lop ngoai; container rong tu di sau 30 giay.
function Do.crates()
    if not ON.build or S.held or not ready("crates") or not U.free() then
        return
    end
    rest("crates", 10)
    local list = U.parts(function(x)
        local id = tostring(x:GetAttribute("PartId"))
        return x:GetAttribute("Kind") == "Box" and x:GetAttribute("State") == "Loose" and x:GetAttribute("Open") ~= true and x:GetAttribute("Flat") ~= true
            and (string.find(id, "Container") or string.find(id, "Pallet")) and ready("crate" .. x:GetAttribute("Uid"))
    end)
    table.sort(list, function(a, b) return string.find(a:GetAttribute("PartId"), "Container") ~= nil and not string.find(b:GetAttribute("PartId"), "Container") end)
    local r = U.hrp()
    local back = #list > 0 and r and r.Position
    if not back then
        return
    end
    Work.leave()
    S.status = "mở container hàng"
    for i = 1, math.min(3, #list) do
        local x, ok, code, text = list[i], nil, nil, nil
        rest("crate" .. x:GetAttribute("Uid"), 60)
        for _, z in ipairs({ 4, 11, -11 }) do       -- canh kien, roi hai dau container (dai 19,4)
            U.tele((x:GetPivot() * CFrame.new(0, 2, z)).Position)
            ok, code, text = U.call("PartIntent", "OpenBox", x:GetAttribute("Uid"))
            if ok or code ~= "TooFar" then
                break
            end
        end
        log("mo " .. tostring(x:GetAttribute("PartId")) .. ":", ok and "xong" or tostring(code) .. " " .. U.why(code, text))
    end
    U.tele(back)
end

-- DON BE GIAO HANG. Gap thung xong bia van nam lai; be day thi server giu phan con lai cua don (B_Economy:98 "No room by your delivery pad").
-- Bia, vo thung rong: Take -> Gather (om them bia trong 6 stud, toi da 8) -> dung canh thung rac Building.RecycleBin -> Recycle (GrabController:7185, 7833).
function Do.building()
    local any = U.parts(function(x) return x:GetAttribute("State") == "Loose" end)[1]
    local ok, lot = pcall(function() return any and Mod.LotAccess.LotFor(any) end)
    return ok and lot and lot:FindFirstChild("Building") or nil
end
function Do.empties()
    local covered, list = {}, {}
    for _, m in ipairs(U.parts()) do
        if type(m:GetAttribute("On")) == "string" then
            covered[m:GetAttribute("On")] = true
        end
    end
    for _, m in ipairs(U.parts(function(x) return x:GetAttribute("Kind") == "Box" and x:GetAttribute("State") == "Loose" end)) do
        local flat, uid = m:GetAttribute("Flat") == true, m:GetAttribute("Uid")
        local id = tostring(m:GetAttribute("PartId"))
        local empty = m:GetAttribute("Open") == true and (tonumber(m:GetAttribute("Count")) or 0) <= 0 and (m:GetAttribute("Content") or "") == ""
        if (flat or empty) and not covered[uid] and not m:GetAttribute("Locked") and not string.find(id, "Pallet") and not string.find(id, "Container") and ready("bin" .. uid) then
            table.insert(list, { model = m, uid = uid, flat = flat })
        end
    end
    return list
end
function Do.clean()
    if not (ON.flat or ON.build or S.wantBin) or S.held or not ready("clean") or not U.free() then
        return
    end
    rest("clean", 10)
    local list = Do.empties()
    local waiting = #(U.save().Economy.Orders or {}) > 0
    if #list == 0 or #list < 3 and not waiting and not S.wantBin and not ready("cleanFew") then
        return
    end
    rest("cleanFew", 120)
    local house = Do.building()
    local bin, r = house and house:FindFirstChild("RecycleBin"), U.hrp()
    if not bin or not r then
        rest("clean", 300)
        log("don bia: khong thay thung rac trong nha")
        return
    end
    Work.leave()
    S.status = "dọn thùng rỗng"
    local back, gone, fails = r.Position, 0, 0
    for _, e in ipairs(list) do
        if not e.flat and fails < 3 then       -- gap truoc de om duoc nhieu tam mot lan
            local ok, code = Do.near(e.model, "PartIntent", "Flatten", e.uid)
            rest("bin" .. e.uid, ok and 1 or 60)
            fails = fails + ((ok or code == "AlreadyFlat") and 0 or 1)
        end
    end
    fails = 0
    for _ = 1, 5 do
        local e
        for _, x in ipairs(Do.empties()) do
            e = e or x.flat and x or nil
        end
        if not e or fails >= 2 or not alive() or (U.attr("Glitch") or "") ~= "" then
            break
        end
        local at = e.model:GetPivot().Position
        rest("bin" .. e.uid, 60)
        U.tele(at + Vector3.new(0, 2.5, 1.5))
        local ok, code, text = U.call("PartIntent", "Take", e.uid)
        if ok then
            S.held = { uid = e.uid, at = CFrame.new(at) }
            local more, n = U.call("PartIntent", "Gather", e.uid)
            local spot = bin:GetPivot().Position
            local d = Vector3.new(back.X - spot.X, 0, back.Z - spot.Z)
            U.tele(spot + (d.Magnitude > 1 and d.Unit * 3.5 or Vector3.new(0, 0, 3.5)) + Vector3.new(0, 1.5, 0))
            ok, code, text = U.call("PartIntent", "Recycle")
            if ok then
                S.held = nil
                gone = gone + 1 + (more and tonumber(n) or 0)
            end
        end
        if not ok then
            fails = fails + 1
            log("don bia:", tostring(code), U.why(code, text))
            if S.held then          -- tra xuong cho cu, khong duoc thi Do.tidy lo
                Do.go(at)
                Do.part("tra bia ve cho cu", at, "PutDown", e.uid, CFrame.new(at + Vector3.new(0, 0.1, 0)))
                break
            end
        end
    end
    U.tele(back)
    if gone > 0 then
        S.binned = (S.binned or 0) + gone
        log("don bia: vut " .. gone .. " thung rong")
    end
    rest("clean", fails > 0 and gone == 0 and 120 or 5)
end
-- DIEU HOA PHONG MAY (RoomAC, 45.000 do, tha 30.000 W, an 9.000 W va so W do cung thanh nhiet). Chi lam mat khi dung tren be
-- Building.CoolingPads (Attachment ten "Pad..."), cam o AcPad cua be do va bat cong tac (B_Store:353, RackView PadFor:2352, ThermoController:1390).
function Do.acs()
    local net, list = Do.net(), {}
    for _, m in ipairs(U.parts(function(x) return x:GetAttribute("Kind") == "RoomAC" end)) do
        local cord = m:FindFirstChild("Cord")
        local plug = cord and cord:FindFirstChild("EndA")
        local host = plug and Do.hostOf(net, plug)
        table.insert(list, { model = m, uid = m:GetAttribute("Uid"), plug = plug, on = m:GetAttribute("Powered") == true,
            pad = host and string.find(host.Name, "^AcPad") ~= nil })
    end
    return list, net
end
function Do.cool()
    S.cooling = false
    if not ON.build or not ready("cool") or not U.free() or S.held then
        return
    end
    rest("cool", 10)
    local kind = Mod.Heat and Mod.Heat.Cooling.RoomAC
    local list, net = Do.acs()
    local pads = {}
    for _, h in ipairs(kind and net.list or {}) do
        local id = string.find(h.Name, "^AcPad") and tonumber(h:GetAttribute("Circuit"))
        for _, p in ipairs(id and not net.dead[id] and Do.ports(h) or {}) do
            if p.role == "Source" and not p.plug and Do.room(net, id) >= kind.Draws and Do.room(net, 1) >= kind.Draws then
                table.insert(pads, p)
            end
        end
    end
    if Do.hall() then       -- khong co be RoomAC: tho gan may lam mat mai (Do.hallJob)
        local load, shed = Do.heat()
        S.coolWhy = shed * 0.95 - load < 2300 and "phòng gần tới mức nóng, chờ gắn máy làm mát mái" or nil
        return
    end
    local load, shed = Do.heat()
    local hot = shed * 0.95 - load < 2300        -- khong con cho cho mot may chu N4 nua
    if (S.acFails or 0) >= 3 then
        S.acFails = 0
        rest("acMove", 600)     -- chi nghi viec be va mua; dieu hoa da nam tren be ma tat thi van phai bat lai ngay
    end
    local function fail(why)
        if S.full then          -- tay dang ban, khong phai loi cua dieu hoa (do 29/12 22:45: tinh nham 3 loi roi nghi 10 phut, ca nha qua nhiet)
            S.coolWhy = "tay đang cầm đồ"
            return
        end
        S.acFails = (S.acFails or 0) + 1
        S.coolWhy = why
        log("dieu hoa: lan " .. S.acFails .. " chua xong")
    end
    for _, a in ipairs(list) do
        if a.pad and not a.on then
            if os.clock() - (S.acAt or -1e9) > 25 * 2 ^ math.min(S.swFails or 0, 4) then     -- Switch la nut dao: chi bam khi chac dang tat, cach nhau 25 giay, hong thi gian dan
                S.acAt, S.cooling = os.clock(), true
                local ok, code, text = Do.near(a.model, "PowerIntent", "Switch", a.uid)
                task.wait(1.5)
                local on = a.model:GetAttribute("Powered") == true
                log("bat dieu hoa:", ok and (on and "dang chay" or "da bam, chua thay chay") or tostring(code) .. " " .. U.why(code, text))
                S.swFails = on and 0 or (S.swFails or 0) + 1
                if on then
                    S.acFails, S.coolWhy, S.acBuy, S.rest.build = 0, nil, nil, nil
                else
                    fail("đã cắm điều hoà nhưng chưa bật được")
                end
            end
            return
        elseif not a.pad and a.plug and a.model:GetAttribute("State") == "Loose" and ready("acMove") then
            S.cooling = true
            return Do.padAc(a, pads, fail)
        end
    end
    if not hot then
        S.coolWhy = nil
        return
    elseif #pads == 0 or S.build or not ready("acMove") then
        return
    end
    local box = U.parts(function(x) return x:GetAttribute("Kind") == "Box" and x:GetAttribute("Contains") == "RoomAC" and x:GetAttribute("Open") ~= true end)[1]
    if box then
        S.cooling = true
        Work.leave()
        if not Do.unbox(box, "RoomAC") then
            fail("không mở được thùng điều hoà")
        end
        return
    elseif S.acBuy and os.clock() - S.acBuy < 1200 then
        S.coolWhy = "đã mua điều hoà, đang chờ giao"
        return
    end
    local ctx = U.shopCtx()
    if U.purse() * Cfg.buildPct / 100 < 180000 then      -- 45.000 dieu hoa + mot may chu de dung toi no
        ctx.Cash = 1e300
        S.coolWhy = Economy.CanBuy("RoomAC", 1, ctx) and "phòng đã nóng tới mức, đang để dành tiền mua điều hoà" or nil
        return
    end
    local ok, code, text = Economy.CanBuy("RoomAC", 1, ctx)
    if ok then
        ok, code, text = U.call("ShopIntent", "Buy", "RoomAC", 1)
        log("mua dieu hoa RoomAC:", ok and "xong, doi giao" or U.why(code, text))
    end
    S.acBuy = ok and os.clock() or nil
    S.coolWhy = ok and "đã mua điều hoà, đang chờ giao" or "chưa mua được điều hoà"
    rest("cool", ok and 15 or 120)
end
-- Dua dieu hoa len be con o trong gan nhat roi cam day.
function Do.padAc(a, pads, fail)
    local house = Do.building()
    local room = house and house:FindFirstChild("CoolingPads")
    local best, port, far
    for _, d in ipairs(room and room:GetDescendants() or {}) do
        if d:IsA("Attachment") and string.sub(d.Name, 1, 3) == "Pad" then
            for _, p in ipairs(pads) do
                local gap = (p.at - d.WorldPosition).Magnitude
                if not best or gap < far then       -- o nao gan be nao nhat thi la o cua be do
                    best, port, far = d, p, gap
                end
            end
        end
    end
    local body, r = Mod.Handling.RootOf(a.model), U.hrp()
    if not best or not body or not r then
        return fail("không thấy bệ đặt điều hoà còn trống")
    end
    Work.leave()
    S.status = "đặt điều hoà"
    local back, home, look = r.Position, a.model:GetPivot(), best.WorldCFrame.LookVector
    look = Vector3.new(look.X, 0, look.Z).Unit
    local at = best.WorldPosition + Vector3.new(0, body.Size.Y / 2, 0)
    local there = (Vector3.new(home.Position.X - at.X, 0, home.Position.Z - at.Z)).Magnitude < 0.6
    local ok = there
    if not there then
        log(string.format("dieu hoa: day toi be %s (%.0f,%.0f,%.0f), o %s cach %.1f stud", best.Name, at.X, at.Y, at.Z, port.host.Name, far))
        ok = Do.uncover(a.model)
        Do.go(home.Position)
        ok = ok and Do.part("nhac dieu hoa", home.Position, "Take", a.uid)
        if ok then
            local d = Vector3.new(back.X - at.X, 0, back.Z - at.Z)
            U.tele(best.WorldPosition + (d.Magnitude > 1 and d.Unit * 5 or look * 5) + Vector3.new(0, 2.5, 0))
            ok = Do.part("dat dieu hoa len be", nil, "PutDown", a.uid, CFrame.lookAt(at, at - look))
            if not ok then
                Do.go(home.Position)
                Do.part("tra dieu hoa ve cho cu", home.Position, "PutDown", a.uid, home)
            end
        end
    end
    if ok then
        S.rest["ac" .. a.uid] = nil
        ok = Do.cord({ key = "ac" .. a.uid, type = port.type, source = { a.plug, port }, toward = at })
    end
    U.tele(back)
    if not ok then
        fail("chưa đặt hoặc chưa cắm được điều hoà")
    end
    rest("cool", 3)
end
-- NANG CARD. May cua minh doc tu attribute MachineJson; thu lap bang chinh ham cua game (Machine.Seat / Compute) roi moi lam that.
function Do.cases(empty)
    local list = {}
    if empty then       -- ca vo may chua co mon nao (chua chac game co ghi MachineJson cho vo rong)
        for _, m in ipairs(U.parts(function(x) return x:GetAttribute("Kind") == "Case" and x:GetAttribute("State") == "Loose" and type(x:GetAttribute("MachineJson")) ~= "string" end)) do
            local ok, machine = pcall(Machine.New, m:GetAttribute("PartId"), m:GetAttribute("Uid"))
            if ok and machine then
                table.insert(list, { model = m, uid = m:GetAttribute("Uid"), machine = machine, on = m:GetAttribute("Running") == true })
            end
        end
    end
    for _, m in ipairs(U.parts(function(x) return x:GetAttribute("Kind") == "Case" and type(x:GetAttribute("MachineJson")) == "string" end)) do
        local ok, machine = pcall(function() return Machine.Deserialise(HttpService:JSONDecode(m:GetAttribute("MachineJson"))) end)
        if ok and type(machine) == "table" and machine.Case then
            table.insert(list, { model = m, uid = m:GetAttribute("Uid"), machine = machine, on = m:GetAttribute("Running") == true })
        end
    end
    return list
end
-- DAY. Cho cam = model tag PortHost (HostKind Machine / Outlet / Router / PowerStrip), moi cong la Attachment "Port_<ten>" co
-- PortType, PortRole, Plugged = Uid cua dau day (CableController:4389, 4697-4718). Dau day = Kind "Plug", nam trong model day, ten EndA / EndB.
Do.SOURCE = { Outlet = true, Router = true, PowerStrip = true, DropSplitter = true, DryerSplitter = true, NetSwitch = true }
-- HALL 9 (BigWarehouse). Dien cua tu lay tu o "Tap<o>" tren dau tu (HostKind Outlet), mang tu hop "NetP..." (HostKind Router, HallCardController:714),
-- nuoc tu voi "CTap<o>" (HostKind CoolantTap). O, voi, hop cua khu chua dau dien / nuoc mang attribute Wired = false (CableController:4695, 4841).
function Do.hall()
    return U.tier() == "BigWarehouse"
end
function Do.net()
    local net, me = { hosts = {}, plugs = {}, list = {} }, U.home()
    local house = Do.hall() and Do.building() or nil
    for _, h in ipairs(CollectionService:GetTagged("PortHost")) do
        local owner = h:GetAttribute("Owner")
        if (owner == me or owner == nil and house and h:IsDescendantOf(house)) and h:IsDescendantOf(workspace) then
            net.hosts[h.Name] = h
            table.insert(net.list, h)
        end
    end
    for _, m in ipairs(U.parts(function(x) return x:GetAttribute("Kind") == "Plug" end)) do
        net.plugs[m:GetAttribute("Uid")] = m
    end
    net.watts, net.cap, net.dead = {}, {}, {}
    for _, p in ipairs(Do.panels()) do
        for name, on in pairs(p:GetAttributes()) do
            local id = tonumber(string.match(name, "^Breaker(%d+)On$"))
            if id then
                net.dead[id] = on ~= true or p:GetAttribute("Breaker" .. id .. "Live") == false
                net.watts[id] = tonumber(p:GetAttribute("Breaker" .. id .. "Watts")) or 0
                net.cap[id] = tonumber(p:GetAttribute("Breaker" .. id .. "Capacity")) or 0
            end
        end
    end
    -- May dang tat chua an dien nhung sap bat: cong suc an day du cua no vao mach.
    local sum = {}
    for _, c in ipairs(Do.cases()) do
        local id = Do.circuit(net, c)
        if id then
            sum[id] = (sum[id] or 0) + Machine.Draw(c.machine)
        end
    end
    for id, w in pairs(sum) do
        net.watts[id] = math.max(net.watts[id] or 0, w)
    end
    return net
end
function Do.ports(host)
    local list = {}
    for _, a in ipairs(host:GetDescendants()) do
        if a:IsA("Attachment") and string.sub(a.Name, 1, 5) == "Port_" and type(a:GetAttribute("PortType")) == "string" then
            table.insert(list, { host = host, name = string.sub(a.Name, 6), at = a.WorldPosition, type = a:GetAttribute("PortType"),
                role = a:GetAttribute("PortRole"), plug = a:GetAttribute("Plugged") })
        end
    end
    return list
end
function Do.other(plug)
    local cable = plug.Parent
    return cable and cable:FindFirstChild(plug.Name == "EndA" and "EndB" or "EndA")
end
function Do.hostOf(net, plug)
    local name = plug and plug:GetAttribute("State") == "Plugged" and string.match(tostring(plug:GetAttribute("Port")), "^([^/]+)/")
    return name and net.hosts[name] or nil
end
-- Lan tu o cam ve mach dien, qua o noi dai neu co.
function Do.hostCircuit(net, host)
    for _ = 1, 4 do
        if not host then
            return nil
        end
        if host:GetAttribute("HostKind") == "Outlet" then
            return tonumber(host:GetAttribute("Circuit"))
        end
        if host:GetAttribute("HostKind") == "Rack" then
            local feed
            for _, p in ipairs(Do.ports(host)) do
                feed = feed or p.name == "PduIn" and p.plug and net.plugs[p.plug] or nil
            end
            host = feed and Do.hostOf(net, Do.other(feed))
            if not host then
                return nil
            end
            return host:GetAttribute("HostKind") == "Outlet" and tonumber(host:GetAttribute("Circuit")) or nil
        end
        local cord = host:FindFirstChild("Cord")
        host = cord and Do.hostOf(net, cord:FindFirstChild("EndA"))
    end
    return nil
end
function Do.caseHost(net, c)
    return c.model:GetAttribute("HostKind") == "Machine" and c.model or net.hosts[c.uid] or c.model
end
function Do.circuit(net, c)
    for _, p in ipairs(Do.ports(Do.caseHost(net, c))) do
        local plug = p.type == "Power" and p.plug and net.plugs[p.plug]
        if plug then
            return Do.hostCircuit(net, Do.hostOf(net, Do.other(plug)))
        end
    end
    return nil
end
-- Cau dao chi dem gio nhay khi tai VUOT 80% (B_Power:21 WarnFraction, S_PowerGrid:60). Dung toi 79,5%: bon may N4 trong mot tu can 8.476-8.501 W
-- tren 10.800 W (78,7%), de muc 78% thi may thu tu khong bao gio co dien (do 30/12 00:25).
Do.LOAD = 0.795
function Do.room(net, id)
    local cap = id and net.cap[id] or 0
    return cap > 0 and cap * Do.LOAD - (net.watts[id] or 0) or math.huge
end
function Do.spareWatts(net, c)
    local id = Do.circuit(net, c)
    if id then
        return Do.room(net, id)
    end
    local spare = math.huge     -- khong lan ra mach: lay mach dang tai chat nhat
    for k, w in pairs(net.watts) do
        if w > 0 then
            spare = math.min(spare, Do.room(net, k))
        end
    end
    return spare
end
-- Tim mot day can cam: { sink = {dau day, cong}, source = {dau day, cong} }, ben nao cam roi thi bo trong.
function Do.wirePlan()
    local net, why, lead = Do.net(), nil, nil
    local lack = false      -- S.needNet = true: co may khong con cong mang nao, Do.switch dat them bo chia mang
    local need = false      -- S.needPower = true: co may khong con o nao du suc, xa may cung khong (Do.split dat them bo chia)
    local cases = Do.cases()
    table.sort(cases, function(a, b) return (Machine.Compute(a.machine)) > (Machine.Compute(b.machine)) end)
    for _, h in ipairs(net.list) do     -- cong Up cua bo chia mang: noi truoc, chi noi vao router
        local cord = h:GetAttribute("HostKind") == "NetSwitch" and h:FindFirstChild("Cord")
        local plug = cord and cord:FindFirstChild("EndA")
        if plug and plug:GetAttribute("State") == "Plugged" then
            table.insert(cases, 1, { switch = h, uid = h.Name })
        end
    end
    for _, h in ipairs(net.list) do     -- tu may chu: day dien va day mang cua tu, truoc ca may
        if h:GetAttribute("HostKind") == "Rack" and h:GetAttribute("Bolted") == true then
            table.insert(cases, 1, { switch = h, uid = h.Name })
        end
    end
    local pairsOf = {}
    for _, plug in pairs(net.plugs) do
        local cable, other = plug.Parent, Do.other(plug)
        if plug.Name == "EndA" and other and cable:GetAttribute("Fixed") ~= true then
            local def = Mod.Leads[tostring(plug:GetAttribute("Sells") or cable:GetAttribute("Sells"))]
            table.insert(pairsOf, { patch = string.find(tostring(plug:GetAttribute("Sells") or cable:GetAttribute("Sells")), "^Patch") ~= nil, a = plug, b = other, type = plug:GetAttribute("PortType"),
                len = tonumber(plug:GetAttribute("Length") or cable:GetAttribute("Length")) or def and def.Length or 12 })
        end
    end
    table.sort(pairsOf, function(x, y) return x.len < y.len end)
    local function loose(plug)
        local s = plug:GetAttribute("State")
        return s == "Loose" or s == "Coiled"
    end
    local function fits(plug, role)
        local f = plug:GetAttribute("Fits")
        return f == nil or f == "Any" or f == role
    end
    local sources = {}
    for _, h in ipairs(net.list) do
        if (Do.SOURCE[h:GetAttribute("HostKind")] or h:GetAttribute("HostKind") == "Rack" or h:GetAttribute("HostKind") == "CoolantTap") and h:GetAttribute("Wired") ~= false and Do.netLive(net, h) then
            for _, p in ipairs(Do.ports(h)) do
                if p.role == "Source" and os.clock() - ((S.badPort or {})[h.Name .. "/" .. p.name] or -1e9) > 600 then
                    p.circuit = (p.type == "Power" or p.type == "Power208") and Do.hostCircuit(net, h) or nil
                    table.insert(sources, p)
                end
            end
        end
    end
    -- Cong nguon tot nhat trong tam day; dien thi chon mach con du nhieu nhat.
    -- May tren ray chi lay cong cua tu minh (sink.home); may khac khong duoc lay cong cua tu; cong Up chi nhan router.
    local function allow(sink, host)
        local kind = host:GetAttribute("HostKind")
        if sink.home then
            return host.Name == sink.home
        end
        return kind ~= "Rack" and (string.sub(sink.name, 1, 2) ~= "Up" or kind == "Router") and not string.find(host.Name, "^AcPad")
    end
    local function pick(sink, len, draw)
        local best, short, full
        for _, p in ipairs(sources) do
            if p.type == sink.type and p.plug == nil and allow(sink, p.host) then
                local dist = (p.at - sink.at).Magnitude
                if p.type ~= "Net" and p.type ~= "Coolant" and (not p.circuit or net.dead[p.circuit] or Do.room(net, p.circuit) < draw) then
                    full = true
                elseif dist > len - 0.3 then
                    short = math.min(short or math.huge, dist)
                else
                    p.score = p.type == "Power" and not sink.home and Do.room(net, p.circuit) - dist or -dist
                    if not best or p.score > best.score then
                        best = p
                    end
                end
            end
        end
        return best, short, full
    end
    -- Router kin cong ma tu chua co mang (tu chi noi duoc vao router): doi dau router cua mot may sang bo chia mang.
    local function yield()
        for _, w in ipairs(pairsOf) do
            for _, e in ipairs({ { w.a, w.b }, { w.b, w.a } }) do
                local h, far = Do.hostOf(net, e[1]), Do.hostOf(net, e[2])
                if w.type == "Net" and h and far and h:GetAttribute("HostKind") == "Router" and far:GetAttribute("HostKind") == "Machine" then
                    for _, p in ipairs(sources) do
                        if p.type == "Net" and not p.plug and p.host:GetAttribute("HostKind") == "NetSwitch" and (p.at - e[2]:GetPivot().Position).Magnitude <= w.len - 0.3 then
                            return { key = "freenet", type = "Net", source = { e[1], p } }
                        end
                    end
                end
            end
        end
        return nil
    end
    for _, c in ipairs(cases) do
        if c.switch or (Machine.Compute(c.machine)) > 0 and c.model:GetAttribute("State") == "Loose" and Do.isNode(c.model) == (c.model:GetAttribute("Rail") ~= nil)
            and not (S.build and S.build.uid == c.uid) then
            local home = not c.switch and c.model:GetAttribute("Rail") and tostring(c.model:GetAttribute("On")) or nil
            local draw = c.switch and 0 or Machine.Draw(c.machine)
            for _, sink in ipairs(Do.ports(c.switch or Do.caseHost(net, c))) do
                local key = "wire" .. c.uid .. sink.name
                local word = sink.type == "Power208" and "dây điện của tủ" or sink.type == "Coolant" and "ống nước của tủ" or (sink.type == "Power" and "dây điện" or "dây mạng") .. (home and " trong tủ" or "")
                sink.home = home
                if sink.role == "Sink" and sink.name ~= "Up2" and (sink.type == "Power" or sink.type == "Net" or sink.type == "Coolant" or sink.type == "Power208" and sink.name == "PduIn") then
                    local plug = sink.plug and net.plugs[sink.plug]
                    local far = plug and Do.other(plug)
                    if sink.name == "Up1" and not (far and far:GetAttribute("State") == "Plugged") and not pick(sink, 1e9, 0) then
                        local job = ready("freenet") and yield()
                        if job then
                            log("router kin cong: doi mot may sang bo chia mang de nhuong cong cho tu")
                            return job
                        end
                        S.rackWhy = "router hết cổng mạng cho tủ, cần bộ chia mạng còn cổng trống"
                    end
                    if sink.type == "Power" and not home and (not plug or far and loose(far)) and not pick(sink, 1e9, draw) then
                        need, S.needPower = true, true
                    elseif sink.type == "Net" and not home and not plug and not c.switch and not pick(sink, 1e9, 0) then
                        lack, S.needNet = true, true
                    end
                    if far and loose(far) then              -- moi cam mot dau vao may
                        for _, w in ipairs(pairsOf) do
                            if w.a == far or w.b == far then
                                local src, short = pick(sink, w.len, draw)
                                if src and ready(key) then
                                    return { key = key, type = sink.type, source = { far, src } }
                                end
                                why = why or not src and word .. (short and string.format(" không tới ổ gần nhất (%.0f stud)", short) or ": hết ổ còn đủ điện")
                            end
                        end
                    elseif not sink.plug then
                        local found, short, full
                        for _, w in ipairs(pairsOf) do
                            if w.type == sink.type and w.patch == (home ~= nil) then
                                for _, e in ipairs({ { w.a, w.b }, { w.b, w.a } }) do
                                    local near, away = e[1], e[2]
                                    if loose(near) and fits(near, "Sink") then
                                        if loose(away) and fits(away, "Source") then
                                            found = true
                                            local src, s, f = pick(sink, w.len, draw)
                                            if src and ready(key) then
                                                return { key = key, type = sink.type, sink = { near, sink }, source = { away, src } }
                                            end
                                            short, full = s or short, f or full
                                        else                -- dau kia da nam o tuong / router
                                            local h = Do.hostOf(net, away)
                                            local kind = h and h:GetAttribute("HostKind")
                                            local id = h and sink.type ~= "Net" and Do.hostCircuit(net, h)
                                            if h and allow(sink, h) and (kind == "Router" or kind == "CoolantTap" or kind == "Rack" and Do.netLive(net, h) or kind == "NetSwitch" and not c.switch and Do.netLive(net, h) or id and not net.dead[id] and Do.room(net, id) >= draw)
                                                and (away:GetPivot().Position - sink.at).Magnitude <= w.len - 0.3 and ready(key) then
                                                return { key = key, type = sink.type, sink = { near, sink } }
                                            end
                                        end
                                    end
                                end
                            end
                        end
                        -- Soi can mua: ngan nhat voi toi nguon gan nhat con dung duoc.
                        local src = ready(key) and (short or not found) and pick(sink, 1e9, draw)
                        for _, id in ipairs(src and not lead and (sink.type == "Power208" and { "RackCord" } or sink.type == "Coolant" and { "CoolantHose" } or home and { "Patch" .. sink.type } or { sink.type .. "Lead", sink.type .. "LeadLong" }) or {}) do
                            if not lead and Mod.Leads[id] and (src.at - sink.at).Magnitude <= Mod.Leads[id].Length - 0.3 then
                                lead = id
                            end
                        end
                        why = why or word .. (not found and ": không còn sợi nào trống, cần mua thêm" or short and string.format(" ngắn quá, ổ gần nhất cách %.0f stud", short)
                            or full and ": hết ổ còn đủ điện" or ": chưa cắm được, lát nữa thử lại")
                    end
                end
            end
        end
    end
    if Do.hall() then       -- may thuong o Hall 9 khong co cho cam xung dang: Do.retire ban, khong dat bo chia cho chung
        need, lack = false, false
    end
    S.needPower, S.needNet = need, lack
    return nil, why, lead
end
-- In nhung gi hub thay ra console, de biet vi sao khong cam duoc.
function Do.wireDiag()
    local net, kinds, ends = Do.net(), {}, {}
    local function count(t, key)
        t[key] = (t[key] or 0) + 1
    end
    for _, h in ipairs(net.list) do
        count(kinds, tostring(h:GetAttribute("HostKind")))
    end
    for _, plug in pairs(net.plugs) do
        count(ends, string.format("%s/%s/%s/%s", tostring(plug:GetAttribute("Sells")), tostring(plug:GetAttribute("PortType")), tostring(plug:GetAttribute("State")),
            tostring(plug:GetAttribute("Length"))))
    end
    local function flat(t)
        local out = {}
        for k, n in pairs(t) do
            table.insert(out, k .. "=" .. n)
        end
        return table.concat(out, " ")
    end
    print("[BuildAnAI] DAY cho cam: " .. flat(kinds) .. " | dau day: " .. flat(ends))
    local where = {}
    for _, h in ipairs(net.list) do
        local p, kind = Do.ports(h)[1], h:GetAttribute("HostKind")
        if p then
            local id = Do.SOURCE[kind] and kind ~= "Router" and Do.hostCircuit(net, h)
            table.insert(where, string.format("%s=%s(%.0f,%.0f,%.0f)%s", kind == "Outlet" and h.Name or tostring(kind), p.type, p.at.X, p.at.Y, p.at.Z,
                id and string.format("mach%d:%.0f/%.0fW", id, net.watts[id] or 0, net.cap[id] or 0) or ""))
        end
    end
    print("[BuildAnAI] DAY vi tri: " .. table.concat(where, " "))
    for _, c in ipairs(Do.cases()) do
        local host = Do.caseHost(net, c)
        for _, sink in ipairs(Do.ports(host)) do
            local near
            for _, h in ipairs(net.list) do
                for _, q in ipairs(h ~= host and Do.ports(h) or {}) do
                    if q.role == "Source" and q.type == sink.type and q.plug == nil then
                        near = math.min(near or math.huge, (q.at - sink.at).Magnitude)
                    end
                end
            end
            print(string.format("[BuildAnAI] DAY may %s %s/%s: %s, nguon trong gan nhat %s stud, may %s", tostring(c.model:GetAttribute("PartId")), sink.name,
                tostring(sink.role), sink.plug and "da cam" or "ho", near and string.format("%.1f", near) or "khong co", tostring(c.model:GetAttribute("State"))))
        end
    end
end
-- Hall 9: mot tu bon may can tam soi day ngan, mua tung soi roi doi thi mat nua tieng. Mua le (mua tu 2 soi mot lan thi hang ve trong hop day, B_Bulk LeadBox).
function Do.patches()
    local net, need = Do.net(), { PatchPower = 0, PatchNet = 0, RackCord = 0, CoolantHose = 0, NetLead = 0, NetLeadLong = 0 }
    -- Do 30/12 12:18-12:27: bon tu moi mua tung soi mot, moi soi doi 30 giay, mat 8 phut moi co dien. Dem het roi mua mot lan.
    for _, h in ipairs(net.list) do
        for _, p in ipairs(h:GetAttribute("HostKind") == "Rack" and h:GetAttribute("Bolted") == true and Do.ports(h) or {}) do
            local id = p.name == "PduIn" and "RackCord" or p.name == "CoolIn" and "CoolantHose" or nil
            if p.name == "Up1" and not p.plug then
                for _, src in ipairs(net.list) do
                    for _, q in ipairs(src:GetAttribute("HostKind") == "Router" and src:GetAttribute("Wired") ~= false and Do.ports(src) or {}) do
                        local d = q.type == "Net" and q.role == "Source" and not q.plug and (q.at - p.at).Magnitude or math.huge
                        id = d <= Mod.Leads.NetLead.Length - 0.3 and "NetLead" or id or d <= Mod.Leads.NetLeadLong.Length - 0.3 and "NetLeadLong" or nil
                    end
                end
            end
            if id and not p.plug and p.role == "Sink" then
                need[id] = need[id] + 1
            end
        end
    end
    for _, c in ipairs(Do.cases()) do
        for _, p in ipairs(c.model:GetAttribute("Rail") and Do.ports(Do.caseHost(net, c)) or {}) do
            if need["Patch" .. p.type] and p.role == "Sink" and not p.plug then
                need["Patch" .. p.type] = need["Patch" .. p.type] + 1
            end
        end
    end
    for _, plug in pairs(net.plugs) do
        local kind = tostring(plug:GetAttribute("Sells") or plug.Parent:GetAttribute("Sells"))
        local far = Do.other(plug)
        if need[kind] and plug.Name == "EndA" and plug:GetAttribute("State") ~= "Plugged" and far and far:GetAttribute("State") ~= "Plugged" then
            need[kind] = need[kind] - 1
        end
    end
    for _, id in ipairs({ "RackCord", "CoolantHose", "NetLead", "NetLeadLong", "PatchPower", "PatchNet" }) do       -- dien va nuoc cua tu truoc
        local n = need[id]
        if n > 0 and ready("lead" .. id) then
            rest("lead" .. id, 90)
            local got = 0
            for _ = 1, math.min(n, 8, 11 - #(U.save().Economy.Orders or {})) do
                local ok, code, text = U.call("ShopIntent", "Buy", id, 1)
                if not ok then
                    log("mua day " .. id .. ":", U.why(code, text))
                    break
                end
                got = got + 1
            end
            if got > 0 then
                log("mua " .. got .. " day " .. id .. " cho tu")
            end
        end
    end
end
function Do.wire()
    if not ON.wire or not ready("wire") or not U.free() then
        return false
    end
    rest("wire", 6)
    local job, why, lead = Do.wirePlan()
    if not job and (why and why ~= S.wireRaw or U.num("SiteCompute") <= 0 and ready("wireDiag")) then
        rest("wireDiag", 180)
        Do.wireDiag()
    end
    S.wireWhy, S.wireRaw = S.needPower and S.splitWhy or S.needNet and S.netWhy or why, why
    S.wireSince = why and (S.wireSince or os.clock()) or nil
    S.leads = S.leads or {}
    if Do.hall() and ON.wireBuy and ready("patches") then
        rest("patches", 5)
        Do.patches()
    end
    if lead and Do.hall() and (string.find(lead, "^Patch") or lead == "RackCord" or lead == "CoolantHose") then
        lead = nil
    end
    if not job and lead and ON.wireBuy and ready("lead" .. lead) and (S.leads[lead] or 0) < 3 and #(U.save().Economy.Orders or {}) == 0 then
        rest("lead" .. lead, 90)
        S.leads[lead] = (S.leads[lead] or 0) + 1        -- mua 3 soi ma van khong cam duoc thi thoi
        local ok, code, text = U.call("ShopIntent", "Buy", lead, 1)
        log("mua day " .. lead .. ":", ok and "xong, doi giao" or U.why(code, text))
        S.leadAt = ok and os.clock() or nil
        rest("wireDiag", 40)        -- 40 giay ma chua cam duoc thi in lai tinh trang day ra console
    end
    if why and S.leadAt and os.clock() - S.leadAt < 90 then
        S.wireWhy = "đã mua dây dài hơn, đang chờ giao tới cửa"
    end
    if not job then
        if why and ready("reclaim") and os.clock() - (S.wireSince or 0) > 25 then
            rest("reclaim", 30)
            Do.reclaim()
        end
        return false
    end
    return Do.cord(job)
end
-- Soi mot dau con o o cam, dau kia nam san (may da be di xa): rut ra de o do va soi do dung lai duoc.
function Do.reclaim()
    local net = Do.net()
    for _, plug in pairs(net.plugs) do
        local h, other = Do.hostOf(net, plug), Do.other(plug)
        if h and Do.SOURCE[h:GetAttribute("HostKind")] and other and other:GetAttribute("State") == "Loose" and plug.Parent:GetAttribute("Fixed") ~= true then
            local r = U.hrp()
            local back, a, b = r and r.Position, plug:GetPivot(), other:GetPivot()
            if not back then
                return
            end
            Work.leave()
            local d = b.Position - a.Position
            local flat = Vector3.new(d.X, 0, d.Z)
            U.tele(a.Position + (flat.Magnitude > 0.5 and flat.Unit * math.min(3.5, flat.Magnitude) or Vector3.new(0, 0, 0)) + Vector3.new(0, 1.5, 0))
            local uid = plug:GetAttribute("Uid")
            if Do.part("rut day bo khong", a.Position, "Take", uid) then
                U.tele(b.Position + Vector3.new(0, 3, 1))
                if not Do.part("dat day xuong", nil, "PutDown", uid, b + Vector3.new(0.8, 0, 0)) then
                    Do.part("dat day xuong", nil, "PutDown", uid, b + Vector3.new(0, 0.6, 0.8))
                end
            end
            U.tele(back)
            return
        end
    end
end
-- Cam mot day theo job cua Do.wirePlan hoac Do.split.
function Do.cord(job)
    S.cordAt = os.clock()
    rest(job.key, 120)
    Work.leave()
    S.status = "cắm dây"
    local r = U.hrp()
    local back = r and r.Position
    if not back then
        return false
    end
    local function step(name, ...)
        local ok, code, text = U.call("PowerIntent", ...)
        log("day " .. job.type .. ", " .. name .. ":", ok and "xong" or tostring(code) .. " " .. U.why(code, text))
        return ok, code
    end
    local blocked
    local function plugIn(end_, toward, name)
        local plug, port = end_[1], end_[2]
        local uid, home = plug:GetAttribute("Uid"), plug:GetPivot()
        if plug:GetAttribute("State") ~= "Held" then
            U.tele(home.Position + Vector3.new(0, 3, 1))
            local ok, code = step("cam " .. name, "Take", uid)
            if not ok and code ~= "AlreadyHeld" then
                return false
            end
        end
        -- Dung ve phia dau day kia: o cam nam tren tuong, dung sai phia la ra ngoai nha.
        local d = toward - port.at
        local flat = Vector3.new(d.X, 0, d.Z)
        flat = flat.Magnitude > 0.5 and flat.Unit * math.min(3.5, flat.Magnitude) or Vector3.new(0, 0, 0)
        local high = port.at.Y - back.Y > 5      -- o treo cao: dung duoi no
        local shelf = port.host:GetAttribute("HostKind") == "Rack" and port.host or port.host:GetAttribute("Rail") and port.host
        U.tele(shelf and (shelf:GetPivot() * CFrame.new(0, 0, -4)).Position or port.at + flat + Vector3.new(0, high and -4 or 2.5, 0))      -- cong cua tu nam phia sau
        local ok, code = step("cam " .. name .. " vao " .. port.name, "Plug", uid, port.host, port.name)
        if ok then
            task.wait(0.6)
            return true
        end
        blocked = code == "NoRoom" and port.host:GetAttribute("HostKind") == "Machine" and not port.host:GetAttribute("Rail") and port.host or nil
        if not blocked and (code == "NoRoom" or code == "Taken") then       -- o nay vuong: lan sau chon o khac
            S.badPort = S.badPort or {}
            S.badPort[port.host.Name .. "/" .. port.name] = os.clock()
            S.rest[job.key] = nil
        end
        U.tele(home.Position + Vector3.new(0, 3, 1))
        step("tra dau day ve cho cu", "PutDown", uid, home)
        return false
    end
    local fine, done = pcall(function()
        local a, b = job.sink, job.source
        if a and not plugIn(a, b and b[2].at or Do.other(a[1]):GetPivot().Position, "dau may") then
            return false
        end
        return not b or plugIn(b, a and a[2].at or job.toward or Do.other(b[1]):GetPivot().Position, job.type == "Net" and "dau router" or "dau o dien")
    end)
    if blocked and Do.nudge(blocked) then
        S.rest[job.key] = nil
    end
    U.tele(back)
    if not fine then
        log("loi cam day: " .. tostring(done))
    end
    S.wired = (S.wired or 0) + (fine and done and 1 or 0)
    if fine and done then
        S.leads, S.leadAt, S.rest.build = {}, nil, nil
    end
    for key in pairs(S.rest) do      -- cam xong thi cho nut nguon thu lai ngay
        if string.sub(key, 1, 2) == "pw" then
            S.rest[key] = nil
        end
    end
    return fine and done == true
end
function Do.earn(compute)
    local tr = U.train()
    return tonumber(Training.Rates(tr, { Compute = compute, DealTF = Deals.Total(Deals.Read(U.save().Deals).Active) }).IncomePerMinute) or 0
end
-- Card co san (roi hoac trong thung) duoc xet truoc; khong co cai nao hon thi moi xet card o cua hang.
function Do.plan()
    local cases, net, own, shop = {}, Do.net(), {}, {}
    for _, c in ipairs(Do.cases()) do       -- may trong tu phai keo ra moi thay card duoc: khong dung
        if not Do.isNode(c.model) then
            table.insert(cases, c)
        end
    end
    local USE = { Gpu = true, Ram = true, Psu = true, Fan = true }
    for _, c in ipairs(cases) do
        -- May tat vi cho cam day van tinh, mien la du mon de chay.
        c.fine = c.on or Do.boots(c.machine)
        c.idle = c.on and 0 or (Machine.Compute(c.machine))
        c.spare = Do.spareWatts(net, c)
    end
    for _, m in ipairs(U.parts(function(x) return x:GetAttribute("State") == "Loose" end)) do
        local box = m:GetAttribute("Kind") == "Box"
        local id = m:GetAttribute(box and "Contains" or "PartId")
        local part = type(id) == "string" and Machine.Part(id)
        if part and USE[part.Kind] and not (box and (m:GetAttribute("Open") == true or m:GetAttribute("Flat") == true)) then
            if not own[id] or own[id].box and not box then
                own[id] = { id = id, item = m, box = box }
            end
        end
    end
    local ctx = U.shopCtx()
    for _, group in ipairs(Economy.Catalogue(ctx)) do
        for _, item in ipairs(group.Items) do
            local part = Machine.Part(item.Id)
            if part and USE[part.Kind] and type(item.Price) == "number" and not own[item.Id] and Economy.CanBuy(item.Id, 1, ctx) then
                shop[item.Id] = { id = item.Id, price = item.Price }
            end
        end
    end
    local now = U.num("SiteCompute")
    local base, why = Do.earn(now), nil
    local function best(cards)
        local top, block
        for id, card in pairs(cards) do
            if Machine.Part(id).Kind == "Gpu" then
            for _, c in ipairs(cases) do
                local function try(machine, path, old)
                    local new = c.fine and Machine.Seat(machine, path, id)
                    if not new then
                        return
                    end
                    local gain = (Machine.Compute(new)) - (Machine.Compute(c.machine))
                    local watts = (Machine.Draw(new)) - (Machine.Draw(c.machine))
                    local sum = Machine.Summary(new)
                    -- Suc may neu du RAM va nguon: card bi chan vi thieu hai thu nay thi nang chung truoc.
                    local full = sum.Compute - (Machine.Compute(c.machine))
                    local lack = sum.RamNeedGB > sum.RamGB and "Ram" or sum.Draw > sum.PsuCapacity and "Psu" or not sum.Fanless and sum.Draw > sum.Airflow and "Fan" or nil
                    if lack and full > 0 and watts <= c.spare and (not block or full > block.gain) then
                        block = { kind = lack, need = lack == "Ram" and sum.RamNeedGB or sum.Draw, case = c, gain = full, id = id }
                    end
                    if gain <= 0 and sum.Compute > Machine.Summary(c.machine).Compute then
                        -- Card manh hon ma suc may khong tang: thieu RAM hoac thieu gio, may chi con 50% suc (Machine:1148).
                        why = sum.RamNeedGB > sum.RamGB and string.format("%s cần máy có %d GB RAM, đang có %d GB", Machine.Part(id).Name, sum.RamNeedGB, sum.RamGB)
                            or string.format("%s cần thêm quạt cho máy", Machine.Part(id).Name)
                    end
                    if gain <= 0 or top and gain <= top.gain then
                        return
                    end
                    if sum.Draw > sum.PsuCapacity then
                        why = "nguồn của máy quá yếu cho " .. Machine.Part(id).Name
                    elseif watts > c.spare then
                        why = "mạch điện gần quá tải, chưa lắp thêm " .. Machine.Part(id).Name .. " được"
                    else
                        top = { id = id, name = Machine.Part(id).Name, item = card.item, box = card.box, price = card.price, case = c, path = path, old = old, gain = gain }
                    end
                end
                local free = Machine.FindSocket(c.machine, id)
                if free then
                    try(c.machine, free, nil)
                else
                    for _, s in ipairs(Machine.Sockets(c.machine)) do
                        if s.Kind == "Gpu" and s.Part then
                            local without = Machine.Remove(c.machine, s.Path)
                            if without then
                                try(without, s.Path, s.Path)
                            end
                        end
                    end
                end
            end
            end
        end
        return top, block
    end
    -- RAM / nguon can thay de card trong block chay duoc: co san truoc, roi mon re nhat du dung, roi mon lon nhat.
    local function support(block, items)
        local field = ({ Ram = "RamGB", Psu = "PsuCapacity", Fan = "Airflow" })[block.kind]
        local have, top = Machine.Summary(block.case.machine)[field], nil
        for id, item in pairs(items) do
            if Machine.Part(id).Kind == block.kind then
                local function try(machine, path, old)
                    local new = Machine.Seat(machine, path, id)
                    local value = new and Machine.Summary(new)[field] or 0
                    if value <= have then
                        return
                    end
                    local enough = value >= block.need
                    local rank = enough and 1e9 - (item.price or 0) or value
                    if not top or rank > top.rank then
                        top = { id = id, name = Machine.Part(id).Name, item = item.item, box = item.box, price = item.price, case = block.case, path = path, old = old,
                            gain = block.gain, rank = rank, helps = Machine.Part(block.id).Name }
                    end
                end
                local free = Machine.FindSocket(block.case.machine, id)
                if free then
                    try(block.case.machine, free, nil)
                else
                    for _, s in ipairs(Machine.Sockets(block.case.machine)) do
                        if s.Kind == block.kind and s.Part then
                            local without = Machine.Remove(block.case.machine, s.Path)
                            if without then
                                try(without, s.Path, s.Path)
                            end
                        end
                    end
                end
            end
        end
        return top
    end
    local p, block = best(own)
    if not p and block then
        p = support(block, own) or support(block, shop)
    end
    if not p then
        p, block = best(shop)
        if not p and block then
            p = support(block, own) or support(block, shop)
        end
    end
    if p then
        p.money = p.case.idle > 0 and Do.earn(now + p.case.idle + p.gain) - Do.earn(now + p.case.idle) or Do.earn(now + p.gain) - base
    end
    return p, why
end
-- Lap mot card: mo thung, thao card cu dat xuong canh card moi, cam card moi, gan vao may. In tung buoc vi chuoi nay chua do.
-- Gan khong duoc thi gan lai card cu.
function Do.install(p)
    if not U.free() then
        return false
    end
    Work.leave()
    local r = U.hrp()
    local back = r and r.Position
    if not back then
        return false
    end
    S.status = "lắp " .. p.name
    local caseAt = p.case.model:GetPivot().Position
    local function go(pos)
        return U.tele(pos + Vector3.new(0, 3, 4))
    end
    local function step(name, ...)
        local ok, code, text = U.call("PartIntent", ...)
        log("lap card, " .. name .. ":", ok and "xong" or tostring(code) .. " " .. U.why(code, text))
        return ok
    end
    local function drop(uid, near)
        for _, d in ipairs({ { 2, 0 }, { -2, 0 }, { 0, 2 }, { 0, -2 }, { 3, 3 }, { -3, -3 } }) do
            if step("dat xuong", "PutDown", uid, near + Vector3.new(d[1], 0, d[2])) then
                return true
            end
        end
        return false
    end
    local function run()
        local item = p.item
        if p.box then
            if not go(item:GetPivot().Position) or not step("mo thung", "OpenBox", item:GetAttribute("Uid")) then
                return false
            end
            local t0 = os.clock()
            item = nil
            while not item and os.clock() - t0 < 6 do
                task.wait(0.5)
                item = U.parts(function(x) return x:GetAttribute("PartId") == p.id and x:GetAttribute("State") == "Loose" and x:GetAttribute("Kind") ~= "Box" end)[1]
            end
            if not item then
                log("lap card: mo thung roi ma khong thay card")
                return false
            end
        end
        local uid, itemAt = item:GetAttribute("Uid"), item:GetPivot()
        local old = p.old and U.parts(function(x) return x:GetAttribute("State") == "Seated" and x:GetAttribute("Machine") == p.case.uid and x:GetAttribute("Socket") == p.old end)[1]
        local oldUid = old and old:GetAttribute("Uid")
        if p.old then
            if not oldUid then
                log("lap card: khong thay card cu trong may")
                return false
            end
            if not go(caseAt) or not step("thao card cu", "Take", oldUid) then
                return false
            end
            go(itemAt.Position)
            if not Do.place(old, itemAt.Position) and not drop(oldUid, itemAt) then
                go(caseAt)
                step("gan lai card cu", "Seat", oldUid, p.case.uid, p.path)
                return false
            end
        end
        go(itemAt.Position)
        local held = step("cam card moi", "Take", uid)
        go(caseAt)
        if held and step("gan vao may", "Seat", uid, p.case.uid, p.path) then
            return true
        end
        if held then
            go(itemAt.Position)
            held = not step("tra card moi ve cho cu", "PutDown", uid, itemAt)
        end
        if oldUid and not held then
            go(old:GetPivot().Position)
            if step("cam lai card cu", "Take", oldUid) then
                go(caseAt)
                step("gan lai card cu", "Seat", oldUid, p.case.uid, p.path)
            end
        end
        return false
    end
    local before = U.num("SiteCompute")
    local fine, done = pcall(run)
    U.tele(back)
    if not fine then
        log("loi lap card: " .. tostring(done))
    end
    done = fine and done == true
    S.upFail, S.waitCard = not done, nil
    rest("upgrade", done and 40 or 900)
    if done then
        S.cards = (S.cards or 0) + 1
        task.delay(35, function()       -- may tat thi hub bat lai sau 20 giay
            if alive() then
                log(string.format("sau khi lap %s: %.0f -> %.0f TF", p.name, before, U.num("SiteCompute")))
            end
        end)
    else
        S.shout = "Chưa tự lắp được card. Kiểm tra máy và card giúp hub nhé."
    end
    return done
end
-- Mua tung card mot, va thoi mua khi lan lap gan nhat hong hoac card truoc chua lap xong.
function Do.upgrade()
    if not ON.upgrade or not ready("upgrade") or S.build then
        S.upSaving = S.upSaving and ON.upgrade
        return
    end
    rest("upgrade", 15)
    local p = Do.plan()
    if ready("upDiag") then
        rest("upDiag", 900)
       -- in tinh trang that cua tung may de doi chieu khi card khong lap duoc
        for _, c in ipairs(Do.cases()) do
            local s, cards = Machine.Summary(c.machine), {}
            for _, k in ipairs(Machine.Sockets(c.machine)) do
                if k.Kind == "Gpu" then
                    table.insert(cards, k.Part and k.Part.Id or "trong")
                end
            end
            log(string.format("may %s: %s | %s | RAM %d/%d GB, dien %d/%d W, gio %d", tostring(c.model:GetAttribute("PartId")), c.on and "chay" or "TAT",
                table.concat(cards, ","), s.RamNeedGB, s.RamGB, s.Draw, s.PsuCapacity, s.Airflow))
        end
        for _, m in ipairs(U.parts(function(x) return string.find(tostring(x:GetAttribute("Contains") or x:GetAttribute("PartId")), "Gpu", 1, true) == 1 end)) do
            log("card", tostring(m:GetAttribute("Contains") or m:GetAttribute("PartId")), tostring(m:GetAttribute("Kind")), tostring(m:GetAttribute("State")))
        end
    end
    if not p then
        S.upSaving = false
        return
    end
    if (not p.item or Machine.Part(p.id).Exclusive) and ON.swapOld and #Do.racks() > 0 then      -- da co tu: may thuong sap bi thay, dung do tien vao no nua
        S.upSaving = false
        return
    end
    if p.item then
        log("lap " .. p.name .. (p.old and " thay mon yeu hon" or " vao khe trong") .. string.format(": du kien +%.0f TF", p.gain) .. (p.helps and " khi co " .. p.helps or ""))
        Do.install(p)
        return
    end
    if S.waitCard or #(U.save().Economy.Orders or {}) > 0 then
        return
    end
    local worth = not S.upFail and p.money > 0 and p.price / p.money <= 120
    S.upSaving = ON.upgrade and worth
    if not worth or p.price > U.purse() * Cfg.upPct / 100 then
        return
    end
    local ok, code, text = U.call("ShopIntent", "Buy", p.id, 1)
    log("mua " .. p.name .. " " .. U.money(p.price) .. ":", ok and "xong, doi giao" or U.why(code, text))
    S.waitCard = ok or nil
    rest("upgrade", 30)
end

-- TU RAP MAY MOI. Ba buoc: buildPlan chon dan may loi nhat (thu lap bang Machine.Seat cua game, chua mua gi) -> mua mon con thieu
-- -> mo thung, dat vo may trong tam day, gan tung mon. Dut giua chung thi lan sau thay vo may do dang va lam tiep.
function Do.boots(machine)
    local ok, can = pcall(Machine.BootCheck, machine, { Power = true, Network = true, Coolant = true })
    return ok and can == true
end
-- Dien bien thanh nhiet het; phong chi tha duoc Shed + cua dang mo (B_Heat Rooms, Cooling). Nong qua 30 do thi may cham lai.
function Do.heat()
    local tier = U.tier()
    local room = Mod.Heat and Mod.Heat.Rooms[tier]
    if not room then
        return 0, math.huge, math.huge
    end
    local load, door, extra, me = 0, nil, 0, U.home()
    if Do.hall() then       -- may nuoc day 90% nhiet ra vong nuoc (B_Heat Loop.Share); moi may lam mat mai tha 200 kW, dien cua no o ngoai phong (Outside)
        local net, out = Do.net(), 0
        for _, c in ipairs(Do.cases()) do
            local part = Machine.Part(c.model:GetAttribute("PartId"))
            load = load + ((c.on or c.model:GetAttribute("Rail")) and Machine.Draw(c.machine) * (part and part.Liquid and 1 - Mod.Heat.Loop.Share or 1) or 0)
        end
        for id = 11, 14 do      -- mach Chiller 1-4 (B_Premises:138)
            out = out + (net.dead[id] == false and Mod.Heat.Cooling.RoofChiller.Removes or 0)
        end
        return load, room.Shed + out, room.Shed + out
    end
    for _, c in ipairs(Do.cases()) do
        load = load + Machine.Draw(c.machine)
    end
    for _, d in ipairs(CollectionService:GetTagged("Interactable")) do
        local cool = d:GetAttribute("Kind") == "Door" and d:GetAttribute("Owner") == me and Mod.Heat.Cooling[d.Name]
        if cool and cool.Room == tier then
            door, extra = d, cool.Removes
        end
    end
    local open = door and door:GetAttribute("Open") == true
    local ac, cooled = Mod.Heat.Cooling.RoomAC, 0
    for _ in ipairs(ac and U.parts(function(x) return x:GetAttribute("Kind") == "RoomAC" and x:GetAttribute("Powered") == true end) or {}) do
        load, cooled = load + ac.Draws, cooled + ac.Removes
    end
    return load, room.Shed + cooled + ((open or ON.door) and extra or 0), room.Shed + cooled, door, open
end
function Do.door()
    if not ON.door or not ready("door") or not U.free() then
        return
    end
    rest("door", 20)
    local load, _, bare, door, open = Do.heat()
    S.heatText = string.format("%.0f/%.0fW,cua=%s", load, bare, door and (open and "mo" or "dong") or "khong thay")
    if not door or open or load < bare * 0.8 or (S.tries.door or 0) >= 3 then
        return
    end
    local remote, r = netFolder:FindFirstChild("RE/DoorIntent"), U.hrp()
    if not remote or not r then
        return
    end
    Work.leave()
    S.tries.door = (S.tries.door or 0) + 1
    local back, at = r.Position, door:GetPivot().Position
    local d = Vector3.new(back.X - at.X, 0, back.Z - at.Z)
    U.tele(at + (d.Magnitude > 1 and d.Unit * 4 or Vector3.new(0, 0, 4)) + Vector3.new(0, 1, 0))
    remote:FireServer(door)
    task.wait(1.2)
    local now = door:GetAttribute("Open") == true
    log("mo " .. door.Name .. " cho mat (" .. math.floor(load) .. " W):", now and "xong" or "cua khong mo")
    if now then
        S.tries.door = nil
    end
    U.tele(back)
end

-- Mon roi trong nha: stock[id] = { model, ... }, mon da ra khoi thung dung truoc. Vo may da mo khong tinh.
function Do.stock()
    local list = {}
    for _, m in ipairs(U.parts(function(x) return x:GetAttribute("State") == "Loose" and x:GetAttribute("Kind") ~= "Case" end)) do
        local box = m:GetAttribute("Kind") == "Box"
        local id = m:GetAttribute(box and "Contains" or "PartId")
        -- Tu nha kho hang ve theo kien (Bulk.PackOf): Count = so mon con trong kien; mo roi thi tung mon troi len, lay mon nay mon sau len (Holder.Pops).
        local n = box and tonumber(m:GetAttribute("Count")) or box and m:GetAttribute("Open") == true and 0 or 1
        local dead = box and os.clock() - ((S.deadBox or {})[m:GetAttribute("Uid")] or -1e9) < 600      -- kien da mo ma khong nha hang
        if type(id) == "string" and Machine.Part(id) and not dead and not (box and m:GetAttribute("Flat") == true) then
            list[id] = list[id] or {}
            for _ = 1, math.min(n, 60) do
                table.insert(list[id], box and #list[id] + 1 or 1, m)
            end
        end
    end
    return list
end
-- Lap thu tren giay. byKind[kind] = danh sach id, price[id] = gia cua hang (nil = khong mua duoc). Tra ve nil neu khong thanh may chay duoc.
function Do.assemble(base, board, gpu, count, stock, byKind, price)
    local machine, cost, used, list = base, 0, {}, {}
    local function add(id)
        local owned = stock[id] and #stock[id] or 0
        local p = (used[id] or 0) < owned and 0 or price[id]
        local path = p and Machine.FindSocket(machine, id)
        local new = path and Machine.Seat(machine, path, id)
        if not new then
            return false
        end
        machine, cost = new, cost + p
        used[id] = (used[id] or 0) + 1
        table.insert(list, { id = id, path = path })
        return true
    end
    -- Them mot loai linh kien toi khi du, chon loai ton it tien nhat.
    local function fill(kind, enough)
        if enough(Machine.Summary(machine)) then
            return true
        end
        local from, top = { machine, cost, used, list }, nil
        for _, id in ipairs(byKind[kind] or {}) do
            machine, cost, used, list = from[1], from[2], table.clone(from[3]), table.clone(from[4])
            local fine = enough(Machine.Summary(machine))
            while not fine and add(id) do
                fine = enough(Machine.Summary(machine))
            end
            if fine and (not top or cost < top[2]) then
                top = { machine, cost, used, list }
            end
        end
        if top then
            machine, cost, used, list = top[1], top[2], top[3], top[4]
        end
        return top ~= nil
    end
    local function has(kind)
        return function(s) return (s.Count[kind] or 0) > 0 end
    end
    if board and not add(board) then
        return nil
    end
    -- May chu N4: bo mach can du 2 CPU, tu tan nhiet nen khong can cooler (B_Machines BootNeeds).
    if not (fill("Cpu", function(s) return (s.Count.Cpu or 0) > 0 and (not s.NeedFree or (s.NeedFree.Cpu or 0) == 0) end)
        and fill("Cooler", function(s) return s.Passive == true or (s.Count.Cooler or 0) > 0 end) and fill("Storage", has("Storage"))) then
        return nil
    end
    local before = #list - 1
    for _ = 1, count do
        if not add(type(gpu) == "table" and gpu[#list - before] or gpu) then
            return nil
        end
    end
    if not fill("Ram", function(s) return s.RamGB > 0 and s.RamGB >= s.RamNeedGB end)
        or not fill("Fan", function(s) return s.Fanless or (s.Count.Fan or 0) > 0 and s.Airflow >= s.Draw end)
        or not fill("Psu", function(s) return s.PsuCapacity > 0 and s.PsuCapacity >= s.Draw and not (s.Redundant and s.Free and (s.Free.Psu or 0) > 0) end)
        or not Do.boots(machine) then
        return nil
    end
    return { machine = machine, cost = cost, list = list, compute = (Machine.Compute(machine)), draw = Machine.Draw(machine) }
end
-- Cong mang trong va o dien con du suc cho draw W, tinh ca mach dang tat thi bo.
function Do.spots(draw)
    local net, nets, powers, most, all = Do.net(), {}, {}, 0, {}
    for _, h in ipairs(net.list) do
        local kind = h:GetAttribute("HostKind")
        if Do.SOURCE[kind] then
            local id = kind ~= "Router" and Do.hostCircuit(net, h)
            local room = id and not net.dead[id] and Do.room(net, id) or 0
            for _, p in ipairs(Do.ports(h)) do
                if p.role == "Source" and p.plug == nil then
                    if p.type == "Net" and Do.netLive(net, h) then
                        table.insert(nets, p)
                    elseif p.type == "Power" then
                        table.insert(all, { at = p.at, room = room })
                        if room >= draw and room > 0 then
                            table.insert(powers, p)
                        end
                    end
                end
            end
        end
    end
    for _, p in ipairs(all) do      -- o xa router qua thi day cua mot may khong noi duoc ca hai: khong tinh la con dien
        for _, n in ipairs(nets) do
            if p.room > most and (p.at - n.at).Magnitude < 38 then
                most = p.room
            end
        end
    end
    return nets, powers, most
end
-- TU MAY CHU. Card loai tu (Form Rack) chi lap vao Corbel N4; N4 chi chay khi nam tren ray cua tu da bat vit (S_Rack CanRack).
-- Tu: dien vao cong PduIn (RackCord tu o 208 V), mang vao Up1 (day tu router); moi N4 lay dien, mang tu cong Pdu / Net cua tu bang day PatchPower, PatchNet.
function Do.isNode(model)
    local part = Machine.Part(tostring(model:GetAttribute("PartId")))
    return part ~= nil and part.Kind == "Case" and part.Form == "Server"
end
function Do.racks()
    local list = {}
    for _, m in ipairs(U.parts(function(x) return x:GetAttribute("Kind") == "Rack" and x:GetAttribute("State") == "Loose" end)) do
        local part = Machine.Part(tostring(m:GetAttribute("PartId")))
        local r = { model = m, uid = m:GetAttribute("Uid"), liquid = part ~= nil and part.Liquid == true, bolted = m:GetAttribute("Bolted") == true, used = {}, count = 0 }
        for _, c in ipairs(U.parts(function(x) return x:GetAttribute("On") == r.uid and type(x:GetAttribute("Rail")) == "number" end)) do
            r.used[c:GetAttribute("Rail")] = true
            r.count = r.count + 1
        end
        for rail = 4, 1, -1 do
            r.free = not r.used[rail] and rail or r.free
        end
        table.insert(list, r)
    end
    return list
end
-- O 208 V tren dau mot cho, con trong va con dien.
function Do.dropNear(net, at, reach)
    local best, far
    for _, h in ipairs(net.list) do
        local id = h:GetAttribute("HostKind") == "Outlet" and not string.find(h.Name, "^AcPad") and tonumber(h:GetAttribute("Circuit"))
        local fed = id and not net.dead[id] and h:GetAttribute("Wired") ~= false and (net.cap[id] or not Do.hall())
        for _, p in ipairs(fed and Do.ports(h) or {}) do
            local d = Vector3.new(p.at.X - at.X, 0, p.at.Z - at.Z).Magnitude
            if p.type == "Power208" and p.role == "Source" and not p.plug and d <= reach and (not best or d < far) then
                best, far = p, d
                p.circuit = id
            end
        end
    end
    return best
end
-- Tu da bat vit, con ray trong, con dien: tra ve tu va so W con lai.
function Do.upFree(net, at)    -- router con cong trong cho mot tu nua; Hall 9 dai nen phai la hop mang trong tam day cua cho do
    for _, h in ipairs(net.list) do
        for _, p in ipairs(h:GetAttribute("HostKind") == "Router" and Do.ports(h) or {}) do
            if p.type == "Net" and p.role == "Source" and not p.plug and h:GetAttribute("Wired") ~= false and (not at or (p.at - at).Magnitude <= 23) then
                return true
            end
        end
    end
    return false
end
-- Tu co dien ma khong co mang vi router kin cong (do 29/12 23:43: ba tu B1-B3 chay 0 W, may N4 trong do bao No power).
-- Tra ve danh sach tu va tong TF cua may da rap xong dang nam cho trong do.
function Do.darkRacks(net)
    local list, idle = {}, 0
    if Do.upFree(net) then
        return list, idle
    end
    local dark = {}
    for _, r in ipairs(Do.racks()) do
        if r.bolted and Do.hostCircuit(net, r.model) and not Do.netLive(net, r.model) then
            dark[r.uid] = true
            table.insert(list, r)
        end
    end
    for _, c in ipairs(#list > 0 and Do.cases() or {}) do
        if c.model:GetAttribute("Rail") and dark[c.model:GetAttribute("On")] and not c.on and Do.boots(c.machine) then
            idle = idle + Machine.Compute(c.machine)
        end
    end
    return list, idle
end
-- extra = so W se duoc tra lai cau dao tong khi bo may cu; any = tinh ca tu chua noi duoc mang.
function Do.rackSpot(net, extra, any, liquid)
    local best, most
    local hall = Do.hall()
    local free = any or not hall and Do.upFree(net)
    for _, r in ipairs(Do.racks()) do
        if r.bolted and r.free and r.liquid == (liquid == true) and (free or hall and Do.upFree(net, r.model:GetPivot().Position) or Do.netLive(net, r.model)) then
            local id = Do.hostCircuit(net, r.model)
            local drop = not id and Do.dropNear(net, r.model:GetPivot().Position, 7)
            id = id or drop and drop.circuit
            local room = id and not net.dead[id] and math.min(Do.room(net, id), Do.room(net, 1) + (extra or 0)) or 0      -- mach 1 la cau dao tong
            if room > 0 and (not best or room > most) then
                best, most = r, room
            end
        end
    end
    return best, most
end
-- Dan N4 ke tiep: dung card tu dang co truoc, thieu thi mua Datacenter.
function Do.nodePlan(stock, price, byKind, budget, heat, extra, any)
    if Do.hall() then       -- may nuoc truoc: 12.800 TF gia khoang 1 trieu, N4 chi 1.600 TF gia 150.000
        local best, dream = Do.nodeFor(Do.LIQUID, stock, price, byKind, budget, heat, extra, any)
        if best or dream then
            return best, dream
        end
    end
    return Do.nodeFor(Do.AIR, stock, price, byKind, budget, heat, extra, any)
end
-- heat = phan nhiet o lai trong phong
Do.AIR = { case = "NodeN4", form = "Rack", slots = 4, heat = 1 }
Do.LIQUID = { case = "NodeL8", form = "Liquid", slots = 8, heat = 0.1, liquid = true }
function Do.cards(kind, stock, price, byKind)       -- card loai tu: do co san (manh truoc), roi card manh nhat mua duoc
    local cards, shop = {}, nil
    for _, id in ipairs(byKind.Gpu or {}) do
        local part = Machine.Part(id)
        if part.Form == kind.form then
            for _ = 1, stock[id] and #stock[id] or 0 do
                table.insert(cards, id)
            end
            if price[id] and not part.Exclusive and (not shop or part.Compute > Machine.Part(shop).Compute) then
                shop = id
            end
        end
    end
    table.sort(cards, function(a, b) return Machine.Part(a).Compute > Machine.Part(b).Compute end)
    for _ = 1, shop and kind.slots or 0 do
        table.insert(cards, shop)
    end
    return cards
end
-- N4 tren ray con ho khe card (do 30/12 00:58: ba may thieu tong cong 5 card = 2.000 TF). Mua du truoc, roi moi keo may ra lap (Do.unrack), de tat it nhat.
function Do.gap(net, stock, price, byKind, budget, heat)
    local cards, best, now = nil, nil, U.num("SiteCompute")
    for _, c in ipairs(Do.cases()) do
        local m = c.model
        local have = m:GetAttribute("PartId") == Do.AIR.case and m:GetAttribute("Rail") and m:GetAttribute("Locked") ~= true
            and ((S.tries["gap" .. c.uid] or 0) < 2 or os.clock() - (S.tries["gapAt" .. c.uid] or os.clock()) > 1800) and (Machine.Summary(c.machine).Count.Gpu or 0) or 0
        local id = have > 0 and have < Do.AIR.slots and Do.circuit(net, c)
        if id and not net.dead[id] then
            cards = cards or Do.cards(Do.AIR, stock, price, byKind)
            local room = math.min(Do.room(net, id), Do.room(net, 1), heat)
            for n = 1, math.min(Do.AIR.slots - have, #cards) do
                local p = Do.assemble(c.machine, false, cards, n, stock, byKind, price)
                local gain = p and p.compute - Machine.Compute(c.machine) or 0
                if gain > 0 and p.draw - Machine.Draw(c.machine) <= room and p.cost <= budget and (not best or gain > best.compute) then
                    best = p
                    p.gap, p.node, p.caseId, p.uid, p.count, p.gpu = true, true, Do.AIR.case, c.uid, n, cards[1]
                    p.compute, p.draw, p.money = gain, p.draw - Machine.Draw(c.machine), Do.earn(now + gain) - Do.earn(now)
                    p.name = string.format("lắp thêm %d card vào máy chủ còn khe trống", n)
                end
            end
        end
    end
    return best
end
function Do.nodeFor(kind, stock, price, byKind, budget, heat, extra, any)
    local net = Do.net()
    local rack, room = Do.rackSpot(net, extra, any, kind.liquid)
    if not rack then
        return nil
    end
    local base, uid = nil, nil
    for _, c in ipairs(Do.cases(true)) do
        if Do.isNode(c.model) and not c.model:GetAttribute("Rail") and c.model:GetAttribute("PartId") == kind.case then
            if Do.boots(c.machine) then
                return nil          -- con mot may lap xong chua len ray
            end
            base, uid = c.machine, c.uid
        end
    end
    if not base and not stock[kind.case] and (not price[kind.case] or kind.liquid and Do.ready()) then      -- da mo khoa L8 lap san: Do.rack mua nguyen con
        return nil
    end
    local cards = Do.cards(kind, stock, price, byKind)
    local machine = base or Machine.New(kind.case)
    local sum, now = Machine.Summary(machine), U.num("SiteCompute")
    local first, best, dream = (uid or stock[kind.case]) and 0 or price[kind.case], nil, nil
    for _, board in ipairs((sum.Count.Motherboard or 0) > 0 and { false } or byKind.Motherboard or {}) do
        for n = (sum.Count.Gpu or 0) > 0 and 0 or 1, math.min(kind.slots, #cards) do
            local p = Do.assemble(machine, board, cards, n, stock, byKind, price)
            if not p or p.draw > room or p.draw * kind.heat > heat then
                break
            end
            p.node, p.caseId, p.uid, p.count, p.gpu, p.cost = true, kind.case, uid, n, cards[1], p.cost + first
            p.money = Do.earn(now + p.compute) - Do.earn(now)
            p.score = (p.money + p.compute * 5) * 240 - p.cost
            if p.score > 0 then
                if p.cost <= budget and (not best or p.score > best.score) then best = p end
                if not dream or p.score > dream.score then dream = p end
            end
        end
    end
    if best then
        best.name = string.format("máy chủ %s, %.0f TF", tostring(Machine.Part(kind.case).Name), best.compute)
    end
    return best, dream
end
-- O dat tu (Building.RackBays, thuoc tinh Bay / Row): tha tu dung khung thi tu bat vit (RackView BayFor:2221, GrabController:4456).
function Do.bays(net, house, liquid, skip)      -- cac o con trong, co dien (Hall 9: co ca hop mang trong tam day; tu nuoc: co voi nuoc da dau)
    local room = house and house:FindFirstChild("RackBays")
    local list, taken, hall = {}, {}, Do.hall()
    local all, mine, size = {}, skip, nil
    for _, r in ipairs(Do.racks()) do
        if r.model ~= skip then
            taken[tostring(r.model:GetAttribute("Bay"))] = true
        end
        if not size or r.model == skip then
            local body = Mod.Handling.RootOf(r.model)
            mine, size = mine or r.model, body and body.Size or size
        end
    end
    for _, m in ipairs(room and room:GetChildren() or {}) do
        local bay, row = m:GetAttribute("Bay"), m:GetAttribute("Row")
        if m:IsA("BasePart") and type(bay) == "string" and type(row) == "string" then
            list.frame = list.frame or m.CFrame
            local tap = net.hosts["CTap" .. bay]
            local wet = not liquid or tap and tap:GetAttribute("Wired") ~= false and Do.ports(tap)[1] and not Do.ports(tap)[1].plug
            if wet and not taken[bay] and m:GetAttribute("Live") ~= false and Do.dropNear(net, m.Position, 7) and (not hall or Do.upFree(net, m.Position)) then
                local p = list.frame:PointToObjectSpace(m.Position)
                local f = size and Mod.Rack.BayFrame({ X = p.X, Z = p.Z, Row = row, Back = m:GetAttribute("Back") })
                local b = { mark = m, bay = bay, row = row }
                local at = f and (list.frame * CFrame.new(f.X, 0, f.Z)).Position
                b.cf = at and CFrame.new(Vector3.new(at.X, m.Position.Y - m.Size.Y / 2 + size.Y / 2, at.Z)) * list.frame.Rotation * CFrame.Angles(0, math.rad(f.Yaw), 0)
                table.insert(all, b)
                -- Do 30/12 09:40-11:25: hub day tu vao dung o B2 dang vuong hon mot tieng. Hoi truoc bang ham kiem tra cua game, o server vua tu choi thi de 10 phut.
                local clear, what = true, nil
                if b.cf then
                    clear, what = Mod.Handling.Clear(b.cf, size, { mine })
                end
                if not clear then
                    S.bayWhy = "ô " .. bay .. " vướng " .. tostring(what and what.Parent and what.Parent.Name) .. "/" .. tostring(what and what.Name)
                elseif os.clock() - ((S.badBay or {})[bay] or -1e9) > 600 then
                    table.insert(list, b)
                end
            end
        end
    end
    if #list == 0 and #all >= 5 then        -- moi o deu bao vuong thi nhieu kha nang phep thu sai: cu de server quyet
        all.frame = list.frame
        return all, room
    end
    return list, room
end
-- Vong nuoc da gan xong ma khong thay voi nao mo: hub hieu sai cach dau nuoc, dung tieu them, quay ve tu thuong.
function Do.dry(net)
    -- Do 30/12 02:27: ContractorOwned co Loop1 ngay luc dat tho, voi thi 3 phut sau moi mo. Tho con lam thi chua ket luan.
    local wait = not string.find(tostring(U.attr("ContractorOwned")), "Loop1") or (U.attr("ContractorJob") or "") ~= ""
    for _, h in ipairs(wait and {} or net.list) do
        wait = wait or h:GetAttribute("HostKind") == "CoolantTap" and h:GetAttribute("Wired") ~= false
    end
    S.dryAt = not wait and (S.dryAt or os.clock()) or nil
    return not wait and os.clock() - S.dryAt > 120
end
function Do.bay(net, rack, liquid)
    local ok, lot = pcall(function() return Mod.LotAccess.LotFor(rack) end)
    local list, room = Do.bays(net, ok and lot and lot:FindFirstChild("Building"), liquid, rack)
    if not room then
        return nil, "không thấy ô đặt tủ trong nhà này"
    end
    local best, far = nil, nil
    for _, b in ipairs(list) do
        local d = (b.mark.Position - rack:GetPivot().Position).Magnitude + (os.clock() - ((S.badBay or {})[b.bay] or -1e9) < 600 and 1e4 or 0)
        if b.cf and (not best or d < far) then
            best, far = b, d
        end
    end
    return best, not best and (liquid and "không còn ô đặt tủ nào có vòi nước trống" or "không còn ô đặt tủ nào có ổ 208 V trống") or nil
end
-- L8 LAP SAN: rap tay mot may L8 dau tien thi cua hang moi ban nguyen con (B_Shop:73 HandBuilt LiquidNode, dat hon 25%). Mot thung thay cho khoang 25 mon.
function Do.ready()
    if S.readyOff then
        return false
    end
    local ctx = U.shopCtx()
    ctx.Cash = 1e300
    local ok, can = pcall(Economy.CanBuy, "NodeL8Built", 1, ctx)
    return ok and can == true
end
-- Thung con nam trong container / kien chua mo: Do.crates lo truoc.
function Do.sealed(box)
    local on = box:GetAttribute("On")
    local outer = type(on) == "string" and U.parts(function(x) return x:GetAttribute("Uid") == on end)[1]
    local id = outer and tostring(outer:GetAttribute("PartId")) or ""
    return (string.find(id, "Container") or string.find(id, "Pallet")) ~= nil and outer:GetAttribute("Open") ~= true
end
-- So ray tu nuoc con chua co may nao danh cho no (tru may dang nam cho va may da mua chua ve).
function Do.railsLeft()
    local free = 0
    for _, r in ipairs(Do.racks()) do
        free = free + (r.liquid and r.bolted and 4 - r.count or 0)
    end
    local idle = #U.parts(function(x) return x:GetAttribute("Kind") == "Case" and x:GetAttribute("PartId") == "NodeL8" and not x:GetAttribute("Rail") end)
    return free - idle - (S.readyLeft or 0)
end
function Do.readyBuy(net, rack, done)
    local box = U.parts(function(x) return x:GetAttribute("Kind") == "Box" and x:GetAttribute("Contains") == "NodeL8Built" and x:GetAttribute("Open") ~= true and not Do.sealed(x) end)[1]
    if box then
        S.racking = true
        Work.leave()
        local model = Do.unbox(box, "NodeL8")
        S.readyFails = model and 0 or (S.readyFails or 0) + 1
        S.readyOff = S.readyFails >= 2 or nil       -- mo ra khong thay may: quay ve rap tay
        return done(model ~= nil, "mở thùng máy L8 mà không thấy máy")
    end
    -- Do 30/12 10:30: may L8 lap san ve thang ra san, khong co thung. Dem so vo NodeL8 trong nha de biet hang da ve.
    local have = #U.parts(function(x) return x:GetAttribute("Kind") == "Case" and x:GetAttribute("PartId") == "NodeL8" end)
    S.readyLeft = math.max(0, (S.readyWant or 0) - have)
    if not Do.ready() then
        return
    elseif S.readyLeft > 0 then
        if os.clock() - S.readyAt < 900 then
            S.rackWhy = "đã mua " .. S.readyLeft .. " máy L8 lắp sẵn, đang chờ giao"
        else
            log("mua L8 lap san 15 phut khong thay thung, quay ve rap tay")
            S.readyWant, S.readyOff = nil, true
        end
        return
    end
    local item, free = Economy.Item("NodeL8Built"), Do.railsLeft()       -- mua mot lan cho moi tu nuoc dang trong
    if free < 1 then
        return
    end
    free = math.min(free, 12, 10 - #(U.save().Economy.Orders or {}))      -- don cho nhieu qua thi be giao day
    local id = Do.hostCircuit(net, rack.model)
    local drop = not id and Do.dropNear(net, rack.model:GetPivot().Position, 7)      -- tu chua cam dien van dat may truoc: hang ve mat mot phut
    id = id or drop and drop.circuit
    local load, shed = Do.heat()
    local watts = id and math.min(Do.room(net, id), Do.room(net, 1)) or 0
    local n = item and math.min(free, math.floor(watts / 5800), math.floor((shed * 0.95 - load) / 580), math.floor(U.purse() * Cfg.buildPct / 100 / item.Price)) or 0
    if n < 1 then
        S.rackWhy = not id and "tủ nước chưa có điện" or "chờ đủ tiền hoặc đủ điện cho máy L8 kế tiếp"
        return
    end
    for _ = 1, n do
        local ok, code, text = U.call("ShopIntent", "Buy", "NodeL8Built", 1)
        log("mua may L8 lap san:", ok and "xong, doi giao" or U.why(code, text))
        if not ok then
            break
        end
        S.readyWant, S.readyAt = math.max(S.readyWant or 0, have) + 1, os.clock()
    end
end
function Do.rack()
    S.racking = false
    if not ON.build or not Mod.Rack or not ready("rack") or not U.free() or S.build or S.held then
        return
    end
    rest("rack", 8)
    if (S.rackFails or 0) >= 3 then
        S.rackFails = 0
        rest("rack", 600)
        return
    end
    local racks, net, r = Do.racks(), Do.net(), U.hrp()
    local back = r and r.Position
    if not back then
        return
    end
    local function done(ok, why)
        U.tele(back)
        S.rackFails = ok and 0 or (S.rackFails or 0) + 1
        S.rackWhy = not ok and why or nil
        S.rest.wire = nil
        if ok then
            S.leads = {}
        end
    end
    -- [1] = tu nuoc (chi nhan NodeL8), [2] = tu thuong
    local open, live, most = {}, {}, {}
    local free = not Do.hall() and Do.upFree(net)
    for _, k in ipairs(racks) do
        local q = k.liquid and 1 or 2
        if k.bolted and k.free then
            local good = (free or Do.hall() and Do.upFree(net, k.model:GetPivot().Position) or Do.netLive(net, k.model)) == true      -- tu co mang truoc, tu cho mang sau
            local room = Do.room(net, Do.hostCircuit(net, k.model))      -- trong cac tu co mang thi lay tu con nhieu dien nhat
            if not open[q] or good and not live[q] or good == live[q] and room > most[q] then
                open[q], live[q], most[q] = k, good, room
            end
        end
        if not k.bolted and k.count == 0 then
            local bay, why = Do.bay(net, k.model, k.liquid)
            if not bay then
                S.rackWhy = why
                return
            end
            S.racking = true
            Work.leave()
            S.status = "đặt tủ máy chủ"
            local home = k.model:GetPivot()
            log("tu may chu: day toi o " .. bay.bay)
            Do.go(home.Position)
            local ok = Do.part("nhac tu", home.Position, "Take", k.uid)
            if ok then
                U.tele((bay.cf * CFrame.new(0, 0, 6)).Position)
                task.wait(0.4)
                ok = Do.part("dat tu vao o", (bay.cf * CFrame.new(0, 0, 3)).Position, "PutDown", k.uid, bay.cf)
                if not ok then
                    S.badBay = S.badBay or {}
                    S.badBay[bay.bay] = os.clock()
                    Do.go(home.Position)
                    Do.part("tra tu ve cho cu", home.Position, "PutDown", k.uid, home)
                end
                task.wait(0.6)
                ok = ok and k.model:GetAttribute("Bolted") == true
            end
            log("tu may chu:", ok and "da bat vit" or "chua bat vit duoc")
            S.rackBuy = not ok and S.rackBuy or nil       -- tu nay xong thi lan sau het ray duoc mua tu nua
            return done(ok, "chưa đặt được tủ vào ô " .. bay.bay)
        end
    end
    for _, c in ipairs(Do.cases()) do
        local part = Machine.Part(tostring(c.model:GetAttribute("PartId")))
        local open = open[part and part.Liquid and 1 or 2]
        if open and Do.isNode(c.model) and c.model:GetAttribute("State") == "Loose" and not c.model:GetAttribute("Rail") and Do.boots(c.machine) then
            S.racking = true
            Work.leave()
            S.status = "đẩy máy chủ vào tủ"
            local home = c.model:GetPivot()
            local ok = Do.uncover(c.model)
            Do.go(home.Position)
            ok = ok and Do.part("nhac may chu", home.Position, "Take", c.uid)
            if ok then
                local front = (open.model:GetPivot() * CFrame.new(0, 0, 5)).Position
                U.tele(front)
                task.wait(0.3)
                ok = Do.part("day vao ray " .. open.free, front, "Rack", c.uid, open.uid, open.free)
                if not ok then
                    Do.go(home.Position)
                    Do.part("tra may chu ve cho cu", home.Position, "PutDown", c.uid, home)
                end
            end
            return done(ok, "chưa đẩy được máy chủ vào tủ")
        end
    end
    local hall = Do.hall()
    local wet = hall and not Do.dry(net)
    local want = wet and "RackR4L" or "RackR4"      -- Hall 9: moi tu mua them deu la tu nuoc
    local box = U.parts(function(x) return x:GetAttribute("Kind") == "Box" and x:GetAttribute("Contains") == want and x:GetAttribute("Open") ~= true and not Do.sealed(x) end)[1]
    if box then
        S.racking = true
        Work.leave()
        return done(Do.unbox(box, want) ~= nil, "không mở được thùng tủ")
    end
    if open[wet and 1 or 2] then
        S.rackWhy = nil
        if not wet then
            return
        end
        Do.readyBuy(net, open[1], done)
        if S.racking or not Do.ready() or Do.railsLeft() > 0 then
            return      -- moi ray da co may danh cho no thi dat san lo tu ke tiep
        end
    end
    -- Het ray trong: mua tu khi da co card loai tu / du tien cho ca dan. Mua 10 phut khong thay hang thi mua lai.
    S.rackBuy = S.rackBuy and os.clock() - S.rackBuy < 600 and S.rackBuy or nil
    if S.rackBuy and os.clock() - S.rackBuy < 300 then
        S.rackWhy, S.racking = "đã mua tủ, đang chờ giao", true
        return
    end
    local load, shed = Do.heat()
    local cards, spare = 0, nil
    for id, items in pairs(Do.stock()) do
        local part = Machine.Part(id)
        cards = cards + (part.Kind == "Gpu" and part.Form == "Rack" and #items or 0)
    end
    if hall then
        local bays = Do.bays(net, Do.building(), wet)
        spare = bays[1]
        if not spare then
            S.rackWhy = S.bayWhy or "chờ thợ gắn vòng nước hoặc mở thêm khu tủ"
            return
        elseif not S.rackBuy and Do.room(net, 1) >= 25000 and shed * 0.95 - load >= 2500 and U.purse() * Cfg.buildPct / 100 >= (wet and 1100000 or 170000) and Economy.CanBuy(want, 1, U.shopCtx()) then
            -- Mot tu nuoc day may khoang 6 trieu. Du tien thi mua toi 4 tu mot luot, moi tu mot don.
            local n = wet and math.max(1, math.min(4, #bays, math.floor(U.purse() / 12e6), math.floor(Do.room(net, 1) / 25000))) or 1
            local ok, code, text
            for i = 1, n do
                local fine, c, words = U.call("ShopIntent", "Buy", want, 1)
                if i == 1 then
                    ok, code, text = fine, c, words
                end
                if not fine then
                    n = i - 1
                    break
                end
            end
            log("mua tu " .. want .. ":", ok and "xong " .. n .. " cai, doi giao" or U.why(code, text))
            S.rackBuy = ok and os.clock() or nil
            rest("rack", ok and 20 or 120)
        else
            S.rackWhy = S.coolWhy or "đang để dành tiền cho tủ nước và máy L8"
        end
        return
    end
    for _, h in ipairs(net.list) do      -- phai con mot o 208 V trong cho tu
        spare = spare or h:GetAttribute("HostKind") == "Outlet" and string.find(h.Name, "^Drop") and Do.ports(h)[1] and Do.dropNear(net, Do.ports(h)[1].at, 1) or nil
    end
    if spare and not S.rackBuy and shed * 0.95 - load >= 2200 and U.purse() * Cfg.buildPct / 100 >= (cards > 0 and 30000 or 170000) and Economy.CanBuy("RackR4", 1, U.shopCtx()) then
        local ok, code, text = U.call("ShopIntent", "Buy", "RackR4", 1)
        log("mua tu RackR4:", ok and "xong, doi giao" or U.why(code, text))
        S.rackBuy = ok and os.clock() or nil
        rest("rack", ok and 20 or 120)
    end
end-- Mon co san, gia mon mua duoc, danh sach theo loai.
function Do.market()
    local stock, price, byKind, ctx = Do.stock(), {}, {}, U.shopCtx()
    local rich, seen = {}, {}
    for k, v in pairs(ctx) do
        rich[k] = v
    end
    rich.Cash = 1e300       -- hoi "da mo khoa chua", con gia tien thi tinh rieng
    local function put(id)
        local part = Machine.Part(id)
        if part and not seen[id] then
            seen[id] = true
            byKind[part.Kind] = byKind[part.Kind] or {}
            table.insert(byKind[part.Kind], id)
        end
    end
    for _, group in ipairs(Economy.Catalogue(ctx)) do
        for _, item in ipairs(group.Items) do
            if type(item.Price) == "number" and Machine.Part(item.Id) and Economy.CanBuy(item.Id, 1, rich) then
                price[item.Id] = item.Price
                put(item.Id)
            end
        end
    end
    for id in pairs(stock) do
        put(id)
    end
    return stock, price, byKind
end
-- THAY MAY CU. Dien hoac nhiet het cho thi may yeu giu cho cua may chu N4 (do 29/12: FrameHex 660 TF an gan bang N4 1.600 TF).
-- Ban nguyen con: ShopIntent "Sell", uid; may phai tat va khong con day nao cam (S_SellList Wholes:1638, Store_Sell:1543).
-- Chi ban khi da tinh duoc may N4 du 4 card, du tien, con ray trong, va manh hon tong may bo di it nhat 30%.
function Do.common(c)       -- may thuong, du mon, khong khoa. Card gioi han thi Do.dismiss thao ra giu lai; mon gioi han khac (vo, nguon...) thi de yen ca may
    local case = Machine.Part(tostring(c.model:GetAttribute("PartId")))
    local fine = not (case and case.Exclusive) and c.model:GetAttribute("State") == "Loose" and not c.model:GetAttribute("Rail") and not Do.isNode(c.model) and Do.boots(c.machine)
        and c.model:GetAttribute("Locked") ~= true
    for _, s in ipairs(fine and Machine.Sockets(c.machine) or {}) do
        local part = s.Part and Machine.Part(s.Part.Id)
        if part and part.Exclusive and part.Kind ~= "Gpu" then
            fine = false
        end
    end
    -- LockedIn = trong may co mon bi khoa (game tu khoa do tu thung mua le, B_SellLock:2). Chi la card thi thao ra giu lai duoc.
    if fine and (c.model:GetAttribute("LockedIn") or "") ~= "" then
        local keep = Do.keepsakes(c)
        fine = #keep > 0
        for _, k in ipairs(keep) do
            fine = fine and k.part.Kind == "Gpu"
        end
    end
    return fine
end
function Do.keepsakes(c)        -- mon trong may khong duoc ban theo: do gioi han hoac do bi khoa
    local list = {}
    for _, x in ipairs(U.parts(function(m) return m:GetAttribute("State") == "Seated" and m:GetAttribute("Machine") == c.uid end)) do
        local part = Machine.Part(tostring(x:GetAttribute("PartId")))
        if part and (part.Exclusive or x:GetAttribute("Locked") == true) then
            table.insert(list, { model = x, part = part })
        end
    end
    return list
end
function Do.retire()
    if not (ON.swapOld and ON.build) or not ready("retire") or not U.free() or S.build or S.held or S.rowUndo or not Mod.Rack then
        return
    end
    rest("retire", 20)
    S.retireAt, S.retireText = nil, nil
    local net = Do.net()
    if Do.hall() then       -- Hall 9 chi con ba o tuong 1.800 W: sau 4 phut ma may thuong van tat thi ban
        for _, c in ipairs(os.clock() - (S.movedAt or os.clock()) > 240 and (U.attr("Glitch") or "") == "" and Do.cases() or {}) do
            if not c.on and Do.common(c) then
                log("Hall 9: may " .. tostring(c.model:GetAttribute("PartId")) .. " khong con cho cam, ban")
                return Do.dismiss(c, net)
            end
        end
        return
    end
    local dark, idle = Do.darkRacks(net)
    -- Tu khong co mang thi Do.wire luon bao thieu day: do chinh la ly do phai bo may cu, khong phai ly do de cho.
    if #dark == 0 and (S.wireWhy or S.needPower) or os.clock() - (S.cordAt or -1e9) < 20 or #(U.save().Economy.Orders or {}) > 0 or (U.attr("Glitch") or "") ~= "" then
        return
    end
    local port = #dark > 0 and (idle > 0 or not Do.rackSpot(net))
    if S.darkLast and #dark < S.darkLast then
        S.portTries = 0
    end
    S.darkLast = #dark
    if port and os.clock() - (S.portAt or -1e9) < 150 then
        S.retireText = "đang nối mạng cho tủ mới"
        return
    elseif port and (S.portTries or 0) >= 3 then     -- da bo ba may ma tu van khong co mang: loi o cho khac, dung ban nua
        S.retireText = "đã nhường 3 cổng mạng mà tủ vẫn chưa có mạng, ngừng bán máy"
        return
    end
    local load, shed = Do.heat()
    local heat = shed * 0.95 - load
    local rack, room = Do.rackSpot(net)
    if not port and rack and math.min(room, heat) >= 2300 then
        return          -- con cho cho mot N4 day du: Do.build tu rap them, chua can bo may nao
    end
    if not port and not rack and Do.clearDrop(net, load, shed) then
        return
    end
    local olds = {}
    for _, c in ipairs(Do.cases()) do
        if Do.common(c) then
            c.tf, c.watts, c.port = Machine.Compute(c.machine), math.max(Machine.Draw(c.machine), 1), 0
            for _, p in ipairs(port and Do.ports(Do.caseHost(net, c)) or {}) do
                local plug = p.type == "Net" and p.plug and net.plugs[p.plug]
                local far = plug and Do.hostOf(net, Do.other(plug))
                c.port = far and (far:GetAttribute("HostKind") == "Router" and 2 or 1) or c.port
            end
            if not port or c.port > 0 then
                table.insert(olds, c)
            end
        end
    end
    -- Thieu cong mang: may cam thang vao router truoc (rut la co cong ngay), roi may yeu nhat. Thieu dien, nhiet: may ton dien nhat tren moi TF.
    table.sort(olds, function(a, b)
        if a.port ~= b.port then
            return a.port > b.port
        elseif port then
            return a.tf < b.tf
        end
        return a.tf / a.watts < b.tf / b.watts
    end)
    local stock, price, byKind = Do.market()
    local function whole(p)     -- dan du 4 card, hoac chi con rap not (da co card)
        return p and (p.count >= 4 or p.count == 0) and p or nil
    end
    if not port and whole(Do.nodePlan(stock, price, byKind, U.purse() * Cfg.buildPct / 100, heat)) then
        return          -- chua bo may nao cung du cho cho mot N4 day card
    end
    local freed, lost, plan, count = 0, 0, nil, 0
    for _, c in ipairs(olds) do
        if not plan then
            freed, lost, count = freed + c.watts, lost + c.tf, count + 1
            if port and idle >= lost * 1.3 then      -- may moi da nam san trong tu, chi cho mang
                plan = { compute = idle }
                break
            elseif port and count > 1 then      -- moi lan chi can mot cong mang
                break
            end
            local p = Do.nodePlan(stock, price, byKind, U.purse() * Cfg.buildPct / 100, heat + freed, freed, port)
            plan = whole(p)
        end
    end
    if not plan then
        S.retireText = #olds == 0 and "không còn máy cũ nào để thay" or not Do.rackSpot(net, 1e9) and "chưa có tủ nào còn chỗ trống" or "chưa đủ tiền cho máy chủ mới"
        return
    elseif plan.compute < lost * 1.3 then
        S.retireText = "máy đang có vẫn đáng giữ"
        return
    end
    S.retireAt = os.clock()         -- Do.buildPlan cho: chua bo du may thi dung mua N4 thieu card
    local c = olds[1]
    log(string.format("thay may cu: bo %s (%.0f TF, %.0f W), %d may nhuong cho %s", tostring(c.model:GetAttribute("PartId")), c.tf, c.watts, count, "N4 " .. math.floor(plan.compute) .. " TF"))
    return Do.dismiss(c, net, port)
end
function Do.off(c)      -- tat may dang chay
    local ok, code, text = true, nil, nil
    if c.model:GetAttribute("Running") == true then
        ok, code, text = Do.near(c.model, "PartIntent", "Power", c.uid)
        local t0 = os.clock()
        while ok and c.model:GetAttribute("Running") == true and os.clock() - t0 < 5 do
            task.wait(0.3)
        end
    end
    return ok, code, text
end
-- Rut mot dau day dang cam o cong p, dat xuong quanh cho "around". stand = cho dung de rut.
function Do.pull(plug, p, around, stand)
    local uid = plug:GetAttribute("Uid")
    U.tele(stand)
    local ok, code = Do.part("rut day " .. p.name, p.at, "Take", uid)
    if not ok then
        return false, code
    end
    -- Do 30/12 00:10: dat dau day giua khong trung bi NoSurface roi server tu tha day xuong (NotHeld). Dau day roi khoi may la du.
    local function down()
        return plug:GetAttribute("State") ~= "Held" and plug:GetAttribute("State") ~= "Plugged"
    end
    task.wait(0.3)
    if not Do.place(plug, around, function() return not down() end) and not down() then
        local other = Do.other(plug)        -- dat canh dau kia, noi chac chan co mat phang
        if other and other:GetAttribute("State") == "Loose" then
            U.tele(other:GetPivot().Position + Vector3.new(0, 3, 1))
            Do.part("dat dau day canh dau kia", nil, "PutDown", uid, other:GetPivot() + Vector3.new(0.8, 0, 0))
        else        -- day ngan, dau kia dang cam: dat ngay duoi chan cong
            local hit, body = Mod.Handling.Drop(p.at, 14, { plug }), Mod.Handling.RootOf(plug)
            local far, len = other and other:GetPivot().Position, tonumber(plug:GetAttribute("Length") or plug.Parent:GetAttribute("Length")) or 4
            local sent = 0
            U.tele(stand)
            -- Do 30/12 01:50: day Patch dai 4, cac cho cach 3 stud tro len deu TooShort, ngay chan cong thi vuong. Do tung cho con trong trong tam day.
            for _, dist in ipairs(hit and body and { 0, 0.6, 1.2, 1.8, 2.4 } or {}) do
                for i = 0, dist > 0 and 7 or 0 do
                    local at = hit.Position + Vector3.new(math.cos(i * math.pi / 4) * dist, body.Size.Y / 2, math.sin(i * math.pi / 4) * dist)
                    local spot = sent < 8 and not down() and (not far or (at - far).Magnitude <= len - 0.2) and Mod.Handling.Settle(CFrame.new(at), body.Size, { plug })
                    if spot then
                        sent = sent + 1
                        Do.part("dat dau day duoi chan cong", nil, "PutDown", uid, spot)
                    end
                end
            end
            if sent == 0 then
                log(string.format("day ngan: khong co cho dat trong tam %.1f stud, san cach dau kia %.1f", len, hit and far and (hit.Position - far).Magnitude or -1))
            end
        end
    end
    local t0 = os.clock()
    while not down() and os.clock() - t0 < 2 do
        task.wait(0.2)
    end
    if down() then
        S.held = nil
        return true
    end
    U.tele(stand)       -- khong dat duoc o dau: cam lai cho cu, dung de tay ban
    if U.call("PowerIntent", "Plug", uid, p.host, p.name) then
        S.held = nil
    end
    return false, "Cord", "dau day van chua roi khoi tay hoac khoi may"
end
function Do.eject(c, card, part)        -- thao mot card gioi han hoac bi khoa khoi may sap ban, de nam lai trong nha
    local at, path = c.model:GetPivot().Position, card:GetAttribute("Socket")
    Do.go(at)
    if not Do.part("thao card gioi han " .. tostring(part.Name), at, "Take", card:GetAttribute("Uid")) then
        return false
    elseif Do.place(card, at) then
        return true
    end
    Do.go(at)
    Do.part("gan lai card", at, "Seat", card:GetAttribute("Uid"), c.uid, path)
    return false
end
-- Keo mot N4 ra khoi ray de lap them card (S_Rack CanSwap: card khong thay duoc khi may con trong tu). Lap xong Do.rack day lai, Do.wire cam lai day.
function Do.unrack(c)
    local net = Do.net()
    local rail, shelf = c.model:GetAttribute("Rail"), net.hosts[tostring(c.model:GetAttribute("On"))]
    if not shelf then
        return false
    end
    S.tries["gap" .. c.uid], S.tries["gapAt" .. c.uid] = (S.tries["gap" .. c.uid] or 0) + 1, os.clock()
    local uid = shelf:GetAttribute("Uid")
    local rear, front = (shelf:GetPivot() * CFrame.new(0, 0, -4)).Position, (shelf:GetPivot() * CFrame.new(0, 0, 5)).Position
    local ok, code, text = Do.off(c)
    for _, p in ipairs(ok and Do.ports(Do.caseHost(net, c)) or {}) do
        local plug = p.plug and net.plugs[p.plug]
        if ok and plug then
            ok, code, text = Do.pull(plug, p, rear, rear)
        end
    end
    if ok then
        U.tele(front)
        ok, code = Do.part("keo may chu ra khoi ray " .. tostring(rail), front, "Take", c.uid)
        if ok and not Do.place(c.model, (shelf:GetPivot() * CFrame.new(0, 0, 8)).Position) then
            U.tele(front)
            Do.part("day lai vao ray", front, "Rack", c.uid, uid, rail)
            ok, code, text = false, "BadSpot", "khong co cho dat may chu truoc tu"
        end
    end
    log("keo N4 ra lap them card:", ok and "xong" or U.why(code, text))
    return ok
end
-- CAC TU DA DAY MA KHONG CON O 208 V: o do dang nuoi bo chia cho may thuong. Mot o nuoi duoc 4 may N4 = 6.400 TF, ba FrameHex chi 1.980 TF.
-- Ban may thuong tren o co it TF nhat, rut bo chia ra (B_Guide:215 "Unplug the drop splitter there"), Do.rack se mua tu dat vao. Tra ve true = dang lo viec nay.
function Do.clearDrop(net, load, shed)
    local racks, drops, rigs = Do.racks(), {}, 0
    for _, r in ipairs(racks) do
        if not r.bolted or r.free then
            return false
        end
    end
    if #racks == 0 or Do.dropNear(net, racks[1].model:GetPivot().Position, 1e9) then
        return false        -- con o trong: Do.rack tu mua tu, chi cho nhiet hoac tien
    end
    for _, h in ipairs(net.list) do
        local cord = h:GetAttribute("HostKind") == "DropSplitter" and h:FindFirstChild("Cord")
        local plug = cord and cord:FindFirstChild("EndA")
        local id = plug and plug:GetAttribute("State") == "Plugged" and Do.hostCircuit(net, h)
        if id then
            drops[id] = { host = h, plug = plug, rigs = {}, tf = 0, watts = 0 }
        end
    end
    for _, h in ipairs(net.list) do
        local d = h:GetAttribute("HostKind") == "NetSwitch" and drops[Do.hostCircuit(net, h) or 0]
        if d then
            d.switch = h
        end
    end
    for _, c in ipairs(Do.cases()) do
        local d = not c.model:GetAttribute("Rail") and not Do.isNode(c.model) and drops[Do.circuit(net, c) or 0]
        if d then
            rigs = rigs + 1
            c.tf = Machine.Compute(c.machine)
            d.tf, d.watts, d.keep = d.tf + c.tf, d.watts + Machine.Draw(c.machine), d.keep or not Do.common(c)
            table.insert(d.rigs, c)
        end
    end
    local best
    for _, d in pairs(drops) do     -- o dang nuoi bo chia mang thi de sau cung: rut no la may o cac o kia mat mang
        if not d.keep and (not d.switch or #d.rigs == rigs) and (not best or d.tf < best.tf) then
            best = d
        end
    end
    if not best then
        for _, d in pairs(drops) do
            for _, c in ipairs(d.keep and d.rigs or {}) do
                if not Do.common(c) then
                    S.retireText = "không dọn được ổ điện: " .. tostring(Machine.Part(c.model:GetAttribute("PartId")).Name) .. " đang bị khóa hoặc có đồ giới hạn"
                end
            end
        end
        return S.retireText ~= nil
    end
    if #best.rigs > 0 then
        -- Do 30/12: mot N4 day card an 2.119-2.124 W, cho 1.600 TF, gia khoang 132.000.
        local fit = math.min(4, math.floor((math.min(shed * 0.95 - load, Do.room(net, 1)) + best.watts) / 2125))
        if fit * 1600 < best.tf * 1.3 then
            S.retireText = S.coolWhy or "máy đang có vẫn đáng giữ"
            return true
        elseif U.purse() < 8000 + fit * 150000 or U.purse() * Cfg.buildPct / 100 < 170000 or not Economy.CanBuy("RackR4", 1, U.shopCtx()) then
            S.retireText = "đang để dành tiền cho tủ máy chủ kế tiếp"
            return true
        end
        table.sort(best.rigs, function(a, b) return a.tf < b.tf end)
        S.retireText = "đang dọn máy yếu lấy ổ điện cho tủ mới"
        log(string.format("don o dien cho tu moi: bo %s (%.0f TF), con %d may tren o nay, thay bang %d may N4", tostring(best.rigs[1].model:GetAttribute("PartId")), best.rigs[1].tf, #best.rigs - 1, fit))
        Do.dismiss(best.rigs[1], net)
        return true
    end
    local r = U.hrp()
    local back = r and r.Position
    if not back or not ready("clearDrop") then
        return true
    end
    rest("clearDrop", 120)
    Work.leave()
    S.status = "tháo bộ chia điện"
    -- Rut dau day dang cam vao mot o, dung thap hon neu o treo cao, dat xuong canh "around".
    local function free(plug, around)
        local host = Do.hostOf(net, plug)
        for _, p in ipairs(host and Do.ports(host) or {}) do
            if p.plug == plug:GetAttribute("Uid") then
                local d = Vector3.new(around.X - p.at.X, 0, around.Z - p.at.Z)
                return (Do.pull(plug, p, around, p.at + (d.Magnitude > 0.5 and d.Unit * math.min(3, d.Magnitude) or Vector3.new(0, 0, 0)) + Vector3.new(0, p.at.Y - back.Y > 5 and -4 or 2.5, 0)))
            end
        end
        return true
    end
    local ok = true
    if best.switch then     -- khong con may thuong nao: bo chia mang chi con chiem mot cong router. Rut nguon truoc, neu khong Do.wire cam lai day Up ngay
        ok = free(best.switch:FindFirstChild("Cord"):FindFirstChild("EndA"), best.switch:GetPivot().Position)
        for _, p in ipairs(Do.ports(best.switch)) do
            local far = string.sub(p.name, 1, 2) == "Up" and p.plug and net.plugs[p.plug] and Do.other(net.plugs[p.plug])
            ok = ok and (not far or free(far, far:GetPivot().Position))
        end
    end
    ok = ok and free(best.plug, best.host:GetPivot().Position)
    U.tele(back)
    log("thao bo chia dien, tra o 208 V cho tu:", ok and "xong" or "chua duoc, 2 phut nua thu lai")
    if ok then
        S.dropFor, S.rackBuy, S.rest.rack, S.rest.clearDrop = os.clock(), nil, nil, nil
    end
    return true
end
-- Tat may, rut het day roi ban nguyen con. port = ban de lay cong mang cho tu.
function Do.dismiss(c, net, port)
    local r = U.hrp()
    local back, at = r and r.Position, c.model:GetPivot().Position
    if not back then
        return
    end
    Work.leave()
    S.status = "tháo máy cũ"
    local name = tostring(c.model:GetAttribute("PartId"))
    local ok, code, text = Do.off(c)
    local cords = 0
    for _, p in ipairs(ok and Do.ports(Do.caseHost(net, c)) or {}) do
        local plug = p.plug and net.plugs[p.plug]
        if ok and plug then
            ok, code, text = Do.pull(plug, p, at, at + Vector3.new(0, 3, 4))
            cords = cords + (ok and 1 or 0)
        end
    end
    for _, k in ipairs(ok and Do.keepsakes(c) or {}) do
        if ok and not Do.eject(c, k.model, k.part) then
            ok, code, text = false, "Card", "chua thao duoc card gioi han"
        end
    end
    local t0 = os.clock()
    while ok and (#Do.keepsakes(c) > 0 or (c.model:GetAttribute("LockedIn") or "") ~= "") and os.clock() - t0 < 4 do
        task.wait(0.3)
    end
    if ok and (#Do.keepsakes(c) > 0 or (c.model:GetAttribute("LockedIn") or "") ~= "") then     -- chot cuoi: con do gioi han hoac do khoa trong may thi khong ban
        ok, code, text = false, "Card", "trong may con do gioi han hoac do khoa"
    end
    if ok then
        ok, code, text = U.call("ShopIntent", "Sell", c.uid)
        log("ban may cu " .. name .. ":", ok and "+" .. U.money(tonumber(code) or 0) or U.why(code, text))
    end
    if ok then
        S.retired, S.retireFails = (S.retired or 0) + 1, 0
        if port then
            S.portAt, S.portTries, S.rest.freenet = os.clock(), (S.portTries or 0) + 1, nil
        end
        for _ = 1, cords do         -- rut not dau o cam de tra o dien, cong mang va dung lai soi day
            Do.reclaim()
        end
        S.rest.build = nil
    else
        log("thay may cu chua xong:", U.why(code, text))
        S.retireFails, S.retireAt = (S.retireFails or 0) + 1, nil        -- may van con do: Do.wire cam lai, Do.power bat lai
        rest("retire", S.retireFails >= 2 and 1800 or 180)
        S.retireText = "chưa bán được máy cũ, lát nữa thử lại"
    end
    U.tele(back)
end
function Do.fullHouse()     -- da du so may nguoi dung cho phep (chi dem may du mon)
    local n = 0
    for _, c in ipairs(Cfg.maxRigs > 0 and Do.cases() or {}) do
        n = n + (Do.boots(c.machine) and 1 or 0)
    end
    return Cfg.maxRigs > 0 and n >= Cfg.maxRigs
end
function Do.cancel()        -- nut "Huy dan dang rap": do da mua van nam trong nha, 10 phut sau moi tinh lai
    S.build, S.saving = nil, false
    rest("build", 600)
    log("da huy dan dang rap, 10 phut sau tinh lai")
end
function Do.buildPlan()
    S.saving, S.wantDrop, S.wantNet = false, false, false
    if not ON.wire then
        return nil, "cần bật Tự cắm dây trước"
    elseif S.retireAt and os.clock() - S.retireAt < 45 and ON.swapOld then
        local net = Do.net()
        local load, shed = Do.heat()
        local rack, free = Do.rackSpot(net)
        if not rack or math.min(free, shed * 0.95 - load) < 2300 then
            return nil, "đang tháo máy cũ lấy chỗ cho máy chủ mới"
        end
    elseif S.rowUndo or os.clock() - (S.cordAt or -1e9) < 15 then     -- day dang tuot: o trong luc nay la o cua may cu, dung tinh cho dan moi
        return nil, "chờ cắm lại dây cho máy cũ"
    elseif S.needPower and not Do.hall() then
        return nil, "chờ có ổ điện cho máy cũ (" .. (S.splitWhy or S.wireWhy or "hết ổ còn đủ điện") .. ")"
    elseif S.wireWhy and not Do.hall() and (S.built or os.clock() - (S.wireSince or 0) < 180) then      -- may cu qua xa, cho 3 phut khong cam duoc: van rap dan dau tien
        return nil, "chờ cắm xong máy cũ (" .. S.wireWhy .. ")"
    end
    local nets, _, room = Do.spots(0)
    local load, shed = Do.heat()
    if Mod.Rack and not Do.hall() and #Do.racks() > 0 then
        local stock, price, byKind = Do.market()
        local gap = Do.gap(Do.net(), stock, price, byKind, U.purse() * Cfg.buildPct / 100, shed * 0.95 - load)
        if gap then
            return gap
        end
    end
    -- Hoi ca hai loai tu: chi hoi tu thuong thi luc tu thuong day, tu nuoc trong khong bao gio duoc rap may L8 dau tien.
    if Mod.Rack and not Do.fullHouse() and (Do.rackSpot(Do.net()) or Do.hall() and Do.rackSpot(Do.net(), nil, nil, true)) then      -- con ray trong trong tu: may chu manh hon moi dan thuong
        local stock, price, byKind = Do.market()
        local node, want = Do.nodePlan(stock, price, byKind, U.purse() * Cfg.buildPct / 100, shed * 0.95 - load)
        if node then
            return node
        elseif want then
            S.saving = true
            return nil, "đang để dành tiền, máy chủ kế tiếp cần $" .. U.money(want.cost * 100 / Cfg.buildPct)
        end
    end
    if Do.hall() then
        return nil, S.jobWhy or S.coolWhy or S.rackWhy or "chờ thợ gắn vòng nước"
    end
    if ON.swapOld and Mod.Rack and #Do.racks() > 0 then       -- co tu roi thi khong mua them may thuong: chiem cong mang va dien cua may chu
        return nil, S.retireText or S.rackWhy or S.coolWhy or "các tủ đã đầy hoặc phòng đã nóng tới mức"
    end
    -- Cong router cuoi cung de danh noi bo chia mang.
    if Do.fullHouse() then
        return nil, "đã đủ số máy tối đa bạn đặt"
    end
    S.wantNet = #nets <= 1
    S.netSince = S.wantNet and (S.netSince or os.clock()) or nil
    if S.wantNet and (S.netting or os.clock() - S.netSince < 20) then
        return nil, S.netWhy or "đang thêm bộ chia mạng"
    elseif #nets == 0 then
        return nil, S.netWhy or "router hết cổng mạng"
    end
    local watts = math.min(room, shed * 0.95 - load)
    -- Nha kho: con it dien thi dat them bo chia truoc, dan lon loi hon dan be ti. Nha khac khong co o 208 V: sau 20 giay cu tinh tiep.
    S.wantDrop = room < 1300 and shed * 0.95 - load >= 1300
    S.dropSince = S.wantDrop and (S.dropSince or os.clock()) or nil
    if S.wantDrop and (S.splitting or os.clock() - S.dropSince < 20) then
        return nil, S.splitWhy or "đang tìm chỗ đặt thêm bộ chia điện"
    end
    if watts < 150 then
        return nil, room < 150 and "mạch điện đã đầy" or S.coolWhy or "phòng quá nóng, không thêm máy được"
    end
    local stock, price, byKind = Do.market()
    local now, budget = U.num("SiteCompute"), U.purse() * Cfg.buildPct / 100
    local base, best, dream = Do.earn(now), nil, nil
    local function consider(machine, caseId, uid, first)
        local boards = (Machine.Summary(machine).Count.Motherboard or 0) > 0 and { false } or byKind.Motherboard or {}
        local least = (Machine.Summary(machine).Count.Gpu or 0) > 0 and 0 or 1      -- da co card: chi can mua not RAM, nguon...
        for _, board in ipairs(boards) do
            for _, gpu in ipairs(byKind.Gpu or {}) do
                for n = least, 8 do
                    local p = Do.assemble(machine, board, gpu, n, stock, byKind, price)
                    if not p or p.draw > watts then
                        break
                    end
                    local tiny = p.compute < now * 0.15      -- dan be ti chi chiem cho cam va dien (do 29/12: hub mua ca dan +12 TF)
                    p.cost, p.caseId, p.uid, p.gpu, p.count = p.cost + first, caseId, uid, gpu, n
                    p.money = Do.earn(now + p.compute) - base
                    -- Suc may du ra van lam huan luyen nhanh hon: tinh them 5 moi TF. Lay dan co lai nhat sau 4 gio.
                    p.score = (p.money + p.compute * 5) * 240 - p.cost
                    if p.score > 0 and not tiny then
                        if p.cost <= budget and (not best or p.score > best.score) then best = p end
                        if not dream or p.score > dream.score then dream = p end
                    end
                end
            end
            task.wait()
        end
    end
    for _, c in ipairs(Do.cases(true)) do       -- vo may do dang thi lam not cai do
        if not c.on and not c.model:GetAttribute("Rail") and not Do.isNode(c.model) and not Do.boots(c.machine) then
            consider(c.machine, c.model:GetAttribute("PartId"), c.uid, 0)
        end
    end
    if not best then
        for _, id in ipairs(byKind.Case or {}) do
            if Machine.Part(id).Mass == "TwoHands" and Machine.Part(id).Form ~= "Server" then     -- node cho tu rack thi khong rap kieu nay
                consider(Machine.New(id), id, nil, stock[id] and 0 or price[id])
            end
        end
    end
    if best then
        best.name = best.count == 0 and tostring(Machine.Part(best.caseId).Name) .. ", ráp nốt món còn thiếu" or string.format("%s, %d x %s", tostring(Machine.Part(best.caseId).Name), best.count, tostring(Machine.Part(best.gpu).Name))
        return best
    end
    S.saving = dream ~= nil
    return nil, dream and "đang để dành tiền, dàn máy kế tiếp cần $" .. U.money(dream.cost * 100 / Cfg.buildPct) or "không còn dàn máy nào có lời với điện và nhiệt hiện tại"
end

function Do.go(pos)
    return U.tele(pos + Vector3.new(0, 3, 4))
end
-- Goi PartIntent va in ra ket qua; dung xa thi lai sat hon thu lai mot lan.
function Do.part(name, near, ...)
    -- Thiet bi dien va dau day mang attribute Intent = ten remote cua no (GrabController:5368-5387).
    local verb, uid = ...
    local m = (verb == "Take" or verb == "PutDown") and U.parts(function(x) return x:GetAttribute("Uid") == uid end)[1]
    local remote = m and type(m:GetAttribute("Intent")) == "string" and m:GetAttribute("Intent") or "PartIntent"
    local ok, code, text = U.call(remote, ...)
    if not ok and code == "TooFar" and near then
        U.tele(near + Vector3.new(1.5, 2, 1.5))
        ok, code, text = U.call(remote, ...)
    end
    if ok and verb == "Take" then
        S.held = { uid = uid, at = m and near and CFrame.new(near) or nil }
    elseif ok and (verb == "PutDown" or verb == "Seat" or verb == "Rack") then
        S.held = nil
    end
    log("rap: " .. name .. ":", ok and "xong" or tostring(code) .. " " .. U.why(code, text))
    return ok, code
end
-- Viec truoc bo do ma tay van cam do (khong tim duoc cho dat): dat xuong truoc da, khong thi moi viec sau deu hong.
function Do.tidy()
    local held = S.held
    if S.home ~= U.tier() then       -- sang nha khac: quen het moi thu da biet ve nha cu
        if S.home then
            log("da sang nha " .. U.tier() .. ", do lai o dien va cam day tu dau")
            S.tries, S.badPort, S.leads, S.build, S.buildStop, S.rowUndo, S.rowOff, S.rowRuns = {}, nil, {}, nil, nil, nil, nil, nil
            S.splitFails, S.splitWhy, S.splitBuy, S.wireSince, S.needPower, S.wantDrop = 0, nil, nil, nil, false, false
            S.netFails, S.netWhy, S.netBuy, S.netAt, S.needNet, S.wantNet = 0, nil, nil, nil, false, false
            S.rackFails, S.rackWhy, S.rackBuy = 0, nil, nil
            S.portTries, S.darkLast, S.portAt, S.retireFails, S.stopTill, S.stops = 0, nil, nil, 0, nil, 0
            S.readyWant, S.readyFails, S.readyOff = nil, 0, nil
            S.acFails, S.coolWhy, S.acBuy, S.acAt = 0, nil, nil, nil
            for key in pairs(S.rest) do
                if string.sub(key, 1, 4) == "wire" or string.sub(key, 1, 2) == "pw" or key == "split" or key == "switch" then
                    S.rest[key] = nil
                end
            end
        end
        S.home, S.movedAt = U.tier(), os.clock()
    end
    if not held and S.full and os.clock() - S.full > 20 then       -- inject lai giua chung: do ban cu dang cam van nam tren tay
        local mine, what = U.parts(function(x) return x:GetAttribute("State") == "Held" and x:GetAttribute("Holder") == LP.UserId end)[1], nil
        S.full = nil
        for _, x in ipairs(not mine and CollectionService:GetTagged("Part") or {}) do        -- in ra de biet tay dang ban vi cai gi
            if x:GetAttribute("Holder") == LP.UserId then
                what = tostring(x:GetAttribute("Kind")) .. " " .. tostring(x:GetAttribute("PartId")) .. " State=" .. tostring(x:GetAttribute("State")) .. " Owner=" .. tostring(x:GetAttribute("Owner"))
            end
        end
        if not mine then
            log("game bao tay dang cam do nhung hub khong thay mon nao cua minh: " .. tostring(what))
        end
        held = mine and { uid = mine:GetAttribute("Uid") } or nil
        S.held = held
    end
    if not held or not ready("tidy") or not U.free() then
        return
    end
    rest("tidy", 5)
    local model = U.parts(function(x) return x:GetAttribute("Uid") == held.uid and x:GetAttribute("State") == "Held" end)[1]
    local r = U.hrp()
    if not model or not r then
        S.held = nil
        return
    end
    log("tay con cam do, dat xuong")
    if not Do.place(model, r.Position) and held.at then
        Do.go(held.at.Position)
        Do.part("tra ve cho cu", held.at.Position, "PutDown", held.uid, held.at)
    end
end
-- Cong dien va mang nam o mat -X cua may; dau cam can khoang trong o do, vuong thi server tra NoRoom (CableController:4467-4511).
function Do.portClear(spot, size, model)
    return Mod.Handling.Clear(spot * CFrame.new(-(size.X / 2 + 1), 0, 0), Vector3.new(1.9, size.Y * 0.9, size.Z * 0.9), { model }) == true
end
-- May bi vuong cho cam: nhac len, dat lai gan do, xoay sao cho mat cam day hong. Day dang cam san neu bi tuot thi Do.wire cam lai.
function Do.nudge(model)
    local uid = model:GetAttribute("Uid")
    S.tries["nudge" .. uid] = (S.tries["nudge" .. uid] or 0) + 1
    if S.tries["nudge" .. uid] > 3 then
        return false
    end
    local at = model:GetPivot()
    Do.go(at.Position)
    if not Do.part("nhac may bi vuong cho cam day", at.Position, "Take", uid) then
        return false
    end
    if Do.place(model, at.Position) then
        return true
    end
    Do.go(at.Position)
    Do.part("tra may ve cho cu", at.Position, "PutDown", uid, at)
    return false
end
-- Do cao san nha: lay cho thap nhat duoi chan cac may. Do o cho nguoi choi dung thi sai khi dang dung tren be giao hang.
function Do.floor(skip)
    local y
    for _, c in ipairs(Do.cases(true)) do
        if c.model ~= skip and c.model:GetAttribute("State") == "Loose" and not c.model:GetAttribute("Rail") then
            local hit = Mod.Handling.Drop(c.model:GetPivot().Position, 8, { c.model })
            y = hit and math.min(y or math.huge, hit.Position.Y) or y
        end
    end
    return y
end
-- Dat mon dang cam xuong san quanh mot diem. Cho dat do chinh ham cua game tinh (Handling.Drop, Settle), server dung cung ham do de xet.
function Do.place(model, around, test)
    local H, r = Mod.Handling, U.hrp()
    local body = H and H.RootOf(model)
    local foot = body and r and H.Drop(r.Position, 14, { model })
    if not foot then
        return false
    end
    local uid, size, floor, sent = model:GetAttribute("Uid"), body.Size, foot.Position.Y, 0
    local case = model:GetAttribute("Kind") == "Case"
    local room = Do.floor(model) or floor
    local top = math.max(floor, room)
    local why = { cao = 0, xa = 0, vuong = 0 }
    for _, dist in ipairs({ 3, 4.5, 6, 8, 10, 13, 16 }) do
        for i = 0, 7 do
            local x, z = math.cos(i * math.pi / 4), math.sin(i * math.pi / 4)
            local at = Vector3.new(around.X + x * dist, floor, around.Z + z * dist)
            if test and not test(at) then
                why.xa = why.xa + 1
            else
                local hit = H.Drop(Vector3.new(at.X, top + 3, at.Z), 5 + math.abs(floor - room), { model })
                if hit and math.abs(hit.Position.Y - floor) >= 0.6 and math.abs(hit.Position.Y - room) >= 0.6 then
                    hit = nil
                end
                if not hit then
                    why.cao = why.cao + 1
                end
                local spot
                for turn = 0, hit and (case and 3 or 0) or -1 do
                    spot = spot or H.Settle(CFrame.new(hit.Position + Vector3.new(0, size.Y / 2, 0)) * CFrame.Angles(0, turn * math.pi / 2, 0), size, { model })
                    if spot and case and not Do.portClear(spot, size, model) then
                        spot = nil
                    end
                end
                why.vuong = why.vuong + (hit and not spot and 1 or 0)
                if spot then
                    U.tele(Vector3.new(at.X - x * 4, hit.Position.Y + 3, at.Z - z * 4))
                    sent = sent + 1
                    if Do.part("dat xuong", nil, "PutDown", uid, spot) then
                        return true
                    elseif sent >= 5 then
                        return false
                    end
                end
            end
        end
    end
    if model:GetAttribute("State") ~= "Held" then        -- do da tu roi khoi tay
        return false
    end
    log(string.format("rap: khong co cho dat quanh (%.0f,%.0f), san %.1f / %.1f: xa day hoac chat %d, sai do cao %d, vuong %d, server tu choi %d", around.X, around.Z, floor, room, why.xa, why.cao, why.vuong, sent))
    return false
end
-- Mon bi de len tren thi server tra Covered: nhac thu nam tren (attribute On = Uid mon duoi) ra cho khac truoc.
function Do.uncover(model)
    for _ = 1, 6 do
        local top, uid = nil, model:GetAttribute("Uid")
        for _ = 1, 6 do
            local above = U.parts(function(x) return x:GetAttribute("On") == uid and x:GetAttribute("State") == "Loose" end)[1]
            if not above then
                break
            end
            top, uid = above, above:GetAttribute("Uid")
        end
        if not top then
            return true
        end
        local home = top:GetPivot()
        local at = home.Position
        Do.go(at)
        if not Do.part("nhac mon de len tren", at, "Take", uid) then
            return false
        elseif not Do.place(top, at) then
            Do.go(at)
            Do.part("tra ve cho cu", at, "PutDown", uid, home)
            return false
        end
    end
    return false
end
-- Lay mot mon ra khoi thung, tra ve model cua mon do.
function Do.unbox(box, id)
    local known, at = {}, box:GetPivot().Position
    for _, m in ipairs(U.parts()) do
        known[m:GetAttribute("Uid")] = true
    end
    if box:GetAttribute("Open") == true then
        Do.go(at)       -- kien da mo: cho mon ke tiep troi len
    else
        if not Do.uncover(box) then
            return nil
        end
        Do.go(at)
        if not Do.part("mo thung " .. id, at, "OpenBox", box:GetAttribute("Uid")) then
            return nil
        end
    end
    local t0 = os.clock()
    while os.clock() - t0 < 6 do
        task.wait(0.3)
        local m = U.parts(function(x)
            return (x:GetAttribute("PartId") == id or x:GetAttribute("Kind") == id) and x:GetAttribute("Kind") ~= "Box" and x:GetAttribute("State") == "Loose"
                and (not known[x:GetAttribute("Uid")] or box:GetAttribute("Content") == x:GetAttribute("Uid"))
        end)[1]
        if m then
            return m
        end
    end
    -- Do 29/12 19:14: kien RAM da mo tu truoc khong nha hang, hub thu lai dung kien do 3 lan roi ngung ca phien. Bo qua no 10 phut, dung thung khac.
    S.deadBox = S.deadBox or {}
    S.deadBox[box:GetAttribute("Uid")] = os.clock()
    log("rap: mo thung roi ma khong thay " .. id .. ", dung thung khac")
    return nil
end
-- Vo may moi giao nam o cua: neu xa router hoac o dien qua thi be vao cho gan ca hai.
function Do.settleCase(model, draw)
    local nets, powers = Do.spots(draw)
    local function close(list, at)
        for _, p in ipairs(list) do
            if (p.at - at).Magnitude <= 20 then
                return true
            end
        end
        return false
    end
    local function test(at)
        return close(nets, at) and close(powers, at)
    end
    local home = model:GetPivot()
    if test(home.Position) then
        return true
    end
    local spots = {}
    for _, a in ipairs(nets) do
        for _, b in ipairs(powers) do
            if (a.at - b.at).Magnitude < 38 and #spots < 40 then
                table.insert(spots, { at = (a.at + b.at) * 0.5, gap = (a.at - b.at).Magnitude })
            end
        end
    end
    table.sort(spots, function(a, b) return a.gap < b.gap end)
    if #spots == 0 then
        log("rap: router va o dien con trong cach nhau qua xa")
        return false
    end
    Do.go(home.Position)
    if not Do.part("nhac vo may", home.Position, "Take", model:GetAttribute("Uid")) then
        return false
    end
    for i = 1, math.min(#spots, 4) do
        if Do.place(model, spots[i].at, test) then
            return true
        end
    end
    Do.go(home.Position)
    Do.part("tra vo may ve cho cu", home.Position, "PutDown", model:GetAttribute("Uid"), home)
    return false
end
-- Dat mot thiet bi co day rieng (one = { model, plug }) vao cho diem cao nhat ma day toi mot trong cac o "ports", roi cam vao o do.
-- score(at) tra nil = cho nay khong dung duoc. Tra ve: cam duoc chua, o da chon, so cho da xet.
function Do.plant(one, ports, reach, step, name, score)
    local model, H, r = one.model, Mod.Handling, U.hrp()
    local home, back = model:GetPivot(), r and r.Position
    local foot, body = r and H.Drop(back, 14, { model }), H.RootOf(model)
    if not foot or not body then
        return false, nil, 0
    end
    Work.leave()
    S.status = "đặt thiết bị điện, mạng"
    local floor, list = Do.floor(model) or foot.Position.Y, {}
    local function socket(at)        -- o trong tam day, uu tien o gan nhat
        local best, far
        for _, p in ipairs(ports) do
            local d = (p.at - at).Magnitude
            if d <= reach and (not best or d < far) then
                best, far = p, d
            end
        end
        return best
    end
    local wideX = math.floor(reach / step) * step
    for _, p in ipairs(ports) do
        for x = -wideX, wideX, step do
            for z = -wideX, wideX, step do
                local at = Vector3.new(p.at.X + x, floor, p.at.Z + z)
                local s = socket(at) == p and score(at)
                if s then
                    table.insert(list, { at = at, score = s })
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.score > b.score end)
    local here = socket(home.Position) and score(home.Position)
    local placed = here and (not list[1] or here >= list[1].score - 12) or false
    if not placed and list[1] and Do.uncover(model) then
        log(string.format("%s: be tu (%.0f,%.0f,%.0f) toi gan (%.0f,%.0f,%.0f)", name, home.Position.X, home.Position.Y, home.Position.Z, list[1].at.X, floor, list[1].at.Z))
        Do.go(home.Position)
        if Do.part("nhac " .. name, home.Position, "Take", model:GetAttribute("Uid")) then
            local wide = math.max(body.Size.X, body.Size.Z) + 2.4      -- chua cho cam quanh thiet bi
            local function test(at)
                local flat = Vector3.new(at.X, floor, at.Z)
                return socket(flat) ~= nil and score(flat) and H.Clear(CFrame.new(Vector3.new(at.X, floor + 1.3, at.Z)), Vector3.new(wide, 1.6, wide), { model }) == true
            end
            local tried = {}
            for _, e in ipairs(list) do
                if #tried == 3 then
                    wide = math.max(body.Size.X, body.Size.Z) + 0.4        -- chat qua thi bot khoang trong
                end
                local fresh = #tried < 6 and not placed
                for _, t in ipairs(tried) do
                    fresh = fresh and (t - e.at).Magnitude > 3.9
                end
                if fresh then
                    table.insert(tried, e.at)
                    placed = Do.place(model, e.at, test)
                end
            end
            if not placed then
                Do.go(home.Position)
                Do.part("tra " .. name .. " ve cho cu", home.Position, "PutDown", model:GetAttribute("Uid"), home)
            end
        end
    end
    local at = model:GetPivot().Position
    local port, done = placed and socket(at) or nil, false
    if port then
        done = Do.cord({ key = "plant" .. model.Name, type = port.type, source = { one.plug, port }, toward = at })
    end
    U.tele(back)
    return done, port, #list
end
-- ROUTER HET CONG: NetSwitch (60 do) cam dien, noi cong "Up" ve router thi co them 4 cong mang (B_Cables:30, B_Store:375). Khong noi chuoi duoc.
function Do.netLive(net, h)
    local kind = h:GetAttribute("HostKind")
    if kind ~= "NetSwitch" and kind ~= "Rack" then
        return true
    end
    local id = Do.hostCircuit(net, h)
    if not id or net.dead[id] then
        return false
    end
    for _, p in ipairs(Do.ports(h)) do
        local plug = string.sub(p.name, 1, 2) == "Up" and p.plug and net.plugs[p.plug]
        local far = plug and Do.hostOf(net, Do.other(plug))
        if far and far:GetAttribute("HostKind") == "Router" then
            return true
        end
    end
    return false
end
function Do.switch()
    S.netting = false
    if not ON.wire or not ready("switch") or not U.free() or not (S.needNet or S.wantNet) then
        return
    end
    rest("switch", 8)
    local net, routers, powers, idle, wait = Do.net(), {}, {}, nil, false
    for _, h in ipairs(net.list) do
        local kind = h:GetAttribute("HostKind")
        local id = Do.SOURCE[kind] and kind ~= "Router" and kind ~= "NetSwitch" and Do.hostCircuit(net, h)
        for _, p in ipairs((kind == "Router" or id) and Do.ports(h) or {}) do
            local bad = os.clock() - ((S.badPort or {})[h.Name .. "/" .. p.name] or -1e9) < 600
            if p.role == "Source" and not p.plug and not bad then
                if kind == "Router" and p.type == "Net" then
                    table.insert(routers, p.at)
                elseif p.type == "Power" and id and not net.dead[id] and Do.room(net, id) >= 60 then
                    p.wall = kind == "Outlet"
                    table.insert(powers, p)
                end
            end
        end
        if kind == "NetSwitch" then
            local cord = h:FindFirstChild("Cord")
            local plug = cord and cord:FindFirstChild("EndA")
            if plug and plug:GetAttribute("State") ~= "Plugged" then
                idle = { model = h, plug = plug }
            elseif plug and not Do.netLive(net, h) then
                wait = true
            end
        end
    end
    if wait and os.clock() - (S.netAt or 0) < 240 then      -- da co dien, Do.wire dang keo day tu router toi cong Up
        S.netting, S.netWhy = true, "đang nối bộ chia mạng vào router"
        return
    elseif #routers == 0 or #powers == 0 then
        S.netWhy = #routers == 0 and "router hết sạch cổng, rút bớt một dây mạng để nối bộ chia" or "không còn ổ điện cho bộ chia mạng"
        return
    elseif (S.netFails or 0) >= 3 then
        S.netFails = 0
        rest("switch", 300)
        return
    end
    if not idle then
        local box = U.parts(function(x) return x:GetAttribute("Kind") == "Box" and x:GetAttribute("Contains") == "NetSwitch" and x:GetAttribute("Open") ~= true end)[1]
        if box then
            Work.leave()
            S.netting = true
            S.netFails = (S.netFails or 0) + (Do.unbox(box, "NetSwitch") and 0 or 1)
        elseif S.netBuy and os.clock() - S.netBuy < 240 then
            S.netWhy, S.netting = "đã mua bộ chia mạng, đang chờ giao", true
        elseif not ON.wireBuy or S.netBuy then
            S.netWhy = "router sắp hết cổng, cần mua Network switch (60 đô) trong Shop"
        else
            local ok, code, text = Economy.CanBuy("NetSwitch", 1, U.shopCtx())
            if ok then
                ok, code, text = U.call("ShopIntent", "Buy", "NetSwitch", 1)
            end
            log("mua bo chia mang NetSwitch:", ok and "xong, doi giao" or U.why(code, text))
            S.netWhy = ok and "đã mua bộ chia mạng, đang chờ giao" or "chưa mua được bộ chia mạng"
            rest("switch", ok and 15 or 60)
            if ok then
                S.netBuy, S.netting = os.clock(), true
            end
        end
        return
    end
    S.netting, S.netWhy, S.netBuy = true, "đang đặt bộ chia mạng", nil
    local cases = Do.cases(true)
    local done, port, count = Do.plant(idle, powers, 5.3, 1, "bo chia mang", function(at)
        local near, wall, s = 1e9, false, 0
        for _, p in ipairs(routers) do
            near = math.min(near, (p - at).Magnitude)
        end
        if near > 21 then
            return nil
        end
        for _, p in ipairs(powers) do
            wall = wall or p.wall and (p.at - at).Magnitude <= 5.3
        end
        for _, c in ipairs(cases) do
            s = s + ((c.model:GetPivot().Position - at).Magnitude <= 19 and 3 or 0)
        end
        return s - near * 0.5 + (wall and 8 or 0)        -- o tuong hon: khoi mat mot o cua bo chia dien
    end)
    if done then
        log("bo chia mang da cam dien vao " .. port.host.Name)
        S.netFails, S.netAt, S.leads, S.rest.wire = 0, os.clock(), {}, nil
    else
        S.netFails = (S.netFails or 0) + 1
        S.netWhy = "chưa đặt được bộ chia mạng"
        log("chua cam duoc bo chia mang, cho dat thu: " .. count)
        rest("switch", 30)
    end
end
-- NHA KHO: o DropA1-A4 la 208 V, may thuong phai cam qua bo chia DropSplitter (4 o, day rieng 12 stud, B_Cables:28).
-- Dat bo chia cho nao day cua no toi o 208 V, va cang gan router, gan may cang tot. Het o thi mua them.
function Do.split()
    S.splitting = false
    if not ON.wire or not ready("split") or not U.free() or not (S.needPower or S.wantDrop) or S.dropFor and os.clock() - S.dropFor < 900 then      -- o vua don la de cho tu
        return
    end
    rest("split", 8)
    local net, drops, idle, nets = Do.net(), {}, {}, {}
    for _, h in ipairs(net.list) do
        local kind = h:GetAttribute("HostKind")
        local id = kind == "Outlet" and tonumber(h:GetAttribute("Circuit"))
        for _, p in ipairs((kind == "Outlet" or kind == "Router") and Do.ports(h) or {}) do
            if p.type == "Net" and p.role == "Source" then
                table.insert(nets, p.at)
            elseif p.type == "Power208" and p.role == "Source" and not p.plug and id and not net.dead[id] and not string.find(h.Name, "^AcPad")
                and os.clock() - ((S.badPort or {})[h.Name .. "/" .. p.name] or -1e9) > 600 then
                table.insert(drops, p)
            end
        end
        if kind == "DropSplitter" then
            local cord = h:FindFirstChild("Cord")
            local plug = cord and cord:FindFirstChild("EndA")
            if plug and plug:GetAttribute("State") ~= "Plugged" then
                table.insert(idle, { model = h, plug = plug })
            end
        end
    end
    for _, k in ipairs(Do.racks()) do        -- o tren dau tu de danh cho day cua tu
        local keep = not Do.hostCircuit(net, k.model) and Do.dropNear(net, k.model:GetPivot().Position, 1e9)
        for i = #drops, 1, -1 do
            if keep and drops[i].host == keep.host then
                table.remove(drops, i)
            end
        end
    end
    if #drops == 0 then
        return
    elseif (S.splitFails or 0) >= 3 then       -- 3 lan khong xong: nghi 5 phut, do dac co the da doi cho
        S.splitFails = 0
        rest("split", 300)
        return
    end
    local one = idle[1]
    if not one then
        local box = U.parts(function(x) return x:GetAttribute("Kind") == "Box" and x:GetAttribute("Contains") == "DropSplitter" and x:GetAttribute("Open") ~= true end)[1]
        if box then
            Work.leave()
            S.splitting = true
            if not Do.unbox(box, "DropSplitter") then
                S.splitFails = (S.splitFails or 0) + 1
            end
            return
        elseif S.splitBuy and os.clock() - S.splitBuy < 240 then
            S.splitWhy, S.splitting = "đã mua bộ chia điện, đang chờ giao", true
            return
        elseif not ON.wireBuy or S.splitBuy and not S.splitGot then
            S.splitWhy = "hết ổ điện, cần mua Drop splitter (1.200 đô) trong Shop"
            return
        end
        local ok, code, text = Economy.CanBuy("DropSplitter", 1, U.shopCtx())
        if ok then
            ok, code, text = U.call("ShopIntent", "Buy", "DropSplitter", 1)
        end
        log("mua bo chia dien DropSplitter:", ok and "xong, doi giao" or U.why(code, text))
        S.splitWhy = ok and "đã mua bộ chia điện, đang chờ giao" or "hết ổ điện, chưa mua được bộ chia"
        rest("split", ok and 15 or 60)
        if ok then
            S.splitBuy, S.splitGot, S.splitting = os.clock(), false, true
        end
        return
    end
    S.splitting, S.splitWhy, S.splitGot = true, "đang đặt bộ chia điện", true
    local cases = Do.cases(true)
    local done, port, count = Do.plant(one, drops, 10.8, 2, "bo chia dien", function(at)
        local s, near = 0, 1e9
        for _, p in ipairs(nets) do
            near = math.min(near, (p - at).Magnitude)
        end
        s = -near * 0.5 - (near > 36 and 60 or 0)
        for _, c in ipairs(cases) do
            local d = (c.model:GetPivot().Position - at).Magnitude
            s = s + (d <= 19 and 10 or -math.min(20, d - 19))
        end
        return s
    end)
    if done then
        log("bo chia dien da cam vao " .. port.host.Name)
        S.splitFails, S.splitWhy, S.splitting, S.wantDrop, S.leads, S.rest.wire, S.rest.build = 0, nil, false, false, {}, nil, nil
        S.needPower = false      -- cho Do.wirePlan tinh lai, neu khong se mua thua mot bo chia
        for key in pairs(S.rest) do
            if string.sub(key, 1, 4) == "wire" then
                S.rest[key] = nil
            end
        end
    else
        S.splitFails = (S.splitFails or 0) + 1
        S.splitWhy = "chưa đặt được bộ chia điện gần ổ 208 V"
        log("chua cam duoc bo chia dien, so o 208 V trong: " .. #drops .. ", cho dat thu: " .. count)
        rest("split", 30)
    end
end
-- May nam xa qua ca day dai: be ve cho toi duoc ca router lan o dien.
function Do.gather()
    if Do.hall() or not ON.wire or not S.wireRaw or S.needPower or S.splitting or S.build or not ready("gather") or not U.free() or os.clock() - (S.wireSince or 0) < 20 then
        return
    end
    rest("gather", 15)
    local net = Do.net()
    for _, c in ipairs(Do.cases()) do
        if (Machine.Compute(c.machine)) > 0 and not c.on and c.model:GetAttribute("State") == "Loose" and not c.model:GetAttribute("Rail") and not Do.isNode(c.model) and (S.tries["gather" .. c.uid] or 0) < 2 then
            local draw, far = Machine.Draw(c.machine), false
            local nets, powers = Do.spots(draw)
            for _, sink in ipairs(Do.ports(Do.caseHost(net, c))) do
                local list = sink.type == "Net" and nets or sink.type == "Power" and powers
                if list and not sink.plug then
                    local near = false
                    for _, p in ipairs(list) do
                        near = near or (p.at - sink.at).Magnitude <= 23.5
                    end
                    far = far or not near
                end
            end
            if far and #nets > 0 and #powers > 0 then
                S.tries["gather" .. c.uid] = (S.tries["gather" .. c.uid] or 0) + 1
                local r = U.hrp()
                local back = r and r.Position
                if back then
                    Work.leave()
                    S.status = "bê máy về chỗ dây tới"
                    log("may " .. tostring(c.model:GetAttribute("PartId")) .. " qua xa day, be lai gan: " .. (Do.settleCase(c.model, draw) and "xong" or "chua duoc"))
                    U.tele(back)
                    S.leads, S.rest.wire = {}, nil
                end
                return
            end
        end
    end
end
-- XEP MAY THANG HANG. Moi may quay cung mot huong, dung sat nhau theo truc Z cua may, mat cam day (-X) cung quay ve mot phia.
-- Trong moi hang co the xep, chon hang phai be it nhat; may nao dang dung dung cho thi de yen.
function Do.rowPlan()
    local H, list, pitch = Mod.Handling, {}, 0
    for _, c in ipairs(Do.cases(true)) do
        local body = H.RootOf(c.model)
        if body and c.model:GetAttribute("State") == "Loose" and not c.model:GetAttribute("Rail") and not Do.isNode(c.model) then
            local at = c.model:GetPivot()
            table.insert(list, { model = c.model, uid = c.uid, at = at, draw = (Machine.Compute(c.machine)) > 0 and Machine.Draw(c.machine) or 0, on = c.on, size = body.Size, floor = at.Position.Y - body.Size.Y / 2 })
            pitch = math.max(pitch, body.Size.Z)
        end
    end
    if #list < 2 then
        return nil, "cần ít nhất 2 máy"
    end
    pitch = pitch + 0.5
    local skip, net, nets, powers = {}, Do.net(), {}, {}
    for _, m in ipairs(list) do
        table.insert(skip, m.model)
    end
    for _, plug in pairs(net.plugs) do      -- day cua may se di theo hoac duoc cam lai, khong tinh la vat can
        table.insert(skip, plug)
    end
    for _, h in ipairs(net.list) do
        local id = Do.SOURCE[h:GetAttribute("HostKind")] and Do.hostCircuit(net, h)
        for _, p in ipairs(Do.SOURCE[h:GetAttribute("HostKind")] and Do.ports(h) or {}) do
            local used = p.plug and net.plugs[p.plug]      -- o dang nuoi may thi van tinh; o nuoi quat, thiet bi, bo chia mang thi khong
            local far = used and Do.hostOf(net, Do.other(used))
            local fixed = used and used.Parent and used.Parent:GetAttribute("Fixed") == true or far and (far:GetAttribute("HostKind") == "NetSwitch" or far:GetAttribute("HostKind") == "Rack")
            if p.role == "Source" and not fixed and (p.type == "Net" and Do.netLive(net, h) or p.type == "Power" and id and not net.dead[id]) then
                table.insert(p.type == "Net" and nets or powers, { at = p.at, id = id })
            end
        end
    end
    for _, m in ipairs(list) do        -- day dang cam: be qua tam day thi phai mua soi khac
        m.cords = {}
        local own = Do.ports(Do.caseHost(net, m))
        m.draw = own[1] and m.draw or 0
        for _, p in ipairs(own) do
            local plug = p.plug and net.plugs[p.plug]
            local far = plug and Do.other(plug)
            if far and far:GetAttribute("State") == "Plugged" then
                table.insert(m.cords, { at = far:GetPivot().Position, len = tonumber(plug:GetAttribute("Length")) or 12 })
            end
        end
    end
    local function close(points, at)
        for _, p in ipairs(points) do
            if (p.at - at).Magnitude <= 21 then
                return true
            end
        end
        return false
    end
    -- Chia o cho ca hang: moi may mot cong mang va mot o dien trong tam day, mach khong qua Do.LOAD. May an dien nhieu chia truoc.
    -- Tra ve so may khong co day toi, va true neu trong do co may dang chay.
    local function feed(put)
        table.sort(put, function(a, b) return a.m.draw > b.m.draw end)
        local usedNet, usedPower, watts, dry, lost = {}, {}, {}, 0, false
        for _, e in ipairs(put) do
            local a, b, top
            for i, p in ipairs(nets) do
                if not a and not usedNet[i] and (p.at - e.at).Magnitude <= 21 then
                    a = i
                end
            end
            for i, p in ipairs(powers) do
                local room = (net.cap[p.id] or 0) * Do.LOAD - (watts[p.id] or 0)
                if not usedPower[i] and (p.at - e.at).Magnitude <= 21 and room >= e.m.draw and (not b or room > top) then
                    b, top = i, room
                end
            end
            if e.m.draw > 0 and not (a and b) then
                dry, lost = dry + 1, lost or e.m.on == true
            elseif e.m.draw > 0 then
                usedNet[a], usedPower[b] = true, true
                watts[powers[b].id] = (watts[powers[b].id] or 0) + e.m.draw
            end
        end
        return dry, lost
    end
    local deep = 0
    for _, m in ipairs(list) do
        deep = math.max(deep, m.size.X)
    end
    -- Mot hang: goc + huong quay. Tra ve danh sach { may, cho dat } va tong quang duong phai be; nil neu co cho khong dat duoc.
    local function try(origin, floor, turn, first, limit, per)
        local face, left, jobs, cost = CFrame.Angles(0, turn, 0), table.clone(list), {}, 0
        local slots, put = {}, {}
        for i = 0, #list - 1 do      -- qua "per" may thi sang hang thu hai, song song hang dau
            local at = origin + Vector3.new(math.sin(turn), 0, math.cos(turn)) * ((i % per - first) * pitch)
                + Vector3.new(math.cos(turn), 0, -math.sin(turn)) * (math.floor(i / per) * (deep + 3))
            if not close(nets, at) or not close(powers, at) then
                return nil
            end
            table.insert(slots, at)
        end
        for _, at in ipairs(slots) do
            local pick
            for k, m in ipairs(left) do
                local dx, dz = m.at.Position.X - at.X, m.at.Position.Z - at.Z
                local d = math.sqrt(dx * dx + dz * dz)
                if not pick or d < pick.d then
                    pick = { k = k, d = d }
                end
            end
            local m = table.remove(left, pick.k)
            local hit = H.Drop(Vector3.new(at.X, floor + 3, at.Z), 5, skip)
            if not hit or math.abs(hit.Position.Y - floor) > 0.3 then
                return nil
            end
            local spot = H.Settle(CFrame.new(Vector3.new(at.X, hit.Position.Y + m.size.Y / 2, at.Z)) * face, m.size, skip)
            if not spot or H.Clear(spot * CFrame.new(-(m.size.X / 2 + 1), 0, 0), Vector3.new(1.9, m.size.Y * 0.9, m.size.Z * 0.9), skip) ~= true then
                return nil
            end
            local same = pick.d < 0.3 and m.at.LookVector:Dot(spot.LookVector) > 0.99
            cost = cost + (same and 0 or 10 + pick.d)
            for _, w in ipairs(same and {} or m.cords) do
                cost = cost + ((w.at - spot.Position).Magnitude > w.len - 1.5 and 30 or 0)
            end
            if cost >= limit then
                return nil
            end
            table.insert(put, { m = m, at = spot.Position })
            if not same then
                table.insert(jobs, { m = m, spot = spot })
            end
        end
        local dry, lost = feed(put)
        cost = cost + dry * 200 + (per < #list and 150 or 0)      -- het o dien thi co may danh chiu, nhung chon cho it may bi bo nhat
        if lost or cost >= limit then
            return nil
        end
        return jobs, cost
    end
    local best, bestCost, count = nil, math.huge, 0
    local function test(origin, floor, turn, first, per)
        count = count + 1
        if count % 25 == 0 then
            task.wait()
        end
        local jobs, cost = try(origin, floor, turn, first, bestCost, per)
        if jobs then
            best, bestCost = jobs, cost
        end
    end
    if not nets[1] or not powers[1] then
        return nil, "chưa có ổ điện hoặc cổng mạng nào dùng được"
    end
    for _, per in ipairs(#list > 3 and { #list, math.ceil(#list / 2) } or { #list }) do      -- mot hang khong du cho hay khong toi day thi hai hang
        for _, m in ipairs(bestCost < 200 and {} or list) do
            local _, own = m.at:ToOrientation()
            for q = 0, 3 do
                for first = 0, per - 1 do
                    test(m.at.Position, m.floor, own + q * math.pi / 2, first, per)
                end
            end
        end
        if bestCost >= 200 then        -- khong hang nao di qua cho may dang dung ma day toi het: do ca phong quanh router
            for x = -20, 20, 2 do
                for z = -20, 20, 2 do
                    for q = 0, 3 do
                        test(Vector3.new(nets[1].at.X + x, list[1].floor, nets[1].at.Z + z), list[1].floor, q * math.pi / 2, 0, per)
                    end
                end
            end
        end
    end
    if not best then
        return nil, "không có chỗ nào dây tới đủ " .. #list .. " máy"
    end
    return best, nil, #list
end
-- Be tung may toi cho cua no. jobs = { { m = { model, uid, size }, spot = CFrame }, ... }; tra ve so may da be, jobs con lai la chua be duoc.
function Do.shift(jobs)
    local H, moved, fails, aside = Mod.Handling, 0, 0, 0
    while #jobs > 0 and fails < 3 and alive() and (U.attr("Glitch") or "") == "" do
        -- Lam truoc may co cho dich dang trong; cho nao cung vuong nhau thi be tam mot may ra ngoai.
        local pick
        for i, j in ipairs(jobs) do
            if not pick and H.Clear(j.spot, j.m.size, { j.m.model }) == true then
                pick = i
            end
        end
        local job = jobs[pick or 1]
        local model, at = job.m.model, job.m.model:GetPivot()
        if not pick and aside >= #jobs then
            break
        end
        Do.go(at.Position)
        if not Do.part("nhac may de xep hang", at.Position, "Take", job.m.uid) then
            fails = fails + 1
        elseif not pick then
            aside = aside + 1
            local ok = Do.place(model, at.Position, function(p)
                for _, j in ipairs(jobs) do
                    if (Vector3.new(j.spot.Position.X, p.Y, j.spot.Position.Z) - p).Magnitude < 4.5 then
                        return false
                    end
                end
                return true
            end)
            if not ok then
                Do.go(at.Position)
                Do.part("tra may ve cho cu", at.Position, "PutDown", job.m.uid, at)
                break
            end
            table.insert(jobs, table.remove(jobs, 1))
        else
            -- Dung phia mat cam day: cho do da chac la trong.
            U.tele((job.spot * CFrame.new(-(job.m.size.X / 2 + 2), 0, 0)).Position + Vector3.new(0, 1.5, 0))
            if Do.part("dat may vao hang", nil, "PutDown", job.m.uid, job.spot) then
                moved = moved + 1
                table.remove(jobs, pick)
            else
                fails = fails + 1
                Do.go(at.Position)
                Do.part("tra may ve cho cu", at.Position, "PutDown", job.m.uid, at)
            end
        end
    end
    S.leads, S.rest.wire = {}, nil      -- day tuot thi cam lai ngay, can day dai hon thi duoc mua
    for key in pairs(S.rest) do
        if string.sub(key, 1, 4) == "wire" or string.sub(key, 1, 2) == "pw" then
            S.rest[key] = nil
        end
    end
    return moved
end
-- Chi xep khi MOI may du mon deu dang chay (nha moi thi cam day xong het da). Xep xong 3 phut ma co may khong chay lai duoc
-- thi be tat ca ve cho cu, noi day da tung toi, va thoi xep o nha nay.
function Do.row()
    if not ON.row then
        S.rowOff, S.rowRuns = nil, nil       -- tat roi bat lai = thu lai tu dau
        return
    elseif not ready("row") or not U.free() then
        return
    end
    rest("row", 10)
    local phase = U.attr("TrainPhase")
    local busy = S.build or S.waitCard or S.splitting or S.netting or S.held or (U.attr("Glitch") or "") ~= "" or phase == "Test" or phase == "Stretch"
    local undo, off, dead = S.rowUndo, 0, 0
    for _, c in ipairs(Do.cases()) do
        if not c.on and Do.boots(c.machine) then
            off = off + 1
            dead = dead + (undo and undo.on[c.uid] and 1 or 0)
        end
    end
    if undo and dead == 0 then
        log("xep hang on: moi may chay lai het")
        S.rowUndo, undo = nil, nil
    end
    if busy then
        S.rowText = "đợi hub ráp, cắm dây hoặc thi xong"
        return
    elseif not ON.wire or not ON.power then
        S.rowText = "cần bật Tự cắm dây và Tự bật máy"
        return
    elseif undo and os.clock() - undo.at < 180 then
        S.rowText = "đang cắm lại dây cho " .. dead .. " máy"
        return
    elseif not undo and S.rowOff then
        S.rowText = S.rowOff
        return
    elseif not undo and off > 0 then
        S.rowText = "đợi " .. off .. " máy có điện, có mạng rồi mới xếp"
        return
    end
    local r = U.hrp()
    local back = r and r.Position
    if not back then
        return
    end
    if undo then
        S.rowUndo, S.rowOff = nil, "đã trả máy về chỗ cũ vì dây không tới. Tắt rồi bật lại để thử nữa"
        log("xep hang: " .. dead .. " may khong chay lai duoc, tra ve cho cu")
        Work.leave()
        S.status = "trả máy về chỗ cũ"
        Do.shift(undo.jobs)
        U.tele(back)
        return
    end
    local jobs, why, total = Do.rowPlan()
    if not jobs then
        S.rowText = why
        rest("row", 600)
        return
    elseif #jobs == 0 then
        S.rowText = total .. " máy đã thẳng hàng"
        rest("row", 60)
        return
    end
    -- Dat vao hang roi lai phai xe ra vi vuong cho cam: dung lap mai, moi lan be la mot lan tat may.
    S.rowRuns = S.rowRuns or {}
    S.rowRuns[total] = (S.rowRuns[total] or 0) + 1
    if S.rowRuns[total] > 3 then
        S.rowOff = "đã thử 3 lần, chỗ này không xếp thẳng được. Tắt rồi bật lại để thử nữa"
        return
    end
    undo = { at = os.clock(), on = {}, jobs = {} }
    for _, c in ipairs(Do.cases()) do
        undo.on[c.uid] = c.on or nil
    end
    for _, j in ipairs(jobs) do
        table.insert(undo.jobs, { m = j.m, spot = j.m.at })
    end
    Work.leave()
    S.status = "xếp máy thẳng hàng"
    S.rowText = "đang xếp " .. #jobs .. " máy"
    log("xep hang: be " .. #jobs .. "/" .. total .. " may")
    local moved = Do.shift(jobs)
    U.tele(back)
    undo.at = os.clock()
    S.rowUndo = moved > 0 and undo or nil
    log("xep hang xong " .. moved .. " may, con " .. #jobs)
    S.rowText = #jobs == 0 and total .. " máy đã thẳng hàng" or "mới xếp được " .. moved .. " máy"
end
-- lost = mua roi ma khong thay hang / khong mua duoc: khong tu thu lai, keo mat tien lan nua.
function Do.buildStop(text, lost)
    S.build, S.buildStop = nil, text
    S.stops = (S.stops or 0) + 1
    S.stopTill = not lost and S.seatOk and S.stops < 4 and os.clock() + 600 or nil
    S.shout = "Ngừng ráp máy: " .. text .. (S.stopTill and ". 10 phút nữa tự thử lại." or ". Tắt rồi bật lại công tắc để thử tiếp.")
    log("ngung rap may, xem ly do tren menu")
end
function Do.build()
    if not ON.build then
        S.build, S.buildStop, S.saving, S.stops = nil, nil, false, 0
        return
    end
    if S.buildStop and S.stopTill and os.clock() > S.stopTill then
        log("thu rap may lai sau khi ngung")
        S.buildStop, S.stopTill = nil, nil
    end
    if S.buildStop or not ready("build") or not U.free() then
        return
    end
    rest("build", 5)
    local b = S.build
    if not b then
        local p, why = Do.buildPlan()
        S.buildWhy = why
        if not p then
            rest("build", 30)
            return
        end
        local ids = {}
        for _, e in ipairs(p.list) do
            table.insert(ids, e.id)
        end
        log(string.format("rap may: %s + %s | gia %s, %.0f W, +%.0f TF, +%s/phut", p.caseId, table.concat(ids, " "), U.money(p.cost), p.draw, p.compute, U.money(p.money)))
        S.build = { plan = p, uid = p.uid, bought = {}, errors = 0 }
        return
    end
    local case
    for _, c in ipairs(Do.cases(true)) do
        -- Vo may mua ve da bi mo thung truoc (nguoi choi tu mo): nhan luon cai vo rong do.
        if not b.uid and c.model:GetAttribute("PartId") == b.plan.caseId and not c.on and (Machine.Summary(c.machine).Count.Motherboard or 0) == 0 then
            b.uid = c.uid
        end
        if c.uid == b.uid then
            case = c
        end
    end
    if b.uid and not case then
        return Do.buildStop("không thấy vỏ máy đang ráp")
    end
    local filled, todo, need, stock = {}, {}, {}, Do.stock()
    if case then
        for _, s in ipairs(Machine.Sockets(case.machine)) do
            filled[s.Path] = s.Part ~= nil
        end
    else
        need[b.plan.caseId] = 1
    end
    for _, e in ipairs(b.plan.list) do
        if not filled[e.path] then
            table.insert(todo, e)
            need[e.id] = (need[e.id] or 0) + 1
        end
    end
    local fresh = #todo == #b.plan.list
    -- Lan rap dau cua phien: chi mua vo va mon dau tien (bo mach), gan duoc that roi moi mua card dat tien.
    local trial = not S.seatOk and #todo > 1 and not b.plan.gap      -- lap them card cho N4: mua du roi moi keo may ra
    if trial then
        todo, need = { todo[1] }, { [todo[1].id] = 1 }
        if not case then
            need[b.plan.caseId] = 1
        end
    end
    local lack
    for id, n in pairs(need) do
        n = n - (stock[id] and #stock[id] or 0)
        if n > 0 then
            lack = id
            if not b.bought[id] then
                local ok, code, text = Economy.CanBuy(id, n, U.shopCtx())
                if ok then
                    ok, code, text = U.call("ShopIntent", "Buy", id, n)
                end
                log("mua " .. n .. " x " .. id .. ":", ok and "xong, doi giao" or U.why(code, text))
                if ok then
                    b.bought[id] = os.clock()
                else
                    b.errors = b.errors + 1
                    if b.errors >= 12 then
                        return Do.buildStop("không mua được " .. id, true)
                    end
                    return
                end
            elseif os.clock() - b.bought[id] > (#(U.save().Economy.Orders or {}) > 0 and 1200 or 240) then
                -- Do 29/12 20:22: be giao hang day bia nen hang khong ve, hub ngung han hai tieng. Gio 10 phut sau tinh lai tu dau, hang ve tre van duoc dung.
                Do.buildStop("đã mua " .. id .. " mà chưa thấy hàng", true)
                S.stopTill = S.stops < 6 and os.clock() + 600 or nil
                return
            end
        end
    end
    if lack then
        local since = os.clock()
        for _, t in pairs(b.bought) do
            since = math.min(since, t)
        end
        S.status = os.clock() - since > 100 and "chờ hàng, có thể chỗ giao hàng đang đầy đồ" or "chờ giao linh kiện"
        return
    end
    Work.leave()
    local r = U.hrp()
    local back = r and r.Position
    if not back then
        return
    end
    S.status = "ráp máy mới"
    local function fail(text)
        U.tele(back)
        b.errors = b.errors + 1
        if b.errors >= 3 then
            return Do.buildStop(text)
        end
        rest("build", 15)
    end
    if not case then
        local model = Do.unbox(stock[b.plan.caseId][1], b.plan.caseId)
        if not model then
            return fail("không mở được thùng vỏ máy")
        end
        b.uid = model:GetAttribute("Uid")
        case = { model = model, uid = b.uid }
    end
    if case.model:GetAttribute("Rail") and not Do.unrack(case) then       -- may van nam tren ray hoac Do.rack day lai: bo qua may nay, card da mua de danh cho may khac
        U.tele(back)
        S.build, S.tries["gap" .. case.uid] = nil, 2
        return rest("build", 20)
    end
    if fresh and not b.plan.node and not Do.settleCase(case.model, b.plan.draw) then
        S.wantDrop = true
        return fail("không đặt được vỏ máy gần router và ổ điện")
    end
    for _, e in ipairs(todo) do
        if (U.attr("Glitch") or "") ~= "" or not alive() or not ON.build or S.build ~= b then      -- su co phai sua trong 25 giay: de vong sau lam tiep
            U.tele(back)
            if S.build == b then
                rest("build", 1)
            end
            return
        end
        local item = (Do.stock()[e.id] or {})[1]
        if item and item:GetAttribute("Kind") == "Box" then
            local box = item
            item = Do.unbox(box, e.id)
            b.again = b.again or {}
            if not item and (S.deadBox or {})[box:GetAttribute("Uid")] and not b.again[e.id] then      -- thung ket: cho mua bu dung mot lan
                b.again[e.id], b.bought[e.id] = true, nil
                U.tele(back)
                rest("build", 2)
                return
            end
        end
        if not item or not Do.uncover(item) then
            return fail("không lấy được " .. e.id)
        end
        local uid, at, caseAt = item:GetAttribute("Uid"), item:GetPivot(), case.model:GetPivot().Position
        Do.go(at.Position)
        if not Do.part("cam " .. e.id, at.Position, "Take", uid) then
            return fail("không cầm được " .. e.id)
        end
        Do.go(caseAt)
        if not Do.part("gan vao " .. e.path, caseAt, "Seat", uid, b.uid, e.path) then
            Do.go(at.Position)
            Do.part("tra " .. e.id .. " ve cho cu", at.Position, "PutDown", uid, at)
            return fail("không gắn được " .. e.id)
        end
    end
    U.tele(back)
    S.seatOk = true
    if trial then
        log("rap thu mon dau tien duoc, mua not phan con lai")
        b.bought = {}       -- mon thu co the cung loai voi mon con thieu (dan do dang thieu 4 thanh RAM)
        rest("build", 1)
        return
    end
    S.build, S.built = nil, (S.built or 0) + 1
    S.rest.wire = nil
    rest("build", 60)       -- cho cam day, bat may xong moi tinh dan ke tiep
    local before = U.num("SiteCompute")
    log("rap xong may moi, doi cam day va bat may")
    task.delay(75, function()
        if alive() then
            log(string.format("sau khi rap may: %.0f -> %.0f TF, thu %s/phut", before, U.num("SiteCompute"), U.money(U.num("IncomePerMin"))))
        end
    end)
end

-- BAN DO DU. Luat ban lay tu SellList cua game (do khoa, do dang lap tu bi loai), hub loc them: khong ban vo may, do gioi han (Exclusive),
-- card cho tu rack; giu lai du mon tot nhat de rap mot dan nua. Card do hoa: chi ban loai yeu hon nua card manh nhat dang lap.
Do.KEEP = { Cpu = 1, Cooler = 1, Storage = 1, Motherboard = 1, Psu = 2, Ram = 4, Fan = 2, Gpu = 0 }
local SNAP = { "Owner", "Uid", "PartId", "Kind", "State", "Running", "Machine", "Bay", "Rail", "Contains", "Open", "Flat", "On", "Intent", "Sells",
    "Cable", "End", "Port", "Mounted", "Cords", "Count", "Content", "Look", "Locked", "LockedIn" }
function Do.sellList()
    local snaps, byUid, filled, top = {}, {}, {}, 0
    for _, m in ipairs(U.parts()) do
        local s = {}
        for _, k in ipairs(SNAP) do
            s[k] = m:GetAttribute(k)
        end
        if s.State == "Seated" and type(s.Machine) == "string" then
            filled[s.Machine] = true
        end
        local part = s.State == "Seated" and type(s.PartId) == "string" and Machine.Part(s.PartId)
        if part and part.Kind == "Gpu" and not part.Exclusive and not part.Form then
            top = math.max(top, tonumber(part.Compute) or 0)
        end
        byUid[s.Uid] = s
        table.insert(snaps, s)
    end
    for _, s in ipairs(snaps) do
        s.Filled = (filled[s.Uid] or s.Kind == "Case") and true or nil
    end
    local rows = Mod.SellList.Rows(snaps, {
        Known = function(id) return Machine.Part(id) ~= nil end,
        Name = function(id) return tostring(Machine.Part(id).Name or id) end,
        Price = function(id) return Economy.SellPrice(id) end,
        Place = function() return 1, 1 end,
    }).Rows
    local groups = {}
    for _, row in ipairs(rows) do
        local part = Machine.Part(row.Id)
        local weak = part.Kind ~= "Gpu" or (tonumber(part.Compute) or 0) < top * 0.5
        if Do.KEEP[part.Kind] and (Cfg.sellMax <= 0 or row.Each <= Cfg.sellMax * 1000) and part.Form ~= "Server" and weak and not part.Exclusive and row.Each > 0 and not (part.Kind == "Gpu" and part.Form) then
            local key = part.Kind .. (part.Kind == "Motherboard" and tostring(part.Form) or "")
            groups[key] = groups[key] or { keep = Do.KEEP[part.Kind] }
            for _, uid in ipairs(row.Ready) do
                local s = byUid[uid]
                table.insert(groups[key], { uid = uid, n = s.Kind == "Box" and math.max(1, tonumber(s.Count) or 1) or 1, each = row.Each,
                    rank = tonumber(part.RamGB or part.CapacityWatts or part.Price) or 0 })
            end
        end
    end
    local uids, total, count = {}, 0, 0
    for _, g in pairs(groups) do
        table.sort(g, function(a, b) return a.rank > b.rank end)
        local kept = 0
        for _, e in ipairs(g) do
            if kept < g.keep then
                kept = kept + e.n
            elseif #uids < 100 then
                table.insert(uids, e.uid)
                total, count = total + e.each * e.n, count + e.n
            end
        end
    end
    return uids, total, count
end
function Do.sell()
    local uids, total = Do.sellList()
    if #uids == 0 then
        return false
    end
    local ok, r, text = U.call("ShopIntent", "SellMany", uids)
    -- Sold la bang { [uid] = gia }, khong phai con so (Store_Sell:1250-1330).
    local n, got = 0, 0
    if type(r) == "table" and type(r.Sold) == "table" then
        for _, price in pairs(r.Sold) do
            n = n + 1
            got = got + (tonumber(price) or 0)
        end
    end
    S.sold = S.sold + n
    log("ban do du:", ok and n .. "/" .. #uids .. " mon, +" .. U.money(got) or U.why(r, text))
    local no = type(r) == "table" and type(r.Refused) == "table" and r.Refused[1]
    if type(no) == "table" then
        log("ban khong duoc:", U.why(no.Code, no.Text))
    end
    return ok
end

function Do.jobs()
    local job = U.attr("ContractorJob")
    local list = {}
    local ctx = { Loaded = true, Owned = U.attr("ContractorOwned"), Premises = U.tier(), Cash = math.huge, Active = type(job) == "string" and job ~= "" and job or nil }
    ctx.Cash = 1e300
    for _, id in ipairs(Mod.Contractor.Data.Order) do
        if Mod.Contractor.CanOrder(id, ctx) then
            table.insert(list, Mod.Contractor.Job(id))
        end
    end
    table.sort(list, function(a, b) return a.Price < b.Price end)
    return list, ctx.Active
end
function Do.order(job)
    local ok, code, text = U.call("ContractorIntent", "Order", job.Id)
    log("goi tho: " .. job.Name .. ":", ok and "xong, -" .. U.money(job.Price) or U.why(code, text))
    return ok
end
-- HALL 9: goi tho theo thu dang thieu, khong theo gia. Thieu mat -> may lam mat mai (5 trieu); chua co vong nuoc -> Loop1 (15 trieu);
-- dien tong sap het -> Service4 (40 trieu); het o cho tu nuoc -> Pod2, Loop2, Pod3, Loop3 (B_Contractor:13-22).
function Do.hallJob()
    local by, net = {}, Do.net()
    for _, j in ipairs(Do.jobs()) do
        by[j.Id] = j
    end
    local load, shed = Do.heat()
    local main = Do.room(net, 1)
    local cold = by.Chiller1 or by.Chiller2 or by.Chiller3 or by.Chiller4
    if cold and shed * 0.95 - load < 6000 and main >= 60000 then
        return cold, "phong sap nong"
    elseif by.Loop1 then
        return by.Loop1, "tu nuoc can vong nuoc"
    elseif Do.dry(net) then
        return nil
    end
    local free = #Do.bays(net, Do.building(), true)
    for _, r in ipairs(Do.racks()) do
        free = free + (r.liquid and r.free and 1 or 0)
    end
    if by.Service4 and main < (free > 0 and 40000 or 180000) then
        return by.Service4, "dien tong sap het"
    elseif free > 0 then
        return nil
    end
    return by.Loop2 or by.Pod2 or by.Loop3 or by.Pod3, "het o cho tu nuoc"
end
function Do.autoJob()
    if not ON.job or not ready("job") then
        return
    end
    rest("job", 15)
    if Do.hall() then
        local job, why = Do.hallJob()
        S.jobWhy = job and job.Price > U.purse() * 0.9 and "đang để dành $" .. U.money(job.Price / 0.9) .. " cho " .. job.Name or nil
        if job and not S.jobWhy then
            log("Hall 9 can " .. job.Id .. ": " .. why)
            if not Do.order(job) then
                rest("job", 120)
            end
        end
        return
    end
    local job = Do.jobs()[1]
    if job and job.Price <= U.purse() * Cfg.jobPct / 100 and not Do.order(job) then
        rest("job", 120)
    end
end

-- XEP HANG MAY: may nao manh, may nao yeu, may nao du do ma nam im.
function Do.rank()
    local list, total, off, lost = {}, 0, 0, 0
    for _, c in ipairs(Do.cases()) do
        local tf = Machine.Compute(c.machine)
        if tf > 0 and c.on then
            total = total + tf
            table.insert(list, { name = tostring(Machine.Part(c.model:GetAttribute("PartId")).Name), tf = tf, eff = tf * 1000 / math.max(Machine.Draw(c.machine), 1) })
        elseif tf > 0 and Do.boots(c.machine) then
            off, lost = off + 1, lost + tf
        end
    end
    table.sort(list, function(a, b) return a.tf > b.tf end)
    return list, total, off, lost
end
-- Treo may nhieu ngay: cac gioi han "thu toi da N lan" (cau dao, mua day, nhuong cong, rap may...) dem theo phien, dung tran la dung han.
-- Moi gio dem lai tu dau. Chi lam khi khong co viec do dang.
function Do.renew()
    S.renewAt = S.renewAt or os.clock()
    if os.clock() - S.renewAt < 3600 or S.build or S.held or S.rowUndo or S.waitCard or S.splitting then
        return
    end
    S.renewAt = os.clock()
    S.tries, S.leads, S.badPort, S.upFail, S.badBay = {}, {}, nil, nil, nil
    S.portTries, S.retireFails, S.stops, S.readyFails, S.readyOff = 0, 0, 0, 0, nil
    if S.buildStop then
        log("mot gio da qua, thu rap may lai: " .. tostring(S.buildStop))
        S.buildStop, S.stopTill = nil, nil
    end
end
function Do.nextHome()
    local tier = Mod.Moving.Next(U.tier())
    return tier, tier and Mod.Moving.Price(tier)
end

function Do.move()
    if not ON.move or not ready("move") or S.build or S.waitCard or S.held then
        return
    end
    rest("move", 30)
    local tier, price = Do.nextHome()
    if not tier or not price or U.purse() < price then
        return
    -- Chua lai tien de don vao dung duoc ngay. Hall 9: 25 trieu cho may lam mat mai (5), vong nuoc (15), tu nuoc va may L8 dau tien, ke ca khi nguoi dung bat rieng nut.
    elseif tier == "BigWarehouse" and U.purse() < price + 25e6 or not Pick.move and tier ~= "BigWarehouse" and U.purse() < price * 1.2 then
        return
    end
    local can, code, text = Mod.Moving.CanBuy(tier, { Loaded = true, HasTemplate = true, Tier = U.tier(), Cash = U.cash(),
        RunPhase = U.attr("TrainPhase"), ContractorJob = U.attr("ContractorJob") })
    if can then
        Work.leave()
        can, code, text = U.call("PremisesIntent", "Buy", tier)
    end
    log("chuyen nha " .. tier .. ":", can and "xong" or U.why(code, text))
    rest("move", can and 60 or 120)
end

-- Santa dung o vong xoay 5 phut dau moi 10 phut; server chi ban khi dung trong 32 studs (Santa.lua Reach).
function Do.santa()
    if not ON.santa or not Mod.Santa or not ready("santa") or not U.free() then
        return
    end
    rest("santa", 10)
    local now = Mod.Santa.Now(U.now(), workspace:GetAttribute("SantaClock"))
    if Mod.Santa.Phase(now, workspace:GetAttribute("SantaOn") == true) ~= "Here" then
        return
    end
    local visit = Mod.Santa.Visit(now)
    if S.santaVisit == visit then
        return
    end
    S.santaVisit = visit
    local spot = workspace
    for _, name in ipairs({ "Street", "Static", "Roundabout", "SantaSpot" }) do
        spot = spot and spot:FindFirstChild(name)
    end
    spot = spot or workspace:FindFirstChild("SantaSpot", true)
    if not spot then
        log("khong thay cho Santa dung")
        return
    end
    Work.leave()
    local r = U.hrp()
    local back = r and r.Position
    local pos = spot:IsA("Attachment") and spot.WorldPosition or spot:GetPivot().Position
    if not back or not U.tele(pos + Vector3.new(0, 4, 8)) then
        return
    end
    S.status = "mua đồ của Santa"
    local ok, view, text = U.call("SantaIntent", "Open")
    if not ok or type(view) ~= "table" then
        log("Santa khong mo quay:", U.why(view, text))
    else
        for _, slot in ipairs(view.Slots or {}) do
            local card = slot.Kind == "Exclusive" or slot.Kind == "Hero"
            local want = card or Cfg.santaKind == "all" or Cfg.santaKind == "deal" and slot.Kind == "Deal"
            if want and slot.Can and type(slot.Price) == "number" and slot.Price <= U.purse() * Cfg.santaPct / 100 then
                local done, code, words = U.call("SantaIntent", "Buy", view.Visit, slot.Index, slot.Key, slot.Price)
                log("mua cua Santa: " .. tostring(slot.Name) .. " " .. U.money(slot.Price) .. ":", done and "xong" or U.why(code, words))
                task.wait(0.6)
            end
        end
    end
    U.tele(back)
end

-- NHIEM VU FROST PASS (B_Season Missions). Danh sach hom nay nam trong Data.Season.Today; lam bang mon re nhat trong cua hang roi ban lai.
-- Ky hop dong, huan luyen, kiem tien, rap may: cac viec khac cua hub da lam, day chi cho.
Do.QUEST = { OrderParts = "Mua linh kiện", OpenBoxes = "Mở thùng", DailyCrate = "Mở thùng quà ngày", Coffee = "Uống cà phê", HangLights = "Treo đèn", StartRun = "Bắt đầu huấn luyện",
    PlugCables = "Cắm dây", SellParts = "Bán linh kiện", FitParts = "Lắp linh kiện", RecycleBoxes = "Vứt thùng rỗng", OrderGpu = "Mua card", Contract = "Xong hợp đồng",
    RackNodes = "Đẩy máy chủ vào tủ", EarnTime = "Kiếm tiền", TrainTime = "Huấn luyện", BuildPc = "Lắp linh kiện", ShipNext = "Ra mắt đời mới", Contracts2 = "Xong hợp đồng",
    RackMany = "Đẩy máy chủ vào tủ", OrderMany = "Mua linh kiện", PlayTime = "Chơi game", GiftFriend = "Tặng quà bạn bè" }
Do.QUEST_HARD = { HangLights = true, PlugCables = true, FitParts = true, BuildPc = true, RackNodes = true, RackMany = true, Coffee = true }
function Do.season()
    local d, season = U.save(), Mod.Season
    if not season or not d or type(d.Season) ~= "table" then
        return nil, "không có Frost Pass trong bản game này"
    end
    local now = season.Now(U.now(), tonumber(workspace:GetAttribute("SeasonClock")) or 0)
    if season.Phase(now, workspace:GetAttribute("SeasonOn") == true) ~= "Live" then
        return nil, "Frost Pass đang đóng"
    end
    local s = season.Read(d.Season)
    if not s or not s.Unlocked then
        return nil, "Frost Pass chưa mở khóa"
    end
    return s, nil, now
end
-- Mua mon re nhat (theo loai neu co) cho nhiem vu, khong qua 3% tien. single: mua tung mon de moi mon mot thung.
function Do.questBuy(kind, n, single)
    local _, price = Do.market()
    local id
    for k, p in pairs(price) do
        local part = Machine.Part(k)
        if Do.KEEP[part.Kind] and part.Form ~= "Server" and not part.Exclusive and (not kind or part.Kind == kind) and (not id or p < price[id] or p == price[id] and k < id) then
            id = k
        end
    end
    if not id or price[id] * n > U.purse() * 0.03 then
        S.questNote = "đang chờ thêm tiền"
        return
    end
    rest("questBuy", 30)
    if not S.junk then
        S.junk, S.mine = {}, {}
        for _, m in ipairs(U.parts()) do        -- do nguoi choi co tu truoc, trung loai cung khong duoc ban
            S.mine[m:GetAttribute("Uid")] = true
        end
    end
    for _ = 1, single and n or 1 do
        local amount = single and 1 or n
        local ok, code, text = Economy.CanBuy(id, amount, U.shopCtx())
        if ok then
            ok, code, text = U.call("ShopIntent", "Buy", id, amount)
        end
        log("nhiem vu: mua " .. amount .. " x " .. id .. ":", ok and "xong, doi giao" or U.why(code, text))
        if not ok then
            rest("questBuy", 120)
            return
        end
        S.junk[id] = (S.junk[id] or 0) + amount
        S.junkAt = os.clock()
    end
end
-- Ban lai do da mua cho nhiem vu: chi dung nhung loai va dung so mon minh da mua.
function Do.questSell(most)
    local uids, count, left = {}, 0, {}
    for id, n in pairs(S.junk or {}) do
        left[id] = n
    end
    for _, m in ipairs(U.parts(function(x) return x:GetAttribute("State") == "Loose" and x:GetAttribute("Locked") ~= true and not S.mine[x:GetAttribute("Uid")] end)) do
        local box = m:GetAttribute("Kind") == "Box"
        local id = m:GetAttribute(box and "Contains" or "PartId")
        local n = box and (tonumber(m:GetAttribute("Count")) or m:GetAttribute("Open") == true and 0 or 1) or 1
        if id and n > 0 and (left[id] or 0) >= n and count < most then
            left[id], count = left[id] - n, count + n
            table.insert(uids, m:GetAttribute("Uid"))
        end
    end
    if #uids == 0 then
        if #(U.save().Economy.Orders or {}) == 0 and os.clock() - (S.junkAt or 0) > 90 then
            S.junk = nil        -- da bi dung de rap may hoac da ban o cho khac
        end
        return 0
    end
    local ok, r, text = U.call("ShopIntent", "SellMany", uids)
    local n = 0
    for _ in pairs(ok and type(r) == "table" and type(r.Sold) == "table" and r.Sold or {}) do
        n = n + 1
    end
    log("nhiem vu: ban lai do da mua:", ok and n .. "/" .. #uids .. " kien" or U.why(r, text))
    if n > 0 then
        S.junk = left
        return count
    end
    rest("questSell", 120)
    return 0
end
-- Mo thung cua mon khong phai card va khong bi de; den, cuon cap khong mo kieu nay duoc.
function Do.questOpen(most)
    local covered, done = {}, 0
    for _, m in ipairs(U.parts()) do
        if type(m:GetAttribute("On")) == "string" then
            covered[m:GetAttribute("On")] = true
        end
    end
    for _, m in ipairs(U.parts(function(x) return x:GetAttribute("Kind") == "Box" and x:GetAttribute("State") == "Loose" and x:GetAttribute("Open") ~= true and x:GetAttribute("Flat") ~= true end)) do
        local uid, id = m:GetAttribute("Uid"), tostring(m:GetAttribute("Contains"))
        local part = Machine.Part(id)
        if part and Do.KEEP[part.Kind] and part.Kind ~= "Gpu" and not covered[uid] and done < most and ready("box" .. uid) then
            rest("box" .. uid, 60)
            local ok, code, text = Do.near(m, "PartIntent", "OpenBox", uid)
            log("nhiem vu: mo thung " .. id .. ":", ok and "xong" or U.why(code, text))
            done = done + (ok and 1 or 0)
        end
    end
    return done
end
-- Ca phe: CoffeeIntent "Brew" -> may State = Ready, attribute Cup = Uid coc -> cam coc -> CoffeeIntent "Drink", uid (CoffeeController:1104, 1325).
function Do.coffee()
    if not ready("coffee") then
        return
    end
    rest("coffee", 60)
    local house, machine = Do.building(), nil
    for _, m in ipairs(CollectionService:GetTagged("Interactable")) do
        if m:GetAttribute("Kind") == "CoffeeMachine" and house and m:IsDescendantOf(house.Parent) then
            machine = m
        end
    end
    local r = U.hrp()
    if not machine or not r or (S.tries.coffee or 0) >= 3 then
        S.tries.coffee = 0
        rest("coffee", 1800)
        log("nhiem vu ca phe: " .. (machine and "3 lan chua duoc, nghi 30 phut" or "khong thay may pha"))
        return
    end
    S.tries.coffee = (S.tries.coffee or 0) + 1
    Work.leave()
    S.status = "uống cà phê"
    local back, spot = r.Position, machine:GetPivot().Position
    local d = Vector3.new(back.X - spot.X, 0, back.Z - spot.Z)
    U.tele(spot + (d.Magnitude > 1 and d.Unit * 4 or Vector3.new(0, 0, 4)) + Vector3.new(0, 1, 0))
    local ok, code, text = true, nil, nil
    if machine:GetAttribute("State") ~= "Ready" then
        ok, code, text = U.call("CoffeeIntent", "Brew")
    end
    local t0 = os.clock()
    while ok and machine:GetAttribute("State") ~= "Ready" and os.clock() - t0 < 14 do
        task.wait(0.3)
    end
    local mug
    for _, m in ipairs(ok and CollectionService:GetTagged("Part") or {}) do
        if m:GetAttribute("Kind") == "Mug" and m:GetAttribute("Uid") == machine:GetAttribute("Cup") then
            mug = m
        end
    end
    if mug then
        local uid, home = mug:GetAttribute("Uid"), mug:GetPivot()
        ok, code = Do.part("cam coc ca phe", home.Position, "Take", uid)
        if ok then
            task.wait(0.5)
            ok, code, text = U.call("CoffeeIntent", "Drink", uid)
            task.wait(2)
            Do.part("dat coc xuong", home.Position, "PutDown", uid, home)
        end
        S.tries.coffee = ok and 0 or S.tries.coffee
    elseif ok then
        ok, code = false, "khong thay coc"
    end
    log("nhiem vu ca phe:", ok and "da uong" or U.why(code, text))
    U.tele(back)
end
-- Treo den: cam hop den roi DecorIntent "Hang", uid, A, phapA, B, phapB; hai dau cung mot mat tuong, ngang nhau (DecorController:1597, S_DecorLine CanHang).
function Do.lights()
    if not ready("lights") then
        return
    end
    rest("lights", 120)
    local box = U.parts(function(x)
        local part = x:GetAttribute("Kind") == "Box" and x:GetAttribute("State") == "Loose" and Machine.Part(tostring(x:GetAttribute("Contains")))
        return part and part.Kind == "Decor"
    end)[1]
    local house, r = Do.building(), U.hrp()
    if not box or not house or not r or not Mod.DecorLine or (S.tries.lights or 0) >= 3 then
        S.tries.lights = 0
        rest("lights", 1800)
        S.questNote = not box and "không có hộp đèn nào để treo" or nil
        return
    end
    S.tries.lights = (S.tries.lights or 0) + 1
    Work.leave()
    S.status = "treo đèn"
    local back, home, id = r.Position, box:GetPivot(), box:GetAttribute("Contains")
    local uid, params, spots = box:GetAttribute("Uid"), RaycastParams.new(), {}
    params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { house }
    local floor = Do.floor() or back.Y - 3
    for _, high in ipairs({ 8, 6, 10 }) do
        for _, way in ipairs({ Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }) do
            local from, side = Vector3.new(back.X, floor + high, back.Z), Vector3.new(way.Z, 0, way.X) * 5
            local a, b = workspace:Raycast(from, way * 70, params), workspace:Raycast(from + side, way * 70, params)
            if a and b and a.Normal:Dot(b.Normal) > 0.99 and math.abs(a.Normal.Y) < 0.1 then
                local dist = 6
                if Mod.DecorLine.CanHang({ KindA = "Building", KindB = "Building", InsideA = true, InsideB = true, Item = id, A = a.Position, B = b.Position, NA = a.Normal, NB = b.Normal,
                    DistanceA = dist, DistanceB = dist, Slack = 0, Count = 0 }) then
                    table.insert(spots, { a, b })
                end
            end
        end
    end
    local ok, code, text = Do.uncover(box) and U.tele(home.Position + Vector3.new(0, 3, 4)) and Do.part("cam hop den", home.Position, "Take", uid), "khong cam duoc hop den", nil
    if ok then
        ok, code = false, "khong thay mat tuong trong"
        for i = 1, math.min(#spots, 5) do
            if not ok then
                local a, b = spots[i][1], spots[i][2]
                U.tele(a.Position + a.Normal * 5)
                ok, code, text = U.call("DecorIntent", "Hang", uid, a.Position, a.Normal, b.Position, b.Normal)
            end
        end
        Do.go(home.Position)
        Do.part("dat hop den xuong", home.Position, "PutDown", uid, home)      -- hong thi Do.tidy lo
    end
    S.tries.lights = ok and 0 or S.tries.lights
    log("nhiem vu treo den:", ok and "xong" or U.why(code, text))
    U.tele(back)
end
function Do.quest()
    if not ON.quest or not ready("quest") or not U.free() or S.held then
        return
    end
    rest("quest", 6)
    local season, why, now = Do.season()
    if not season then
        S.questText = why
        rest("quest", 60)
        return
    end
    local today = season.Today
    if today.Day ~= Mod.Season.Day(now) or #today.Missions == 0 then
        S.questText = "game chưa giao nhiệm vụ hôm nay"
        rest("quest", 30)
        return
    end
    local want, lines, short, stuck = {}, {}, {}, nil
    S.questSeen, S.wantBin = S.questSeen or {}, false
    for _, m in ipairs({ today.Missions[1], today.Missions[2], today.Missions[3], today.Play }) do
        local timed = m.Id == "PlayTime" or m.Id == "EarnTime" or m.Id == "TrainTime"
        local seen = S.questSeen[m.Id]
        if not seen or seen.have ~= m.Have then
            seen = { have = m.Have, at = os.clock() }
            S.questSeen[m.Id] = seen
        end
        if not m.Done then
            want[m.Id] = m.Need - m.Have
            if Do.QUEST_HARD[m.Id] and os.clock() - seen.at > 1200 then
                stuck = stuck or m
            end
        end
        table.insert(lines, (Do.QUEST[m.Id] or m.Id) .. ": " .. (m.Done and "xong" or timed and string.format("%d/%d phút", math.floor(m.Have / 60), math.ceil(m.Need / 60)) or m.Have .. "/" .. m.Need))
        table.insert(short, m.Id .. "=" .. (m.Done and "xong" or timed and "dang chay" or m.Have .. "/" .. m.Need))
    end
    short = table.concat(short, " ")
    if S.questLog ~= short then
        S.questLog = short
        log("nhiem vu hom nay: " .. short .. " | " .. season.Bytes .. " Frostbytes")
    end
    S.questNote = nil
    Do.questStep(want)
    if stuck and not today.Swap and not S.build and ready("swap") then       -- moi ngay doi duoc mot lan
        rest("swap", 600)
        local ok, code, text = U.call("SeasonIntent", "Swap", stuck.Slot)
        log("doi nhiem vu " .. stuck.Id .. ":", ok and "xong" or U.why(code, text))
    end
    S.questText = table.concat(lines, "\n") .. (S.questNote and "\n" .. S.questNote or "")
end
function Do.questStep(want)
    if want.Coffee then
        Do.coffee()
    end
    if want.HangLights then
        Do.lights()
    end
    S.wantBin = want.RecycleBoxes ~= nil
    if S.build or S.waitCard then       -- dang rap may: be giao hang va linh kien la cua viec do, viec do cung tinh vao nhiem vu
        S.questNote = "đang ráp máy, làm tiếp sau"
        return
    end
    local open, buy = want.OpenBoxes or 0, math.max(want.OrderParts or 0, want.OrderMany or 0)
    if open > 0 and Do.questOpen(math.min(open, 3)) > 0 then
        return
    elseif #(U.save().Economy.Orders or {}) > 0 or not ready("questBuy") then
        return
    elseif open > 0 then
        return Do.questBuy(nil, math.min(open, 3), true)
    elseif want.OrderGpu then
        return Do.questBuy("Gpu", math.min(want.OrderGpu, 10))
    elseif buy > 0 then
        return Do.questBuy(nil, math.min(buy, 10))
    end
    local sold = S.junk and ready("questSell") and Do.questSell(want.SellParts or 100) or 0
    if want.SellParts and sold == 0 and not S.junk then
        Do.questBuy(nil, math.min(want.SellParts, 10))
    end
end
-- FROST SHOP: chi tieu Frostbytes, khong bao gio dung Products (Robux). SeasonIntent "Buy", ma mon, so luong (chi thung moi co so luong; S_Season Buy:3163).
function Do.frost()
    if not ON.frost or not ready("frost") then
        return
    end
    rest("frost", 30)
    local s, why, now = Do.season()
    if not s then
        S.frostText = why
        return
    end
    local day = Mod.Season.Day(now)
    S.frostText = "đã mua hết phần được mua"
    for _, id in ipairs(Cfg.frostBuy == "auto" and { "Cards", "Cash5" } or { Cfg.frostBuy }) do
        local good, m = Mod.Season.Good(id), s.Market
        local left = good and (good.Season and good.Season - (m.Season[id] or 0) or good.Day and good.Day - (m.Day == day and m.Today[id] or 0) or 1) or 0
        if left > 0 then
            if s.Bytes < good.Price then
                S.frostText = string.format("đang để dành: %d/%d Frostbytes", s.Bytes, good.Price)
                return
            end
            local ok, code, text = U.call("SeasonIntent", "Buy", id, good.Kind == "Crate" and 1 or nil)
            log("Frost Shop: mua " .. id .. " " .. good.Price .. " Frostbytes:", ok and "xong" or U.why(code, text))
            S.frostText = ok and "vừa mua xong" or "chưa mua được, 10 phút nữa thử lại"
            rest("frost", ok and 10 or 600)
            return
        end
    end
end

function Do.rewards()
    if not ON.rewards then
        return
    end
    local at = U.attr("DailyCrateAt")
    if type(at) == "number" and at <= U.now() and ready("crate") then
        rest("crate", 300)
        local ok, r = U.call("CrateIntent", "Daily", "Daily")
        log("thung qua hang ngay:", ok and "xong" or type(r) == "table" and tostring(r.Code) or tostring(r))
    end
    if Mod.Season and ready("season") then
        rest("season", 60)
        local d = U.save()
        local now = Mod.Season.Now(U.now(), tonumber(workspace:GetAttribute("SeasonClock")) or 0)
        local list = Mod.Season.Claimable(d.Season, now, workspace:GetAttribute("SeasonOn") == true)
        if #list > 0 then
            local ok, code, text = U.call("SeasonIntent", "ClaimAll")
            log("nhan " .. #list .. " qua Frost Pass:", ok and "xong" or U.why(code, text))
            rest("season", ok and 60 or 600)
        end
    end
end

-- Code trong game (B_Codes): tang toc thu nhap chi 10-15 phut nen doi co thu nhap roi moi nhap. Moi code mot lan mot phien; da dung roi thi server tu choi.
function Do.codes(all)
    if not all and (not ON.codes or S.codesDone or U.num("IncomePerMin") < 1000) then
        return
    end
    S.codesDone = true
    for code, def in pairs(Mod.Codes.Definitions) do
        if def.Enabled then
            local ok, r = U.call("RedeemCodeRF", code)
            log("code " .. code .. ":", ok and "xong" or type(r) == "table" and tostring(r.Message or r.Text or r.Code or "khong dung duoc") or tostring(r))
            task.wait(1.5)
        end
    end
end
function Do.buy()
    local item = Economy.Item(Cfg.buyItem)
    if not item then
        log("chua chon mon de mua")
        return
    end
    local ctx = U.shopCtx()
    local can, code, text = Economy.CanBuy(item.Id, Cfg.buyQty, ctx)
    if not can then
        log("khong mua duoc " .. item.Name .. ":", U.why(code, text))
        return
    end
    local ok, c, t = U.call("ShopIntent", "Buy", item.Id, Cfg.buyQty)
    log("mua " .. Cfg.buyQty .. " x " .. item.Name .. ":", ok and "xong, dang giao" or U.why(c, t))
end

---------------------------------------------------------------------
-- 6. VONG LAP
---------------------------------------------------------------------
local loops = {}
local function every(key, sec, fn)
    local mine = {}         -- moi lan bat mot the rieng: tat roi bat nhanh khong thanh hai vong
    loops[key] = mine
    task.spawn(function()
        local waited, last = 0, nil
        while alive() and not genv[READY_KEY] and waited < 30 do
            task.wait(0.1)
            waited = waited + 0.1
        end
        while alive() and loops[key] == mine do
            local ok, err = pcall(fn)
            if not ok and tostring(err) ~= last then
                last = tostring(err)
                log("loi " .. key .. ": " .. last)
            end
            task.wait(sec)
        end
    end)
end

-- Do 30/12 12:30-12:54: mot co ban (khong ro co nao, log cu khong in) giu U.free() sai suot 25 phut, 16 may L8 nam cho ma khong ai o may.
-- Nguoi choi khong dung chuot phim 3 phut thi coi nhu vang mat: thoat ra bang dung cac ham game tu goi khi vao xuong (WorkshopCore:664-706).
S.touchAt = os.clock()
table.insert(HUB.connections, UserInputService.InputBegan:Connect(function()
    S.touchAt = os.clock()
end))
function Do.unstick()
    local why = U.busy()
    if not why or not ON.farm then
        if S.busyAt and os.clock() - S.busyAt > 60 then
            log("nhan vat ranh lai sau " .. math.floor(os.clock() - S.busyAt) .. " giay")
        end
        S.busyAt, S.rest.unstick = nil, nil
        return
    end
    S.busyAt = S.busyAt or os.clock()
    local seat = why == "Seat" or why == "InDrive"       -- dich chuyen trung ghe la tu ngoi xuong: dung day som
    if why == "Dead" or os.clock() - math.max(S.busyAt, S.touchAt) < (seat and 20 or 180) or not ready("unstick") then
        return
    end
    rest("unstick", 60)
    log("khong ai choi ma nhan vat con ban (" .. why .. "), thoat ra de farm tiep")
    pcall(function() require(RS.Shared.UiService):CloseAllFrames() end)
    local ok, state = pcall(function() return require(Mod.init.Parent.StateManager) end)
    local function call(key, name, ...)
        local args = table.pack(...)
        pcall(function() state[key][name](table.unpack(args, 1, args.n)) end)
    end
    if ok and type(state) == "table" then
        call("MonitorController", "CloseOverlay")
        call("ScreenController", "Exit", "Workshop", true)
        call("FocusController", "Exit", "Workshop", true)
        for _, key in ipairs({ "DealerController", "SantaShopController", "SeasonController", "RobuxShopController", "BuildMenuController", "ProgramController", "SupplierMeetingController" }) do
            call(key, "Close")
        end
    end
    pcall(function()
        local h = LP.Character:FindFirstChildOfClass("Humanoid")
        if h.SeatPart then
            log("dang ngoi: " .. h.SeatPart:GetFullName())
            h.Sit = false
        end
    end)
    regain()
    task.wait(1)
    log("sau khi thoat: " .. tostring(U.busy() or "ranh"))
end
every("ket", 5, Do.unstick)

-- Moi viec co the di chuyen nhan vat nam chung MOT vong, de hai viec khong giat nhau. Moi viec loi rieng.
every("viec", 0.5, function()
    if not ON.farm and not ON.build then
        S.status = "chờ bật FARM"
        return
    end
    S.status = not ON.farm and "chỉ ráp máy (FARM đang tắt)" or Work.inside() and "trong xưởng Santa" or "đang theo dõi"
    -- Nguoi dung bat rieng "Tu rap may moi" thi van phai chay duoc: chi lam cac viec cua may, khong huan luyen hay vao xuong.
    for _, name in ipairs(not ON.farm and { "tidy", "breakers", "wire", "split", "switch", "gather", "power", "door", "clean", "cool", "retire", "build", "rack", "row" } or { "glitch", "renew", "tidy", "crates", "breakers", "wire", "split", "switch", "gather", "power", "door", "train", "deals", "clean", "cool", "retire", "build", "rack", "quest", "upgrade", "row", "boxes", "autoJob", "santa", "move" }) do
        local ok, err = pcall(Do[name])
        if not ok and S["err" .. name] ~= tostring(err) then
            S["err" .. name] = tostring(err)
            log("loi " .. name .. ": " .. tostring(err))
        end
    end
    if not ON.farm then
        return
    end
    if ON.sell and ready("sell") and not S.build and not S.waitCard then      -- dang cho rap thi dung ban linh kien vua mua
        rest("sell", 60)
        Do.sell()
    end
    Work.run()
end)
every("qua", 5, Do.rewards)
every("frost", 5, Do.frost)
every("code", 10, Do.codes)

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

-- So lieu moi phut ra console: Volt luu xuong dia, dung de doi chieu khi nguoi dung bao "xem di".
every("so lieu", 60, function()
    if ON.farm or ON.build then
        local tr = U.train()
        local v = Work.view()
        print(string.format("[BuildAnAI] SO LIEU tien=%.0f thu=%.0f/p dien=%.0f/p gen=%s diem=%s hl=%s compute=%.1f nha=%s nong=%s hopdong=%d sua=%d cheer=%.0f(%.0f/p) xuong=%s | %s",
            U.cash(), U.num("IncomePerMin"), U.num("BillPerMin"), tostring(tr.Gen), tostring(tr.Grade),
            tr.Run.Active and string.format("%.0f%%", 100 * tr.Run.Done / math.max(tr.Run.Size, 1e-9)) or "-", U.num("SiteCompute"), U.tier(), S.heatText or "-", S.deals, S.fixed,
            v and v.Cheer or 0, v and v.Rate or 0, Mod.WorkCtl and Mod.WorkCtl.State() or "-", S.status .. " | " .. tostring(S.build and "đang ráp" or S.buildStop or S.buildWhy or "-") .. " | " .. tostring(S.retireText or "-")))
    end
end)

---------------------------------------------------------------------
-- 6b. TREO MAY: nho nut BAT FARM, roi mang thi vao lai va chay tiep
---------------------------------------------------------------------
local Stay = { file = "ZoneHub_BAI_farm.txt", tries = 0, at = 0 }
function Stay.read()
    local ok, text = pcall(function() return isfile(Stay.file) and readfile(Stay.file) end)
    return ok and text == "1"
end
function Stay.write(on)
    if Stay.ready then      -- luc menu dang dung thi callback cua nut khong phai y nguoi dung
        pcall(function() writefile(Stay.file, on and "1" or "0") end)
        if on then
            Stay.queue()
        end
    end
end
-- Doan nay chay o server moi. Chi nap hub khi dung game va nut FARM van dang bat trong file.
Stay.loader = [[
if not game:IsLoaded() then game.Loaded:Wait() end
local ok, on = pcall(function() return game.PlaceId == ]] .. string.format("%.0f", game.PlaceId) .. [[ and isfile("ZoneHub_BAI_farm.txt") and readfile("ZoneHub_BAI_farm.txt") == "1" end)
if ok and on then
    local env = getgenv()
    for _ = 1, 40 do
        if env.BAIH and env.BAIH.api then break end
        local got, body = pcall(function() return game:HttpGet("https://raw.githubusercontent.com/phathoang004/pull-a-seed/main/BuildAnAI/BuildAnAI.lua") end)
        local run = got and loadstring(body)
        if run then pcall(run) end
        task.wait(15)
    end
end
]]
function Stay.queue()
    if genv.ZH_BAI_QUEUED then
        return
    end
    genv.ZH_BAI_QUEUED = pcall(function() (queue_on_teleport or queueonteleport)(Stay.loader) end) or nil
    if not genv.ZH_BAI_QUEUED then
        log("executor khong co queue_on_teleport: vao lai game thi phai tu chay hub")
    end
end
-- Chi vao lai khi rot mang, dung yen, hoac server dong. Bi game duoi, bi cam hay mo tai khoan o may khac thi dung yen.
Stay.OK = { "Idle", "ConnectionLost", "Timeout", "Packet", "Raknet", "Transport", "Maintenance", "Shutdown", "ServerEmpty", "Playerless" }
function Stay.may(name)
    for _, word in ipairs(string.find(name, "Attestation") and {} or Stay.OK) do
        if string.find(name, word) then
            return true
        end
    end
    return false
end
every("van", 5, function()
    if not Pick.farm then
        return
    end
    regain()
    local ok, code = pcall(function() return game:GetService("GuiService"):GetErrorCode().Name end)
    if not ok or code == "OK" then
        return
    end
    if not Stay.may(code) then
        if Stay.last ~= code then
            Stay.last = code
            log("mat ket noi (" .. code .. "): khong tu vao lai")
        end
        return
    end
    if Stay.at == 0 then
        Stay.at = os.clock() + 10
        log("mat ket noi (" .. code .. "), 10 giay nua vao lai")
    elseif os.clock() >= Stay.at then
        Stay.tries = Stay.tries + 1
        Stay.at = os.clock() + math.min(300, 30 * 2 ^ (Stay.tries - 1))
        log("vao lai game, lan " .. Stay.tries)
        Stay.queue()
        pcall(function() game:GetService("TeleportService"):Teleport(game.PlaceId, LP) end)
    end
end)

---------------------------------------------------------------------
-- 7. TAT HUB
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
HUB.api = { U = U, Do = Do, Work = Work, Mod = Mod }

log(string.format("v%s | %s | Gen %s | %s", VERSION, U.money(U.cash()), tostring(U.train().Gen), U.tier()))

---------------------------------------------------------------------
-- 8. UI (ZoneHubUI, ban rut gon cua Obsidian -- khong can key). Chu hien tren menu co dau, comment thi khong.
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
    warn("[BuildAnAI] " .. tostring(Library))
    if Stay.read() then     -- khong co menu thi van farm tiep nhu lan truoc
        ON.farm = true
        Stay.queue()
    end
    warn("[BuildAnAI] Hub van chay. Bat bang getgenv().BAIH.ON.farm = true")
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
            if key == "farm" then
                Stay.write(v)
            end
        end,
    })
end
local function slider(box, id, text, key, min, max, suffix, tip)
    regain()
    box:AddSlider(id, {
        Text = text, Default = Cfg[key], Min = min, Max = max, Rounding = 0, Suffix = suffix or "", Tooltip = tip,
        Callback = function(v)
            Cfg[key] = v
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
            end
        end,
    })
end
local tabs = {}
for _, t in ipairs({
    { "home", "Home", "house", "Bật tắt nhanh và theo dõi" },
    { "farm", "Farm", "sword", "Huấn luyện, điện, hợp đồng" },
    { "shop", "Shop", "shopping-cart", "Mua, bán, thợ điện, chuyển nhà" },
    { "event", "Event", "gift", "Xưởng Santa, Santa, Frost Pass" },
    { "misc", "Misc", "wrench", "Code, nhật ký" },
    { "set", "Settings", "settings", "Lưu cấu hình và đổi màu menu" },
}) do
    section("tab " .. t[1], function() tabs[t[1]] = Window:AddTab(t[2], t[3], t[4]) end)
end
-- Nut bam: chay o luong rieng de khong treo menu. double = phai bam hai lan, dung cho viec mat tien / mat do.
local function button(box, text, fn, tip)
    regain()
    local busy = false      -- bam lien tay khong duoc chay hai ban cung luc (log 29/12: moi code gui hai lan)
    box:AddButton({ Text = text, Tooltip = tip, Func = function()
        if busy then
            return
        end
        busy = true
        task.spawn(function()
            local ok, err = pcall(fn)
            busy = false
            if not ok then
                log("loi nut " .. text .. ": " .. tostring(err))
            end
        end)
    end })
end

section("Tong quan", function()
    local g = tabs.home:AddLeftGroupbox("Tự động", "bot")
    g:AddDivider("Trạng thái")
    label(g, "status")
    label(g, "train")
    label(g, "deal")
    g:AddDivider("Chế độ")
    toggle(g, "BAIFarm", "BẬT FARM", "farm", "Bật một lần là đủ: lần sau chạy hub nó tự bật lại, rớt mạng thì tự vào lại game và farm tiếp. Hub tự mua linh kiện, ráp, nâng, thay máy yếu, cắm dây, huấn luyện, làm hợp đồng, nhiệm vụ, xưởng Santa. Hub có BÁN máy yếu và linh kiện dư; không muốn thì tắt Tự tối ưu tất cả ở tab Farm.")
    label(g, "all")
    label(g, "build")

    local n = tabs.home:AddRightGroupbox("Công ty của bạn", "coins")
    label(n, "money")
    label(n, "count")
    label(n, "advice")
    local k = tabs.home:AddRightGroupbox("Máy nào mạnh, máy nào yếu", "cpu")
    label(k, "rank")
    local w = tabs.home:AddRightGroupbox("Xưởng Santa", "snowflake")
    label(w, "work")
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

section("Farm", function()
    local a = tabs.farm:AddLeftGroupbox("Ráp máy", "cpu")
    toggle(a, "BAISmart", "Tự tối ưu tất cả", "smart", "Đi kèm BẬT FARM. Hub tự lo hết, không cần gạt từng nút: mua món còn thiếu, ráp máy, nâng máy, BÁN máy yếu và linh kiện dư, gọi thợ điện, mua ở Frost Shop, chuyển nhà. Đồ giới hạn và đồ đã khóa luôn được giữ. Tắt nút này thì chỉ chạy những nút bạn tự bật.")
    toggle(a, "BAIBuild", "Tự ráp máy mới", "build", "Chạy cả khi FARM tắt. Hub tự mua dây và linh kiện, ráp, cắm dây và bật máy. Ở nhà kho còn dựng tủ rack và ráp máy chủ Corbel N4 cho card loại tủ, phòng nóng tới mức thì mua điều hoà. Tốn tiền thật của công ty.")
    toggle(a, "BAISwapOld", "Tự thay máy cũ", "swapOld", "CẨN THẬN: bán là mất máy. Cần bật Tự ráp máy mới, chỉ dùng ở nhà kho có tủ rack. Khi hết chỗ, điện hoặc nhiệt, hub bán máy yếu nhất nguyên con rồi ráp máy chủ mạnh hơn vào chỗ đó. Card giới hạn được tháo ra giữ lại; máy đã khóa thì không đụng tới.")
    slider(a, "BAIMax", "Số máy tối đa", "maxRigs", 0, 40, " máy", "0 là không giới hạn.")
    button(a, "Hủy dàn đang ráp", Do.cancel, "Đồ đã mua vẫn giữ trong nhà. 10 phút sau hub mới tính dàn khác.")
    local g = tabs.farm:AddLeftGroupbox("Huấn luyện AI", "brain")
    toggle(g, "BAITrain", "Tự huấn luyện đời mới", "train", "Xong đời này thì bắt đầu đời kế tiếp.")
    toggle(g, "BAICash", "Ưu tiên kiếm tiền trước", "cash", "Đang để dành mua máy thì tạm dừng huấn luyện, thu nhập tăng tới gấp đôi.")
    slider(g, "BAIBack", "Chỉ huấn luyện nếu hòa vốn trong", "trainBack", 1, 48, " giờ", "Huấn luyện lấy bớt sức máy đang kiếm tiền. Lâu hơn mức này mới bù lại được thì hub tạm dừng, đợi có thêm máy. Muốn luôn huấn luyện thì tắt Ưu tiên kiếm tiền trước.")
    toggle(g, "BAIGlitch", "Tự sửa sự cố lúc thi", "glitch", "Bật lại cầu dao. Dây lỏng thì hub thử cắm lại, không được thì đưa bạn tới nơi.")
    local p = tabs.farm:AddLeftGroupbox("Điện và máy", "zap")
    label(p, "wire")
    toggle(p, "BAIWire", "Tự cắm dây điện, dây mạng", "wire", "Cắm máy đang hở dây vào ổ điện và router trong tầm dây.")
    toggle(p, "BAIWireBuy", "Tự mua dây khi thiếu", "wireBuy", "Dây giá 6 đến 18 đô. Ở nhà kho, hết ổ điện thì mua thêm bộ chia 1.200 đô, hết cổng mạng thì mua bộ chia mạng 60 đô.")
    toggle(p, "BAIDoor", "Tự mở cửa khi nóng", "door", "Mở cửa ban công hoặc cửa garage để máy không bị chậm vì nóng.")
    toggle(p, "BAIPower", "Tự bật máy đang tắt", "power", "Máy bạn cố ý tắt cũng bị bật lại.")
    toggle(p, "BAIRow", "Tự xếp máy thẳng hàng", "row", "Cần bật FARM hoặc Tự ráp máy mới. Chỉ xếp khi mọi máy đang chạy. Máy bị bê tắt khoảng một phút rồi hub cắm lại; nếu dây không tới thì hub trả máy về chỗ cũ.")
    label(p, "row")
    toggle(p, "BAIBreaker", "Tự bật lại cầu dao nhảy", "breaker", "Nhảy 3 lần thì thôi, vì mạch đang quá tải.")
    local d = tabs.farm:AddRightGroupbox("Hợp đồng", "mail")
    toggle(d, "BAITake", "Tự nhận tiền khi xong", "dealTake")
    toggle(d, "BAISign", "Tự ký hợp đồng", "dealSign", "Chỉ ký khi lời hơn để máy phục vụ khách.")
    dropdown(d, "BAILen", "Loại hợp đồng", "dealLen", { { "Tự chọn (lời nhất)", "auto" }, { "Ngắn, 15 phút", "Quick" },
        { "Vừa, 1 giờ", "Standard" }, { "Dài, 4 giờ", "Long" } })
    toggle(d, "BAISkip", "Bỏ thư không đủ điểm", "dealSkip", "Game gửi thư mới sau 5 phút.")
    local b = tabs.farm:AddRightGroupbox("Thùng hàng", "package")
    toggle(b, "BAIOpen", "Tự mở thùng", "openBox", "Đồ trong thùng sẽ nằm ra sàn.")
    toggle(b, "BAIFlat", "Tự dọn thùng rỗng", "flat", "Gấp thùng rỗng rồi mang bỏ thùng rác. Chỗ giao hàng đầy thì game không giao hàng nữa. Bật Tự ráp máy mới thì hub cũng tự dọn.")
end)

section("Shop", function()
    local g = tabs.shop:AddLeftGroupbox("Mua hàng", "shopping-cart")
    local groups, byGroup = {}, {}
    for _, group in ipairs(Economy.Catalogue(U.shopCtx())) do
        local list = {}
        for _, item in ipairs(group.Items) do
            if type(item.Price) == "number" then
                table.insert(list, { tostring(item.Name) .. " - " .. U.money(item.Price), item.Id })
            end
        end
        if #list > 0 then
            table.insert(groups, { tostring(group.Name), group.Id })
            byGroup[group.Id] = list
        end
    end
    if not byGroup[Cfg.buyGroup] then
        Cfg.buyGroup = groups[1][2]
    end
    -- Danh sach mon doi theo nhom: ten hien -> Id tra trong itemOf.
    local itemOf = {}
    local function names(id)
        local out = {}
        for _, v in ipairs(byGroup[id]) do
            table.insert(out, v[1])
            itemOf[v[1]] = v[2]
        end
        return out
    end
    local first = names(Cfg.buyGroup)
    Cfg.buyItem = itemOf[first[1]]
    dropdown(g, "BAIGroup", "Nhóm", "buyGroup", groups)
    regain()
    g:AddDropdown("BAIItem", { Text = "Món", Values = first, Default = first[1], Callback = function(v)
        if v ~= nil and itemOf[v] then
            Cfg.buyItem = itemOf[v]
        end
    end })
    Library.Options.BAIGroup:OnChanged(function()
        local list = names(Cfg.buyGroup)
        regain()
        Library.Options.BAIItem:SetValues(list)
        Library.Options.BAIItem:SetValue(list[1])
    end)
    slider(g, "BAIQty", "Số lượng", "buyQty", 1, 50, "", "Garage và căn hộ tối đa 10, xưởng nhỏ 25.")
    button(g, "Mua", Do.buy)
    label(g, "buy")

    local s = tabs.shop:AddLeftGroupbox("Bán linh kiện dư", "scale")
    label(s, "sell")
    toggle(s, "BAISellAll", "Tự bán linh kiện dư", "sell", "CẨN THẬN: bán là mất đồ. Cần bật FARM, bán mỗi phút một lần, cả món còn trong thùng. Bán card yếu và mọi linh kiện thừa. Giữ lại: đồ giới hạn, đồ đã khóa, vỏ máy, card ngang loại đang dùng, và đủ món tốt nhất để ráp thêm một dàn.")
    slider(s, "BAISellMax", "Không bán món đắt hơn", "sellMax", 0, 100, " nghìn", "0 là không giới hạn.")
    slider(s, "BAIKeep", "Luôn giữ lại", "keepCash", 0, 10000, " nghìn", "Hub không tiêu quá mức này khi tự mua.")

    local u = tabs.shop:AddRightGroupbox("Nâng máy (thử nghiệm)", "cpu")
    label(u, "up")
    toggle(u, "BAIUp", "Tự nâng máy", "upgrade", "Cần bật FARM. Có sẵn trong nhà thì lắp, không có thì mua từng món (card, RAM, nguồn) rồi lắp; lắp hỏng thì ngừng mua.")
    slider(u, "BAIUpPct", "Chi tối đa mỗi món", "upPct", 5, 100, "% số tiền")
    slider(u, "BAIBuildPct", "Chi tối đa mỗi dàn máy mới", "buildPct", 5, 100, "% số tiền")

    local c = tabs.shop:AddRightGroupbox("Thợ điện", "plug")
    label(c, "job")
    toggle(c, "BAIJob", "Tự gọi thợ", "job", "Cần bật FARM. Làm lần lượt từ việc rẻ nhất, khi giá không quá mức chi tối đa bên dưới.")
    slider(c, "BAIJobPct", "Chi tối đa", "jobPct", 5, 100, "% số tiền")
    local h = tabs.shop:AddRightGroupbox("Chuyển nhà", "home")
    label(h, "house")
    toggle(h, "BAIMove", "Tự chuyển nhà", "move", "Cần bật FARM. Đủ tiền là chuyển lên nhà kế tiếp; riêng nhà 200 triệu đợi có 225 triệu để còn tiền gắn làm mát và mua tủ nước. Chuyển xong mọi dây bị rút, hub cắm lại nếu Tự cắm dây đang bật.")
end)

section("Su kien", function()
    local w = tabs.event:AddLeftGroupbox("Xưởng Santa", "snowflake")
    label(w, "work2")
    toggle(w, "BAIWork", "Xưởng Santa", "work", "Cần bật FARM. Hub tự vào xưởng nâng máy rồi về.")
    toggle(w, "BAIStay", "Ở lại trong xưởng", "workStay", "Bật: nâng máy liên tục. Tắt: làm xong thì về nhà.")
    slider(w, "BAIEvery", "Quay lại sau", "workEvery", 1, 60, " phút")
    slider(w, "BAIWait", "Chờ mua món lời hơn", "workWait", 0, 300, " giây")
    button(w, "Về nhà ngay", function()
        rest("work", Cfg.workEvery * 60)
        Work.leave()
    end)
    local s = tabs.event:AddRightGroupbox("Quầy của Santa", "gift")
    toggle(s, "BAISanta", "Tự mua khi Santa tới", "santa", "Cần bật FARM. Dùng tiền thật của công ty. Santa đứng 5 phút mỗi 10 phút.")
    dropdown(s, "BAISantaKind", "Mua gì", "santaKind", { { "Chỉ card Giáng sinh", "card" }, { "Card và đồ giảm giá", "deal" }, { "Tất cả", "all" } })
    slider(s, "BAISantaPct", "Chi tối đa mỗi món", "santaPct", 5, 100, "% số tiền")
    label(s, "santa")
    local f = tabs.event:AddRightGroupbox("Frost Pass", "ticket")
    toggle(f, "BAIRewards", "Tự nhận quà miễn phí", "rewards", "Thùng quà hằng ngày và Frost Pass. Chạy cả khi FARM tắt.")
    toggle(f, "BAIQuest", "Tự làm nhiệm vụ", "quest", "Cần bật FARM. Hub mua linh kiện rẻ nhất (mỗi lần không quá 3% số tiền), mở thùng, bán lại, pha cà phê, treo đèn. Nhiệm vụ kẹt 20 phút thì đổi, mỗi ngày game cho đổi một lần. Không làm nhiệm vụ tặng quà.")
    label(f, "quest")
    toggle(f, "BAIFrost", "Tự mua ở Frost Shop", "frost", "Chạy cả khi FARM tắt. Chỉ tiêu Frostbytes, không dùng Robux.")
    dropdown(f, "BAIFrostBuy", "Mua gì", "frostBuy", { { "Tự chọn (card, rồi tiền)", "auto" }, { "Card Ice Halo", "Cards" }, { "5 phút thu nhập", "Cash5" }, { "Thùng Frost", "Crate" } })
    label(f, "frost")
end)

section("Tien ich", function()
    local g = tabs.misc:AddLeftGroupbox("Code", "ticket")
    regain()
    g:AddInput("BAICode", { Text = "Nhập code", Placeholder = "Dán code rồi Enter", Finished = true, ClearTextOnFocus = true,
        Callback = function(text)
            if text and text ~= "" then
                task.spawn(function()
                    local ok, r = U.call("RedeemCodeRF", text)
                    log("code " .. text .. ":", ok and "xong" or type(r) == "table" and tostring(r.Message or r.Text or r.Code or "khong dung duoc") or tostring(r))
                end)
            end
        end })
    toggle(g, "BAICodes", "Tự nhập code", "codes", "Chờ có thu nhập từ 1.000/phút rồi nhập mọi code trong game.")
    button(g, "Nhập mọi code trong game", function() Do.codes(true) end, "Có 7 code. Code tăng tốc chỉ chạy 10-15 phút, nên nhập lúc đang chơi.")
    local m = tabs.misc:AddRightGroupbox("Khác", "settings")
    toggle(m, "BAIAfk", "Chống AFK", "antiAfk")
    regain()
    m:AddLabel("Ẩn / hiện menu: Ctrl phải")
    m:AddButton({ Text = "Tắt hub", Func = function()
        Stay.write(false)
        HUB.unload()
    end })
    local l = tabs.misc:AddLeftGroupbox("Nhật ký", "scroll-text")
    label(l, "log")
end)

section("nut tron", function() ensureLogoToggle(Window) end)

local PHASE = { Cruise = "đang chạy", Stretch = "sắp thi", Test = "đang thi" }
every("menu", 0.5, function()
    -- Tinh het chu truoc (co goi ham cua game), lay lai quyen, roi moi dung toi UI.
    local tr, text = U.train(), {}
    text.status = paint(ON.farm and "good" or "dim", bold(S.status))
    if tr.Run.Active then
        local left = Training.Rates(tr, { Compute = U.num("SiteCompute") }).SecondsLeft
        text.train = string.format("Gen %d: %s  •  %s", tr.Run.Gen or tr.Gen + 1, paint("info", string.format("%.0f%%", 100 * tr.Run.Done / math.max(tr.Run.Size, 1e-9))),
            tr.Run.Paused and (S.trainHold and string.format("tạm dừng, %.0f giờ mới hòa vốn", S.trainHold) or S.trainHome and "tạm dừng, đang gom tiền mua Hall 9" or "tạm dừng") or left and "còn " .. U.clock(left) or PHASE[U.attr("TrainPhase")] or "chờ máy")
    else
        text.train = "Huấn luyện: " .. (S.trainWait and paint("bad", S.trainWait) or paint("dim", "chưa chạy"))
    end
    text.deal = "Hợp đồng: " .. S.dealText
    text.money = paint("money", bold("$" .. U.money(U.cash()))) .. "\n" .. paint("good", "+$" .. U.money(U.num("IncomePerMin")) .. "/phút")
        .. paint("dim", "  tiền điện -$" .. U.money(U.num("BillPerMin")) .. "/phút")
    text.count = string.format("Gen %s, điểm %s  •  %s TF  •  sửa %d sự cố  •  %d hợp đồng (+$%s)", tostring(tr.Gen), tostring(tr.Grade),
        U.money(U.num("SiteCompute")), S.fixed, S.deals, U.money(S.dealCash))
    local v = Work.view()
    if v and (v.Phase == "Live" or v.Phase == "Claim") then
        local _, aim = Work.next(v)
        text.work = string.format("%s Cheer  •  %s\n%s: %.0f%%  •  còn %s", bold(U.money(v.Cheer)), paint("good", "+" .. U.money(v.Rate) .. "/phút"),
            tostring(v.Goal.Name), 100 * (v.Goal.Part or 0), U.clock(v.Left)) .. (v.Awake.Asleep and "\n" .. paint("bad", "Máy đang ngủ, cần vào xưởng") or "")
        text.work2 = text.work .. string.format("\nĐã nâng %d lần, trả lời %d thư", S.levels, S.letters)
            .. (aim and "\n" .. paint("dim", "Nhắm: " .. WORK_NAME[aim[1]] .. " (" .. U.money(aim.cost) .. " Cheer)") or "")
    else
        text.work = paint("dim", "Xưởng đang đóng")
        text.work2 = text.work
    end
    local item = Economy.Item(Cfg.buyItem)
    if item then
        local can, code, why = Economy.CanBuy(item.Id, Cfg.buyQty, U.shopCtx())
        text.buy = "Tổng: " .. paint("money", "$" .. U.money(item.Price * Cfg.buyQty)) .. (can and "" or "\n" .. paint("bad", U.why(code, why)))
    end
    if ready("sellText") then
        rest("sellText", 3)
        local uids, total, count = Do.sellList()
        S.sellText = #uids == 0 and paint("dim", "Không có món nào dư") or string.format("Đang dư %d món, bán được %s", count, paint("money", "$" .. U.money(total)))
    end
    text.sell = S.sellText
    local list, busy = Do.jobs()
    text.job = busy and paint("info", "Thợ đang làm: " .. tostring(busy)) or list[1] and "Kế tiếp: " .. list[1].Name .. " " .. paint("money", "$" .. U.money(list[1].Price))
        or paint("dim", "Không còn việc ở nhà này")
    local tier, price = Do.nextHome()
    if ready("upText") then
        rest("upText", 5)
        local p, why = Do.plan()
        if p then
            S.upText = (p.item and (p.old and "Có sẵn, nên thay vào: " or "Có sẵn, còn khe trống: ") or "Nên mua: ") .. bold(p.name)
                .. (p.price and " " .. paint("money", "$" .. U.money(p.price)) or "") .. "\n" .. paint("good", string.format("+%.0f TF, +$%s/phút", p.gain, U.money(p.money)))
                .. (p.helps and "\n" .. paint("dim", "Cần món này trước khi lắp " .. p.helps) or "")
        else
            S.upText = paint(why and "bad" or "dim", why and "Chưa nâng được: " .. why or "Card đang dùng đã tốt nhất ở nhà này")
        end
    end
    if ready("rankText") then
        rest("rankText", 5)
        local list, _, off, lost = Do.rank()
        local top, low = list[1], list[#list]
        S.rankText = top and string.format("%d máy đang chạy\nMạnh nhất: %s %s\nYếu nhất: %s %s", #list, bold(top.name), paint("good", string.format("%.0f TF, %.0f TF mỗi kW", top.tf, top.eff)),
            bold(low.name), paint("bad", string.format("%.0f TF, %.0f TF mỗi kW", low.tf, low.eff))) or paint("bad", "Không máy nào đang chạy")
        if off > 0 then
            S.rankText = S.rankText .. "\n" .. paint("bad", string.format("%d máy đủ đồ mà đang tắt, phí %.0f TF", off, lost))
        end
    end
    text.all = paint("dim", not ON.farm and "Chỉ cần gạt nút trên, hub tự lo hết." or Pick.smart and "Hub đang tự lo hết. Muốn chỉnh riêng thì mở tab khác." or "Tự tối ưu tất cả đang tắt, chỉ chạy những nút bạn tự bật.")
    text.rank = S.rankText
    text.wire = S.wireWhy and paint("bad", S.wireWhy) or paint("dim", "Dây: chưa thấy máy nào hở dây  •  đã cắm " .. (S.wired or 0) .. " sợi")
    text.build = not ON.build and paint("dim", "Tắt") or S.buildStop and paint("bad", "Đã ngừng: " .. S.buildStop)
        or S.build and paint("info", "Đang ráp: " .. tostring(S.build.plan.name) .. string.format(" (+%.0f TF)", S.build.plan.compute)) or paint("dim", S.buildWhy and "Chưa ráp: " .. S.buildWhy or "Đang tính") .. (S.built and "  •  đã ráp " .. S.built or "")
    if ON.build and S.coolWhy then
        text.build = text.build .. "\n" .. paint("dim", "Làm mát: " .. S.coolWhy)
    end
    if ON.build and S.rackWhy then
        text.build = text.build .. "\n" .. paint("dim", "Tủ máy chủ: " .. S.rackWhy)
    end
    if ON.build and ON.swapOld and (S.retireText or S.retired) then
        text.build = text.build .. "\n" .. paint("dim", "Thay máy cũ: " .. (S.retireText or "đã thay " .. S.retired .. " máy"))
    end
    text.row = paint("dim", "Xếp hàng: " .. (S.rowText or "chưa xếp"))
    text.up = S.upText
    text.advice = U.num("SiteCompute") <= 0 and paint("bad", "Không máy nào chạy! Kiểm tra dây điện và dây mạng của máy.") or tier and U.cash() >= price * 1.2 and paint("info", "Đủ tiền chuyển lên " .. tier .. ": mở card mạnh hơn (tab Shop)") or S.upText
    text.house = "Đang ở: " .. U.tier() .. "\n" .. (tier and "Kế tiếp: " .. tier .. " " .. paint("money", "$" .. U.money(price)) or paint("dim", "Đã là nhà lớn nhất ở phố"))
    if Mod.Santa then
        local now = Mod.Santa.Now(U.now(), workspace:GetAttribute("SantaClock"))
        local phase, visit = Mod.Santa.Phase(now, workspace:GetAttribute("SantaOn") == true), Mod.Santa.Visit(now)
        local _, leaves, nextAt = nil, nil, nil
        if visit then
            _, leaves, nextAt = Mod.Santa.Times(visit)
        end
        text.santa = phase == "Here" and paint("good", "Santa đang ở đây, còn " .. U.clock(leaves - now)) or phase == "Away" and "Santa tới sau " .. U.clock(nextAt - now)
            or paint("dim", "Santa không có mặt")
    end
    text.quest = paint("dim", not ON.quest and "Tắt" or not ON.farm and "Chờ bật FARM" or S.questText or "Đang xem nhiệm vụ")
    text.frost = paint("dim", not ON.frost and "Tắt" or S.frostText or "Đang xem")
    text.log = #S.events > 0 and table.concat(S.events, "\n") or paint("dim", "Chưa có gì")
    regain()
    for key, value in pairs(text) do
        put(key, value)
    end
    if S.shout then
        Library:Notify({ Title = "ZoneHub", Description = S.shout, Time = 12 })
        S.shout = nil
    end
end)
section("Settings", function()
    SaveManager:SetLibrary(Library)
    SaveManager:IgnoreThemeSettings()
    SaveManager:SetIgnoreIndexes({ "MenuKeybind", "BAIFarm", "BAICode", "BAIItem" })
    SaveManager:SetFolder("ZoneHub/" .. GAME_KEY)
    SaveManager:BuildConfigSection(tabs.set)
    ThemeManager:ApplyToTab(tabs.set)
    local _, saved = ThemeManager:GetDefaultTheme()
    if not saved then       -- nguoi dung da luu theme rieng thi de yen
        Library.Options.ThemeManager_ThemeList:SetValue(THEME_NAME)
    end
end)
section("nap cau hinh", function() SaveManager:LoadAutoloadConfig() end)
Stay.ready = true
local resumed = Stay.read()
if resumed then
    section("farm tiep", function() Library.Toggles.BAIFarm:SetValue(true) end)
    log("nut FARM dang duoc nho, farm tiep")
end
task.defer(function() genv[READY_KEY] = true end)

regain()
pcall(function()
    Library:Notify({ Title = "ZoneHub", Description = GAME_TITLE .. (resumed and " đã tải xong, đang farm tiếp." or " đã tải xong! Gạt BẬT FARM một lần, từ đó hub tự chạy."), Time = 6 })
end)
