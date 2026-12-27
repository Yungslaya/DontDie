-- Don't Die: during the fight. How many are on you, your defenses, and your air.
local _, DD = ...
local ask, plain, secret = DD.Ask, DD.plain, DD.secret

---------------------------------------------------------------------------
-- Mobs on you, counted from enemy nameplates
---------------------------------------------------------------------------
-- Is this mob hitting you? true, false, or nil when the game won't say.
-- Mobs your pet or your group holds are not on you. Gray mobs don't count.
function DD.OnMe(unit)
    local atk, dead = UnitCanAttack("player", unit), UnitIsDead(unit)
    if secret(atk) or secret(dead) then return nil end
    if not atk or dead then return false end
    local s = UnitThreatSituation("player", unit)
    if secret(s) then return nil end
    if s == nil or s < 2 then return false end
    local rank = ask(UnitClassification, unit)
    if rank == "elite" or rank == "rareelite" or rank == "worldboss" then return true end
    return ask(C_PlayerInfo and C_PlayerInfo.GetContentDifficultyCreatureForPlayer, unit) ~= 0      -- 0 = the game calls it trivial
end

-- Was this mob in the last count? Yes too when the game hides who it is.
local counted = {}
function DD.WasCounted(guid) return not guid or counted[guid] == true end

-- How many, and true when there may be more. nil = not known.
function DD.CountOnMe()
    wipe(counted)
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return nil end
    if ask(GetCVarBool, "nameplateShowEnemies") == false then return nil end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or secret(plates) or type(plates) ~= "table" or DD.sectable(plates) then return nil end
    local n, unknown = 0, false
    for _, p in ipairs(plates) do
        local u = plain(p.namePlateUnitToken)
        if u then
            local on = DD.OnMe(u)
            if on == nil then unknown = true elseif on then
                n = n + 1
                local guid = ask(UnitGUID, u)
                if guid then counted[guid] = true end
            end
        else
            unknown = true
        end
    end
    if unknown and n == 0 then return nil end
    return n, unknown
end

local count = DD.NewHud("count", "Mobs on you", 300, 54, 0, 150)
count.text = DD.Text(count, 26, "title", DD.ORANGE)
count.text:SetPoint("CENTER")
local function paintCount(n, more)
    local many = more and "+" or ""
    if n >= 3 then
        count.text:SetText(n .. many .. " ON YOU")
        count.text:SetTextColor(unpack(DD.RED))
    else
        count.text:SetText(n .. many .. " ON YOU")
        count.text:SetTextColor(unpack(DD.ORANGE))
    end
end
function count:Example() paintCount(3) end

local hinted
function DD.UpdateCount()
    local fighting = DD.InFight() and not DD.IsDead()
    local more
    DD.onMe = nil
    if fighting then DD.onMe, more = DD.CountOnMe() end
    if DD.onMe then DD.lastCount, DD.lastCountAt = DD.onMe, GetTime() end
    if DD.moving then return end
    local n = DD.onMe or 0
    if DD.set.count and n >= 2 and not DD.InInstance() then
        paintCount(n, more)
        count:Show()
        if n >= 3 then DD.Sound("count", 15) end
    else
        count:Hide()
    end
    if fighting and DD.set.count and not hinted then
        hinted = true
        if ask(GetCVarBool, "nameplateShowEnemies") == false then
            DD.Say("Press V to show enemy nameplates. The mob count needs them.")
        end
    end
end
DD.Every(0.3, DD.UpdateCount)

---------------------------------------------------------------------------
-- LOW HEALTH: your defenses, shown when you need them
-- In a fight your health is a hidden number. The game may use it to fade a frame in, so the card is
-- laid out the whole fight and the game itself makes it visible below the line you picked.
---------------------------------------------------------------------------
local MAX = 6
local out = DD.NewHud("out", "Low health", 330, 126, 0, -190)
out.title = DD.Text(out, 24, "title", DD.RED)
out.title:SetPoint("TOP", 0, -8)
out.title:SetText("LOW HEALTH")
out.none = DD.Text(out, 15)
out.none:SetPoint("TOP", 0, -56)
out.icons = {}
for i = 1, MAX do
    local b = CreateFrame("Frame", nil, out)
    b:SetSize(44, 44)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints()
    b.name = DD.Text(b, 12)
    b.name:SetPoint("TOP", b, "BOTTOM", 0, -3)
    b.name:SetWidth(56)
    b.name:SetMaxLines(2)
    b:Hide()
    out.icons[i] = b
