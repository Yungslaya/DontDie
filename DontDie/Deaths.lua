-- Don't Die: what killed you, what to do next time, and who keeps doing it.
local _, DD = ...
local ask, plain, secret = DD.Ask, DD.plain, DD.secret
local KEEP = 200            -- deaths saved per character

local ENV = {
    FALLING = { "Falling", "Look before you jump. Long falls kill at full health." },
    DROWNING = { "Drowning", "Go up for air at half breath." },
    FATIGUE = { "Fatigue", "Deep sea kills. Turn back when the bar shows." },
    LAVA = { "Lava", "Lava hits hard. Get out first." },
    FIRE = { "Fire", "Move out of the fire." },
    SLIME = { "Slime", "Move out of the slime." },
}

---------------------------------------------------------------------------
-- Nemesis list: shared by all your characters
---------------------------------------------------------------------------
local function nemesisFor(id, name)
    local n = DD.db and DD.db.nemesis
    if not n then return nil end
    if id then for k, v in pairs(n) do if v.id == id then return v, k end end end
    local e = name and n[name]
    if e and not (id and e.id) then return e, name end      -- same name, other mob: keep them apart
end
function DD.TimesKilledBy(id, name)
    local n = DD.db and DD.db.nemesis
    if not n then return 0 end
    local e = nemesisFor(id, name)
    return e and e.n or 0
