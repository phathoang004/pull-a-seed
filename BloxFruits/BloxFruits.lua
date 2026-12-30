--[[
    BloxFruits.lua -- hub Blox Fruits. Bat len la farm Sea 1: nhan quest theo level, gom quai thanh mot chum
    roi danh. targetSea = 2 hoac 3 thi du level tu lam nhiem vu mo sea (che do kaitun).

    Doc BLOXFRUITS_NOTES.md va CLAUDE.md truoc khi sua. Hang so lay tu game deu ghi file:dong.

    MUC XAC MINH (sua khi co log moi):
      Da do trong game : nhan quest, bay, danh quai thuong o Prison + Colosseum, Lv 190-296
                         (ban 1.0, log Volt 27/12/2026: 46/46 StartQuest = 0, xem NOTES muc 7).
                         Ban 2.0 vao Underwater City duoc nhung ket o do va hong nua menu.
                         BAN 2.1 DEN 2.6 CHUA CHAY TRONG GAME LAN NAO.
      Doc tu dump      : mo Sea 2 / Sea 3, cong dich chuyen, nut Home, code, Buso, trai ac quy, nhip danh
      Chua xac minh    : gom quai, bao trung ca bay (hub tu do roi ghi ra log), NOTES muc 6

    Hub KHONG vuot anti-cheat: khong hook, khong gia token, khong chan bao cao. Xem CLAUDE.md D6.

    Viet bang Lua thuan (khong continue, khong +=, khong khai bao kieu) de tools/mock_test.lua
    chay duoc chinh file nay ngoai game. Giu nguyen dieu do khi sua.
]]

local VERSION = "2.8"
local GAME_KEY, GAME_TITLE = "BF", "Blox Fruits"
local SG_KEY, READY_KEY = "__ZH_BF_SG", "ZH_BF_CONFIG_READY"

---------------------------------------------------------------------
-- 0. GENERATION GUARD -- chiu duoc inject lai nhieu lan
---------------------------------------------------------------------
local genv = (typeof(getgenv) == "function") and getgenv() or _G
genv.BFH = genv.BFH or {}
local HUB = genv.BFH
genv[READY_KEY] = false

if HUB.unload then
    pcall(HUB.unload)
    HUB.unload = nil
end
-- Cua so cua ban 2.0: menu loi giua chung nen ban do khong tu go duoc. Nhan ra no nho toggle BFKaitun.
do
    local old = genv.Library
    if type(old) == "table" and type(old.Toggles) == "table" and old.Toggles.BFKaitun then
        pcall(function() old:Unload() end)
    end
end

HUB.generation = (HUB.generation or 0) + 1
local GEN = HUB.generation

local function alive()
    return HUB.generation == GEN
end

if HUB.connections then
    for _, c in ipairs(HUB.connections) do
        pcall(function() c:Disconnect() end)
    end
end
HUB.connections = {}

local function track(conn)
    table.insert(HUB.connections, conn)
    return conn
end

---------------------------------------------------------------------
-- 1. CONFIG -- ghi de bang getgenv().BloxFruitsConfig = { tweenSpeed = 200 }
---------------------------------------------------------------------
local defaultConfig = {
    ------------------------------------------------------------ KAITUN
    -- Nap xong la chay luon: nguoi dung yeu cau "bat script len la tu lam moi thu".
    autoStart = true,

    -- Sea dich: toi noi roi thi o lai farm. 1 = chi o Sea 1, theo yeu cau nguoi dung ngay 27/12/2026. Dat 2
    -- hoac 3 thi du level hub tu lam nhiem vu mo sea.
    targetSea = 1,

    -- Viec kaitun tu lam. Dat false de tat rieng tung viec.
    kaitun = {
        farm = true,     -- nhan quest theo level + danh quai
        unlock = true,   -- chuoi nhiem vu mo Sea 2 va Sea 3
        buso = true,     -- bat Buso khi da hoc ma dang tat
        buyBuso = true,  -- mua Buso 25.000 Beli (DialoguesList_NPCs_HakiTeacher.lua:60)
        buyStyle = true, -- mua Dark Step 150.000 / Water Kung-fu 750.000 Beli: sat thuong goc moi don
                         -- 14.0 va 18.1, vo Combat ban dau chi 9 (WeaponData.lua:32-76, 161-366)
        stats = true,    -- cong diem: statKey truoc, day thi sang statKey2
        codes = true,    -- nhap code 2x EXP, tung cai mot
        team = true,     -- chon team khi vua vao server
        antiAfk = true,
        fruit = true,    -- nhat trai ac quy roi tren dat roi cat vao kho, khong bao gio an
        bonesTrade = true, -- chi khi farmPlace = "bones": doi xuong lay mon ngau nhien o Death King
        ken = true,      -- bat Instinct (ne don) khi da hoc
        raid = false,    -- ton 100.000 Beli moi 2 gio, va nut bat dau chua xac minh: de nguoi dung tu bat
        bosses = true,   -- di danh moi boss dang song, thap hon minh it nhat 50 level: boss roi kiem va phu kien
        items = true,    -- lam cac chuoi lay do: Saber, chia khoa Rengoku, duoc Tushita, Citizen, toc V2
        shop = true,     -- mua mot lan Geppo, Soru, phu kien, Instinct, kiem huyen thoai, mau Haki khi du gap doi gia
        rejoin = true,   -- rot mang thi vao lai va farm tiep; bi game duoi thi khong
        ability = true,  -- bat chieu toc (phim T) va bien hinh toc V4 khi day nang luong
        elite = true,    -- Sea 3: nhan nhiem vu Elite Hunter roi ha Deandre / Diablo / Urban (DialoguesList.lua:5043-5092)
    },

    -- "auto" = quest nhieu Exp moi giay nhat. "bones" = chi quest Haunted (Sea 3, Lv 1975+, Quests.lua:37-38) de kiem
    -- xuong; "cake" = quest CakeQuest (Lv 2200+) va goi Cake Prince; "chest" = nhat ruong, het ruong thi farm quest.
    -- Chua du level hoac o sea khac thi tu ve auto.
    farmPlace = "auto",
    -- "level" = nhan quest co LevelReq cao nhat ma level hien tai nhan duoc (nguoi dung yeu cau 30/12/2026, CLAUDE.md D8).
    -- "exp" = quest nhieu Exp moi giay nhat theo so do, co the la quest thap hon level.
    questMode = "level",
    -- Luyen level la viec chinh: xong ngan nay quest moi mo mot luot viec phu (Elite, lay do, boss, trai roi) dai sideSec
    -- giay. 0 = viec phu luc nao cung chen duoc. Log that ban 2.6: vua bat len la di hoi Elite, chua nhan quest level nao.
    questsPerSide = 5,
    sideSec = 300,

    -- Chip raid: Flame, Ice, Quake, Light, Dark, Spider, Magma, Buddha, Sand (100.000 Beli), Phoenix, Dough (1.000 Fragment).
    raidChip = "Flame",
    -- Xong raid thi mua chieu thuc tinh cho trai dang dung neu du Fragment.
    raidAwaken = true,

    -- Cap de mo sea ke tiep: 700 (DialoguesList.lua:657), 1500 (DialoguesList.lua:970).
    sea2Level = 700,
    sea3Level = 1500,

    -- Boss chua thay thi van farm, cu ngan nay giay moi bay toi tan noi xem mot lan.
    -- Can vi "marker = boss dang song" moi la suy luan (NOTES muc 5).
    bossVisitSec = 300,

    -- Trevor doi mot trai dat tien roi moi mo phong Don Swan. Trai dua roi la MAT.
    -- 1 trieu: theo Alphr (nguon web, chua do). 2.5 trieu: chan khong cho dua nham trai quy.
    trevorMinFruit = 1000000,
    trevorMaxFruit = 2500000,
    -- Khong bao gio dua. Buddha: M1 trung 10 muc tieu thay vi 1 (CombatUtil.lua:745-757),
    -- la trai huu ich nhat cho viec farm.
    trevorKeep = { ["Buddha-Buddha"] = true, ["Portal-Portal"] = true },
    -- Trong kho khong co trai hop le thi mua trai ngau nhien bang Beli (2 gio mot lan).
    trevorRoll = true,

    -- Code 2x EXP tu cac danh sach thang 12/2026. CHUA THU trong game: code chet thi server
    -- tra ve chuoi loi va hub bo qua. Khong de code reset stat vao day.
    expCodes = {
        "EASTEREXP", "SUB2GAMERROBOT_EXP1", "TheGreatAce", "Sub2OfficialNoobie", "Axiore",
        "Bluxxy", "JCWK", "MagicBUS", "KittGaming", "Enyu_is_Pro", "Sub2CaptainMaui",
    },

    -- Doi sea la doi PlaceId: script dang chay mat theo. Hub nho executor chay lai file nay
    -- (duong dan tinh tu thu muc workspace cua executor).
    reloadFile = "BloxFruitsHub/BloxFruits.lua",
    -- Chay hub bang link thi dien doan ma nap vao day, se dung thay cho reloadFile.
    loader = "",

    ------------------------------------------------------------ DI CHUYEN
    -- Studs/giay. 250 da chay 16 phut o Prison khong thay loi. Bi server keo lai thi hub
    -- tu giam (Nav.onPulled).
    tweenSpeed = 250,
    -- Do cao dung tren dau quai khi danh. 8 da do la danh trung. Bi danh dau thi hub tu len cao them, toi da
    -- hitRange - 4, va tu xuong lai neu cao qua ma don khong an (Fight.height).
    farmHeight = 8,
    -- Bay xa thi len cao truoc de khong cham nham cong dich chuyen, dung nham nguoi choi khac.
    cruiseHeight = 150,
    cruiseMinDist = 500,

    ------------------------------------------------------------ DANH
    -- Loai vu khi trang bi khi danh (Tool.ToolTip, WeaponToolShared.lua:914-917).
    weaponType = "Melee",
    -- Chi tu thay vo khi vo moi manh hon it nhat ngan nay lan. Vo moi bat dau lai mastery, ma
    -- mastery cong diem vao stat (Melee_useMasteryBoost.lua:33), nen hon it thi khong dang.
    styleGain = 1.2,
    -- 0 = lay nhip that tu animation cua game (CombatController.lua:988-1003). Dat so > 0 de ep
    -- tay; nho hon nhip that la danh nhanh hon muc client goc lam duoc.
    attackInterval = 0,
    -- Hai so du phong khi khong doc duoc animation.
    attackAnimLen = 0.5,
    comboMax = 4,
    -- Client goc khong bao gio bao trung truoc 0.13s ke tu luc vung (CombatUtil.lua:1074).
    hitDelay = 0.15,
    -- Xa hon ngan nay thi khong danh. Dung cach quai 8 studs nen 20 la du.
    hitRange = 20,
    -- 0 = hoi game (CanCharacterMeleeAoe: 1, hoac 10 khi dang bien hinh Buddha), cong them ca bay khi
    -- gatherHitAll. Dat so > 0 de ep tay.
    maxTargets = 0,

    ------------------------------------------------------------ GOM QUAI (CLAUDE.md D4)
    -- Keo cac con cung loai ve sat con dang danh. Nguoi dung yeu cau. Chi dong toi con ma may minh dang
    -- tinh vat ly (isnetworkowner); con server giu thi de yen.
    gather = true,
    -- Gom thanh mot chum xong moi danh, cho toi da gatherWait giay. Khong cham hon danh ngay: con cuoi van
    -- chet cung luc, chi khac la khong con nao chet le truoc.
    gatherFirst = true,
    gatherWait = 2,
    -- Con o xa hon ngan nay studs thi khong keo.
    gatherRange = 200,
    -- So con toi da mot chum, ke ca con dang danh. Quest o Sea 1 can 5-9 con. Game cho 10 khi co Buddha.
    gatherMax = 8,
    -- Studs/giay luc keo: keo deu, khong dich chuyen tuc thoi.
    gatherSpeed = 120,
    -- Mot don bao trung nhieu con. Client goc chi lam vay khi co Buddha, nen day la phan DE BI SOI NHAT.
    -- Hub tu do xem con phu co mat mau khong; server khong tinh thi thoi (Fight.judge).
    gatherHitAll = true,
    -- Dan xen: mot don trung chung nay con, don sau chi mot con, cu the lap lai. Nguoi dung yeu cau (CLAUDE.md D19).
    packHit = 3,

    -- Mau duoi 30% thi bay len cao cho hoi toi 70%.
    hpRetreat = 0.3,
    hpResume = 0.7,
    retreatHeight = 70,
    -- Danh mot con qua lau thi bo qua, tranh ket.
    mobTimeout = 90,
    bossEvery = 600,         -- san boss (kaitun.bosses): moi lan mot con, cach nhau it nhat bay nhieu giay, con lai la farm
    bossTimeout = 600,

    ------------------------------------------------------------ QUEST
    -- Quest boss: boss co the chua song va lam auto dung cho (CLAUDE.md D5).
    skipBossQuest = true,
    -- true = khong bao gio di tau ngam toi Submerged (quest Lv 2600+), o lai farm Tiki.
    skipSubmerged = false,
    -- Uoc luong ban dau cho moi con va moi vong. Khop voi so da do: 8 con * 5s + 8s = 48s.
    -- Hub tu thay bang so do duoc sau vai quest.
    questKillSec = 5,
    questOverheadSec = 8,
    -- Moi con con thieu (chua song lai) thi phai dung cho them ngan nay giay. So khoi dau la uoc luong, hub do
    -- lai sau tung quest. Nho no ma giet het bay nay thi chuyen sang quest kia cua cung NPC trong luc cho.
    questWaitSec = 1.5,
    -- Khong thay con quai nao trong ngan nay giay thi bo quest, chon cai khac.
    emptyTimeout = 60,
    -- Dang chay ma ngan nay giay khong co Exp, khong con nao mat mau: ghi chan doan ra log roi lam lai
    -- tu dau. Ban 1.0 dung hinh 70 phut, ban 2.0 dung 5 phut, ca hai lan hub khong tu biet.
    stallSec = 150,

    ------------------------------------------------------------ STAT + TEAM
    statKey = "Melee",
    -- Khi stat chinh da bang LevelCap (StatRow.lua:47) thi do sang stat nay.
    statKey2 = "Defense",
    -- Don het vao Melee thi len level nhanh nhat nhung mong mau. Moi lan CHET, ngan nay diem ke
    -- tiep vao statKey2 truoc: khong chet thi khong mat diem nao. 0 = tat.
    defPerDeath = 15,
    statAmount = 1,
    team = "Pirates",
}

local Cfg = {}
for k, v in pairs(defaultConfig) do Cfg[k] = v end
for k, v in pairs(genv.BloxFruitsConfig or {}) do
    local d = defaultConfig[k]
    if type(d) == "table" and type(v) == "table" and #d == 0 then
        for k2, v2 in pairs(v) do d[k2] = v2 end   -- bang co ten khoa: gop tung khoa
    elseif d ~= nil and type(d) == type(v) then
        Cfg[k] = v                                 -- gia tri don hoac danh sach: thay han
    end
end

---------------------------------------------------------------------
-- 2. SERVICES + TRANG THAI + TIEN ICH
---------------------------------------------------------------------
if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local VirtualUser = game:GetService("VirtualUser")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

while alive() and not Players.LocalPlayer do task.wait(0.2) end
local LP = Players.LocalPlayer
local bootAt = os.clock()

local ON = {}      -- toggle: ON.kaitun, ON.farm, ON.attack, ...
local S = {        -- trang thai de hien len UI va chan doan
    status = "dang nap",
    step = "-",
    phase = "cho",     -- bay / gom / danh / nghi (hoi mau) / cho (quai song lai): de biet thoi gian mat vao dau
    quest = nil,
    target = nil,
    hitPath = "?",
    swingInfo = "?",
    kills = 0,
    quests = 0,
    deaths = 0,
    events = {},
    herd = "chua gom",
    goodAt = os.clock(),   -- lan cuoi co tien trien: them Exp hoac co con mat mau (Cfg.stallSec)
}

-- Moi nhom ham la mot bang: Luau gioi han 200 local moi scope.
local U, R, Quest, Nav, Fight, Farm, Herd = {}, {}, {}, {}, {}, {}, {}
local Boss, Npc, Map, Fruit, Shop, Kai, Reload, Elite, Raid, Cake, Chest, Item, Fish = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
Farm.clock = {}    -- giay da mat cho tung S.phase; Heartbeat (muc 5) ghi vao day

local function log(...)
    local parts = table.pack(...)
    for i = 1, parts.n do parts[i] = tostring(parts[i]) end
    local line = table.concat(parts, " ", 1, parts.n)
    print("[BloxFruits] " .. line)
    table.insert(S.events, os.date("%H:%M:%S") .. " " .. line)
    while #S.events > 7 do table.remove(S.events, 1) end
end

-- Viec `key` co dang bat khong: bat tay, hoac kaitun dang lo.
local function on(key)
    if ON[key] then return true end
    return ON.kaitun == true and Cfg.kaitun[key] == true
end

-- S.reset: bo canh dung hinh (Kai.watch) dang doi moi vong cho thoat ra de lam lai tu dau.
function U.running()
    return alive() and not S.reset and (ON.kaitun or ON.farm or ON.unlock or ON.boss or Shop.want ~= nil)
end

-- Goi ham cua game tren luong nao thi luong do mat quyen dung UI. Ban 2.0 goi findCurrentMap() roi
-- Obsidian bao "cannot access 'Instance' (lacking capability Plugin)", nua menu sau khong dung duoc (log
-- 27/12/2026 22:37:12). Vi vay ham cua game ma UI can thi chay o luong rieng (U.apart), va truoc khi dung
-- toi UI thi lay lai quyen executor da cap luc dau (U.regain).
local okIdent, IDENT = pcall(function() return getthreadidentity() end)

function U.regain()
    if okIdent and IDENT then pcall(function() setthreadidentity(IDENT) end) end
end

function U.apart(fn, ...)
    local args, res = table.pack(...), nil
    task.spawn(function() res = table.pack(pcall(fn, table.unpack(args, 1, args.n))) end)
    local t0 = os.clock()
    while not res and os.clock() - t0 < 10 do task.wait() end
    U.regain()
    if res and res[1] then return table.unpack(res, 2, res.n) end
    return nil
end

function U.hrp()
    local ch = LP.Character
    return ch and ch:FindFirstChild("HumanoidRootPart")
end

function U.humanoid()
    local ch = LP.Character
    return ch and ch:FindFirstChildOfClass("Humanoid")
end

function U.pos()
    local root = U.hrp()
    return root and root.Position or nil
end

function U.posOf(inst)
    if not inst then return nil end
    if inst:IsA("BasePart") then return inst.Position end
    if inst:IsA("Attachment") then return inst.WorldPosition end
    local root = inst:FindFirstChild("HumanoidRootPart")
    if root and root:IsA("BasePart") then return root.Position end
    local ok, cf = pcall(function() return inst:GetPivot() end)
    return ok and cf.Position or nil
end

function U.path(root, ...)
    local cur = root
    for _, name in ipairs({ ... }) do
        if not cur then return nil end
        cur = cur:FindFirstChild(name)
    end
    return cur
end

function U.data(name)
    local v = U.path(LP, "Data", name)
    return v and v.Value or nil
end

function U.level()
    return U.data("Level") or 0
end

-- "Bandit [Lv. 5]" -> "Bandit". Khong khop "Pirate" voi "Pirate Millionaire".
function U.sameMob(name, mob)
    return name == mob or (name:match("^(.-)%s*%[") or name) == mob
end

function U.mobAlive(mob)
    if not mob or not mob.Parent then return false end
    local h = mob:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.Health > 0
end

function U.tools()
    local out = {}
    local function scan(box)
        if not box then return end
        for _, t in ipairs(box:GetChildren()) do
            if t:IsA("Tool") then table.insert(out, t) end
        end
    end
    scan(LP.Character)
    scan(LP:FindFirstChild("Backpack"))
    return out
end

-- Cam mot tool len tay (Key, trai ac quy). Tra ve true khi da o trong nhan vat.
function U.hold(tool)
    local hum = U.humanoid()
    if not tool or not hum then return false end
    if tool.Parent ~= LP.Character then
        pcall(function() hum:EquipTool(tool) end)
        task.wait(0.4)
    end
    return tool.Parent == LP.Character
end

-- Tong Exp tu level 1 toi (level, exp). EXPFunction.lua:2-7.
local expSum = { 0 }
function U.expTotal(level, exp)
    for i = #expSum + 1, level do
        expSum[i] = expSum[i - 1] + math.ceil(2 * (i - 1) ^ 2.3 + 30) + 54
    end
    return (expSum[math.max(1, level)] or 0) + (exp or 0)
end

-- Client goc chan doi sea khi dang danh nhau (ServerBrowser_LocalScript.lua:483-486). up: len cao bao nhieu
-- de quai khong danh toi trong luc cho.
function U.leaveCombat(sec, up)
    local t0 = os.clock()
    local me = U.pos()
    while alive() and os.clock() - t0 < sec do
        local ch = LP.Character
        if ch and not ch:GetAttribute("InCombat") then return true end
        if me then Nav.hold(me + Vector3.new(0, up or 150, 0)) end
        S.status = "cho het trang thai InCombat"
        task.wait(0.5)
    end
    return false
end

---------------------------------------------------------------------
-- 3. REMOTE + MODULE GAME
---------------------------------------------------------------------
local Remotes = RS:WaitForChild("Remotes", 60)

-- InvokeServer treo mai neu server khong tra loi (hay gap luc dang doi server), nen co han gio.
function R.invoke(remote, timeout, ...)
    if not remote then return nil end
    local args, res = table.pack(...), nil
    task.spawn(function()
        res = table.pack(pcall(function()
            return remote:InvokeServer(table.unpack(args, 1, args.n))
        end))
    end)
    local t0 = os.clock()
    while not res and os.clock() - t0 < timeout do task.wait() end
    if not res then
        log("remote khong tra loi:", remote.Name, args[1])
        return nil
    end
    if not res[1] then
        log("remote loi:", remote.Name, args[1], res[2])
        return nil
    end
    return table.unpack(res, 2, res.n)
end

function R.commF(...)
    return R.invoke(Remotes and Remotes:FindFirstChild("CommF_"), 20, ...)
end

-- Modules.Net dat ten "RE/..." cho RemoteEvent, "RF/..." cho RemoteFunction (Modules_Net.lua:235).
function R.net(name)
    local net = U.path(RS, "Modules", "Net")
    return net and net:FindFirstChild(name)
end

function R.req(...)
    local inst = U.path(RS, ...)
    if not inst then return nil end
    local ok, m = pcall(require, inst)
    return ok and m or nil
end

-- Vua vao server thi doi game nap xong roi moi require module cua no.
do
    local t0 = os.clock()
    while alive() and not U.data("Level") and os.clock() - t0 < 120 do task.wait(0.5) end
    t0 = os.clock()
    -- TeamSelectReady: TeamSelect.lua:397
    while alive() and not LP.Character and not LP:GetAttribute("TeamSelectReady")
        and os.clock() - t0 < 40 do
        task.wait(0.5)
    end
end
if not alive() then return end

local Quests = R.req("Quests")
R.Global = R.req("Global")
R.GuideModule = R.req("GuideModule")
R.GuideData = R.req("GuideModule", "GuideData")
R.TeleportQuests = R.req("GuideModule", "TeleportQuests")
R.CombatUtil = R.req("Modules", "CombatUtil")
R.FruitM1Speed = R.req("Modules", "FruitM1Speed")
R.Realm = R.req("Util", "Realm")
R.MapDef = R.req("Definitions", "Map")

-- Ham cua game cho server tra loi (Util_Realm.lua:66-91) nen chay o luong rieng, khong chan hub.
task.spawn(function()
    for _ = 1, 20 do
        local ok, s = pcall(function() return R.Realm.getCurrentSeaAsync() end)
        R.seaCache = ok and type(s) == "string" and tonumber(s:match("%d")) or nil
        if R.seaCache or not alive() then return end
        task.wait(5)
    end
end)

-- Sea hien tai: 1 / 2 / 3, nil neu chua biet.
function R.sea()
    if R.seaCache or type(Quests) ~= "table" then return R.seaCache end
    -- Du phong: NPC nhiem vu trong map thuoc khoang level nao thi la sea do.
    for _, e in ipairs(Quest.npcs()) do
        local q = Quests[e.InternalQuestName]
        local lv = q and q[1] and q[1].LevelReq
        if lv then return (lv >= 1500 and 3) or (lv >= 700 and 2) or 1 end
    end
    return nil
end

---------------------------------------------------------------------
-- 4. QUEST (NOTES muc 2)
---------------------------------------------------------------------
Quest.timing = {}                       -- key -> { secs, level }: do duoc trong game
Quest.blocked = {}                      -- key -> thoi diem duoc thu lai
Quest.fails = {}
Quest.strikes = {}                      -- key -> so lan da bi chan
Quest.killSec = Cfg.questKillSec
Quest.overhead = Cfg.questOverheadSec
Quest.waitPer = Cfg.questWaitSec
Quest.idle = 0                          -- trung binh moi vong phai dung cho quai song lai bao nhieu giay
Quest.lastKey = nil
Quest.assumed = nil                     -- quest vua nhan, dung khi khong doc duoc QuestData

local heard = { seen = false, data = nil }
do
    -- GuideData.lua:193-205: tham so 1 la questData, nil = khong co quest.
    local qu = Remotes and Remotes:FindFirstChild("QuestUpdate")
    if qu then
        track(qu.OnClientEvent:Connect(function(questData)
            heard.seen, heard.data = true, questData
        end))
    end
end

function Quest.npcs()
    local list = R.GuideModule and R.GuideModule.Data and R.GuideModule.Data.NPCList
    local out = {}
    if type(list) ~= "table" then return out end
    for _, e in pairs(list) do
        if type(e) == "table" and e.InternalQuestName and typeof(e.Position) == "Vector3" then
            table.insert(out, e)
        end
    end
    return out
end

-- Cho NPC giao quest. Quest dac biet (Bartilo) khong co trong NPCList: lay NPC cua quest khac
-- cung doi con quai do.
function Quest.npcPos(internal, mob)
    local near = nil
    for _, e in ipairs(Quest.npcs()) do
        if e.InternalQuestName == internal then return e.Position end
        for _, q in ipairs(type(Quests) == "table" and Quests[e.InternalQuestName] or {}) do
            if q.Task and q.Task[mob] then near = near or e.Position end
        end
    end
    return near
end

function Quest.raw()
    local gd = R.GuideData
    if gd and gd.Data and gd.Data.QuestData ~= nil then return gd.Data.QuestData end
    if heard.seen then return heard.data end
    return nil
end

-- Quest vua xong (hoac bi mat) trong luc dang danh: khoi danh not con thua.
function Quest.gone()
    return heard.seen and Quest.raw() == nil
end

