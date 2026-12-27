-- Don't Die: the pieces on your screen. Each one can be dragged, sized and faded.
local _, DD = ...

local huds, order = {}, {}
DD.huds = huds

-- key, label shown while moving, width, height, default spot (from the middle of the screen)
function DD.NewHud(key, label, w, h, x, y)
    local f = CreateFrame("Frame", "DontDieHud_" .. key, UIParent)
    f:SetSize(w, h)
    f:SetFrameStrata("DIALOG")          -- a warning is never hidden behind a window
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(false)
    f:RegisterForDrag("LeftButton")
    f:Hide()
    DD.Plate(f)
    f.tag = DD.Text(f, 13, "bold", DD.GOLD)
    f.tag:SetPoint("BOTTOM", f, "TOP", 0, 10)
    f.tag:SetText("Example: " .. label)
    f.tag:Hide()
    f:SetScript("OnDragStart", function(self) if DD.moving then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, px, py = self:GetPoint(1)
        if p then DD.db.spots[key] = { p, rp, px, py } end
    end)
    f.key, f.label, f.home = key, label, { x, y }
    huds[key] = f
    order[#order + 1] = f
    return f
end

local function place(f)
    local s = DD.db.spots[f.key]
    f:ClearAllPoints()
    if type(s) == "table" and type(s[1]) == "string" and type(s[2]) == "string"
        and type(s[3]) == "number" and type(s[4]) == "number" then
        f:SetPoint(s[1], UIParent, s[2], s[3], s[4])
    else
        f:SetPoint("CENTER", UIParent, "CENTER", f.home[1], f.home[2])
    end
end

function DD.StyleHud()
    for _, f in ipairs(order) do
        f:SetScale(DD.set.size / 100)
        DD.Fade(f, DD.set.back / 100)
    end
end

function DD.BuildHud()
    for _, f in ipairs(order) do place(f) end
    DD.StyleHud()
end

function DD.ResetSpots()
    wipe(DD.db.spots)
    for _, f in ipairs(order) do place(f) end
    DD.Say("Alerts are back in their first spots.")
end

-- Moving mode: every piece shows an example and can be dragged.
function DD.SetMoving(on)
    if on and (DD.Busy() or DD.AirRunning()) then return DD.Say("Not now. Try again when you are safe.") end
    DD.moving = on and true or false
    for _, f in ipairs(order) do
        f:EnableMouse(DD.moving)
        f.tag:SetShown(DD.moving)
        if DD.moving then
            f:SetAlpha(1)
            if f.Example then f:Example() end
            f:Show()
        else
            f:Hide()
        end
    end
    if DD.RefreshWindow then DD.RefreshWindow() end
    if DD.moving then DD.Say("These are examples. Drag them where you want. Type /dontdie move when done.") end
end
-- Real warnings always win over examples.
function DD.StopMoving()
    if not DD.moving then return end
    DD.SetMoving(false)
    DD.Say("Stopped moving the alerts.")
end
DD.On("PLAYER_REGEN_DISABLED", function() if DD.ready then DD.StopMoving() end end)

-- One short card for things that are not urgent (zone, kit, milestones). Fades by itself.
local note = DD.NewHud("note", "Tips", 340, 84, 0, 328)
note.title = DD.Text(note, 18, "title", DD.RED)
note.title:SetPoint("TOP", 0, -13)
note.body = DD.Text(note, 14)
note.body:SetPoint("TOPLEFT", 14, -39)
note.body:SetPoint("TOPRIGHT", -14, -39)
note.body:SetJustifyH("CENTER")
local function fill(title, body)
    DD.Put(note.title, title, 310)
    note.body:SetText(body)
    note:SetHeight(56 + math.max(16, DD.plain(note.body:GetStringHeight(), 32) or 32))
end
function note:Example() fill("WESTFALL", "Known killers: Defias Trapper, Defias Pillager") end

local waiting = {}
local function nextNote()
    if note.left or DD.moving or #waiting == 0 or DD.InFight() then return end
    local n = table.remove(waiting, 1)
    fill(n[1], n[2])
    note.left = n[3]
    note:SetAlpha(1)
    note:Show()
end
function DD.Note(title, body, sec)
    if #waiting >= 4 then return end
    waiting[#waiting + 1] = { title, body, sec or 9 }
    nextNote()
end
DD.Every(0.1, function(sec)
    if DD.moving then note.left = nil return end
    if note.left then
        note.left = note.left - sec
        if note.left <= 0 or DD.InFight() then
            note.left = nil
            note:Hide()
        elseif note.left < 1 then
            note:SetAlpha(note.left)
        end
    else
        nextNote()
    end
end)
