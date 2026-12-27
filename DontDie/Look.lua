-- Don't Die: the look. Every frame is cut from the game's own Hardcore card.
local _, DD = ...
local MEDIA = "Interface\\AddOns\\DontDie\\Media\\"
local ask = DD.Ask

DD.RED = { 1.00, 0.29, 0.24 }
DD.ORANGE = { 1.00, 0.70, 0.22 }
DD.GREEN = { 0.45, 0.90, 0.45 }
DD.BLUE = { 0.45, 0.80, 1.00 }
DD.WHITE = { 1, 1, 1 }
DD.SOFT = { 0.88, 0.76, 0.73 }
DD.GOLD = { 1.00, 0.84, 0.42 }
local LINE = { 0.42, 0.14, 0.12 }

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
local FONTS = { title = MEDIA .. "Cinzel-SemiBold.ttf", bold = MEDIA .. "Inter-SemiBold.ttf", text = MEDIA .. "Inter-Regular.ttf" }
-- Letters our fonts don't have: use the game's own font for those names.
local MISSING = { title = "[\198-\244]", bold = "[\227-\244]", text = "[\227-\244]" }
local function setFont(fs, size, text)
    local file = text and text:find(MISSING[fs.kind]) and STANDARD_TEXT_FONT or FONTS[fs.kind]
    if fs:SetFont(file, size, "") == false then fs:SetFont(STANDARD_TEXT_FONT, size, "") end
end

function DD.Text(parent, size, kind, color)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs.kind, fs.size = kind or "text", size
    setFont(fs, size)
    fs:SetTextColor(unpack(color or DD.WHITE))
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.9)
    return fs
end

local ruler = UIParent:CreateFontString(nil, "OVERLAY")
ruler:Hide()
local function wide(text)
    ruler:SetText(text)
    return DD.plain(ruler:GetStringWidth(), 0)
end
-- Does it fit, breaking lines at the spaces like the game does?
local function fits(text, width, lines)
    if not lines or wide(text) <= width then return wide(text) <= width end
    local n, line = 1, nil
    for word in text:gmatch("%S+") do
        if wide(word) > width then return false end
        local try = line and (line .. " " .. word) or word
        if wide(try) > width then n, line = n + 1, word else line = try end
    end
    return n <= lines
end
-- Put words in a text and make them smaller until they fit. With lines, they may wrap.
-- Still too long at the smallest size: cut the end off.
function DD.Put(fs, text, width, lines)
    text = tostring(text or "")
    local size = fs.size
    if width then
        ruler.kind = fs.kind
        setFont(ruler, size, text)
        while size > 10 and not fits(text, width, lines) do
            size = size - 1
            setFont(ruler, size, text)
        end
        local cut = text
        while cut ~= "" and not fits(text, width, lines) do
            cut = cut:gsub("[%z\1-\127\194-\244][\128-\191]*$", "")       -- one whole letter
            text = cut:gsub("%s+$", "") .. "..."
        end
    end
    setFont(fs, size, text)
    fs:SetText(text)
