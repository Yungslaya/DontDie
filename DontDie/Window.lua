-- Don't Die: the main window. Three Hardcore cards: what killed you, who keeps doing it, and this life.
local _, DD = ...
local ask = DD.Ask
local PAD, IN, CW, CH, GAP = DD.PAD, DD.IN, DD.CARD_W, DD.CARD_H, 4

local w = CreateFrame("Frame", "DontDieFrame", UIParent)
w:SetSize(CW * 3 + GAP * 2, CH)
w:SetPoint("CENTER")
w:SetFrameStrata("HIGH")
w:SetToplevel(true)
w:SetClampedToScreen(true)
w:SetMovable(true)
w:EnableMouse(true)
w:RegisterForDrag("LeftButton")
w:SetScript("OnDragStart", w.StartMoving)
w:SetScript("OnDragStop", w.StopMovingOrSizing)
w:SetScript("OnHide", function(self)
    self:StopMovingOrSizing()
    if DD.ready then DD.UpdateCall() end            -- the small card takes over again
end)
w:Hide()
DD.window = w
table.insert(UISpecialFrames, "DontDieFrame")

-- Your size, but never bigger than the screen. width: how wide the thing is, or nil for the whole window.
local function room(width) return math.min(UIParent:GetHeight() * 0.96 / CH, UIParent:GetWidth() * 0.96 / (width or CW * 3 + GAP * 2)) end
function DD.WindowScale(width) return math.min(DD.set.window / 100, room(width)) end

local function arrows(f, y, step)
    f.prev = DD.Button(f, "<", 28, function() step(-1); DD.RefreshWindow() end)
    f.prev:SetPoint("TOPLEFT", PAD - 4, y)
    f.next = DD.Button(f, ">", 28, function() step(1); DD.RefreshWindow() end)
    f.next:SetPoint("TOPRIGHT", -PAD + 4, y)
end