-- true = "khong thay QuestData" dung la "khong co quest"; false = chua biet.
function Quest.reliable()
    return heard.seen or (R.GuideData ~= nil and #Quest.npcs() > 0)
end

-- Quest dang lam: { mob, need, done, internal, name, npcPos }, hoac nil.
-- Cau truc QuestData: useQuestWindow.lua:126-215.
function Quest.active()
    local d = Quest.raw()
    if d == nil then
        if Quest.reliable() then Quest.assumed = nil end
        return Quest.assumed
    end
    local info = type(d) == "table" and type(d.Info) == "table" and d.Info or nil
    if info and type(info.Task) == "table" then
        local prog = type(d.Progress) == "table" and d.Progress or {}
        local mob, need, done = nil, 0, 0
        for name, count in pairs(info.Task) do
            local n = tonumber(prog[name]) or 0
            if not mob or (done >= need and n < count) then mob, need, done = name, count, n end
        end
        if mob then
            return {
                mob = mob, need = need, done = done, name = info.Name,
                internal = d.InternalQuestName, npcPos = Quest.npcPos(d.InternalQuestName, mob),
            }
        end
    end
    return Quest.assumed or { unknown = true }
end

function Quest.block(key, sec, why)
    Quest.blocked[key] = os.clock() + sec
    log(string.format("tam bo %s trong %.0f phut: %s", key, sec / 60, tostring(why)))
end

-- So giay cho mot vong quest: (ca luc dung cho quai song lai, chi luc lam viec).
function Quest.estimate(key, count)
    local t = Quest.timing[key]
    -- So do cu hon 40 level thi bo: sat thuong da khac nhieu.
    if t and U.level() - t.level <= 40 then return t.secs, t.work end
    local work = Quest.overhead + count * Quest.killSec
    return work + Quest.idle, work
end

-- So con dang song theo ten: con da nap cong marker cua con chua nap (NOTES muc 5).
function Quest.census()
    local n = {}
    local function add(name)
        name = name:match("^(.-)%s*%[") or name
        n[name] = (n[name] or 0) + 1
    end
    local folder, spawns = workspace:FindFirstChild("Enemies"), U.path(workspace, "_WorldOrigin", "EnemySpawns")
    for _, m in ipairs(folder and folder:GetChildren() or {}) do
        if U.mobAlive(m) then add(m.Name) end
    end
    for _, s in ipairs(spawns and spawns:GetChildren() or {}) do
        if s:GetAttribute("Active") ~= false then add(s.Name) end
    end
    return n
end

-- Chon quest nhieu Exp moi giay nhat, khong phai quest level cao nhat. Vi du trong Quests.lua:
-- God's Guard (Lv 450) 607k/con con Shanda (Lv 475) chi 555k/con; Snow Trooper (1000) 2.81M/con
-- con Winter Warrior (1050) 2.67M/con.
Quest.places = { bones = { level = 1975, quest = "Haunted" }, cake = { level = 2200, quest = "CakeQuest" } }
-- Farm nguyen lieu (chi Sea 3). Ten nguyen lieu co trong dump, con quai nao roi ra la hieu biet chung, CHUA XAC MINH.
-- need = du so nay thi sang mon ke; het danh sach thi ve farm Exp. nil = farm mai.
Quest.mats = {
    god = { { "Dragon Scale", 10, { "Dragon Crew Warrior", "Dragon Crew Archer" }, 1575 },      -- cong thuc Godhuman:
        { "Fish Tail", 20, { "Fishman Raider", "Fishman Captain" }, 1775 } },                   -- LocalizationData dialogue
    cocoa = { { "Conjured Cocoa", nil, { "Cocoa Warrior", "Chocolate Bar Battler" }, 2300 } },
    scrap = { { "Scrap Metal", nil, { "Jungle Pirate" }, 1900 } },
    tusk = { { "Mini Tusk", nil, { "Mythological Pirate" }, 1850 } },
    wisp = { { "Demonic Wisp", nil, { "Demonic Soul" }, 2025 } },
}

function Quest.wanted()
    if R.sea() ~= 3 then return nil end
    for _, m in ipairs(Quest.mats[Cfg.farmPlace] or {}) do
        if U.level() >= m[4] and (not m[2] or ((Item.had or {})[m[1]] or 0) < m[2]) then
            local set = {}
            for _, mob in ipairs(m[3]) do set[mob] = true end
            return set
        end
    end
    return nil
end

function Quest.pick()
    if type(Quests) ~= "table" then return nil end
    local lvl, now, live = U.level(), os.clock(), Quest.census()
    local list, best, cur = {}, nil, nil
    local place = Quest.places[Cfg.farmPlace]
    local want = Quest.wanted()
    local only = place and lvl >= place.level and R.sea() == 3 and place.quest or nil
    for _, e in ipairs(Quest.npcs()) do
        local arr = Quests[e.InternalQuestName]
        local sub = e.InternalQuestName:sub(1, 9) == "Submerged"
        local _, dist = Nav.route(e.Position)
        -- dist vo cung: o the gioi khac ma cong dang dong. Bo qua chu khong chan quest do.
        if type(arr) == "table" and dist < math.huge and not (sub and (Cfg.skipSubmerged or Nav.world(e.Position) ~= "Submerged"))
            and (not only or e.InternalQuestName:sub(1, #only) == only) then
            for idx, q in ipairs(arr) do
                local mob, count = next(q.Task or {})
                local key = e.InternalQuestName .. "#" .. idx
                local ok = mob ~= nil and (not want or want[mob]) and type(q.LevelReq) == "number" and q.LevelReq <= lvl
                    and (Quest.blocked[key] or 0) < now
                local isBoss = count == 1
                if ok and isBoss then ok = not Cfg.skipBossQuest and Boss.find(mob) ~= nil end
                if ok then
                    -- Boss tinh nhu 7 con thuong: uoc luong, se bi thay bang so do duoc.
                    local secs, work = Quest.estimate(key, isBoss and 7 or count)
                    local c = {
                        key = key, internal = e.InternalQuestName, index = idx, name = q.Name,
                        mob = mob, need = count, levelReq = q.LevelReq, isBoss = isBoss,
                        exp = q.Reward and q.Reward.Exp or 0, secs = secs, work = work,
                        npcName = e.NPCName, npcPos = e.Position, dist = dist,
                        -- Dang o gan thi biet con nao chua song lai. O xa thi khong ro, coi nhu du.
                        missing = dist < 1200 and math.max(0, count - (live[mob] or 0)) or 0,
                    }
                    -- Doi dao ton mot chuyen bay: chia deu cho khoang 10 vong quest.
                    c.score = c.exp / (secs + dist / Cfg.tweenSpeed / 10)
                    table.insert(list, c)
                    if not best or c.score > best.score
                        or (c.score == best.score and c.dist < best.dist) then
                        best = c
                    end
                    if key == Quest.lastKey and (not cur or c.dist < cur.dist) then cur = c end
                end
            end
        end
    end
    if not best then return nil end
    if Cfg.questMode == "level" and not only and not want then
        for _, c in ipairs(list) do
            if c.levelReq > best.levelReq or (c.levelReq == best.levelReq and c.dist < best.dist) then best = c end
        end
        return best
    end
    -- Hon chua toi 3% thi dung doi cho, tranh nhay qua nhay lai giua hai quest.
    if cur and best.key ~= cur.key and best.score < cur.score * 1.03 then best = cur end
    -- Chon xong cho farm roi moi xet quai con hay het: quanh do co quest khac dang du quai thi lam no trong luc cho.
    -- Khong duoc bay sang dao khac chi vi thieu vai con: cho 4 giay re hon bay 50 giay.
    local pick, top = best, 0
    for _, c in ipairs(list) do
        if (c.npcPos - best.npcPos).Magnitude < 1200 then
            local score = c.exp / (c.work + c.missing * Quest.waitPer + c.dist / Cfg.tweenSpeed)
            if score > top then pick, top = c, score end
        end
    end
    return pick
end

function Quest.accept(q)
    S.phase, S.status = "bay", "bay toi NPC " .. tostring(q.npcName)
    local why = nil
    if Nav.go(q.npcPos + Vector3.new(0, 3, 0)) then
        local res = R.commF("StartQuest", q.internal, q.index)
        log("StartQuest(" .. q.internal .. ", " .. q.index .. ") -> " .. tostring(res))
        -- 0 = nhan, 1 = loi, 2 = da lam roi, 3 = dang co, so khac = level can
        -- (DialoguesList_Util.lua:293-325)
        if res == 0 or res == 3 then
            S.goodAt = os.clock()
            Quest.lastKey = q.key
            Quest.fails[q.key] = 0
            Quest.assumed = {
                mob = q.mob, need = q.need, done = 0, name = q.name,
                internal = q.internal, npcPos = q.npcPos,
            }
            local t0 = os.clock()
            while alive() and Quest.reliable() and Quest.raw() == nil and os.clock() - t0 < 2 do
                task.wait(0.1)
            end
            if res == 3 and Quest.reliable() and Quest.raw() == nil then
                Quest.abandon("server bao dang co quest ma client khong thay quest nao")
                return false
            end
            return true
        end
        if res == 2 then
            Quest.block(q.key, 86400, "quest lam mot lan, da xong")
            return false
        end
        why = "StartQuest = " .. tostring(res)
    end
    if not U.running() then return false end
    -- Cong khong mo la loi cua cong, khong phai cua quest. Ban 2.0 chan ca 31 quest vi cong ra khoi
    -- Underwater City khong mo, roi khong con quest nao de lam (log 27/12/2026 22:37:49).
    local me = U.pos()
    if not why and me and Nav.world(me) ~= Nav.world(q.npcPos) then
        Nav.escape()             -- o duoi bien ma cong ra hong hai lan thi bam nut Home, khong o lai farm quest thap mai
        return false
    end
    -- Dao chua mo khoa (vd Upper Skylands) se bi tu choi mai: moi lan chan lau hon.
    Quest.fails[q.key] = (Quest.fails[q.key] or 0) + 1
    if not why then
        Quest.blockArea(q)
    elseif Quest.fails[q.key] >= 2 then
        Quest.fails[q.key] = 0
        Quest.strikes[q.key] = (Quest.strikes[q.key] or 0) + 1
        Quest.block(q.key, 600 * Quest.strikes[q.key], why)
    end
    task.wait(2)
    return false
end

-- Khong bay toi duoc NPC: ca khu do khong vao duoc, khoi thu tung quest cua tung NPC canh nhau.
function Quest.blockArea(q)
    local n = 0
    for _, e in ipairs(Quest.npcs()) do
        if (e.Position - q.npcPos).Magnitude < 3000 then
            for idx in ipairs(Quests[e.InternalQuestName] or {}) do
                local key = e.InternalQuestName .. "#" .. idx
                Quest.strikes[key], n = (Quest.strikes[key] or 0) + 1, n + 1
                Quest.blocked[key] = os.clock() + 900 * Quest.strikes[key]
            end
        end
    end
    log(string.format("khong bay toi duoc %s: tam bo %d quest quanh do trong %d phut",
        tostring(q.npcName), n, 15 * (Quest.strikes[q.key] or 1)))
end

-- Het quest de lam vi cai nao cung dang bi tam bo: mo lai het, tru quest chi lam mot lan. Tra ve so quest.
function Quest.unblock()
    local n, now = 0, os.clock()
    for key, t in pairs(Quest.blocked) do
        if t > now and t < now + 20000 then
            Quest.blocked[key], n = 0, n + 1
        end
    end
    return n
end

function Quest.abandon(why)
    log("bo quest:", why)
    R.commF("AbandonQuest")          -- GuideModule_GuideData.lua:231
    Quest.assumed = nil
    Farm.cycle = nil
    local t0 = os.clock()
    while alive() and Quest.raw() ~= nil and os.clock() - t0 < 3 do task.wait(0.1) end
    -- Server khong bao lai thi tu xoa, giong abandonQuest cua game (GuideData.lua:222).
    if Quest.raw() ~= nil then
        heard.data = nil
        if R.GuideData and R.GuideData.Data then R.GuideData.Data.QuestData = nil end
    end
end

---------------------------------------------------------------------
-- 5. DI CHUYEN -- bay deu bang Heartbeat, cung la co che giu vi tri khi danh
---------------------------------------------------------------------
local Mover = { target = nil, last = nil, root = nil }
Nav.slow = 1          -- he so toc do, giam khi bi server keo lai
Nav.pulled = 0
Nav.walls = 0         -- so lan da gap vung cam
Nav.pullLogAt = -99
Nav.badPortal = {}    -- ten cong -> luc duoc thu lai
Nav.fails = {}        -- ten cong -> so lan hong lien tiep
Nav.points = {}       -- diem den cua cong Underwater City, nho lai luc nhin thay (Nav.portals)
Nav.homeAt = 0        -- luc duoc bam nut Home (Nav.home)
Nav.restAt = nil
Nav.swanOpen = false  -- GetUnlockables().FlamingoAccess

function Nav.onPulled(d)
    Nav.pulled = Nav.pulled + 1
    if os.clock() - Nav.pullLogAt > 5 then
        Nav.pullLogAt = os.clock()
        Nav.slow = math.max(0.4, Nav.slow * 0.85)
        log(string.format("server keo lai %.0f studs (lan %d) -> giam toc con %.0f studs/s",
            d, Nav.pulled, Cfg.tweenSpeed * Nav.slow))
    end
end

track(RunService.Heartbeat:Connect(function(dt)
    if not alive() then return end
    Farm.clock[S.phase] = (Farm.clock[S.phase] or 0) + dt

    local goal, root = Mover.target, U.hrp()
    if not goal or not root then
        Mover.last = nil
        return
    end
    if root ~= Mover.root then Mover.root, Mover.last = root, nil end
    -- 10 phut khong bi keo lai: co the lan truoc la lag hoac dao chua mo khoa, tang toc lai mot nac.
    if Nav.slow < 1 and os.clock() - Nav.pullLogAt > 600 then
        Nav.slow, Nav.pullLogAt = math.min(1, Nav.slow / 0.85), os.clock()
    end

    local pos = root.Position
    if Mover.last and (pos - Mover.last).Magnitude > 60 then
        Nav.onPulled((pos - Mover.last).Magnitude)
    end

    local delta = goal.Position - pos
    local dist = delta.Magnitude
    local step = Cfg.tweenSpeed * Nav.slow * dt
    local cf = goal
    if dist > step and dist >= 0.05 then
        cf = CFrame.new(pos + delta.Unit * step) * (goal - goal.Position)
    end
    root.CFrame = cf
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    Mover.last = cf.Position

    -- Di xuyen vat can. Server doc duoc CanCollide neu no hoi (AnimateEntrance.lua:83-106);
    -- hub khong gia cau tra loi do.
    for _, p in ipairs(LP.Character:GetDescendants()) do
        if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
    end
    -- Dang ngoi (thuyen, ghe) thi khong danh duoc va cong khong nhan (AnimateEntrance.lua:36-53).
    local hum = U.humanoid()
    if hum and hum.Sit then hum.Sit = false end
end))

function Nav.hold(pos, lying)
    local cf = CFrame.new(pos)
    if lying then cf = cf * CFrame.Angles(-math.pi / 2, 0, 0) end
    Mover.target = cf
end

function Nav.stop()
    Mover.target = nil
end

-- Khong co viec gi de lam thi len cao dung cho. Ban 2.0 dung yen duoi dat va bi quai danh chet 2 lan.
function Nav.rest()
    local me = U.pos()
    if not me then return end
    if not Nav.restAt or (me - Nav.restAt).Magnitude > 100 then Nav.restAt = me + Vector3.new(0, 60, 0) end
    Nav.hold(Nav.restAt)
end

-- Ba "the gioi" tach roi nhau, chi qua lai duoc bang cong. Moc X > 59100 va Z > 30000 la cua
-- chinh client goc (AnimateEntrance.lua:979 va :894).
function Nav.world(p)
    if p.Y < -500 and R.sea() == 3 then return "Submerged" end      -- moc -500 cua client goc (UnderwaterMuffle.lua:43)
    if math.abs(p.X) > 50000 then return "duoi bien" end
    if math.abs(p.Z) > 25000 then return "trong tau ma" end
    return "chinh"
end

-- Bay thang mot chang. false khi bi tat, gap vung cam, hoac 12s lien khong lai gan them duoc.
function Nav.leg(pos, keep, near)
    Nav.hold(pos)
    local best, bestAt, root0 = math.huge, os.clock(), nil
    local pulls0, pullD, slow0 = Nav.pulled, nil, Nav.slow
    while alive() and keep() do
        local root = U.hrp()
        if root then
            -- Vua bi dua sang the gioi khac (hoi sinh, cong, nut Home): bay thang ve la 57.000 studs.
            if Nav.world(root.Position) ~= Nav.world(pos) then break end
            if root ~= root0 then                                     -- vua hoi sinh: tinh lai
                root0, best, pulls0, pullD = root, math.huge, Nav.pulled, nil
            end
            local d = (root.Position - pos).Magnitude
            if d <= near then return true end
            if d < best - 5 then best, bestAt = d, os.clock() end
        else
            bestAt = os.clock()                                       -- dang cho hoi sinh: khong tinh gio
        end
        -- Bi day nguoc 5 lan ma khong tien them noi 200 studs: vung cam (dao chua mo khoa) chu khong
        -- phai bay nhanh qua, nen tra lai toc do cu. Gioi han 5 lan de neu doan sai thi van cham lai.
        if Nav.pulled > pulls0 then pullD = pullD or best end
        if Nav.pulled - pulls0 >= 5 then
            if best > pullD - 200 then
                if Nav.walls < 5 then Nav.walls, Nav.slow = Nav.walls + 1, slow0 end
                log("bi day nguoc lien tuc, khong vao duoc: bo chang nay")
                break
            end
            pulls0, pullD = Nav.pulled, nil
        end
        if os.clock() - bestAt > 12 then break end
        task.wait()
    end
    Nav.hold(U.pos() or pos)          -- dung yen tai cho, dung lao tiep vao cho khong toi duoc
    return false
end

function Nav.fly(pos, keep, near)
    keep, near = keep or U.running, near or 4
    local from = U.pos()
    if not from then return false end
    if Nav.world(from) ~= Nav.world(pos) then return false end
    if (pos - from).Magnitude > Cfg.cruiseMinDist and Nav.world(from) == "chinh" then
        local y = math.max(from.Y, pos.Y) + Cfg.cruiseHeight
        if not Nav.leg(Vector3.new(from.X, y, from.Z), keep, 15) then return false end
        if not Nav.leg(Vector3.new(pos.X, y, pos.Z), keep, 15) then return false end
    end
    return Nav.leg(pos, keep, near)
end

-- Hai diem den cua cong Underwater City ma cac hub cong khai van dung. CHUA XAC MINH, chi dung khi chua
-- tung nhin thay EntrancePoint / ExitPoint cua game.
local DOWN, UP = Vector3.new(61163.85, 11.68, 1819.78), Vector3.new(3864.85, 6.68, -1926.78)

-- Cac cong dich chuyen cua game trong sea nay. from = cho cham vao, to = tham so requestEntrance.
-- opt: level (level can co), swan (can FlamingoAccess), out (cong ra khoi mot the gioi rieng).
function Nav.portals()
    local out = {}
    local map = workspace:FindFirstChild("Map")
    local function add(name, from, to, opt)
        opt = opt or {}
        table.insert(out, { name = name, from = from, to = to, level = opt.level, swan = opt.swan, out = opt.out, ride = opt.ride })
    end
    -- Toa do game chup san luc vao server, dung khi map khong co cong (TeleportQuests.lua:13-23).
    local pair = type(R.TeleportQuests) == "table" and R.TeleportQuests[1] or nil
    if type(pair) ~= "table" or typeof(pair[1]) ~= "Vector3" then pair = nil end

    -- Sea 1: Underwater City (AnimateEntrance.lua:1082-1158). O xa thi game go EntrancePoint va ExitPoint
    -- khoi map, chi de lai Entrance va Exit (NewIslandLOD.lua:26, 139-140, 393-396), con duoi bien thi giu
    -- nguyen tinh trang do (:325-327). Luc ay cham Exit chi ra loi "ExitPoint is not a valid member" trong
    -- script cua game (AnimateEntrance.lua:1154), nen phai tu xin ra bang toa do da nho.
    -- Khong duoc xin bang toa do Entrance nhu ban 2.0: client goc khong bao gio gui toa do do.
    local ts = U.path(map, "TeleportSpawn")
    local a, b = U.path(ts, "Entrance"), U.path(ts, "Exit")
    local pa, pb = U.path(ts, "EntrancePoint"), U.path(ts, "ExitPoint")
    if pa then Nav.points.down = pa.Position end
    if pb then Nav.points.up = pb.Position end
    if ts and not Nav.points.up and not Nav.dug then
        Nav.dug = true                  -- bi go khoi map thi van con trong danh sach khong co Parent
        pcall(function()
            for _, x in ipairs(getnilinstances()) do
                if x.Name == "ExitPoint" and x:IsA("BasePart") and Nav.world(x.Position) == "chinh"
                    and (x.Position - a.Position).Magnitude < 1000 then
                    Nav.points.up = x.Position
                end
            end
        end)
    end
    local one = pair and not a and R.sea() == 1
    a, b = a and a.Position or (one and pair[1]), b and b.Position or (one and pair[2])
    if a and b then
        add("Underwater City", a, Nav.points.down or DOWN)
        add("roi Underwater City", b, Nav.points.up or UP, { out = true })
    end

    -- Sea 2: Cursed Ship, can Lv 1000 (AnimateEntrance.lua:710-852)
    local gs, gi = U.path(map, "GhostShip"), U.path(map, "GhostShipInterior")
    local ga, gb = U.path(gs, "Teleport"), U.path(gi, "Teleport")
    local sa, sb = U.path(gs, "TeleportSpawn"), U.path(gi, "TeleportSpawn")
    if ga and gb and sa and sb then
        add("Cursed Ship", ga.Position, sb.Position, { level = 1000 })
        add("roi Cursed Ship", gb.Position, sa.Position, { out = true })
    elseif pair and R.sea() == 2 then
        add("Cursed Ship", pair[2], pair[1], { level = 1000 })
        add("roi Cursed Ship", pair[1], pair[2], { out = true })
    end

    -- Sea 2: phong Don Swan, can FlamingoAccess (AnimateEntrance.lua:559-708)
    local fe, fx = U.path(map, "Dressrosa", "FlamingoEntrance"), U.path(map, "Dressrosa", "FlamingoExit")
    if fe and fx then
        local root = U.hrp()
        local off = Vector3.new(0, 0, -(root and root.Size.Z or 1) - 4)
        add("phong Don Swan", fe.Position, fx.CFrame * off, { swan = true })
        add("roi phong Don Swan", fx.Position, fe.CFrame * off, { swan = true, out = true })
    end

    -- Sea 3: tau ngam Submerged, chi tinh khi du level quest o do.
    if R.sea() == 3 and not Cfg.skipSubmerged and U.level() >= 2600 then
        local top, low = Nav.seat("Submarine Worker"), Nav.seat("Submarine Worker2")
        for _, e in ipairs(low and {} or Quest.npcs()) do
            if Nav.world(e.Position) == "Submerged" then low = e.Position end
        end
        if top and low and Nav.world(top) == "chinh" and Nav.world(low) == "Submerged" then
            add("tau ngam Submerged", top, low, { ride = Nav.dive })
            add("tau ngam ve Tiki", low, top, { ride = Nav.rise, out = true })
        end
    end
    return out
end

function Nav.portal(name)
    for _, p in ipairs(Nav.portals()) do
        if p.name == name then return p end
    end
    return nil
end

-- Duong ngan nhat toi pos: (cong can di hoac nil neu bay thang, quang duong; vo cung = khong toi duoc).
function Nav.route(pos)
    local me = U.pos()
    if not me then return nil, math.huge end
    local function cost(x, y)
        if Nav.world(x) ~= Nav.world(y) then return math.huge end
        return (x - y).Magnitude
    end
    local best, bestCost = nil, cost(me, pos)
    for _, p in ipairs(Nav.portals()) do
        local ok = (Nav.badPortal[p.name] or 0) < os.clock()
            and (not p.level or U.level() >= p.level) and (not p.swan or Nav.swanOpen)
        local c = ok and cost(me, p.from) + 300 + cost(p.to, pos) or math.huge
        if c < bestCost then best, bestCost = p, c end
    end
    return best, bestCost
end

-- Tau ngam toi Submerged Island (Sea 3, Lv 2600). TikiSubmarineController.lua: hoi AskKilledTikiBoss, client TU nap map
-- (SubmergedIslandController:LoadMap) roi moi xin di. Nap chua xong ma da di la roi vao cho khong co dat.
function Nav.dive()
    local ev = R.net("RF/SubmarineWorkerSpeak")
    local r = R.invoke(ev, 10, "AskKilledTikiBoss")
    if r ~= true then return "server chua cho (" .. tostring(r) .. "): phai ha Tyrant of the Skies o Tiki truoc", 1800 end
    local c = U.apart(R.req, "Controllers", "MapServices", "SubmergedIslandController")
    if type(c) ~= "table" then return "khong doc duoc SubmergedIslandController", 1800 end
    U.apart(function()
        c:LockState()
        c:LoadMap()
    end)
    local t0 = os.clock()
    while alive() and not c.IsMapLoaded and os.clock() - t0 < 20 do task.wait(0.2) end
    task.delay(12, function() c:UnlockState() end)
    if not c.IsMapLoaded then return "map Submerged khong nap xong, khong dam di", 900 end
    R.invoke(ev, 20, "TravelToSubmergedIsland")
end

-- Ve: chon Tiki Outpost, khong co thi noi re nhat (SubmarineTransportationController.lua). -1 = dang danh nhau.
function Nav.rise()
    local ev = R.net("RF/SubmarineTransportation")
    local list, pick = R.invoke(ev, 10, "GetAvailableLocations"), nil
    for _, x in pairs(type(list) == "table" and list or {}) do
        if type(x) == "table" and x.Name and (not pick or x.Name == "Tiki Outpost"
            or (pick.Name ~= "Tiki Outpost" and (x.TransportationPrice or 0) < (pick.TransportationPrice or 0))) then pick = x end
    end
    local r = pick and R.invoke(ev, 20, "InitiateTeleport", pick.Name)
    if type(r) ~= "table" then R.invoke(ev, 10, "LeaveAbnormally") end
    return pick and pick.Name
end

function Nav.seat(name)
    if not Npc.seen[name] and os.clock() > (Nav.seatAt or 0) then
        Nav.seatAt = os.clock() + 10
        Npc.scan()
    end
    local e = (Npc.seen[name] or {})[1]
    return e and e.pos
end

function Nav.board(p, keep)
    S.phase, S.status = "bay", "di " .. p.name
    if not Nav.fly(p.from + Vector3.new(0, 3, 0), keep, 5) then
        if keep() then Nav.badPortal[p.name] = os.clock() + 180 end
        return false
    end
    U.leaveCombat(20, 0)
    if not keep() then return false end
    Nav.stop()
    local why, rest = p.ride()
    local t0 = os.clock()
    while alive() and os.clock() - t0 < 12 and (not U.pos() or Nav.world(U.pos()) ~= Nav.world(p.to)) and not rest do task.wait(0.2) end
    local ok = U.pos() ~= nil and Nav.world(U.pos()) == Nav.world(p.to)
    log(p.name, "->", ok and "toi noi" or "khong di duoc", why)
    local n = ok and 0 or (Nav.fails[p.name] or 0) + 1
    Nav.fails[p.name] = n
    if not ok then Nav.badPortal[p.name] = os.clock() + (p.out and math.min(60, 10 * n) or rest or 600) end
    return ok
end

-- Bay vao cong va de script cua game tu dich chuyen. Game khong phan ung thi goi dung lenh ma
-- client goc goi (AnimateEntrance.lua:55-73). Tra ve true khi da qua toi ben kia.
function Nav.cross(p, keep)
    if p.ride then return Nav.board(p, keep) end
    S.phase, S.status = "bay", "di cong: " .. p.name
    local swirl, gave = false, "chua hoi"
    local function arrived()
        local me = U.pos()
        return me ~= nil and (me - p.to).Magnitude < (me - p.from).Magnitude
    end
    -- Xoay nuoc da bat (tag Teleporting) thi buong tay: script cua game dang tu dieu khien nhan vat 1,3 giay
    -- (AnimateEntrance.lua:993-1036). Ban 2.0 van keo nhan vat trong luc do.
    local function free() return keep() and not LP:HasTag("Teleporting") end
    local function waitFor(sec, stop)
        local t0 = os.clock()
        while alive() and os.clock() - t0 < sec and not stop() do task.wait(0.1) end
    end

    for try = 1, 2 do
        -- Touched chi bao luc BAT DAU cham, ma dung luc do co the dang Busy: lui ra roi vao lai mot lan.
        if try == 2 then Nav.fly(p.from + Vector3.new(0, 25, 0), free, 3) end
        local reached = Nav.fly(p.from, free, 3)
        Nav.stop()
        if not keep() then return false end
        if not reached and not LP:HasTag("Teleporting") and not arrived() then return false end
        p = Nav.portal(p.name) or p     -- toi noi roi, map da stream: lay lai toa do that
        waitFor(2, function() return LP:HasTag("Teleporting") or arrived() end)
        swirl = swirl or LP:HasTag("Teleporting")
        waitFor(10, function() return not LP:HasTag("Teleporting") end)
        if swirl or arrived() then break end
    end
    local how = "cham cong"
    if not arrived() then
        how = "lenh requestEntrance"
        local v = R.commF("requestEntrance", p.to)
        gave = tostring(v)
        local root = U.hrp()
        if typeof(v) == "Vector3" and root then root.CFrame = CFrame.new(v) end
        waitFor(2, arrived)
    end
    if arrived() then
        Nav.fails[p.name] = 0
        log("qua cong " .. p.name .. ": " .. how)
        return true
    end

    local n = (Nav.fails[p.name] or 0) + 1
    local busy, hum = U.path(LP.Character, "Busy"), U.humanoid()
    Nav.fails[p.name] = n
    -- Cong RA thi thu lai som: khong ra duoc la khong farm duoc gi.
    Nav.badPortal[p.name] = os.clock() + (p.out and math.min(60, 10 * n) or 180)
    log(string.format("cong khong mo: %s (lan %d) | cham cong: %s | Busy=%s Sit=%s InCombat=%s | xin toi (%.0f, %.0f, %.0f) -> %s",
        p.name, n, swirl and "co xoay" or "khong phan ung", tostring(busy and busy.Value), tostring(hum and hum.Sit),
        tostring(LP.Character and LP.Character:GetAttribute("InCombat")), p.to.X, p.to.Y, p.to.Z, gave))
    return false
end

-- Di toi pos bang duong ngan nhat, qua cong neu can. keep() = false thi dung.
function Nav.go(pos, keep, near)
    keep = keep or U.running
    for _ = 1, 2 do
        local p = Nav.route(pos)
        if not p then break end
        Nav.cross(p, keep)
        if not keep() then return false end
    end
    return Nav.fly(pos, keep, near)
end

-- Bam nut Home cua game: "press the home button from any safe zone" (DialoguesList.lua:509), can Lv 30
-- (HomePoint.lua:24). Tra ve so = gio server duoc bam lai (HomePoint.lua:44-57). true = da sang the gioi khac.
function Nav.home()
    local me = U.pos()
    Nav.homeAt = os.clock() + 60
    if not me then return false end
    local zones, safe = U.path(workspace, "_WorldOrigin", "SafeZones"), nil
    for _, z in ipairs(zones and zones:GetChildren() or {}) do
        local p = U.posOf(z)
        if p and Nav.world(p) == Nav.world(me) and (not safe or (p - me).Magnitude < (safe - me).Magnitude) then safe = p end
    end
    S.phase, S.status = "bay", "toi vung an toan de bam nut Home"
    if safe then Nav.fly(safe + Vector3.new(0, 5, 0), U.running, 10) end
    U.leaveCombat(20, 0)
    if not U.running() then return false end
    Nav.stop()                                          -- server sap dua di: dung keo nguoc lai
    local r = R.commF("TeleportToSpawn")
    if type(r) == "number" then
        local ok, left = pcall(function() return r - workspace:GetServerTimeNow() end)
        if ok and left > 0 then Nav.homeAt = os.clock() + math.min(600, left + 1) end
    end
    local t0 = os.clock()
    while alive() and os.clock() - t0 < 5 and (not U.pos() or Nav.world(U.pos()) == Nav.world(me)) do task.wait(0.2) end
    local now = U.pos()
    local ok = now ~= nil and Nav.world(now) ~= Nav.world(me)
    log(string.format("nut Home (vung an toan: %s) -> %s, %s", safe and "co" or "khong thay", tostring(r),
        ok and "ra duoc" or "chua ra duoc"))
    return ok
end

-- Ket trong mot the gioi rieng (Underwater City, tau ma) ma khong con gi de lam o do. Moi lan goi lam mot
-- viec: di cong ra, hong hai lan thi bam nut Home, chua toi luc thi len cao dung cho. false = khong bi ket.
function Nav.escape()
    local me = U.pos()
    if not me or Nav.world(me) == "chinh" then return false end
    local where, out = Nav.world(me), nil
    for _, p in ipairs(Nav.portals()) do
        if p.out and Nav.world(p.from) == where then out = p end
    end
    local tried, now = out and Nav.fails[out.name] or 0, os.clock()
    S.step = "thoat khoi " .. where
    if (not out or tried >= 2) and now > Nav.homeAt and U.level() >= 30 then
        if Nav.home() and out then Nav.fails[out.name] = 0 end
    elseif out and now > (Nav.badPortal[out.name] or 0) then
        U.leaveCombat(20, 60)
        Nav.cross(out, U.running)
    else
        S.phase = "cho"
        S.status = string.format("ket o %s: cong ra chua mo (da thu %d lan), dang cho de thu lai", where, tried)
        Nav.rest()
        task.wait(1)
    end
    return true
end

---------------------------------------------------------------------
-- 6. BAN DO, NPC, BOSS, QUAI
---------------------------------------------------------------------
-- Ten dia diem -> toa do. Sea 1 co san diem dich chuyen trong Definitions.Map; sea nao cung co
-- _WorldOrigin.Locations (LastSpawnPoint.lua:121).
function Map.spots()
    local out, seen = {}, {}
    local function add(name, pos)
        if type(name) == "string" and typeof(pos) == "Vector3" and not seen[name] then
            seen[name] = true
            table.insert(out, { name = name, pos = pos })
        end
    end
    if R.MapDef and R.MapDef.findCurrentMap then
        local m = U.apart(R.MapDef.findCurrentMap)
        if type(m) == "table" and type(m.Islands) == "table" then
            for _, isl in pairs(m.Islands) do
                local tp = type(isl.TeleportPoints) == "table" and isl.TeleportPoints[1] or nil
                local w = isl.World or {}
                add(isl.Index and isl.Index.Key, tp and tp.Position or w.BackendPosition or w.Position)
            end
        end
    end
    local loc = U.path(workspace, "_WorldOrigin", "Locations")
    if loc then
        for _, c in ipairs(loc:GetChildren()) do
            if c.Name ~= "Sea" then add(c.Name, U.posOf(c)) end
        end
    end
    table.sort(out, function(x, y) return x.name < y.name end)
    return out
end

function Map.find(text)
    for _, s in ipairs(Map.spots()) do
        if s.name:lower():find(text:lower(), 1, true) then return s.pos end
    end
    return nil
end

Npc.seen = {}       -- ten -> cac cho tung thay NPC do trong server nay: { pos, bad = bo qua toi luc nao }
Npc.toured = {}     -- ten -> lan cuoi da di khap ban do ma khong thay

-- Game chuyen NPC o xa sang ReplicatedStorage.NPCs, nen phai nhin ca hai noi
-- (BonusMoments_Early_Access_LocationUtil.lua:33-52 lam y vay).
function Npc.scan()
    for _, root in ipairs({ workspace, RS }) do
        local box = root:FindFirstChild("NPCs")
        for _, m in ipairs(box and box:GetChildren() or {}) do
            local p, list = U.posOf(m), Npc.seen[m.Name] or {}
            for _, e in ipairs(list) do
                if p and (e.pos - p).Magnitude < 100 then p = nil end      -- cho nay biet roi
            end
            if p then table.insert(list, { pos = p, bad = 0 }) end
            Npc.seen[m.Name] = list
        end
    end
end

-- Cho gan nhat co NPC nay, hoac nil. Mot ten co the dung o nhieu dao: "Ability Teacher on Snow or
-- Magma Island" (MiscColumn.lua:108). straight: chi tinh cho bay thang toi duoc, khong qua cong.
-- Tra ve (cho dung, muc trong Npc.seen, co biet cho nhung luc nay khong co duong toi).
function Npc.find(name, straight)
    Npc.scan()
    local best, bestD, cut = nil, math.huge, false
    for _, e in ipairs(Npc.seen[name] or {}) do
        local via, d = Nav.route(e.pos)
        if d == math.huge or (straight and via) then
            cut = true
        elseif e.bad < os.clock() and d < bestD then
            best, bestD = e, d
        end
    end
    return best and best.pos, best, cut
end

-- Chua thay NPC: ghe tung dia diem, gan cho goi y nhat truoc. Khong thay thi 30 phut sau moi tim lai.
function Npc.search(name, hint)
    if os.clock() - (Npc.toured[name] or -1e9) < 1800 then return nil end
    local base, order = hint and Map.find(hint) or U.pos() or Vector3.zero, {}
    for _, s in ipairs(Map.spots()) do
        if Nav.world(s.pos) == "chinh" then table.insert(order, s) end
    end
    table.sort(order, function(a, b) return (a.pos - base).Magnitude < (b.pos - base).Magnitude end)
    for _, s in ipairs(order) do
        S.phase, S.status = "bay", "tim " .. name .. " o " .. s.name
        S.goodAt = os.clock()                -- di tim lau la chuyen binh thuong, khong phai dung hinh
        Nav.go(s.pos + Vector3.new(0, 60, 0), nil, 30)
        if not U.running() then return nil end
        task.wait(1.5)
        local p = Npc.find(name)
        if p then return p end
    end
    Npc.toured[name] = os.clock()
    return nil
end

-- Bay toi NPC. hint: ten dia diem de bay toi tim truoc neu chua thay NPC. Tra ve (toi noi hay
-- chua, muc trong Npc.seen) de noi goi danh dau `bad` khi NPC o cho do khong giup duoc.
function Npc.go(name, hint)
    local p, e, cut = Npc.find(name)
    if not p and cut then              -- biet NPC o dau nhung cong dang dong: khoi di tim khap ban do
        log("chua co duong toi", name)
        return false
    end
    p = p or Npc.search(name, hint)
    if not p then
        log("khong thay NPC:", name)
        return false
    end
    S.phase, S.status = "bay", "bay toi " .. name
    if not Nav.go(p + Vector3.new(0, 3, 0)) then return false end
    task.wait(0.5)
    return true, e
end

-- Quai con song ten `mob`, gan nhat truoc.
function Farm.mobs(mob, range)
    local me, folder = U.pos(), workspace:FindFirstChild("Enemies")
    local list = {}
    if not me or not folder then return list end
    for _, m in ipairs(folder:GetChildren()) do
        if (not mob or U.sameMob(m.Name, mob)) and U.mobAlive(m)
            and (Farm.skip[m] or 0) < os.clock() then
            local p = U.posOf(m)
            local d = p and (p - me).Magnitude or math.huge
            if d <= (range or math.huge) then table.insert(list, { m = m, d = d }) end
        end
    end
    table.sort(list, function(x, y) return x.d < y.d end)
    for i, e in ipairs(list) do list[i] = e.m end
    return list
end

-- Marker cua quai dang song ma client chua nap (ObservationManager.lua:597-709): Active = true va
-- khong co con nao cung ID trong workspace.Enemies.
function Farm.marker(match)
    local spawns = U.path(workspace, "_WorldOrigin", "EnemySpawns")
    local me = U.pos()
    if not spawns or not me then return nil end
    local best, bestD = nil, math.huge
    for _, s in ipairs(spawns:GetChildren()) do
        if s:GetAttribute("Active") ~= false and match(s.Name) then
            local p = U.posOf(s)
            local d = p and (p - me).Magnitude or math.huge
            if d < bestD then best, bestD = p, d end
        end
    end
    return best
end

Boss.visitAt = {}

-- Tra ve model, hoac nil + vi tri marker. So theo dau ten vi chua biet ten day du trong game.
function Boss.find(name)
    local key = name:lower()
    local function match(n) return n:lower():sub(1, #key) == key end
    local folder = workspace:FindFirstChild("Enemies")
    if folder then
        for _, m in ipairs(folder:GetChildren()) do
            if match(m.Name) and U.mobAlive(m) then return m, U.posOf(m) end
        end
    end
    return nil, Farm.marker(match)
end

-- Co dang bay toi khong: thay tan mat, hoac co marker / biet cho va da lau chua ghe.
function Boss.worth(name, place)
    local m, spot = Boss.find(name)
    if m then return true end
    local since = os.clock() - (Boss.visitAt[name] or -1e9)
    if spot then return since > 90 end
    return place ~= nil and since > Cfg.bossVisitSec
end

---------------------------------------------------------------------
-- 7. GOM QUAI (CLAUDE.md D4)
--    Keo cac con cung loai ve quanh con dang danh. Chi dong vao con ma Roblox dang giao cho may minh tinh
--    vat ly: cho minh dat se duoc gui len server. Con do server giu thi dat o dau cung chi minh minh thay,
--    danh vao do la danh vao cho khong.
---------------------------------------------------------------------
Herd.held = {}          -- con dang keo -> { root, from = cho cu, slot = cho phai toi, last = cho vua dat, snaps }
Herd.ring = {}          -- so thu tu cho quanh con o giua -> con dang chiem cho do
Herd.skip = {}          -- con bi server keo ve cho cu nhieu lan -> luc duoc keo lai
Herd.anchor = nil       -- tam cua bay
Herd.kind, Herd.main = nil, nil
Herd.freshAt, Herd.scanAt, Herd.askAt, Herd.since = -99, 0, 0, 0
Herd.offUntil, Herd.why, Herd.snaps = 0, "", 0

-- May minh co dang tinh vat ly cho con nay khong. ReceiveAge = 0 cung co nghia do, dung khi executor thieu ham.
function Herd.mine(root)
    if root.Anchored then return false end
    local ok, own = pcall(function() return isnetworkowner(root) end)
    if ok then return own == true end
    local ok2, age = pcall(function() return root.ReceiveAge end)
    return ok2 and age == 0
end

function Herd.free()
    Herd.held, Herd.ring, Herd.anchor, Herd.main = {}, {}, nil, nil
end

function Herd.off(sec, why)
    Herd.offUntil, Herd.why = os.clock() + sec, why
    Herd.free()
    log(string.format("tam nghi gom quai %.0f phut: %s", sec / 60, why))
end

-- Dang danh ca bay (co gom), ke ca luc tam nghi keo.
function Herd.busy()
    return Cfg.gather and os.clock() - Herd.freshAt < 1
end

-- Ca chum danh dau toi muc phai bo len hoi mau: lan sau gom it lai mot nua. Xong quest ma khong phai nghi thi
-- them dan tung con (Farm.finish).
Herd.size = Cfg.gatherMax
function Herd.shrink()
    if not Herd.busy() or next(Herd.held) == nil then return end
    Herd.size = math.max(2, math.floor(math.min(Herd.size, Cfg.gatherMax) / 2))
    log(string.format("ca chum danh dau qua, phai nghi hoi mau: lan sau chi gom %d con", Herd.size))
end

-- Con nay da bi minh doi cho chua.
function Herd.moved(mob)
    local h = Herd.held[mob]
    return h ~= nil and (h.root.Position - h.from).Magnitude > 20
end

-- Chum moi con dang duoc keo ve: khoan danh da. Con song lai sau nay thi keo vao luc dang danh, khong cho.
function Herd.coming()
    if not Cfg.gatherFirst or os.clock() - Herd.since > Cfg.gatherWait then return false end
    for _, h in pairs(Herd.held) do
        if (h.root.Position - h.slot).Magnitude > 8 then return true end
    end
    return false
end

-- Goi lien tuc trong luc danh `target`. pack: ten loai quai cua bay, nil = khong gom (boss).
function Herd.tend(target, pack)
    if not pack or not Cfg.gather then return end
    local now = os.clock()
    local fresh = Herd.kind == pack and now - Herd.freshAt < 2      -- van la bay cu: giu nguyen cho gom
    if not fresh then Herd.askAt, Herd.near = now + 0.5, false end
    -- Tinh gio cho gom tu luc toi noi, khong phai tu luc con dang bay toi.
    local me = U.pos()
    if not Herd.near and me and (me - U.posOf(target)).Magnitude < 40 then Herd.near, Herd.since = true, now end
    Herd.kind, Herd.freshAt = pack, now
    if now < Herd.offUntil then
        S.herd = "tam nghi: " .. Herd.why
        return
    end
    if fresh and target == Herd.main and now < Herd.scanAt then return end
    Herd.main, Herd.scanAt = target, now + 0.25

    local center = target:FindFirstChild("HumanoidRootPart")
    if not center then return end
    local function can(m, root) return (Herd.skip[m] or 0) < now and Herd.mine(root) end
    -- Con chinh khong keo duoc thi ca bay di theo no.
    if not (fresh and Herd.anchor and can(target, center)
        and (center.Position - Herd.anchor).Magnitude <= Cfg.gatherRange) then
        Herd.anchor = center.Position
    end

    local ok, order, seen = {}, {}, 0
    for _, m in ipairs(Farm.mobs(pack)) do
        local root = m:FindFirstChild("HumanoidRootPart")
        if root and (root.Position - Herd.anchor).Magnitude <= Cfg.gatherRange then
            seen = seen + 1
            if can(m, root) then
                ok[m] = root
                table.insert(order, m)
            end
        end
    end

    -- Con dang co cho thi giu cho, con moi lay cho trong.
    local ring, has, slots = {}, {}, math.min(Cfg.gatherMax, Herd.size) - 1
    for i, m in pairs(Herd.ring) do
        if i <= slots and ok[m] and m ~= target then ring[i], has[m] = m, true end
    end
    local i = 1
    for _, m in ipairs(order) do
        while ring[i] do i = i + 1 end
        if i <= slots and m ~= target and not has[m] then ring[i] = m end
    end
    Herd.ring = ring

    local held, there, mine = {}, 0, #order
    local function put(m, slot)
        local h = Herd.held[m] or { root = ok[m], from = ok[m].Position, snaps = 0 }
        h.slot, held[m] = slot, h
        if (h.root.Position - slot).Magnitude < 8 then there = there + 1 end
    end
    if ok[target] then put(target, Herd.anchor) end
    for n, m in pairs(ring) do
        local a, r = n * 2 * math.pi / slots, math.max(4, 0.65 * slots)      -- du rong de chung khong day nhau
        put(m, Herd.anchor + Vector3.new(r * math.cos(a), 0, r * math.sin(a)))
    end
    Herd.held = held

    S.herd = string.format("thay %d, may minh giu %d, da ve %d", seen, mine, there)
    local c = Farm.cycle
    if c and there >= (c.herd or 0) then
        c.herd, c.herdInfo = there, string.format("gom %d con (thay %d, may minh giu %d)", there, seen, mine)
    end
    -- Thay ma khong duoc giao: xin Roblox noi rong vung may minh tinh vat ly.
    if mine >= math.min(seen, Cfg.gatherMax) then
        Herd.askAt = now + 0.5
    elseif now > Herd.askAt then
        Herd.askAt = now + 3
        local done, err = pcall(function() sethiddenproperty(LP, "SimulationRadius", 1000) end)
        if not Herd.asked then
            Herd.asked = true
            log(string.format("gom quai: may minh chi giu %d/%d con, xin noi rong SimulationRadius -> %s", mine, seen,
                done and "da gui" or tostring(err)))
        end
    end
end

track(RunService.Heartbeat:Connect(function(dt)
    if not alive() or next(Herd.held) == nil then return end
    local now, step = os.clock(), Cfg.gatherSpeed * math.min(dt, 0.1)
    if now - Herd.freshAt > 1.5 then return Herd.free() end
    for m, h in pairs(Herd.held) do
        if not U.mobAlive(m) or not Herd.mine(h.root) then
            Herd.held[m] = nil
        else
            local pos = h.root.Position
            if h.last and (pos - h.last).Magnitude > 15 then       -- khong phai minh dat no o day
                h.snaps, Herd.snaps = h.snaps + 1, Herd.snaps + 1
                if h.snaps >= 3 then Herd.skip[m] = now + 60 end
                if Herd.snaps >= 15 then return Herd.off(600, "server keo quai ve cho cu") end
            end
            local delta = h.slot - pos
            local at = delta.Magnitude <= step and h.slot or pos + delta.Unit * step
            h.root.CFrame = CFrame.new(at) * (h.root.CFrame - pos)
            h.root.AssemblyLinearVelocity = Vector3.zero
            h.root.AssemblyAngularVelocity = Vector3.zero
            h.last = at
        end
    end
end))

---------------------------------------------------------------------
-- 8. DANH (NOTES muc 3)
---------------------------------------------------------------------
Fight.combo = 0
Fight.lastSwing = -10
-- Dung chung cho moi muc tieu: doi con khac cung khong duoc danh nhanh hon nhip. Nap lai hub thi
-- ban cu co the vua vung xong, nen cho 1s.
Fight.nextAt = os.clock() + 1
Fight.readyAt = 0
Fight.old = false        -- true = nhip danh ban 1.0 (da do la an), dung khi nhip moi khong an
Fight.oldUntil = 0
Fight.noRestUntil = 0
Fight.packOk = nil       -- server co tinh trung ca bay khong: true / false, nil = chua biet (Fight.judge)
Fight.trial = { n = 0, good = 0 }
Fight.tagged = {}        -- con phu da bao trung -> Humanoid cua no, de dem con chet theo (Fight.reap)
Fight.mainAt = setmetatable({}, { __mode = "k" })      -- con nao -> lan cuoi no la con chinh cua mot don
-- Dung cao them bao nhieu studs so voi farmHeight (Fight.height): muc dang dung, muc cao nhat da thay don an, muc
-- khong duoc vuot. low: dang ha tu muc nay xuong de xem co phai tai cao qua khong.
Fight.lift, Fight.liftOk, Fight.liftCap, Fight.low = 0, 0, 99, nil
Fight.liftAt, Fight.liftN, Fight.n = 0, 0, 0      -- luc doi do cao, so don luc do, tong so don da vung
Fight.hpRef, Fight.hpAt = 1, 0

local HIT_PARTS = { "UpperTorso", "Head", "LowerTorso", "ModelHitbox" } -- CombatUtil.lua:201

function Fight.partOf(mob)
    for _, n in ipairs(HIT_PARTS) do
        local p = mob:FindFirstChild(n)
        if p and p:IsA("BasePart") then return p end
    end
    return nil
end

function Fight.weapon()
    local ch, hum = LP.Character, U.humanoid()
    if not ch or not hum then return nil end
    local cur, tools = ch:FindFirstChildOfClass("Tool"), U.tools()
    local forced = Fight.force and Item.tool(Fight.force)          -- vai boss doi dung dung thanh kiem
    if forced then
        if cur ~= forced then
            pcall(function() hum:EquipTool(forced) end)
            Fight.readyAt = os.clock() + 0.4
        end
        return forced
    end
    for _, kind in ipairs({ Cfg.weaponType, "Melee" }) do      -- khong co loai da chon thi dung tam Melee
        if cur and cur.ToolTip == kind then return cur end
        for _, t in ipairs(tools) do
            if t.ToolTip == kind then
                pcall(function() hum:EquipTool(t) end)
                Fight.readyAt = os.clock() + 0.4               -- cho game nap animation cua vu khi
                return t
            end
        end
    end
    return nil
end

-- Combo ke tiep; nghi qua 0.75s thi ve 1 (CombatController.lua:917-922, 1049-1067).
function Fight.nextCombo(n)
    local c = Fight.combo
    if os.clock() - Fight.lastSwing > 0.75 then c = 0 end
    return c % n + 1
end

-- Doc nhip that tu chinh animation ma attackMelee dung (CombatController.lua:875-1003).
function Fight.read(tool)
    local CU, ch, hum = R.CombatUtil, LP.Character, U.humanoid()
    if not CU or not ch or not hum then return nil end
    local ok, t = pcall(function()
        local name = CU:GetWeaponName(tool)
        local data = CU:GetWeaponData(name)
        local basic = data.Moveset.Basic
        local combo = Fight.nextCombo(#basic)
        local anim = CU:GetMovesetAnimCache(hum)[CU:GetPureWeaponName(name) .. "-basic" .. combo]
        local sm = anim:GetAttribute("SpeedMult") or 1
        local scale = R.FruitM1Speed and R.FruitM1Speed.getWeaponCooldownScale(ch, data.WeaponType) or 1
        local mult = (ch:GetAttribute("AttackSpeedMultiplier") or 1) / scale
        local len = anim.Length / sm
        if len < 0.05 or mult <= 0 then return nil end
        return {
            anim = anim, combo = combo, len = len, speed = sm * mult, kind = data.WeaponType,
            every = len * CU:GetAttackCancelMultiplier() / mult,
            -- Don co AOEDelay (vd don 4 cua Sharkman Karate): client goc chi vung, khong bao trung
            -- (CombatUtil.lua:902-904).
            silent = basic[combo].AOEDelay ~= nil,
        }
    end)
    return ok and t or nil
end

-- Sat thuong goc trung binh moi don, theo WeaponData[ten].Moveset.Basic[i].Damage: la so, hoac ham
-- cua nhan vat (Black Leg, WeaponData.lua:168). w: Tool hoac ten vu khi. nil = khong biet.
function Fight.power(w)
    local ok, avg = pcall(function()
        local CU, sum = R.CombatUtil, 0
        local basic = CU:GetWeaponData(typeof(w) == "Instance" and CU:GetWeaponName(w) or w).Moveset.Basic
        local who = LP.Character or { HasTag = function() return false end }    -- chua vao game: coi nhu khong co tag
        for _, b in ipairs(basic) do
            sum = sum + (type(b.Damage) == "function" and b.Damage(who) or b.Damage)
        end
        return sum / #basic
    end)
    return ok and avg or nil
end

function Fight.canAttack(kind)
    local CU = R.CombatUtil
    if not CU then return true end
    local ok, can = pcall(function() return CU:CanAttack(LP.Character, kind) end)
    return not ok or can == true
end

-- So muc tieu mot don, va true neu do la so tu hub (gom quai) chu khong phai so game cho: game cho 1, hoac 10
-- khi dang bien hinh Buddha (CombatUtil.lua:745-757).
function Fight.maxTargets()
    if Cfg.maxTargets > 0 then return Cfg.maxTargets, false end
    local CU = R.CombatUtil
    local ok, n = pcall(function() return CU:CanCharacterMeleeAoe(LP.Character) end)
    n = ok and type(n) == "number" and n or 1
    -- Co Buddha (n > 1) thi game da cho danh ca chum: khong can dan xen.
    if n == 1 and Herd.busy() and Cfg.gatherHitAll and Fight.packOk ~= false then
        Fight.wide = not Fight.wide
        if Fight.wide then return math.min(Cfg.packHit, Cfg.gatherMax), true end
    end
    return n, false
end

-- Server co tinh ca bay khong thi nhin mau con phu 0,8 giay sau don la biet. Khong tinh thi tu do hub chi bao mot
-- con nhu client goc. Dang tinh thi van do tiep, thoi tinh luc nao biet luc do.
function Fight.judge(target, others)
    local at, main, before = os.clock(), target:FindFirstChildOfClass("Humanoid"), {}
    local hp0 = main and main.Health or 0
    for _, e in ipairs(others) do
        local h = e[1]:FindFirstChildOfClass("Humanoid")
        if h then before[e[1]] = { h = h, hp = h.Health } end
    end
    task.delay(0.8, function()
        -- Con chinh cung khong mat mau thi don do hut han, khong noi len gi ve con phu.
        if not alive() or Fight.packOk == false or not main or main.Health >= hp0 then return end
        local n, hurt, t = 0, 0, Fight.trial
        for m, b in pairs(before) do
            -- Con nao trong 0,8 giay do da thanh con chinh thi mat mau la vi don danh thang vao no: khong tinh.
            if (Fight.mainAt[m] or -1) < at then
                n = n + 1
                if b.h.Health < b.hp then hurt = hurt + 1 end
            end
        end
        if n == 0 then return end
        t.n, t.good = t.n + 1, t.good + (hurt * 2 >= n and 1 or 0)
        local yes = t.good >= 2 and t.good * 3 >= t.n
        if (yes and not Fight.packOk) or (t.n >= 6 and t.good == 0) or t.n >= 12 then
            if yes ~= Fight.packOk then
                log(string.format("mot don trung ca chum: %s (%d/%d don co con phu mat mau, don vua roi %d/%d con)%s",
                    yes and "CO" or "KHONG", t.good, t.n, hurt, n, yes and "" or " -> chi bao mot con"))
            end
            Fight.packOk, Fight.trial = yes, { n = 0, good = 0 }
        end
    end)
end

-- So con phu da chet ke tu lan hoi truoc.
function Fight.reap()
    local n = 0
    for m, h in pairs(Fight.tagged) do
        if h.Health <= 0 then n = n + 1 end
        if h.Health <= 0 or not m.Parent then Fight.tagged[m] = nil end
    end
    return n
end

-- Bao trung. Duong chinh dung coroutine giu token cua game (CombatUtil.lua:802-810, CLAUDE.md D1).
function Fight.send(target)
    local part = Fight.partOf(target)
    if not part then return end
    local others, max, extra = {}, Fight.maxTargets()
    if max > 1 then
        for _, m in ipairs(Farm.mobs(extra and Herd.kind or nil, Cfg.hitRange)) do
            local p = m ~= target and #others < max - 1 and Fight.partOf(m) or nil
            if p then
                table.insert(others, { m, p })
                Fight.tagged[m] = m:FindFirstChildOfClass("Humanoid")
            end
        end
    end
    Fight.mainAt[target] = os.clock()
    if extra and #others > 0 then Fight.judge(target, others) end
    if R.Global and type(R.Global.SendHitsToServer) == "function" then
        S.hitPath = "Global.SendHitsToServer"
        pcall(R.Global.SendHitsToServer, part, others)
    else
        S.hitPath = "RegisterHit truc tiep (du phong, thieu token)"
        local ev = R.net("RE/RegisterHit")
        if ev then ev:FireServer(part, others) end
    end
end

-- Vung mot don neu da toi nhip. Tra ve true khi da vung that.
function Fight.swing(target)
    if os.clock() < Fight.nextAt then return false end
    local wait, sent = Fight.tryswing(target)
    Fight.nextAt = os.clock() + wait
    if sent then Fight.n = Fight.n + 1 end
    return sent
end

-- Tra ve (so giay toi don sau, da vung hay chua).
function Fight.tryswing(target)
    local tool = Fight.weapon()
    local ev = R.net("RE/RegisterAttack")
    if not tool or not ev then
        S.status = not tool and ("khong co vu khi loai " .. Cfg.weaponType) or "thieu RE/RegisterAttack"
        return 1, false
    end
    if os.clock() < Fight.readyAt then return 0.05, false end

    if Fight.old and os.clock() > Fight.oldUntil then Fight.old = false end
    local t = not Fight.old and Fight.read(tool) or nil
    if t and not Fight.canAttack(t.kind) then return 0.05, false end

    local combo = t and t.combo or Fight.nextCombo(Cfg.comboMax)
    local len = t and t.len or Cfg.attackAnimLen
    local every = t and t.every or len * 0.8
    if Cfg.attackInterval > 0 then every = Cfg.attackInterval end
    Fight.combo, Fight.lastSwing = combo, os.clock()
    S.swingInfo = string.format("%s: dai %.2fs, moi %.2fs/don", t and "animation that" or "uoc luong", len, every)

    ev:FireServer(len, combo)
    if t then pcall(function() t.anim:Play(0.1, 1, t.speed) end) end
    if t and t.silent then return every, true end

    local function land()
        local me, p = U.pos(), U.posOf(target)
        if alive() and me and p and U.mobAlive(target) and (p - me).Magnitude <= Cfg.hitRange then
            Fight.send(target)
        end
    end
    if Fight.old then land() else task.delay(Cfg.hitDelay, land) end
    return every, true
end

-- Mau thap thi nghi toi khi hoi. Qua 40s khong hoi noi thi danh tiep, khong dung mai.
function Fight.needRest(hum)
    local ratio, now = hum.Health / math.max(1, hum.MaxHealth), os.clock()
    if Fight.restSince then
        if ratio >= Cfg.hpResume then
            Fight.restSince = nil
        elseif now - Fight.restSince > 40 then
            Fight.restSince, Fight.noRestUntil = nil, now + 20
        end
    elseif ratio < Cfg.hpRetreat and now > Fight.noRestUntil then
        Fight.restSince = now
        S.status = "mau thap, bay len cho hoi"
        Herd.shrink()
    end
    return Fight.restSince ~= nil
end

function Fight.setLift(v)
    Fight.lift, Fight.liftAt, Fight.liftN = v, os.clock(), Fight.n
end

-- Dung cao bao nhieu tren dau quai. Gom ca chum thi ca chum cung danh minh: cu mat 12% mau trong luc danh la len them
-- 3 studs, toi khi het bi danh hoac toi muc don khong an nua (Fight.tooHigh). ratio: phan mau con lai.
function Fight.height(ratio)
    local now, top = os.clock(), math.max(0, math.min(Fight.liftCap, Cfg.hitRange - 4 - Cfg.farmHeight))
    if now - Fight.hpAt > 3 or ratio > Fight.hpRef then Fight.hpRef = ratio end      -- 3 giay khong danh thi tinh lai tu dau
    Fight.hpAt = now
    if Fight.hpRef - ratio > 0.12 and Fight.lift < top and not Fight.low then
        Fight.setLift(math.min(top, Fight.lift + 3))
        Fight.hpRef = ratio
        log(string.format("bi danh dau: len cao hon, dung cach dau quai %.0f studs", Cfg.farmHeight + Fight.lift))
    end
    return Cfg.farmHeight + math.min(Fight.lift, top)
end

-- Vua len cao ma vung 4 don trong 2,5 giay khong an: ha xuong muc da biet la an de so. since: lan cuoi don con an.
function Fight.tooHigh(since)
    if Fight.low or Fight.lift <= Fight.liftOk or Fight.n - Fight.liftN < 4
        or os.clock() - math.max(since, Fight.liftAt) < 2.5 then
        return false
    end
    Fight.low = Fight.lift
    Fight.setLift(Fight.liftOk)
    return true
end

-- Don vua an o do cao dang dung.
function Fight.landed()
    if os.clock() - Fight.liftAt < 1 then return end          -- co the la don vung tu do cao truoc
    if Fight.low then                                         -- tren cao khong an, xuong thi an: dung la tai cao qua
        Fight.liftCap = math.max(Fight.liftOk, Fight.low - 3)
        log(string.format("cao %.0f studs thi don khong an: tu gio khong len qua %.0f", Cfg.farmHeight + Fight.low,
            Cfg.farmHeight + Fight.liftCap))
        Fight.low = nil
    end
    Fight.liftOk = math.max(Fight.liftOk, Fight.lift)
end

-- Danh mot con toi chet. pack: ten loai quai de gom ca bay ve danh cung, nil = chi danh con nay. Tra ve
-- "chet" / "mat" (bi go khoi client luc minh o xa) / "dung" (bi tat, hoac stop() = true) / "het gio" / "khong an".
function Fight.kill(target, maxSec, stop, pack)
    local hum = target:FindFirstChildOfClass("Humanoid")
    local t0, last = os.clock(), nil
    local hp, dropAt, swings = hum and hum.Health or 0, os.clock(), 0
    S.target, S.status = target, "danh " .. target.Name
    Fight.tagged[target] = nil                  -- con chinh thi noi goi tu dem
    while U.running() and U.mobAlive(target) and not (stop and stop()) do
        local now = os.clock()
        if now - t0 > maxSec then return "het gio" end
        local my, p = U.humanoid(), U.posOf(target)
        if my and my.Health > 0 and p then
            last = p
            Herd.tend(target, pack)
        end
        if not my or my.Health <= 0 or not U.pos() or not p then
            dropAt, t0 = now, t0 + 0.3          -- dang hoi sinh: khong tinh gio
            Fight.restSince = nil
            S.phase = "cho"
            task.wait(0.3)
        elseif Fight.needRest(my) then
            dropAt, S.phase = now, "nghi"
            Nav.hold(p + Vector3.new(0, Cfg.retreatHeight, 0))
            task.wait(0.1)
        else
            Nav.hold(p + Vector3.new(0, Fight.height(my.Health / math.max(1, my.MaxHealth)), 0), true)
            local near = (U.pos() - p).Magnitude <= Cfg.hitRange
            local wait = near and pack ~= nil and Herd.coming()
            S.phase = (wait and "gom") or (near and "danh") or "bay"
            if wait then
                dropAt = now
            elseif near and Fight.swing(target) then
                swings = swings + 1
                if Farm.cycle and not Farm.cycle.firstHit then Farm.cycle.firstHit = now end
            end
            if hum.Health < hp then
                hp, dropAt, swings, S.goodAt = hum.Health, now, 0, now
                Fight.landed()
            elseif not near then
                dropAt = now
            elseif Fight.tooHigh(dropAt) then
                dropAt, swings = now, 0
            elseif now - dropAt > 8 then
                Fight.low = nil          -- xuong thap cung khong an: loi khong phai o do cao
                if Herd.moved(target) then
                    -- Dung cho cu thi an don, keo ve thi khong: loi o viec keo, khong phai o nhip danh.
                    Herd.off(1800, "danh con da keo ve 8s khong mat mau")
                    dropAt, swings = now, 0
                elseif swings >= 8 and not Fight.old then
                    -- Nhip moi khong an: ve lai nhip ban 1.0, cai da do la danh trung.
                    Fight.old, Fight.oldUntil = true, now + 600
                    log("danh 8s khong mat mau (" .. S.swingInfo .. ", " .. S.hitPath .. ") -> ve nhip cu 10 phut")
                    dropAt, swings = now, 0
                else
                    if swings < 8 then log("8s khong danh duoc: dang choang / Busy / thieu vu khi?") end
                    return "khong an"
                end
            end
            task.wait()
        end
    end
    if U.mobAlive(target) then return "dung" end
    local me = U.pos()
    if hum and hum.Health > 0 and last and (not me or (me - last).Magnitude > 300) then return "mat" end
    S.goodAt = os.clock()
    Fight.landed()
    return "chet"
end

---------------------------------------------------------------------
-- 9. FARM THEO QUEST
---------------------------------------------------------------------
Farm.cycle = nil
Farm.skip = {}                                   -- con danh khong duoc -> bo qua toi luc nao
Farm.seen = {}                                   -- ten quai -> cho gan nhat da giet no

function Farm.begin(q)
    Farm.cycle = { key = q.key, internal = q.internal, need = q.need, exp = q.exp, t0 = os.clock(), dist = q.dist,
        kills = 0, missing = q.missing or 0 }
    Farm.clock, Herd.snaps = {}, 0
    for _, box in ipairs({ Farm.skip, Herd.skip }) do
        for m, t in pairs(box) do
            if t < os.clock() then box[m] = nil end
        end
    end
end

-- Quest vua bien mat: xong hay bi mat? Xong thi ghi lai so do de lan sau chon dung hon.
function Farm.finish()
    local c = Farm.cycle
    Farm.cycle = nil
    if not c or not c.accepted then return end
    local done = math.max(c.done or 0, c.kills)     -- server bao tien do tre, nen dem ca phia minh
    if c.need - done > 1 then
        log(string.format("quest %s mat giua chung (%d/%d)", c.key, done, c.need))
        return
    end
    local now, k = os.clock(), Farm.clock
    local secs = now - c.t0
    S.quests = S.quests + 1
    log(string.format("xong %s trong %.1fs (bay %.1f / gom %.1f / danh %.1f / nghi %.1f / cho %.1f) | Lv %d | +%.0f Exp | %s",
        c.key, secs, k.bay or 0, k.gom or 0, k.danh or 0, k.nghi or 0, k.cho or 0, U.level(), c.exp or 0,
        c.herdInfo or "khong gom"))
    if not k.nghi then Herd.size = math.min(Cfg.gatherMax, Herd.size + 1) end
    -- Giua chung co chet hay di danh boss thi so do khong dai dien, bo.
    if c.dirty or not c.firstHit then return end
    -- Luc dung cho quai song lai thi tinh rieng: no tuy so con dang song luc nhan quest (Quest.pick).
    local idle = k.cho or 0
    local function mix(old, new) return old and old * 0.5 + new * 0.5 or new end
    if c.missing > 0 then Quest.waitPer = mix(Quest.waitPer, math.min(10, idle / c.missing)) end
    Quest.killSec = mix(Quest.killSec, math.max(0.3, (now - c.firstHit - idle) / c.need))
    -- Vong dau co chuyen bay tu dao khac toi, cung khong dai dien cho cac vong sau.
    if c.dist < 500 then
        Quest.idle = mix(Quest.idle, idle)
        Quest.overhead = mix(Quest.overhead, c.firstHit - c.t0)
        local t = Quest.timing[c.key] or {}
        Quest.timing[c.key] = { secs = mix(t.secs, secs), work = mix(t.work, secs - idle), level = U.level() }
    end
end

-- Mot buoc voi quest dang co: giet mot con (kem ca bay gom quanh no), hoac bay toi cho no song.
function Farm.work(a)
    if a.unknown then
        Quest.abandon("khong doc duoc quest dang co")
        return
    end
    local c = Farm.cycle
    if c and c.internal ~= a.internal then c = nil end
    if c then c.accepted, c.done = true, a.done end

    local target = Farm.mobs(a.mob)[1]
    if target then
        Farm.emptySince = nil
        local p, me = U.posOf(target), U.pos()
        if (p - me).Magnitude > Cfg.cruiseMinDist then
            S.phase, S.status = "bay", "bay toi " .. target.Name
            Nav.go(p + Vector3.new(0, 20, 0), nil, 15)
        end
        local r = Fight.kill(target, a.need == 1 and Cfg.bossTimeout or Cfg.mobTimeout, Quest.gone,
            a.need > 1 and a.mob or nil)
        S.target = nil
        local n = Fight.reap() + (r == "chet" and 1 or 0)        -- con phu chet theo trong cung don cung tinh
        S.kills = S.kills + n
        if n > 0 then
            Farm.seen[a.mob] = p
            local done = a.done + n
            if a == Quest.assumed then      -- khong co QuestData: tu dem
                a.done = done
                if done >= a.need then Quest.assumed = nil end
            end
            if c then
                c.kills = c.kills + n
                -- Vua giet con cuoi: server bao cham mot chut, cho de khong bay toi con thua.
                local t0 = os.clock()
                while math.max(done, c.kills) >= a.need and U.running() and Quest.active()
                    and os.clock() - t0 < 0.6 do
                    task.wait()
                end
            end
        end
        if r == "khong an" or r == "het gio" then
            Farm.skip[target] = os.clock() + 60
            log("bo qua mot con", target.Name, "60s:", r)
        end
        return
    end

    Farm.emptySince = Farm.emptySince or os.clock()
    if os.clock() - Farm.emptySince > (Elite.is(a.mob) and 15 or Cfg.emptyTimeout) then
        Farm.emptySince = nil
        local key = c and c.key or tostring(a.internal)
        Quest.abandon("khong thay con " .. tostring(a.mob) .. " nao")
        Quest.block(key, 300, "khong thay quai")
        return
    end
    S.status = "cho " .. a.mob .. " song lai"
    local spot = Farm.marker(function(n) return U.sameMob(n, a.mob) end) or Farm.seen[a.mob] or a.npcPos
    local me = U.pos()
    if spot and me and (spot - me).Magnitude > 40 then
        S.phase = "bay"
        local from = os.clock()
        local there = Nav.go(spot + Vector3.new(0, 20, 0), function()
            return U.running() and Farm.mobs(a.mob, 200)[1] == nil
        end, 8)
        -- Bay xa khong phai la "khong thay quai": khong tinh vao emptyTimeout.
        if there then Farm.emptySince = Farm.emptySince + os.clock() - from end
    end
    S.phase = "cho"
    local t0 = os.clock()
    while U.running() and os.clock() - t0 < 2 and not Farm.mobs(a.mob)[1] do task.wait(0.05) end
end

-- Khong chon duoc quest nao: thoat khoi cho ket neu dang ket, khong thi noi dung ly do. Ban 2.0 chi bao
-- "NPCList rong?" trong khi that ra ca 31 quest dang bi tam bo.
function Farm.idle()
    S.phase = "cho"
    if Nav.escape() then return end
    local n = #Quest.npcs()
    local opened = n > 0 and Quest.unblock() or 0
    if n == 0 then
        S.status = "cho game nap danh sach NPC nhiem vu"
    elseif opened > 0 then
        S.status = "moi quest deu dang bi tam bo: mo lai " .. opened .. " quest"
        log(S.status)
    else
        S.status = "khong co quest nao cho Lv " .. U.level() .. " toi duoc o sea nay"
    end
    Nav.rest()
    task.wait(2)
end

-- a: quest dang co (nil = khong co, da goi Farm.finish).
function Farm.step(a)
    if a then
        Farm.work(a)
        return
    end
    Farm.emptySince = nil
    if (Cfg.questsPerSide <= 0 or S.quests > 0) and Shop.errand() then return end      -- quest dau tien truoc, mua sam sau
    local q = Quest.pick()
    S.quest = q
    if not q then return Farm.idle() end
    Farm.begin(q)
    if Quest.accept(q) then
        Farm.cycle.accepted = true
        if S.lastKey ~= q.key then
            S.lastKey = q.key
            log(string.format("quest moi: %s -> %s, uoc luong %.0fs, %.0f Exp", q.key, q.mob, q.secs, q.exp))
        end
    else
        Farm.cycle = nil
    end
end

---------------------------------------------------------------------
-- 10. TRAI AC QUY (cho Trevor)
---------------------------------------------------------------------
Fruit.refused = {}

function Fruit.prices()
    if Fruit.cache and os.clock() - Fruit.cacheAt < 600 then return Fruit.cache end
    local list, map = R.commF("GetFruits", false), {}      -- useServerData.lua:9-19,63
    if type(list) == "table" then
        for _, f in pairs(list) do
            if type(f) == "table" and f.Name and type(f.Price) == "number" then map[f.Name] = f.Price end
        end
    end
    if next(map) then Fruit.cache, Fruit.cacheAt = map, os.clock() end
    return map
end

-- Dua trai nay cho Trevor duoc khong. Khong ro gia thi coi nhu KHONG.
function Fruit.ok(name)
    local price = name and Fruit.prices()[name]
    if not price or Cfg.trevorKeep[name] or Fruit.refused[name] then return false, price end
    return price >= Cfg.trevorMinFruit and price <= Cfg.trevorMaxFruit, price
end

-- Trai dang cam tren tay / trong balo (EatFruit.lua:251-265: tool co EatRemote + OriginalName).
function Fruit.held()
    local out = {}
    for _, t in ipairs(U.tools()) do
        if t:GetAttribute("OriginalName") and t:FindFirstChild("EatRemote", true) then
            table.insert(out, t)
        end
    end
    return out
end

-- Trai trong kho (Inventory_RemoteUtil.lua:163-185, 493-567).
function Fruit.stored()
    local svc, conf, out = R.req("ItemReplicationService"), R.req("ItemConfig"), {}
    if not svc or not conf or not svc.IsInitialized then return out end
    local ok, items = pcall(function() return svc:GetItems(svc.KEYS.QUANTITY) end)
    if not ok or type(items) ~= "table" then return out end
    for _, it in pairs(items) do
        pcall(function()
            local idx = it.Value > 0 and conf.match(it.ItemId):unwrap().Index
            if idx and idx.IdType == "PhysicalMoveset" then table.insert(out, idx.StorageKey) end
        end)
    end
    return out
end

-- Co trai nao dua duoc cho Trevor khong (trong nguoi hoac trong kho).
function Fruit.any()
    for _, t in ipairs(Fruit.held()) do
        if Fruit.ok(t:GetAttribute("OriginalName")) then return true end
    end
    for _, key in ipairs(Fruit.stored()) do
        if Fruit.ok(key) then return true end
    end
    return false
end

function Fruit.store(tool)
    local name = tool:GetAttribute("OriginalName")
    U.hold(tool)
    local res = R.commF("StoreFruit", name, tool)          -- so = kho day (EatFruit.lua:267)
    log("cat", name, "vao kho ->", res)
    task.wait(0.5)
    return res == true
end

-- Mua mot trai ngau nhien o Zioles (GachaClient.lua:36-54). true = vua mua duoc.
function Fruit.roll()
    HUB.nextRoll = os.clock() + 600
    if not Npc.go("Blox Fruit Gacha") then return false end
    local rf = R.net("RF/GachaNetworkRF")
    local info = R.invoke(rf, 20, { Context = "Check", BoxName = "ZiolesGacha", SpokeNPC = "Blox Fruit Gacha" })
    local price = type(info) == "table" and type(info.Price) == "table" and tonumber(info.Price.Value) or nil
    local beli = U.data("Beli") or 0
    if not price or beli < price then
        log("chua mua duoc trai: gia", price, "| Beli", beli)
        return false
    end
    local ok, extra = R.invoke(rf, 20, { Context = "Purchase", BoxName = "ZiolesGacha" })
    if not ok then
        log("mua trai that bai:", type(extra) == "table" and extra.ErrorMessage or extra)
        HUB.nextRoll = os.clock() + 1800
        return false
    end
    HUB.nextRoll = os.clock() + 7230
    task.wait(3)
    for _, t in ipairs(Fruit.held()) do log("mua duoc trai:", t:GetAttribute("OriginalName")) end
    return true
end

-- Bao dam trong tay chi con trai dua duoc cho Trevor. Tra ve ten trai, hoac nil.
function Fruit.ready()
    local good = nil
    for _, t in ipairs(Fruit.held()) do
        local name = t:GetAttribute("OriginalName")
        if Fruit.ok(name) and not good then
            good = t
        elseif not Fruit.store(t) then
            -- Khong biet Trevor lay trai nao, nen con trai khac trong nguoi thi khong dua.
            log("con giu", name, "ma kho day -> khong dua gi cho Trevor")
            return nil
        end
    end
    if good then
        U.hold(good)
        return good:GetAttribute("OriginalName")
    end
    local best, bestPrice = nil, math.huge
    for _, key in ipairs(Fruit.stored()) do
        local ok, price = Fruit.ok(key)
        if ok and price < bestPrice then best, bestPrice = key, price end
    end
    if not best then return nil end
    log(string.format("lay %s (%.0f Beli) ra khoi kho de dua Trevor", best, bestPrice))
    R.commF("LoadFruit", best)                             -- Inventory_RemoteUtil.lua:567
    local t0 = os.clock()
    while alive() and os.clock() - t0 < 5 do
        for _, t in ipairs(Fruit.held()) do
            if t:GetAttribute("OriginalName") == best then
                U.hold(t)
                return best
            end
        end
        task.wait(0.2)
    end
    return nil
end

---------------------------------------------------------------------
-- 11. VIEC PHU: Buso, code, stat, team, anti-AFK
---------------------------------------------------------------------
HUB.usedCodes = HUB.usedCodes or {}
HUB.styleAt = HUB.styleAt or {}        -- vo -> luc duoc thu mua lai

-- Vo mua duoc chi bang Beli, manh nhat truoc. Electro (17.3) con doi Lightning Bolt nen de bam tay.
-- Water Kung-fu: thay o Underwater City va o Lv 296 thi khong chiu day (log 27/12/2026 22:37:42), nen doi toi
-- Lv 375, luc hub von di xuong do lam FishmanQuest.
Shop.styles = {
    -- Vo doi mastery hoac nguyen lieu: hoi NPC truoc (tham so true). 3 hoac mot cau chu = chua duoc (DialoguesList.lua:2598-2937,
    -- NPCs_TalonTeacher.lua). Tat ca can them 5.000 Fragment.
    { key = "sanguineart", name = "Sanguine Art", cost = 5000000, frag = 5000, npc = "Shafi", cmd = "BuySanguineArt", ask = true, level = 1500 },
    { key = "dragontalon", name = "Dragon Talon", cost = 3000000, frag = 5000, npc = "Uzoth", cmd = "BuyDragonTalon", ask = true, level = 1500 },
    { key = "godhuman", name = "Godhuman", cost = 5000000, frag = 5000, npc = "Ancient Monk", cmd = "BuyGodhuman", ask = true, level = 1500 },
    { key = "sharkmankarate", name = "Sharkman Karate", cost = 2500000, frag = 5000, npc = "Sharkman Teacher", cmd = "BuySharkmanKarate", ask = true, level = 700 },
    { key = "electricclaw", name = "Electric Claw", cost = 3000000, frag = 5000, npc = "Previous Hero", cmd = "BuyElectricClaw", ask = true, level = 1500 },
    { key = "deathstep", name = "Death Step", cost = 2500000, frag = 5000, npc = "Phoeyu, the Reformed", cmd = "BuyDeathStep", ask = true, level = 700 },
    { key = "superhuman", name = "Superhuman", cost = 3000000, npc = "Martial Arts Master", cmd = "BuySuperhuman", ask = true, level = 700 },
    { key = "fishmankarate", name = "Water Kung-fu", cost = 750000, npc = "Water Kung-fu Teacher",
        cmd = "BuyFishmanKarate", check = "CheckFishmanKarate", level = 375 },
    { key = "blackleg", name = "Dark Step", cost = 150000, npc = "Dark Step Teacher", cmd = "BuyBlackLeg" },
}

-- Vo dang mua nhat luc nay, kem sat thuong goc moi don cua vo dang co va vo moi. nil = khong mua gi. Chi tinh
-- thay bay thang toi duoc: mua vo la viec phu, khong dang de chui qua mot cong co the khong mo lai (ban 2.0 ket).
function Shop.nextStyle()
    local cur, beli = nil, U.data("Beli") or 0
    for _, t in ipairs(U.tools()) do
        if t.ToolTip == "Melee" then cur = Fight.power(t) end
    end
    -- Khong biet vo dang co manh co nao, hoac nguoi dung vua tu chon vo: dung thay.
    if not cur or HUB.ownStyle or Cfg.weaponType ~= "Melee" then return nil end
    for _, s in ipairs(Shop.styles) do
        local power = Fight.power(s.key)
        if power and power >= cur * Cfg.styleGain and beli >= s.cost
            and (U.data("Fragments") or 0) >= (s.frag or 0) and U.level() >= (s.level or 1)
            and os.clock() > (HUB.styleAt[s.key] or 0) and Npc.find(s.npc, true) then
            return s, cur, power
        end
    end
    return nil
end

-- Hoi thay truoc khi mua. Previous Hero (4): bat dau roi phai toi Mansion trong 30 giay, xong quay lai.
function Shop.ready(s)
    if not s.ask then return true end
    local r = R.commF(s.cmd, true)
    if r == 4 and s.key == "electricclaw" and Map.find("Mansion") then
        R.commF(s.cmd, "Start")
        Nav.go(Map.find("Mansion") + Vector3.new(0, 5, 0), nil, 10)
        task.wait(1)
        if Npc.go(s.npc) then r = R.commF(s.cmd, true) end
    end
    if type(r) == "string" or r == 3 or r == 4 then
        log(s.npc, "chua day " .. s.name .. ":", r)
        return false
    end
    return true
end

-- Viec phai bay di lam, chi goi giua hai quest. true = vua di lam xong mot viec.
function Shop.errand()
    local now, ch = os.clock(), LP.Character
    if on("buyBuso") and not HUB.hasBuso and now > (HUB.busoRetry or 0)
        and ch and not ch:HasTag("Buso") and (U.data("Beli") or 0) >= 25000
        and Npc.find("Ability Teacher", true) then
        HUB.busoRetry = now + 300
        S.step = "mua Buso"
        local there, spot = Npc.go("Ability Teacher")
        if there then
            local r = R.commF("BuyHaki", "Buso")          -- 1 hoc duoc, 0 thieu tien, 2 da biet
            log("mua Buso ->", r)
            HUB.hasBuso = r == 1 or r == 2
            -- Thay o Frozen Village co the con bi dong bang (NOTES muc 6): lan sau toi thay o dao khac.
            if not HUB.hasBuso and spot then spot.bad = now + 7200 end
        end
        return true
    end
    local s, old, new = nil, nil, nil
    if on("buyStyle") then s, old, new = Shop.nextStyle() end
    if s then
        HUB.styleAt[s.key] = now + 600                    -- khong toi duoc thi 10 phut sau thu lai
        S.step = "mua vo " .. s.name
        if Npc.go(s.npc) then
            HUB.styleAt[s.key] = now + 7200               -- hoi roi ma khong duoc thi lau moi hoi lai
            -- Client goc cung hoi CheckFishmanKarate truoc (DialoguesList.lua:2434).
            local r = "NPC chua chiu day"
            if (not s.check or R.commF(s.check)) and Shop.ready(s) then r = R.commF(s.cmd) end
            log(string.format("mua vo %s -> %s | sat thuong goc moi don %.1f -> %.1f", s.name, tostring(r), old, new))
            if r == 1 then Quest.timing = {} end          -- so giay da do la cua vo cu
        end
        return true
    end
    local spot, _, cut = nil, nil, false
    if on("rollFruit") and now > (HUB.nextRoll or 0) then spot, _, cut = Npc.find("Blox Fruit Gacha", true) end
    if on("rollFruit") and now > (HUB.nextRoll or 0) and (spot or not cut) then
        S.step = "mua trai ngau nhien"
        if Fruit.roll() then
            for _, t in ipairs(Fruit.held()) do Fruit.store(t) end
        end
        return true
    end
    return false
end

-- Vo va Haki de bam tay: { ten, NPC, lenh, tham so }, key = ten vo trong WeaponData.
Shop.goods = {
    { "Geppo - 10.000", "Ability Teacher", "BuyHaki", "Geppo" },
    { "Buso - 25.000", "Ability Teacher", "BuyHaki", "Buso" },
    { "Soru - 100.000", "Ability Teacher", "BuyHaki", "Soru" },
    { "Dark Step - 150.000", "Dark Step Teacher", "BuyBlackLeg", key = "blackleg" },
    { "Electro - 500.000", "Mad Scientist", "BuyElectro", key = "electro" },
    { "Water Kung-fu - 750.000", "Water Kung-fu Teacher", "BuyFishmanKarate", key = "fishmankarate" },
    { "Superhuman - 3.000.000", "Martial Arts Master", "BuySuperhuman", key = "superhuman" },
    { "Death Step", "Phoeyu, the Reformed", "BuyDeathStep", key = "deathstep" },
    { "Sharkman Karate", "Sharkman Teacher", "BuySharkmanKarate", key = "sharkmankarate" },
    { "Electric Claw", "Previous Hero", "BuyElectricClaw", key = "electricclaw" },
    { "Dragon Talon", "Uzoth", "BuyDragonTalon", key = "dragontalon" },
    { "Godhuman", "Ancient Monk", "BuyGodhuman", key = "godhuman" },
    { "Sanguine Art", "Shafi", "BuySanguineArt", key = "sanguineart" },
    -- DialoguesList.lua:2139-2147, 1975-1995, 2046-2060. Hai nguoi ban sau khong phai luc nao cung co mat.
    { "Instinct - 750.000", "Instinct Teacher", "KenTalk", "Buy", said = { [0] = "hoc duoc" }, other = "thieu tien hoac chua du dieu kien" },
    { "Kiem huyen thoai - 2.000.000", "Legendary Sword Dealer", "LegendarySwordDealer", "2",
        said = { [0] = "thieu tien", [1] = "mua duoc", [2] = "da co roi" }, other = "nguoi ban het hang" },
    { "Mau Haki", "Barista Cousin", "ColorsDealer", "2",
        said = { [0] = "thieu tien", [1] = "hoc duoc", [2] = "da biet roi" }, other = "het hang" },
}

-- Ma tra ve cua lenh mua (DialoguesList.lua:1078-2960, Library.lua:586-610). Rieng Electro co bo ma
-- khac (DialoguesList.lua:2352-2379).
Shop.said = { [0] = "thieu tien", [1] = "hoc duoc", [2] = "da biet roi", [3] = "chua du dieu kien (mastery...)" }
Shop.saidElectro = { [0] = "can mot Lightning Bolt: nhan nhiem vu cua Mad Scientist roi di qua dam may den",
    [1] = "hoc duoc", [2] = "da biet roi", [3] = "thieu tien", [4] = "dang danh nhau, bam lai sau" }

-- Mua mon nguoi dung vua bam (Shop.want). Vong lap chinh goi, nen dang farm cung bam duoc.
function Shop.buy()
    local g = Shop.want
    S.step = "mua " .. g[1]
    if g.fn then                    -- viec bam tay khac mua do (ren vu khi)
        local ok, r = pcall(g.fn)
        Shop.want = nil
        g.done(ok and r or "Bị lỗi: " .. tostring(r))
        return
    end
    local res = "khong toi duoc NPC " .. g[2] .. " (o sea khac?)"
    if Npc.go(g[2]) then
        local r = R.commF(g[3], g[4])
        res = (g.said or g[3] == "BuyElectro" and Shop.saidElectro or Shop.said)[r] or g.other or "server tra ve " .. tostring(r)
        if r == 1 and g.key then
            Quest.timing = {}
            HUB.ownStyle = true
            res = res .. " (ban tu chon vo: hub khong tu thay vo nua toi khi vao server moi)"
        end
    end
    log("mua", g[1], "->", res)
    Shop.want = nil
end

-- Giay 2x EXP con lai (ExpBar.lua:65-79).
function Shop.boost()
    local dur, at = LP:GetAttribute("ExpBoost"), LP:GetAttribute("ExpBoostTick")
    if type(dur) ~= "number" or type(at) ~= "number" then return 0 end
    return math.max(0, dur - (tick() - at))
end

function Shop.redeem(code)
    local res = R.invoke(Remotes and Remotes:FindFirstChild("Redeem"), 20, code)
    log("code", code, "->", res)                          -- CodeDialog.lua:200-203
    return res
end

local function every(sec, fn)
    task.spawn(function()
        local last, saidAt = nil, 0
        while alive() do
            local ok, err = pcall(fn)
            -- Loi lap lai moi nua giay thi mot phut moi ghi mot lan, keo troi het nhat ky.
            if not ok and (err ~= last or os.clock() - saidAt > 60) then
                last, saidAt = err, os.clock()
                log("loi vong phu:", err)
            end
            task.wait(sec)
        end
    end)
end

-- Tung code mot, het gio cai truoc moi nhap cai sau; chi nhap khi dang danh de khong phi.
every(3, function()
    if not on("codes") or S.phase ~= "danh" or Shop.boost() > 1 then return end
    for _, code in ipairs(Cfg.expCodes) do
        if not HUB.usedCodes[code] then
            HUB.usedCodes[code] = true
            if Shop.redeem(code) == "SUCCESS!" then task.wait(8) end
            return
        end
    end
end)

-- Instinct: tu ne don trong luc danh. Lam dung nhu phim E cua game (Observation.lua:98-131): doi co cua OM roi bao server.
-- Het luot ne thi server tat, 5 giay sau moi bat lai duoc.
every(2, function()
    local ch, om = LP.Character, R.Global and R.Global.OM
    if not on("ken") or S.phase ~= "danh" or not ch or not ch:HasTag("Ken") or ch:FindFirstChild("KenDisabled") then return end
    local ev = Remotes and Remotes:FindFirstChild("CommE")
    if type(om) ~= "table" or om.active or not ev or os.clock() - (S.kenAt or -9) < 6 then return end
    S.kenAt = os.clock()
    U.apart(function() om:setActive(true) end)
    if om.active then ev:FireServer("Ken", true) end
end)

-- Dung chieu: bam phim that, game tu lo hoi chieu. Huong chieu theo con tro chuot nen chieu ban xa co the truot.
do
    local i, KEYS = 0, { "Z", "X", "C", "V" }
    every(1.2, function()
        if not on("skills") or not U.running() or S.phase ~= "danh" then return end
        i = i % #KEYS + 1
        local vim, key = game:GetService("VirtualInputManager"), Enum.KeyCode[KEYS[i]]
        vim:SendKeyEvent(true, key, false, game)
        task.wait(0.1)
        vim:SendKeyEvent(false, key, false, game)
    end)
end

-- Buso la lenh bat/tat (Aura.lua:16-21): chi goi khi da hoc va dang tat.
every(2, function()
    local ch = LP.Character
    if on("buso") and ch and ch:HasTag("Buso") and not ch:FindFirstChild("HasBuso") then
        R.commF("Buso")
    end
end)

-- AddPoint(ten stat, so diem) -- StatsMenu.lua:182.
every(0.5, function()
    local pts = on("stats") and U.data("Points") or 0
    if pts <= 0 then return end
    local cap = LP:GetAttribute("LevelCap") or 2800       -- Util_LevelCap_CONSTANTS.lua:3
    local owed = S.defOwed or 0
    local first, second = Cfg.statKey, Cfg.statKey2
    if owed > 0 then first, second = second, first end
    for _, key in ipairs({ first, second }) do
        local v = U.path(LP, "Data", "Stats", key, "Level")
        local room = v and cap - v.Value or 1
        if room > 0 then
            local n = math.min(pts, Cfg.statAmount, room)
            R.commF("AddPoint", key, n)
            if owed > 0 then S.defOwed = owed - n end
            return
        end
    end
end)

every(3, function()
    if on("team") and LP.Team == nil
        and (LP:GetAttribute("TeamSelectReady") or os.clock() - bootAt > 35) then
        log("chon team", Cfg.team)
        R.commF("SetTeam2", Cfg.team)                     -- TeamSelect.lua:346
        task.wait(5)
    end
end)

track(LP.Idled:Connect(function()
    if not on("antiAfk") then return end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end))

do
    local function hook(ch)
        local hum = ch:WaitForChild("Humanoid", 15)
        if hum then
            track(hum.Died:Connect(function()
                S.deaths = S.deaths + 1
                S.defOwed = (S.defOwed or 0) + Cfg.defPerDeath
                if Farm.cycle then Farm.cycle.dirty = true end
                log("chet lan", S.deaths, "| dang:", S.status)
            end))
        end
    end
    if LP.Character then task.spawn(hook, LP.Character) end
    track(LP.CharacterAdded:Connect(hook))
end

---------------------------------------------------------------------
-- 12. CHAY LAI SAU KHI DOI SEA
---------------------------------------------------------------------
-- Ma nap lai, hoac nil + ly do. Khong co file trong workspace (chay bang link) thi nap lai tu link phat hanh.
Reload.link = "https://raw.githubusercontent.com/phathoang004/pull-a-seed/main/BloxFruits/BloxFruits.lua"
function Reload.code()
    if Cfg.loader ~= "" then return Cfg.loader end
    local ok, src = pcall(function() return isfile(Cfg.reloadFile) and readfile(Cfg.reloadFile) end)
    if not ok or not src then return 'loadstring(game:HttpGet("' .. Reload.link .. '"))()' end
    if not src:find('VERSION = "' .. VERSION .. '"', 1, true) then
        return nil, "file " .. Cfg.reloadFile .. " la ban cu, hay chep lai"
    end
    return string.format("loadstring(readfile(%q))()", Cfg.reloadFile)
end

function Reload.queue()
    local f = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)
    return type(f) == "function" and f or nil
end

-- Dat san de hub tu chay lai o server moi. Chi dat mot lan, dat hai lan la chay hai ban.
function Reload.arm()
    if HUB.queued then return true end
    local f = Reload.queue()
    if not f then return false, "executor khong co queue_on_teleport" end
    local code, why = Reload.code()
    if not code then return false, why end
    local keep = {}
    for k, v in pairs(Cfg) do keep[k] = v end
    keep.autoStart = ON.kaitun == true
    local ok, err = pcall(f, "getgenv().BloxFruitsConfig = game:GetService('HttpService'):JSONDecode([==["
        .. HttpService:JSONEncode(keep) .. "]==])\n" .. code)
    HUB.queued = ok
    return ok, err
end

function Reload.state()
    if not Reload.queue() then return "KHONG tu chay lai duoc: executor thieu queue_on_teleport" end
    local code, why = Reload.code()
    return code and "Doi sea xong hub se tu chay lai" or "Doi sea xong phai tu bat lai: " .. why
end

-- Server doi sea giup minh (hoac nguoi choi tu doi server) thi van kip dat lai.
pcall(function()
    track(LP.OnTeleport:Connect(function()
        if ON.kaitun then Reload.arm() end
    end))
end)

---------------------------------------------------------------------
-- 13. KAITUN -- mo Sea 2, mo Sea 3
--     Moi buoc tra ve: ban (bool), ten buoc, so giay doi neu khong ban.
--     ban = false nghia la "chua lam duoc, cu farm tiep".
--     Tien do luon hoi server, khong nho trong script: chay lai giua chung van dung cho.
---------------------------------------------------------------------
Kai.nextTry = 0
Kai.repeats = 0

-- Bay toi boss va danh. place: noi boss hay o, dung khi khong thay marker.
-- off: het muon danh nua chua (tat cong tac, chon boss khac). Bam mua do thi luon ngung danh de di mua.
function Kai.boss(name, place, off)
    local m, spot = Boss.find(name)
    if not m and Boss.worth(name, place) then
        Boss.visitAt[name] = os.clock()
        S.phase, S.status = "bay", "toi cho cua " .. name
        Nav.go((spot or place) + Vector3.new(0, 25, 0), nil, 12)
        local t0 = os.clock()
        while U.running() and not m and os.clock() - t0 < 5 do
            task.wait(0.25)
            m = Boss.find(name)
        end
    end
    if not m then
        Kai.waiting = { name = name, place = place }
        return false, "cho " .. name .. " song lai (van farm)", 20
    end
    Nav.go(U.posOf(m) + Vector3.new(0, 25, 0), nil, 15)
    log("danh boss", m.Name)
    local r = Fight.kill(m, Cfg.bossTimeout, function() return Shop.want ~= nil or (off ~= nil and off()) end)
    S.target = nil
    log("boss", name, "->", r)
    if r == "khong an" or r == "het gio" then return false, "chua ha duoc " .. name, 120 end
    task.wait(2)        -- cho server ghi tien do
    return true, "danh " .. name, nil, r == "chet"
end

------------------------------ SEA 1 -> SEA 2 -----------------------
-- Thu tu va gia tri tra ve: DialoguesList.lua:638-701, DressQuestPro.lua:47-96.
function Kai.detective()
    if not Npc.go("Military Detective", "Prison") then return false, "tim Military Detective", 120 end
    local r = R.commF("DressrosaQuestProgress", "Detective")
    log("Military Detective ->", r)
    task.wait(1)
    return true, "noi chuyen Military Detective"
end

function Kai.useKey()
    local key = nil
    for _, t in ipairs(U.tools()) do
        if t.Name == "Key" then key = t end
    end
    if not key then return Kai.detective() end      -- mat chia: hoi lai
    local door = U.path(workspace, "Map", "Ice", "Door")
    if not door then
        Nav.go(Map.find("Frozen Village") or Vector3.new(1394, 39, -1322), nil, 20)
        task.wait(2)
        door = U.path(workspace, "Map", "Ice", "Door")
        if not door then return false, "khong thay cua o Frozen Village", 120 end
    end
    U.hold(key)
    task.wait(1.5)                                  -- script game do Key moi 1s (DressQuestPro.lua:59-63)
    S.phase, S.status = "bay", "mang chia khoa toi cua"
    Nav.go(door.Position, nil, 2)
    U.hold(key)
    task.wait(2)
    local p = R.commF("DressrosaQuestProgress")
    if not (type(p) == "table" and p.UsedKey) then
        log("cham cua khong an, goi UseKey truc tiep ->", R.commF("DressrosaQuestProgress", "UseKey"))
    end
    return true, "mo cua bang chia khoa"
end

function Kai.sea2()
    local p = R.commF("DressrosaQuestProgress")
    if type(p) ~= "table" then return false, "server khong tra tien do Sea 2", 120 end
    Kai.flags2 = p
    if not p.TalkedDetective then return Kai.detective() end
    if not p.UsedKey then return Kai.useKey() end
    if not p.KilledIceBoss then
        local door = U.path(workspace, "Map", "Ice", "Door")
        return Kai.boss("Ice Admiral", door and door.Position or Map.find("Frozen Village"))
    end
    return Kai.travel(2)
end

------------------------------ SEA 2 -> SEA 3 -----------------------
-- Bartilo: 50 Swan Pirate -> Jeremy -> 8 tam da (DialoguesList.lua:841-860, BartiloQuestPro.lua).
function Kai.bartilo()
    local b = R.commF("BartiloQuestProgress")
    if type(b) ~= "table" then return false, "server khong tra tien do Bartilo", 120 end
    Kai.flags3 = b
    if not b.KilledBandits then
        local a = Quest.active()
        if a and a.internal == "BartiloQuest" then
            Farm.work(a)
            return true, "Bartilo: 50 Swan Pirate", 0
        end
        if a then Quest.abandon("nhuong cho nhiem vu Bartilo") end
        if not Npc.go("Bartilo", "Caf") then return false, "tim Bartilo", 120 end
        log("Bartilo ->", R.commF("BartiloQuestProgress", "Bartilo"))
        log("StartQuest(BartiloQuest, 1) ->", R.commF("StartQuest", "BartiloQuest", 1))
        task.wait(1)
        return true, "nhan nhiem vu Bartilo"
    end
    if not b.KilledSpring then return Kai.boss("Jeremy", Map.find("Kingdom of Rose")) end
    if not b.DidPlates then return Kai.plates() end
    return false, "Bartilo da xong", 60
end

-- Cham 8 tam da dung thu tu 1 -> 8, di vong tren cao de khong cham nham (BartiloQuestPro.lua:72-141).
function Kai.plates()
    local box, list, have = U.path(workspace, "Map", "Dressrosa", "BartiloPlates"), {}, 0
    for _, p in ipairs(box and box:GetChildren() or {}) do
        local n = tonumber(p.Name:match("%d+"))
        if n and p:IsA("BasePart") and not list[n] then list[n], have = p, have + 1 end
    end
    if have < 8 then
        Nav.go((Map.find("Colosseum") or Map.find("Kingdom of Rose") or U.pos()) + Vector3.new(0, 60, 0), nil, 30)
        task.wait(2)
        return true, "tim 8 tam da"
    end
    for i = 1, 8 do
        S.phase, S.status = "bay", "cham tam da " .. i
        local at = list[i].Position
        Nav.go(at + Vector3.new(0, 25, 0), nil, 2)
        Nav.go(at + Vector3.new(0, 1, 0), nil, 1)
        task.wait(0.4)
        Nav.go(at + Vector3.new(0, 25, 0), nil, 2)
        if not U.running() then return false, "dung", 5 end
    end
    task.wait(2)
    local b = R.commF("BartiloQuestProgress")
    if not (type(b) == "table" and b.DidPlates) then
        log("cham da khong an, goi DidPlates truc tiep ->", R.commF("BartiloQuestProgress", "DidPlates"))
    end
    return true, "cham 8 tam da"
end

-- Trevor mo phong Don Swan, doi mot trai dat tien (NPCs_Trevor.lua:31-80).
function Kai.trevor()
    if Kai.needBartilo then
        local busy, step, wait = Kai.bartilo()
        if step ~= "Bartilo da xong" then return busy, step, wait end
        Kai.needBartilo = false
    end
    -- Da biet ong doi trai ma trong tay lan trong kho deu khong co: khoi bay toi hoi lai.
    if Kai.needFruit and not Fruit.any() then
        local rolled = Cfg.trevorRoll and os.clock() > (HUB.nextRoll or 0) and Fruit.roll()
        if not Fruit.any() then
            if rolled then Fruit.ready() end        -- cat trai vua mua vao kho
            return false, string.format("thieu trai %.1f-%.1f trieu cho Trevor (van farm)",
                Cfg.trevorMinFruit / 1e6, Cfg.trevorMaxFruit / 1e6), 600
        end
    end
    if not Npc.go("Trevor", "Kingdom of Rose") then return false, "tim Trevor", 120 end
    local r = R.commF("TalkTrevor", "1")
    log("Trevor ->", r)
    if not r then
        Kai.needBartilo = true
        return true, "Trevor tu choi, lam Bartilo truoc"
    end
    if r == 0 then return true, "Trevor da nhan trai" end
    if r ~= 1 and r ~= 2 then
        R.commF("TalkTrevor", "2")
        return true, "noi chuyen voi Trevor"
    end

    Kai.needFruit = true
    local name = Fruit.ready()
    if not name then return true, "Trevor doi trai" end
    if R.commF("TalkTrevor", "1") ~= 2 then
        log("Trevor khong nhan", name)
        Fruit.refused[name] = true
        return true, "Trevor che " .. name
    end
    log("DUA", name, "CHO TREVOR ->", R.commF("TalkTrevor", "3"))
    return true, "dua trai cho Trevor"
end

function Kai.donSwan()
    -- Nho cua sau lan dau thay: bay di xa thi map co the bi go, khong tim lai duoc.
    Kai.swanDoor = Nav.portal("phong Don Swan") or Kai.swanDoor
    if not Kai.swanDoor then
        local rose = Map.find("Kingdom of Rose")
        if rose then Nav.go(rose + Vector3.new(0, 150, 0), nil, 20) end
        task.wait(2)
        Kai.swanDoor = Nav.portal("phong Don Swan")
        if not Kai.swanDoor then return false, "khong thay cua phong Don Swan", 300 end
    end
    local door, me = Kai.swanDoor, U.pos()
    if Boss.worth("Don Swan", door.to) and me and (me - door.to).Magnitude > 400 then
        if not Nav.cross(door, U.running) then return false, "chua vao duoc phong Don Swan", 120 end
    end
    local busy, step, wait, dead = Kai.boss("Don Swan", door.to)
    if dead then HUB.swanDead = true end
    return busy, step, wait
end

function Kai.indra()
    local m = Boss.find("rip_indra")
    if not m then
        if not Npc.go("King Red Head", "Kingdom of Rose") then return false, "tim King Red Head", 120 end
        log("ZQuestProgress Begin ->", R.commF("ZQuestProgress", "Begin"))
        Nav.stop()       -- server co the tu dua nhan vat di: dung keo nguoc lai
        S.status = "cho rip_indra xuat hien"
        local t0 = os.clock()
        while U.running() and not m and os.clock() - t0 < 30 do
            task.wait(0.5)
            m = Boss.find("rip_indra")
        end
        if not m then return true, "goi rip_indra" end
    end
    local r = Fight.kill(m, Cfg.bossTimeout)
    S.target = nil
    log("rip_indra ->", r)
    task.wait(3)
    return true, "danh rip_indra"
end

-- DialoguesList.lua:943-970: 1 = xong, 0 = san sang, con lai = chua du dieu kien.
function Kai.sea3()
    local z = R.commF("ZQuestProgress", "Check")
    if z == 1 then return Kai.travel(3) end
    if z == 0 then return Kai.indra() end
    local un = R.commF("GetUnlockables")
    Nav.swanOpen = type(un) == "table" and un.FlamingoAccess and true or false
    if not Nav.swanOpen then return Kai.trevor() end
    if HUB.swanDead then
        -- Ha Don Swan roi ma van bi tu choi: thu lam not chuoi Bartilo.
        local busy, step, wait = Kai.bartilo()
        if step ~= "Bartilo da xong" then return busy, step, wait end
        HUB.swanDead = false
    end
    return Kai.donSwan()
end

------------------------------ ELITE (Sea 3) ------------------------
-- NPC tra ve mot cau chu, khong phai ma so (DialoguesList.lua:5061-5073). Ten ba con: LocalizationData enemies-and-bosses.
-- CHUA XAC MINH: quest Elite co di qua QuestUpdate nhu quest thuong khong. Khong co thi hub tu tim con do ma danh.
Elite.names = { "Deandre", "Diablo", "Urban" }
Elite.nextAsk = 0
Elite.blindAt = 0      -- khong thay con nao song: lau lau van hoi mot lan, vi "marker = dang song" moi la suy luan

function Elite.find()
    for _, name in ipairs(Elite.names) do
        local m, spot = Boss.find(name)
        if m or spot then return name end
    end
    return nil
end

function Elite.is(mob)
    for _, name in ipairs(Elite.names) do
        if type(mob) == "string" and mob:sub(1, #name) == name then return true end
    end
    return false
end

-- true = vua lam mot viec cho Elite. a: quest dang giu, chi xen vao khi khong co quest thuong.
function Elite.step(a)
    if R.sea() ~= 3 then return false end
    if a and Elite.is(a.mob) then
        S.step, Elite.doing = "danh Elite " .. a.mob, a.mob
        Farm.work(a)
        return true
    end
    if a and not (a.unknown and Elite.asked and os.clock() - Elite.asked < 600) then return false end
    if Elite.doing and not a then
        log("quest Elite " .. Elite.doing .. " da het (xong hoac bi bo)")
        Elite.doing = nil
    end
    local now, name = os.clock(), Elite.find()
    if not a and (now < Elite.nextAsk or (not name and now < Elite.blindAt)) then return false end
    if not a then
        Elite.nextAsk, Elite.blindAt = now + 300, now + 1200
        if not Npc.find("Elite Hunter", true) then return false end
        S.step = "nhan nhiem vu Elite Hunter"
        if not Npc.go("Elite Hunter") then return true end
        local said = tostring(R.commF("EliteHunter"))
        log("Elite Hunter -> " .. said .. " | dang song: " .. tostring(name))
        -- Log that 30/12/2026: "... news about Deandre roaming around ... last seen near Floating Turtle." ma khong co marker nao.
        local isle = said:match("last seen near (.-)%.")
        for _, n in ipairs(Elite.names) do
            if isle and said:find(n, 1, true) then Farm.seen[n] = Map.find(isle) end
        end
        Elite.count = tonumber(R.commF("EliteHunter", "Progress")) or Elite.count
        Elite.asked = os.clock()
        local t0 = os.clock()
        while U.running() and not Quest.active() and os.clock() - t0 < 2 do task.wait(0.1) end
        a = Quest.active()
        if a and Elite.is(a.mob) then return true end
    end
    if a and a.unknown then Quest.abandon("quest Elite khong doc duoc, danh thang con Elite") end
    if name then
        S.step = "danh Elite " .. name
        Kai.boss(name)
    end
    return true
end

------------------------------ RAID (Lv 1100, Sea 2 va 3) ----------
-- Mua chip: DialoguesList_RaidChip.lua:52-68, gia va thoi gian cho: Raids.lua:3-5. Dang o trong raid: attribute
-- IslandRaiding (Effect_Receiver.lua:39-45) hoac dong ho RaidTimer (RaidStatus.lua:118-133).
-- CHUA XAC MINH: ten nut "RaidSummon2" va ten dao "Island 1".."Island 5" khong co trong dump. Hub tim luc chay, khong thay
-- thi ghi ra log roi farm tiep.
Raid.nextTry, Raid.ignore, Raid.goodAt, Raid.info = 0, 0, 0, "chua chay"

function Raid.inside()
    if os.clock() < Raid.ignore then return false end
    for _, o in ipairs({ LP, LP.Character }) do
        local v = o and o:GetAttribute("IslandRaiding")
        if v and v ~= "" and v ~= 0 then return true end
    end
    local timer = U.path(LP, "PlayerGui", "Main", "TopHUDList", "RaidTimer")
    return timer ~= nil and timer.Visible == true
end

-- Dao co so lon nhat quanh day: dao sau chi hien ra khi dao truoc da sach.
function Raid.island()
    local loc, me, best, top = U.path(workspace, "_WorldOrigin", "Locations"), U.pos(), nil, 0
    for _, c in ipairs(loc and me and loc:GetChildren() or {}) do
        local n, p = tonumber(c.Name:match("^Island (%d)$")), U.posOf(c)
        if n and n > top and p and (p - me).Magnitude < 4500 then best, top = p, n end
    end
    return best, top
end

function Raid.fight()
    if not Raid.started then
        Raid.started, Raid.goodAt = true, os.clock()
        log("da vao raid")
    end
    S.step, Raid.info = "danh raid", "dang danh"
    local m = Farm.mobs(nil, 1500)[1]
    if m then
        local r = Fight.kill(m, 60, function() return not Raid.inside() end, m.Name)
        S.target = nil
        S.kills = S.kills + Fight.reap() + (r == "chet" and 1 or 0)
        if r == "chet" then Raid.goodAt = os.clock() else Farm.skip[m] = os.clock() + 5 end
        return
    end
    local at, n = Raid.island()
    S.phase, S.status = "cho", "cho quai raid" .. (n > 0 and " o dao " .. n or "")
    if at and (at - U.pos()).Magnitude > 80 then
        S.phase = "bay"
        Nav.go(at + Vector3.new(0, 60, 0), function() return U.running() and Farm.mobs(nil, 300)[1] == nil end, 20)
    else
        Nav.rest()
        task.wait(0.3)
    end
    S.goodAt = os.clock()
    if os.clock() - Raid.goodAt > 120 then
        log("trong raid ma 2 phut khong co quai nao: quay lai farm")
        Raid.ignore, Raid.started = os.clock() + 600, nil
    end
end

-- Het raid duoc dua toi Mysterious Entity (NPCs_MysteriousEntity.lua:20-95): 0 = khong noi duoc, 1 = trai nay chua
-- thuc tinh duoc, bang = chieu ke tiep va gia Fragment.
function Raid.after()
    Raid.started, Raid.info = nil, "vua xong"
    local p, t0 = nil, os.clock()
    while U.running() and not p and os.clock() - t0 < 8 do
        task.wait(0.5)
        p = Npc.find("Mysterious Entity", true)
        if p and U.pos() and (p - U.pos()).Magnitude > 1500 then p = nil end
    end
    log("het raid", p and "| thay Mysterious Entity" or "")
    if not p or not Npc.go("Mysterious Entity") then return end
    for _ = 1, 6 do
        local r = Cfg.raidAwaken and R.commF("Awakener", "Check")
        if type(r) ~= "table" or type(r.Cost) ~= "number" or (U.data("Fragments") or 0) < r.Cost then break end
        local ok = R.commF("Awakener", "Awaken")
        log("thuc tinh chieu", r.Key, "gia", r.Cost, "->", ok)
        if ok ~= 1 then break end
        task.wait(0.5)
    end
    log("roi phong thuc tinh ->", R.commF("Awakener", "Teleport"))
    task.wait(2)
end

function Raid.chip()
    for _, t in ipairs(U.tools()) do
        if t.Name == "Special Microchip" then return t end
    end
    return nil
end

function Raid.button()
    local map = workspace:FindFirstChild("Map")
    for _, d in ipairs(map and map:GetDescendants() or {}) do
        if d:IsA("ClickDetector") and d:GetFullName():find("RaidSummon", 1, true) then return d, U.posOf(d.Parent) end
    end
    return nil
end

-- true = vua lam mot viec cho raid. Dang o trong raid thi danh luon, ke ca khi nguoi dung tu vao.
function Raid.step(a)
    if Raid.inside() then
        Raid.fight()
        return true
    end
    if Raid.started then
        Raid.after()
        return true
    end
    local now, sea = os.clock(), R.sea()
    if a or not on("raid") or now < Raid.nextTry or (sea ~= 2 and sea ~= 3) or U.level() < 1100 then return false end
    local hard = Cfg.raidChip == "Phoenix" or Cfg.raidChip == "Dough"
    local money, price = hard and "Fragments" or "Beli", hard and 1000 or 100000
    if not Raid.chip() and (U.data(money) or 0) < price then return false end
    Raid.nextTry = now + 1800
    S.step = "di raid " .. Cfg.raidChip
    if not Npc.go("Mysterious Scientist") then return true end
    if not Raid.chip() then
        local r = R.commF("RaidsNpc", "Select", Cfg.raidChip, money)
        log("mua chip", Cfg.raidChip, "->", r)
        task.wait(1)
        if not Raid.chip() then
            Raid.info = "chua mua duoc chip: " .. tostring(r)
            return true
        end
    end
    local cd, at = Raid.button()
    if not cd or type(fireclickdetector) ~= "function" then
        Raid.info = "co chip nhung khong thay nut bat dau raid"
        log(Raid.info)
        return true
    end
    U.hold(Raid.chip())
    if not Nav.go(at + Vector3.new(0, 4, 0)) then return true end
    fireclickdetector(cd)
    log("bam nut raid")
    local t0 = os.clock()
    while U.running() and not Raid.inside() and os.clock() - t0 < 30 do
        S.phase, S.status, S.goodAt = "cho", "cho raid bat dau", os.clock()
        task.wait(0.5)
    end
    Raid.info = Raid.inside() and "da vao" or "bam nut roi ma raid khong bat dau"
    if not Raid.inside() then log(Raid.info) else Raid.nextTry = os.clock() + 7200 end
    return true
end

------------------------------ CAKE PRINCE (farmPlace = "cake") ----
-- NPC tra ve mot cau chu; co "open the portal now" la du quai, goi lai khong kem true thi mo cong
-- (DialoguesList.lua:4543-4580). Cho cua cong khong co trong dump: tim tam guong trong Map.CakeLoaf, khong thay thi
-- bay thang toi boss.
Cake.names = { "Cake Prince", "Dough King" }
Cake.nextAsk, Cake.nextFight = 0, 0

function Cake.mirror()
    local box = U.path(workspace, "Map", "CakeLoaf")
    for _, d in ipairs(box and box:GetDescendants() or {}) do
        if d:IsA("BasePart") and d:FindFirstChildOfClass("TouchTransmitter") and d:GetFullName():lower():find("mirror", 1, true) then
            return d.Position
        end
    end
    return nil
end

function Cake.step()
    if Cfg.farmPlace ~= "cake" or R.sea() ~= 3 or U.level() < 2200 then return false end
    local now = os.clock()
    for _, name in ipairs(Cake.names) do
        local m, spot = Boss.find(name)
        if (m or spot) and now > Cake.nextFight then
            Cake.nextFight = now + 300
            S.step = "danh " .. name
            local door = Cake.mirror()
            if door then
                S.phase, S.status = "bay", "vao cong " .. name
                Nav.go(door, nil, 2)
                task.wait(2)
            end
            local _, why, _, dead = Kai.boss(name, spot)
            log(name, "->", dead and "da ha" or why, "| cong:", door and "thay" or "khong thay")
            if dead then Cake.nextFight, Cake.nextAsk = 0, 0 end
            return true
        end
    end
    if now < Cake.nextAsk or not Npc.find("drip_mama", true) then return false end
    Cake.nextAsk = now + 300
    S.step = "hoi cong Cake Prince"
    if not Npc.go("drip_mama") then return true end
    local r = tostring(R.commF("CakePrinceSpawner", true))
    log("drip_mama ->", r)
    if r:find("open the portal now", 1, true) then
        log("mo cong ->", R.commF("CakePrinceSpawner"))
        Cake.nextAsk = now + 60
        task.wait(3)
    end
    return true
end

------------------------------ TU LAY DO ----------------------------
-- Moi viec tra ve: "xong" (khoi lam nua), ten buoc vua lam, hoac nil + so giay cho. Tien do luon hoi server.
-- Cham vao dau thi script cua game tu bao server; hub chi goi thay khi cham khong an, va goi ngay tai cho do.
Item.done, Item.next, Item.last, Item.same = {}, {}, {}, {}

function Item.tool(name)
    for _, t in ipairs(U.tools()) do
        if t.Name == name then return t end
    end
    return nil
end

-- Mot mon trong workspace.Map. Dao o xa thi chua nap: bay toi dia diem do roi tim lai.
function Item.part(spot, ...)
    local x = U.path(workspace, "Map", ...)
    if x then return x end
    local at = Map.find(spot)
    if not at then
        log("lay do: khong biet cho", spot)
        return nil
    end
    S.phase, S.status = "bay", "toi " .. spot
    Nav.go(at + Vector3.new(0, 60, 0), nil, 20)
    task.wait(2)
    x = U.path(workspace, "Map", ...)
    if not x then log("lay do: khong thay", table.concat({ ... }, "."), "o", spot) end
    return x
end

function Item.touch(part, what)
    local at = U.posOf(part)
    if not at then return false end
    S.phase, S.status, S.goodAt = "bay", "cham " .. what, os.clock()
    Nav.go(at + Vector3.new(0, 12, 0), nil, 2)
    local ok = Nav.go(at, nil, 1.5)
    task.wait(0.6)
    return ok
end

-- Cho mot tool hien ra trong tui.
function Item.wait(name, sec)
    local t0 = os.clock()
    while U.running() and not Item.tool(name) and os.clock() - t0 < sec do task.wait(0.2) end
    return Item.tool(name)
end

-- NPC da biet cho, hoac thu ghe mot dia diem goi y. Khong di tim khap ban do cho mot viec phu.
function Item.npc(name, hint)
    if Npc.find(name, true) then return (Npc.go(name)) end
    local at = hint and Map.find(hint)
    if not at then return false end
    S.phase, S.status = "bay", "tim " .. name
    Nav.go(at + Vector3.new(0, 60, 0), nil, 30)
    task.wait(1.5)
    return Npc.find(name, true) ~= nil and (Npc.go(name)) or false
end

-- Boss cua chuoi lay do. Chua song thi 2 phut sau nhin lai; danh khong duoc thi 30 phut, khong bam mai mot con.
function Item.boss(name)
    local ok, _, wait = Kai.boss(name)
    if ok then return "ha " .. name end
    return nil, wait == 120 and 1800 or 120
end

-- Kiem Saber, Sea 1 (QuestPro.lua, DialoguesList.lua:527-598).
function Item.saber()
    if R.sea() ~= 1 or U.level() < 250 then return nil, 60 end
    local p = R.commF("ProQuestProgress")
    if type(p) ~= "table" then return nil, 600 end
    if p.KilledShanks then return "xong" end
    for i = 1, 5 do
        if type(p.Plates) == "table" and not p.Plates[i] then
            local b = Item.part("Jungle", "Jungle", "QuestPlates", "Plate" .. i, "Button")
            if not b then return nil, 900 end
            Item.touch(b, "nut " .. i .. " o Jungle")
            local now = R.commF("ProQuestProgress")
            if type(now) == "table" and type(now.Plates) == "table" and not now.Plates[i] then R.commF("ProQuestProgress", "Plate", i) end
            return "nut " .. i
        end
    end
    if not p.UsedTorch then
        if not Item.tool("Torch") then
            local t = Item.part("Jungle", "Jungle", "Torch")
            if not t then return nil, 900 end
            Item.touch(t, "ngon duoc")
            if not Item.wait("Torch", 4) then
                R.commF("ProQuestProgress", "GetTorch")
                Item.wait("Torch", 4)
            end
            return "lay duoc"
        end
        local fire = Item.part("Desert", "Desert", "Burn", "Fire")
        if not fire then return nil, 900 end
        U.hold(Item.tool("Torch"))
        Item.touch(fire, "cua go o Desert")
        task.wait(6)            -- script cua game doi 5 giay roi moi bao DestroyTorch
        local now = R.commF("ProQuestProgress")
        if type(now) == "table" and not now.UsedTorch then R.commF("ProQuestProgress", "DestroyTorch") end
        return "dot cua"
    end
    if not p.UsedCup then
        if not Item.tool("Cup") then
            local desert = Item.part("Desert", "Desert")
            local cup = desert and desert:FindFirstChild("Cup", true)
            if not cup then return nil, 900 end
            Item.touch(cup, "cai coc")
            if not Item.wait("Cup", 4) then
                R.commF("ProQuestProgress", "GetCup")
                Item.wait("Cup", 4)
            end
            return "lay coc"
        end
        local water = Item.part("Frozen Village", "Ice", "ParticleDrop", "Water")
        if not water then return nil, 900 end
        U.hold(Item.tool("Cup"))
        task.wait(1.2)          -- script cua game do coc moi 1 giay
        Item.touch(water, "nuoc nho giot")
        R.commF("ProQuestProgress", "FillCup", Item.tool("Cup"))
        if not Item.npc("Sick Man", "Frozen Village") then return nil, 900 end
        U.hold(Item.tool("Cup"))
        log("Sick Man ->", R.commF("ProQuestProgress", "SickMan"))
        return "dua nuoc"
    end
    if not p.TalkedSon then
        if not Item.npc("Rich Man", "Pirate Village") then return nil, 900 end
        log("Rich Man ->", R.commF("ProQuestProgress", "RichSon"))
        return "gap Rich Man"
    end
    if not p.KilledMob then
        return Item.boss("Mob Leader")
    end
    if not p.UsedRelic then
        if not Item.tool("Relic") then
            if not Item.npc("Rich Man", "Pirate Village") then return nil, 900 end
            R.commF("ProQuestProgress", "RichSon")
            Item.wait("Relic", 4)
            return "lay Relic"
        end
        local jungle, door = Item.part("Jungle", "Jungle"), nil
        for _, c in ipairs(jungle and jungle:GetChildren() or {}) do
            if c.Name == "Final" and not c:FindFirstChild("Invis") then door = c end
        end
        if not door then return nil, 900 end
        U.hold(Item.tool("Relic"))
        task.wait(1.2)
        Item.touch(door:FindFirstChild("Part") or door, "cua Saber")
        task.wait(1)
        local now = R.commF("ProQuestProgress")
        if type(now) == "table" and not now.UsedRelic then R.commF("ProQuestProgress", "PlaceRelic") end
        return "mo cua"
    end
    return Item.boss("Saber Expert")
end

-- Chia khoa quai roi ra thi di mo luon, Sea 2 (DressPhoeyuAndChest.lua): Hidden Key = kiem Rengoku, Library Key = Death Step.
function Item.keys()
    if R.sea() ~= 2 then return nil, 60 end
    local jobs = { { "Hidden Key", "OpenRengoku", { "RengokuChest", "Detection" } },
        { "Library Key", "OpenLibrary", { "Hall", "LibraryDoor", "Keyhole", "Detect" } } }
    for _, j in ipairs(jobs) do
        if Item.tool(j[1]) then
            local d = Item.part("Ice Castle", "IceCastle", table.unpack(j[3]))
            if not d then return nil, 900 end
            U.hold(Item.tool(j[1]))
            Item.touch(d, "cho dung " .. j[1])
            log(j[1], "->", Item.tool(j[1]) and R.commF(j[2]) or "da dung")
            return j[1]
        end
    end
    return nil, 20
end

-- Co Holy Torch thi di dot 5 cot duoc mo cua Tushita, Sea 3 (QuestSea3.lua).
function Item.torches()
    if R.sea() ~= 3 or not Item.tool("Holy Torch") then return nil, 20 end
    local p = R.commF("TushitaProgress")
    if type(p) ~= "table" or p.OpenedDoor then return p and "xong" or nil, 300 end
    for i, lit in pairs(p.Torches or {}) do
        if not lit then
            local t = Item.part("Floating Turtle", "Turtle", "QuestTorches", "Torch" .. i)
            if not t then return nil, 600 end
            U.hold(Item.tool("Holy Torch"))
            Item.touch(t, "cot duoc " .. i)
            local now = R.commF("TushitaProgress")
            if type(now) == "table" and type(now.Torches) == "table" and not now.Torches[i] then R.commF("TushitaProgress", "Torch", i) end
            return "cot duoc " .. i
        end
    end
    return nil, 60
end

-- Citizen, Sea 3 (DialoguesList.lua:866-925, CitizenQuestPro.lua): 50 Forest Pirate, Captain Elephant, kho bau.
function Item.citizen()
    if R.sea() ~= 3 or U.level() < 1850 or not Npc.find("Citizen", true) then return nil, 120 end
    local p = R.commF("CitizenQuestProgress")
    if type(p) ~= "table" then return nil, 600 end
    if p.KilledBandits and p.KilledBoss and p.FoundTreasure then return "xong" end
    if not p.KilledBandits or not p.KilledBoss then
        if not Npc.go("Citizen") then return nil, 600 end
        local r = R.commF("CitizenQuestProgress", "Citizen")
        if r == 0 then
            log("Citizen -> nhan 50 Forest Pirate:", R.commF("StartQuest", "CitizenQuest", 1))
            task.wait(1)
            return "nhan nhiem vu Citizen"
        end
        return Item.boss("Captain Elephant")
    end
    local t = Item.part("Floating Turtle", "Turtle", "Treasure")
    if not t then return nil, 600 end
    Item.touch(t, "kho bau")
    local now = R.commF("CitizenQuestProgress")
    if type(now) == "table" and not now.FoundTreasure then R.commF("CitizenQuestProgress", "FoundTreasure") end
    return "kho bau"
end

-- Nang toc len V2 o Alchemist, Sea 2 (NPCs_Alchemist.lua): ba bong hoa va 500.000 Beli.
-- CHUA XAC MINH: hoa 1 va 2 nam thang trong workspace, hoa 3 do Swan Pirate roi ra.
function Item.race()
    if R.sea() ~= 2 or U.level() < 850 or (U.data("Beli") or 0) < 500000 then return nil, 120 end
    local have = {}
    for i = 1, 3 do have[i] = Item.tool("Flower " .. i) ~= nil end
    if not Item.hasRace or (have[1] and have[2] and have[3]) then
        if not Item.npc("Alchemist", "Green Zone") then return nil, 1800 end
        local r = R.commF("Alchemist", "1")
        log("Alchemist ->", r)
        if r == -2 or r == 5 then return "xong" end
        if r == 0 then log("nhan nhiem vu hoa ->", R.commF("Alchemist", "2")) end
        if r == 2 then
            log("tra 500.000 nang toc ->", R.commF("Alchemist", "3"))
            return "nang toc V2"
        end
        if r ~= 0 and r ~= 1 then return nil, 3600 end
        Item.hasRace = true
        return "gap Alchemist"
    end
    for i = 1, 2 do
        local f = not have[i] and (workspace:FindFirstChild("Flower" .. i) or workspace:FindFirstChild("Flower " .. i))
        if f and U.posOf(f) and (Item.flowerAt or -1e9) + 120 < os.clock() then
            Item.flowerAt = os.clock()
            Item.touch(f, "bong hoa " .. i)
            Item.wait("Flower " .. i, 3)
            return "hoa " .. i
        end
    end
    if not have[3] then
        for _ = 1, 8 do
            local m = Farm.mobs("Swan Pirate")[1]
            local at = m and U.posOf(m) or Farm.marker(function(n) return U.sameMob(n, "Swan Pirate") end)
            if not at or not U.running() then break end
            S.phase, S.status = "bay", "tim hoa 3 tu Swan Pirate"
            Nav.go(at + Vector3.new(0, 15, 0), nil, 15)
            m = Farm.mobs("Swan Pirate", 300)[1]
            if m then Fight.kill(m, 60) end
            S.target = nil
            if Item.wait("Flower 3", 0.5) then return "hoa 3" end
        end
    end
    return nil, 240
end

------------------------------ DO HIEM SEA 3 ------------------------
function Item.owns(name)
    return Item.tool(name) ~= nil or (Item.had or {})[name] ~= nil
end

-- Lay kiem tu kho ra tay (Inventory_RemoteUtil.lua:562).
function Item.wear(name)
    if not Item.tool(name) then
        R.commF("LoadItem", name)
        Item.wait(name, 4)
    end
    return U.hold(Item.tool(name))
end

-- Bam cac ProximityPrompt / ClickDetector con mo quanh day.
function Item.press(root)
    for _, d in ipairs(root and root:GetDescendants() or {}) do
        if d:IsA("ProximityPrompt") and d.Enabled then pcall(fireproximityprompt, d) end
        if d:IsA("ClickDetector") then pcall(fireclickdetector, d) end
    end
end

-- Yama: ha du Elite roi rut kiem o Hydra. So Elite do NPC tra ve (DialoguesList.lua:5085).
-- CHUA XAC MINH: can 30 con, va thanh kiem ten "SealedKatana".
function Item.yama()
    if R.sea() ~= 3 then return nil, 300 end
    if not Item.had then return nil, 15 end
    if Item.owns("Yama") or Item.owns("Cursed Dual Katana") then return "xong" end
    if (Elite.count or 0) < 30 then return nil, 120 end
    local at = Map.find("Hydra")
    if not at then return nil, 1800 end
    S.phase, S.status = "bay", "toi cho rut kiem Yama"
    Nav.go(at + Vector3.new(0, 60, 0), nil, 20)
    task.wait(2)
    local map = workspace:FindFirstChild("Map")
    local k = map and map:FindFirstChild("SealedKatana", true)
    if not k or not U.posOf(k) then
        log("lay do: khong thay SealedKatana o Hydra")
        return nil, 1800
    end
    Nav.go(U.posOf(k) + Vector3.new(0, 4, 0), nil, 3)
    for _ = 1, 10 do
        Item.press(k)
        if Item.wait("Yama", 0.5) then return "rut Yama" end
    end
    return nil, 1800
end

-- Kiem doi Cursed Dual Katana (CDKPuzzle.lua, DialoguesList_Library.lua:222-306). Moi cuon giay ba thu thach. So server
-- tra ve: 0-2 = san sang thu thach ke, 3 = doc cuon giay lan cuoi, 4 = xong, -1 = chua du mastery, -2 = dang ban cuon kia,
-- -3 / -4 / -5 = dang lam thu thach 1 / 2 / 3.
Item.trial = {}

-- Pain and Suffering: cam Yama dung cho quai danh. CHUA XAC MINH: loai quai nao tinh, hub dung Mythological Pirate.
Item.trial["Evil1"] = function()
    if not Item.wear("Yama") then return nil, 600 end
    local m = Farm.mobs("Mythological Pirate")[1]
    local at = m and U.posOf(m) or Farm.marker(function(n) return U.sameMob(n, "Mythological Pirate") end)
    if not at then return nil, 300 end
    Nav.go(at + Vector3.new(0, 6, 0), nil, 6)
    m = Farm.mobs("Mythological Pirate", 300)[1]
    local t0 = os.clock()
    while U.running() and m and U.mobAlive(m) and U.pos() and U.posOf(m) and os.clock() - t0 < 45 do
        S.status, S.goodAt = "cam Yama dung cho quai danh", os.clock()
        Nav.hold(U.posOf(m) + Vector3.new(0, 0, 2))
        task.wait(0.2)
    end
    return "chiu don"
end

-- Haze of Misery: game cho san ten quai, so con va cho dung trong LocalPlayer.QuestHaze (CDKPuzzle.lua, ChildAdded).
Item.trial["Evil2"] = function()
    local best, bestD = nil, math.huge
    local me, box = U.pos(), LP:FindFirstChild("QuestHaze")
    for _, v in ipairs(me and box and box:GetChildren() or {}) do
        local p = v.Value ~= 0 and v:GetAttribute("Position")
        if typeof(p) == "Vector3" and Nav.world(p) == Nav.world(me) and (p - me).Magnitude < bestD then
            best, bestD = v, (p - me).Magnitude
        end
    end
    if not best then return nil, 120 end
    Item.wear("Yama")
    S.phase, S.status = "bay", "diet " .. best.Name .. " (Haze)"
    Nav.go(best:GetAttribute("Position") + Vector3.new(0, 20, 0), nil, 15)
    task.wait(1)
    local left = best.Value
    for _ = 1, 8 do
        local m = Farm.mobs(best.Name, 600)[1]
        if not m or not U.running() or best.Value == 0 then break end
        Fight.kill(m, 60)
        S.target = nil
        task.wait(0.5)
    end
    return best.Value ~= left and best.Name .. " con " .. best.Value or nil, 60
end

-- Vao dia nguc / thien duong: diet linh gac, thap duoc, roi cham vao Exit khi no sang mau ActiveColor.
function Item.dimension(name)
    local d = U.path(workspace, "Map", name)
    local at, t0 = d and U.posOf(d), os.clock()
    if not at then return nil end
    -- Cho vua hien ra ma nguoi chua duoc dua vao: cho, dung goi tiep (thu 4 lan trong mot giay la bi tinh la ket).
    while U.running() and os.clock() - t0 < 10 and (not U.pos() or (at - U.pos()).Magnitude > 3000) do
        Nav.stop()
        task.wait(0.3)
    end
    if not U.pos() or (at - U.pos()).Magnitude > 3000 then return nil end
    for _, p in ipairs(d:GetDescendants()) do
        if p:IsA("ProximityPrompt") and p.Enabled and U.posOf(p.Parent) then
            Nav.go(U.posOf(p.Parent) + Vector3.new(0, 4, 0), nil, 3)
            for _ = 1, 6 do
                local m = Farm.mobs(nil, 120)[1]
                if not m or not U.running() then break end
                Fight.kill(m, 90)
                S.target = nil
            end
            Nav.go(U.posOf(p.Parent) + Vector3.new(0, 4, 0), nil, 3)
            pcall(fireproximityprompt, p)
            task.wait(1)
            return "thap duoc trong " .. name
        end
    end
    local exit = d:FindFirstChild("Exit", true)
    if exit and exit.Color == exit:GetAttribute("ActiveColor") then
        Item.touch(exit, "cua ra " .. name)
        task.wait(3)
        return "ra khoi " .. name
    end
    -- Ca bay trong mot luot: moi con mot luot thi tu con thu tu la bi tinh la ket.
    local killed = 0
    while U.running() and killed < 12 do
        local m = Farm.mobs(nil, 500)[1]
        if not m then break end
        Fight.kill(m, 90)
        S.target = nil
        killed = killed + 1
    end
    if killed > 0 then return "diet linh gac " .. name end
    return nil
end

-- Fear the Reaper: de Soul Reaper ha minh thi vao dia nguc. CHUA XAC MINH cach vao.
Item.trial["Evil3"] = function()
    local step = Item.dimension("HellDimension")
    if step then return step end
    local m, spot = Boss.find("Soul Reaper")
    if not m and not spot then return Item.reaper(true) end
    if not Item.wear("Yama") then return nil, 600 end
    Nav.go((m and U.posOf(m) or spot) + Vector3.new(0, 6, 0), nil, 6)
    m = Boss.find("Soul Reaper")
    local t0 = os.clock()
    while U.running() and m and U.mobAlive(m) and U.posOf(m) and not U.path(workspace, "Map", "HellDimension") and os.clock() - t0 < 60 do
        S.status, S.goodAt = "dung cho Soul Reaper danh", os.clock()
        Nav.hold(U.posOf(m) + Vector3.new(0, 0, 3))
        task.wait(0.2)
    end
    return "gap Soul Reaper"
end

-- Dock Legend: chao cac Boat Dealer (DialoguesList_Library.lua:984-1041). Tham so la chinh NPC do.
Item.docks = {}
Item.trial["Good1"] = function()
    Npc.scan()
    for name, list in pairs(Npc.seen) do
        for i, e in ipairs(name:match("Boat Dealer$") and list or {}) do
            local key, via = name .. i, Nav.route(e.pos)
            if not via and (Item.docks[key] or 0) < os.clock() then
                Item.docks[key] = os.clock() + 1200
                S.phase, S.status = "bay", "chao " .. name
                Nav.go(e.pos + Vector3.new(0, 3, 0))
                task.wait(1)
                local best, bestD = nil, 40
                for _, m in ipairs(U.path(workspace, "NPCs") and workspace.NPCs:GetChildren() or {}) do
                    local p = m.Name:match("Boat Dealer$") and U.posOf(m)
                    if p and U.pos() and (p - U.pos()).Magnitude < bestD then best, bestD = m, (p - U.pos()).Magnitude end
                end
                if best and R.commF("CDKQuest", "BoatQuest", best, "Check") then
                    R.commF("CDKQuest", "BoatQuest", best)
                    return "chao " .. key
                end
                return "ghe " .. key
            end
        end
    end
    return nil, 300
end

-- Sense of Duty: danh lui dot cuop bien o Castle on the Sea. Khong co dot nao thi lat nua quay lai.
Item.trial["Good2"] = function()
    local at = Map.find("Castle")
    if not at then return nil, 900 end
    S.phase, S.status = "bay", "xem cuop bien o Castle on the Sea"
    Nav.go(at + Vector3.new(0, 60, 0), nil, 30)
    task.wait(2)
    Item.wear("Tushita")
    local n = 0
    while U.running() and n < 40 do
        local m = Farm.mobs(nil, 900)[1]
        if not m then break end
        Fight.kill(m, 90)
        S.target, n = nil, n + 1
    end
    return n > 0 and "danh cuop bien " .. n or nil, 300
end

-- Soulless: ha Cake Queen thi vao thien duong.
Item.trial["Good3"] = function()
    local step = Item.dimension("HeavenlyDimension")
    if step then return step end
    if not Item.wear("Tushita") then return nil, 600 end
    Fight.force = "Tushita"
    local res, wait = Item.boss("Cake Queen")
    Fight.force = nil
    task.wait(3)
    return res, wait
end

function Item.cdk()
    if R.sea() ~= 3 or U.level() < 2000 then return nil, 300 end
    if not Item.had then return nil, 15 end
    if Item.owns("Cursed Dual Katana") then return "xong" end
    if not Item.owns("Yama") or not Item.owns("Tushita") then return nil, 300 end
    local p = R.commF("CDKQuest", "Progress")
    if type(p) ~= "table" or type(p.Good) ~= "number" or type(p.Evil) ~= "number" then return nil, 900 end
    if p.Finished then return "xong" end
    for _, side in ipairs({ "Evil", "Good" }) do
        if p[side] < -2 and Item.trial[side .. -(p[side] + 2)] then return Item.trial[side .. -(p[side] + 2)]() end
    end
    if not p.Opened and not Item.crypt then
        if not Item.npc("Crypt Master", "Floating Turtle") then return nil, 1800 end
        local r = R.commF("CDKQuest", "OpenDoor")
        log("Crypt Master ->", r)
        if r == "can" then R.commF("CDKQuest", "OpenDoor", true) end
        if r ~= "can" and r ~= "opened" then return nil, 3600 end
        Item.crypt = true
        return "mo ham"
    end
    local final = p.Good >= 4 and p.Evil >= 4
    if final then
        if not Boss.find("Cursed Skeleton Boss") then
            local stand = Item.part("Floating Turtle", "Turtle", "Cursed", "Pedestal3")
            if not stand then return nil, 900 end
            Item.touch(stand, "be da giua ham")
            log("ghep ngoc ->", R.commF("CDKQuest", "StartTrial", "Boss"))
            task.wait(8)                                     -- cua boss mo mat gan 5 giay (CDKPuzzle.lua)
            local gate = Item.part("Floating Turtle", "Turtle", "Cursed", "EntranceTouch")
            if not gate then return nil, 900 end
            Item.touch(gate, "cua phong boss")
            task.wait(3)
            if not Boss.find("Cursed Skeleton Boss") then R.commF("CDKQuest", "SpawnBoss") end
            task.wait(2)
        end
        Fight.force = Item.wear("Tushita") and "Tushita" or nil
        local res, wait = Item.boss("Cursed Skeleton Boss")
        Fight.force = nil
        return res, wait
    end
    for _, s in ipairs({ { "Evil", "Pedestal2", "Yama" }, { "Good", "Pedestal1", "Tushita" } }) do
        if p[s[1]] >= 0 and p[s[1]] < 4 then
            local stand = Item.part("Floating Turtle", "Turtle", "Cursed", s[2])
            if not stand then return nil, 900 end
            Item.touch(stand, "cuon giay " .. s[3])
            Item.wear(s[3])
            local now = R.commF("CDKQuest", "Progress", s[1])
            local v = type(now) == "table" and now[s[1]]
            if type(v) == "number" and v >= 0 and v < 3 then
                log("thu thach", s[3], v + 1, "->", R.commF("CDKQuest", "StartTrial", s[1]))
            end
            return "cuon giay " .. s[3] .. " " .. tostring(v)
        end
    end
    log("kiem doi: cuon giay chua doc duoc (Good " .. p.Good .. ", Evil " .. p.Evil .. "), thuong la thieu mastery Yama / Tushita")
    return nil, 3600
end

-- Hallow Essence: dat len ban te o Haunted Castle thi Soul Reaper hien ra. CHUA XAC MINH: ten Summoner.Detection.
function Item.reaper(only)
    if R.sea() ~= 3 or U.level() < 2100 or not Item.tool("Hallow Essence") then return nil, 60 end
    local d = Item.part("Haunted Castle", "Haunted Castle", "Summoner", "Detection")
    if not d then return nil, 1800 end
    U.hold(Item.tool("Hallow Essence"))
    Item.touch(d, "ban te Soul Reaper")
    task.wait(3)
    if only then return "goi Soul Reaper" end
    return Item.boss("Soul Reaper")
end

-- Skull Guitar (HauntedPuzzle.lua, DialoguesList.lua:4589-4665). Client goc giai xong moi cau do thi goi lenh khong kem dap an.
function Item.guitar()
    if R.sea() ~= 3 or U.level() < 2300 then return nil, 300 end
    if not Item.had then return nil, 15 end
    if Item.owns("Skull Guitar") or Item.owns("Soul Guitar") then return "xong" end
    local p = R.commF("GuitarPuzzleProgress", "Check")
    if not p then
        local hour = game:GetService("Lighting").ClockTime
        if hour > 5 and hour < 18 then return nil, 60 end    -- bia mo chi dap loi ban dem, dung dem trang tron
        if not Item.npc("Gravestone", "Haunted Castle") then return nil, 1800 end
        local r = R.commF("gravestoneEvent", 2)
        log("bia mo ->", r)
        if r ~= true then return nil, 900 end
        R.commF("gravestoneEvent", 2, true)
        return "cau nguyen o bia mo"
    end
    if type(p) ~= "table" then return nil, 900 end
    if not p.Swamp then
        -- CHUA XAC MINH: phai diet ca bay Living Zombie o dam lay gan nhu cung luc.
        local at = Farm.marker(function(n) return U.sameMob(n, "Living Zombie") end)
        local m = Farm.mobs("Living Zombie")[1]
        at = m and U.posOf(m) or at
        if not at then return nil, 300 end
        Nav.go(at + Vector3.new(0, 15, 0), nil, 15)
        for _ = 1, 8 do
            m = Farm.mobs("Living Zombie", 300)[1]
            if not m or not U.running() then break end
            Fight.kill(m, 60, nil, "Living Zombie")
        end
        Herd.free()
        S.target = nil
        return "diet zombie dam lay"
    end
    local todo = { { "Gravestones", "Placard1" }, { "Ghost" }, { "Trophies", "Tablet" }, { "Pipes", "Lab Puzzle" } }
    for _, t in ipairs(todo) do
        if not p[t[1]] then
            if t[2] then
                local x = Item.part("Haunted Castle", "Haunted Castle", t[2])
                if not x then return nil, 900 end
                -- Tablet bi script cua game giau xuong duoi dat khi chua toi luot, nen lay vi tri luc nay.
                Item.touch(x, "cau do " .. t[1])
            elseif not Item.npc("Ghost", "Haunted Castle") then
                return nil, 900
            end
            log("cau do", t[1], "->", R.commF("GuitarPuzzleProgress", t[1]))
            return "cau do " .. t[1]
        end
    end
    local h = Item.had
    if (h["Bones"] or 0) < 500 or (h["Ectoplasm"] or 0) < 250 or (h["Dark Fragment"] or 0) < 1 or (U.data("Fragments") or 0) < 5000 then
        log(string.format("Skull Guitar thieu do: xuong %d/500, Ectoplasm %d/250, Dark Fragment %d/1", h["Bones"] or 0,
            h["Ectoplasm"] or 0, h["Dark Fragment"] or 0))
        return nil, 1800
    end
    if not Item.npc("Skeleton Machine", "Haunted Castle") then return nil, 900 end
    local why = R.commF("soulGuitarBuy", true)
    log("Skull Guitar ->", why or R.commF("soulGuitarBuy"))
    return "che Skull Guitar"
end

-- God's Chalice + 10 Conjured Cocoa -> Sweet Chalice, de goi Dough King (DialoguesList.lua:4513-4540). Chi khi farm Dao banh.
function Item.chalice()
    if R.sea() ~= 3 or Cfg.farmPlace ~= "cake" or not Item.tool("God's Chalice") then return nil, 60 end
    if ((Item.had or {})["Conjured Cocoa"] or 0) < 10 then return nil, 300 end
    if not Item.npc("Sweet Crafter", "Cake") then return nil, 1800 end
    log("Sweet Crafter ->", R.commF("SweetChaliceNpc"))
    return "doi Sweet Chalice"
end

-- Mua mot lan bang Beli. Chi mua khi co gap doi gia, va chi hoi NPC dang thay duoc. Ma tra ve: 1 = duoc, 2 = da co.
Item.wants = {
    { "Geppo", 10000, "Ability Teacher", function() return R.commF("BuyHaki", "Geppo") end },
    { "Soru", 100000, "Ability Teacher", function() return R.commF("BuyHaki", "Soru") end },
    { "Black Cape", 50000, "Parlus", function() return R.commF("AccessoryTalk", "Parlus") == 0 and R.commF("BuyItem", "Black Cape") end },
    { "Swordsman Hat", 150000, "Hasan", function() return R.commF("AccessoryTalk", "Hasan") == 0 and R.commF("BuyItem", "Swordsman Hat") end },
    { "Tomoe Ring", 500000, "Yoshi", function() return R.commF("AccessoryTalk", "Yoshi") == 0 and R.commF("BuyItem", "Tomoe Ring") end },
    { "Instinct", 750000, "Instinct Teacher", function()
        local r = R.commF("KenTalk", "Start")       -- 0 = da biet, 1 = chiu day (DialoguesList.lua:2098-2147)
        return r == 0 and 2 or (r == 1 and R.commF("KenTalk", "Buy") == 0 and 1 or r)
    end },
    { "Kiem huyen thoai", 2000000, "Legendary Sword Dealer", function()
        local name = R.commF("LegendarySwordDealer", "1")
        local r = name and R.commF("LegendarySwordDealer", "2")
        if name then log("nguoi ban kiem dang co:", name) end
        return r == 1 and "duoc " .. name or r      -- con kiem khac, lan sau hoi tiep
    end, again = true },
    { "Mau Haki", 1000000, "Barista Cousin", function()
        local name = R.commF("ColorsDealer", "1")
        local r = type(name) == "string" and R.commF("ColorsDealer", "2")
        return r == 1 and "duoc " .. name or r
    end, again = true },
}

function Item.shop()
    local beli = U.data("Beli") or 0
    for _, w in ipairs(Item.wants) do
        if not Item.done[w[1]] and beli >= w[2] * 2 and os.clock() > (Item.next[w[1]] or 0) and Npc.find(w[3], true)
            and (w[3] ~= "Ability Teacher" or HUB.hasBuso or not on("buyBuso")) then        -- Buso truoc, no tang sat thuong
            Item.next[w[1]] = os.clock() + 1800
            S.step = "mua " .. w[1]
            local there, seat = Npc.go(w[3])
            if there then
                local r = w[4]()
                if r == nil and seat then seat.bad = os.clock() + 7200 end      -- NPC dung dan: lan sau toi cho khac (A6)
                log("mua", w[1], "->", r)
                if (r == 1 or r == 2) and not w.again then Item.done[w[1]] = true end
            end
            return true
        end
    end
    return false
end

------------------------------ VIEC LAM BANG REMOTE (ban 2.8) ------
-- Toc V3 o NPC "arowe", Sea 2 (NPCs_Wenlocktoad.lua). -2 xong, -1 thieu 2 trieu, 0 nhan viec, 1 dang lam, 2 tra tien, 5 sai toc.
-- Moi toc mot viec khac nhau, server chi tra ve mot cau chu: hub nhan viec va tra tien, viec o giua hien len menu.
function Item.race3()
    if R.sea() ~= 2 or U.level() < 1000 or not Npc.find("arowe", true) then return nil, 300 end
    if not Npc.go("arowe") then return nil, 1800 end
    local r = R.commF("Wenlocktoad", "1")
    if r == -2 then return "xong" end
    if r == 0 then
        S.raceTask = tostring(R.commF("Wenlocktoad", "2"))
        log("arowe giao viec:", S.raceTask)
        return "nhan viec toc V3"
    end
    if r == 1 then S.raceTask = tostring(R.commF("Wenlocktoad", "info")) end
    if r == 2 and (U.data("Beli") or 0) >= 4000000 then
        log("arowe ->", R.commF("Wenlocktoad", "3"))
        return "tra tien toc V3"
    end
    return nil, r == 1 and 900 or 3600
end

-- Instinct V2 o Hungry Man, 5 trieu Beli (NPCs_ObservationV2.lua). 0 da biet, 1 / 4 mua duoc, 2 / 5 con thieu trai, 6 du ba trai:
-- dem cho Citizen lay bat (DialoguesList.lua:913). CHUA XAC MINH: ten ba trai, va chung nam thang trong workspace.
Item.meal = { "Apple", "Banana", "Pineapple" }
function Item.ken2()
    if R.sea() ~= 3 or U.level() < 1800 or (U.data("Beli") or 0) < 10000000 then return nil, 300 end
    if not Item.npc("Hungry Man", "Floating Turtle") then return nil, 1800 end
    local r = R.commF("KenTalk2", "Start")
    if r == 0 then return "xong" end
    if r == 1 or r == 4 then
        local ok = R.commF("KenTalk2", "Buy")
        log("mua Instinct V2 ->", ok)
        return ok == 0 and "xong" or nil, 1800
    end
    if r == 6 then
        if not Item.npc("Citizen", "Floating Turtle") then return nil, 1800 end
        R.commF("CitizenQuestProgress", "Citizen")
        return Item.wait("Fruit Bowl", 3) and "lay bat trai cay" or nil, 1800
    end
    if r ~= 2 and r ~= 5 then return nil, 7200 end
    for _, name in ipairs(Item.meal) do
        local t = not Item.tool(name) and workspace:FindFirstChild(name)
        if t and U.posOf(t) then
            Item.touch(t, name)
            if Item.wait(name, 2) then return "nhat " .. name end
        end
    end
    return nil, 1200
end

-- Pole V2 (DialoguesList.lua:2961-3010): can moi chieu cua Pole (1st Form) va Rumble, 5.000 Fragment.
function Item.pole()
    if not Item.had then return nil, 15 end
    if Item.owns("Pole (2nd Form)") then return "xong" end
    if not Item.owns("Pole (1st Form)") or (U.data("Fragments") or 0) < 10000 or not Npc.find("Thunder God", true) then return nil, 600 end
    if not Npc.go("Thunder God") then return nil, 1800 end
    local r = R.commF("ThunderGodTalk", true)
    if r == 2 then return "xong" end
    if not r then return nil, 7200 end
    log("mua Pole V2 ->", R.commF("ThunderGodTalk"))
    return nil, 3600
end

-- Soul Cane mien phi sau khi pha may khoan Magma (DialoguesList.lua:325-360).
function Item.cane()
    if LP:GetAttribute("MagmaDrillPlugged") ~= true or not Npc.find("Hidden Sword Dealer", true) then return nil, 300 end
    if not Npc.go("Hidden Sword Dealer") then return nil, 1800 end
    local r = R.commF("ClaimDrillReward")
    if r == 1 or r == 2 then return "xong" end
    return nil, 1800
end

-- Vo duong o Hydra: nhan bai tap, du tien do thi nhan dai (NPCs_DojoTrainer.lua). Server tu dem trong luc farm.
function Item.dojo()
    if R.sea() ~= 3 or U.level() < 1575 then return nil, 600 end
    if not Item.npc("Dojo Trainer", "Hydra") then return nil, 3600 end
    local ev = R.net("RF/InteractDragonQuest")
    local r = R.invoke(ev, 10, { NPC = "Dojo Trainer", Command = "RequestQuest" })
    if type(r) ~= "table" then return nil, 14400 end            -- chua thanh thao Dragon Talon
    if r.Completed then return "xong" end
    local q = r.Quest
    if type(q) ~= "table" then return nil, 7200 end             -- Timeout: het bai hom nay
    S.dojo = string.format("%s: %s (%s/%s)", tostring(q.BeltName), tostring(q.Description or q.QuestName), tostring(q.Progress), tostring(q.Goal))
    log("vo duong:", S.dojo)
    if (tonumber(q.Progress) or 0) < (tonumber(q.Goal) or math.huge) then return nil, 1800 end
    log("nhan dai ->", R.invoke(ev, 10, { NPC = "Dojo Trainer", Command = "ClaimQuest" }))
    return "nhan dai " .. tostring(q.BeltName)
end

-- Dragon Hunter (NPCs_DragonHunter.lua): ha 3 Venomous Assailant / Hydra Enforcer thi roi Blaze Ember. Viec chat cay thi bo qua.
-- Ember bay ra: client goc cham vao roi bao server (DojoTrainerClient.lua). Hub cung bay toi noi roi moi bao.
Item.embers, Item.emberGot = {}, 0
Item.hunted = { "Venomous Assailant", "Hydra Enforcer" }

function Item.ember()
    local e = table.remove(Item.embers, 1)
    if not e then return false end
    if os.clock() - e.t < 60 and Nav.go(e.p, nil, 4) then
        Item.dojoNet:FireServer()
        Item.emberGot = Item.emberGot + 1
        task.wait(0.5)
    end
    return true
end

function Item.hunter()
    if R.sea() ~= 3 or U.level() < 1575 then return nil, 600 end
    if Item.ember() then return "nhat Blaze Ember " .. Item.emberGot end
    if os.clock() < (Item.huntAt or 0) then return nil, Item.huntAt - os.clock() end      -- moi nua gio mot chuyen, con lai luyen level
    if not Item.npc("Dragon Hunter", "Hydra") then return nil, 3600 end
    local ev = R.net("RF/DragonHunter")
    local r = R.invoke(ev, 10, { Context = "Check" })
    if type(r) ~= "table" then return nil, 14400 end            -- "Locked": chua hoc xong o vo duong
    if not r.Text then
        R.invoke(ev, 10, { Context = "RequestQuest" })
        r = R.invoke(ev, 10, { Context = "Check" })
    end
    local text, mob = type(r) == "table" and tostring(r.Text) or "", nil
    for _, n in ipairs(Item.hunted) do
        if text:find(n, 1, true) then mob = n end
    end
    log("Dragon Hunter:", text)
    if not mob then return nil, 1800 end
    Item.huntAt = os.clock() + 1800
    local need, t0, dead = tonumber(text:match("(%d+)")) or 3, os.clock(), 0
    while U.running() and dead < need and #Item.embers == 0 and os.clock() - t0 < 240 do
        local m = Farm.mobs(mob)[1]
        local at = m and U.posOf(m) or Farm.marker(function(n) return U.sameMob(n, mob) end)
        if not at then break end
        Nav.go(at + Vector3.new(0, 15, 0), nil, 15)
        m = Farm.mobs(mob)[1]
        if m and Fight.kill(m, 60) == "chet" then dead = dead + 1 end
        S.target = nil
        task.wait(0.1)
    end
    local t1 = os.clock()
    while U.running() and dead > 0 and #Item.embers == 0 and os.clock() - t1 < 4 do task.wait(0.2) end
    if #Item.embers == 0 and dead == 0 then return nil, 900 end
    return "san cho Dragon Hunter " .. Item.emberGot
end

-- Su kien cua Modules.Net co the la "Virtual" (Net.lua:60-200), noi truc tiep vao RemoteEvent thi doc ra rac: phai hoi module.
function R.event(name, flag)
    local net = R.req("Modules", "Net")
    local ok, ev = pcall(function() return net:RemoteEvent(name, flag) end)
    return ok and ev or R.net("RE/" .. name)
end

task.spawn(function()
    Item.dojoNet = R.event("DragonDojoEmber")
    if not Item.dojoNet then return end
    track(Item.dojoNet.OnClientEvent:Connect(function(d)
        for _, cf in ipairs(type(d) == "table" and d.Context == "SpawnEmber" and d.Embers or {}) do
            table.insert(Item.embers, { p = cf.Position, t = os.clock() })
        end
    end))
end)

-- Chieu toc (phim T: RaceAbility.lua:43) va bien hinh toc V4 khi thanh nang luong day (phim Y: RaceV4Button.lua:60-77).
Item.racial = { "Last Resort", "Agility", "Water Body", "Heavenly Blood", "Heightened Senses", "Energy Core", "Primordial Reign" }
every(2, function()
    local ch = LP.Character
    if not on("ability") or not ch or S.phase ~= "danh" then return end
    local bar, form = ch:FindFirstChild("RaceEnergy"), ch:FindFirstChild("RaceTransformed")
    local fire = U.path(RS, "Events", "ActivateRaceV4")
    if bar and form and fire and bar.Value >= 1 and not form.Value then
        U.apart(function() fire:Fire() end)
    end
    local ev = Remotes and Remotes:FindFirstChild("CommE")
    if not ev or os.clock() - (S.racialAt or -99) < 30 then return end
    for _, n in ipairs(Item.racial) do
        if Item.tool(n) then
            S.racialAt = os.clock()
            ev:FireServer("ActivateAbility")
            return
        end
    end
end)

-- Ren mon dang cam o Blacksmith (NPCs_Blacksmith.lua, CraftWindow_Requests.lua:46). Chi khi nguoi dung bam.
function Item.forge(tool)
    if not Npc.find("Blacksmith", true) or not Npc.go("Blacksmith") then return "Không tới được Blacksmith" end
    if not U.hold(tool) then return "Không cầm được " .. tool.Name end
    local ev = R.net("RF/EnchantInvoke")
    if type(R.invoke(ev, 10, "CheckUpgrades", tool)) ~= "table" then return tool.Name .. " không nâng được nữa" end
    local r = R.invoke(ev, 15, "Upgrade", tool)
    log("ren", tool.Name, "->", r)
    return r and "Đã gửi lệnh rèn " .. tool.Name or "Chưa đủ nguyên liệu để rèn " .. tool.Name
end

------------------------------ CAU CA (farmPlace = "fish") ---------
-- FishingClient.lua:388-830, CatchingMinigame.lua:699: StartCasting -> CastLineAtLocation -> server bao SpawnFishOnBob -> Catching ->
-- Catch(tien do, ruong, ti le trung). Thanh keo ca chay tu 0,5 toi 1 mat it nhat 6,7 giay (Config.lua), nen hub cho 8-10 giay moi bao.
-- CHUA XAC MINH: server co doi gi them khong, ca rat hiem (co BossBattle) thi hub bo.
Fish = { got = 0, miss = 0, unsold = 0, retry = 0, info = "chua cau" }

function Fish.job(...) return R.invoke(R.net("RF/JobsRemoteFunction"), 10, "FishingNPC", ...) end
function Fish.ask(...) return R.invoke(U.path(RS, "FishReplicated", "FishingRequest"), 15, ...) end

function Fish.rod()
    for _, t in ipairs(U.tools()) do
        if t:FindFirstChild("FishingRodData") then return t end
    end
    return nil
end

function Fish.bait()
    local d = U.path(LP, "Data", "FishingData")
    local b = d and d:GetAttribute("SelectedBait")
    return b ~= nil and b ~= "None" and b or nil
end

function Fish.rest(why, sec)
    Fish.info, Fish.retry, Fish.miss = why, os.clock() + sec, 0
    log("cau ca:", why, "-> luyen level", sec / 60, "phut")
    return false
end

-- Can: cho Fisherman dua, hoac can da co. Moi: Basic Bait 1.000 Beli mot cai (BaitData.lua:12).
function Fish.gear()
    if not Fish.rod() then
        if not Item.npc("Fisherman") then return Fish.rest("khong thay Fisherman", 1800) end
        local own, list = nil, Fish.job("Rod", "Check", "Fisherman")
        for _, r in pairs(type(list) == "table" and list or {}) do
            if type(r) == "table" and r.IsOwned and (not own or r.IsEquipped) then own = r end
        end
        if own then Fish.job("Rod", "Equip", own.Name) else log("xin can cau ->", Fish.job("FirstTimeFreeRod")) end
        local t0 = os.clock()
        while U.running() and not Fish.rod() and os.clock() - t0 < 5 do task.wait(0.2) end
        if not Fish.rod() then return Fish.rest("khong co can cau", 1800) end
    end
    if Fish.bait() then return true end
    local stock = Item.stock() or {}
    if (stock["Basic Bait"] or 0) < 1 then
        if (U.data("Beli") or 0) < 20000 then return Fish.rest("thieu Beli mua moi", 1800) end
        if not Item.npc("Fisherman") then return Fish.rest("khong thay Fisherman", 1800) end
        log("mua 10 moi ->", R.invoke(R.net("RF/Craft"), 10, "Craft", "Basic Bait", 10, {}))
        task.wait(1)
    end
    R.commF("LoadItem", "Basic Bait", { "Usables" })
    local t0 = os.clock()
    while U.running() and not Fish.bait() and os.clock() - t0 < 4 do task.wait(0.2) end
    return Fish.bait() ~= nil or Fish.rest("khong gan duoc moi", 1800)
end

function Fish.water(p)
    local f = R.req("Util", "GetWaterHeightAtLocation")
    local ok, y = pcall(f, p)
    if ok and type(y) == "number" and y > -1000 then return y end
    local plane = U.path(workspace, "Map", "WaterBase-Plane")
    return plane and plane.Position.Y + plane.Size.Y / 2 or 0
end

-- Cho dung va diem tha phao: tia ngang roi tia xuong nhu client goc, phai gap nuoc truoc khi gap dat.
function Fish.spot()
    local base = Npc.find("Fisherman", true) or U.pos()
    local function open(a, dir)
        local ok, hit = pcall(function()
            local rule = RaycastParams.new()
            rule.FilterDescendantsInstances = { LP.Character, workspace:FindFirstChild("Characters"), workspace:FindFirstChild("Enemies") }
            return workspace:Raycast(a, dir, rule)
        end)
        return not ok or not hit or game:GetService("CollectionService"):HasTag(hit.Instance, "WaterBody")
    end
    for _, r in ipairs({ 0, 25, 50, 90, 140 }) do
        for i = 0, 11 do
            local d = Vector3.new(math.cos(i * math.pi / 6), 0, math.sin(i * math.pi / 6))
            local stand = base + d * r
            local y = Fish.water(stand)
            -- Vong trong: dung ngay cho Fisherman neu sat mat nuoc. Vong ngoai: lo lung 8 studs tren nuoc, tren dau khong duoc co
            -- dat (tia ban tu trong long dat ra thi khong cham gi, de tuong nham la thoang).
            local low = r == 0 and base.Y - y < 20
            stand = Vector3.new(stand.X, low and base.Y or y + 8, stand.Z)
            local over = stand + d * 26
            local clear = low or open(stand + Vector3.new(0, 80, 0), Vector3.new(0, -80, 0))
            if clear and open(stand, d * 26) and open(over, Vector3.new(0, y + 1 - over.Y, 0)) then
                return stand, Vector3.new(over.X, y, over.Z)
            end
        end
    end
    return nil
end

function Fish.step()
    if Cfg.farmPlace ~= "fish" or os.clock() < Fish.retry then return false end
    S.step, S.phase = "cau ca", "bay"
    if not Fish.gear() then return true end
    if Fish.unsold >= 20 and Item.npc("Fisherman") then
        log("ban ca ->", Fish.job("SellFish"))
        Fish.unsold, Fish.stand = 0, nil
    end
    if not Fish.stand then Fish.stand, Fish.aim = Fish.spot() end
    if not Fish.stand then return Fish.rest("khong thay cho co nuoc", 1800) end
    if not Nav.go(Fish.stand, nil, 3) then return true end
    Nav.hold(Fish.stand)
    if not U.hold(Fish.rod()) then return true end
    S.phase, S.status, S.goodAt, Fish.bite = "cho", "tha cau, da duoc " .. Fish.got .. " con", os.clock(), nil
    Fish.ask("StartCasting")
    task.wait(1.2)
    if not Fish.ask("CastLineAtLocation", Fish.aim, 60 + math.random() * 35, true) then
        Fish.miss, Fish.stand = Fish.miss + 1, nil
        if Fish.miss >= 4 then return Fish.rest("server khong nhan luot tha cau", 1800) end
        task.wait(2)
        return true
    end
    local t0 = os.clock()
    while U.running() and not Fish.bite and os.clock() - t0 < 30 do task.wait(0.1) end
    if not Fish.bite or not U.running() then
        Fish.ask("Catching", false)
        Fish.miss = Fish.miss + 1
        if Fish.miss >= 4 then return Fish.rest("khong con nao can cau", 1800) end
        return true
    end
    task.wait(0.35 + math.random() * 0.3)
    Fish.ask("Catching", true)
    local fight = 8 + math.random() * 2
    t0 = os.clock()
    while U.running() and os.clock() - t0 < fight do task.wait(0.2) end
    local r = Fish.ask("Catch", 1, 0, 0.85 + math.random() * 0.1)
    task.wait(1.5)
    Fish.ask("RemoveBobberFish")
    S.goodAt = os.clock()
    if r then
        Fish.got, Fish.unsold, Fish.miss = Fish.got + 1, Fish.unsold + 1, 0
        Fish.info = "da cau " .. Fish.got .. " con"
        if Fish.got % 5 == 1 then log(Fish.info) end
    else
        Fish.miss = Fish.miss + 1
        if Fish.miss >= 4 then return Fish.rest("server khong tinh con ca nao", 1800) end
    end
    return true
end

task.spawn(function()
    local ev = R.event("FishingRemote", true)
    if not ev then return end
    track(ev.OnClientEvent:Connect(function(who, key, fish)
        if who == LP and key == "SpawnFishOnBob" then Fish.bite = fish or true end
    end))
end)

Item.jobs = { { "Saber", Item.saber }, { "chia khoa", Item.keys }, { "duoc Tushita", Item.torches },
    { "Citizen", Item.citizen }, { "toc V2", Item.race }, { "Yama", Item.yama }, { "kiem doi", Item.cdk },
    { "Soul Reaper", Item.reaper }, { "Skull Guitar", Item.guitar }, { "Sweet Chalice", Item.chalice },
    { "toc V3", Item.race3 }, { "Instinct V2", Item.ken2 }, { "Pole V2", Item.pole }, { "Soul Cane", Item.cane },
    { "vo duong", Item.dojo }, { "Dragon Hunter", Item.hunter } }

function Item.step()
    for _, j in ipairs(Item.jobs) do
        local name = j[1]
        if on("items") and not Item.done[name] and os.clock() >= (Item.next[name] or 0) then
            local ok, step, wait = pcall(j[2])
            Fight.force = nil
            if not ok then
                log("lay do " .. name .. " bi loi, 30 phut sau thu lai: " .. tostring(step))
                Item.next[name] = os.clock() + 1800
            elseif step == "xong" then
                log("lay do:", name, "da xong")
                Item.done[name] = true
            elseif step then
                S.step, Item.busyAt = "lay do " .. name .. ": " .. step, os.clock()
                if step == Item.last[name] then Item.same[name] = Item.same[name] + 1 else Item.same[name] = 1 end
                if Item.last[name] ~= step then log(S.step) end
                Item.last[name] = step
                if Item.same[name] >= 4 then        -- lam 4 lan khong qua duoc buoc nay: farm da, nua gio sau thu lai
                    log("ket o buoc", step, "-> 30 phut sau thu lai")
                    Item.next[name], Item.same[name], Item.last[name] = os.clock() + 1800, 0, nil
                end
                return true
            else
                Item.next[name] = os.clock() + (wait or 300)
            end
        end
    end
    return on("shop") and Item.shop() or false
end

-- Kho do: ten -> so luong (cung nguon voi Fruit.stored, nhung lay moi loai).
function Item.stock()
    local svc, conf, out = R.req("ItemReplicationService"), R.req("ItemConfig"), {}
    if not svc or not conf or not svc.IsInitialized then return nil end
    local ok, items = pcall(function() return svc:GetItems(svc.KEYS.QUANTITY) end)
    if not ok or type(items) ~= "table" then return nil end
    for _, it in pairs(items) do
        pcall(function()
            if it.Value > 0 then
                local key = conf.match(it.ItemId):unwrap().Index.StorageKey
                out[key] = (out[key] or 0) + it.Value
            end
        end)
    end
    return out
end

------------------------------ RUONG, TRAI ROI, XUONG, BOSS --------
-- Ruong mang tag "_ChestTagged", het thi server dat IsDisabled = true (ChestSettings.lua:6, ClientChest.lua:169-190).
Chest.skip, Chest.got = {}, 0

function Chest.list()
    local me, out = U.pos(), {}
    for _, c in ipairs(me and game:GetService("CollectionService"):GetTagged("_ChestTagged") or {}) do
        local p = U.posOf(c)
        if p and c:IsDescendantOf(workspace) and not c:GetAttribute("IsDisabled") and Nav.world(p) == Nav.world(me)
            and (Chest.skip[c] or 0) < os.clock() then
            table.insert(out, { c = c, p = p, d = (p - me).Magnitude })
        end
    end
    table.sort(out, function(x, y) return x.d < y.d end)
    return out
end

function Chest.step()
    if Cfg.farmPlace ~= "chest" then return false end
    local e = Chest.list()[1]
    if not e then return false end
    S.step, S.phase, S.status = "nhat ruong", "bay", "bay toi ruong " .. e.c.Name
    Chest.skip[e.c] = os.clock() + 300
    if Nav.go(e.p, nil, 2) then
        local t0 = os.clock()
        while U.running() and e.c.Parent and not e.c:GetAttribute("IsDisabled") and os.clock() - t0 < 1.5 do task.wait(0.1) end
        if not e.c.Parent or e.c:GetAttribute("IsDisabled") then Chest.got, S.goodAt = Chest.got + 1, os.clock() end
    end
    return true
end

-- Trai roi nam thang trong workspace voi ten "Sand Fruit" (dump: Workspace.Sand Fruit.ClientEatScript).
Fruit.badDrop, Fruit.fullUntil = {}, 0

function Fruit.drops()
    local out = {}
    for _, t in ipairs(workspace:GetChildren()) do
        if t.Name:match("Fruit%s*$") and (t:IsA("Tool") or t:IsA("Model")) and t:FindFirstChild("Handle") then
            table.insert(out, { t = t, p = U.posOf(t.Handle) })
        end
    end
    return out
end

function Fruit.step()
    if not on("fruit") or os.clock() < Fruit.fullUntil then return false end
    local me = U.pos()
    for _, e in ipairs(me and Fruit.drops() or {}) do
        if (Fruit.badDrop[e.t] or 0) < os.clock() and Nav.world(e.p) == Nav.world(me) then
            Fruit.badDrop[e.t] = os.clock() + 600
            S.step, S.phase, S.status = "nhat " .. e.t.Name, "bay", "bay toi " .. e.t.Name
            local name, there, t0 = e.t.Name, Nav.go(e.p, function() return U.running() and e.t.Parent == workspace end, 2), os.clock()
            while there and U.running() and e.t.Parent == workspace and os.clock() - t0 < 3 do task.wait(0.1) end
            local got = Fruit.held()
            log("nhat " .. name .. " ->", #got > 0 and "duoc" or "khong duoc")
            for _, t in ipairs(got) do
                if not Fruit.store(t) then Fruit.fullUntil = os.clock() + 1800 end
            end
            return true
        end
    end
    return false
end

-- Doi xuong o Death King (NPCs_Halloween1.lua:31-89). Chi doi mon ngau nhien, mon khac de nguoi dung tu chon.
Shop.nextBones = 0
function Shop.bones()
    local now = os.clock()
    if not on("bonesTrade") or Cfg.farmPlace ~= "bones" or R.sea() ~= 3 or now < Shop.nextBones
        or not Npc.find("Death King", true) then return false end
    Shop.nextBones = now + 1800
    S.step = "doi xuong"
    if not Npc.go("Death King") then return true end
    local have, pages, left, mins = R.commF("Bones", "Check")
    if type(have) ~= "number" or type(pages) ~= "table" or type(pages[1]) ~= "table" then return true end
    local pick, names = nil, {}
    for i, o in pairs(pages[1]) do
        table.insert(names, tostring(o[1]) .. "=" .. tostring(o[2]))
        if tostring(o[1]):lower():find("random", 1, true) and type(o[2]) == "number" then pick = { i = i, cost = o[2] } end
    end
    log("xuong:", have, "| con", left, "luot |", table.concat(names, ", "))
    while pick and U.running() and have >= pick.cost and (left or 0) > 0 do
        local r = R.commF("Bones", "Buy", 1, pick.i)
        log("doi xuong ->", r)
        if r ~= 1 then break end
        have, left = have - pick.cost, left - 1
        task.wait(1)
    end
    if left == 0 and type(mins) == "number" then Shop.nextBones = os.clock() + mins * 60 + 30 end
    return true
end

-- Boss cua sea nay: quest co dung 1 muc tieu, cong cac boss khong co quest thuong. Tra ve danh sach ten, ten -> level.
function Boss.names()
    local out, level = {}, {}
    local function add(n, lv)
        if n and not level[n] then
            level[n] = lv or 0
            table.insert(out, n)
        end
    end
    for _, e in ipairs(Quest.npcs()) do
        for _, q in ipairs(type(Quests) == "table" and Quests[e.InternalQuestName] or {}) do
            local mob, count = next(q.Task or {})
            if count == 1 then add(mob, q.LevelReq) end
        end
    end
    if R.sea() == 1 then add("Ice Admiral", 700) end
    if R.sea() == 2 then add("Don Swan", 1000) end
    if R.sea() == 3 then
        for _, n in ipairs(Elite.names) do add(n, 1500) end
        for _, n in ipairs(Cake.names) do add(n, 2200) end
        add("Soul Reaper", 2100)
        add("Tyrant of the Skies", 2550)      -- ha con nay thi tau ngam Submerged moi cho di
        add("Longma", 2000)          -- giu kiem Tushita, sau canh cua 5 cot duoc
    end
    table.sort(out)
    if #out == 0 then out[1] = "-" end
    return out, level
end

-- Di mot vong cac boss dang song, hop level. Danh khong duoc thi 10 phut sau moi quay lai con do.
Boss.skip, Boss.nextAt = {}, os.clock() + Cfg.bossEvery
function Boss.step()
    if not on("bosses") or Cfg.farmPlace ~= "auto" or os.clock() < Boss.nextAt then return false end
    local me = U.pos()
    local names, level = Boss.names()
    for _, n in ipairs(names) do
        local m, spot = nil, nil
        if (level[n] or 0) + 50 <= U.level() and (Boss.skip[n] or 0) < os.clock() then m, spot = Boss.find(n) end
        spot = m and U.posOf(m) or spot
        if me and spot and Nav.world(spot) == Nav.world(me) and Boss.worth(n) then       -- khong qua cong vi viec phu (A8)
            S.step, Boss.skip[n] = "san boss " .. n, os.clock() + 1800
            Kai.boss(n, nil, function() return not on("bosses") end)
            Boss.nextAt = os.clock() + Cfg.bossEvery
            return true
        end
    end
    return false
end

-- Viec phu ma loi thi chi viec do nghi 10 phut, khong duoc keo ca vong farm dung theo (CLAUDE.md A16).
Kai.broken = {}
function Kai.try(name, fn, a)
    if (Kai.broken[name] or 0) > os.clock() then return false end
    local ok, res = pcall(fn, a)
    if ok then return res end
    Kai.broken[name] = os.clock() + 600
    log("viec " .. name .. " bi loi, nghi 10 phut: " .. tostring(res))
    return false
end

-- Toi luot viec phu chua. Dang do mot chuoi lay do (vi du dang trong dia nguc) thi cho lam tiep, toi da gap 4 lan sideSec.
Kai.sideBase, Kai.sideAt = 0, nil
function Kai.side()
    if Cfg.questsPerSide <= 0 or Cfg.farmPlace ~= "auto" then return true end
    local now = os.clock()
    if not Kai.sideAt then
        if S.quests - Kai.sideBase < Cfg.questsPerSide then return false end
        Kai.sideAt = now
        log("xong " .. S.quests - Kai.sideBase .. " quest, toi luot viec phu")
    end
    local spent = now - Kai.sideAt
    if spent < Cfg.sideSec or (spent < Cfg.sideSec * 4 and now - (Item.busyAt or -99) < 5) then return true end
    Kai.sideAt, Kai.sideBase = nil, S.quests
    return false
end

-- Cac viec chen giua hai quest.
function Kai.extra(a)
    if a then return false end
    return Kai.try("cau ca", Fish.step) or Kai.try("Cake Prince", Cake.step) or Kai.try("nhat trai", Fruit.step) or Kai.try("lay do", Item.step) or Kai.try("doi xuong", Shop.bones)
        or Kai.try("san boss", Boss.step) or Kai.try("nhat ruong", Chest.step)
end

------------------------------ DOI SEA ------------------------------
local TRAVEL = {
    { cmd = "TravelMain" },
    { cmd = "TravelDressrosa", npc = "Experienced Captain", hint = "Middle Town", ask = "DressrosaQuestProgress", key = "Dressrosa" },
    { cmd = "TravelZou", npc = "Mr. Captain", hint = "Green Zone", ask = "ZQuestProgress", key = "Zou" },
}

function Kai.leave(cmd)
    if not U.leaveCombat(40) then return end
    local ok, why = Reload.arm()
    if not ok then log("CANH BAO: sang sea moi phai tu bat lai hub --", why) end
    log(cmd, "->", R.commF(cmd))
    S.status = "dang doi sea"
    local t0 = os.clock()
    while alive() and os.clock() - t0 < 25 do task.wait(1) end   -- doi sea thanh cong thi script dung o day
end

-- Bang chon server cua game goi thang lenh Travel tu bat ky dau khi da du dieu kien
-- (ServerBrowser_LocalScript.lua:544-566, 607-643). Khong an thi di gap thuyen truong.
function Kai.travel(sea)
    local t = TRAVEL[sea]
    Kai.leave(t.cmd)
    if not alive() or not U.running() then return true, "doi sang Sea " .. sea end
    if Npc.go(t.npc, t.hint) then
        local r = R.commF(t.ask, t.key)
        log(t.npc, "->", r)
        if r == 0 then
            Kai.leave(t.cmd)
        elseif sea == 2 then
            Kai.detective()     -- "Talk to the Detective again" (DialoguesList.lua:3372-3396)
        end
    end
    return true, "doi sang Sea " .. sea
end

-- true = vua lam mot viec cho chuoi mo sea; false = farm di.
function Kai.progress()
    local sea, lvl = R.sea(), U.level()
    local fn = nil
    if sea == 1 and Cfg.targetSea >= 2 and lvl >= Cfg.sea2Level then fn = Kai.sea2 end
    if sea == 2 and Cfg.targetSea >= 3 and lvl >= Cfg.sea3Level then fn = Kai.sea3 end
    if not fn then
        S.step = sea and "farm o Sea " .. sea or "chua ro dang o sea nao"
        return false
    end
    if os.clock() < Kai.nextTry then
        local w = Kai.waiting
        if not (w and Boss.worth(w.name, w.place)) then return false end
    end
    Kai.waiting = nil
    local busy, step, wait = fn()
    if step ~= S.step then
        log("kaitun:", step)
        S.step, Kai.repeats, S.goodAt = step, 0, os.clock()
    end
    if not busy then
        Kai.nextTry = os.clock() + (wait or 60)
        return false
    end
    Kai.repeats = wait == 0 and 0 or Kai.repeats + 1     -- wait = 0: dang danh quai, khong phai bi ket
    if Kai.repeats >= 6 then
        log("buoc nay lap 6 lan khong tien, farm 5 phut roi thu lai:", step)
        Kai.repeats, Kai.nextTry = 0, os.clock() + 300
        return false
    end
    Kai.nextTry = 0
    return true
end

function Kai.tick()
    local hum = U.humanoid()
    if not U.hrp() or not hum or hum.Health <= 0 then
        Nav.stop()
        S.phase, S.status = "cho", LP.Team == nil and "cho vao team" or "cho hoi sinh"
        task.wait(0.5)
        return
    end
    local a = Quest.active()
    if not a then Farm.finish() end
    if Kai.try("raid", Raid.step, a) then return end
    local hunt = ON.boss and Cfg.bossName and Boss.worth(Cfg.bossName)
    if Shop.want or hunt then
        if Farm.cycle then Farm.cycle.dirty = true end
        if Shop.want then
            Shop.buy()
        else
            S.step = "danh boss " .. Cfg.bossName
            local n = Cfg.bossName
            Kai.boss(n, nil, function() return not ON.boss or Cfg.bossName ~= n end)
        end
        return
    end
    -- Mo sea chi lam giua hai quest: xong quest roi di luon, khoi mat cong bay ve lam tiep.
    if on("unlock") and not (a and on("farm") and a.internal ~= "BartiloQuest") and Kai.progress() then return end
    local side = Kai.side()
    -- Dang giu quest Elite roi thi lam cho xong, khong cho toi luot.
    if on("elite") and (side or (a and (a.unknown or Elite.is(a.mob)))) and Kai.try("Elite", Elite.step, a) then return end
    if side and Kai.extra(a) then return end
    if on("farm") then
        Farm.step(a)
    else
        S.phase, S.status = "cho", "dang cho viec (Auto Farm tat)"
        task.wait(0.5)
    end
end

-- Lam lai tu dau sau khi bi bao dung hinh: go het nhung thu tam chan, bo quest dang giu.
function Kai.reset()
    S.reset, S.goodAt = nil, os.clock()
    Nav.badPortal, Nav.fails = {}, {}
    Farm.skip, Farm.emptySince, Farm.cycle = {}, nil, nil
    Fight.old, Fight.restSince, Fight.low = false, nil, nil
    Herd.free()
    Quest.unblock()
    if Quest.active() then Quest.abandon("dung hinh qua lau") end
end

---------------------------------------------------------------------
-- 14. VONG LAP CHINH
---------------------------------------------------------------------
ON.kaitun = Cfg.autoStart == true

task.spawn(function()
    while alive() do
        if S.reset then
            pcall(Kai.reset)
        elseif U.running() then
            local ok, err = pcall(Kai.tick)
            if not ok then
                S.status = "loi: " .. tostring(err)
                log(S.status)
                task.wait(2)
            end
            task.wait()
        else
            if not ON.tpBusy then Nav.stop() end
            S.phase, S.status = "cho", "dang tat"
            task.wait(0.3)
        end
    end
end)

-- Auto Attack: danh con gan nhat trong tam, khong di chuyen -- dung khi tu dieu khien.
task.spawn(function()
    while alive() do
        local m = ON.attack and not U.running() and Farm.mobs(nil, Cfg.hitRange)[1] or nil
        if m then
            S.target = m
            Fight.swing(m)
            task.wait()
        else
            task.wait(0.2)
        end
    end
end)

-- Canh dung hinh. Hai lan hub dung im that (ban 1.0: 70 phut, ban 2.0: 5 phut) vong lap van chay binh thuong,
-- chi la khong lam duoc gi, nen khong co loi nao hien ra. Dau hieu duy nhat la khong them Exp, khong con nao mat mau.
function Kai.watch(exp)
    if exp ~= S.lastExp then S.lastExp, S.goodAt = exp, os.clock() end
    if not U.running() or S.reset then
        S.goodAt = os.clock()
        return
    end
    local idle = os.clock() - S.goodAt
    if idle < Cfg.stallSec then return end
    local me, a, bad = U.pos(), Quest.active(), 0
    for _, t in pairs(Quest.blocked) do
        if t > os.clock() then bad = bad + 1 end
    end
    log(string.format("DUNG HINH %.0fs -> lam lai tu dau | buoc: %s | dang: %s | %s | quest: %s | NPC %d, quest bi chan %d | %s | %s",
        idle, S.step, S.status, me and string.format("%s (%.0f, %.0f, %.0f)", Nav.world(me), me.X, me.Y, me.Z) or "chua co nhan vat",
        a and tostring(a.internal) .. " " .. tostring(a.mob) or "khong co", #Quest.npcs(), bad, S.swingInfo, S.herd))
    S.goodAt, S.reset = os.clock(), true
end

-- Exp/phut trong 10 phut gan nhat, va gio con lai toi moc ke tiep.
S.samples = {}
every(10, function()
    local lv = U.data("Level")
    if not lv then return end
    table.insert(S.samples, { t = os.clock(), exp = U.expTotal(lv, U.data("Exp")) })
    while #S.samples > 61 do table.remove(S.samples, 1) end
    local a, b = S.samples[1], S.samples[#S.samples]
    Kai.watch(b.exp)
    S.rate = b.t - a.t > 30 and (b.exp - a.exp) / (b.t - a.t) * 60 or nil
    local goal = nil
    for _, g in ipairs({ Cfg.sea2Level, Cfg.sea3Level, LP:GetAttribute("LevelCap") or 2800 }) do
        if not goal and lv < g then goal = g end
    end
    S.eta = nil
    if goal and S.rate and S.rate > 0 then
        S.eta = string.format("Lv %d sau ~%.1f gio", goal, (U.expTotal(goal, 0) - b.exp) / S.rate / 60)
    end
end)

-- Bao do moi nhan: so kho moi 10 giay, chi ke mon truoc do chua co.
S.items = {}
every(10, function()
    local now, old = Item.stock(), Item.had
    if not now then return end
    Item.had = now
    for key, n in pairs(old and now or {}) do
        if not old[key] then
            log("NHAN DUOC:", key, "x" .. n)
            table.insert(S.items, 1, os.date("%H:%M") .. "  " .. key)
            S.items[9] = nil
            if HUB.onItem then pcall(HUB.onItem, key) end
        end
    end
end)

-- Treo may: rot mang, dung yen qua lau hoac server dong thi vao lai va farm tiep. Bi game duoi, bi cam, hay mo tai khoan o
-- may khac thi dung yen: do la quyet dinh cua game hoac cua chu tai khoan.
local Stay = { tries = 0, at = 0, OK = { "Idle", "ConnectionLost", "Timeout", "Packet", "Raknet", "Transport", "Maintenance", "Shutdown", "ServerEmpty", "Playerless" } }
function Stay.may(name)
    for _, word in ipairs(name:find("Attestation", 1, true) and {} or Stay.OK) do
        if name:find(word, 1, true) then return true end
    end
    return false
end
every(5, function()
    if not on("rejoin") then return end
    U.regain()
    local ok, code = pcall(function() return game:GetService("GuiService"):GetErrorCode().Name end)
    if not ok or code == "OK" then return end
    if not Stay.may(code) then
        if Stay.last ~= code then log("mat ket noi (" .. code .. "): khong tu vao lai") end
        Stay.last = code
    elseif Stay.at == 0 then
        Stay.at = os.clock() + 10
        log("mat ket noi (" .. code .. "), 10 giay nua vao lai")
    elseif os.clock() >= Stay.at then
        Stay.tries = Stay.tries + 1
        Stay.at = os.clock() + math.min(300, 30 * 2 ^ (Stay.tries - 1))
        log("vao lai game, lan", Stay.tries)
        Reload.arm()
        pcall(function() game:GetService("TeleportService"):Teleport(game.PlaceId, LP) end)
    end
end)

HUB.ON, HUB.Cfg, HUB.S, HUB.version = ON, Cfg, S, VERSION
HUB.api = { U = U, R = R, Quest = Quest, Nav = Nav, Herd = Herd, Fight = Fight, Farm = Farm, Boss = Boss,
    Npc = Npc, Map = Map, Fruit = Fruit, Shop = Shop, Kai = Kai, Reload = Reload, Elite = Elite,
    Raid = Raid, Cake = Cake, Chest = Chest, Item = Item, Stay = Stay }

local function shutdown()
    HUB.generation = HUB.generation + 1
    for k in pairs(ON) do ON[k] = false end
    Nav.stop()
    -- Da hen executor chay lai hub ma chua kip doi sea thi huy hen (Volt: globalTypes.d.lua:20886).
    if HUB.queued then pcall(function() clearqueueonteleport() end) end
    HUB.queued = nil
    for _, c in ipairs(HUB.connections) do
        pcall(function() c:Disconnect() end)
    end
    HUB.connections = {}
end
HUB.unload = shutdown

do
    local t0 = os.clock()
    while alive() and not R.seaCache and os.clock() - t0 < 5 do task.wait(0.1) end
end
do
    local me = U.pos()
    log(string.format("v%s gen %d | Sea %s | Lv %d | %s | %s", VERSION, GEN, tostring(R.sea()), U.level(),
        me and string.format("dang o %s (%.0f, %.0f, %.0f)", Nav.world(me), me.X, me.Y, me.Z) or "chua co nhan vat", Reload.state()))
end

---------------------------------------------------------------------
-- 15. MENU ZONEHUB (khung cua ZoneHub_Menu_Template.lua, giong BuildAnAI)
---------------------------------------------------------------------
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
    U.regain()
    local old = genv[SG_KEY]
    if typeof(old) == "Instance" then old:Destroy() end
    genv[SG_KEY] = nil
    local logo = resolveGuiParent():FindFirstChild("ZoneHubLiteLogoToggle")
    if logo then logo:Destroy() end
end)

U.regain()
local ZONEHUB_UI_BASE = "https://raw.githubusercontent.com/int7247/ZoneHubUI/main/"
local function loadLib(url, label)
    local lastErr = "unknown"
    for attempt = 1, 5 do
        U.regain()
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
if not alive() then return end      -- trong luc cho mang, nguoi dung da chay ban khac
if not okLib then
    genv[READY_KEY] = true
    warn("[BloxFruits] " .. tostring(Library))
    warn("[BloxFruits] Hub van chay. Tat bang getgenv().BFH.ON.kaitun = false")
    return
end
U.regain()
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
-- Dat mau thang vao Scheme truoc CreateWindow: nut tron cung lay mau tu day.
for key, hex in pairs(THEME) do
    if key ~= "FontFace" then Library.Scheme[key] = Color3.fromHex(hex) end
end
local COLOR = { good = "#A6E3A1", money = "#F9E2AF", info = "#89DCEB", dim = "#A99FB3", bad = "#F38BA8" }
local function paint(color, text)
    return '<font color="' .. COLOR[color] .. '">' .. tostring(text) .. "</font>"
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

-- Dat ngay khi co cua so: menu phia sau co loi thi lan nap sau van go duoc no.
HUB.unload = function()
    shutdown()
    U.regain()
    pcall(function() Library:Unload() end)
end
Library:OnUnload(function()
    shutdown()
    U.regain()
    if HUB.clearEsp then HUB.clearEsp() end
    pcall(function()
        local old = resolveGuiParent():FindFirstChild("ZoneHubLiteLogoToggle")
        if old then old:Destroy() end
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

    track(button.Activated:Connect(function()
        if dragMoved or os.clock() < suppressUntil then return end
        local ok = pcall(window.Toggle, window)
        if not ok then
            local main = Library.ScreenGui and Library.ScreenGui:FindFirstChild("Main", true)
            if main and main:IsA("GuiObject") then
                main.Visible = not main.Visible
            end
        end
    end))

    track(button.InputBegan:Connect(function(input)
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

    track(button.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end))

    track(UserInputService.InputChanged:Connect(function(input)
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

    track(button.MouseEnter:Connect(function()
        pcall(function()
            TweenService:Create(button, TweenInfo.new(0.12), { BackgroundColor3 = LOGO_HOVER }):Play()
            TweenService:Create(stroke, TweenInfo.new(0.12), { Transparency = 0 }):Play()
        end)
    end))
    track(button.MouseLeave:Connect(function()
        pcall(function()
            TweenService:Create(button, TweenInfo.new(0.12), { BackgroundColor3 = LOGO_MAIN }):Play()
            TweenService:Create(stroke, TweenInfo.new(0.12), { Transparency = 0.04 }):Play()
        end)
    end))
end

local function notify(text, sec)
    U.regain()
    pcall(function() Library:Notify({ Title = "ZoneHub", Description = text, Time = sec or 5 }) end)
end

HUB.onItem = function(key) notify("Nhận được: " .. key, 8) end

-- Moi phan cua menu dung rieng: mot phan loi thi cac phan sau van hien.
local function section(name, fn)
    U.regain()
    local ok, err = pcall(fn)
    if not ok then log("UI loi o phan " .. name .. ": " .. tostring(err)) end
end

local lbl, shown = {}, {}
local function label(box, key)
    U.regain()
    lbl[key] = box:AddLabel({ Text = "-", DoesWrap = true, Size = 14 })
end
local function put(key, text)
    if lbl[key] and shown[key] ~= text then     -- chu khong doi thi khong ve lai
        shown[key] = text
        lbl[key]:SetText(text)
    end
end

-- Toggle gan voi ON[key], hoac voi bang khac neu truyen `store`.
local ids = {}      -- key trong ON -> id cua toggle
local function toggle(box, id, text, key, tip, store)
    if not store then store, ids[key] = ON, id end
    U.regain()
    box:AddToggle(id, {
        Text = text, Default = store[key] == true, Tooltip = tip,
        Callback = function(v) store[key] = v end,
    })
end

local function slider(box, id, text, key, min, max, round, suffix, tip)
    U.regain()
    box:AddSlider(id, {
        Text = text, Default = Cfg[key], Min = min, Max = max, Rounding = round, Suffix = suffix or "", Tooltip = tip,
        Callback = function(v) Cfg[key] = v end,
    })
end

-- values: danh sach { chu hien, gia tri }
local function dropdown(box, id, text, key, values, tip)
    local names, map, default = {}, {}, nil
    for _, v in ipairs(values) do
        table.insert(names, v[1])
        map[v[1]] = v[2]
        if v[2] == Cfg[key] then default = v[1] end
    end
    U.regain()
    box:AddDropdown(id, {
        Text = text, Values = names, Default = default or names[1], Tooltip = tip,
        Callback = function(v)
            if v ~= nil and map[v] ~= nil then Cfg[key] = map[v] end
        end,
    })
end

-- Nut bam chay o luong rieng, bam lien tay khong chay hai ban cung luc.
local function button(box, text, fn, tip)
    U.regain()
    local busy = false
    box:AddButton({ Text = text, Tooltip = tip, Func = function()
        if busy then return end
        busy = true
        task.spawn(function()
            local ok, err = pcall(fn)
            busy = false
            if not ok then log("loi nut " .. text .. ": " .. tostring(err)) end
        end)
    end })
end

-- Bat / tat mot toggle ca trong menu lan trong ON (menu co the thieu toggle do neu phan ay loi).
local function flip(key, v)
    local t = Library.Toggles and ids[key] and Library.Toggles[ids[key]]
    U.regain()
    if t then pcall(function() t:SetValue(v) end) end
    ON[key] = v
end

local tabs = {}
for _, t in ipairs({
    { "home", "Home", "house", "Bật tắt nhanh và theo dõi" },
    { "farm", "Farm", "sword", "Việc hub tự làm, gom quái, vũ khí" },
    { "boss", "Boss", "skull", "Boss và raid" },
    { "sea", "Sea", "ship", "Mở sea và đổi sea" },
    { "tp", "Teleport", "map-pin", "Bay tới đảo hoặc NPC" },
    { "misc", "Misc", "wrench", "Võ, Haki, code, tiện ích" },
    { "set", "Settings", "settings", "Lưu cấu hình và đổi màu menu" },
}) do
    section("tab " .. t[1], function() tabs[t[1]] = Window:AddTab(t[2], t[3], t[4]) end)
end

------------------------------ HOME ---------------------------------
section("Tong quan", function()
    local g = tabs.home:AddLeftGroupbox("Tự động", "bot")
    g:AddDivider("Trạng thái")
    label(g, "status")
    label(g, "quest")
    g:AddDivider("Chế độ")
    toggle(g, "BFKaitun", "BẬT FARM", "kaitun",
        "Chỉ cần nút này. Hub nhận nhiệm vụ theo level, gom quái rồi đánh, cộng điểm, bật Haki, mua võ, nhập code tăng EXP và săn Elite ở Sea 3.")
    dropdown(g, "BFPlace", "Farm ở đâu", "farmPlace", { { "Theo level", "auto" }, { "Lâu đài ma (lấy xương)", "bones" },
        { "Đảo bánh (gọi Cake Prince)", "cake" }, { "Nhặt rương (kiếm Beli)", "chest" }, { "Câu cá (thử nghiệm)", "fish" },
        { "Nguyên liệu Godhuman (Sea 3)", "god" }, { "Conjured Cocoa (Sea 3)", "cocoa" }, { "Scrap Metal (Sea 3)", "scrap" },
        { "Mini Tusk (Sea 3)", "tusk" }, { "Demonic Wisp (Sea 3)", "wisp" } },
        "Lâu đài ma cần Sea 3 và level 1975, Đảo bánh cần Sea 3 và level 2200. Chưa đủ thì hub vẫn farm theo level.")
    dropdown(g, "BFQuestMode", "Chọn nhiệm vụ", "questMode", { { "Đúng level hiện có", "level" }, { "EXP nhanh nhất", "exp" } },
        "Đúng level: nhận nhiệm vụ cao nhất mà level của bạn nhận được. EXP nhanh nhất: có thể chọn quái thấp hơn level nếu lên nhanh hơn.")
    label(g, "herd")

    local n = tabs.home:AddRightGroupbox("Nhân vật", "user")
    label(n, "main")
    label(n, "rate")
    label(n, "count")
    local l = tabs.home:AddRightGroupbox("Nhật ký", "scroll-text")
    label(l, "log")
    label(tabs.home:AddRightGroupbox("Đồ mới nhận", "gift"), "items")
    local i = tabs.home:AddRightGroupbox("ZoneHub Info", "info")
    U.regain()
    i:AddLabel("Game: " .. GAME_TITLE, true)
    i:AddLabel("Discord: discord.gg/zonehub", true)
    button(i, "Copy Discord", function()
        if type(setclipboard) == "function" then
            setclipboard("https://discord.gg/zonehub")
            notify("Đã copy link Discord", 3)
        end
    end)
end)

------------------------------ FARM ---------------------------------
section("Farm", function()
    local g = tabs.farm:AddLeftGroupbox("Việc hub tự làm", "list-checks")
    for _, r in ipairs({
        { "farm", "Farm nhiệm vụ theo level" }, { "elite", "Săn Elite ở Sea 3" }, { "codes", "Nhập code 2x EXP" },
        { "stats", "Cộng điểm" }, { "buyBuso", "Mua Buso (25.000)" }, { "buyStyle", "Mua võ mạnh hơn", "Dark Step 150.000, Water Kung-fu 750.000. Võ nâng cấp như Dragon Talon, Godhuman tốn 2,5 đến 5 triệu và 5.000 Fragment, chỉ mua khi thầy chịu dạy." },
        { "buso", "Bật Buso" }, { "team", "Chọn phe khi vào server" }, { "antiAfk", "Chống AFK" },
        { "fruit", "Nhặt trái rơi rồi cất vào kho" }, { "ken", "Bật Instinct để né đòn", "Cần học Instinct trước, mua ở tab Misc." },
        { "ability", "Dùng chiêu tộc", "Bật chiêu tộc V3 và biến hình V4 khi đủ năng lượng." },
        { "bonesTrade", "Đổi xương lấy món ngẫu nhiên", "Chỉ chạy khi chọn farm ở Lâu đài ma." },
        { "bosses", "Săn mọi boss đang sống", "Boss rớt kiếm và phụ kiện. Chỉ đánh boss thấp hơn bạn ít nhất 50 level, xen giữa hai nhiệm vụ." },
        { "items", "Tự làm nhiệm vụ lấy đồ", "Kiếm Saber, chìa khóa Rengoku, đuốc Tushita, kho báu Citizen, tộc V2 (500.000 Beli), tộc V3 (2 triệu), Instinct V2 (5 triệu), Yama, kiếm đôi Cursed Dual Katana, Skull Guitar, võ đường và Dragon Hunter. Kiếm đôi có bước phải đứng cho quái đánh nên nhân vật có thể chết." },
        { "shop", "Tự mua đồ hiếm", "Geppo, Soru, Black Cape, Tomoe Ring, Instinct, kiếm huyền thoại, màu Haki. Chỉ mua khi có gấp đôi giá." },
        { "rejoin", "Rớt mạng thì tự vào lại", "Bị game đuổi hoặc bị cấm thì không vào lại." },
        { "unlock", "Làm nhiệm vụ mở sea", "Chỉ chạy khi chọn sea đích là 2 hoặc 3 ở tab Sea." },
    }) do
        toggle(g, "BFKai_" .. r[1], r[2], r[1], r[3], Cfg.kaitun)
    end

    local s = tabs.farm:AddLeftGroupbox("Điểm và vũ khí", "bar-chart-3")
    local STAT = { { "Cận chiến", "Melee" }, { "Phòng thủ", "Defense" }, { "Kiếm", "Sword" }, { "Súng", "Gun" }, { "Trái ác quỷ", "Demon Fruit" } }
    dropdown(s, "BFWeapon", "Vũ khí", "weaponType", { { "Võ", "Melee" }, { "Kiếm", "Sword" }, { "Trái ác quỷ", "Blox Fruit" } }, "Chưa hỗ trợ súng.")
    dropdown(s, "BFStatKey", "Cộng vào", "statKey", STAT)
    dropdown(s, "BFStatKey2", "Đầy rồi thì cộng vào", "statKey2", STAT)
    slider(s, "BFStatAmt", "Điểm mỗi lần", "statAmount", 1, 100, 0)

    local h = tabs.farm:AddRightGroupbox("Gom quái", "magnet")
    toggle(h, "BFGather", "Gom quái", "gather", "Kéo quái cùng loại về một chỗ. Chỉ kéo được con mà Roblox giao cho máy bạn.", Cfg)
    toggle(h, "BFGatherFirst", "Gom xong mới đánh", "gatherFirst", nil, Cfg)
    U.regain()
    h:AddToggle("BFHitAll", {
        Text = "Đánh xen kẽ nhiều con / 1 con", Default = Cfg.gatherHitAll == true,
        Tooltip = "Một đòn trúng nhiều con, đòn sau chỉ 1 con. Vẫn có thể bị game soi. Tắt thì đòn nào cũng chỉ 1 con.",
        Callback = function(v)
            Cfg.gatherHitAll = v
            Fight.packOk, Fight.trial = nil, { n = 0, good = 0 }      -- bat lai thi thu lai tu dau
        end,
    })
    slider(h, "BFPackHit", "Đòn nhiều trúng", "packHit", 2, 8, 0, " con")
    slider(h, "BFGatherRange", "Phạm vi gom", "gatherRange", 50, 350, 0, " studs")
    h:AddSlider("BFGatherMax", {
        Text = "Số quái mỗi chùm", Default = Cfg.gatherMax, Min = 2, Max = 10, Rounding = 0, Suffix = " con",
        Tooltip = "Bị đánh đau quá thì hub tự gom ít lại.",
        Callback = function(v) Cfg.gatherMax, Herd.size = v, v end,
    })
    label(h, "pack")

    local c = tabs.farm:AddRightGroupbox("Tinh chỉnh", "sliders-horizontal")
    U.regain()
    c:AddSlider("BFSpeed", {
        Text = "Tốc độ bay", Default = Cfg.tweenSpeed, Min = 50, Max = 400, Rounding = 0, Suffix = " studs/s",
        Tooltip = "250 đã chạy ổn. Bị server kéo lại thì hub tự giảm.",
        Callback = function(v)
            Cfg.tweenSpeed = v
            Nav.slow = 1        -- nguoi dung tu dat toc do moi: bo muc giam cu
        end,
    })
    slider(c, "BFHeight", "Đứng cao hơn quái", "farmHeight", 0, 15, 0, " studs")
    slider(c, "BFInterval2", "Nhịp đánh", "attackInterval", 0, 1, 2, " giây", "0 là đúng nhịp của game. Nhanh hơn thì dễ bị soi.")
    slider(c, "BFTargets2", "Mục tiêu mỗi đòn", "maxTargets", 0, 10, 0, "", "0 là tự chọn.")
    toggle(c, "BFAttack", "Tự đánh con gần nhất", "attack", "Dùng khi bạn tự điều khiển: chỉ đánh, không di chuyển.")
    toggle(c, "BFSkills", "Dùng chiêu Z X C V khi đánh", "skills", "Hub bấm phím thay bạn. Chiêu bay theo con trỏ chuột nên có thể trượt.")
    label(c, "swing")
end)

------------------------------ BOSS ---------------------------------
section("Boss", function()
    local g = tabs.boss:AddLeftGroupbox("Săn boss", "skull")
    local names = Boss.names()
    U.regain()
    g:AddDropdown("BFBoss", {
        Text = "Boss", Values = names, Default = names[1],
        Callback = function(v) Cfg.bossName = v end,
    })
    Cfg.bossName = names[1]
    toggle(g, "BFBossHunt", "Đánh boss này khi nó sống", "boss", "Ưu tiên hơn farm. Boss chết thì quay lại farm.")
    toggle(g, "BFSkipBoss", "Bỏ qua nhiệm vụ boss khi farm", "skipBossQuest", "Tắt thì hub nhận cả nhiệm vụ boss khi thấy boss còn sống.", Cfg)
    button(g, "Làm mới danh sách", function()
        local list = Boss.names()
        U.regain()
        Library.Options.BFBoss:SetValues(list)
    end)
    local e = tabs.boss:AddRightGroupbox("Boss đang sống", "radar")
    label(e, "alive")
end)

section("Raid", function()
    local g, chips = tabs.boss:AddRightGroupbox("Raid (thử nghiệm)", "flame"), {}
    for _, n in ipairs({ "Flame", "Ice", "Quake", "Light", "Dark", "Spider", "Magma", "Buddha", "Sand", "Phoenix", "Dough" }) do
        table.insert(chips, { n, n })
    end
    toggle(g, "BFRaid", "Tự đi raid", "raid", "Cần level 1100, Sea 2 hoặc 3. Tốn 100.000 Beli mỗi lần, Phoenix và Dough tốn 1.000 Fragment.", Cfg.kaitun)
    dropdown(g, "BFRaidChip", "Loại chip", "raidChip", chips)
    toggle(g, "BFRaidAwaken", "Xong raid thì thức tỉnh chiêu", "raidAwaken", "Tốn Fragment, cho trái bạn đang dùng.", Cfg)
    label(g, "raid")
end)

------------------------------ SEA ----------------------------------
local TRAVEL_CMD = { "TravelMain", "TravelDressrosa", "TravelZou" }
section("Sea", function()
    local g = tabs.sea:AddLeftGroupbox("Tự mở sea", "ship")
    dropdown(g, "BFTargetSea", "Farm tới sea nào thì ở lại", "targetSea", { { "Sea 1", 1 }, { "Sea 2", 2 }, { "Sea 3", 3 } },
        "Đủ level (700, 1500) thì hub tự làm nhiệm vụ mở sea. Đang ở sea cao hơn thì hub không quay về.")
    label(g, "sea2")
    label(g, "sea3")
    button(g, "Xem tiến độ", function()
        local function mark(v, text) return paint(v and "good" or "dim", (v and "[x] " or "[  ] ") .. text) end
        local p, b, z, un = R.commF("DressrosaQuestProgress"), R.commF("BartiloQuestProgress"), R.commF("ZQuestProgress", "Check"), R.commF("GetUnlockables")
        p, b = type(p) == "table" and p or {}, type(b) == "table" and b or {}
        U.regain()
        put("sea2", "Mở Sea 2\n" .. mark(p.TalkedDetective, "Military Detective") .. "\n" .. mark(p.UsedKey, "Mở cửa bằng chìa") .. "\n"
            .. mark(p.KilledIceBoss, "Hạ Ice Admiral"))
        put("sea3", "Mở Sea 3\n" .. mark(b.DidPlates, "Bartilo") .. "\n" .. mark(type(un) == "table" and un.FlamingoAccess, "Trevor") .. "\n"
            .. mark(z == 0 or z == 1, "Hạ Don Swan") .. "\n" .. mark(z == 1, "Hạ rip_indra"))
    end)
    local t = tabs.sea:AddLeftGroupbox("Trái đưa cho Trevor", "apple")
    U.regain()
    t:AddLabel("Trevor lấy hẳn một trái. Hub đưa trái rẻ nhất trong mức cho phép, không bao giờ đưa Buddha và Portal.", true)
    t:AddSlider("BFTrevorMax", {
        Text = "Giá tối đa", Default = Cfg.trevorMaxFruit / 1e6, Min = 1, Max = 5, Rounding = 1, Suffix = " triệu",
        Callback = function(v) Cfg.trevorMaxFruit = v * 1e6 end,
    })
    toggle(t, "BFTrevorRoll", "Thiếu trái thì mua ngẫu nhiên", "trevorRoll", "Tốn Beli, 2 giờ một lần.", Cfg)

    local d = tabs.sea:AddRightGroupbox("Đổi sea", "arrow-left-right")
    for i = 1, 3 do
        button(d, "Qua Sea " .. i, function() Kai.leave(TRAVEL_CMD[i]) end)
    end
    label(d, "reload")
end)

------------------------------ TELEPORT -----------------------------
local function flyTo(pos)
    if U.running() then return notify("Tắt BẬT FARM trước đã.", 4) end
    ON.tpBusy = true
    local ok = Nav.go(pos, function() return ON.tpBusy == true end, 5)
    ON.tpBusy = false
    Nav.stop()
    if not ok then notify("Không tới được chỗ đó.", 4) end
end

section("Teleport", function()
    local at = {}      -- chu trong danh sach -> toa do
    local function spots()
        local out = {}
        for _, s in ipairs(Map.spots()) do
            at[s.name] = s.pos + Vector3.new(0, 30, 0)
            table.insert(out, s.name)
        end
        return out
    end
    local function npcs()
        local out, level = {}, {}
        for _, e in ipairs(Quest.npcs()) do
            local q = type(Quests) == "table" and Quests[e.InternalQuestName] or nil
            local lv = q and q[1] and q[1].LevelReq or 0
            local text = "[" .. lv .. "] " .. tostring(e.NPCName)
            if not level[text] then
                at[text], level[text] = e.Position + Vector3.new(0, 3, 0), lv
                table.insert(out, text)
            end
        end
        table.sort(out, function(a, b)
            if level[a] ~= level[b] then return level[a] < level[b] end
            return a < b
        end)
        return out
    end
    local g, n = tabs.tp:AddLeftGroupbox("Đảo", "palmtree"), tabs.tp:AddRightGroupbox("NPC nhiệm vụ", "user")
    local list, who = spots(), npcs()
    U.regain()
    g:AddDropdown("BFSpot", { Text = "Địa điểm", Values = list, Default = nil })
    button(g, "Bay tới địa điểm", function()
        local p = at[Library.Options.BFSpot.Value or ""]
        if p then flyTo(p) end
    end)
    button(g, "Dừng bay", function() ON.tpBusy = false end)
    button(g, "Làm mới danh sách", function()
        local a, b = spots(), npcs()
        U.regain()
        Library.Options.BFSpot:SetValues(a)
        Library.Options.BFNpc:SetValues(b)
    end)
    U.regain()
    n:AddDropdown("BFNpc", { Text = "NPC", Values = who, Default = nil })
    button(n, "Bay tới NPC", function()
        local p = at[Library.Options.BFNpc.Value or ""]
        if p then flyTo(p) end
    end)
end)

------------------------------ MISC ---------------------------------
section("Vo va Haki", function()
    local g, names, byName = tabs.misc:AddLeftGroupbox("Mua võ và Haki", "swords"), {}, {}
    for i, item in ipairs(Shop.goods) do
        local power = item.key and U.apart(Fight.power, item.key)
        names[i] = item[1] .. (power and string.format(" [%.1f]", power) or "")
        byName[names[i]] = item
    end
    U.regain()
    g:AddDropdown("BFGoods", { Text = "Món", Values = names, Default = names[1],
        Tooltip = "Số trong [ ] là sát thương gốc mỗi đòn. Võ ban đầu là 9." })
    button(g, "Bay tới NPC và mua", function() Shop.want = byName[Library.Options.BFGoods.Value] end)
    toggle(g, "BFRoll", "Mua trái ngẫu nhiên mỗi 2 giờ", "rollFruit", "Tốn Beli, giá tăng theo level. Mua xong cất vào kho.")
end)

section("Remote nhanh", function()
    local g = tabs.misc:AddLeftGroupbox("Rèn và câu cá", "hammer")
    button(g, "Rèn kiếm hoặc súng đang cầm", function()
        local tool = nil
        for _, t in ipairs(U.tools()) do
            if (t.ToolTip == "Sword" or t.ToolTip == "Gun") and (not tool or t.Parent == LP.Character) then tool = t end
        end
        if not tool then return notify("Trong túi không có kiếm hay súng", 4) end
        Shop.want = { "ren " .. tool.Name, "Blacksmith", fn = function() return Item.forge(tool) end, done = function(s) notify(s, 5) end }
    end, "Bay tới Blacksmith rồi rèn. Tốn nguyên liệu. Không cầm gì thì lấy cây có trong túi.")
    button(g, "Bán hết cá", function()
        task.spawn(function() notify("Fisherman: " .. tostring(Fish.job("SellFish") or "đứng cạnh Fisherman rồi bấm lại"), 5) end)
    end, "Đứng cạnh Fisherman. Game giữ lại cá yêu thích và con nặng nhất mỗi loài.")
    label(g, "remote")
end)

section("Code va phe", function()
    local g = tabs.misc:AddLeftGroupbox("Code", "ticket")
    U.regain()
    g:AddInput("BFCode", { Text = "Nhập code", Default = "", Placeholder = "Dán code rồi Enter", Finished = true,
        Callback = function(code)
            if code and code ~= "" then
                task.spawn(function() notify(code .. ": " .. tostring(Shop.redeem(code))) end)
            end
        end })
    local t = tabs.misc:AddLeftGroupbox("Phe", "flag")
    dropdown(t, "BFTeam", "Phe khi vào server", "team", { { "Hải tặc", "Pirates" }, { "Hải quân", "Marines" } })
end)

section("Tien ich", function()
    local g = tabs.misc:AddRightGroupbox("Khác", "settings")
    U.regain()
    g:AddToggle("BFNoRender", {
        Text = "Tắt hình 3D khi treo máy", Default = false,
        Callback = function(v) pcall(function() RunService:Set3dRenderingEnabled(not v) end) end,
    })
    g:AddToggle("BFLowFps", {
        Text = "Giới hạn 20 FPS khi treo máy", Default = false, Tooltip = "Máy đỡ nóng, mở nhiều acc nhẹ hơn.",
        Callback = function(v) pcall(function() setfpscap(v and 20 or 60) end) end,
    })
    -- Home Point cua nut "home" (DialoguesList.lua:478-509), khac diem hoi sinh khi chet.
    button(g, "Đặt Home Point", function()
        local r = R.commF("SetSpawnPoint")
        notify((r == nil and "Server không trả lời") or (r == 0 and "Chỉ phe Hải tặc đặt được Home Point")
            or (r == -1 and "Chưa được: đứng sát NPC rồi bấm lại") or "Đã đặt Home Point ở đây")
    end, "Đứng cạnh NPC Set Home Point rồi bấm.")
    button(g, "In chẩn đoán", function()
        log("module: Quests", Quests ~= nil, "Global", R.Global ~= nil, "Guide", R.GuideModule ~= nil,
            "CombatUtil", R.CombatUtil ~= nil, "Realm", R.Realm ~= nil, "| NPC", #Quest.npcs())
        log("nhip danh:", S.swingInfo, "| duong danh:", S.hitPath, "| bi keo lai:", Nav.pulled, "| chet:", S.deaths)
        log("gom quai:", S.herd, "| mot don trung ca chum:", Fight.packOk, "| keo hut:", Herd.snaps)
        local a = Quest.active()
        log("quest dang co:", a and a.internal, a and a.mob, a and a.done, "/", a and a.need)
    end, "Ghi thông tin ra console để gửi khi hub bị lỗi.")
    button(g, "Tắt hết", function()
        for key in pairs(ids) do flip(key, false) end
        ON.tpBusy = false
        Shop.want = nil
        Nav.stop()
    end)
    U.regain()
    g:AddLabel("Ẩn / hiện menu: Ctrl phải", true)
    button(g, "Tắt hub", function() HUB.unload() end)
end)

------------------------------ ESP ----------------------------------
-- Chi ve tren may minh: ten va khoang cach cua trai roi, ruong, boss.
local Esp = { box = nil, tags = {} }

function Esp.clear()
    U.regain()
    for _, e in pairs(Esp.tags) do pcall(function() e.gui:Destroy() end) end
    Esp.tags = {}
end

function Esp.draw(inst, part, text, color)
    local e = Esp.tags[inst]
    if not e then
        local gui, t = Instance.new("BillboardGui"), Instance.new("TextLabel")
        gui.Name, gui.AlwaysOnTop, gui.Size = "ZoneHubEsp", true, UDim2.fromOffset(180, 34)
        gui.Adornee, gui.Parent = part, resolveGuiParent()
        t.BackgroundTransparency, t.Size, t.Font, t.TextSize = 1, UDim2.fromScale(1, 1), Enum.Font.RobotoMono, 13
        t.TextStrokeTransparency, t.TextColor3, t.Parent = 0.4, Color3.fromHex(COLOR[color]:sub(2)), gui
        e = { gui = gui, t = t }
        Esp.tags[inst] = e
    end
    e.t.Text, e.live = text, true
end

HUB.clearEsp = Esp.clear

every(1, function()
    local me, list = U.pos(), {}
    if not (ON.espFruit or ON.espChest or ON.espBoss) or not me then
        if next(Esp.tags) then Esp.clear() end
        return
    end
    if ON.espFruit then
        for _, e in ipairs(Fruit.drops()) do table.insert(list, { e.t, e.t.Handle, e.t.Name, e.p, "info" }) end
    end
    if ON.espChest then
        for i, e in ipairs(Chest.list()) do
            local part = e.c:IsA("BasePart") and e.c or e.c:FindFirstChildWhichIsA("BasePart", true)
            if i <= 40 and part then table.insert(list, { e.c, part, "Rương", e.p, "money" }) end
        end
    end
    if ON.espBoss then
        for _, n in ipairs((Boss.names())) do
            local m = Boss.find(n)
            if m then table.insert(list, { m, m:FindFirstChild("HumanoidRootPart"), n, U.posOf(m), "bad" }) end
        end
    end
    U.regain()
    for _, e in pairs(Esp.tags) do e.live = false end
    for _, x in ipairs(list) do
        if x[2] then Esp.draw(x[1], x[2], string.format("%s\n%.0f studs", x[3], (x[4] - me).Magnitude), x[5]) end
    end
    for k, e in pairs(Esp.tags) do
        if not e.live then
            e.gui:Destroy()
            Esp.tags[k] = nil
        end
    end
end)

section("ESP", function()
    local g = tabs.misc:AddRightGroupbox("Hiện vị trí", "eye")
    toggle(g, "BFEspFruit", "Trái ác quỷ rơi", "espFruit")
    toggle(g, "BFEspChest", "Rương", "espChest")
    toggle(g, "BFEspBoss", "Boss", "espBoss")
end)

section("nut tron", function() ensureLogoToggle(Window) end)

------------------------------ CAP NHAT NHAN ------------------------
local PHASE = { bay = "Đang bay", gom = "Đang gom quái", danh = "Đang đánh quái", nghi = "Đang hồi máu", cho = "Đang chờ" }
local function big(n)
    n = tonumber(n) or 0
    if n >= 1e9 then return string.format("%.2f tỷ", n / 1e9) end
    if n >= 1e6 then return string.format("%.1f triệu", n / 1e6) end
    return string.format("%.0f", n)
end

every(0.5, function()
    -- Tinh het chu truoc (co goi ham cua game), lay lai quyen, roi moi dung toi UI.
    local a, boost, text = Quest.active(), Shop.boost(), {}
    text.status = U.running() and paint("good", "<b>" .. (PHASE[S.phase] or "Đang chạy") .. "</b>") .. "\n" .. paint("dim", S.status)
        or paint("dim", "Đang tắt")
    text.quest = a and a.mob and string.format("Nhiệm vụ: %s  %s/%s", a.mob, tostring(a.done), tostring(a.need)) or paint("dim", "Chưa có nhiệm vụ")
    text.main = string.format("Sea %s  •  Level %s\n%s", tostring(R.sea() or "?"), paint("info", U.level()),
        paint("money", big(U.data("Beli")) .. " Beli") .. "  •  " .. big(U.data("Fragments")) .. " Fragment")
    text.rate = (S.rate and paint("good", "+" .. big(S.rate) .. " EXP/phút") or paint("dim", "Đang đo EXP"))
        .. (S.eta and "\n" .. S.eta or "") .. (boost > 0 and string.format("\n2x EXP còn %.0f phút", boost / 60) or "")
    text.count = string.format("Giết %d  •  Xong %d nhiệm vụ  •  Chết %d", S.kills, S.quests, S.deaths)
    text.herd = paint("dim", "Chùm: " .. (Cfg.gather and S.herd or "tắt"))
    text.pack = "Đánh xen kẽ " .. Cfg.packHit .. " / 1 con: " .. ((not (Cfg.gather and Cfg.gatherHitAll) and "tắt") or (Fight.packOk == nil and "đang thử")
        or (Fight.packOk and paint("good", "được") or paint("bad", "không, server chỉ tính một con")))
    text.raid = paint("dim", "Raid: " .. Raid.info)
    text.swing = paint("dim", "Nhịp đánh: " .. S.swingInfo)
    text.remote = paint("dim", string.format("Câu cá: %d con\nTộc V3: %s\nVõ đường: %s", Fish.got, S.raceTask or "chưa nhận", S.dojo or "chưa nhận"))
    text.items = #S.items > 0 and paint("money", table.concat(S.items, "\n")) or paint("dim", "Chưa có món mới")
    text.log = #S.events > 0 and table.concat(S.events, "\n") or paint("dim", "Chưa có gì")
    U.regain()
    for key, value in pairs(text) do put(key, value) end
end)

every(5, function()
    local up = {}
    for _, n in ipairs((Boss.names())) do
        local m, spot = Boss.find(n)
        if m or spot then table.insert(up, n) end
    end
    local reload = Reload.state()
    U.regain()
    put("alive", #up > 0 and table.concat(up, "\n") or paint("dim", "Không thấy boss nào"))
    put("reload", paint("dim", reload))
end)

------------------------------ CAU HINH -----------------------------
section("Settings", function()
    SaveManager:SetLibrary(Library)
    SaveManager:IgnoreThemeSettings()
    SaveManager:SetIgnoreIndexes({ "MenuKeybind", "BFKaitun", "BFBossHunt", "BFSpot", "BFNpc", "BFBoss", "BFCode", "BFGoods" })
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
notify(GAME_TITLE .. (ON.kaitun and " đã tải xong, đang farm." or " đã tải xong! Gạt BẬT FARM ở tab Home."), 6)