end

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------
local SHEET, PX = 8087566, 2048         -- interface/playerchoice/modeselectionhardcorec602x
local function cut(parent, x1, x2, y1, y2, layer, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    t:SetTexture(SHEET)
    t:SetTexCoord(x1 / PX, x2 / PX, y1 / PX, y2 / PX)
    return t
end
local function dark(parent, inset, top)
    local t = parent:CreateTexture(nil, "BACKGROUND", nil, -8)      -- still readable if the art ever goes missing
    t:SetColorTexture(0.05, 0.02, 0.02, 1)
    t:SetPoint("TOPLEFT", inset, -(top or inset))
    t:SetPoint("BOTTOMRIGHT", -inset, inset)
    return t
end

-- The whole card, in the shape the game draws it.
DD.CARD_W, DD.CARD_H = 300, 645
function DD.Card(f)
    f:SetSize(DD.CARD_W, DD.CARD_H)
    dark(f, 8, 32)
    cut(f, 37, 488, 30, 999):SetAllPoints()
end

-- A small plate of any size: corners, edges and the middle of the same card.
function DD.Plate(f)
    local k, s = 0.34, 48
    local c = s * k
    local art = { dark(f, 5) }
    local L, L2, R, R2, T, T2, B, B2 = 40, 40 + s, 40 + s, 40, 66, 66 + s, 950, 998     -- right side = the left side, mirrored
    local function part(x1, x2, y1, y2, p1, x, y, p2, xx, yy)
        local t = cut(f, x1, x2, y1, y2)
        t:SetPoint(p1, x, y)
        if p2 then t:SetPoint(p2, xx, yy) end
        art[#art + 1] = t
        return t
    end
    part(L, L2, T, T2, "TOPLEFT", 0, 0):SetSize(c, c)
    part(R, R2, T, T2, "TOPRIGHT", 0, 0):SetSize(c, c)
    part(L, L2, B, B2, "BOTTOMLEFT", 0, 0):SetSize(c, c)
    part(R, R2, B, B2, "BOTTOMRIGHT", 0, 0):SetSize(c, c)
    part(90, 100, T, T2, "TOPLEFT", c, 0, "TOPRIGHT", -c, 0):SetHeight(c)
    part(120, 420, B, B2, "BOTTOMLEFT", c, 0, "BOTTOMRIGHT", -c, 0):SetHeight(c)
    part(L, L2, T2, B, "TOPLEFT", 0, -c, "BOTTOMLEFT", 0, c):SetWidth(c)
    part(R, R2, T2, B, "TOPRIGHT", 0, -c, "BOTTOMRIGHT", 0, c):SetWidth(c)
    part(L2, 437, 124, B, "TOPLEFT", c, -c, "BOTTOMRIGHT", -c, c)
    local stone = cut(f, 226, 296, 33, 100, "BORDER")
    stone:SetSize(70 * k, 67 * k)
    stone:SetPoint("TOP", 0, 33 * k)
    art[#art + 1] = stone
    f.art = art
end
function DD.Fade(f, alpha) for _, t in ipairs(f.art) do t:SetAlpha(alpha) end end

function DD.Line(parent, y, inset)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetColorTexture(LINE[1], LINE[2], LINE[3], 1)
    t:SetHeight(1.5)
    t:SetPoint("TOPLEFT", inset or 0, y)
    t:SetPoint("TOPRIGHT", -(inset or 0), y)
    return t
end

---------------------------------------------------------------------------
-- Buttons and check boxes
---------------------------------------------------------------------------
local function box(b, inset, r, g, bl)
    local edge = b:CreateTexture(nil, "BACKGROUND")
    edge:SetColorTexture(0.50, 0.17, 0.14, 1)
    local fill = b:CreateTexture(nil, "BORDER")
    fill:SetColorTexture(r, g, bl, 1)
    fill:SetPoint("TOPLEFT", edge, inset, -inset)
    fill:SetPoint("BOTTOMRIGHT", edge, -inset, inset)
    return edge, fill
end

function DD.Button(parent, label, w, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 28)
    local edge, fill = box(b, 1.5, 0.17, 0.045, 0.04)
    edge:SetAllPoints()
    b.words = DD.Text(b, 14, "bold")
    b.words:SetPoint("CENTER")
    b:SetFontString(b.words)
    b:SetText(label)
    b:SetScript("OnEnter", function(self) if self:IsEnabled() then fill:SetColorTexture(0.40, 0.08, 0.06, 1) end end)
    b:SetScript("OnLeave", function() fill:SetColorTexture(0.17, 0.045, 0.04, 1) end)
    b:SetScript("OnDisable", function(self) self:SetAlpha(0.4); fill:SetColorTexture(0.17, 0.045, 0.04, 1) end)
    b:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
    b:SetScript("OnClick", onClick)
    return b
end

function DD.Check(parent, w, label, tip, onClick)
    local b = CreateFrame("CheckButton", nil, parent)
    b:SetSize(w, 28)
    local edge = box(b, 1.5, 0.08, 0.03, 0.03)
    edge:SetSize(20, 20)
    edge:SetPoint("LEFT")
    b.tick = b:CreateTexture(nil, "ARTWORK")
    b.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    b.tick:SetSize(28, 28)
    b.tick:SetPoint("CENTER", edge)
    b.words = DD.Text(b, 16)
    b.words:SetPoint("LEFT", 30, 0)
    b.words:SetText(label)
    b:SetScript("OnEnter", function()
        b.words:SetTextColor(unpack(DD.GOLD))
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:AddLine(tip, 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function()
        b.words:SetTextColor(1, 1, 1)
        if GameTooltip:IsOwned(b) then GameTooltip:Hide() end
    end)
    b:SetScript("OnClick", function(self) onClick(self:GetChecked() and true or false) end)
    function b.Set(on)
        b:SetChecked(on)
        b.tick:SetShown(on)
    end
    return b
end

function DD.Close(parent, frame)
    local x = DD.Button(parent, "x", 28, function() frame:Hide() end)
    x:SetPoint("TOPRIGHT", -20, -44)
    return x
end

---------------------------------------------------------------------------
-- A mob's own 3D model. A skull shows until the model is there, and for anything that is no mob.
---------------------------------------------------------------------------
DD.portraits = {}
function DD.Portrait(parent, w, h)
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(w, h)
    p.glow = parent:CreateTexture(nil, "BORDER")        -- on the parent, so it stays behind the parent's words
    p.glow:SetTexture(MEDIA .. "glow")
    p.glow:SetVertexColor(0.55, 0.09, 0.07)
    p.glow:SetPoint("CENTER", p)
    p.glow:SetSize(h * 1.7, h * 1.3)
    p.glow:SetAlpha(0.9)
    p.skull = p:CreateTexture(nil, "ARTWORK")
    p.skull:SetAtlas("BossBanner-SkullCircle")
    p.skull:SetSize(h * 0.62, h * 0.62)
    p.skull:SetPoint("CENTER")
    p.model = CreateFrame("PlayerModel", nil, p)
    p.model:SetAllPoints()
    p.model:EnableMouse(false)
    p.model:SetScript("OnModelLoaded", function(m)
        local file = ask(m.GetModelFileID, m)
        if not p.id or not file or file == 0 then return end
        pcall(m.SetPortraitZoom, m, 0)
        pcall(m.SetCamDistanceScale, m, 1.05)
        pcall(m.SetFacing, m, 0.4)
        p.loaded = true
        p.skull:Hide()
    end)
    local function draw(again)
        p.loaded = false
        p.skull:Show()
        pcall(p.model.ClearModel, p.model)
        if not p.id then return end
        pcall(p.model.SetCreature, p.model, p.id)
        -- The game may have to look the mob up first. Ask once more a moment later.
        local id = p.id
        if not again then C_Timer.After(1.5, function() if p.id == id and not p.loaded and p:IsVisible() then draw(true) end end) end
    end
    function p.Set(id)
        if p.id == id then return end
        p.id = id
        if p:IsVisible() then draw() end
    end
    p:SetScript("OnShow", function() draw() end)        -- models are lost while hidden
    DD.portraits[#DD.portraits + 1] = p
    return p
end