---------------------------------------------------------------------------
-- Card 1: you died to. The arrows walk through your deaths, newest first.
---------------------------------------------------------------------------
local died = DD.DeathCard(nil, w)
died:SetPoint("TOPLEFT")
w.died = died
died.at = 1
arrows(died, -156, function(d) died.at = died.at + d end)
local function drawDied()
    local list = DD.char and DD.char.deaths or {}
    died.at = math.max(1, math.min(#list, died.at))
    if died.death ~= list[died.at] or not died.drawn then
        died.drawn = true
        died.Set(list[died.at])
    end
    died.prev:SetShown(died.at > 1)
    died.next:SetShown(died.at < #list)
end

---------------------------------------------------------------------------
-- Card 2: the nemesis list, or all your deaths
---------------------------------------------------------------------------
local list = CreateFrame("Frame", nil, w)
DD.Card(list)
list:SetPoint("TOPLEFT", CW + GAP, 0)
w.list = list
DD.CardTitle(list, "NEMESIS LIST")
list.offset = 0
list.wings = list:CreateTexture(nil, "ARTWORK")
list.wings:SetAtlas("BossBanner-TopFillagree")
list.wings:SetSize(196, 82)
list.wings:SetPoint("BOTTOM", 0, 94)
list.whose = DD.Text(list, 13, nil, DD.SOFT)
list.whose:SetPoint("BOTTOM", 0, 74)
list.empty = DD.Text(list, 17, nil, DD.SOFT)
list.empty:SetPoint("TOP", 0, -220)
list.empty:SetWidth(IN)

local NEM, DEATHS = 4, 9
list.nemesis, list.deaths = {}, {}
for i = 1, NEM do
    local b = CreateFrame("Frame", nil, list)
    b:SetSize(IN, 92)
    b:SetPoint("TOP", 0, -108 - (i - 1) * 92)
    b.pic = DD.Portrait(b, 76, 72)
    b.pic:SetPoint("LEFT", -4, 0)
    b.count = DD.Text(b, 34, "title", DD.RED)
    b.count:SetPoint("RIGHT", -2, 0)
    b.box = CreateFrame("Frame", nil, b)
    b.name = DD.Text(b, 18, "title")
    b.name:SetPoint("BOTTOMLEFT", b, "LEFT", 78, -6)
    b.name:SetJustifyH("LEFT")
    b.zone = DD.Text(b, 13, nil, DD.SOFT)
    b.zone:SetPoint("TOPLEFT", b, "LEFT", 78, -10)
    DD.Line(b, -91)
    list.nemesis[i] = b
end
for i = 1, DEATHS do
    local b = CreateFrame("Button", nil, list)
    b:SetSize(IN, 46)
    b:SetPoint("TOP", 0, -108 - (i - 1) * 46)
    b.back = b:CreateTexture(nil, "BACKGROUND")
    b.back:SetAllPoints()
    b.back:SetColorTexture(0.5, 0.1, 0.08, 0.45)
    b.name = DD.Text(b, 16, "bold")
    b.name:SetPoint("TOPLEFT", 6, -5)
    b.zone = DD.Text(b, 13, nil, DD.SOFT)
    b.zone:SetPoint("BOTTOMLEFT", 6, 5)
    b.level = DD.Text(b, 22, "title", DD.GOLD)
    b.level:SetPoint("RIGHT", -6, 0)
    DD.Line(b, -45)
    b:SetScript("OnClick", function() died.at = b.at; DD.RefreshWindow() end)
    b:SetScript("OnEnter", function() b.back:Show() end)
    b:SetScript("OnLeave", function() b.back:SetShown(b.at == died.at) end)
    list.deaths[i] = b
end
list.swap = DD.Button(list, "All deaths", 150, function() DD.OpenWindow(DD.mid == "deaths" and "nemesis" or "deaths") end)
list.swap:SetPoint("BOTTOM", 0, 38)
local function perPage() return DD.mid == "deaths" and DEATHS or NEM end
arrows(list, 0, function(d) list.offset = list.offset + d * perPage() end)
list.prev:ClearAllPoints(); list.prev:SetPoint("RIGHT", list.swap, "LEFT", -12, 0)
list.next:ClearAllPoints(); list.next:SetPoint("LEFT", list.swap, "RIGHT", 12, 0)

local function drawList()
    local all = DD.mid == "deaths"
    local data = all and (DD.char and DD.char.deaths or {}) or DD.NemesisList()
    local per = perPage()
    list.offset = math.max(0, math.min(list.offset, math.floor((math.max(1, #data) - 1) / per) * per))
    DD.Put(list.title, all and (DD.char and DD.char.total == 1 and "1 DEATH" or (DD.char and DD.char.total or 0) .. " DEATHS") or "NEMESIS LIST", IN)
    list.swap:SetText(all and "Nemesis list" or "All deaths")
    list.whose:SetText(all and "This character" or "All your characters")
    list.empty:SetText(#data == 0 and (all and "No deaths saved yet." or "Nobody has killed you yet.") or "")
    list.prev:SetShown(list.offset > 0)
    list.next:SetShown(list.offset + per < #data)
    list.wings:SetShown(not all and not data[list.offset + NEM])
    for i, b in ipairs(list.nemesis) do
        local n = not all and data[list.offset + i] or nil
        if n then b.pic.Set(n.id) end
        b:SetShown(n ~= nil)
        if n then
            b.count:SetText(tostring(n.n))
            local room = IN - 78 - 12 - (DD.plain(b.count:GetStringWidth(), 40) or 40)
            b.name:SetWidth(room)
            DD.Put(b.name, n.name, room, 2)
            DD.Put(b.zone, n.zone or "", room)
        end
    end
    for i, b in ipairs(list.deaths) do
        local d = all and data[list.offset + i] or nil
        b:SetShown(d ~= nil)
        if d then
            b.at = list.offset + i
            b.back:SetShown(b.at == died.at or b:IsMouseOver())
            DD.Put(b.level, d.level or "-")
            DD.Put(b.name, d.killer or d.what, IN - 50)
            DD.Put(b.zone, (d.zone or "Not known") .. (d.t and (", " .. date("%b %d", d.t)) or ""), IN - 50)
        end
    end
end

---------------------------------------------------------------------------
-- Card 3: this life
---------------------------------------------------------------------------
local life = CreateFrame("Frame", nil, w)
DD.Card(life)
life:SetPoint("TOPLEFT", (CW + GAP) * 2, 0)
w.life = life
DD.CardTitle(life, "THIS LIFE")
DD.Close(life, w)
life.main = CreateFrame("Frame", nil, life)
life.main:SetAllPoints()
local m = life.main
local function words(y, size, kind, color)
    local t = DD.Text(m, size, kind, color)
    t:SetPoint("TOP", 0, y)
    return t
end
m.time = words(-112, 52, "title")
m.timeLabel = words(-172, 17, nil, DD.SOFT)
m.level = words(-206, 46, "title")
m.best = words(-260, 17, nil, DD.SOFT)
DD.Line(m, -300, PAD)
m.head = words(-318, 17, nil, DD.SOFT)
m.call = words(-346, 52, "title", DD.RED)
m.mob = words(-406, 19, "bold")
m.why = words(-434, 16, nil, DD.SOFT)
m.why:SetWidth(IN)
m.why:SetSpacing(4)
m.bags = {}
for i = 1, 5 do
    local y = -350 - (i - 1) * 34
    local row = { name = DD.Text(m, 16), value = DD.Text(m, 18, "bold"), line = DD.Line(m, y - 25, PAD) }
    row.name:SetPoint("TOPLEFT", PAD + 2, y)
    row.value:SetPoint("TOPRIGHT", -PAD - 2, y)
    m.bags[i] = row
end
m.settings = DD.Button(m, "Settings", 150, function() DD.OpenWindow("settings") end)
m.settings:SetPoint("BOTTOM", 0, 38)

function DD.LifeShown() return w:IsShown() and m:IsShown() end

local function drawLife()
    local c = DD.char
    if not c then return end
    -- While you are dead the card shows the life that just ended.
    -- A ghost from before you had the addon has no saved death: no made up time then.
    local ended = DD.IsDead()
    local d = ended and (DD.Dying() or c.deaths[1]) or {}
    local lived = d.alive or c.alive
    DD.Put(m.time, ended and lived < 1 and "Dead" or DD.Time(lived), IN)
    m.timeLabel:SetText(ended and (lived < 1 and "this life is over" or "is how long you lived") or "alive")
    DD.Put(m.level, "Level " .. (d.level or ask(UnitLevel, "player") or "-"), IN)
    local level, time = DD.BestLife()
    DD.Put(m.best, c.hc and ("best Hardcore level: " .. level) or ("longest life: " .. DD.Time(time)), IN)
    local n = DD.now
    m.head:SetText(n and "You are looking at" or "In your bags")
    m.call:SetText(n and n.word or "")
    if n then m.call:SetTextColor(unpack(n.color)) end
    DD.Put(m.mob, n and n.name or "", IN)
    m.why:SetText(n and n.text or "")
    local kit = n and {} or DD.Kit()
    if not n and #kit == 0 then m.why:SetText("The game isn't telling right now.") end
    for i, row in ipairs(m.bags) do
        local k = kit[i]
        row.name:SetText(k and k.name or "")
        row.value:SetText(k and k.value or "")
        row.value:SetTextColor(unpack(k and (k.bad and DD.RED or k.quiet and DD.SOFT) or DD.GREEN))
        row.line:SetShown(k ~= nil)
    end
end

---------------------------------------------------------------------------
-- Settings, on the back of card 3
---------------------------------------------------------------------------
local s = CreateFrame("Frame", nil, life)
s:SetAllPoints()
life.settings = s
local CHECKS = {
    { "call", "Danger call", "DON'T or CAREFUL for the mob you look at. Quiet in dungeons." },
    { "count", "Mobs on you", "How many are hitting you, from 2 up. Quiet in dungeons." },
    { "out", "Low health card", "Your defenses at low health" },
    { "breath", "Breath", "Time left under water" },
    { "report", "Death card", "Opens when you die" },
    { "kit", "Bag check", "Tells you what is missing when you leave town" },
    { "zone", "Zone tip", "Known killers around your level" },
    { "sound", "Sounds", "A warning sound for the worst ones" },
}
s.checks = {}
for i, c in ipairs(CHECKS) do
    local b = DD.Check(s, IN, c[2], c[3], function(on)
        DD.set[c[1]] = on
        DD.RefreshWindow()
    end)
    b:SetPoint("TOP", 0, -106 - (i - 1) * 31)
    s.checks[c[1]] = b
end
local STEPS = {
    { "lowHealth", "Low health", 5, 20, 60 },
    { "size", "Alert size", 10, 60, 160 },
    { "back", "Alert background", 10, 0, 100 },
    { "window", "Window size", 10, 60, 120 },
}
s.steps = {}
for i, st in ipairs(STEPS) do
    local y = -364 - (i - 1) * 34
    local c = { label = DD.Text(s, 15), value = DD.Text(s, 15, "bold", DD.GOLD) }
    c.label:SetPoint("TOPLEFT", PAD, y - 5)
    c.label:SetText(st[2])
    local function change(dir)
        local now = DD.set[st[1]]
        if st[1] == "window" then now = math.min(now, math.ceil(room() * 10) * 10) end      -- the screen may allow less
        DD.set[st[1]] = math.max(st[4], math.min(st[5], now + dir * st[3]))
        DD.StyleHud()
        w:SetScale(DD.WindowScale())
        DD.RefreshWindow()
    end
    c.plus = DD.Button(s, "+", 26, function() change(1) end)
    c.plus:SetPoint("TOPRIGHT", -PAD, y)
    c.minus = DD.Button(s, "-", 26, function() change(-1) end)
    c.minus:SetPoint("TOPRIGHT", -PAD - 76, y)
    c.value:SetPoint("CENTER", c.plus, "LEFT", -25, 0)
    s.steps[st[1]] = c
end
s.move = DD.Button(s, "Move alerts", 118, function() DD.SetMoving(not DD.moving) end)
s.move:SetPoint("BOTTOMLEFT", PAD, 74)
s.reset = DD.Button(s, "Reset spots", 118, function() DD.ResetSpots() end)
s.reset:SetPoint("BOTTOMRIGHT", -PAD, 74)
s.back = DD.Button(s, "Back", 150, function() DD.OpenWindow("home") end)
s.back:SetPoint("BOTTOM", 0, 38)

local function drawSettings()
    for k, b in pairs(s.checks) do b.Set(DD.set[k]) end
    for k, c in pairs(s.steps) do c.value:SetText((k == "window" and math.floor(DD.WindowScale() * 100 + 0.5) or DD.set[k]) .. "%") end
    s.move:SetText(DD.moving and "Done moving" or "Move alerts")
end

---------------------------------------------------------------------------
DD.mid = "nemesis"
function DD.RefreshWindow()
    if not w:IsShown() then return end
    drawDied()
    drawList()
    if m:IsShown() then drawLife() else drawSettings() end
end
-- "deaths" and "nemesis" turn the middle card, "settings" turns the right one, "home" is the front of all three.
function DD.OpenWindow(page)
    if not DD.ready then return end
    if DD.Busy() then DD.Say("Not in a fight.") return end
    page = page or "home"
    local middle = page == "deaths" or page == "nemesis"
    if middle then
        if DD.mid ~= page then list.offset = 0 end
        DD.mid = page
    end
    if not w:IsShown() then
        died.at, list.offset = 1, 0
        if page ~= "deaths" then DD.mid = "nemesis" end
    end
    if not (middle and w:IsShown()) then            -- the middle card turns alone
        DD.Put(life.title, page == "settings" and "SETTINGS" or "THIS LIFE", IN)
        s:SetShown(page == "settings")
        m:SetShown(page ~= "settings")
    end
    w:SetScale(DD.WindowScale())
    DD.report:Hide()
    w:Show()
    DD.RefreshWindow()
end
function DD.ToggleWindow()
    if w:IsShown() then w:Hide() else DD.OpenWindow("home") end
end
DD.On("PLAYER_REGEN_DISABLED", function() w:Hide() end)       -- never in the way of a fight
DD.Every(1, function() DD.RefreshWindow() end)
