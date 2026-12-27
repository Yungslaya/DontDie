--[[ Don't Die

  Before the fight: says CAREFUL or DON'T for a mob you look at, and why.
  During the fight: counts the mobs on you, and shows your defenses at low health.
  After a death: shows what killed you, what to do next time, and who keeps doing it.

  It only shows things. It never casts, targets, moves or presses anything for you.
  The game hides some numbers in a fight. When it does, this addon shows nothing instead of a guess.
]]
local _, DD = ...
_G.DontDie = DD
DD.NAME = "Don't Die"

local secret = issecretvalue or function() return false end
local function plain(v, default)
    if secret(v) then return default end
    return v
end
local function sectable(t) return issecrettable and issecrettable(t) or false end
DD.secret, DD.plain, DD.sectable = secret, plain, sectable

-- Ask the game something. A hidden or failed answer comes back as nil ("not known").
function DD.Ask(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d, e = pcall(f, ...)
    if not ok then return nil end
    return plain(a), plain(b), plain(c), plain(d), plain(e)
end
local ask = DD.Ask

DD.DEFAULTS = {
    call = true, count = true, out = true, breath = true,
    kit = true, zone = true, report = true, sound = true,
    lowHealth = 40, size = 100, back = 90, window = 100,
}

local function clamp(v, lo, hi, d)
    if type(v) ~= "number" or v ~= v then return d end
    return math.max(lo, math.min(hi, v))
end

function DD.LoadDB()
    if type(DontDieDB) ~= "table" then DontDieDB = {} end
    local db = DontDieDB
    for _, k in ipairs({ "set", "spots", "chars", "nemesis" }) do
        if type(db[k]) ~= "table" then db[k] = {} end
    end
    for k, v in pairs(DD.DEFAULTS) do
        if type(db.set[k]) ~= type(v) then db.set[k] = v end
    end
    db.set.lowHealth = clamp(db.set.lowHealth, 20, 60, 40)
    db.set.size = clamp(db.set.size, 60, 160, 100)
    db.set.back = clamp(db.set.back, 0, 100, 90)
    db.set.window = clamp(db.set.window, 60, 120, 100)
    DD.db, DD.set = db, db.set
    return db
end

function DD.Top(c, level) if type(level) == "number" then c.top = math.max(c.top, level) end end
-- Hardcore or not. When the game won't say, keep what we knew.
function DD.Kind(c)
    local hc = C_GameRules and ask(C_GameRules.IsHardcoreActive)
    if hc ~= nil then c.hc = hc == true end
end

function DD.LoadChar()
    -- By character ID, so a new character with an old name starts clean.
    local name, key = ask(UnitName, "player"), ask(UnitGUID, "player")
    if not (name and key) then return DD.char end
    local c = DD.db.chars[key]
    if type(c) ~= "table" then
        c = {}
        DD.db.chars[key] = c
    end
    if type(c.deaths) ~= "table" then c.deaths = {} end
    c.total = clamp(c.total, 0, 1e6, #c.deaths)
    c.alive = clamp(c.alive, 0, 1e9, 0)
    c.best = clamp(c.best, 0, 1e9, 0)
    c.since = c.since or ask(UnitLevel, "player") or 1
    c.name = name
    c.top = clamp(c.top, 0, 1000, 0)
    DD.Top(c, ask(UnitLevel, "player"))
    DD.Kind(c)
    DD.char = c
    return c
end

function DD.Say(text)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff4d3dDon't Die:|r " .. text)
    else
        print("|cffff4d3dDon't Die:|r " .. text)
    end
end

local soundAt = {}
-- Each alert has its own timer, so one can't mute another.
function DD.Sound(alert, gap)
    local kit = "RAID_WARNING"
    if not (DD.set and DD.set.sound and SOUNDKIT and SOUNDKIT[kit] and PlaySound) then return false end
    local now = GetTime()
    if soundAt[alert] and now - soundAt[alert] < gap then return false end
    soundAt[alert] = now
    pcall(PlaySound, SOUNDKIT[kit], "Master")
    return true
end

-- 4000 -> "1h 6m"
function DD.Time(s)
    s = math.floor(s or 0)
    if s < 60 then return s .. "s" end
    local m = math.floor(s / 60)
    if m < 60 then return m .. "m" end
    local h = math.floor(m / 60)
    if h < 48 then return h .. "h " .. (m % 60) .. "m" end
    return math.floor(h / 24) .. "d " .. (h % 24) .. "h"
end

function DD.InInstance()
    local inside, kind = ask(IsInInstance)
    return inside == true, kind
end
-- You plus the group members who are near you and alive. Not known = not counted as help.
function DD.GroupSize()
    if ask(IsInGroup) ~= true then return 1 end
    local raid, n = ask(IsInRaid) == true, 1
    for i = 1, raid and 40 or 4 do
        local u = (raid and "raid" or "party") .. i
        if ask(UnitIsVisible, u) == true and ask(UnitIsDeadOrGhost, u) == false and ask(UnitIsUnit, u, "player") == false then n = n + 1 end
    end
    return n
end
function DD.InFight() return ask(UnitAffectingCombat, "player") == true end
function DD.IsDead() return ask(UnitIsDeadOrGhost, "player") == true end
-- Is it a bad time for a big window? Not known = yes.
function DD.Busy() return ask(InCombatLockdown) == true or ask(UnitAffectingCombat, "player") ~= false end

---------------------------------------------------------------------------
-- Events. Each file adds what it needs with DD.On(event, function).
---------------------------------------------------------------------------
local bus = CreateFrame("Frame")
DD.bus = bus
local handlers = {}
function DD.On(event, f)
    if not handlers[event] then
        handlers[event] = {}
        pcall(bus.RegisterEvent, bus, event)
    end
    table.insert(handlers[event], f)
end
bus:SetScript("OnEvent", function(_, event, ...)
    for _, f in ipairs(handlers[event] or {}) do f(...) end
end)

-- A slow beat for things that have no event of their own.
local beats = {}
function DD.Every(sec, f) beats[#beats + 1] = { sec = sec, gone = 0, f = f } end
bus:SetScript("OnUpdate", function(_, dt)
    if not DD.ready then return end
    for _, b in ipairs(beats) do
        b.gone = b.gone + dt
        if b.gone >= b.sec then
            local gone = b.gone
            b.gone = 0
            b.f(gone)
        end
    end
end)

DD.On("PLAYER_LOGIN", function()
    DD.LoadDB()
    DD.LoadChar()
    DD.ready = true
    if DD.BuildHud then DD.BuildHud() end
    if DD.ScanSpells then DD.ScanSpells() end
    if not DD.db.welcomed then
        DD.db.welcomed = true
        C_Timer.After(4, function()
            DD.Say("On and watching. Type /dontdie to see your deaths and settings.")
            DD.Note("DON'T DIE IS ON", "Type /dontdie for your deaths and settings", 12)
        end)
    end
end)

-- Time alive, counted while you play with the addon on.
DD.Every(1, function(sec)
    local c = DD.char
    if not c then return end
    DD.Kind(c)
    if DD.IsDead() then return end
    c.alive = c.alive + sec
    if c.alive > c.best then c.best = c.alive end
    DD.Top(c, ask(UnitLevel, "player"))
end)
-- Your best over all characters of the same kind: Hardcore ones only against Hardcore ones.
function DD.BestLife()
    local level, time = 0, 0
    for _, c in pairs(DD.db.chars) do
        if type(c) == "table" and (c.hc == true) == (DD.char.hc == true) then
            level = math.max(level, type(c.top) == "number" and c.top or 0)
            time = math.max(time, type(c.best) == "number" and c.best or 0)
        end
    end
    return level, time
end

SLASH_DONTDIE1, SLASH_DONTDIE2 = "/dontdie", "/ddie"
SlashCmdList.DONTDIE = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "move" then
        DD.SetMoving(not DD.moving)
    elseif msg == "reset" then
        DD.ResetSpots()
    elseif msg == "last" then
        DD.ShowLastDeath()
    elseif msg == "deaths" or msg == "nemesis" or msg == "settings" then
        DD.OpenWindow(msg)
    else
        DD.ToggleWindow()
    end
end
function DontDie_OnCompartment() DD.ToggleWindow() end
