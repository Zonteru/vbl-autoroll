--[[
    VBL AutoRoll+  (Volleyball Legends)  -  rewrite / clean version

    Fitur:
      - Auto Roll Style & Ability (Roll remote, target banyak, Lucky/Normal)
      - Daftar lengkap style (dari data game) + rarity, tinggal pilih di dropdown
      - Auto Lock: begitu target kena, slot langsung dikunci (ToggleLockSlot)
      - Auto Reroll Daily (MasterySkip / Gem / Yen)
      - Auto Season Roll
      - Auto Farm level -> lobby -> redeem code -> rejoin -> auto roll
      - Heaven Fix Lag + FPS counter
      - Hop Server (cari server lain di place yang sama)
      - Auto Rollback + Rejoin, Auto Execute setelah rejoin

    Cara pakai:
      loadstring(game:HttpGet("https://raw.githubusercontent.com/Zonteru/vbl-autoroll/main/vbl_autoroll.lua"))()
]]

local VERSION = "v1.0"

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")

local LP = Players.LocalPlayer
while not LP do
    task.wait()
    LP = Players.LocalPlayer
end

local genv = (type(getgenv) == "function" and getgenv()) or _G

local FOLDER = "VBLAutoRoll"
local FILE = FOLDER .. "/config.json"
local RAW_URL = "https://raw.githubusercontent.com/Zonteru/vbl-autoroll/main/vbl_autoroll.lua"

-- =====================================================================
-- DATA (dari game: RS.Content.Style dan RS.Content.Ability)
-- =====================================================================
local STYLE_LIST = {
    { "Hakochi", "Common" }, { "Hinto", "Common" }, { "Kishoti", "Common" },
    { "Sagumi", "Common" }, { "Tonkura", "Common" }, { "Yachikusai", "Common" },
    { "Imaezi", "Rare" }, { "Ninyoku", "Rare" }, { "Oyatsu", "Rare" }, { "Tsuchiro", "Rare" },
    { "Azmei", "Legendary" }, { "Kozei", "Legendary" }, { "Kyoshin", "Legendary" },
    { "Sazuroku", "Legendary" }, { "Uchikai", "Legendary" }, { "Yokai", "Legendary" },
    { "Yomosuke", "Legendary" },
    { "Bakuri", "Godly" }, { "Hirakumi", "Godly" }, { "Kyamo", "Godly" }, { "Okazu", "Godly" },
    { "Akuto", "Secret" }, { "Feiko", "Secret" }, { "Hidari", "Secret" }, { "Ibara", "Secret" },
    { "Jinko", "Secret" }, { "Kazana", "Secret" }, { "Kijo", "Secret" }, { "Kisuki", "Secret" },
    { "Koruto", "Secret" }, { "Kumo", "Secret" }, { "Mikage", "Secret" }, { "Okuro", "Secret" },
    { "Riku", "Secret" }, { "Roketto", "Secret" }, { "Sanju", "Secret" }, { "Shiro", "Secret" },
    { "Taichou", "Secret" }, { "Timeskip Hinto", "Secret" }, { "Timeskip Kyamo", "Secret" },
    { "Timeskip Okazu", "Secret" }, { "Yogan", "Secret" },
    { "Akari", "Ultra" }, { "Hakka", "Ultra" }, { "Mamori", "Ultra" }, { "Ronin", "Ultra" },
    { "Encho", "Evo" }, { "Ikasama", "Evo" },
}

local ABILITY_LIST = {
    { "Rolling Thunder", "Common" }, { "Super Sprint", "Common" }, { "Team Spirit", "Common" },
    { "Boom Jump", "Rare" }, { "Moonball", "Rare" },
    { "Steel Block", "Legendary" }, { "Zero Gravity Set", "Legendary" },
    { "Curve Spike", "Godly" }, { "Divine Strength", "Godly" }, { "Redirection Jump", "Godly" },
    { "Extra Touch", "Secret" }, { "Magnetic Pull", "Secret" }, { "Shield Breaker", "Secret" },
    { "Lead Feet", "Secret" },
}

