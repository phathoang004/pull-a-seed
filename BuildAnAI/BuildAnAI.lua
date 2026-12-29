-- BuildAnAI.lua -- hub cho Build an AI (PlaceId 125668991074299)
--   loadstring(readfile("BuildAnAI/BuildAnAI.lua"))()
--
-- Moi hanh dong di qua RemoteFunction "RF/<Ten>" trong ReplicatedStorage.Shared.RBXUtil.Net, tra ve ok, ma, chu
-- (MonitorController:493-592). Hub hoi truoc bang ham kiem tra cua chinh game roi moi goi server.
-- Viet tu dump 29/12/2026, chay that lan dau cung ngay: xem BUILDANAI_NOTES.md muc "Da do" va "Chua do".

local VERSION = "0.3"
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
    sellKind = "Gpu",       -- loai linh kien duoc ban khi bam nut / bat tu ban
    jobPct = 50,            -- tho dien: chi goi khi gia khong qua tung nay % tien
    santaPct = 50,          -- mon cua Santa: chi mua khi gia khong qua tung nay % tien
    santaKind = "card",     -- card = chi card giang sinh | deal = ca do giam gia | all = moi thu
    upPct = 50,             -- nang card: chi mua khi gia khong qua tung nay % tien
    workEvery = 3,          -- xuong Santa: ra ngoai roi thi tung nay phut quay lai mot lan
    workWait = 45,          -- xuong Santa: chiu cho toi da tung nay giay de mua mon loi hon
}
for k, v in pairs(genv.BAIH_CONFIG or {}) do
    if Cfg[k] ~= nil then
        Cfg[k] = v
    end
end

-- Cong tac. farm la cong tac tong; rewards va antiAfk chay ca khi farm tat.
local ON = {
    farm = false,
    train = true, glitch = true, power = true, breaker = true, dealTake = true, dealSign = true,
    dealSkip = false,       -- bo thu khong du diem: game doi thu moi sau 5 phut
    openBox = false,        -- mo thung la do bay ra san: nguoi dung tu bat
    flat = false,
    sell = false,           -- ban la mat do: mac dinh tat
    job = false,            -- goi tho dien ton tien va lam ban lo dien trong luc lam
    wire = true,            -- cam day dien, day mang con ho cho may; khong ton tien
    upgrade = false,        -- mua va lap card: chuoi lap chua do trong game, nguoi dung tu bat
    work = true,            -- xuong Santa dung tien rieng (Cheer), khong dung tien nha
    workStay = false,
    santa = false,          -- tieu tien that cua nha: nguoi dung tu bat
    rewards = true,
    antiAfk = true,
}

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
Mod.WorkWorld = optional("ban do xuong", function() return require(RS.Balancing.Core.WorkshopWorld) end)
Mod.WorkCtl = optional("cua xuong", function() return require(Mod.init.World.WorkshopController) end)
Mod.Season = optional("Frost Pass", function() return require(RS.Shared.Core.Season) end)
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
function U.free()
    local c = LP.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.Health > 0 and not h.SeatPart and U.attr("InScreen") ~= true and U.attr("InFrame") ~= true
        and U.attr("InFocus") == nil and U.attr("InDrive") == nil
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
function Do.train()
    if not ON.train or not ready("train") then
        return
    end
    rest("train", 3)
    local tr = U.train()
    if tr.Run.Active then
        if tr.Run.Paused then
            local ok, code, text = U.call("TrainingIntent", "PauseRun", false)
            log("chay tiep huan luyen:", ok and "xong" or U.why(code, text))
            rest("train", ok and 5 or 60)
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
        if m:GetAttribute("Running") ~= true then
            seen[uid] = S.off[uid] or now
            local key = "pw" .. uid
            if now - seen[uid] >= 20 and ready(key) then
                S.tries[key] = (S.tries[key] or 0) + 1
                -- Ca nha dang tat (vua chuyen nha) thi thu lai moi phut, de cam day xong la may len ngay.
                rest(key, U.num("SiteCompute") <= 0 and 60 or math.min(1800, 60 * 2 ^ S.tries[key]))
                if m:GetAttribute("Running") ~= true then
                    local ok, code, text = Do.near(m, "PartIntent", "Power", uid)
                    if ok then
                        log("bat may " .. tostring(m:GetAttribute("PartId")))
                    elseif S.tries[key] == 1 then
                        log("may " .. tostring(m:GetAttribute("PartId")) .. " chua bat duoc:", U.why(code, text))
                    end
                end
            end
        else
            S.tries["pw" .. uid] = nil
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
    if not (ON.openBox or ON.flat) or not ready("boxes") then
        return
    end
    rest("boxes", 6)
    local covered = {}
    for _, m in ipairs(U.parts()) do
        if type(m:GetAttribute("On")) == "string" then
            covered[m:GetAttribute("On")] = true
        end
    end
    local done = 0
    for _, m in ipairs(U.parts(function(x) return x:GetAttribute("Kind") == "Box" and x:GetAttribute("State") == "Loose" and x:GetAttribute("Flat") ~= true end)) do
        local uid = m:GetAttribute("Uid")
        -- Den trang tri, cuon cap: phai mang toi tuong / dau day moi mo duoc (Handling.lua DecorBox, FiberDrum).
        local inner = Machine.Part(tostring(m:GetAttribute("Contains")))
        local sealed = inner and (inner.Kind == "Decor" or inner.Kind == "Fiber" or inner.Kind == "Furnish")
        local verb = m:GetAttribute("Open") ~= true and ON.openBox and not sealed and "OpenBox" or m:GetAttribute("Open") == true and ON.flat and "Flatten" or nil
        if verb and not covered[uid] and done < 4 and ready("box" .. uid) then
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