end

local spells = {}
function DD.ScanSpells()
    wipe(spells)
    local B = C_SpellBook
    if not (B and B.GetNumSpellBookSkillLines) then return end
    local learned = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell      -- not the ones you get later
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    for line = 1, ask(B.GetNumSpellBookSkillLines) or 0 do
        local info = ask(B.GetSpellBookSkillLineInfo, line)
        if type(info) == "table" and not DD.sectable(info) then
            for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                local item = ask(B.GetSpellBookItemInfo, i, bank)
                if type(item) == "table" and not DD.sectable(item) then
                    local name, id = plain(item.name), plain(item.spellID)
                    if name and id and not item.isPassive and not item.isOffSpec
                        and (learned == nil or item.itemType == learned) then spells[name] = id end
                end
            end
        end
    end
    DD.PickEscapes()
end

-- What goes on the card: healthstone and potion first in line to be kept, then up to four escapes.
function DD.PickEscapes()
    local _, class = UnitClass("player")
    local list, items = {}, {}
    local stone, potion = DD.BestOf(DD.HEALTHSTONES), DD.BestPotion()
    if stone then items[#items + 1] = { item = stone, name = "Healthstone" } end
    if potion then items[#items + 1] = { item = potion, name = "Potion" } end
    local function pick(names, fears)
        for _, name in ipairs(names) do
            if spells[name] and #list < MAX - #items and (DD.FEARS[name] or false) == fears then
                list[#list + 1] = { spell = spells[name], name = name }
            end
        end
    end
    pick(DD.ESCAPES[class] or {}, false)
    pick(DD.RACIALS, false)
    if not DD.InInstance() then pick(DD.ESCAPES[class] or {}, true) end      -- fears last
    for _, i in ipairs(items) do list[#list + 1] = i end
    DD.escapes = list
    return list
end

local function layOut(list)
    local n = #list
    for i, b in ipairs(out.icons) do
        local e = list[i]
        if e then
            local tex
            if e.icon then tex = e.icon
            elseif e.spell then tex = ask(C_Spell.GetSpellTexture, e.spell)
            else tex = ask(C_Item.GetItemIconByID, e.item) end
            b.tex:SetTexture(tex or "Interface\\Icons\\INV_Misc_Bone_Skull_01")
            DD.Put(b.name, e.name, 56, 2)
            b:ClearAllPoints()
            b:SetPoint("TOP", out, "TOP", (i - (n + 1) / 2) * 60, -40)
            if b.entry ~= e then b.cd:Clear() end
            b.entry = e
            b:SetAlpha(1)
            b:Show()
        else
            b.entry = nil
            b:Hide()
        end
    end
    out:SetWidth(math.max(290, n * 60 + 20))
    out.none:SetText(DD.InInstance() and "Call for a heal" or "Run back the way you came")
    out.none:SetShown(n == 0)
end

-- Fade an icon you can't use right now. The game may hide the answer, so it does the fading itself.
-- Half faded = not known.
local function usable(b, id)
    local ok, u = pcall(C_Spell.IsSpellUsable, id)
    if not ok or (not secret(u) and u == nil) then b:SetAlpha(0.5) return end
    if not secret(u) then b:SetAlpha(u and 1 or 0.3) return end
    local okA, a = pcall(C_CurveUtil.EvaluateColorValueFromBoolean, u, 1, 0.3)
    if not (okA and pcall(b.SetAlpha, b, a)) then b:SetAlpha(0.5) end
end

local function sweep()
    for _, b in ipairs(out.icons) do
        local e = b.entry
        if e and e.spell then usable(b, e.spell) end
        if e and e.spell then
            local ok, d = pcall(C_Spell.GetSpellCooldownDuration, e.spell, true)
            if not (ok and d and pcall(b.cd.SetCooldownFromDurationObject, b.cd, d)) then b:SetAlpha(0.5) end
        elseif e and e.item then
            local start, length = ask(C_Container.GetItemCooldown, e.item)
            if start and length then
                b:SetAlpha(1)
                if length > 1.5 then b.cd:SetCooldown(start, length) else b.cd:Clear() end
            else
                b:SetAlpha(0.5)             -- not known if it is ready
            end
        end
    end
end

local curve, curveAt
local function lowCurve()
    local pct = DD.set.lowHealth / 100
    if curve and curveAt == pct then return curve end
    if not (C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType) then return nil end
    local ok, c = pcall(C_CurveUtil.CreateCurve)
    if not ok or not c then return nil end
    c:SetType(Enum.LuaCurveType.Step)
    c:AddPoint(0, 1)
    c:AddPoint(pct, 0)
    curve, curveAt = c, pct
    return c
end

function out:Example()
    layOut({
        { icon = "Interface\\Icons\\Ability_Vanish", name = "Vanish" },
        { icon = "Interface\\Icons\\Spell_Shadow_ShadowWard", name = "Evasion" },
        { icon = "Interface\\Icons\\INV_Potion_54", name = "Potion" },
    })
end

local laid
function DD.UpdateOut()
    if DD.moving then laid = nil return end
    if not (DD.set.out and DD.InFight()) or DD.IsDead() then
        laid = nil
        out:Hide()
        return
    end
    local cv = lowCurve()
    local ok, alpha
    if cv and UnitHealthPercent then ok, alpha = pcall(UnitHealthPercent, "player", false, cv) end
    if not ok or (not secret(alpha) and type(alpha) ~= "number") then
        out:Hide()                      -- not known: say nothing
        return
    end
    if not laid then
        laid = true
        layOut(DD.PickEscapes())
    end
    sweep()
    if not pcall(out.SetAlpha, out, alpha) then
        out:Hide()
        return
    end
    out:Show()
end
DD.Every(0.1, DD.UpdateOut)
DD.On("SPELLS_CHANGED", function() if DD.ready then DD.ScanSpells(); laid = nil end end)
DD.On("BAG_UPDATE_DELAYED", function() laid = nil end)          -- drank the last potion
DD.On("PLAYER_REGEN_DISABLED", function() if DD.ready then DD.UpdateCount(); DD.UpdateOut() end end)
DD.On("PLAYER_REGEN_ENABLED", function() if DD.ready then DD.UpdateCount(); DD.UpdateOut() end end)

---------------------------------------------------------------------------
-- Breath and fatigue
---------------------------------------------------------------------------
local breath = DD.NewHud("breath", "Breath", 230, 54, 0, 236)
breath.text = DD.Text(breath, 24, "title", DD.BLUE)
breath.text:SetPoint("CENTER")
function breath:Example() breath.text:SetText("SWIM UP: 20"); breath.text:SetTextColor(unpack(DD.BLUE)) end

local timers = {}
function DD.AirRunning() return next(timers) ~= nil end
function DD.UpdateBreath()
    if DD.moving then return end
    local text, color
    if DD.set.breath and not DD.IsDead() then
        if timers.EXHAUSTION then
            text, color = "TURN BACK", DD.RED
        elseif timers.BREATH then
            local ms = ask(GetMirrorTimerProgress, "BREATH")
            if ms and ms <= 30000 then
                text, color = ms > 0 and "SWIM UP: " .. math.ceil(ms / 1000) or "SWIM UP NOW", ms <= 15000 and DD.RED or DD.BLUE
            end
        end
    end
    if text then
        breath.text:SetText(text)
        breath.text:SetTextColor(unpack(color))
        breath:Show()
        DD.Sound("breath", 10)
    else
        breath:Hide()
    end
end
-- scale below zero = running out. Above zero = filling back up. Not known = no warning.
DD.On("MIRROR_TIMER_START", function(name, _, _, scale)
    name, scale = plain(name), plain(scale)
    if name then timers[name] = type(scale) == "number" and scale < 0 or nil end
    if name and timers[name] and DD.ready then DD.StopMoving() end
end)
DD.On("MIRROR_TIMER_STOP", function(name)
    name = plain(name)
    if name then timers[name] = nil end
end)
DD.On("PLAYER_ENTERING_WORLD", function()
    wipe(timers)
    for i = 1, 3 do                     -- a timer that was already running, like after /reload under water
        local name, _, _, scale = ask(GetMirrorTimerInfo, i)
        if name and type(scale) == "number" and scale < 0 then timers[name] = true end
    end
    if DD.ready and DD.AirRunning() then DD.StopMoving() end
end)
DD.Every(0.25, DD.UpdateBreath)