local STYLE_RARITY, ABILITY_RARITY = {}, {}
local STYLE_LABELS, ABILITY_LABELS = {}, {}
for _, it in ipairs(STYLE_LIST) do
    STYLE_RARITY[it[1]] = it[2]
    STYLE_LABELS[#STYLE_LABELS + 1] = it[1] .. " (" .. it[2] .. ")"
end
for _, it in ipairs(ABILITY_LIST) do
    ABILITY_RARITY[it[1]] = it[2]
    ABILITY_LABELS[#ABILITY_LABELS + 1] = it[1] .. " (" .. it[2] .. ")"
end

local TIER_ORDER = { "Common", "Rare", "Epic", "Legendary", "Godly", "Secret", "Ultra", "Evo" }
local TIER_RANK = {}
for i, t in ipairs(TIER_ORDER) do TIER_RANK[t] = i end

local KIND_TIERS = { style = {}, ability = {} }
for _, pair in ipairs({ { "style", STYLE_LIST }, { "ability", ABILITY_LIST } }) do
    local seen = {}
    for _, it in ipairs(pair[2]) do
        if not seen[it[2]] then
            seen[it[2]] = true
            KIND_TIERS[pair[1]][#KIND_TIERS[pair[1]] + 1] = it[2]
        end
    end
end

-- Normalisasi pilihan tier (tabel / string tunggal) -> array tier valid berurutan sesuai TIER_ORDER.
local function cleanTierList(kind, values)
    local valid = {}
    for _, t in ipairs(KIND_TIERS[kind] or {}) do valid[t] = true end
    if type(values) == "string" then values = { values } end
    local picked = {}
    if type(values) == "table" then
        for _, v in ipairs(values) do
            if type(v) == "string" and valid[v] then picked[v] = true end
        end
    end
    local out = {}
    for _, t in ipairs(TIER_ORDER) do
        if picked[t] then out[#out + 1] = t end
    end
    return out
end

local REWARD_ASSET_MAP = {
    ["88928317881727"] = "MasterySkip",
    ["140161083217291"] = "Gem",
    ["85819038158646"] = "Yen",
}
local REWARD_ALIASES = {
    maskip = "masteryskip", masteryskip = "masteryskip", mastery = "masteryskip", skip = "masteryskip",
    gem = "gem", gems = "gem",
    yen = "yen", yens = "yen", cash = "yen", money = "yen", coins = "yen",
}
local PRESET_TARGETS = {
    "MasterySkip (Maskip)",
    "Gem",
    "Yen",
    "MasterySkip, Gem",
    "MasterySkip, Gem, Yen",
    "Custom (Input below)",
}
local PRESET_MAP = {
    ["MasterySkip (Maskip)"] = "MasterySkip",
    ["Gem"] = "Gem",
    ["Yen"] = "Yen",
    ["MasterySkip, Gem"] = "MasterySkip, Gem",
    ["MasterySkip, Gem, Yen"] = "MasterySkip, Gem, Yen",
}
-- Kode redeem: fallback bawaan; daftar terbaru di-fetch otomatis dari internet
local CODES = {
    "ITSCAT_70K", "ITSCAT_70K_AGAIN", "KRAZY_130K", "KEEP_ON_SPINNING",
    "DAILY_RETURNS", "ENCHO_IS_BACK", "BYE_2026", "SERVERS_ARE_SUFFERING",
    "PLEASE_GIMME_AKARI", "SPINS_TEST_CODE", "UPDATE_101", "MERRY_CHRISTMAS",
    "LEAD_FEET_IS_BACK", "UPDATE_100", "TSH_IS_BACK", "CLANS",
    "UPDATE_99", "SEASON_21", "LET_IT_SNOW", "HIGH_NOON", "KORUTO",
    "UPDATE_98", "LUCKYTURKEY", "TURKEY_STAMPEDE", "YOGAN_RETURNS",
    "UPDATE_97", "UPDATE_96",
}
local CODES_URL = "https://raw.githubusercontent.com/Zonteru/vbl-autoroll/main/codes.txt"
local KODEGG_URL = "https://kodegg.com/en/roblox/volleyball-legends"
local BEEBOM_URL = "https://beebom.com/haikyuu-legends-codes/"
local CODES_CACHE_FILE = FOLDER .. "/codes_cache.txt"

local DELAYS = { 0, 0.1, 0.15, 0.2, 0.25, 0.3, 0.5 }
local MIN_TARGET_LEVEL = 15
local INFINITE_LEVEL = 999

-- =====================================================================
-- CONFIG
-- =====================================================================
local function clampTargetLevel(val)
    local n = tonumber(val)
    if not n then return MIN_TARGET_LEVEL end
    return math.max(math.floor(n), 1)
end

local function freshCfg()
    return {
        style = { target = "", tiers = {}, tierExact = false, lucky = false, autoLock = true, on = false },
        ability = { target = "", tiers = {}, tierExact = false, lucky = false, autoLock = true, on = false },
        daily = {
            preset = "MasterySkip (Maskip)",
            target = "MasterySkip",
            minAmount = 1,
            slot = 1,
            all = false,
            skipCompleted = true,
            on = false,
        },
        farm = { on = false, fixLag = false, targetLevel = MIN_TARGET_LEVEL, codesDone = false, interval = 0.01 },
        season = { on = false },
        max = 10,
        delay = 0,
        rollback = true,
        autoExecute = true,
    }
end
local cfg = freshCfg()

-- Reset isi cfg tanpa mengganti tabel (biar referensi C di tiap tab tetap valid).
local function resetCfgInPlace()
    local fresh = freshCfg()
    for k, v in pairs(fresh) do
        if type(v) == "table" and type(cfg[k]) == "table" then
            local cur = cfg[k]
            for kk in pairs(cur) do cur[kk] = nil end
            for kk, vv in pairs(v) do cur[kk] = vv end
        else
            cfg[k] = v
        end
    end
end

local function saveCfg()
    pcall(function()
        if type(makefolder) == "function" and type(isfolder) == "function" and not isfolder(FOLDER) then
            makefolder(FOLDER)
        end
        if type(writefile) == "function" then
            writefile(FILE, HttpService:JSONEncode(cfg))
        end
    end)
end

local function applyCfgData(d, keepFixLag)
    if type(d) ~= "table" then return end
    for _, k in ipairs({ "style", "ability" }) do
        if type(d[k]) == "table" then
            if type(d[k].target) == "string" then cfg[k].target = d[k].target end
            if type(d[k].tiers) == "table" then
                cfg[k].tiers = cleanTierList(k, d[k].tiers)
            elseif type(d[k].tier) == "string" and d[k].tier ~= "" then
                cfg[k].tiers = cleanTierList(k, { d[k].tier }) -- format lama (tier tunggal)
            end
            cfg[k].tierExact = d[k].tierExact == true
            cfg[k].lucky = d[k].lucky == true
            cfg[k].autoLock = d[k].autoLock ~= false
            cfg[k].on = d[k].on == true
        end
    end
    if type(d.daily) == "table" then
        if type(d.daily.preset) == "string" and table.find(PRESET_TARGETS, d.daily.preset) then
            cfg.daily.preset = d.daily.preset
        end
        if type(d.daily.target) == "string" then cfg.daily.target = d.daily.target end
        if tonumber(d.daily.minAmount) then cfg.daily.minAmount = math.max(1, math.floor(tonumber(d.daily.minAmount))) end
        if tonumber(d.daily.slot) then cfg.daily.slot = math.clamp(math.floor(tonumber(d.daily.slot)), 1, 3) end
        cfg.daily.all = d.daily.all == true
        cfg.daily.skipCompleted = d.daily.skipCompleted ~= false
        cfg.daily.on = d.daily.on == true
    end
    if type(d.farm) == "table" then
        cfg.farm.on = d.farm.on == true
        cfg.farm.fixLag = (keepFixLag == true) and d.farm.fixLag == true or false
        cfg.farm.codesDone = d.farm.codesDone == true
        if tonumber(d.farm.interval) then cfg.farm.interval = math.max(tonumber(d.farm.interval), 0.005) end
        if tonumber(d.farm.targetLevel) then cfg.farm.targetLevel = clampTargetLevel(d.farm.targetLevel) end
    end
    if type(d.season) == "table" then cfg.season.on = d.season.on == true end
    if tonumber(d.max) then cfg.max = math.clamp(math.floor(tonumber(d.max)), 1, 25) end
    if table.find(DELAYS, tonumber(d.delay)) then cfg.delay = tonumber(d.delay) end
    if d.rollback == false then cfg.rollback = false end
    if d.autoExecute == false then cfg.autoExecute = false end
end

local function loadCfg()
    pcall(function()
        if type(isfile) ~= "function" or not isfile(FILE) then return end
        applyCfgData(HttpService:JSONDecode(readfile(FILE)), false)
    end)
end
loadCfg()

-- =====================================================================
-- SAVED CONFIG PROFILES (VBLAutoRoll/configs/<nama>.json)
-- =====================================================================
local CONFIG_DIR = FOLDER .. "/configs"
local CONFIG_META_FILE = FOLDER .. "/config_meta.json"
local configMeta = { autoload = false, last = "" }

local function ensureDir(path)
    pcall(function()
        if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(path) then
            makefolder(path)
        end
    end)
end

local function saveConfigMeta()
    pcall(function()
        ensureDir(FOLDER)
        if type(writefile) == "function" then
            writefile(CONFIG_META_FILE, HttpService:JSONEncode(configMeta))
        end
    end)
end

local function loadConfigMeta()
    pcall(function()
        if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
        if not isfile(CONFIG_META_FILE) then return end
        local d = HttpService:JSONDecode(readfile(CONFIG_META_FILE))
        if type(d) ~= "table" then return end
        configMeta.autoload = d.autoload == true
        configMeta.last = type(d.last) == "string" and d.last or ""
    end)
end
loadConfigMeta()

local function sanitizeConfigName(name)
    local s = tostring(name or ""):match("^%s*(.-)%s*$") or ""
    s = s:gsub("[^%w_%- ]", "_"):gsub("%s+", " ")
    if #s > 40 then s = s:sub(1, 40) end
    return s
end

local function configFilePath(name)
    return CONFIG_DIR .. "/" .. sanitizeConfigName(name) .. ".json"
end

local function configExists(name)
    local s = sanitizeConfigName(name)
    if s == "" then return false end
    local ok, res = pcall(function()
        return type(isfile) == "function" and isfile(configFilePath(s))
    end)
    return ok and res == true
end

local function listSavedConfigs()
    local names, seen = {}, {}
    pcall(function()
        if type(listfiles) ~= "function" then return end
        ensureDir(CONFIG_DIR)
        for _, f in ipairs(listfiles(CONFIG_DIR)) do
            local base = tostring(f):match("([^/\\]+)%.json$")
            if base and base ~= "" and not seen[base] then
                seen[base] = true
                names[#names + 1] = base
            end
        end
    end)
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    return names
end

local function saveNamedConfigFile(name)
    local safe = sanitizeConfigName(name)
    if safe == "" or type(writefile) ~= "function" then return nil end
    local ok = pcall(function()
        ensureDir(FOLDER)
        ensureDir(CONFIG_DIR)
        local copy = HttpService:JSONDecode(HttpService:JSONEncode(cfg))
        writefile(configFilePath(safe), HttpService:JSONEncode(copy))
    end)
    if not ok then return nil end
    configMeta.last = safe
    saveConfigMeta()
    return safe
end

local function readNamedConfigFile(name)
    local safe = sanitizeConfigName(name)
    if safe == "" then return nil end
    local ok, d = pcall(function()
        if type(isfile) ~= "function" or type(readfile) ~= "function" then return nil end
        local path = configFilePath(safe)
        if not isfile(path) then return nil end
        return HttpService:JSONDecode(readfile(path))
    end)
    if ok and type(d) == "table" then return d end
    return nil
end

-- =====================================================================
-- SMALL HELPERS
-- =====================================================================
local function normalize(s)
    return (tostring(s or ""):lower():gsub("[^%w]", ""))
end

local function stripRarity(label)
    return (tostring(label or ""):gsub("%s*%b()%s*$", ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- ---------- target per tier (bisa pilih lebih dari 1 tier) ----------
local STYLE_RARITY_N, ABILITY_RARITY_N = {}, {}
for name, tier in pairs(STYLE_RARITY) do STYLE_RARITY_N[normalize(name)] = tier end
for name, tier in pairs(ABILITY_RARITY) do ABILITY_RARITY_N[normalize(name)] = tier end

local function rarityOf(kind, value)
    local v = normalize(value)
    if v == "" then return nil end
    local map = (kind == "style") and STYLE_RARITY_N or ABILITY_RARITY_N
    return map[v]
end

local function tierRankByToken(value)
    local v = normalize(value)
    if v == "" then return nil, nil end
    for _, t in ipairs(TIER_ORDER) do
        if normalize(t) == v then return TIER_RANK[t], t end
    end
    return nil, nil
end

-- Target bisa dicampur: nama style/ability, tier (mis. "Godly" = hanya Godly),
-- atau tier ke atas (mis. "Godly+", ">=Godly", "tier:Godly").
local function parseGoal(kind, C)
    local goal = { names = {}, exactRanks = {}, minRank = nil }
    local seen = {}
    for part in tostring(C.target or ""):gmatch("[^,;\n]+") do
        local raw = part:match("^%s*(.-)%s*$")
        if raw ~= "" then
            local tierPart = raw:match("^[Tt][Ii][Ee][Rr]%s*[:=]%s*(.+)$")
            local suffixMin = raw:match("^(.+)%+$")
            local prefixMin = raw:match("^>=%s*(.+)$")
            local candidate = tierPart or suffixMin or prefixMin
            local isMinToken = candidate ~= nil
            local rank = tierRankByToken(candidate or raw)
            if rank and isMinToken then
                if not goal.minRank or rank < goal.minRank then goal.minRank = rank end
            elseif rank then
                goal.exactRanks[rank] = true
            else
                local n = normalize(stripRarity(raw))
                if n ~= "" and not seen[n] then
                    seen[n] = true
                    goal.names[#goal.names + 1] = n
                end
            end
        end
    end
    for _, tierName in ipairs(cleanTierList(kind, C.tiers)) do
        local rank = TIER_RANK[tierName]
        if rank then
            if C.tierExact then
                goal.exactRanks[rank] = true
            elseif not goal.minRank or rank < goal.minRank then
                goal.minRank = rank
            end
        end
    end
    return goal
end

local function goalEmpty(goal)
    if goal.minRank then return false end
    if next(goal.exactRanks) ~= nil then return false end
    return #goal.names == 0
end

local function isGoalHit(kind, value, goal)
    if not goal or not value then return false end
    local v = normalize(value)
    if v == "" then return false end
    for _, t in ipairs(goal.names) do
        if v == t then return true end
    end
    local tier = rarityOf(kind, value)
    local rank = tier and TIER_RANK[tier]
    if not rank then return false end
    if goal.minRank and rank >= goal.minRank then return true end
    return goal.exactRanks[rank] == true
end

local function goalText(kind, C)
    local parts = {}
    local raw = tostring(C.target or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if raw ~= "" then parts[#parts + 1] = raw end
    local tiers = cleanTierList(kind, C.tiers)
    if #tiers > 0 then
        if C.tierExact then
            parts[#parts + 1] = "hanya " .. table.concat(tiers, "/")
        else
            local bestRank = nil
            for _, t in ipairs(tiers) do
                local r = TIER_RANK[t]
                if r and (not bestRank or r < bestRank) then bestRank = r end
            end
            if bestRank then parts[#parts + 1] = TIER_ORDER[bestRank] .. "+" end
        end
    end
    return table.concat(parts, " / ")
end

local function tierOptionList(list)
    local present = {}
    for _, it in ipairs(list) do present[it[2]] = true end
    local out = {}
    for _, t in ipairs(TIER_ORDER) do
        if present[t] then out[#out + 1] = t end
    end
    return out
end

local function canonicalReward(raw)
    local n = normalize(raw)
    if n == "" then return "" end
    if REWARD_ALIASES[n] then return REWARD_ALIASES[n] end
    local digits = tostring(raw or ""):match("(%d+)")
    if digits and REWARD_ASSET_MAP[digits] then return normalize(REWARD_ASSET_MAP[digits]) end
    return n
end

local function parseDailyTargets(text)
    local list, seen = {}, {}
    for part in tostring(text or ""):gmatch("[^,;\n]+") do
        local c = canonicalReward(part)
        if c ~= "" and not seen[c] then
            seen[c] = true
            list[#list + 1] = c
        end
    end
    return list
end

local function nameFromResult(...)
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "string" and v ~= "" then return v end
        if type(v) == "table" then
            for _, key in ipairs({ "Style", "style", "Ability", "ability", "Name", "name", "Result", "result" }) do
                if type(v[key]) == "string" and v[key] ~= "" then return v[key] end
            end
        end
    end
    return nil
end

-- =====================================================================
-- WINDUI
-- =====================================================================
local WindUI
for _, url in ipairs({
    "https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
    "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua",
}) do
    local ok, lib = pcall(function() return loadstring(game:HttpGet(url))() end)
    if ok and type(lib) == "table" then WindUI = lib break end
end
if not WindUI then
    return warn("[VBL AutoRoll+] Gagal load WindUI (cek koneksi)")
end

local function notify(title, content, duration)
    pcall(function() WindUI:Notify({ Title = title, Content = content, Duration = duration or 4 }) end)
end

-- =====================================================================
-- KNIT / REMOTES
-- =====================================================================
local function knitServices()
    local ok, res = pcall(function()
        local packages = RS:WaitForChild("Packages", 10)
        local index = packages and packages:WaitForChild("_Index", 10)
        if not index then return nil end
        for _, folder in ipairs(index:GetChildren()) do
            if folder.Name:find("knit") then
                local k = folder:FindFirstChild("knit")
                local s = k and k:FindFirstChild("Services")
                if s then return s end
            end
        end
        return nil
    end)
    return (ok and res) or nil
end

local function quickRF(serviceName, rfName)
    local ok, rf = pcall(function()
        local svc = knitServices()
        local s = svc and svc:FindFirstChild(serviceName)
        local f = s and s:FindFirstChild("RF")
        return f and f:FindFirstChild(rfName)
    end)
    if ok and rf then return rf end
    local ok2, rf2 = pcall(function()
        return RS.Packages._Index["sleitnick_knit@1.7.0"].knit.Services[serviceName].RF[rfName]
    end)
    return (ok2 and rf2) or nil
end

local function waitRF(serviceName, rfName, aliveFn)
    local rf = quickRF(serviceName, rfName)
    while not rf and (not aliveFn or aliveFn()) do
        task.wait(0.4)
        rf = quickRF(serviceName, rfName)
    end
    return rf
end

-- =====================================================================
-- GAME UI HELPERS
-- =====================================================================
local KIND = {
    style = { title = "Style", panel = "Styles", service = "StyleService", icon = "dices" },
    ability = { title = "Ability", panel = "Abilities", service = "AbilityService", icon = "zap" },
}

local function iface()
    local pg = LP:FindFirstChild("PlayerGui")
    return pg and pg:FindFirstChild("Interface")
end

local function lobby()
    local i = iface()
    return i and i:FindFirstChild("Lobby")
end

local function panelOf(kind)
    local l = lobby()
    return l and l:FindFirstChild(KIND[kind].panel)
end

local function readCurrent(kind)
    local ok, text = pcall(function()
        return panelOf(kind).TopPanel.DisplayName.Text
    end)
    return (ok and type(text) == "string" and text ~= "") and text or nil
end

local function isPanelOpen(kind)
    local p = panelOf(kind)
    if not p then return false end
    if p:IsA("GuiObject") and not p.Visible then return false end
    return readCurrent(kind) ~= nil
end

local function isVisibleOnScreen(gui)
    if not gui or not gui:IsA("GuiObject") then return false end
    local cur = gui
    while cur and cur:IsA("GuiObject") do
        if not cur.Visible then return false end
        cur = cur.Parent
    end
    return true
end

local function findOpenerButton(kind)
    local l = lobby()
    if not l then return nil end
    local btns = l:FindFirstChild("Buttons")
    local direct = btns and btns:FindFirstChild(KIND[kind].panel)
    if direct and direct:IsA("GuiButton") then return direct end

    local keywords = { KIND[kind].panel:lower(), (kind == "style") and "style" or "abilit" }
    local i = iface()
    if not i then return nil end
    for _, obj in ipairs(i:GetDescendants()) do
        if obj:IsA("GuiButton") and isVisibleOnScreen(obj) then
            local pnl = panelOf(kind)
            if not (pnl and obj:IsDescendantOf(pnl)) then
                local nameLow = obj.Name:lower()
                local textLow = (obj:IsA("TextButton") and obj.Text or ""):lower()
                local childTextLow = ""
                for _, child in ipairs(obj:GetDescendants()) do
                    if child:IsA("TextLabel") and child.Text ~= "" then
                        childTextLow = childTextLow .. " " .. child.Text:lower()
                    end
                end
                for _, kw in ipairs(keywords) do
                    if nameLow:find(kw, 1, true) or textLow:find(kw, 1, true) or childTextLow:find(kw, 1, true) then
                        return obj
                    end
                end
            end
        end
    end
    return nil
end

local function pressButton(btn)
    if not btn then return false end
    local fired = false
    local function fireSignal(name)
        local ok, sig = pcall(function() return btn[name] end)
        if not ok or not sig then return end
        if type(firesignal) == "function" then
            if pcall(firesignal, sig) then fired = true end
        end
        if type(getconnections) == "function" then
            local ok2, conns = pcall(getconnections, sig)
            if ok2 and type(conns) == "table" then
                for _, conn in ipairs(conns) do
                    local ok3 = pcall(function()
                        if type(conn.Function) == "function" then
                            conn:Function()
                        elseif type(conn.Fire) == "function" then
                            conn:Fire()
                        end
                    end)
                    if ok3 then fired = true end
                end
            end
        end
    end
    fireSignal("MouseButton1Click")
    fireSignal("Activated")
    if fired then return true end
    local ok = pcall(function()
        local pos, size = btn.AbsolutePosition, btn.AbsoluteSize
        local inset = GuiService:GetGuiInset()
        local x = pos.X + size.X / 2
        local y = pos.Y + size.Y / 2 + inset.Y
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 1)
        task.wait(0.05)
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 1)
    end)
    return ok
end

-- Style/Ability slots (LeftSidePanel: Slot1, Slot2, Slot3 ...)
local function slotObjects(kind)
    local out = {}
    local p = panelOf(kind)
    local lsp = p and p:FindFirstChild("LeftSidePanel")
    if not lsp then return out end
    for _, c in ipairs(lsp:GetChildren()) do
        if c:IsA("ImageButton") then
            local idx = tonumber(c.Name:match("(%d+)"))
            if idx then out[#out + 1] = { index = idx, obj = c } end
        end
    end
    table.sort(out, function(a, b) return a.index < b.index end)
    return out
end

local function slotInfo(kind, idx)
    local p = panelOf(kind)
    local lsp = p and p:FindFirstChild("LeftSidePanel")
    local slot = lsp and lsp:FindFirstChild("Slot" .. tostring(idx))
    if not slot then return nil end
    local title = slot:FindFirstChild("Title")
    local lock = slot:FindFirstChild("Lock")
    local sub = slot:FindFirstChild("Subheader")
    return {
        title = title and title.Text or "",
        locked = (lock ~= nil) and lock.Visible == true,
        equipped = sub ~= nil and tostring(sub.Text):upper() == "EQUIPPED",
    }
end

local function selectedSlot(kind)
    for _, s in ipairs(slotObjects(kind)) do
        local info = slotInfo(kind, s.index)
        if info and info.equipped then return s.index end
    end
    return 1
end

local function lockSlot(kind, idx, wantLocked)
    local info = slotInfo(kind, idx)
    if info and info.locked == wantLocked then return true end
    local rf = quickRF(KIND[kind].service, "ToggleLockSlot")
    if not rf then return false end
    local ok, res = pcall(function() return rf:InvokeServer(idx) end)
    if not ok then return false end
    task.wait(0.35)
    local after = slotInfo(kind, idx)
    if after then
        if after.locked == wantLocked then return true end
        task.wait(0.4)
        after = slotInfo(kind, idx)
        if after then return after.locked == wantLocked end
    end
    return res ~= false
end

-- =====================================================================
-- PROFILE / LEVEL
-- =====================================================================
local profileLevel = nil
local profileStats = {}
do
    task.spawn(function()
        local svc = knitServices()
        while not svc do
            task.wait(1)
            svc = knitServices()
        end
        pcall(function()
            local ev = svc.DataService:WaitForChild("RE", 15):WaitForChild("ProfileUpdated", 15)
            ev.OnClientEvent:Connect(function(key, value)
                if key == "Level" and tonumber(value) then
                    profileLevel = tonumber(value)
                    return
                end
                if type(value) ~= "table" then return end
                if key == "Statistics" then
                    for k, v in pairs(value) do profileStats[k] = v end
                    if tonumber(value.Level) then profileLevel = tonumber(value.Level) end
                elseif tonumber(value.Level) then
                    profileLevel = tonumber(value.Level)
                end
            end)
        end)
    end)
end

local function getPlayerLevel()
    local ok, lvl = pcall(function()
        local stats = iface().Stats
        local lsp = stats and stats:FindFirstChild("LeftSidePanel")
        local btn = lsp and lsp:FindFirstChild("PlayerLevelButton")
        if not btn then return nil end
        local texts = {}
        if btn:IsA("TextButton") and btn.Text ~= "" then texts[#texts + 1] = btn.Text end
        for _, d in ipairs(btn:GetDescendants()) do
            if d:IsA("TextLabel") and d.Text ~= "" then texts[#texts + 1] = d.Text end
        end
        for _, t in ipairs(texts) do
            local n = t:upper():match("LV[EL%.%s:]*(%d+)")
            if n then return tonumber(n) end
        end
        for _, t in ipairs(texts) do
            local up = t:upper()
            if not up:find("REWARD", 1, true) and not up:find("/", 1, true) then
                local n = t:match("(%d+)")
                if n and tonumber(n) and tonumber(n) > 0 then return tonumber(n) end
            end
        end
        return nil
    end)
    if ok and lvl then return lvl end
    if tonumber(profileLevel) and tonumber(profileLevel) > 0 then return tonumber(profileLevel) end
    if tonumber(profileStats.Level) and tonumber(profileStats.Level) > 0 then return tonumber(profileStats.Level) end
    local attr = tonumber(LP:GetAttribute("User_Level"))
    if attr and attr > 0 then return attr end
    return nil
end

local function waitForValidLevel(timeout)
    local t0 = os.clock()
    local lvl = getPlayerLevel()
    while lvl == nil and (os.clock() - t0) < (timeout or 15) do
        task.wait(0.5)
        lvl = getPlayerLevel()
    end
    return lvl
end

-- =====================================================================
-- MATCH STATE / LOBBY
-- =====================================================================
local function isInMatch()
    local ok, res = pcall(function()
        local i = iface()
        if not i then return false end
        local gameUI = i:FindFirstChild("Game")
        local lobbyUI = i:FindFirstChild("Lobby")
        if gameUI and gameUI:IsA("GuiObject") and gameUI.Visible then return true end
        if lobbyUI and lobbyUI:IsA("GuiObject") and not lobbyUI.Visible then return true end
        return false
    end)
    return ok and res == true
end

local function returnToLobbyAsync()
    local rf = quickRF("GameService", "ReturnToLobby")
    if not rf then
        local services = knitServices()
        local s = services and services:FindFirstChild("GameService")
        local f = s and s:FindFirstChild("RF")
        rf = f and f:FindFirstChild("ReturnToLobby")
    end
    if rf then
        task.spawn(function()
            pcall(function() rf:InvokeServer() end)
        end)
        return true
    end
    return false
end

-- =====================================================================
-- REDEEM CODES (auto-update)
-- =====================================================================
local codeState = { list = {}, source = "bawaan", lastFetch = -1, busy = false }

local function addCodeToken(list, seen, token)
    token = tostring(token or ""):match("^%s*([%w_]+)%s*$")
    if not token then return false end
    token = token:upper()
    if #token < 3 or #token > 40 then return false end
    if token == "NEW" or token == "CODE" or token == "CODES" then return false end
    if not token:find("%u") then return false end
    if seen[token] then return false end
    seen[token] = true
    list[#list + 1] = token
    return true
end

local function parseCodesText(text)
    local list, seen = {}, {}
    for line in tostring(text or ""):gmatch("[^\r\n]+") do
        line = line:gsub("#.*$", ""):gsub("%-%-.*$", "")
        for tok in line:gmatch("[%w_]+") do
            if tok == tok:upper() then
                addCodeToken(list, seen, tok)
            end
        end
    end
    return list
end

local function parseKodeGG(html)
    local list, seen = {}, {}
    for group in tostring(html or ""):gmatch('data%-codes="([^"]+)"') do
        for tok in group:gmatch("[%w_]+") do
            addCodeToken(list, seen, tok)
        end
    end
    return list
end

local function parseBeebomNew(html)
    local list, seen = {}, {}
    for block in tostring(html or ""):gmatch("<li[^>]*>(.-)</li>") do
        if block:upper():find("NEW", 1, true) then
            local tok = block:match("<strong>([%w_]+)</strong>")
                or block:match("<code>([%w_]+)</code>")
                or block:match("^%s*([%u%d_]+)")
            if tok then addCodeToken(list, seen, tok) end
        end
    end
    return list
end

local function mergeCodeList(target, seen, list, label, sources)
    local added = 0
    for _, code in ipairs(list or {}) do
        if addCodeToken(target, seen, code) then added = added + 1 end
    end
    if added > 0 and sources then
        sources[#sources + 1] = label .. " (" .. added .. ")"
    end
    return added
end

local function fetchCodesFromWeb()
    local merged, seen, sources = {}, {}, {}

    local okKG, htmlKG = pcall(function() return game:HttpGet(KODEGG_URL) end)
    if okKG and type(htmlKG) == "string" and #htmlKG > 0 then
        mergeCodeList(merged, seen, parseKodeGG(htmlKG), "KodeGG", sources)
    end

    local okTxt, txt = pcall(function() return game:HttpGet(CODES_URL) end)
    if okTxt and type(txt) == "string" and #txt > 0 then
        mergeCodeList(merged, seen, parseCodesText(txt), "codes.txt", sources)
    end

    if #merged == 0 then
        local okBB, htmlBB = pcall(function() return game:HttpGet(BEEBOM_URL) end)
        if okBB and type(htmlBB) == "string" and #htmlBB > 0 then
            mergeCodeList(merged, seen, parseBeebomNew(htmlBB), "Beebom", sources)
        end
    end

    if #merged == 0 then return nil, nil end
    return merged, (#sources > 0 and table.concat(sources, " + ") or "web")
end

local function saveCodesCache(list, source)
    pcall(function()
        if type(writefile) ~= "function" then return end
        if type(isfolder) == "function" and not isfolder(FOLDER) then makefolder(FOLDER) end
        local lines = { "# VBL AutoRoll+ codes cache", "-- source: " .. tostring(source) }
        for _, c in ipairs(list) do lines[#lines + 1] = c end
        writefile(CODES_CACHE_FILE, table.concat(lines, "\n"))
    end)
end

local function loadCachedCodes()
    local list = {}
    pcall(function()
        if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
        if not isfile(CODES_CACHE_FILE) then return end
        list = parseCodesText(readfile(CODES_CACHE_FILE))
    end)
    return list
end

do
    local seen = {}
    for _, c in ipairs(loadCachedCodes()) do addCodeToken(codeState.list, seen, c) end
    for _, c in ipairs(CODES) do addCodeToken(codeState.list, seen, c) end
    if #codeState.list > 0 then codeState.source = "cache/bawaan" end
end

local function refreshCodes(force, silent)
    local now = os.clock()
    if codeState.busy then return codeState.list, codeState.source end
    if not force and codeState.lastFetch >= 0 and (now - codeState.lastFetch) < 300 then
        return codeState.list, codeState.source
    end
    codeState.busy = true
    codeState.lastFetch = now
    local ok, list, source = pcall(fetchCodesFromWeb)
    codeState.busy = false
    if ok and type(list) == "table" and #list > 0 then
        codeState.list = list
        codeState.source = source or "web"
        saveCodesCache(list, codeState.source)
        if not silent then
            notify("Redeem Code", "Daftar kode diupdate: " .. #list .. " kode (" .. codeState.source .. ").", 4)
        end
    elseif not silent then
        notify("Redeem Code", "Gagal ambil kode terbaru — pakai daftar tersimpan (" .. #codeState.list .. " kode).", 4)
    end
    return codeState.list, codeState.source
end

local function redeemAllCodes()
    local codes, source = refreshCodes(false, false)
    if type(codes) ~= "table" or #codes == 0 then
        notify("Redeem Code", "Daftar kode kosong.", 4)
        return false
    end
    local Redeem = quickRF("CodeService", "Redeem")
    if not Redeem then
        notify("Redeem Code", "CodeService.RF.Redeem tidak ditemukan.", 4)
        return false
    end
    local tried, okCount = 0, 0
    for _, code in ipairs(codes) do
        local ok, res = pcall(function() return Redeem:InvokeServer(code) end)
        tried = tried + 1
        if ok and res ~= false then okCount = okCount + 1 end
        task.wait(0.25)
    end
    notify("Redeem Code", "Selesai: " .. tried .. " kode dicoba, " .. okCount .. " sukses (sumber: " .. tostring(source) .. ").", 6)
    return true
end

local function refreshCodesManual()
    local list, source = refreshCodes(true, true)
    if type(list) == "table" and #list > 0 then
        local preview = table.concat(list, ", ", 1, math.min(#list, 12))
        notify("Redeem Code", "Update selesai: " .. #list .. " kode (" .. tostring(source) .. ").", 4)
        notify("Kode Terbaru", preview .. (#list > 12 and " ..." or ""), 8)
    else
        notify("Redeem Code", "Gagal update daftar kode.", 4)
    end
end

-- =====================================================================
-- HEAVEN FIX LAG + FPS
-- =====================================================================
local fpsRenderConn = nil

local function playerCharacter(obj)
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character and obj:IsDescendantOf(p.Character) then return true end
    end
    return false
end

local function keepObject(obj)
    local n = obj.Name:lower()
    if playerCharacter(obj) then return true end
    if n:find("ball") or n:find("volleyball") then return true end
    if n:find("net") then return true end
    if n:find("line") or n:find("courtline") or n:find("boundary") or n:find("sideline") or n:find("baseline") or n:find("centerline") then
        return true
    end
    return false
end

local function removeFPSGui()
    if fpsRenderConn then
        pcall(function() fpsRenderConn:Disconnect() end)
        fpsRenderConn = nil
    end
    local pg = LP:FindFirstChild("PlayerGui")
    local old = pg and pg:FindFirstChild("VBL_FPS")
    if old then old:Destroy() end
end

local function createFPSGui()
    removeFPSGui()
    local pg = LP:FindFirstChild("PlayerGui")
    if not pg then return end
    local gui = Instance.new("ScreenGui")
    gui.Name = "VBL_FPS"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 999999
    local parentOk = pcall(function() gui.Parent = gethui and gethui() or pg end)
    if not parentOk then gui.Parent = pg end

    local bar = Instance.new("Frame")
    bar.Size = UDim2.fromOffset(86, 22)
    bar.Position = UDim2.new(0, 8, 0, 8)
    bar.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
    bar.BackgroundTransparency = 0.42
    bar.BorderSizePixel = 0
    bar.Active = true
    bar.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 9)
    corner.Parent = bar

    local text = Instance.new("TextLabel")
    text.BackgroundTransparency = 1
    text.Size = UDim2.new(1, -14, 1, 0)
    text.Position = UDim2.fromOffset(9, 0)
    text.Text = "FPS 60"
    text.TextSize = 15
    text.Font = Enum.Font.GothamMedium
    text.TextXAlignment = Enum.TextXAlignment.Left
    text.TextColor3 = Color3.fromRGB(120, 255, 150)
    text.Parent = bar

    local dragging, dragStart, startPos = false, nil, nil
    bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = bar.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            bar.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)

    local frames, timer = 0, 0
    fpsRenderConn = RunService.RenderStepped:Connect(function(dt)
        frames = frames + 1
        timer = timer + dt
        if timer >= 0.5 then
            local fps = math.floor(frames / timer + 0.5)
            text.Text = "FPS " .. fps
            if fps >= 55 then text.TextColor3 = Color3.fromRGB(120, 255, 150)
            elseif fps >= 35 then text.TextColor3 = Color3.fromRGB(255, 220, 100)
            else text.TextColor3 = Color3.fromRGB(255, 100, 100) end
            frames, timer = 0, 0
        end
    end)
end

local function enableHeavenFixLag()
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
            pcall(function() obj.Enabled = false end)
        elseif obj:IsA("Texture") or obj:IsA("Decal") then
            if not keepObject(obj) then pcall(function() obj.Transparency = 1 end) end
        elseif obj:IsA("SurfaceAppearance") then
            if not keepObject(obj) then pcall(function() obj:Destroy() end) end
        elseif obj:IsA("BasePart") then
            if not keepObject(obj) then
                pcall(function()
                    obj.LocalTransparencyModifier = 1
                    obj.CastShadow = false
                end)
            end
        end
    end
    pcall(function()
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 100000
        Lighting.Brightness = 1
        Lighting.EnvironmentDiffuseScale = 0
        Lighting.EnvironmentSpecularScale = 0
        for _, v in ipairs(Lighting:GetChildren()) do
            if v:IsA("PostEffect") or v:IsA("Atmosphere") then v.Enabled = false end
        end
    end)
    pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
    pcall(function() if type(setfpscap) == "function" then setfpscap(0) end end)
    createFPSGui()
end

local function disableHeavenFixLag()
    removeFPSGui()
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("BasePart") and not keepObject(obj) then
            pcall(function() obj.LocalTransparencyModifier = 0 end)
        end
    end
end

-- =====================================================================
-- DATA ROLLBACK / REJOIN / HOP
-- =====================================================================
local queueFn = queue_on_teleport or queueonteleport
    or (type(syn) == "table" and syn.queue_on_teleport)
    or (type(fluxus) == "table" and fluxus.queue_on_teleport)

local function dataBack()
    return (pcall(function()
        local rf = quickRF("SettingsService", "UpdateKeybind")
        assert(rf, "no UpdateKeybind")
        rf:InvokeServer("MouseButton1", true, "Spike\226\128\139\143")
    end))
end

local RESUME_FLAG_FILE = FOLDER .. "/resume.flag"
local RESUME_FLAG_MAX_AGE = 300 -- detik; abaikan flag kalau udah basi

local function setResumeFlag()
    pcall(function()
        if type(writefile) ~= "function" then return end
        if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(FOLDER) then
            makefolder(FOLDER)
        end
        writefile(RESUME_FLAG_FILE, tostring(os.time()))
    end)
end

-- Cuma true kalau script ini barusan dijalanin ulang otomatis setelah rejoin/teleport
-- yang dipicu script sendiri (lihat queueSelf). Start manual biasa = flag gak ada.
local function consumeResumeFlag()
    local fresh = false
    pcall(function()
        if type(isfile) ~= "function" or not isfile(RESUME_FLAG_FILE) then return end
        local data = (type(readfile) == "function") and readfile(RESUME_FLAG_FILE) or ""
        local ts = tonumber(data)
        if ts then
            local age = os.time() - ts
            if age >= -60 and age <= RESUME_FLAG_MAX_AGE then fresh = true end
        end
        if type(delfile) == "function" then delfile(RESUME_FLAG_FILE) end
    end)
    return fresh
end

local function queueSelf()
    if not cfg.autoExecute or type(queueFn) ~= "function" then return end
    local url = (type(genv.VBL_AUTOROLL_URL) == "string" and genv.VBL_AUTOROLL_URL ~= "") and genv.VBL_AUTOROLL_URL or RAW_URL
    local ok = pcall(queueFn, 'loadstring(game:HttpGet("' .. url .. '"))()')
    if ok then setResumeFlag() end
end

local userStopped = false
local isRejoining = false

local function rejoin()
    if isRejoining or userStopped then return end
    isRejoining = true
    queueSelf()
    task.spawn(function()
        local attempt = 0
        while not userStopped do
            attempt = attempt + 1
            local ok1 = pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
            if not ok1 then pcall(function() TeleportService:Teleport(game.PlaceId) end) end
            task.wait(3)
            if attempt >= 2 and not userStopped then
                pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) end)
            end
        end
        isRejoining = false
    end)
end

local Season = { halt = function() end }
local runDaily
local stopAll
local stopFarm -- forward

local function hopServer()
    userStopped = true
    stopAll(nil)
    stopFarm(false)
    local ok, success, info = pcall(function()
        local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?limit=100&sortOrder=Asc", game.PlaceId)
        local data = HttpService:JSONDecode(game:HttpGet(url))
        local picks = {}
        for _, s in ipairs((data and data.data) or {}) do
            if s.id and s.id ~= game.JobId and (s.playing or 0) < (s.maxPlayers or 100) then
                picks[#picks + 1] = s.id
            end
        end
        if #picks == 0 then return false, "Server lain gak ketemu." end
        local pick = picks[math.random(1, #picks)]
        queueSelf()
        TeleportService:TeleportToPlaceInstance(game.PlaceId, pick, LP)
        return true, pick
    end)
    if ok and success then
        notify("Hop Server", "Pindah server...", 4)
        return info
    end
    userStopped = false
    notify("Hop Server", "Gagal hop: " .. tostring(info or success), 5)
    return nil
end

-- =====================================================================
-- ROLL ENGINE (Style / Ability)
-- =====================================================================
local run = { token = 0, kind = nil }
local toggles = {}
local ready, settingToggles = false, false

local function alive(my)
    return run.token == my and run.kind ~= nil
end

local function syncToggles()
    settingToggles = true
    for _, k in ipairs({ "style", "ability", "daily" }) do
        local t = toggles[k]
        if t then pcall(function() t:Set(cfg[k].on) end) end
    end
    if toggles.farm then pcall(function() toggles.farm:Set(cfg.farm.on) end) end
    if toggles.season then pcall(function() toggles.season:Set(cfg.season.on) end) end
    if toggles.fixLag then pcall(function() toggles.fixLag:Set(cfg.farm.fixLag) end) end
    if toggles.styleLock then pcall(function() toggles.styleLock:Set(cfg.style.autoLock) end) end
    if toggles.abilityLock then pcall(function() toggles.abilityLock:Set(cfg.ability.autoLock) end) end
    settingToggles = false
end

function stopAll(message)
    run.kind = nil
    run.token = run.token + 1
    cfg.style.on, cfg.ability.on, cfg.daily.on = false, false, false
    cfg.season.on = false
    if Season then pcall(Season.halt) end
    saveCfg()
    syncToggles()
    if message then notify("Auto Roll", message, 5) end
end

local function ensurePanelOpen(kind, my)
    local lastHint = 0
    while alive(my) do
        if isPanelOpen(kind) then
            local cur = readCurrent(kind)
            if cur then return cur end
        end
        local btn = findOpenerButton(kind)
        if btn then
            pressButton(btn)
            task.wait(0.3)
            if isPanelOpen(kind) then
                local cur = readCurrent(kind)
                if cur then return cur end
            end
        elseif os.clock() - lastHint >= 10 then
            lastHint = os.clock()
            notify(KIND[kind].title, "Menunggu panel " .. KIND[kind].panel .. " kebuka...", 3)
        end
        task.wait(0.4)
    end
    return nil
end

local function waitResult(kind, prev, timeout)
    local t0 = os.clock()
    local last = prev
    local changedAt = nil
    while os.clock() - t0 < (timeout or 3.5) do
        RunService.Heartbeat:Wait()
        local cur = readCurrent(kind)
        if cur and cur ~= last then
            last = cur
            changedAt = os.clock()
        elseif changedAt and (os.clock() - changedAt) >= 0.35 then
            return last
        end
    end
    return last
end

local finishRolls -- forward

local function onHit(kind, name, rolls)
    local K, C = KIND[kind], cfg[kind]
    local lockText = ""
    if C.autoLock then
        local sidx = selectedSlot(kind)
        local ok = sidx and lockSlot(kind, sidx, true)
        lockText = ok and (" · slot " .. tostring(sidx) .. " di-lock") or " · (gagal lock)"
    end
    run.kind = nil
    run.token = run.token + 1
    C.on = false
    saveCfg()
    syncToggles()
    local tier = rarityOf(kind, name)
    notify("🎯 " .. K.title .. " kena!", tostring(name) .. (tier and (" [" .. tier .. "]") or "") .. " (" .. tostring(rolls) .. "x roll)" .. lockText, 8)
end

local function runSpin(kind, my)
    local K, C = KIND[kind], cfg[kind]
    local goal = parseGoal(kind, C)
    if goalEmpty(goal) then
        stopAll("Target " .. K.title .. " masih kosong.")
        return
    end

    local cur = ensurePanelOpen(kind, my)
    if not alive(my) or cur == nil then return end

    local Roll = waitRF(K.service, "Roll", function() return alive(my) end)
    if not alive(my) or not Roll then
        stopAll("Remote " .. K.service .. ".Roll gak ketemu.")
        return
    end

    cur = readCurrent(kind) or cur
    if isGoalHit(kind, cur, goal) then
        onHit(kind, cur, 0)
        return
    end

    local rolls, fails, softSkips = 0, 0, 0
    local outReason = nil

    while alive(my) and rolls < cfg.max do
        if not isPanelOpen(kind) then
            local r = ensurePanelOpen(kind, my)
            if not alive(my) then return end
            if r then cur = readCurrent(kind) or cur end
        end

        local sidx = selectedSlot(kind)
        if sidx then
            local info = slotInfo(kind, sidx)
            if info and info.locked then
                notify(K.title, "Slot " .. sidx .. " lagi lock — unlock dulu buat roll.", 2)
                lockSlot(kind, sidx, false)
                if not alive(my) then return end
            end
        end

        local ok, res, msg = pcall(function() return Roll:InvokeServer(C.lucky == true) end)
        if not alive(my) then return end

        if not ok then
            fails = fails + 1
            if fails >= 3 then outReason = "Error: " .. tostring(res) break end
            task.wait(0.5)
        elseif res == false then
            local low = tostring(msg or ""):lower()
            if low:find("lock") then
                if sidx then lockSlot(kind, sidx, false) end
                softSkips = softSkips + 1
                if softSkips > 6 then outReason = tostring(msg) break end
                task.wait(0.4)
            elseif low:find("wait") or low:find("moment") or low:find("cooldown") then
                softSkips = softSkips + 1
                if softSkips > 10 then outReason = tostring(msg) break end
                task.wait(1.0)
            else
                outReason = tostring(msg or "Roll ditolak")
                break
            end
        else
            fails, softSkips = 0, 0
            rolls = rolls + 1
            local hint = nameFromResult(res, msg)
            local after = waitResult(kind, cur, 3.5)
            if not alive(my) then return end
            local got = after or cur
            if hint and not isGoalHit(kind, got, goal) and isGoalHit(kind, hint, goal) then got = hint end
            if isGoalHit(kind, got, goal) then
                onHit(kind, got, rolls)
                return
            end
            cur = got
            if rolls % 5 == 0 then
                notify(K.title, "Roll " .. rolls .. "/" .. cfg.max .. ": " .. tostring(after or "?"), 1.5)
            end
        end
        if cfg.delay > 0 then task.wait(cfg.delay) end
    end

    if not alive(my) then return end
    finishRolls(kind, rolls, outReason)
end

finishRolls = function(kind, rolls, reason)
    local K, C = KIND[kind], cfg[kind]
    run.kind = nil
    run.token = run.token + 1
    local label = reason or ("Roll " .. tostring(rolls) .. "x belum kena target")
    if cfg.rollback then
        if not cfg.autoExecute then C.on = false end
        saveCfg()
        syncToggles()
        notify(K.title, label .. " — rollback data & rejoin...", 4)
        task.spawn(function()
            local ok = false
            for _ = 1, 5 do
                ok = dataBack()
                if ok then break end
                task.wait(0.5)
            end
            rejoin()
        end)
    else
        C.on = false
        saveCfg()
        syncToggles()
        notify(K.title, label .. " (rollback off — berhenti)", 6)
    end
end

local function startKind(kind)
    userStopped = false
    stopFarm(false)
    run.kind = nil
    run.token = run.token + 1
    cfg.style.on, cfg.ability.on, cfg.daily.on = false, false, false
    cfg.season.on = false
    pcall(Season.halt)
    run.kind = kind
    local my = run.token
    cfg[kind].on = true
    saveCfg()
    syncToggles()
    task.spawn(function()
        if kind == "daily" then runDaily(my) else runSpin(kind, my) end
    end)
end

-- =====================================================================
-- DAILY REROLL
-- =====================================================================
local function findTaskList()
    local pg = LP:FindFirstChild("PlayerGui")
    if not pg then return nil end
    for _, desc in ipairs(pg:GetDescendants()) do
        if desc.Name == "TaskList" then return desc end
    end
    for _, desc in ipairs(pg:GetDescendants()) do
        if desc.Name == "TaskHolder" then
            local tl = desc:FindFirstChild("TaskList")
            if tl then return tl end
        end
    end
    return nil
end

local function dailySlotsFromUI()
    local tl = findTaskList()
    local items = {}
    if not tl then return nil end
    for _, child in ipairs(tl:GetChildren()) do
        if child:IsA("GuiObject") and child.Visible and not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") then
            if not child.Name:lower():find("template", 1, true) then
                items[#items + 1] = child
            end
        end
    end
    table.sort(items, function(a, b)
        local na, nb = tonumber(a.Name:match("(%d+)")), tonumber(b.Name:match("(%d+)"))
        if na and nb and na ~= nb then return na < nb end
        if a.LayoutOrder ~= b.LayoutOrder then return a.LayoutOrder < b.LayoutOrder end
        if math.abs(a.AbsolutePosition.Y - b.AbsolutePosition.Y) > 5 then return a.AbsolutePosition.Y < b.AbsolutePosition.Y end
        return a.AbsolutePosition.X < b.AbsolutePosition.X
    end)
    for i = 1, math.min(3, #items) do
        local frame = items[i]
        local rewards, seen = {}, {}
        local completed = false
        for _, d in ipairs(frame:GetDescendants()) do
            local nm = d.Name:lower()
            if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and type(d.Image) == "string" then
                local id = d.Image:match("(%d+)")
                if id and REWARD_ASSET_MAP[id] then
                    local cname = REWARD_ASSET_MAP[id]
                    if not seen[cname] then seen[cname] = true; rewards[#rewards + 1] = cname end
                end
            elseif (d:IsA("TextLabel") or d:IsA("TextButton")) and type(d.Text) == "string" then
                local low = d.Text:lower()
                for key, cname in pairs(REWARD_ALIASES) do
                    if low:find(key, 1, true) and not seen[cname] then
                        seen[cname] = true
                        rewards[#rewards + 1] = cname
                    end
                end
            end
            if (nm:find("check", 1, true) or nm:find("complete", 1, true) or nm:find("claimed", 1, true))
                and d:IsA("GuiObject") and d.Visible then
                completed = true
            end
        end
        if #rewards > 0 or completed then
            table.sort(rewards)
            items[i] = { slot = i, rewards = rewards, completed = completed }
        else
            items[i] = { slot = i, rewards = {}, completed = false }
        end
    end
    return items
end

local function dailySlotHasTarget(tk, targets)
    if not tk then return false end
    for _, r in ipairs(tk.rewards or {}) do
        local cr = canonicalReward(r)
        for _, t in ipairs(targets) do
            if cr == t or cr:find(t, 1, true) then return true end
        end
    end
    return false
end

local function pickDailySlot(tasks, targets)
    local slots = {}
    if cfg.daily.all then
        for i = 1, 3 do slots[#slots + 1] = i end
    else
        slots[1] = cfg.daily.slot
    end
    for _, s in ipairs(slots) do
        local t = tasks and tasks[s]
        if not t or not t.completed or not cfg.daily.skipCompleted then
            if not (t and dailySlotHasTarget(t, targets)) then return s end
        end
    end
    return nil
end

local function runDailyImpl(my)
    local targets = parseDailyTargets(cfg.daily.target)
    if #targets == 0 then stopAll("Target Daily kosong (Yen/Gem/MasterySkip).") return end

    local tasks
    local t0 = os.clock()
    while alive(my) and (os.clock() - t0) < 25 do
        tasks = dailySlotsFromUI()
        if tasks and #tasks > 0 then break end
        task.wait(0.4)
    end
    if not alive(my) then return end
    if not tasks or #tasks == 0 then
        stopAll("Daftar Daily gak kebaca — buka panel Daily dulu.")
        return
    end

    for _, t in ipairs(tasks) do
        if dailySlotHasTarget(t, targets) then
            run.kind = nil; run.token = run.token + 1
            cfg.daily.on = false; saveCfg(); syncToggles()
            notify("🎯 Daily kena!", "Slot " .. tostring(t.slot) .. ": " .. table.concat(t.rewards, ", "), 8)
            return
        end
    end

    local Reroll = waitRF("DailyRewardService", "RerollDailyTask", function() return alive(my) end)
    if not alive(my) or not Reroll then
        stopAll("Remote DailyRewardService.RerollDailyTask gak ketemu.")
        return
    end

    local rolls, fails, outReason = 0, 0, nil
    while alive(my) and rolls < cfg.max do
        tasks = dailySlotsFromUI() or tasks
        local slot = pickDailySlot(tasks, targets)
        if not slot then
            outReason = "Semua slot yang dipilih selesai / sudah punya target"
            break
        end
        local ok, res, msg = pcall(function() return Reroll:InvokeServer(slot) end)
        if not alive(my) then return end
        if not ok or res == false then
            fails = fails + 1
            if fails >= 3 then outReason = tostring(msg or (not ok and res or "Reroll ditolak")) break end
            task.wait(0.3)
        else
            fails = 0
            rolls = rolls + 1
            task.wait(0.6)
            local after = dailySlotsFromUI()
            if after then
                tasks = after
                for _, t in ipairs(after) do
                    if dailySlotHasTarget(t, targets) then
                        run.kind = nil; run.token = run.token + 1
                        cfg.daily.on = false; saveCfg(); syncToggles()
                        notify("🎯 Daily kena!", "Slot " .. tostring(t.slot) .. ": " .. table.concat(t.rewards, ", "), 8)
                        return
                    end
                end
            end
            if rolls % 3 == 0 then
                local curInfo = tasks and tasks[slot]
                notify("Daily", "Reroll " .. rolls .. "/" .. cfg.max .. " (slot " .. slot .. "): " .. table.concat((curInfo and curInfo.rewards) or {}, ", "), 1.8)
            end
        end
        if cfg.delay > 0 then task.wait(cfg.delay) end
    end

    if not alive(my) then return end
    stopAll(outReason or ("Reroll " .. tostring(rolls) .. "x belum kena target"))
end
runDaily = runDailyImpl

-- =====================================================================
-- SEASON AUTO ROLL
-- =====================================================================
do
    local gen, sStopped = 0, true
    local SUFFIX = { k = 1e3, m = 1e6, b = 1e9, t = 1e12 }

    local function ok(my) return gen == my and not sStopped end

    local function getSeasonPass()
        local l = lobby()
        return l and l:FindFirstChild("SeasonPass")
    end

    local function isSeasonOpen()
        local okS, res = pcall(function()
            local sp = getSeasonPass()
            if not sp then return false end
            if sp:IsA("GuiObject") and not sp.Visible then return false end
            local container = sp:FindFirstChild("Container")
            local currency = container and container:FindFirstChild("Currency")
            local amount = currency and currency:FindFirstChild("Amount")
            return amount ~= nil and type(amount.Text) == "string" and amount.Text ~= ""
        end)
        return okS and res == true
    end

    local function findSeasonOpener()
        local i = iface()
        local stats = i and i:FindFirstChild("Stats")
        local bundle = stats and stats:FindFirstChild("BundleContainer")
        local opener = bundle and bundle:FindFirstChild("SeasonOpener")
        if not opener then return nil end
        if opener:IsA("GuiButton") then return opener end
        return opener:FindFirstChildWhichIsA("GuiButton", true) or opener
    end

    local function openSeasonPass(my)
        while ok(my) do
            if isSeasonOpen() then return getSeasonPass() end
            local btn = findSeasonOpener()
            if btn then
                pressButton(btn)
                task.wait(0.3)
                if isSeasonOpen() then return getSeasonPass() end
            end
            task.wait(0.4)
        end
        return nil
    end

    local function readTokens(label)
        if not label then return nil end
        local clean = tostring(label.Text):gsub(",", ""):gsub("%s", "")
        local num, suffix = clean:match("(%d+%.?%d*)(%a?)")
        local value = tonumber(num)
        if not value then return nil end
        local mult = SUFFIX[string.lower(suffix or "")]
        if mult then value = value * mult end
        return math.floor(value + 0.5)
    end

    local function waitFor(my, fn)
        while ok(my) do
            local v = fn()
            if v then return v end
            task.wait(0.3)
        end
        return nil
    end

    local function sRejoin(my, withDataBack)
        if not ok(my) then return end
        saveCfg()
        queueSelf()
        if withDataBack then dataBack() end
        task.spawn(function()
            local attempt = 0
            while ok(my) do
                attempt = attempt + 1
                pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
                task.wait(3)
                if attempt >= 2 and ok(my) then
                    pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) end)
                    task.wait(3)
                end
            end
        end)
    end

    local function cycle(my)
        local sp = openSeasonPass(my)
        if not sp then return end
        local container = sp:FindFirstChild("Container")
        local currency = container and container:FindFirstChild("Currency")
        local label = waitFor(my, function() return currency and currency:FindFirstChild("Amount") end)
        local crates = container and container:FindFirstChild("Crates")
        local buy = waitFor(my, function() return crates and crates:FindFirstChild("BuyButton") end)
        if not label or not buy or not ok(my) then return end
        local before = waitFor(my, function() return readTokens(label) end)
        if not before or not ok(my) then return end
        local btn = buy:IsA("GuiButton") and buy or (buy:FindFirstChildWhichIsA("GuiButton", true) or buy)
        pressButton(btn)
        local t0 = os.clock()
        local after = before
        while ok(my) and os.clock() - t0 < 5 do
            task.wait(0.4)
            after = readTokens(label) or after
            if after ~= before then break end
        end
        if not ok(my) then return end
        if after > before then
            notify("Season Roll", "Token naik " .. before .. " → " .. after .. " · rejoin simpan.", 4)
            task.wait(2)
            sRejoin(my, false)
        elseif after < before then
            notify("Season Roll", "Token turun " .. before .. " → " .. after .. " · rollback + rejoin.", 4)
            sRejoin(my, true)
        else
            notify("Season Roll", "Token gak berubah · rollback + rejoin.", 4)
            sRejoin(my, true)
        end
    end

    function Season.start()
        sStopped = false
        gen = gen + 1
        local my = gen
        task.spawn(function()
            while ok(my) do
                local okC, err = pcall(cycle, my)
                if not okC then warn("[Season Roll]", err) end
                task.wait(2)
            end
        end)
    end

    function Season.halt()
        sStopped = true
        gen = gen + 1
    end
end

-- =====================================================================
-- AUTO FARM
-- =====================================================================
local farmRun = { token = 0, active = false }
local farmHbConn, antiAfkConn = nil, nil
local leavingTriggered = false

local function farmAlive(my) return farmRun.active and farmRun.token == my end

local function enableAntiAfk()
    if antiAfkConn then return end
    antiAfkConn = LP.Idled:Connect(function()
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end)
end

local function disableAntiAfk()
    if antiAfkConn then
        pcall(function() antiAfkConn:Disconnect() end)
        antiAfkConn = nil
    end
end

local function getHRP()
    local c = LP.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function getTimestamp()
    local ok, t = pcall(function() return workspace:GetServerTimeNow() end)
    if ok and type(t) == "number" then return t end
    return tick()
end

local function stopFarmLoopsOnly()
    farmRun.active = false
    farmRun.token = farmRun.token + 1
    if farmHbConn then pcall(function() farmHbConn:Disconnect() end) farmHbConn = nil end
end

function stopFarm(keepAntiAfk)
    stopFarmLoopsOnly()
    cfg.farm.on = false
    saveCfg()
    syncToggles()
    if not keepAntiAfk then disableAntiAfk() end
end

local function stopAndResetAll()
    userStopped = true
    pcall(Season.halt)
    leavingTriggered = false
    stopFarm(false)
    run.kind = nil
    run.token = run.token + 1
    resetCfgInPlace()
    pcall(function()
        if type(isfile) == "function" and type(delfile) == "function" and isfile(FILE) then
            delfile(FILE)
        else
            saveCfg()
        end
    end)
    syncToggles()
    notify("Stop & Reset", "Semua auto-stop & config di-reset.", 5)
end

local function onReachedTargetLevelSaveAndRejoin(currentLevel)
    if leavingTriggered or userStopped then return end
    leavingTriggered = true
    stopFarmLoopsOnly()
    cfg.farm.on = true
    cfg.autoExecute = true
    saveCfg()
    local targetLvl = clampTargetLevel(cfg.farm.targetLevel)
    notify("Auto Farm", "Nyampe LVL " .. tostring(currentLevel) .. " (target " .. tostring(targetLvl) .. ") — balik lobby & rejoin buat save.", 4)
    returnToLobbyAsync()
    task.spawn(function()
        local t0 = os.clock()
        while os.clock() - t0 < 8 do
            if userStopped then leavingTriggered = false return end
            if not isInMatch() then break end
            task.wait(0.3)
        end
        if userStopped then leavingTriggered = false return end
        task.wait(1)
        redeemAllCodes()
        cfg.farm.codesDone = true
        saveCfg()
        task.wait(2)
        rejoin()
    end)
end

local function runTargetLevelRedeemAndRoll(currentLevel)
    stopFarm(true)
    enableAntiAfk()
    if not cfg.farm.codesDone then
        task.wait(3)
        if userStopped then return end
        redeemAllCodes()
        cfg.farm.codesDone = true
        saveCfg()
        task.wait(1.5)
        if userStopped then return end
    end
    local goal = parseGoal("style", cfg.style)
    if goalEmpty(goal) then
        disableAntiAfk()
        notify("Auto Farm", "Level " .. tostring(currentLevel) .. " siap, tapi Target Style belum diisi.", 6)
        return
    end
    notify("Auto Farm", "Level siap → mulai Auto Roll Style: " .. goalText("style", cfg.style), 5)
    startKind("style")
end

local function startFarm()
    userStopped = false
    leavingTriggered = false
    stopAll(nil)
    stopFarmLoopsOnly()
    farmRun.token = farmRun.token + 1
    farmRun.active = true
    local my = farmRun.token
    cfg.farm.on = true
    saveCfg()
    syncToggles()

    task.spawn(function()
        local currentLvl = waitForValidLevel(15)
        if not farmAlive(my) or userStopped then return end
        local targetLvl = clampTargetLevel(cfg.farm.targetLevel)
        if targetLvl < INFINITE_LEVEL and currentLvl and currentLvl >= targetLvl then
            if isInMatch() then
                onReachedTargetLevelSaveAndRejoin(currentLvl)
            else
                runTargetLevelRedeemAndRoll(currentLvl)
            end
            return
        end

        enableAntiAfk()
        local CreateHitbox = quickRF("BallService", "CreateHitbox")
        local Interact = quickRF("BallService", "Interact")
        local Jump = quickRF("BallService", "Jump")
        local UpdateTilt = quickRF("BallService", "UpdateTilt")
        local RequestJoin = quickRF("GameService", "RequestJoin")

        local cur = { ball = nil, id = 0 }
        local inflight = 0
        local MAX_INFLIGHT = 32
        local blockCredit = 0

        local function scanBall()
            for _, v in ipairs(workspace:GetChildren()) do
                if v.Name:sub(1, 12) == "CLIENT_BALL_" then
                    local part = v:IsA("BasePart") and v or v:FindFirstChildWhichIsA("BasePart", true)
                    if part then
                        local id = v:GetAttribute("ServerId") or part:GetAttribute("ServerId")
                            or v:GetAttribute("Id") or part:GetAttribute("Id") or tonumber(v.Name:sub(13))
                        if id then return part, id end
                    end
                end
            end
            return nil, 0
        end

        local function launch(fn)
            if inflight >= MAX_INFLIGHT then return end
            inflight = inflight + 1
            task.spawn(function()
                pcall(fn)
                inflight = inflight - 1
            end)
        end

        local function interval()
            return math.max(tonumber(cfg.farm.interval) or 0.01, 0.005)
        end

        farmHbConn = RunService.Heartbeat:Connect(function(dt)
            if not farmAlive(my) then return end
            local ball = cur.ball
            if not ball or not ball.Parent then
                local b, id = scanBall()
                cur.ball, cur.id = b, id
                ball = b
            end
            local hrp = getHRP()
            if ball and hrp then
                pcall(function() hrp.CFrame = ball.CFrame end)
            end
            local bid = cur.id
            if not ball or not ball.Parent or bid == 0 or not CreateHitbox or not Interact then return end
            local rate = 1 / interval()
            blockCredit = math.min(blockCredit + dt * rate, rate)
            local n = math.floor(blockCredit)
            if n < 1 then return end
            blockCredit = blockCredit - n
            local cam = workspace.CurrentCamera
            local look = cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)
            local move = hrp and hrp.CFrame.LookVector or Vector3.zero
            local tilt = Vector3.new(0, 1, 0)
            for _ = 1, n do
                local ts = getTimestamp()
                local key = "Block" .. math.random(1000000, 9999999)
                launch(function()
                    CreateHitbox:InvokeServer({ BallId = bid, Charge = 1, Key = key, ClientTimestamp = ts, Move = "Block" })
                    Interact:InvokeServer({ Charge = 1, Move = "Block", SpecialCharge = 0, TiltDirection = tilt, BallId = bid, MoveDirection = move, Key = key, From = "Client", LookVector = look, Timestamp = ts, ClientCanRunSpecial = false, CustomClient = {} })
                    if UpdateTilt then UpdateTilt:InvokeServer(tilt) end
                end)
            end
        end)

        task.spawn(function()
            local jumpState = false
            while farmAlive(my) do
                CreateHitbox = CreateHitbox or quickRF("BallService", "CreateHitbox")
                Interact = Interact or quickRF("BallService", "Interact")
                Jump = Jump or quickRF("BallService", "Jump")
                UpdateTilt = UpdateTilt or quickRF("BallService", "UpdateTilt")
                local ball, bid = cur.ball, cur.id
                local hrp = getHRP()
                local cam = workspace.CurrentCamera
                local look = cam and cam.CFrame.LookVector or Vector3.new(0, 0, -1)
                local move = hrp and hrp.CFrame.LookVector or Vector3.zero
                local ts = getTimestamp()
                if bid ~= 0 and ball and ball.Parent and Interact then
                    local realTilt = Vector3.new(look.X, 1, look.Z)
                    launch(function()
                        Interact:InvokeServer({ Charge = 1, Move = "Spike", SpecialCharge = 0, TiltDirection = realTilt, LookVector = look, MoveDirection = move, ClientCanRunSpecial = false, From = "Client", Timestamp = ts, BallId = bid, CustomClient = {} })
                        if UpdateTilt then UpdateTilt:InvokeServer(realTilt) end
                    end)
                end
                if Jump then
                    jumpState = not jumpState
                    local js = jumpState
                    launch(function() Jump:InvokeServer(js) end)
                end
                task.wait(interval())
            end
        end)

        task.spawn(function()
            while farmAlive(my) do
                RequestJoin = RequestJoin or quickRF("GameService", "RequestJoin")
                if RequestJoin then
                    for team = 1, 2 do
                        for pos = 1, 6 do
                            task.spawn(function()
                                pcall(function() RequestJoin:InvokeServer(team, pos) end)
                            end)
                        end
                    end
                end
                task.wait(0.4)
            end
        end)

        task.spawn(function()
            while farmAlive(my) do
                local currentTarget = clampTargetLevel(cfg.farm.targetLevel)
                if currentTarget < INFINITE_LEVEL then
                    local lvl = getPlayerLevel()
                    if lvl and lvl >= currentTarget then
                        onReachedTargetLevelSaveAndRejoin(lvl)
                        return
                    end
                end
                task.wait(2)
            end
        end)
    end)
end

-- =====================================================================
-- WINDOW
-- =====================================================================
pcall(function()
    WindUI:AddTheme({
        Name = "ZonRoll",
        Accent = Color3.fromHex("#5AC8FA"),
        Dialog = Color3.fromHex("#10141C"),
        Outline = Color3.fromHex("#5AC8FA"),
        Text = Color3.fromHex("#F2F6FF"),
        Placeholder = Color3.fromHex("#7B879C"),
        Background = Color3.fromHex("#090C12"),
        Button = Color3.fromHex("#1A2130"),
        Icon = Color3.fromHex("#5AC8FA"),
    })
    WindUI:SetTheme("ZonRoll")
end)

local Window = WindUI:CreateWindow({
    Title = "VBL AutoRoll+ " .. VERSION,
    Icon = "volleyball",
    Folder = "VBLAutoRoll",
    Size = UDim2.fromOffset(420, 320),
    Theme = "ZonRoll",
    Transparent = true,
    SideBarWidth = 130,
    HideSearchBar = true,
})

pcall(function()
    Window:EditOpenButton({
        Title = "AutoRoll+",
        Icon = "volleyball",
        CornerRadius = UDim.new(0, 16),
        StrokeThickness = 2,
        Color = ColorSequence.new(Color3.fromHex("#5AC8FA"), Color3.fromHex("#1B5E8C")),
        Draggable = true,
        Enabled = true,
        OnlyMobile = false, -- paksa tombol restore selalu muncul setelah minimize (termasuk di emulator/PC)
    })
end)

local function onChange(fn)
    return function(...)
        if not ready or settingToggles then return end
        fn(...)
        saveCfg()
    end
end

local PLACEHOLDER_STYLE = "— pilih style —"
local PLACEHOLDER_ABILITY = "— pilih ability —"
local CUSTOM_OPT = "Custom (pakai input)"

local function dropdownLabel(target, list)
    for _, it in ipairs(list) do
        if normalize(it[1]) == normalize(target) then return it[1] .. " (" .. it[2] .. ")" end
    end
    return nil
end

local function buildDropdown(list, placeholder)
    local values = { placeholder, CUSTOM_OPT }
    for _, it in ipairs(list) do values[#values + 1] = it[1] .. " (" .. it[2] .. ")" end
    return values
end

-- Referensi widget buat refresh tampilan pas Load Config
local ui = {}

-- ---------- TAB STYLE ----------
do
    local C = cfg.style
    local tab = Window:Tab({ Title = "Style", Icon = "dices" })

    local function currentDropdownValue()
        return dropdownLabel(C.target, STYLE_LIST) or (C.target ~= "" and CUSTOM_OPT or PLACEHOLDER_STYLE)
    end

    local dd
    dd = tab:Dropdown({
        Title = "Daftar Style (semua tier)",
        Values = buildDropdown(STYLE_LIST, PLACEHOLDER_STYLE),
        Value = currentDropdownValue(),
        Callback = onChange(function(option)
            if option == PLACEHOLDER_STYLE or option == CUSTOM_OPT then return end
            C.target = stripRarity(option)
        end),
    })
    ui.stylePick = dd

    ui.styleTarget = tab:Input({
        Title = "Target manual (nama / tier, mis. Godly+ / Secret / Godly)",
        Value = C.target,
        Placeholder = "Hinto, Kyamo (Godly), atau Godly+ / Secret+",
        Callback = onChange(function(text)
            C.target = text or ""
            pcall(function() dd:Set(dropdownLabel(C.target, STYLE_LIST) or (C.target ~= "" and CUSTOM_OPT or PLACEHOLDER_STYLE)) end)
        end),
    })

    ui.styleTier = tab:Dropdown({
        Title = "Target Tier Style (bisa pilih lebih dari 1)",
        Desc = "Klik satu atau beberapa tier. Kosong = off / pakai target nama.",
        Multi = true,
        AllowNone = true,
        Values = tierOptionList(STYLE_LIST),
        Value = cleanTierList("style", C.tiers),
        Callback = onChange(function(values)
            C.tiers = cleanTierList("style", values)
        end),
    })

    ui.styleExact = tab:Toggle({
        Title = "Tier itu aja (off = tiap tier ke atas)",
        Value = C.tierExact,
        Callback = onChange(function(on) C.tierExact = on end),
    })

    ui.styleLucky = tab:Dropdown({
        Title = "Tipe Spin",
        Values = { "Normal", "Lucky" },
        Value = C.lucky and "Lucky" or "Normal",
        Callback = onChange(function(option) C.lucky = (option == "Lucky") end),
    })

    toggles.styleLock = tab:Toggle({
        Title = "Auto Lock Style Saat Kena Target/Tier",
        Value = C.autoLock,
        Callback = onChange(function(on) C.autoLock = on end),
    })
    ui.styleLock = toggles.styleLock

    tab:Button({
        Title = "Lock Slot Sekarang (slot aktif)",
        Callback = function()
            local s = selectedSlot("style")
            local ok = lockSlot("style", s, true)
            notify("Style", ok and ("Slot " .. s .. " berhasil di-lock.") or "Gagal lock slot.", 4)
        end,
    })
    tab:Button({
        Title = "Unlock Slot Sekarang (slot aktif)",
        Callback = function()
            local s = selectedSlot("style")
            local ok = lockSlot("style", s, false)
            notify("Style", ok and ("Slot " .. s .. " di-unlock.") or "Gagal unlock slot.", 4)
        end,
    })

    toggles.style = tab:Toggle({
        Title = "Auto Roll Style",
        Value = C.on,
        Callback = function(on)
            if not ready or settingToggles then return end
            if on then startKind("style") else stopAll("Auto Roll Style dimatikan.") end
        end,
    })

    tab:Button({
        Title = "⏹ Stop Sekarang",
        Callback = function() stopAll("Style roll dihentikan.") end,
    })
    tab:Button({
        Title = "Cek Style Sekarang",
        Callback = function()
            local cur = readCurrent("style")
            local s = selectedSlot("style")
            local info = slotInfo("style", s)
            local tier = rarityOf("style", cur)
            notify("Style", "Current: " .. tostring(cur or "?") .. (tier and (" [" .. tier .. "]") or "") .. " · slot " .. tostring(s) .. (info and info.locked and " (LOCKED)" or ""), 5)
        end,
    })
end

-- ---------- TAB ABILITY ----------
do
    local C = cfg.ability
    local tab = Window:Tab({ Title = "Ability", Icon = "zap" })

    local function currentDropdownValue()
        return dropdownLabel(C.target, ABILITY_LIST) or (C.target ~= "" and CUSTOM_OPT or PLACEHOLDER_ABILITY)
    end

    local dd
    dd = tab:Dropdown({
        Title = "Daftar Ability (semua tier)",
        Values = buildDropdown(ABILITY_LIST, PLACEHOLDER_ABILITY),
        Value = currentDropdownValue(),
        Callback = onChange(function(option)
            if option == PLACEHOLDER_ABILITY or option == CUSTOM_OPT then return end
            C.target = stripRarity(option)
        end),
    })
    ui.abilityPick = dd

    ui.abilityTarget = tab:Input({
        Title = "Target manual (nama / tier, mis. Godly+ / Secret / Godly)",
        Value = C.target,
        Placeholder = "Shield Breaker, Steel Block, atau Godly+ / Secret+",
        Callback = onChange(function(text)
            C.target = text or ""
            pcall(function() dd:Set(dropdownLabel(C.target, ABILITY_LIST) or (C.target ~= "" and CUSTOM_OPT or PLACEHOLDER_ABILITY)) end)
        end),
    })

    ui.abilityTier = tab:Dropdown({
        Title = "Target Tier Ability (bisa pilih lebih dari 1)",
        Desc = "Klik satu atau beberapa tier. Kosong = off / pakai target nama.",
        Multi = true,
        AllowNone = true,
        Values = tierOptionList(ABILITY_LIST),
        Value = cleanTierList("ability", C.tiers),
        Callback = onChange(function(values)
            C.tiers = cleanTierList("ability", values)
        end),
    })

    ui.abilityExact = tab:Toggle({
        Title = "Tier itu aja (off = tiap tier ke atas)",
        Value = C.tierExact,
        Callback = onChange(function(on) C.tierExact = on end),
    })

    ui.abilityLucky = tab:Dropdown({
        Title = "Tipe Spin",
        Values = { "Normal", "Lucky" },
        Value = C.lucky and "Lucky" or "Normal",
        Callback = onChange(function(option) C.lucky = (option == "Lucky") end),
    })

    toggles.abilityLock = tab:Toggle({
        Title = "Auto Lock Ability Saat Kena Target/Tier",
        Value = C.autoLock,
        Callback = onChange(function(on) C.autoLock = on end),
    })
    ui.abilityLock = toggles.abilityLock

    toggles.ability = tab:Toggle({
        Title = "Auto Roll Ability",
        Value = C.on,
        Callback = function(on)
            if not ready or settingToggles then return end
            if on then startKind("ability") else stopAll("Auto Roll Ability dimatikan.") end
        end,
    })

    tab:Button({
        Title = "⏹ Stop Sekarang",
        Callback = function() stopAll("Ability roll dihentikan.") end,
    })
    tab:Button({
        Title = "Cek Ability Sekarang",
        Callback = function()
            local cur = readCurrent("ability")
            local s = selectedSlot("ability")
            local info = slotInfo("ability", s)
            local tier = rarityOf("ability", cur)
            notify("Ability", "Current: " .. tostring(cur or "?") .. (tier and (" [" .. tier .. "]") or "") .. " · slot " .. tostring(s) .. (info and info.locked and " (LOCKED)" or ""), 5)
        end,
    })
end

-- ---------- TAB DAILY ----------
do
    local C = cfg.daily
    local tab = Window:Tab({ Title = "Daily", Icon = "calendar" })

    ui.dailyPreset = tab:Dropdown({
        Title = "Quick Select Target Reward",
        Values = PRESET_TARGETS,
        Value = C.preset,
        Callback = onChange(function(option)
            C.preset = option
            if PRESET_MAP[option] then C.target = PRESET_MAP[option] end
        end),
    })

    ui.dailyTarget = tab:Input({
        Title = "Custom Target (atau Asset ID)",
        Value = C.target,
        Placeholder = "MasterySkip, Gem, Yen",
        Callback = onChange(function(text)
            if text and text ~= "" then
                C.target = text
                C.preset = "Custom (Input below)"
            end
        end),
    })

    ui.dailySlot = tab:Dropdown({
        Title = "Quest Slot to Reroll",
        Values = { "1", "2", "3" },
        Value = tostring(C.slot),
        Callback = onChange(function(option) C.slot = tonumber(option) or 1 end),
    })

    ui.dailyAll = tab:Toggle({
        Title = "Check All 3 Slots",
        Value = C.all,
        Callback = onChange(function(on) C.all = on end),
    })
    ui.dailySkip = tab:Toggle({
        Title = "Skip Completed Slots",
        Value = C.skipCompleted,
        Callback = onChange(function(on) C.skipCompleted = on end),
    })

    toggles.daily = tab:Toggle({
        Title = "Auto Reroll Daily",
        Value = C.on,
        Callback = function(on)
            if not ready or settingToggles then return end
            if on then startKind("daily") else stopAll("Auto Reroll Daily dimatikan.") end
        end,
    })

    tab:Button({
        Title = "⏹ Stop Sekarang",
        Callback = function() stopAll("Daily reroll dihentikan.") end,
    })
    tab:Button({
        Title = "Inspect 3 Daily Quests",
        Callback = function()
            local tasks = dailySlotsFromUI()
            if not tasks or #tasks == 0 then
                notify("Inspect Daily", "TaskList gak kebaca — buka panel Daily dulu.", 5)
                return
            end
            local lines = {}
            for i = 1, 3 do
                local t = tasks[i]
                if t then
                    lines[#lines + 1] = string.format("Slot %d: %s (%s)", i, (#t.rewards > 0 and table.concat(t.rewards, " + ") or "?"), t.completed and "Completed" or "Belum")
                else
                    lines[#lines + 1] = "Slot " .. i .. ": (kosong)"
                end
            end
            notify("3 Daily Quests", table.concat(lines, "\n"), 8)
        end,
    })
end

-- ---------- TAB FARM ----------
do
    local tab = Window:Tab({ Title = "Farm", Icon = "swords" })

    ui.farmLevel = tab:Input({
        Title = "Target Level Farm (999 = tanpa batas)",
        Value = tostring(cfg.farm.targetLevel),
        Placeholder = "15",
        Callback = onChange(function(text) cfg.farm.targetLevel = clampTargetLevel(text) end),
    })

    ui.farmInterval = tab:Input({
        Title = "Interval Farm (detik)",
        Value = tostring(cfg.farm.interval),
        Placeholder = "0.01",
        Callback = onChange(function(text) cfg.farm.interval = math.max(tonumber(text) or 0.01, 0.005) end),
    })

    ui.farmLucky = tab:Dropdown({
        Title = "Tipe Spin untuk Style Roll",
        Values = { "Normal", "Lucky" },
        Value = cfg.style.lucky and "Lucky" or "Normal",
        Callback = onChange(function(option) cfg.style.lucky = (option == "Lucky") end),
    })

    toggles.farm = tab:Toggle({
        Title = "Auto Farm (sampai target LVL → lobby → rejoin → roll)",
        Value = cfg.farm.on,
        Callback = function(on)
            if not ready or settingToggles then return end
            if on then
                cfg.farm.codesDone = false
                saveCfg()
                startFarm()
            else
                userStopped = true
                stopFarm(false)
                notify("Auto Farm", "Auto Farm dimatikan.", 3)
            end
        end,
    })

    toggles.fixLag = tab:Toggle({
        Title = "Heaven Fix Lag + FPS",
        Value = cfg.farm.fixLag,
        Callback = function(on)
            if not ready or settingToggles then return end
            cfg.farm.fixLag = on
            saveCfg()
            if on then enableHeavenFixLag() else disableHeavenFixLag() end
        end,
    })
    ui.fixLag = toggles.fixLag

    tab:Button({
        Title = "Return ke Lobby",
        Callback = function()
            returnToLobbyAsync()
            notify("Leave Match", "ReturnToLobby dikirim.", 4)
        end,
    })
    tab:Button({
        Title = "Redeem Semua Kode (auto-update)",
        Callback = function()
            task.spawn(redeemAllCodes)
        end,
    })
    tab:Button({
        Title = "Update Daftar Kode Sekarang",
        Callback = function()
            task.spawn(refreshCodesManual)
        end,
    })
end

-- ---------- TAB SEASON ----------
do
    local tab = Window:Tab({ Title = "Season", Icon = "ticket" })
    toggles.season = tab:Toggle({
        Title = "Auto Season Roll (roll token → rejoin simpan)",
        Value = cfg.season.on,
        Callback = function(on)
            if not ready or settingToggles then return end
            if on then
                userStopped = false
                stopAll(nil)
                cfg.season.on = true
                saveCfg()
                syncToggles()
                Season.start()
            else
                cfg.season.on = false
                saveCfg()
                Season.halt()
                notify("Season Roll", "Auto Season Roll dimatikan.", 3)
            end
        end,
    })
end

-- =====================================================================
-- CONFIG PROFILES: refresh UI + load/activate
-- =====================================================================
local draftConfigName = ""
local selectedConfigName = configMeta.last ~= "" and configMeta.last or ""

local function refreshCfgUI()
    settingToggles = true
    pcall(function()
        local s, a, dly, frm = cfg.style, cfg.ability, cfg.daily, cfg.farm
        if ui.stylePick then ui.stylePick:Select(dropdownLabel(s.target, STYLE_LIST) or (s.target ~= "" and CUSTOM_OPT or PLACEHOLDER_STYLE)) end
        if ui.styleTarget then ui.styleTarget:Set(s.target or "") end
        if ui.styleTier then ui.styleTier:Select(cleanTierList("style", s.tiers)) end
        if ui.styleExact then ui.styleExact:Set(s.tierExact == true) end
        if ui.styleLucky then ui.styleLucky:Select(s.lucky and "Lucky" or "Normal") end
        if ui.styleLock then ui.styleLock:Set(s.autoLock ~= false) end

        if ui.abilityPick then ui.abilityPick:Select(dropdownLabel(a.target, ABILITY_LIST) or (a.target ~= "" and CUSTOM_OPT or PLACEHOLDER_ABILITY)) end
        if ui.abilityTarget then ui.abilityTarget:Set(a.target or "") end
        if ui.abilityTier then ui.abilityTier:Select(cleanTierList("ability", a.tiers)) end
        if ui.abilityExact then ui.abilityExact:Set(a.tierExact == true) end
        if ui.abilityLucky then ui.abilityLucky:Select(a.lucky and "Lucky" or "Normal") end
        if ui.abilityLock then ui.abilityLock:Set(a.autoLock ~= false) end

        if ui.dailyPreset then ui.dailyPreset:Select(dly.preset) end
        if ui.dailyTarget then ui.dailyTarget:Set(dly.target or "") end
        if ui.dailySlot then ui.dailySlot:Select(tostring(dly.slot)) end
        if ui.dailyAll then ui.dailyAll:Set(dly.all == true) end
        if ui.dailySkip then ui.dailySkip:Set(dly.skipCompleted ~= false) end

        if ui.farmLevel then ui.farmLevel:Set(tostring(frm.targetLevel)) end
        if ui.farmInterval then ui.farmInterval:Set(tostring(frm.interval)) end
        if ui.farmLucky then ui.farmLucky:Select(s.lucky and "Lucky" or "Normal") end
        if ui.fixLag then ui.fixLag:Set(frm.fixLag == true) end

        if ui.max then ui.max:Select(tostring(cfg.max)) end
        if ui.delay then ui.delay:Select(tostring(cfg.delay)) end
        if ui.rollback then ui.rollback:Set(cfg.rollback ~= false) end
        if ui.autoExecute then ui.autoExecute:Set(cfg.autoExecute ~= false) end
    end)
    settingToggles = false
    syncToggles()
end

local function resumeActiveFeatures(silent)
    userStopped = false
    if cfg.farm.on then
        if not silent then notify("Config", "Auto Farm aktif.", 3) end
        startFarm()
        return true
    end
    if cfg.season.on then
        cfg.season.on = true
        saveCfg()
        syncToggles()
        Season.start()
        return true
    end
    for _, k in ipairs({ "style", "ability", "daily" }) do
        if cfg[k].on then
            if not silent then notify("Config", (KIND[k] and KIND[k].title or k) .. " auto aktif.", 3) end
            startKind(k)
            return true
        end
    end
    return false
end

local function loadConfigByName(name, opts)
    opts = opts or {}
    local safe = sanitizeConfigName(name)
    if safe == "" then
        if not opts.silent then notify("Config", "Nama config masih kosong.", 4) end
        return false
    end
    local d = readNamedConfigFile(safe)
    if not d then
        if not opts.silent then notify("Config", "Config '" .. safe .. "' gak ketemu.", 4) end
        return false
    end
    stopAll(nil)
    stopFarm(false)
    pcall(Season.halt)
    userStopped = false
    resetCfgInPlace()
    applyCfgData(d, true)
    configMeta.last = safe
    saveConfigMeta()
    saveCfg()
    refreshCfgUI()
    pcall(function()
        if cfg.farm.fixLag then enableHeavenFixLag() else disableHeavenFixLag() end
    end)
    if not opts.silent then notify("Config", "Config '" .. safe .. "' dimuat.", 4) end
    if opts.activate ~= false then
        local started = resumeActiveFeatures(opts.silent)
        if not opts.silent and not started then
            notify("Config", "Settingan dimuat (nggak ada fitur auto yang ON).", 3)
        end
    end
    return true
end

local function refreshConfigDropdown(preferred)
    local names = listSavedConfigs()
    local values = #names > 0 and names or { "(belum ada config)" }
    local chosen = preferred
    if not chosen or chosen == "" or not table.find(values, chosen) then
        if configMeta.last ~= "" and table.find(values, configMeta.last) then
            chosen = configMeta.last
        elseif selectedConfigName ~= "" and table.find(values, selectedConfigName) then
            chosen = selectedConfigName
        else
            chosen = values[1]
        end
    end
    selectedConfigName = (chosen ~= "(belum ada config)") and chosen or ""
    pcall(function()
        if ui.configList then
            if type(ui.configList.Refresh) == "function" then ui.configList:Refresh(values) end
            ui.configList:Select(chosen)
        end
    end)
end

local function currentConfigInputName()
    local v = ""
    pcall(function()
        if ui.configName and type(ui.configName.Value) == "string" then v = ui.configName.Value end
    end)
    v = sanitizeConfigName(v)
    if v == "" then v = sanitizeConfigName(draftConfigName) end
    if v == "" then v = sanitizeConfigName(selectedConfigName) end
    if v == "" then v = sanitizeConfigName(configMeta.last) end
    if v == "" then v = "default" end
    return v
end

-- ---------- TAB SETTINGS ----------
do
    local tab = Window:Tab({ Title = "Settings", Icon = "settings" })

    local maxValues = {}
    for i = 1, 25 do maxValues[i] = tostring(i) end
    ui.max = tab:Dropdown({
        Title = "Max Rolls (1-25)",
        Values = maxValues,
        Value = tostring(cfg.max),
        Callback = onChange(function(option) cfg.max = math.clamp(tonumber(option) or 10, 1, 25) end),
    })

    local delayValues = {}
    for i, d in ipairs(DELAYS) do delayValues[i] = tostring(d) end
    ui.delay = tab:Dropdown({
        Title = "Delay Between Rolls (detik)",
        Values = delayValues,
        Value = tostring(cfg.delay),
        Callback = onChange(function(option) cfg.delay = tonumber(option) or 0 end),
    })

    ui.rollback = tab:Toggle({
        Title = "Auto Rollback + Rejoin Saat Habis Roll",
        Value = cfg.rollback,
        Callback = onChange(function(on) cfg.rollback = on end),
    })
    ui.autoExecute = tab:Toggle({
        Title = "Auto Execute Setelah Rejoin",
        Value = cfg.autoExecute,
        Callback = onChange(function(on) cfg.autoExecute = on end),
    })

    -- ===== CONFIG (Save / Load / Autoload) =====
    local initialConfigs = listSavedConfigs()
    local initialConfigValues = #initialConfigs > 0 and initialConfigs or { "(belum ada config)" }
    selectedConfigName = (configMeta.last ~= "" and configExists(configMeta.last)) and configMeta.last
        or (#initialConfigs > 0 and initialConfigs[1] or "")
    draftConfigName = configMeta.last ~= "" and configMeta.last or (selectedConfigName ~= "" and selectedConfigName or "default")

    ui.configList = tab:Dropdown({
        Title = "Config — Tersimpan (pilih buat Load)",
        Desc = "Save = simpan settingan sekarang · Load = pakai settingan tersimpan · Autoload = otomatis pas script jalan",
        Values = initialConfigValues,
        Value = selectedConfigName ~= "" and selectedConfigName or "(belum ada config)",
        Callback = function(option)
            if option == "(belum ada config)" then
                selectedConfigName = ""
                return
            end
            selectedConfigName = option
            draftConfigName = option
            pcall(function() if ui.configName then ui.configName:Set(option) end end)
        end,
    })

    ui.configName = tab:Input({
        Title = "Config — Nama (buat Save / Autoload)",
        Value = draftConfigName,
        Placeholder = "default",
        Callback = function(text)
            local s = sanitizeConfigName(text)
            if s ~= "" then draftConfigName = s end
        end,
    })

    tab:Button({
        Title = "💾 Save Config (simpan settingan sekarang)",
        Callback = function()
            local saved = saveNamedConfigFile(currentConfigInputName())
            if saved then
                draftConfigName = saved
                pcall(function() if ui.configName then ui.configName:Set(saved) end end)
                refreshConfigDropdown(saved)
                notify("Config", "Config '" .. saved .. "' disimpan" .. (configMeta.autoload and " (autoload ON)." or "."), 4)
            else
                notify("Config", "Gagal simpan config.", 4)
            end
        end,
    })

    tab:Button({
        Title = "📂 Load Config (pakai settingan tersimpan)",
        Callback = function()
            local name = selectedConfigName
            if name == "" or not configExists(name) then name = currentConfigInputName() end
            if loadConfigByName(name) then
                draftConfigName = sanitizeConfigName(name)
                pcall(function() if ui.configName then ui.configName:Set(draftConfigName) end end)
                refreshConfigDropdown(draftConfigName)
            end
        end,
    })

    toggles.autoload = tab:Toggle({
        Title = "Autoload Config (pas script jalan fitur langsung aktif)",
        Value = configMeta.autoload,
        Callback = function(on)
            if not ready or settingToggles then return end
            configMeta.autoload = on
            if on then
                local saved = saveNamedConfigFile(currentConfigInputName())
                if saved then
                    draftConfigName = saved
                    pcall(function() if ui.configName then ui.configName:Set(saved) end end)
                    refreshConfigDropdown(saved)
                    notify("Config", "Autoload ON: config '" .. saved .. "' otomatis dimuat & fiturnya langsung aktif tiap script dijalankan.", 5)
                else
                    configMeta.autoload = false
                    saveConfigMeta()
                    pcall(function() toggles.autoload:Set(false) end)
                    notify("Config", "Gagal simpan config buat autoload.", 4)
                end
            else
                saveConfigMeta()
                notify("Config", "Autoload OFF.", 3)
            end
        end,
    })

    tab:Button({
        Title = "Hapus Config Terpilih",
        Callback = function()
            local name = selectedConfigName
            if name == "" or not configExists(name) then
                notify("Config", "Pilih config dulu.", 4)
                return
            end
            local ok = pcall(function() delfile(configFilePath(name)) end)
            if ok then
                if configMeta.last == name then
                    configMeta.last = ""
                    saveConfigMeta()
                end
                refreshConfigDropdown()
                notify("Config", "Config '" .. name .. "' dihapus.", 4)
            else
                notify("Config", "Gagal hapus config.", 4)
            end
        end,
    })

    tab:Button({
        Title = "📡 Hop Server (pindah server acak)",
        Callback = function()
            hopServer()
        end,
    })
    tab:Button({
        Title = "Data back + Rejoin",
        Callback = function()
            stopAll(nil)
            notify("Rollback", "Rollback data & rejoin...", 3)
            task.spawn(function()
                dataBack()
                rejoin()
            end)
        end,
    })
    tab:Button({
        Title = "Stop & Reset All",
        Callback = function()
            stopAndResetAll()
            refreshCfgUI()
        end,
    })
end

-- =====================================================================
-- UNLOAD + INIT
-- =====================================================================
local prevUnload = genv.VBL_AUTOROLL_UNLOAD
if type(prevUnload) ~= "function" then
    prevUnload = genv.VBL_AUTOROLL_UNLOAD_PREV
end
if type(prevUnload) == "function" then
    pcall(prevUnload)
end
genv.VBL_AUTOROLL_UNLOAD_PREV = nil

local unloadFn
unloadFn = function()
    pcall(Season.halt)
    run.kind = nil
    run.token = run.token + 1
    stopFarmLoopsOnly()
    disableAntiAfk()
    removeFPSGui()
    pcall(function() Window:Destroy() end)
    if genv.VBL_AUTOROLL_UNLOAD == unloadFn then
        genv.VBL_AUTOROLL_UNLOAD = nil
    end
end
genv.VBL_AUTOROLL_UNLOAD = unloadFn

task.delay(1.5, function()
    ready = true
    local isRejoinContinuation = consumeResumeFlag()
    -- Lanjutan setelah rejoin yang dipicu script sendiri (queue_on_teleport).
    -- Start manual biasa TIDAK masuk sini, jadi fitur gak bakal auto-aktif sendiri.
    if isRejoinContinuation and cfg.autoExecute and not userStopped then
        if resumeActiveFeatures(true) then return end
    end
    -- Autoload: cuma jalan kalau toggle Autoload Config memang di-ON kan.
    if configMeta.autoload and configMeta.last ~= "" and configExists(configMeta.last) then
        if loadConfigByName(configMeta.last, { silent = true, activate = false }) then
            notify("Config", "Autoload '" .. configMeta.last .. "' - settingan & fitur langsung aktif.", 4)
            resumeActiveFeatures(true)
            return
        end
    end
    -- Start manual tanpa autoload: settingan tetap kebaca, tapi semua fitur OFF dulu.
    cfg.style.on, cfg.ability.on, cfg.daily.on, cfg.farm.on, cfg.season.on = false, false, false, false, false
    saveCfg()
    syncToggles()
end)

-- refresh daftar kode redeem di background pas script di-load (biar selalu terbaru)
task.spawn(function()
    task.wait(3)
    pcall(refreshCodes, true, true)
end)