-- NANG CARD. May cua minh doc tu attribute MachineJson; thu lap bang chinh ham cua game (Machine.Seat / Compute) roi moi lam that.
function Do.cases()
    local list = {}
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
function Do.net()
    local net, me = { hosts = {}, plugs = {}, list = {} }, U.home()
    for _, h in ipairs(CollectionService:GetTagged("PortHost")) do
        if h:GetAttribute("Owner") == me and h:IsDescendantOf(workspace) then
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
-- Cau dao nhay sau 5 phut o muc 80% tro len (Power.lua Breaker), nen chi dung toi 78%.
function Do.room(net, id)
    local cap = id and net.cap[id] or 0
    return cap > 0 and cap * 0.78 - (net.watts[id] or 0) or math.huge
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
    local net, why = Do.net(), nil
    local cases = Do.cases()
    table.sort(cases, function(a, b) return (Machine.Compute(a.machine)) > (Machine.Compute(b.machine)) end)
    local pairsOf = {}
    for _, plug in pairs(net.plugs) do
        local cable, other = plug.Parent, Do.other(plug)
        if plug.Name == "EndA" and other and cable:GetAttribute("Fixed") ~= true then
            local def = Mod.Leads[tostring(plug:GetAttribute("Sells") or cable:GetAttribute("Sells"))]
            table.insert(pairsOf, { a = plug, b = other, type = plug:GetAttribute("PortType"),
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
        local kind = h:GetAttribute("HostKind")
        if kind == "Outlet" or kind == "Router" or kind == "PowerStrip" then
            for _, p in ipairs(Do.ports(h)) do
                if p.role == "Source" then
                    p.circuit = p.type == "Power" and Do.hostCircuit(net, h) or nil
                    table.insert(sources, p)
                end
            end
        end
    end
    -- Cong nguon tot nhat trong tam day; dien thi chon mach con du nhieu nhat.
    local function pick(sink, len, draw)
        local best, short, full
        for _, p in ipairs(sources) do
            if p.type == sink.type and p.plug == nil then
                local dist = (p.at - sink.at).Magnitude
                if p.type == "Power" and (not p.circuit or net.dead[p.circuit] or Do.room(net, p.circuit) < draw) then
                    full = true
                elseif dist > len - 0.3 then
                    short = math.min(short or math.huge, dist)
                else
                    p.score = p.type == "Power" and Do.room(net, p.circuit) - dist or -dist
                    if not best or p.score > best.score then
                        best = p
                    end
                end
            end
        end
        return best, short, full
    end
    for _, c in ipairs(cases) do
        if (Machine.Compute(c.machine)) > 0 and c.model:GetAttribute("State") == "Loose" and not c.model:GetAttribute("Rail") then
            local draw = Machine.Draw(c.machine)
            for _, sink in ipairs(Do.ports(Do.caseHost(net, c))) do
                local key = "wire" .. c.uid .. sink.name
                local word = sink.type == "Power" and "dây điện" or "dây mạng"
                if sink.role == "Sink" and (sink.type == "Power" or sink.type == "Net") then
                    local plug = sink.plug and net.plugs[sink.plug]
                    local far = plug and Do.other(plug)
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
                            if w.type == sink.type then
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
                                            local id = h and sink.type == "Power" and Do.hostCircuit(net, h)
                                            if h and (kind == "Router" or id and not net.dead[id] and Do.room(net, id) >= draw)
                                                and (away:GetPivot().Position - sink.at).Magnitude <= w.len - 0.3 and ready(key) then
                                                return { key = key, type = sink.type, sink = { near, sink } }
                                            end
                                        end
                                    end
                                end
                            end
                        end
                        why = why or word .. (not found and ": không còn sợi nào trống, cần mua thêm" or short and string.format(" ngắn quá, ổ gần nhất cách %.0f stud", short)
                            or full and ": hết ổ còn đủ điện" or ": chưa cắm được, lát nữa thử lại")
                    end
                end
            end
        end
    end
    return nil, why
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
function Do.wire()
    if not ON.wire or not ready("wire") or not U.free() then
        return false
    end
    rest("wire", 6)
    local job, why = Do.wirePlan()
    if not job and (why and why ~= S.wireWhy or U.num("SiteCompute") <= 0 and ready("wireDiag")) then
        rest("wireDiag", 180)
        Do.wireDiag()
    end
    S.wireWhy = why
    if not job then
        return false
    end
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
        U.tele(port.at + flat + Vector3.new(0, 2.5, 0))
        if step("cam " .. name .. " vao " .. port.name, "Plug", uid, port.host, port.name) then
            task.wait(0.6)
            return true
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
        return not b or plugIn(b, a and a[2].at or Do.other(b[1]):GetPivot().Position, job.type == "Net" and "dau router" or "dau o dien")
    end)
    U.tele(back)
    if not fine then
        log("loi cam day: " .. tostring(done))
    end
    S.wired = (S.wired or 0) + (fine and done and 1 or 0)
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
    local cases, net, own, shop = Do.cases(), Do.net(), {}, {}
    local USE = { Gpu = true, Ram = true, Psu = true }
    for _, c in ipairs(cases) do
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
                    local new = c.on and Machine.Seat(machine, path, id)
                    if not new then
                        return
                    end
                    local gain = (Machine.Compute(new)) - (Machine.Compute(c.machine))
                    local watts = (Machine.Draw(new)) - (Machine.Draw(c.machine))
                    local sum = Machine.Summary(new)
                    -- Suc may neu du RAM va nguon: card bi chan vi thieu hai thu nay thi nang chung truoc.
                    local full = sum.Compute - (Machine.Compute(c.machine))
                    local lack = sum.RamNeedGB > sum.RamGB and "Ram" or sum.Draw > sum.PsuCapacity and "Psu" or nil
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
        local field = block.kind == "Ram" and "RamGB" or "PsuCapacity"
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
        p.money = Do.earn(now + p.gain) - base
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
            if not drop(oldUid, itemAt) then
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
-- once: bam nut. Tu dong thi mua tung card mot, va thoi mua khi lan lap gan nhat hong hoac card truoc chua lap xong.
function Do.upgrade(once)
    if not once and (not ON.upgrade or not ready("upgrade")) then
        return
    end
    rest("upgrade", 15)
    local p, why = Do.plan()
    if once then        -- in tinh trang that cua tung may de doi chieu khi card khong lap duoc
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
        if once then
            log("chua co card nao dang nang" .. (why and " (ly do ghi o tab Shop)" or ""))
        end
        return
    end
    if p.item then
        log("lap " .. p.name .. (p.old and " thay mon yeu hon" or " vao khe trong") .. string.format(": du kien +%.0f TF", p.gain) .. (p.helps and " khi co " .. p.helps or ""))
        Do.install(p)
        return
    end
    if S.waitCard or #(U.save().Economy.Orders or {}) > 0 then
        if once then
            log("card da mua chua giao toi, doi them")
        end
        return
    end
    if not once and (S.upFail or p.price > U.cash() * Cfg.upPct / 100 or p.money <= 0 or p.price / p.money > 120) then
        return
    end
    local ok, code, text = U.call("ShopIntent", "Buy", p.id, 1)
    log("mua " .. p.name .. " " .. U.money(p.price) .. ":", ok and "xong, doi giao" or U.why(code, text))
    S.waitCard = ok or nil
    rest("upgrade", 30)
end

-- Luat ban lay tu SellList cua game; hub loc them: khong ban vo may, khong ban do con trong thung,
-- khong ban card manh hon card yeu nhat dang lap, khong ban card con khe trong de lap.
local SNAP = { "Owner", "Uid", "PartId", "Kind", "State", "Running", "Machine", "Bay", "Rail", "Contains", "Open", "Flat", "On", "Intent", "Sells",
    "Cable", "End", "Port", "Mounted", "Cords", "Count", "Content", "Look", "Locked", "LockedIn" }
function Do.sellList()
    local snaps, byUid, filled, weakest = {}, {}, {}, nil
    for _, m in ipairs(U.parts()) do
        local s = {}
        for _, k in ipairs(SNAP) do
            s[k] = m:GetAttribute(k)
        end
        if s.State == "Seated" and type(s.Machine) == "string" then
            filled[s.Machine] = true
        end
        local part = s.State == "Seated" and type(s.PartId) == "string" and Machine.Part(s.PartId)
        if part and part.Kind == "Gpu" then
            weakest = math.min(weakest or math.huge, tonumber(part.Compute) or 0)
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
    local uids, total, cases = {}, 0, Do.cases()
    local function fits(id)
        for _, c in ipairs(cases) do
            if Machine.FindSocket(c.machine, id) then
                return true
            end
        end
        return false
    end
    for _, row in ipairs(rows) do
        local part = Machine.Part(row.Id)
        local strong = part.Kind == "Gpu" and (not weakest or (tonumber(part.Compute) or 0) > weakest)
        if part.Kind == Cfg.sellKind and not strong and row.Each > 0 and not (part.Kind == "Gpu" and fits(row.Id)) then
            for _, uid in ipairs(row.Ready) do
                if byUid[uid].Kind ~= "Box" and #uids < 100 then
                    table.insert(uids, uid)
                    total = total + row.Each
                end
            end
        end
    end
    return uids, total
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
    log("ban " .. Cfg.sellKind .. " roi:", ok and n .. "/" .. #uids .. " mon, +" .. U.money(got) or U.why(r, text))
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
function Do.autoJob()
    if not ON.job or not ready("job") then
        return
    end
    rest("job", 15)
    local job = Do.jobs()[1]
    if job and job.Price <= U.cash() * Cfg.jobPct / 100 and not Do.order(job) then
        rest("job", 120)
    end
end

function Do.nextHome()
    local tier = Mod.Moving.Next(U.tier())
    return tier, tier and Mod.Moving.Price(tier)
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
            if want and slot.Can and type(slot.Price) == "number" and slot.Price <= U.cash() * Cfg.santaPct / 100 then
                local done, code, words = U.call("SantaIntent", "Buy", view.Visit, slot.Index, slot.Key, slot.Price)
                log("mua cua Santa: " .. tostring(slot.Name) .. " " .. U.money(slot.Price) .. ":", done and "xong" or U.why(code, words))
                task.wait(0.6)
            end
        end
    end
    U.tele(back)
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

-- Moi viec co the di chuyen nhan vat nam chung MOT vong, de hai viec khong giat nhau. Moi viec loi rieng.
every("viec", 0.5, function()
    if S.wantUp then        -- nut "Lap card": chay trong vong nay de khong giat nhau voi viec khac
        S.wantUp = nil
        Do.upgrade(true)
    end
    if not ON.farm then
        S.status = "chờ bật FARM"
        return
    end
    S.status = Work.inside() and "trong xưởng Santa" or "đang theo dõi"
    for _, name in ipairs({ "glitch", "breakers", "wire", "power", "train", "deals", "upgrade", "boxes", "autoJob", "santa" }) do
        local ok, err = pcall(Do[name])
        if not ok and S["err" .. name] ~= tostring(err) then
            S["err" .. name] = tostring(err)
            log("loi " .. name .. ": " .. tostring(err))
        end
    end
    if ON.sell and ready("sell") then
        rest("sell", 60)
        Do.sell()
    end
    Work.run()
end)
every("qua", 5, Do.rewards)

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
    if ON.farm then
        local tr = U.train()
        local v = Work.view()
        print(string.format("[BuildAnAI] SO LIEU tien=%.0f thu=%.0f/p dien=%.0f/p gen=%s diem=%s hl=%s compute=%.1f nha=%s hopdong=%d sua=%d cheer=%.0f(%.0f/p) xuong=%s | %s",
            U.cash(), U.num("IncomePerMin"), U.num("BillPerMin"), tostring(tr.Gen), tostring(tr.Grade),
            tr.Run.Active and string.format("%.0f%%", 100 * tr.Run.Done / math.max(tr.Run.Size, 1e-9)) or "-", U.num("SiteCompute"), U.tier(), S.deals, S.fixed,
            v and v.Cheer or 0, v and v.Rate or 0, Mod.WorkCtl and Mod.WorkCtl.State() or "-", S.status))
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
local function button(box, text, fn, double, tip)
    regain()
    local busy = false      -- bam lien tay khong duoc chay hai ban cung luc (log 29/12: moi code gui hai lan)
    box:AddButton({ Text = text, DoubleClick = double == true, Tooltip = tip, Func = function()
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
    toggle(g, "BAIFarm", "BẬT FARM", "farm", "Huấn luyện, sửa sự cố, bật máy, làm hợp đồng, xưởng Santa.")
    toggle(g, "BAIWork", "Xưởng Santa", "work", "Cần bật FARM. Hub tự vào xưởng nâng máy rồi về.")
    toggle(g, "BAIRewards", "Tự nhận quà miễn phí", "rewards", "Thùng quà hằng ngày và Frost Pass. Chạy cả khi FARM tắt.")

    local n = tabs.home:AddRightGroupbox("Công ty của bạn", "coins")
    label(n, "money")
    label(n, "count")
    label(n, "advice")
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
    local g = tabs.farm:AddLeftGroupbox("Huấn luyện AI", "brain")
    toggle(g, "BAITrain", "Tự huấn luyện đời mới", "train", "Xong đời này thì bắt đầu đời kế tiếp.")
    toggle(g, "BAIGlitch", "Tự sửa sự cố lúc thi", "glitch", "Bật lại cầu dao. Dây lỏng thì hub thử cắm lại, không được thì đưa bạn tới nơi.")
    local p = tabs.farm:AddLeftGroupbox("Điện và máy", "zap")
    label(p, "wire")
    toggle(p, "BAIWire", "Tự cắm dây điện, dây mạng", "wire", "Cắm máy đang hở dây vào ổ điện và router trong tầm dây.")
    toggle(p, "BAIPower", "Tự bật máy đang tắt", "power", "Máy bạn cố ý tắt cũng bị bật lại.")
    toggle(p, "BAIBreaker", "Tự bật lại cầu dao nhảy", "breaker", "Nhảy 3 lần thì thôi, vì mạch đang quá tải.")
    local d = tabs.farm:AddRightGroupbox("Hợp đồng", "mail")
    toggle(d, "BAITake", "Tự nhận tiền khi xong", "dealTake")
    toggle(d, "BAISign", "Tự ký hợp đồng", "dealSign", "Chỉ ký khi lời hơn để máy phục vụ khách.")
    dropdown(d, "BAILen", "Loại hợp đồng", "dealLen", { { "Tự chọn (lời nhất)", "auto" }, { "Ngắn, 15 phút", "Quick" },
        { "Vừa, 1 giờ", "Standard" }, { "Dài, 4 giờ", "Long" } })
    toggle(d, "BAISkip", "Bỏ thư không đủ điểm", "dealSkip", "Game gửi thư mới sau 5 phút.")
    local b = tabs.farm:AddRightGroupbox("Thùng hàng", "package")
    toggle(b, "BAIOpen", "Tự mở thùng", "openBox", "Đồ trong thùng sẽ nằm ra sàn.")
    toggle(b, "BAIFlat", "Tự gấp thùng rỗng", "flat")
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

    local s = tabs.shop:AddLeftGroupbox("Bán linh kiện rời", "scale")
    local KINDS = { { "Card đồ họa", "Gpu" }, { "CPU", "Cpu" }, { "Tản nhiệt CPU", "Cooler" }, { "Bo mạch", "Motherboard" }, { "RAM", "Ram" },
        { "Ổ cứng", "Storage" }, { "Nguồn", "Psu" }, { "Quạt", "Fan" } }
    dropdown(s, "BAISellKind", "Loại", "sellKind", KINDS)
    label(s, "sell")
    button(s, "Bán hết loại này (bấm 2 lần)", function()
        if not Do.sell() then
            log("khong co mon nao ban duoc")
        end
    end, true, "Chỉ bán món nằm rời ngoài thùng. Không bán món đã khóa, vỏ máy, hay card mạnh hơn card đang lắp.")
    toggle(s, "BAISell", "Tự bán mỗi phút", "sell", "CẨN THẬN: bán là mất đồ. Chỉ bán loại đang chọn ở trên.")

    local u = tabs.shop:AddRightGroupbox("Nâng máy (thử nghiệm)", "cpu")
    label(u, "up")
    button(u, "Lắp hoặc mua món tốt nhất (bấm 2 lần)", function() S.wantUp = true end, true,
        "Card, RAM hoặc nguồn. Có sẵn trong nhà thì lắp, không có thì mua, giao tới rồi bấm lần nữa để lắp.")
    toggle(u, "BAIUp", "Tự nâng máy", "upgrade", "Cần bật FARM. Mua card, RAM, nguồn từng món một; lắp hỏng thì ngừng mua.")
    slider(u, "BAIUpPct", "Chi tối đa mỗi món", "upPct", 5, 100, "% số tiền")

    local c = tabs.shop:AddRightGroupbox("Thợ điện", "plug")
    label(c, "job")
    button(c, "Gọi thợ làm việc kế tiếp (bấm 2 lần)", function()
        local job = Do.jobs()[1]
        if job then
            Do.order(job)
        else
            log("khong con viec nao de goi tho")
        end
    end, true)
    toggle(c, "BAIJob", "Tự gọi thợ", "job", "Làm lần lượt từ việc rẻ nhất.")
    slider(c, "BAIJobPct", "Chi tối đa", "jobPct", 5, 100, "% số tiền")
    local h = tabs.shop:AddRightGroupbox("Chuyển nhà", "home")
    label(h, "house")
    button(h, "Chuyển lên nhà kế tiếp (bấm 2 lần)", function()
        local tier = Do.nextHome()
        if not tier then
            log("dang o nha lon nhat tren pho nay")
            return
        end
        local can, code, text = Mod.Moving.CanBuy(tier, { Loaded = true, HasTemplate = true, Tier = U.tier(), Cash = U.cash(),
            RunPhase = U.attr("TrainPhase"), ContractorJob = U.attr("ContractorJob") })
        if can then
            can, code, text = U.call("PremisesIntent", "Buy", tier)
        end
        log("chuyen nha " .. tier .. ":", can and "xong" or U.why(code, text))
    end, true, "Chuyển xong mọi dây bị rút ra, bạn phải tự cắm lại.")
end)

section("Su kien", function()
    local w = tabs.event:AddLeftGroupbox("Xưởng Santa", "snowflake")
    label(w, "work2")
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
    button(g, "Nhập mọi code trong game", function()
        for code, def in pairs(Mod.Codes.Definitions) do
            if def.Enabled then
                local ok, r = U.call("RedeemCodeRF", code)
                log("code " .. code .. ":", ok and "xong" or type(r) == "table" and tostring(r.Message or r.Text or r.Code or "khong dung duoc") or tostring(r))
                task.wait(1.5)
            end
        end
    end, false, "Có 7 code. Code tăng tốc chỉ chạy 10-15 phút, nên nhập lúc đang chơi.")
    local m = tabs.misc:AddRightGroupbox("Khác", "settings")
    toggle(m, "BAIAfk", "Chống AFK", "antiAfk")
    regain()
    m:AddLabel("Ẩn / hiện menu: Ctrl phải")
    m:AddButton({ Text = "Tắt hub", Func = function() HUB.unload() end })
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
            tr.Run.Paused and "tạm dừng" or left and "còn " .. U.clock(left) or PHASE[U.attr("TrainPhase")] or "chờ máy")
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
        local uids, total = Do.sellList()
        S.sellText = #uids == 0 and paint("dim", "Không có món nào nằm rời") or string.format("%d món, được %s", #uids, paint("money", "$" .. U.money(total)))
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
    text.wire = S.wireWhy and paint("bad", S.wireWhy) or paint("dim", "Dây: chưa thấy máy nào hở dây  •  đã cắm " .. (S.wired or 0) .. " sợi")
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
task.defer(function() genv[READY_KEY] = true end)

regain()
pcall(function()
    Library:Notify({ Title = "ZoneHub", Description = GAME_TITLE .. " đã tải xong! Gạt BẬT FARM để bắt đầu.", Time = 6 })
end)
