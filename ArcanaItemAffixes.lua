local P = ArcanaAffixProtocol
local state = P.New()
local snapshots, rolls, pendingRolls = {}, {}, {}
local guildSlots = {}
local snapshotWaiting = {}
local auctionResolved, auctionPending, auctionRequestKeys = { [2]={}, [3]={}, [4]={} }, {}, {}
local auctionEpoch = { [2]=0, [3]=0, [4]=0 }
local pending, sequence = {}, 0
local frame = ArcanaItemUpgradesFrame
local ready, paying, refreshAt = false, false, nil
local lootOpen, lootEpoch, refreshLootTooltip = false, 0, false
local lootNotices, lastLootLine = {}, nil
local chatItemView, openingChatItem, refreshChatItem

local function Send(text)
    SendAddonMessage("AAF", text, "WHISPER", UnitName("player"))
end
local function Sync() Send("SYNC") end
local function ClearAuctionContext(context)
    auctionEpoch[context] = auctionEpoch[context] + 1
    auctionResolved[context] = {}
    for id, request in pairs(auctionPending) do
        if request.context == context then
            auctionPending[id], auctionRequestKeys[request.key] = nil, nil
        end
    end
end
local function RequestAuction(view)
    if not view.identity then return end
    local key = table.concat({view.context, view.epoch, view.identity}, "\t")
    if auctionRequestKeys[key] then return end
    sequence = sequence + 1
    local message = table.concat({"A", sequence, view.context, view.identity}, "\t")
    if #message > 240 then
        auctionResolved[view.context][view.identity] = { missing=true }
        return
    end
    auctionPending[sequence] = {
        context=view.context, epoch=view.epoch, identity=view.identity,
        entry=P.Entry(view.link), key=key,
    }
    auctionRequestKeys[key] = sequence
    Send(message)
end
local function Allowed()
    local inside, instanceType = IsInInstance()
    local allowedLocation = not inside or instanceType == "none" or instanceType == "party" or instanceType == "raid"
    return allowedLocation and not UnitIsDeadOrGhost("player") and not UnitAffectingCombat("player")
end
-- A tooltip rebuild clears its font strings even when the hovered item has not
-- changed. Keep the resolved instance separate from the currently drawn line.
local epochs = { B=0, E=0, T=0, Y=0, I=0 }
local equipmentFresh, bagsFresh, bagSyncEpoch = false, false, nil
local refreshTooltip = false
local function CurrentLink(tooltip)
    local _, link = tooltip:GetItem()
    return link
end
local function RemoveLine(tooltip)
    local line = tooltip.arcanaAffixLine
    if line and line.font:GetText() == line.rendered then
        line.font:SetText(line.original)
        if tooltip:IsShown() then tooltip:Show() end
    end
    tooltip.arcanaAffixLine = nil