end
function DD.NemesisList()
    local list = {}
    for key, v in pairs(DD.db.nemesis) do list[#list + 1] = { id = v.id, name = v.name or key, n = v.n, zone = v.zone, level = v.level, t = v.t } end
    table.sort(list, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        if (a.t or 0) ~= (b.t or 0) then return (a.t or 0) > (b.t or 0) end
        return a.name < b.name
    end)
    return list
end

---------------------------------------------------------------------------
-- Reading the game's own death recap
---------------------------------------------------------------------------
local function whatHit(ev)
    local kind = plain(ev.event)
    if kind == "SWING_DAMAGE" then return "Melee" end
    local env = plain(ev.environmentalType)
    if kind == "ENVIRONMENTAL_DAMAGE" and type(env) == "string" then
        env = env:upper()
        return ENV[env] and ENV[env][1] or "The world", env
    end
    return plain(ev.spellName) or (kind == "RANGE_DAMAGE" and "Shot") or "Not known"
end

-- events[1] is the hit that killed you. Returns a plain table that is safe to save, or nil.
function DD.ReadRecap(events, maxHealth)
    if secret(events) or type(events) ~= "table" or DD.sectable(events) or #events == 0 then return nil end
    local d = { hits = {} }
    local last, first, names, attackers = nil, nil, {}, 0
    for i, ev in ipairs(events) do
        if not secret(ev) and type(ev) == "table" and not DD.sectable(ev) then
            local what, env = whatHit(ev)
            local who, amount, at = plain(ev.sourceName), plain(ev.amount), plain(ev.timestamp)
            local guid = plain(ev.sourceGUID)
            local hide = ev.hideCaster          -- missing = show the name, like the game's own death window
            if env or secret(hide) or hide then who, guid = nil, nil end
            if type(at) == "number" then
                last = math.max(last or at, at)
                first = math.min(first or at, at)
            end
            local key = guid or who
            local player = type(guid) == "string" and guid:find("^Player%-") ~= nil
            if key and not env and not player and not names[key] then
                names[key] = true
                attackers = attackers + 1
            end
            if i == 1 then
                d.env, d.what, d.amount = env, what, amount
                d.killer = env and (ENV[env] and ENV[env][1] or "The world") or who
                if type(guid) == "string" then
                    d.byPlayer = guid:find("^Player%-") ~= nil or nil
                    d.id = not d.byPlayer and C_CreatureInfo and ask(C_CreatureInfo.GetCreatureID, guid) or nil
                    local s = DD.Seen and DD.Seen(guid)
                    if s then d.killerLevel, d.killerClass = s.level, s.class end
                end
            end
            if #d.hits < 5 then d.hits[#d.hits + 1] = { who = who, what = what, amount = amount, at = at } end
        end
    end
    if #d.hits == 0 or not (d.killer or d.what) then return nil end
    for _, h in ipairs(d.hits) do
        h.ago = h.at and last and math.floor((last - h.at) * 10 + 0.5) / 10 or nil
        h.at = nil
    end
    d.seconds = last and first and math.floor((last - first) * 10 + 0.5) / 10 or nil
    d.attackers = attackers
    maxHealth = plain(maxHealth)
    if type(maxHealth) == "number" and maxHealth > 0 then
        d.max = maxHealth
        for _, h in ipairs(d.hits) do
            if h.amount then
                local pct = math.floor(h.amount / maxHealth * 100)
                if not d.bigPct or pct > d.bigPct then d.bigPct, d.bigWhat = pct, h.what end
            end
        end
    end
    return d
end

-- One thing to do next time. The clearest reason wins.
function DD.Lesson(d)
    if d.env then return ENV[d.env] and ENV[d.env][2] or "The world did it, not a mob." end
    if d.byPlayer then return "A player got you. Stay near guards or friends." end
    if not d.killer then return "The game did not say what killed you." end
    if d.inside then
        if (d.attackers or 0) >= 2 then return d.attackers .. " mobs hit you. Call for help sooner." end
        if (d.bigPct or 0) >= 100 then return d.bigWhat .. " can kill you from full health. Stay away from it." end
        return "Call for help sooner."
    end
    if (d.onYou or 0) >= 3 then return d.onYou .. " were on you. Get out before the third one joins." end
    if (d.attackers or 0) >= 3 then return d.attackers .. " mobs hit you in this fight. Pull one at a time." end
    if d.killerClass == "worldboss" then return "That was a world boss. Bring a raid." end
    if d.killerLevel and d.killerLevel < 0 then return "Skull means far above you. Walk around it." end
    local over = d.killerLevel and d.level and d.killerLevel - d.level or 0
    if over >= 3 then return "It was " .. over .. " levels above you. Come back later." end
    if d.killerClass == "elite" or d.killerClass == "rareelite" then
        return "That was an elite. Bring a group."
    end
    if d.onYou == 2 then return "Two were on you. Pull one away from the others first." end
    if d.attackers == 2 then return "Two mobs hit you. Pull one away from the others first." end
    if d.bigPct and d.bigPct >= 100 then return d.bigWhat .. " can kill you from full health. Stay away from it." end
    if d.bigPct and d.bigPct >= 40 then
        return d.bigWhat .. " took " .. d.bigPct .. "% of your health in one hit. Heal before the next one."
    end
    return "Leave as soon as a fight goes wrong. Low health is too late."
end

-- Read the moment you die: you may release to a graveyard in another zone before the recap is ready.
local function here()
    local zone, sub = ask(GetZoneText), ask(GetSubZoneText)
    return { t = time(), alive = DD.char and DD.char.alive or 0, level = ask(UnitLevel, "player"), zone = zone, inside = DD.InInstance() or nil,
        sub = sub and sub ~= "" and sub ~= zone and sub or nil }
end
function DD.SaveDeath(d, where)
    local c = DD.char or DD.LoadChar()
    if not c then return end
    for k, v in pairs(where) do d[k] = v end
    c.total = c.total + 1
    d.num = c.total
    DD.Top(c, d.level)
    c.since = d.level or c.since
    table.insert(c.deaths, 1, d)
    while #c.deaths > KEEP do table.remove(c.deaths) end
    if d.killer and not d.env then
        local e, key = nemesisFor(d.id, d.killer)
        if not e then
            e, key = { n = 0, name = d.killer }, d.killer
            if DD.db.nemesis[key] then key = d.killer .. "#" .. tostring(d.id) end
        end
        e.n = e.n + 1
        e.id, e.zone, e.t = d.id or e.id, d.zone, d.t
        e.level = d.killerLevel or e.level
        DD.db.nemesis[key] = e
        d.times = e.n
    end
    d.lesson = DD.Lesson(d)
    return d
end

---------------------------------------------------------------------------
-- The "you died to" card. One pops up when you die, one sits in the main window.
---------------------------------------------------------------------------
local PAD = 28
local IN = DD.CARD_W - PAD * 2
DD.PAD, DD.IN = PAD, IN

function DD.CardTitle(f, text)
    f.title = DD.Text(f, 24, "title", DD.RED)
    f.title:SetPoint("TOP", 0, -72)
    DD.Put(f.title, text, IN)
end

-- The line you can share. Only sent when you click.
function DD.ShareLine(d)
    local s = "[Don't Die] " .. (d.killer and d.killer .. " killed me" or "I died")
    if d.zone then s = s .. " in " .. d.zone end
    if d.level then s = s .. " at level " .. d.level end
    if d.killer and not d.env and d.what and d.amount then s = s .. " (" .. d.what .. ", " .. d.amount .. ")" end
    if d.times and d.times > 1 then s = s .. ". Time number " .. d.times end
    return (s .. "."):gsub("|", "")
end
local function share(d, channel)
    if not d or not (C_ChatInfo and C_ChatInfo.SendChatMessage) then return end
    if ask(C_ChatInfo.InChatMessagingLockdown) == true then DD.Say("The game has chat locked right now. Try again soon.") return end
    if not pcall(C_ChatInfo.SendChatMessage, DD.ShareLine(d), channel) then DD.Say("That message could not be sent.") end
end

function DD.DeathCard(name, parent)
    local r = CreateFrame("Frame", name, parent)
    DD.Card(r)
    DD.CardTitle(r, "YOU DIED TO")
    r.pic = DD.Portrait(r, 176, 140)
    r.pic:SetPoint("TOP", 0, -106)
    r.killer = DD.Text(r, 32, "title")
    r.killer:SetPoint("TOP", 0, -248)
    r.where = DD.Text(r, 15, nil, DD.SOFT)
    r.where:SetPoint("TOP", 0, -290)
    r.levels = DD.Text(r, 15, nil, DD.SOFT)
    r.levels:SetPoint("TOP", 0, -311)
    r.rows = {}
    for i = 1, 3 do
        local y = -346 - (i - 1) * 34
        local row = { what = DD.Text(r, 17, "bold"), amount = DD.Text(r, 17, "bold", { 1, 0.45, 0.36 }), line = DD.Line(r, y - 27, PAD) }
        row.what:SetPoint("TOPLEFT", PAD + 2, y)
        row.what:SetJustifyH("LEFT")
        row.amount:SetPoint("TOPRIGHT", -PAD - 2, y)
        r.rows[i] = row
    end
    r.head = DD.Text(r, 14, "bold", DD.SOFT)
    r.head:SetPoint("TOP", 0, -458)
    r.lesson = DD.Text(r, 16, "bold", DD.GOLD)
    r.lesson:SetPoint("TOP", 0, -479)
    r.lesson:SetWidth(IN)
    r.party = DD.Button(r, "Tell party", 118, function() share(r.death, r.channel) end)
    r.guild = DD.Button(r, "Tell guild", 118, function() share(r.death, "GUILD") end)
    r.party:SetPoint("BOTTOMLEFT", PAD, 38)
    r.guild:SetPoint("BOTTOMRIGHT", -PAD, 38)

    -- The button always sends to the group it names.
    function r.Who()
        r.channel = ask(IsInRaid) == true and "RAID" or "PARTY"
        r.party:SetText(r.channel == "RAID" and "Tell raid" or "Tell party")
        r.party:SetEnabled(ask(IsInGroup) == true)
        r.guild:SetEnabled(ask(IsInGuild) == true)
    end
    DD.On("GROUP_ROSTER_UPDATE", r.Who)

    function r.Set(d)
        r.death = d
        r.pic.Set(d and not d.env and not d.byPlayer and d.id or nil)
        DD.Put(r.title, d and (not d.killer and "YOU DIED" or "YOU DIED TO") or "NO DEATHS YET", IN)
        DD.Put(r.killer, d and (d.killer or d.what) or "Good", IN, 1)
        DD.Put(r.where, d and (d.sub and d.zone and (d.sub .. ", " .. d.zone) or d.zone or d.sub) or "", IN)
        local levels = ""
        if d then
            levels = d.killerLevel and (d.killerLevel < 0 and "Skull level. " or ("Level " .. d.killerLevel .. ". ")) or ""
            levels = levels .. (d.level and ("You were level " .. d.level .. ".") or "")
        end
        DD.Put(r.levels, levels, IN)
        for i, row in ipairs(r.rows) do
            local h = d and d.hits and d.hits[i]
            row.amount:SetText(h and h.amount and tostring(h.amount) or "")
            DD.Put(row.what, h and ((h.who and h.who ~= d.killer) and (h.who .. ": " .. h.what) or h.what) or "",
                IN - 12 - (DD.plain(row.amount:GetStringWidth(), 60) or 60))
            row.line:SetShown(h ~= nil)
        end
        local nxt = DD.char and DD.char.hc and "Next character:" or "Next time:"        -- Hardcore: there is no next time
        DD.Put(r.head, d and (d.times and d.times > 1 and ("Killed you " .. d.times .. " times. " .. nxt) or nxt) or "", IN)
        DD.Put(r.lesson, d and (d.lesson or DD.Lesson(d)) or "Your next death is saved here.", IN, 3)
        r.party:SetShown(d ~= nil)
        r.guild:SetShown(d ~= nil)
        r.Who()
    end
    return r
end

local r = DD.DeathCard("DontDieReport", UIParent)
r:SetPoint("CENTER")
r:SetFrameStrata("HIGH")             -- below the warnings and the game's own questions
r:SetToplevel(true)
r:SetClampedToScreen(true)
r:SetMovable(true)
r:EnableMouse(true)
r:RegisterForDrag("LeftButton")
r:SetScript("OnDragStart", r.StartMoving)
r:SetScript("OnDragStop", r.StopMovingOrSizing)
r:SetScript("OnHide", r.StopMovingOrSizing)
r:Hide()
DD.report = r
table.insert(UISpecialFrames, "DontDieReport")
DD.Close(r, r)
r.more = DD.Button(r, "All deaths", IN, function() r:Hide(); DD.OpenWindow("deaths") end)
r.more:SetPoint("BOTTOM", 0, 70)

function DD.ShowReport(d)
    if not d then return end
    if DD.Busy() then DD.Say("Not in a fight.") return end
    DD.window:Hide()
    r:SetScale(DD.WindowScale(DD.CARD_W))
    r.Set(d)
    r:Show()
end
function DD.ShowLastDeath()
    local d = DD.char and DD.char.deaths[1]
    if d then DD.ShowReport(d) else DD.Say("No deaths saved. Keep it up.") end
end

---------------------------------------------------------------------------
-- Dying
---------------------------------------------------------------------------
local pending, popup                    -- a death being read, a death card waiting for the fight to end
function DD.Dying() return pending and pending.where end
-- When the newest recap the game has was made. nil = not known.
local function stamp(events)
    if secret(events) or type(events) ~= "table" or DD.sectable(events) then return nil end
    local e = events[1]
    if secret(e) or type(e) ~= "table" or DD.sectable(e) then return nil end
    return plain(e.timestamp)
end
local function readDeath(p, try, last)
    if pending ~= p then return end             -- a newer death took over
    local d
    local lastRecap = DD.char and DD.char.lastRecap
    if not last and C_DeathRecap and C_DeathRecap.GetRecapEvents then
        local ok, events = pcall(C_DeathRecap.GetRecapEvents)
        local at = ok and stamp(events) or nil
        -- The same time as before = still the old death. No time, but we had one before = we can't tell.
        if ok and (lastRecap == nil or (at ~= nil and at ~= lastRecap)) then
            local good, got = pcall(DD.ReadRecap, events, ask(C_DeathRecap.GetRecapMaxHealth))
            d = good and got or nil
            if d then d.stamp = at end
        end
    end
    -- Nothing yet, or no killer named yet: give the game a moment.
    if not last and try < 6 and not (d and d.killer) then
        C_Timer.After(0.5, function() readDeath(p, try + 1) end)
        return
    end
    -- The recap only holds the last few hits. The mob count from a moment ago may know of more.
    if d and not d.env and not d.byPlayer then d.onYou = p.count end
    pending = nil
    if d then
        if DD.char then DD.char.lastRecap = d.stamp or lastRecap end
        d.stamp = nil
    end
    -- The game gave no recap: still count the death, and say so.
    d = d or { hits = {}, killer = nil, what = "Not known", lesson = "The game did not say what killed you." }
    local blank = #d.hits == 0
    d = DD.SaveDeath(d, p.where)
    if not d then return end
    if blank then d.lesson = "The game did not say what killed you." end
    DD.window.died.at, DD.window.list.offset = 1, 0         -- the newest death
    DD.RefreshWindow()
    popup = DD.set.report and not p.revived and d or nil
    DD.PopUp()
end
-- Your group may still be fighting for a moment after you die.
function DD.PopUp()
    if not popup or DD.Busy() then return end
    local d = popup
    popup = nil
    DD.ShowReport(d)
end
DD.Every(0.5, function() DD.PopUp() end)
DD.On("PLAYER_DEAD", function()
    if not DD.ready then return end
    if pending then
        if not pending.revived then return end          -- the same death, told twice
        readDeath(pending, 0, true)                     -- died again before the first was read: save it as not known
    end
    local p = { where = here(), count = DD.lastCountAt and GetTime() - DD.lastCountAt < 3 and DD.lastCount or 0 }
    pending, popup = p, nil
    if DD.char then DD.char.alive = 0 end           -- the next life starts now, not when the recap is ready
    C_Timer.After(0.3, function() readDeath(p, 1) end)
end)
local function back()
    if not DD.ready or DD.IsDead() then return end
    popup = nil
    if pending then
        pending.revived = true
    elseif DD.char and C_DeathRecap and C_DeathRecap.GetRecapEvents then
        local ok, events = pcall(C_DeathRecap.GetRecapEvents)           -- came too late: it is not the next death's
        DD.char.lastRecap = ok and stamp(events) or DD.char.lastRecap
    end
    r:Hide()
end
-- Logging out right after a death: save it now, before it is lost.
DD.On("PLAYER_LOGOUT", function()
    if not pending then return end
    pending.revived = true
    readDeath(pending, 6)
end)
DD.On("PLAYER_REGEN_DISABLED", function() r:Hide() end)
DD.On("PLAYER_ALIVE", back)
DD.On("PLAYER_UNGHOST", back)

-- Every 10 levels without a death since level 1 or 2.
DD.On("PLAYER_LEVEL_UP", function(level)
    level = plain(level)
    local c = DD.char
    if not (DD.ready and c and type(level) == "number") then return end
    DD.Top(c, level)
    if level % 10 == 0 and c.total == 0 and (c.since or 99) <= 2 then
        DD.Note("LEVEL " .. level, "No deaths saved. Keep it up.", 10)
    end
end)