end
local function Plain(text)
    return (text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end
local function FormatPattern(format)
    -- Match localized client strings, including positional printf arguments.
    local pattern = format:gsub("%%[%d%$]*[sd]", "\001")
    return "^" .. pattern:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("\001", ".+")
end
local function IsFooter(text)
    if text == "" or text:find("^Arcana Upgrade:") then return true end
    for _, name in ipairs({"DURABILITY_TEMPLATE", "ITEM_MIN_LEVEL", "ITEM_MIN_SKILL", "ITEM_REQ_SKILL",
        "ITEM_CLASSES_ALLOWED", "ITEM_RACES_ALLOWED", "ITEM_SPELL_TRIGGER_ONEQUIP",
        "ITEM_SPELL_TRIGGER_ONUSE", "ITEM_SPELL_TRIGGER_ONPROC", "ITEM_SOCKET_BONUS",
        "EMPTY_SOCKET_RED", "EMPTY_SOCKET_YELLOW", "EMPTY_SOCKET_BLUE", "EMPTY_SOCKET_META",
        "EMPTY_SOCKET_PRISMATIC", "ITEM_SET_NAME"}) do
        local format = _G[name]
        if format and text:find(FormatPattern(format)) then return true end
    end
    return false
end
local function PermanentEnchant(link)
    local enchant = type(link) == "string" and tonumber(link:match("item:%d+:(%-?%d+):"))
    return enchant and enchant > 0
end
local function EnchantRequirement(text)
    for _, name in ipairs({"ENCHANT_ITEM_MIN_SKILL", "ENCHANT_ITEM_REQ_SKILL", "ENCHANT_ITEM_REQ_LEVEL"}) do
        local format = _G[name]
        if format and text:find(FormatPattern(format)) then return true end
    end
    return false
end
local function Green(font)
    if not font or not font:GetText() then return false end
    local r, g, b = font:GetTextColor()
    return r and r < 0.2 and g and g > 0.8 and b and b < 0.2
end
local function ArmorLine(text)
    -- Bonus armor is green in the native client, just like an enchant. Match
    -- the localized numeric armor row, not an enchant such as "+120 Armor".
    if not ARMOR_TEMPLATE then return false end
    local pattern = ARMOR_TEMPLATE:gsub("%%[%d%$]*d", "\001")
    pattern = pattern:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("\001", "%%d+")
    return text:find("^" .. pattern .. "$") ~= nil
end
local function RenderLine(tooltip, text)
    local old = tooltip.arcanaAffixLine
    if old and old.text == text and old.font:GetText() == old.rendered then return end
    RemoveLine(tooltip)
    local name, count = tooltip:GetName(), tooltip:NumLines()
    if not name or count < 1 then return end
    local anchor = count
    -- Filled sockets use gem text rather than "Red Socket". Their textures are
    -- attached to native left-hand rows, so stop before the first such row.
    for _, region in ipairs({tooltip:GetRegions()}) do
        if region:GetObjectType() == "Texture" and region:IsShown() then
            for point = 1, region:GetNumPoints() do
                local _, relative = region:GetPoint(point)
                local relativeName = type(relative) == "string" and relative or
                    (relative and relative:GetName())
                local index = relativeName and tonumber(relativeName:match("^" .. name .. "TextLeft(%d+)$"))
                if index and index > 1 and index <= count then anchor = math.min(anchor, index - 1) end
            end
        end
    end
    for i = 2, count do
        local font = _G[name .. "TextLeft" .. i]
        if font and IsFooter(Plain(font:GetText())) then anchor = math.min(anchor, i - 1); break end
    end
    local font
    if PermanentEnchant(CurrentLink(tooltip)) then
        local first = 2
        local _, _, _, _, _, _, _, _, equip = GetItemInfo(CurrentLink(tooltip))
        local slotText = equip and _G[equip]
        -- Heroic and other header labels can be green too. Enchants belong
        -- below the localized equipment-type row, after the native stats.
        for i = 2, anchor do
            local candidate = _G[name .. "TextLeft" .. i]
            if slotText and candidate and Plain(candidate:GetText()) == slotText then first = i + 1; break end
        end
        for i = first, anchor do
            local candidate = _G[name .. "TextLeft" .. i]
            local following = _G[name .. "TextLeft" .. (i + 1)]
            local value = candidate and Plain(candidate:GetText())
            -- Unusable profession/runeforging enchants are red and followed
            -- by their enchant requirement. Preserve both native rows.
            if value and value ~= ITEM_HEROIC and not ArmorLine(value) and (Green(candidate) or
                (following and EnchantRequirement(Plain(following:GetText())))) then
                font = candidate; break
            end
        end
    end
    local before = font ~= nil
    font = font or _G[name .. "TextLeft" .. anchor]
    if not font then return end
    local original = font:GetText() or ""
    -- Extend one native left-hand row instead of copying/reordering tooltip
    -- regions. Permanent enchants retain their own row directly below Arcana.
    local bonus = text and ("|cff00ff00" .. text .. "|r") or "|c00000000 |r"
    local rendered = before and (bonus .. "\n" .. original) or (original .. "\n" .. bonus)
    font:SetText(rendered)
    tooltip.arcanaAffixLine = { font=font, original=original, rendered=rendered, text=text }
    tooltip:Show()
end
local function AddLine(tooltip, row)
    local text = row and P.Describe(row.packed)
    if not text then RemoveLine(tooltip); return end
    RenderLine(tooltip, text)
end
local function ReserveLine(tooltip)
    if type(GetItemInfo) ~= "function" then return end
    local _, _, quality, _, _, _, _, _, equip = GetItemInfo(CurrentLink(tooltip))
    if quality and quality >= 3 and quality <= 5 and equip and equip ~= "" then RenderLine(tooltip, nil) end
end
local function CancelRequest(view)
    if view and view.request then pending[view.request] = nil; view.request = nil end
end
-- Only the open native inspection window owns a preload cache. Other tooltip
-- providers retain the ordinary per-hover request lifecycle.
local inspection, inspectionQueryAt = nil, 0
local function InspectionUnit()
    local window = InspectFrame
    local unit = window and window:IsShown() and window.unit
    return unit and not UnitIsUnit(unit, "player") and unit or nil
end
local function ClearInspectionViews()
    if not inspection then return end
    for _, view in pairs(inspection.views) do CancelRequest(view) end
    inspection.views = {}
    local tooltip = GameTooltip
    local view = tooltip.arcanaAffixCache
    if view and view.inspection == inspection then
        tooltip.arcanaAffixCache, tooltip.arcanaAffixHiddenView = nil, nil
        if tooltip.arcanaAffixView == view then RemoveLine(tooltip); refreshTooltip = true end
    end
end
local function CloseInspection()
    local view = GameTooltip.arcanaAffixView
    ClearInspectionViews()
    if inspection and view and view.inspection == inspection then GameTooltip.arcanaAffixView = nil end
    inspection = nil
end
local function CurrentInspection()
    local unit = InspectionUnit()
    local guid = unit and UnitGUID(unit)
    if not guid then CloseInspection(); return nil end
    if not inspection or inspection.guid ~= guid then
        CloseInspection()
        inspection = { unit=unit, guid=guid, views={}, remaining=17, scanUntil=GetTime() + 5 }
    end
    inspection.unit = unit
    return inspection
end
local function InspectionView(slot, link, entry, guid)
    local current = CurrentInspection()
    if not current or current.guid ~= guid or slot < 1 or slot > 19 or
        GetInventoryItemLink(current.unit, slot) ~= link then return nil end
    local view = current.views[slot]
    if not view or view.link ~= link then
        CancelRequest(view)
        view = { tooltip=GameTooltip, context="I", first=slot, second=guid,
            key=table.concat({"I", slot, guid, epochs.I, link}, "\t"),
            link=link, entry=entry, inspection=current }
        current.views[slot] = view
    end
    return view
end
local function CurrentInspectionView(view)
    local unit = InspectionUnit()
    return view and view.inspection and view.inspection == inspection and
        unit and UnitGUID(unit) == inspection.guid and
        inspection.views[view.first] == view and
        GetInventoryItemLink(inspection.unit, view.first) == view.link
end
local function DetachRequest(view)
    if not CurrentInspectionView(view) then CancelRequest(view) end
end
local function Request(view)
    if view.request and pending[view.request] then return end
    sequence = sequence + 1
    view.request, view.expires = sequence, GetTime() + 5
    pending[sequence] = view
    Send(table.concat({"Q", sequence, view.context, view.first, view.second, view.entry}, "\t"))
end
local function PreloadInspection(now)
    local current = CurrentInspection()
    if not current or now < inspectionQueryAt or now > current.scanUntil or current.remaining == 0 then return end
    inspectionQueryAt = now + 0.1
    -- At most one preload per 100 ms, 17 per opening, and no refresh sweep.
    -- Cold/missing links may appear during the first five seconds. Hovers can
    -- always query immediately and share any already pending preload.
    for slot = 1, 18 do
        if slot ~= 4 then
            local link = GetInventoryItemLink(current.unit, slot)
            local entry = P.Entry(link)
            if entry and not current.views[slot] then
                local view = InspectionView(slot, link, entry, current.guid)
                current.remaining = current.remaining - 1
                Request(view)
                return
            end
        end
    end
end
local function HookInspection()
    if not InspectFrame or InspectFrame.arcanaAffixHooked then return end
    InspectFrame.arcanaAffixHooked = true
    InspectFrame:HookScript("OnShow", function() CloseInspection(); CurrentInspection() end)
    InspectFrame:HookScript("OnHide", CloseInspection)
end
HookInspection()

local function Query(tooltip, context, first, second)
    local link = CurrentLink(tooltip)
    local entry = P.Entry(link)
    if not entry then return end
    second = second or 0
    local key = table.concat({context, first, second, epochs[context], link}, "\t")
    local view = tooltip.arcanaAffixCache
    if not view or view.key ~= key or (context == "Y" and view.owner ~= tooltip:GetOwner()) then
        DetachRequest(view)
        RemoveLine(tooltip)
        view = context == "I" and InspectionView(first, link, entry, second) or nil
        view = view or { tooltip=tooltip, context=context, first=first, second=second,
            key=key, link=link, entry=entry }
        tooltip.arcanaAffixCache = view
    end
    view.owner, view.epoch = tooltip:GetOwner(), epochs[context]
    tooltip.arcanaAffixView = view
    tooltip.arcanaAffixHiddenView = nil
    if context == "E" and equipmentFresh and first <= 19 then
        local row = state.slots[first - 1]
        if P.Matches(row, link) then view.row = row; CancelRequest(view) end
    end
    if context == "B" and bagsFresh then
        local row = state.bags[P.BagKey(first, second) or ""]
        if P.Matches(row, link) then
            view.row, view.known = row, true
            CancelRequest(view)
        end
    end
    if view.inspection and view.row and GetTime() >= view.keepUntil then view.row = nil end
    if view.row then AddLine(tooltip, view.row) end
    if view.known then return end
    -- Inspection has no reliable local inventory-change notification for the
    -- other player. Revalidate in the background without hiding the last reply.
    if view.row and (context ~= "I" or GetTime() < view.validUntil) then return end
    if view.retryAt and GetTime() < view.retryAt then return end
    if context == "B" or (context == "I" and not view.row) then ReserveLine(tooltip) end
    Request(view)
end
local function Invalidate(context)
    epochs[context] = epochs[context] + 1
    if context == "I" then ClearInspectionViews() end
    if context == "E" then equipmentFresh = false end
    if context == "B" then bagsFresh = false end
    local tooltip = GameTooltip
    local view = tooltip.arcanaAffixCache
    if view and view.context == context then
        CancelRequest(view)
        tooltip.arcanaAffixCache = nil
        if tooltip.arcanaAffixView == view then
            RemoveLine(tooltip)
            refreshTooltip = true
        end
    end
end
-- Native cache completion can clear/rebuild item text without repeating the
-- Lua SetBagItem call. Retain only a positively bound, still-current bag view.
local function CurrentBagView(tooltip)
    local view = tooltip.arcanaAffixBag
    if view and tooltip:IsShown() and tooltip.arcanaAffixCache == view and
        view.epoch == epochs.B and tooltip:GetOwner() == view.owner and
        CurrentLink(tooltip) == view.link and
        GetContainerItemLink(view.first, view.second) == view.link then return view end
end
local function ClearBagView(tooltip)
    local view = tooltip.arcanaAffixBag
    tooltip.arcanaAffixBag = nil
    if view and tooltip.arcanaAffixCache == view then
        CancelRequest(view); tooltip.arcanaAffixCache = nil
        if tooltip.arcanaAffixView == view then tooltip.arcanaAffixView = nil end
        RemoveLine(tooltip)
    end
end
local function CurrentBuybackView(tooltip)
    local binding = tooltip.arcanaAffixBuyback
    if not binding or binding.epoch ~= epochs.Y or tooltip:GetOwner() ~= binding.owner or
        not tooltip:IsShown() then return end
    local link = CurrentLink(tooltip)
    if P.Entry(link) and GetBuybackItemLink(binding.slot) == link and
        (not binding.link or link == binding.link) then return binding, link end
end
local function ClearBuybackView(tooltip)
    tooltip.arcanaAffixBuyback = nil
    local view = tooltip.arcanaAffixCache
    if view and view.context == "Y" then
        CancelRequest(view)
        tooltip.arcanaAffixCache, tooltip.arcanaAffixHiddenView = nil, nil
        if tooltip.arcanaAffixView == view then tooltip.arcanaAffixView = nil end
        RemoveLine(tooltip)
    end
end
local function RefreshTooltip()
    local tooltip = GameTooltip
    local buyback, link = CurrentBuybackView(tooltip)
    if buyback then
        buyback.link = link
        Query(tooltip, "Y", buyback.slot, 0)
        return
    end
    local view = tooltip.arcanaAffixView or CurrentBagView(tooltip)
    if view and view.context ~= "Y" and tooltip:IsShown() and CurrentLink(tooltip) == view.link then
        Query(tooltip, view.context, view.first, view.second)
    end
end
local function ClearLootView(tooltip)
    tooltip.arcanaAffixLoot = nil
    local view = tooltip.arcanaAffixSnapshot
    if view and view.context == 0 then tooltip.arcanaAffixSnapshot = nil end
end
local function SameTooltipOwner(tooltip, view)
    local owner = tooltip.GetOwner and tooltip:GetOwner()
    return not view.owner or not owner or view.owner == owner
end
local function CurrentLootView(tooltip)
    local view = tooltip.arcanaAffixLoot
    if not view or not lootOpen or view.epoch ~= lootEpoch or not tooltip:IsShown() or
        not SameTooltipOwner(tooltip, view) then return nil end
    local link = CurrentLink(tooltip)
    if view.link and link ~= view.link then return nil end
    return view, link
end
local function SnapshotTooltip(tooltip, context, index)
    local link = CurrentLink(tooltip)
    local view = { context=context, index=index, link=link, owner=tooltip:GetOwner() }
    if context == 0 and lootOpen then
        view.epoch = lootEpoch
        view.owner = tooltip.GetOwner and tooltip:GetOwner()
        tooltip.arcanaAffixLoot = view
    else
        ClearLootView(tooltip)
    end
    tooltip.arcanaAffixSnapshot = view
    local row = context == 6 and guildSlots[index] or (snapshots[context] and snapshots[context][index])
    if P.Matches(row, link) then
        view.row, view.owner = row, tooltip:GetOwner()
        AddLine(tooltip, row)
    else
        RemoveLine(tooltip)
        if snapshotWaiting[context] then ReserveLine(tooltip) end
    end
end
local function RestoreLootTooltip(tooltip)
    local view, link = CurrentLootView(tooltip)
    if not view then return end
    if not view.link and link then view.link = link end
    SnapshotTooltip(tooltip, 0, view.index)
end
local auctionContexts = { list=2, owner=3, bidder=4 }
local function AuctionTooltip(tooltip, kind, index)
    local context, link = auctionContexts[kind], CurrentLink(tooltip)
    if not context then return end
    local _, _, count, _, _, _, minimum, _, buyout, bid, _, owner = GetAuctionItemInfo(kind, index)
    local identity = P.AuctionKey(GetAuctionItemLink(kind, index), count, minimum, buyout, bid, owner)
    local view = {
        context=context, index=index, link=link, auction=true, kind=kind,
        identity=identity, epoch=auctionEpoch[context],
    }
    tooltip.arcanaAffixSnapshot = view
    local row, ambiguous = P.AuctionRow(snapshots[context], identity)
    local direct = identity and auctionResolved[context] and auctionResolved[context][identity]
    if row then
        view.row, view.owner = row, tooltip:GetOwner()
        AddLine(tooltip, row)
    elseif ambiguous or (direct and direct.ambiguous) then
        RemoveLine(tooltip)
        tooltip:AddLine("Arcana bonuses differ between matching listings.", 1, 0.7, 0.3)
        tooltip:Show()
    elseif direct then
        if direct.row then
            view.row, view.owner = direct.row, tooltip:GetOwner()
            AddLine(tooltip, direct.row)
        else RemoveLine(tooltip) end
    else
        RemoveLine(tooltip)
        if snapshotWaiting[context] then ReserveLine(tooltip) end
        RequestAuction(view)
    end
end
local function RefreshSnapshotTooltip(tooltip, view)
    if view.auction then AuctionTooltip(tooltip, view.kind, view.index)
    else SnapshotTooltip(tooltip, view.context, view.index) end
end
local function PublishSnapshot(context)
    local rows, available = P.Take(state, context)
    if not available then
        -- A native result event can precede its addon-message snapshot. The
        -- previous page must not remain eligible while the replacement waits.
        snapshots[context], snapshotWaiting[context] = nil, true
    else
        snapshots[context], snapshotWaiting[context] = rows, nil
    end
    local tooltip = GameTooltip
    local view = tooltip.arcanaAffixSnapshot or (context == 0 and tooltip.arcanaAffixLoot)
    if view and view.context == context and tooltip:IsShown() and CurrentLink(tooltip) == view.link then
        RefreshSnapshotTooltip(tooltip, view)
    elseif context == 0 and CurrentLootView(tooltip) then
        refreshLootTooltip = true
    end
end

local bonusText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
bonusText:SetPoint("TOP", frame.ServiceEligibilityText, "BOTTOM", 0, -14)
local button = CreateFrame("Button", "ArcanaItemRecalibrateButton", frame, "UIPanelButtonTemplate")
button:SetWidth(180)
button:SetHeight(26)
button:SetPoint("TOP", bonusText, "BOTTOM", 0, -12)
button:SetText("Recalibrate Item")
button:Disable()
frame.AffixControls = {button, bonusText}
function frame:GetAffixDescription(slot)
    if not equipmentFresh then return nil, true end
    local row = state.slots[slot]
    return P.Matches(row, GetInventoryItemLink("player", slot + 1)) and P.Describe(row.packed) or nil
end
local function RefreshControls()
    if frame.serviceTab and frame.serviceTab ~= "Affixes" then
        button:Hide(); bonusText:Hide(); return
    end
    button:Show(); bonusText:Show()
    local slot = frame:GetSelectedEquipmentSlot()
    local row = slot and state.slots[slot]
    local text = row and P.Describe(row.packed)
    local sigils = GetItemCount(194500) or 0
    bonusText:SetText("Recalibration sigils: " .. sigils)
    if ready and text and Allowed() and sigils > 0 and not paying then button:Enable() else button:Disable() end
end
StaticPopupDialogs["ARCANA_AFFIX_CONFIRM"] = {
    text="Recalibrate %s and reroll its %s stat?",
    button1=ACCEPT, button2=CANCEL, timeout=0, whileDead=false, hideOnEscape=true, preferredIndex=3,
    OnAccept=function(self, data)
        if not data or paying then return end
        paying = true
        Send(table.concat({"R", data.slot, data.guid, data.revision}, "\t"))
        RefreshControls()
    end,
}
button:SetScript("OnClick", function()
    local slot = frame:GetSelectedEquipmentSlot()
    local row = slot and state.slots[slot]
    local link = slot and GetInventoryItemLink("player", slot + 1)
    if not P.Matches(row, link) or not Allowed() or not P.Describe(row.packed) then Sync(); return end
    StaticPopup_Show("ARCANA_AFFIX_CONFIRM", link, P.Describe(row.packed),
        {slot=slot, guid=row.guid, revision=row.revision})
end)
hooksecurefunc(frame, "UpdateDisplay", RefreshControls)
frame:HookScript("OnShow", Sync)

local function ShowBagSlot(tooltip, bag, slot)
    ClearLootView(tooltip)
    Query(tooltip, "B", bag, slot)
    tooltip.arcanaAffixBag = tooltip.arcanaAffixView
end

local firstBankSlot = BankButtonIDToInvSlotID and BankButtonIDToInvSlotID(1)
local function HookTooltip(tooltip)
    tooltip:HookScript("OnTooltipCleared", function(self)
        self.arcanaAffixLine, self.arcanaAffixView, self.arcanaAffixSnapshot = nil, nil, nil
    end)
    tooltip:HookScript("OnTooltipSetItem", function(self)
        if CurrentLootView(self) then refreshLootTooltip = true end
        if CurrentBagView(self) or CurrentBuybackView(self) then refreshTooltip = true end
    end)
    tooltip:HookScript("OnHide", function(self)
        local view = self.arcanaAffixCache
        if view and (view.context == "I" or view.context == "B" or view.context == "Y") then
            -- Tooltip providers can call SetOwner before Set*Item.
            -- That intermediate hide is not a mouse leave. Retain the request
            -- until the next update; only Query with the same full identity can
            -- reattach it. A real leave retires the tooltip binding; only an
            -- open native inspection session may retain the slot's request.
            self.arcanaAffixHiddenView = view
        else
            CancelRequest(view)
            self.arcanaAffixCache, self.arcanaAffixHiddenView = nil, nil
        end
        self.arcanaAffixView, self.arcanaAffixSnapshot, self.arcanaAffixLoot, self.arcanaAffixBag = nil, nil, nil, nil
        self.arcanaAffixBuyback = nil
        RemoveLine(self)
    end)
    hooksecurefunc(tooltip, "SetBagItem", ShowBagSlot)
    hooksecurefunc(tooltip, "SetHyperlink", ClearBagView)
    hooksecurefunc(tooltip, "SetText", ClearBagView)
    tooltip:HookScript("OnTooltipSetSpell", ClearBagView)
    tooltip:HookScript("OnTooltipSetUnit", ClearBagView)
    hooksecurefunc(tooltip, "SetInventoryItem", function(self, unit, slot)
        -- Bagnon and the stock bank frame use inventory IDs for the main bank.
        -- Bind the actual bank container so reanchoring reuses its exact copy.
        local isPlayer = UnitIsUnit(unit, "player")
        if isPlayer and firstBankSlot and slot >= firstBankSlot and slot < firstBankSlot + NUM_BANKGENERIC_SLOTS then
            local bankSlot = slot - firstBankSlot + 1
            local link = GetContainerItemLink(BANK_CONTAINER, bankSlot)
            if link and link == CurrentLink(self) then
                ShowBagSlot(self, BANK_CONTAINER, bankSlot)
            else
                ClearBagView(self)
                ClearLootView(self)
            end
            return
        end
        ClearBagView(self); ClearLootView(self)
        if isPlayer then Query(self, "E", slot, 0)
        elseif UnitGUID(unit) then Query(self, "I", slot, UnitGUID(unit)) end
    end)
    hooksecurefunc(tooltip, "SetTradePlayerItem", function(self, slot) ClearBagView(self); ClearLootView(self); Query(self, "T", 0, slot) end)
    hooksecurefunc(tooltip, "SetTradeTargetItem", function(self, slot) ClearBagView(self); ClearLootView(self); Query(self, "T", 1, slot) end)
    hooksecurefunc(tooltip, "SetBuybackItem", function(self, slot)
        ClearBagView(self); ClearLootView(self)
        local link = CurrentLink(self)
        local view = self.arcanaAffixCache
        if view and view.context == "Y" and
            (view.first ~= slot or view.owner ~= self:GetOwner() or view.link ~= link) then
            ClearBuybackView(self)
        end
        self.arcanaAffixBuyback = { slot=slot, owner=self:GetOwner(), epoch=epochs.Y }
        if P.Entry(link) and GetBuybackItemLink(slot) == link then
            self.arcanaAffixBuyback.link = link
            Query(self, "Y", slot, 0)
        end
    end)
    for _, setter in ipairs({"SetBagItem", "SetHyperlink", "SetText", "SetInventoryItem", "SetLootItem",
        "SetLootRollItem", "SetInboxItem", "SetAuctionItem", "SetTradePlayerItem", "SetTradeTargetItem",
        "SetMerchantItem", "SetQuestItem", "SetQuestLogItem", "SetCraftItem", "SetTradeSkillItem",
        "SetGuildBankItem", "SetSendMailItem"}) do
        if tooltip[setter] then hooksecurefunc(tooltip, setter, ClearBuybackView) end
    end
    tooltip:HookScript("OnTooltipSetSpell", ClearBuybackView)
    tooltip:HookScript("OnTooltipSetUnit", ClearBuybackView)
    hooksecurefunc(tooltip, "SetLootItem", function(self, slot) ClearBagView(self); SnapshotTooltip(self, 0, slot) end)
    hooksecurefunc(tooltip, "SetLootRollItem", function(self, roll)
        ClearBagView(self); ClearLootView(self)
        local link, row = CurrentLink(self), rolls[roll]
        self.arcanaAffixSnapshot = {context=1, index=roll, owner=self:GetOwner(), link=link, row=row}
        if P.Matches(row, link) then AddLine(self, row) else RemoveLine(self) end
    end)
    if tooltip.SetGuildBankItem then
        hooksecurefunc(tooltip, "SetGuildBankItem", function(self, tab, slot)
            ClearBagView(self)
            SnapshotTooltip(self, 6, tab * 100 + slot)
        end)
    end
    hooksecurefunc(tooltip, "SetInboxItem", function(self, mail, attachment)
        ClearBagView(self); SnapshotTooltip(self, 5, mail * 16 + (attachment or 1))
    end)
    hooksecurefunc(tooltip, "SetAuctionItem", function(self, kind, index)
        ClearBagView(self); ClearLootView(self)
        AuctionTooltip(self, kind, index)
    end)
end
HookTooltip(GameTooltip)

local nativeItemLink = "|Hitem:([%d:%-]+)|h[^|]*|h|r"

local function LocalChatLink(link, token)
    return (link:gsub("(|Hitem:[%d:%-]+)|h", "%1:AAF:" .. token .. "|h", 1))
end

local function ReadLootNotice(fields)
    local kind = fields[1]
    local roll = kind == "RN"
    local entry, property, seed = P.UInt(fields[2]), tonumber(fields[3]), P.UInt(fields[4])
    local count, self = P.UInt(fields[5]), fields[6] == "1"
    local name, token = fields[7], P.ChatToken(fields[roll and 11 or 8])
    if not entry or not property or not seed or not count or not name or (not roll and not token) then return end
    if roll then
        -- A loot-spam filter may suppress an earlier vote or win completely.
        -- Each native roll notice immediately precedes its own packet.
        for i=#lootNotices,1,-1 do
            if lootNotices[i].kind == "RN" then table.remove(lootNotices, i) end
        end
    end
    if lastLootLine and lastLootLine.frames then lastLootLine = nil end
    if #lootNotices == 64 then table.remove(lootNotices, 1) end
    lootNotices[#lootNotices+1] = {entry=entry, property=property, seed=seed, count=count, self=self,
        name=name, token=token, kind=kind, number=tonumber(fields[8]), vote=tonumber(fields[9]),
        automatic=fields[10]=="1", expires=GetTime()+5}
end

local function MatchesNotice(n, event, text, link)
    local function matches(key, ...)
        return _G[key] and format(_G[key], ...) == text
    end
    if n.kind == "QN" then
        return matches("ERR_QUEST_REWARD_ITEM_S", link) or matches("ERR_QUEST_REWARD_ITEM_MULT_IS", n.count, link)
    elseif event ~= "CHAT_MSG_LOOT" then
        return false
    elseif n.kind == "RN" then
        local function actor(key, selfKey)
            if n.self then return matches(selfKey, link) end
            return matches(key, n.name, link)
        end
        if n.count == 2 then return matches("LOOT_ROLL_ALL_PASSED", link) end
        local vote = ({[0]="PASSED", "NEED", "GREED", "DISENCHANT"})[n.vote]
        if not vote or not n.number then return false end
        local short = vote == "DISENCHANT" and "DE" or vote
        if n.count == 1 then
            if actor("LOOT_ROLL_WON","LOOT_ROLL_YOU_WON") then return true end
            if n.self then return matches("LOOT_ROLL_YOU_WON_NO_SPAM_"..short, n.number, link) end
            return matches("LOOT_ROLL_WON_NO_SPAM_"..short, n.name, n.number, link)
        end
        if n.number == 0 and n.vote == 0 then vote = "NEED" end
        if n.number >= 1 and n.number <= 100 then
            return matches("LOOT_ROLL_ROLLED_"..short, n.number, link, n.name)
        elseif n.automatic and vote == "PASSED" then
            return actor("LOOT_ROLL_PASSED_AUTO", "LOOT_ROLL_PASSED_SELF_AUTO") or
                (not n.self and matches("LOOT_ROLL_PASSED_AUTO_FEMALE", n.name, link))
        end
        return actor("LOOT_ROLL_"..vote, "LOOT_ROLL_"..vote.."_SELF")
    end
    local prefix = n.kind == "CN" and "LOOT_ITEM_CREATED_SELF" or
        (n.self and n.kind == "PN" and "LOOT_ITEM_PUSHED_SELF") or (n.self and "LOOT_ITEM_SELF") or "LOOT_ITEM"
    local key = n.count == 1 and prefix or prefix.."_MULTIPLE"
    if n.self then return matches(key, link, n.count) end
    return matches(key, n.name, link, n.count)
end

local function AnnotateLoot(frame, event, text, lineId)
    -- Some client chat providers omit the native line ID. Multiple chat frames
    -- see one event in succession, while the next award revisits the same frame.
    local useId = type(lineId) == "number" and lineId > 0
    if lastLootLine and lastLootLine.id == lineId and lastLootLine.event == event and lastLootLine.text == text and
        (useId or not lastLootLine.frames[frame]) then
        if not useId then lastLootLine.frames[frame] = true end
        return lastLootLine.result
    end
    local link, payload = text:match("(|c%x%x%x%x%x%x%x%x" .. nativeItemLink .. ")")
    local result = text
    if link then
        local entry, property, seed = (payload .. ":"):match("^(%d+):[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:([^:]*):([^:]*):")
        entry, property, seed = tonumber(entry), tonumber(property) or 0, (tonumber(seed) or 0) % 4294967296
        local now, i = GetTime(), 1
        while i <= #lootNotices do
            local notice = lootNotices[i]
            if notice.expires < now then
                table.remove(lootNotices, i)
            elseif notice.entry == entry and (notice.kind == "QN" or
                (notice.property == property and (property >= 0 or notice.seed == seed))) then
                if MatchesNotice(notice, event, text, link) then
                    if notice.token then
                        local start, finish = text:find(link, 1, true)
                        result = text:sub(1, start-1) .. LocalChatLink(link, notice.token) .. text:sub(finish+1)
                    end
                    table.remove(lootNotices, i)
                    break
                end
                i = i+1
            else
                i = i+1
            end
        end
    end
    lastLootLine = { event=event, id=lineId, text=text, result=result, frames=not useId and {[frame]=true} or nil }
    return result
end

local function AnnotateChat(frame, event, text, ...)
    local result = text:gsub("(" .. nativeItemLink .. ")%[AAF:(%x+)%]", function(link, _, value)
        local token = P.ChatToken(value)
        if token then return LocalChatLink(link, token) end
    end)
    if event == "CHAT_MSG_LOOT" or event == "CHAT_MSG_SYSTEM" then
        result = AnnotateLoot(frame, event, result, select(10, ...))
    end
    return false, result, ...
end

local chatRelay, relaySequence = false, 0
local contextCapture = false
local bagCapture, bagSequence, clickedBagButton = false, 0, nil
local bagShares, pendingMessages = {}, {}
local chatMetadata = "(|Hitem:[%d:%-]+):AAF:(%x+)(|h[^|]*|h|r)"
local chatTypes = {SAY=1,PARTY=2,RAID=3,GUILD=4,OFFICER=5,YELL=6,WHISPER=7,EMOTE=10,
    CHANNEL=17,RAID_LEADER=39,RAID_WARNING=40,BATTLEGROUND=44,BATTLEGROUND_LEADER=45,PARTY_LEADER=51}
local editBudgets = setmetatable({}, {__mode="k"})
local function MetadataBytes(text)
    return #text - #text:gsub(chatMetadata, "%1%3")
end

local function UpdateChatBudget(edit, extra)
    if not edit or not edit.GetMaxLetters or not edit.SetMaxLetters then return end
    local budget = editBudgets[edit]
    if not budget then
        budget = {letters=edit:GetMaxLetters(), bytes=edit.GetMaxBytes and edit:GetMaxBytes(),
            previous=edit:GetText() or ""}
        editBudgets[edit] = budget
        edit:HookScript("OnTextChanged", function(self) UpdateChatBudget(self) end)
    end
    if budget.updating then return end
    budget.updating = true
    local text = edit:GetText() or ""
    local native = text:gsub(chatMetadata, "%1%3")
    local letters = #native:gsub("[\128-\191]", "")
    if (budget.letters and budget.letters > 0 and letters > budget.letters) or
        (budget.bytes and budget.bytes > 0 and #native > budget.bytes) then
        -- Replacing selected affixed links also removes their overhead. Reject
        -- an insertion that only fit because of that now-removed allowance.
        text = budget.previous
        edit:SetText(text)
        if edit.SetCursorPosition and budget.cursor then edit:SetCursorPosition(budget.cursor) end
    else
        budget.previous = text
        budget.cursor = edit.GetCursorPosition and edit:GetCursorPosition()
    end
    local overhead = MetadataBytes(text) + (extra or 0)
    -- Raise only the raw limit occupied by our hidden hyperlink fields. The
    -- ordinary text/native-link allowance remains the edit box's own limit.
    if budget.letters and budget.letters > 0 then edit:SetMaxLetters(budget.letters + overhead) end
    if budget.bytes and budget.bytes > 0 then edit:SetMaxBytes(budget.bytes + overhead) end
    budget.updating = false
end

local function ChatTextWithToken(link, token)
    local edit = ChatEdit_GetActiveWindow()
    if edit and chatRelay then return LocalChatLink(link, token) end
    if edit and #edit:GetText() + #link + #token + 7 <= 255 then return LocalChatLink(link, token) end
    return link
end

-- Keep resolved signatures while their draft is open. The server also holds the latest
-- captures for a send in the same frame as the click, before BT can reach the editor.
local function CaptureShare(link, edit, kind, first, second)
    local entry = P.Entry(link)
    if not entry then return link end
    local live = edit and edit:GetText() or ""
    for marker, share in pairs(bagShares) do
        if edit and not share.mail and (not share.roll or share.ready) and share.edit == edit and not live:find(":AAF:" .. marker .. "|h", 1, true) then
            bagShares[marker] = nil
        end
    end
    bagSequence = bagSequence % 2147483647 + 1
    local marker = "B" .. bagSequence
    bagShares[marker] = {id=bagSequence, entry=entry, edit=edit}
    if kind == "B" then
        Send(table.concat({"BC", bagSequence, first, second, entry}, "\t"))
    else
        Send(table.concat({"CC", bagSequence, kind, first, second, entry}, "\t"))
    end
    return LocalChatLink(link, marker), marker
end

local function CaptureBagLink(link, bag, slot, edit)
    if not P.BagKey(bag, slot) or GetContainerItemLink(bag, slot) ~= link then return link end
    return (CaptureShare(link, edit, "B", bag, slot))
end

local auctionShare, auctionMenu
local function InsertAuctionChoice(request, row)
    if not request.edit:IsShown() or request.edit:GetText() ~= request.draft then return end
    local link = row.chatToken and LocalChatLink(request.link, row.chatToken) or request.link
    UpdateChatBudget(request.edit, MetadataBytes(link))
    request.edit:Insert(link)
    UpdateChatBudget(request.edit)
end
local function FinishAuctionShare(request)
    if #request.rows == 1 then return InsertAuctionChoice(request, request.rows[1]) end
    if #request.rows == 0 then
        DEFAULT_CHAT_FRAME:AddMessage("Arcana: This auction page changed. Select the listing again.")
        return
    end
    -- The 3.3.5a API hides auction IDs. Identical seller, link and prices can
    -- represent differently rolled copies after the client sorts the page.
    -- Offer only the signed choices from that exact set of visible listings.
    auctionMenu = auctionMenu or CreateFrame("Frame", "ArcanaAffixAuctionChoices", UIParent, "UIDropDownMenuTemplate")
    local menu = {{text="Choose the listed affix to share", isTitle=true, notCheckable=true}}
    for _, row in ipairs(request.rows) do
        menu[#menu+1] = {text=P.Describe(row.packed) or "No Arcana affix", notCheckable=true,
            func=function() InsertAuctionChoice(request, row) end}
    end
    EasyMenu(menu, auctionMenu, "cursor", 0, 0, "MENU")
end
local function ShareAuction(link, edit, kind, index)
    local _, _, count, _, _, _, minimum, _, buyout, bid, _, owner = GetAuctionItemInfo(kind, index)
    local identity = P.AuctionKey(link, count, minimum, buyout, bid, owner)
    local context = auctionContexts[kind]
    if not context or not identity then return end
    local row, ambiguous = P.AuctionRow(snapshots[context], identity)
    if row and not ambiguous then
        return row.chatToken and ChatTextWithToken(link, row.chatToken) or link
    end
    sequence = sequence + 1
    auctionShare = {id=sequence, entry=P.Entry(link), link=link, edit=edit, draft=edit:GetText(),
        context=context, epoch=auctionEpoch[context], rows={}}
    Send(table.concat({"AL",sequence,context,identity}, "\t"))
end
local function ContextLink(link, edit, kind, first, second)
    if kind == "R" then
        local row = rolls[first]
        if row then return P.Matches(row, link) and row.chatToken and ChatTextWithToken(link, row.chatToken) or link end
        -- Native START_LOOT_ROLL can arrive before the addon snapshot finishes.
        -- Keep this occurrence bound to its roll, including an immediate send.
        for _, id in ipairs(pendingRolls) do
            if id == first then
                bagSequence = bagSequence % 2147483647 + 1
                local marker = "D" .. bagSequence
                bagShares[marker] = {roll=id, entry=P.Entry(link), edit=edit, expires=GetTime()+5}
                return LocalChatLink(link, marker)
            end
        end
        return link
    end
    if kind == "A" then return ShareAuction(link, edit, first, second) end
    if kind == "S" then
        local rows = first == 6 and guildSlots or snapshots[first]
        local row = rows and rows[second]
        if P.Matches(row, link) then
            return row.chatToken and ChatTextWithToken(link, row.chatToken) or link
        end
    end
    if first == nil or second == nil then return link end
    return (CaptureShare(link, edit, kind, first, second))
end

-- Stock FrameXML evaluates Get*ItemLink and HandleModifiedItemClick on the
-- same source line. Bind only that invocation, even if another widget read
-- an identical hyperlink earlier in the frame. Leave getter results intact.
local selected, inserting
local sources = {
    GetLootSlotLink=function(slot) return "S", 0, slot end,
    GetLootRollItemLink=function(id) return "R", id, 0 end,
    GetInboxItemLink=function(mail, slot) return "S", 5, mail * 16 + (slot or 1) end,
    GetGuildBankItemLink=function(tab, slot) return "S", 6, tab * 100 + slot end,
    GetAuctionItemLink=function(kind, index) return "A", kind, index end,
    GetBuybackItemLink=function(slot) return "Y", slot, 0 end,
    GetTradePlayerItemLink=function(slot) return "T", 0, slot end,
    GetTradeTargetItemLink=function(slot) return "T", 1, slot end,
    GetInventoryItemLink=function(unit, slot)
        if UnitIsUnit(unit, "player") then return "E", slot, 0 end
        return "I", slot, UnitGUID(unit)
    end,
}
local function Caller()
    return debugstack(3, 1, 0):match("([^\n]+)")
end
if HandleModifiedItemClick and debugstack then
    for api, identify in pairs(sources) do
        local getter = _G[api]
        if getter then
            _G[api] = function(...)
                local link = getter(...)
                if contextCapture and link and IsModifiedClick("CHATLINK") and ChatEdit_GetActiveWindow() then
                    local kind, first, second = identify(...)
                    selected = {caller=Caller(), link=link, kind=kind, first=first, second=second}
                end
                return link
            end
        end
    end
    local modified = HandleModifiedItemClick
    local function Finish(previous, ...)
        inserting = previous
        return ...
    end
    HandleModifiedItemClick = function(link, ...)
        local choice, previous = selected, inserting
        selected = nil
        inserting = choice and choice.link == link and choice.caller == Caller() and choice or nil
        return Finish(previous, modified(link, ...))
    end
end

-- The compose window has no server-side attachment list until Send is
-- pressed. Capture the real bag slot while the item is picked up or attached.
local mailSlots, mailOccupied, cursorShare, pendingAttachment = {}, {}, nil, nil
local function MailOpen()
    return contextCapture and SendMailFrame and SendMailFrame:IsShown()
end
local function MailItem(index)
    if not GetSendMailItem then return end
    return (GetSendMailItem(index))
end
local function MailSource(bag, slot, inventory)
    local link
    if inventory then link = GetInventoryItemLink("player", slot) else link = GetContainerItemLink(bag, slot) end
    if not link then return end
    local _, marker = CaptureShare(link, nil, inventory and "E" or "B", inventory and slot or bag, inventory and 0 or slot)
    if marker then
        bagShares[marker].mail = true
        return {link=link, marker=marker, name=link:match("|h%[(.-)%]|h")}
    end
end
local function ReleaseMailSource(source)
    local share = source and bagShares[source.marker]
    if share then
        share.mail = nil
        if not share.edit then bagShares[source.marker] = nil end
    end
end
local function ClearMailSources()
    for _, source in pairs(mailSlots) do ReleaseMailSource(source) end
    ReleaseMailSource(cursorShare)
    if pendingAttachment then ReleaseMailSource(pendingAttachment.source) end
    mailSlots, mailOccupied, cursorShare, pendingAttachment = {}, {}, nil, nil
end
local function ObserveAttachments()
    local change = pendingAttachment
    if change and MailItem(change.index) == change.source.name then
        mailSlots[change.index], pendingAttachment = change.source, nil
    end
    for index, source in pairs(mailSlots) do
        if MailItem(index) ~= source.name then
            ReleaseMailSource(source)
            mailSlots[index] = nil
        end
    end
    for i=1, (ATTACHMENTS_MAX_SEND or 12) do mailOccupied[i] = MailItem(i) end
end
local function EmptyAttachment()
    for i=1, (ATTACHMENTS_MAX_SEND or 12) do if not mailOccupied[i] then return i end end
end
local function WatchAttachment(index, source)
    if pendingAttachment then ReleaseMailSource(pendingAttachment.source) end
    pendingAttachment = index and source and {index=index, source=source} or nil
end
local function ObservePickup(bag, slot, inventory)
    if not MailOpen() then return end
    ReleaseMailSource(cursorShare)
    cursorShare = nil
    local kind, _, link = GetCursorInfo()
    if kind ~= "item" then return end
    local source = MailSource(bag, slot, inventory)
    if source and source.link == link then cursorShare = source else ReleaseMailSource(source) end
end
if PickupContainerItem and GetCursorInfo then
    hooksecurefunc(_G, "PickupContainerItem", function(bag, slot) ObservePickup(bag, slot, false) end)
end
if PickupInventoryItem and GetCursorInfo then
    hooksecurefunc(_G, "PickupInventoryItem", function(slot) ObservePickup(nil, slot, true) end)
end
for _, api in ipairs({"ClearCursor", "PickupGuildBankItem", "PickupTradePlayerItem", "PickupMerchantItem"}) do
    if _G[api] then hooksecurefunc(_G, api, function()
        ReleaseMailSource(cursorShare)
        cursorShare = nil
    end) end
end
if UseContainerItem then
    hooksecurefunc(_G, "UseContainerItem", function(bag, slot)
        if not MailOpen() then return end
        local index = EmptyAttachment()
        WatchAttachment(index, index and MailSource(bag, slot))
        ObserveAttachments()
    end)
end
if ClickSendMailItemButton and GetCursorInfo then
    hooksecurefunc(_G, "ClickSendMailItemButton", function(index)
        if not MailOpen() then return end
        local target = index or EmptyAttachment()
        local old, incoming = mailSlots[target], cursorShare
        local kind, _, link = GetCursorInfo()
        if target then mailSlots[target] = nil end
        -- The native API cannot distinguish a rejected swap from a successful
        -- one when both occupied attachments have the same native hyperlink.
        if old and incoming and old.link == incoming.link and kind == "item" then
            ReleaseMailSource(old)
            ReleaseMailSource(incoming)
            old, incoming = nil, nil
        end
        WatchAttachment(target, incoming)
        cursorShare = kind == "item" and old and old.link == link and old or nil
        if old and old ~= cursorShare then ReleaseMailSource(old) end
        ObserveAttachments()
    end)
end
if SendMailAttachmentButton_OnClick then
    local click = SendMailAttachmentButton_OnClick
    SendMailAttachmentButton_OnClick = function(button, ...)
        local edit, index = ChatEdit_GetActiveWindow(), button:GetID()
        if MailOpen() and edit and IsModifiedClick("CHATLINK") then
            ObserveAttachments()
            local source = mailSlots[index]
            if source then
                local share = bagShares[source.marker]
                if share then
                    local link = source.link
                    if not share.ready then
                        share.edit = edit
                        link = LocalChatLink(link, source.marker)
                    elseif share.token then link = LocalChatLink(link, share.token) end
                    return ChatEdit_InsertLink(link)
                end
            end
            if MailItem(index) then
                DEFAULT_CHAT_FRAME:AddMessage("Arcana: Reattach this item from its bag to share its exact roll.")
                return
            end
        end
        return click(button, ...)
    end
end

local function RelayChat(text, chatType)
    local records, ordinal = {}, 0
    local native = text:gsub("|Hitem:[^|]+|h[^|]*|h|r", function(link)
        ordinal = ordinal + 1
        return (link:gsub(chatMetadata, function(base, value, caption)
            local token = P.ChatToken(value)
            local share = bagShares[value]
            if share and share.entry == P.Entry(base) then
                token = share.token
                if not share.ready then token = "@" .. share.id end
            end
            if token then records[#records+1] = ordinal .. ":" .. token end
            return base .. caption
        end))
    end)
    if #records > 0 and chatTypes[chatType] and #native <= 255 then
        relaySequence = relaySequence % 2147483647 + 1
        local payload = chatTypes[chatType] .. "\t" .. native .. "\t" .. table.concat(records, ",")
        local total = math.ceil(#payload / 100)
        for part=1,total do
            local hex = payload:sub((part-1)*100+1, part*100):gsub(".", function(c)
                return string.format("%02X", string.byte(c))
            end)
            Send(table.concat({"RLY",relaySequence,part,total,hex}, "\t"))
        end
    else
        Send("RLC")
    end
    return native
end

local function BindRoll(id, row)
    rolls[id] = row
    for _, share in pairs(bagShares) do
        if share.roll == id and not share.ready then
            share.ready = true
            share.failed = not row or row.entry ~= share.entry
            share.token = not share.failed and row.chatToken
        end
    end
end

local function PrepareRolls(text, bindings)
    local waiting, failed = false, false
    local result = text:gsub(chatMetadata, function(base, value, caption)
        local share = bindings[value] or bagShares[value]
        if share and share.roll then
            bindings[value] = share
            if share.failed or (not share.ready and GetTime() >= share.expires) then failed = true
            elseif not share.ready then waiting = true
            elseif share.token then return base .. ":AAF:" .. share.token .. caption
            else return base .. caption end
        end
    end)
    return result, waiting, failed
end

local function FlushMessages()
    while pendingMessages[1] do
        local message = pendingMessages[1]
        local text, waiting, failed = PrepareRolls(message.text, message.bindings)
        if waiting and not failed then return end
        table.remove(pendingMessages, 1)
        if failed then DEFAULT_CHAT_FRAME:AddMessage("Arcana: The loot roll expired before your message could be sent.")
        else SendChatMessage(text, unpack(message.args, 1, message.args.n)) end
    end
end

-- New servers relay verified snapshots after validating the original native
-- message. Older servers retain the negotiated legacy wire format.
if SendChatMessage then
    local sendChat = SendChatMessage
    SendChatMessage = function(text, ...)
        if type(text) == "string" then
            if chatRelay then
                if text:find(":AAF:D%d+|h") then
                    local bindings = {}
                    local prepared, waiting, failed = PrepareRolls(text, bindings)
                    if failed or (waiting and #pendingMessages >= 16) then
                        DEFAULT_CHAT_FRAME:AddMessage("Arcana: The selected roll is unavailable. Please link it again.")
                        return
                    end
                    if waiting then
                        pendingMessages[#pendingMessages+1] = {text=text, bindings=bindings, args={n=select("#",...), ...}}
                        return
                    end
                    text = prepared
                end
                text = RelayChat(text, (...) or "SAY")
            else
                local wire = text:gsub(chatMetadata, function(native, value, caption)
                    local token = P.ChatToken(value)
                    return native .. caption .. (token and ("[AAF:" .. token .. "]") or "")
                end)
                if #wire > 255 then wire = text:gsub(chatMetadata, "%1%3") end
                text = wire
            end
        end
        return sendChat(text, ...)
    end
end

-- The stock bag frame and Bagnon's live slots both use this handler. Bind only the
-- insertion made inside the click, including when GameTooltip is rebuilding.
if ContainerFrameItemButton_OnModifiedClick then
    local modifiedClick = ContainerFrameItemButton_OnModifiedClick
    local function FinishClick(previous, ...)
        clickedBagButton = previous
        return ...
    end
    ContainerFrameItemButton_OnModifiedClick = function(button, ...)
        local previous = clickedBagButton
        clickedBagButton = IsModifiedClick("CHATLINK") and button or nil
        return FinishClick(previous, modifiedClick(button, ...))
    end
end

if ChatEdit_InsertLink and ChatEdit_GetActiveWindow and GetMouseFocus then
    local insertLink = ChatEdit_InsertLink
    local function FinishInsert(edit, ...)
        UpdateChatBudget(edit)
        return ...
    end
    ChatEdit_InsertLink = function(link, ...)
        local tooltip = GameTooltip
        local edit = ChatEdit_GetActiveWindow()
        local view = tooltip.arcanaAffixView or CurrentBagView(tooltip) or tooltip.arcanaAffixSnapshot
        if clickedBagButton and bagCapture and edit then
            link = CaptureBagLink(link, clickedBagButton:GetParent():GetID(), clickedBagButton:GetID(), edit)
        elseif contextCapture and inserting and edit and inserting.link == link then
            link = ContextLink(link, edit, inserting.kind, inserting.first, inserting.second)
        elseif view and view.row and view.row.chatToken and view.link == link and tooltip:IsShown() and
            view.owner == GetMouseFocus() and tooltip:GetOwner() == view.owner and CurrentLink(tooltip) == link then
            link = ChatTextWithToken(link, view.row.chatToken)
        elseif contextCapture and edit and view and view.link == link and tooltip:IsShown() and
            view.owner == GetMouseFocus() and tooltip:GetOwner() == view.owner and CurrentLink(tooltip) == link then
            if view.auction then link = ContextLink(link, edit, "A", view.kind, view.index)
            elseif view.context == 1 then link = ContextLink(link, edit, "R", view.index, 0)
            elseif type(view.context) == "number" then link = ContextLink(link, edit, "S", view.context, view.index)
            elseif view.first then link = ContextLink(link, edit, view.context, view.first, view.second or 0) end
        end
        if not link then return true end
        if chatRelay and edit then
            UpdateChatBudget(edit, MetadataBytes(link))
            return FinishInsert(edit, insertLink(link, ...))
        end
        return insertLink(link, ...)
    end
end

if ChatFrame_AddMessageEventFilter and SetItemRef and ItemRefTooltip then
    for _, channel in ipairs({"SYSTEM", "LOOT", "SAY", "YELL", "EMOTE", "TEXT_EMOTE", "WHISPER", "WHISPER_INFORM", "PARTY",
        "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "BATTLEGROUND", "BATTLEGROUND_LEADER",
        "GUILD", "OFFICER", "CHANNEL"}) do
        ChatFrame_AddMessageEventFilter("CHAT_MSG_" .. channel, AnnotateChat)
    end
    local setItemRef = SetItemRef
    SetItemRef = function(link, text, button, chatFrame)
        local native, value = link:match("^(item:[%d:%-]+):AAF:(%x+)$")
        local token = P.ChatToken(value)
        if not token then return setItemRef(link, text, button, chatFrame) end
        local normalText = text:gsub(":AAF:%x+|h", "|h", 1)
        if IsModifiedClick("CHATLINK") and ChatEdit_GetActiveWindow() then
            return ChatEdit_InsertLink(ChatTextWithToken(normalText, token))
        end
        if IsModifiedClick() then return setItemRef(native, normalText, button, chatFrame) end
        openingChatItem = true
        chatItemView = nil
        setItemRef(native, normalText, button, chatFrame)
        openingChatItem = false
        local entry = P.Entry(native)
        if entry and ItemRefTooltip:IsShown() then
            sequence = sequence+1
            chatItemView = { entry=entry, id=sequence }
            Send(table.concat({"L", sequence, entry, token}, "\t"))
        end
    end
    ItemRefTooltip:HookScript("OnHide", function(self)
        chatItemView = nil
        RemoveLine(self)
    end)
    ItemRefTooltip:HookScript("OnTooltipCleared", function(self)
        self.arcanaAffixLine = nil
    end)
    ItemRefTooltip:HookScript("OnTooltipSetItem", function() refreshChatItem = true end)
    hooksecurefunc(ItemRefTooltip, "SetHyperlink", function(self)
        if not openingChatItem then
            chatItemView = nil
            RemoveLine(self)
        end
    end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN", "CHAT_MSG_ADDON", "BAG_UPDATE", "PLAYER_EQUIPMENT_CHANGED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ZONE_CHANGED_NEW_AREA", "LOOT_OPENED", "LOOT_CLOSED",
    "LOOT_SLOT_CLEARED", "LOOT_SLOT_CHANGED", "START_LOOT_ROLL", "CANCEL_LOOT_ROLL", "AUCTION_ITEM_LIST_UPDATE",
    "AUCTION_OWNED_LIST_UPDATE", "AUCTION_BIDDER_LIST_UPDATE", "AUCTION_HOUSE_CLOSED", "MAIL_INBOX_UPDATE",
    "MAIL_CLOSED", "MAIL_SEND_INFO_UPDATE", "GUILDBANKFRAME_CLOSED", "PLAYER_DEAD", "PLAYER_ALIVE", "UNIT_INVENTORY_CHANGED", "PLAYER_LEVEL_UP",
    "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED", "BANKFRAME_CLOSED", "ADDON_LOADED",
    "MERCHANT_SHOW", "MERCHANT_UPDATE", "MERCHANT_CLOSED", "TRADE_SHOW", "TRADE_CLOSED",
    "TRADE_PLAYER_ITEM_CHANGED", "TRADE_TARGET_ITEM_CHANGED", "PLAYER_ENTERING_WORLD", "GET_ITEM_INFO_RECEIVED"}) do events:RegisterEvent(event) end
local invalidations = {
    BAG_UPDATE={"B", "E", "Y"}, PLAYER_EQUIPMENT_CHANGED={"E", "B"},
    PLAYERBANKSLOTS_CHANGED={"B", "E"}, PLAYERBANKBAGSLOTS_CHANGED={"B", "E"},
    BANKFRAME_CLOSED={"B", "E"}, MERCHANT_SHOW={"Y"}, MERCHANT_UPDATE={"Y", "B", "E"}, MERCHANT_CLOSED={"Y"},
    TRADE_SHOW={"T"}, TRADE_CLOSED={"T"}, TRADE_PLAYER_ITEM_CHANGED={"T"},
    TRADE_TARGET_ITEM_CHANGED={"T"}, PLAYER_ENTERING_WORLD={"B", "E", "Y", "T", "I"},
    PLAYER_LEVEL_UP={"B", "E", "Y", "T", "I"},
}
local contextEvents = { LOOT_OPENED=0, AUCTION_ITEM_LIST_UPDATE=2, AUCTION_OWNED_LIST_UPDATE=3,
    AUCTION_BIDDER_LIST_UPDATE=4, MAIL_INBOX_UPDATE=5 }
events:SetScript("OnEvent", function(self, event, ...)
    if event == "BANKFRAME_CLOSED" then
        local view = GameTooltip.arcanaAffixBag
        if view and (view.first == BANK_CONTAINER or view.first > NUM_BAG_SLOTS) then ClearBagView(GameTooltip) end
    end
    for _, context in ipairs(invalidations[event] or {}) do Invalidate(context) end
    if event == "UNIT_INVENTORY_CHANGED" then
        local unit = ...
        local guid = unit and UnitGUID(unit)
        local view = GameTooltip.arcanaAffixCache
        if guid and ((inspection and guid == inspection.guid) or
            (view and view.context == "I" and guid == view.second)) then Invalidate("I") end
        if unit and UnitIsUnit(unit, "player") then Invalidate("E"); Invalidate("B") end
    end
    if event == "ADDON_LOADED" then
        if (...) == "Blizzard_InspectUI" then HookInspection() end
    elseif event == "PLAYER_LOGIN" then
        chatRelay, bagCapture, contextCapture = false, false, false
        guildSlots = {}
        if type(RegisterAddonMessagePrefix) == "function" then RegisterAddonMessagePrefix("AAF") end
        Send("LINKS")
        Send("LINKS\t2")
        Sync()
    elseif event == "CHAT_MSG_ADDON" then
        local prefix, message, channel, sender = ...
        if prefix ~= "AAF" or channel ~= "WHISPER" or sender ~= UnitName("player") then return end
        local f, completedContext = P.Receive(state, message)
        if f[1] == "RELAY" then
            chatRelay = f[2] == "1"
            bagCapture = chatRelay and f[3] == "BAG"
            contextCapture = bagCapture and f[4] == "2"
        elseif (f[1] == "AO" or f[1] == "AE") and auctionShare and auctionShare.id == P.UInt(f[2]) then
            local request = auctionShare
            if f[1] == "AE" then
                auctionShare = nil
                if request.epoch == auctionEpoch[request.context] then FinishAuctionShare(request) end
            else
                local row = P.Row(f, 3)
                if row and row.entry == request.entry and (row.packed == 0 or row.chatToken) then
                    request.rows[#request.rows+1] = row
                end
            end
        elseif f[1] == "BT" then
            local share = bagShares["B" .. (f[2] or "")]
            if share and share.entry == P.UInt(f[3]) then
                share.ready, share.token = true, P.ChatToken(f[4])
            end
        elseif f[1] == "LN" or f[1] == "CN" or f[1] == "PN" or f[1] == "QN" or f[1] == "RN" then
            ReadLootNotice(f)
        elseif f[1] == "LV" then
            local view = chatItemView
            if view and view.id == P.UInt(f[2]) and view.entry == P.UInt(f[3]) then
                view.packed = P.UInt(f[4])
                refreshChatItem = true
            end
        elseif f[1] == "AV" then
            local id, status = P.UInt(f[2]), P.UInt(f[3])
            local request = id and auctionPending[id]
            if request then
                auctionPending[id], auctionRequestKeys[request.key] = nil, nil
                if request.epoch == auctionEpoch[request.context] and status and status <= 2 then
                    local result = {}
                    if status == 1 then
                        local row = P.Row(f, 4)
                        if not row or row.entry ~= request.entry then return end
                        result.row = row
                    elseif status == 2 then
                        result.ambiguous = true
                    else
                        result.missing = true
                    end
                    auctionResolved[request.context][request.identity] = result
                    local tooltip, view = GameTooltip, GameTooltip.arcanaAffixSnapshot
                    if view and view.auction and view.context == request.context and
                        view.epoch == request.epoch and view.identity == request.identity and
                        tooltip:IsShown() and CurrentLink(tooltip) == view.link then
                        RefreshSnapshotTooltip(tooltip, view)
                    end
                end
            end
        elseif f[1] == "SYNC" then
            Invalidate("E")
            bagSyncEpoch, bagsFresh = epochs.B, false
        elseif f[1] == "DONE" then
            equipmentFresh, bagsFresh, ready = true, bagSyncEpoch == epochs.B, true
            bagSyncEpoch = nil
            frame:SetAffixSlots(state.slots); RefreshControls(); RefreshTooltip()
        elseif f[1] == "RESULT" then
            paying = false
            Invalidate("E"); Invalidate("B")
            DEFAULT_CHAT_FRAME:AddMessage("|cff99ccffArcana:|r " .. (f[2] or "Recalibration response received."))
            RefreshControls()
        elseif f[1] == "V" then
            local id = P.UInt(f[2])
            local request = id and pending[id]
            local row = P.Row(f, 3)
            if request then
                pending[id], request.request = nil, nil
                local tooltip = request.tooltip
                local current = request.inspection and CurrentInspectionView(request) or
                    (not request.inspection and tooltip.arcanaAffixCache == request)
                if request.expires >= GetTime() and current and row then
                    if row.entry == request.entry then
                        request.row, request.validUntil, request.retryAt = row, GetTime() + 1, nil
                        request.keepUntil = GetTime() + 30
                    else
                        -- Empty/rejected resolution must not retain an old inspection
                        -- bonus or hammer the server on every native tooltip update.
                        request.row, request.retryAt = nil, GetTime() + 1
                    end
                    if tooltip.arcanaAffixView == request and tooltip:IsShown() and
                        (request.context ~= "Y" or CurrentBuybackView(tooltip)) and
                        CurrentLink(tooltip) == request.link then AddLine(tooltip, request.row) end
                end
            end
        end
        if completedContext == 1 and #pendingRolls > 0 then
            local id = table.remove(pendingRolls, 1)
            local rows = P.Take(state, 1)
            if id then BindRoll(id, rows[0]) end
        elseif completedContext == 6 then
            local rows = P.Take(state, 6)
            for index in pairs(rows) do
                if index % 100 == 0 then
                    for slot in pairs(guildSlots) do
                        if math.floor(slot / 100) == index / 100 then guildSlots[slot] = nil end
                    end
                end
            end
            for index, row in pairs(rows) do guildSlots[index] = row.entry ~= 0 and row or nil end
            local view = GameTooltip.arcanaAffixSnapshot
            if view and view.context == 6 and SameTooltipOwner(GameTooltip, view) and GameTooltip:IsShown() then
                SnapshotTooltip(GameTooltip, 6, view.index)
            end
        elseif completedContext ~= nil and snapshotWaiting[completedContext] then
            PublishSnapshot(completedContext)
        end
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if CurrentBagView(GameTooltip) then refreshTooltip = true end
        local binding = GameTooltip.arcanaAffixBuyback
        if binding and binding.epoch == epochs.Y and GameTooltip:GetOwner() == binding.owner and
            GameTooltip:IsShown() and GetBuybackItemLink(binding.slot) then
            if not CurrentLink(GameTooltip) then GameTooltip:SetBuybackItem(binding.slot) end
            refreshTooltip = true
        end
    elseif contextEvents[event] ~= nil then
        local context = contextEvents[event]
        if context == 0 then
            lootOpen, lootEpoch = true, lootEpoch + 1
            ClearLootView(GameTooltip)
        end
        if context >= 2 and context <= 4 then ClearAuctionContext(context) end
        PublishSnapshot(context)
    elseif event == "START_LOOT_ROLL" then
        local roll = ...
        local rows, available = P.Take(state, 1)
        if available then BindRoll(roll, rows[0])
        elseif #pendingRolls < 64 then pendingRolls[#pendingRolls+1] = roll end
    elseif event == "CANCEL_LOOT_ROLL" then
        local id = ...
        BindRoll(id, nil)
        for i, pending in ipairs(pendingRolls) do if pending == id then pendingRolls[i] = false end end
    elseif event == "LOOT_CLOSED" then
        lootOpen, lootEpoch, refreshLootTooltip = false, lootEpoch + 1, false
        ClearLootView(GameTooltip)
        snapshots[0], snapshotWaiting[0] = nil, nil
        P.ClearContext(state, 0)
    elseif event == "LOOT_SLOT_CLEARED" then
        local slot = ...
        if snapshots[0] then snapshots[0][slot] = nil end
        local view = GameTooltip.arcanaAffixLoot
        if view and view.epoch == lootEpoch and view.index == slot then
            ClearLootView(GameTooltip)
            RemoveLine(GameTooltip)
        end
    elseif event == "LOOT_SLOT_CHANGED" then
        local view = GameTooltip.arcanaAffixLoot
        if view and view.epoch == lootEpoch and view.index == (...) then refreshLootTooltip = true end
    elseif event == "GUILDBANKFRAME_CLOSED" then guildSlots = {}
    elseif event == "MAIL_SEND_INFO_UPDATE" then ObserveAttachments()
    elseif event == "MAIL_CLOSED" then
        ClearMailSources()
        snapshots[5], snapshotWaiting[5] = nil, nil
        P.ClearContext(state, 5)
    elseif event == "AUCTION_HOUSE_CLOSED" then
        for context = 2, 4 do
            snapshots[context], snapshotWaiting[context] = nil, nil
            ClearAuctionContext(context)
            P.ClearContext(state, context)
        end
    else
        refreshAt = GetTime() + 0.2
        RefreshControls()
    end
end)
events:SetScript("OnUpdate", function()
    local now = GetTime()
    if pendingMessages[1] then FlushMessages() end
    PreloadInspection(now)
    local tooltip = GameTooltip
    local hidden = tooltip.arcanaAffixHiddenView
    if hidden then
        tooltip.arcanaAffixHiddenView = nil
        if tooltip.arcanaAffixCache == hidden then
            DetachRequest(hidden)
            tooltip.arcanaAffixCache = nil
        end
    end
    if refreshAt and now >= refreshAt then refreshAt = nil; Sync() end
    for id, request in pairs(pending) do
        if request.expires < now then
            pending[id], request.request = nil, nil
            refreshTooltip = true
        end
    end
    if refreshTooltip then refreshTooltip = false; RefreshTooltip() end
    if refreshLootTooltip then refreshLootTooltip = false; RestoreLootTooltip(GameTooltip) end
    if refreshChatItem then
        refreshChatItem = false
        local view = chatItemView
        if view and ItemRefTooltip:IsShown() and view.entry == P.Entry(CurrentLink(ItemRefTooltip)) then
            AddLine(ItemRefTooltip, view)
        end
    end
end)

function frame:RefreshAffixes() Sync() end
