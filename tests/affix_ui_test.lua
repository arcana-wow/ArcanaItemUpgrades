-- WoW 3.3.5 API model. Native Set* calls really clear/rebuild the tooltip;
-- HookScript chains handlers, and both font-string columns retain their state.
local frames, named, sent, now, popup = {}, {}, {}, 1, nil
local methods = {}
function methods:SetScript(event, fn) self.scripts[event] = fn end
function methods:HookScript(event, fn)
    local previous = self.scripts[event]
    self.scripts[event] = function(...) if previous then previous(...) end; fn(...) end
end
function methods:Enable() self.enabled = true end
function methods:Disable() self.enabled = false end
function methods:IsShown() return self.shown ~= false end
function methods:Show() self.shown = true end
function methods:Hide()
    self.shown = false
    if self.scripts.OnHide then self.scripts.OnHide(self) end
end
-- Native inspection calls SetOwner again on every hovered-slot update.
-- SetOwner hides the tooltip before SetInventoryItem repopulates it.
function methods:SetOwner(owner)
    self:Hide()
    self.owner=owner
end
function methods:GetItem() return "Test", self.link end
function methods:GetOwner() return self.owner end
function methods:GetName() return self.name end
function methods:NumLines() return self.count or 0 end
function methods:SetText(text) self.text = text end
function methods:SetPoint(...) self.point={...} end
function methods:GetText() return self.text end
function methods:SetTextColor(...) self.color = {...} end
function methods:GetTextColor() return unpack(self.color or {1,1,1}) end
function methods:CreateFontString() return CreateFrame("Font") end
function methods:AddLine(text, ...)
    self.count = self:NumLines() + 1
    local left = _G[self.name .. "TextLeft" .. self.count] or CreateFrame("Font")
    local right = _G[self.name .. "TextRight" .. self.count] or CreateFrame("Font")
    left.name, right.name = self.name .. "TextLeft" .. self.count, self.name .. "TextRight" .. self.count
    _G[self.name .. "TextLeft" .. self.count], _G[self.name .. "TextRight" .. self.count] = left, right
    left:SetText(text); left:SetTextColor(...); left:Show()
    right:SetText(nil); right:Hide()
end
function CreateFrame(kind, name)
    local frame=setmetatable({name=name, scripts={}}, {__index=function(_, key)
        return rawget(methods,key) or (string.match(key,"^[A-Z]") and function() end)
    end})
    frames[#frames+1]=frame; if name then named[name]=frame end; return frame
end
function hooksecurefunc(object, method, hook)
    local original=object[method]
    object[method]=function(...) local result=original(...); hook(...); return result end
end
ArcanaItemUpgradesFrame=CreateFrame("Frame")
local host=ArcanaItemUpgradesFrame
host.selected=10
function host:GetSelectedEquipmentSlot() return self.selected end
function host:SetAffixSlots(slots) self.slots=slots end
GameTooltip=CreateFrame("Tooltip", "GameTooltip")
local tooltip=GameTooltip
ItemRefTooltip=CreateFrame("Tooltip", "ItemRefTooltip")
local itemRef = ItemRefTooltip
local chatLink, editText, mouseFocus, modifiedClick, wireChat, activeEdit
local chatEdit = { GetText=function() return editText end }
local chatFilters = {}
format = string.format
LOOT_ITEM_SELF, LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %s.", "You receive loot: %sx%d."
LOOT_ITEM, LOOT_ITEM_MULTIPLE = "%s receives loot: %s.", "%s receives loot: %sx%d."
function ChatFrame_AddMessageEventFilter(event, filter) chatFilters[event]=filter end
function ChatEdit_GetActiveWindow() return activeEdit or (editText and chatEdit) end
function ChatEdit_InsertLink(link)
    chatLink=link
    local edit = ChatEdit_GetActiveWindow()
    if edit and edit.Insert then edit:Insert(" "..link) end
    return true
end
function ContainerFrameItemButton_OnModifiedClick(button)
    return ChatEdit_InsertLink(GetContainerItemLink(button:GetParent():GetID(),button:GetID()))
end
function GetMouseFocus() return mouseFocus end
function IsModifiedClick(kind) return modifiedClick and (not kind or kind=="CHATLINK") end
function SendChatMessage(...) wireChat={...};return "sent" end
function SetItemRef(link, text) itemRef:SetHyperlink(link) end
StaticPopupDialogs={}; ACCEPT="Accept"; CANCEL="Cancel"
DURABILITY_TEMPLATE="Durability %d / %d"; ITEM_MIN_LEVEL="Requires Level %d"
ITEM_SPELL_TRIGGER_ONEQUIP="Equip:"; ITEM_SET_NAME="%s (%d/%d)"
EMPTY_SOCKET_RED="Red Socket"; ITEM_SOCKET_BONUS="Socket Bonus: %s"
DEFAULT_CHAT_FRAME={AddMessage=function() end}
function SendAddonMessage(prefix, message, channel, who) sent[#sent+1]=message end
function UnitName() return "Tester" end
function GetTime() return now end
local inside, dead, combat, tokens=false,false,false,1
local instanceType = "none"
function IsInInstance() return inside, instanceType end
function UnitIsDeadOrGhost() return dead end
function UnitAffectingCombat() return combat end
function GetItemCount() return tokens end
function GetItemInfo(link)
    if not link then return nil end
    return "Test", link, 3, 24, 18, "Armor", "Cloth", 1, "INVTYPE_FEET"
end
function UnitIsUnit(a,b) return a==b end
local targetGuid="0x0000000000000001"
function UnitGUID(unit) return unit=="target" and targetGuid or "0x0000000000000001" end
local ring="|Hitem:45809:0:0:0:0:0:0:0:80|h[Ring]|h"
local relic="|Hitem:40711:0:0:0:0:0:0:0:80|h[Relic]|h"
local boots="|Hitem:10411:1:0:0:0:0:0:0:24|h[Footpads of the Fang]|h"
local links={[11]=ring, [18]=relic, [8]=boots}
BANK_CONTAINER, NUM_BANKGENERIC_SLOTS, NUM_BAG_SLOTS = -1, 28, 4
function BankButtonIDToInvSlotID(button) return 39 + button end
function GetInventoryItemLink(unit, slot) return links[slot] end
function StaticPopup_Show(kind, a,b,data) popup={kind=kind,data=data,text=string.format(StaticPopupDialogs[kind].text,a,b)} end
local layoutColors
local layout={"Footpads of the Fang", "Soulbound", "Feet", "62 Armor", "+6 Agility", "+6 Stamina",
    "+5 Stamina", "Durability 44 / 45", "Requires Level 18", "", "Embrace of the Viper (3/5)",
    "Set: Increases nature spell power by\n7.", "Arcana Upgrade: 0/5", "GearScore: 17", "Vendor"}
local function clear(target)
    for i=1,target:NumLines() do
        _G[target.name.."TextLeft"..i]:SetText(nil)
        _G[target.name.."TextRight"..i]:SetText(nil)
    end
    target.count=0
    if target.scripts.OnTooltipCleared then target.scripts.OnTooltipCleared(target) end
end
local function rebuild(link, target)
    target = target or tooltip
    clear(target); target.link=link; target:Show()
    for i,text in ipairs(layout) do
        local color = layoutColors and layoutColors[i] or (i==7 and {0,1,0} or {1,1,1})
        target:AddLine(text, unpack(color))
    end
    if #layout==15 then
        local third, last = _G[target.name.."TextRight3"], _G[target.name.."TextRight15"]
        third:SetText("Leather"); third:Show()
        last:SetText("9 silver 45 copper"); last:Show()
    end
    if target.scripts.OnTooltipSetItem then target.scripts.OnTooltipSetItem(target) end
end
function itemRef:SetHyperlink(link) rebuild(link, self) end
function tooltip:SetInventoryItem(unit, slot) rebuild(GetInventoryItemLink(unit,slot)) end
local bagLink=boots
function GetContainerItemLink() return bagLink end
function tooltip:SetHyperlink(link) rebuild(link) end
function tooltip:SetText(text) rebuild(nil) end
function tooltip:SetBagItem(bag,slot) rebuild(bagLink) end
for _, method in ipairs({"SetTradePlayerItem","SetTradeTargetItem","SetBuybackItem",
    "SetLootRollItem","SetInboxItem"}) do
    tooltip[method]=function(self) rebuild(bagLink) end
end
local coldBuyback = false
function GetBuybackItemLink() if not coldBuyback then return bagLink end end
function tooltip:SetBuybackItem() rebuild(GetBuybackItemLink()) end
local lootLink, lootOwner=boots,CreateFrame("Button","TestLootButton")
function tooltip:SetLootItem(slot) self.owner=lootOwner; rebuild(lootLink) end
local auction={link=boots,count=1,minimum=100,buyout=200,bid=0,owner="Seller"}
function GetAuctionItemLink(kind,index) return auction.link end
function GetAuctionItemInfo(kind,index)
    return "Footpads of the Fang", "Texture", auction.count, 3, true, 18,
        auction.minimum, 5, auction.buyout, auction.bid, false, auction.owner, 0
end
function tooltip:SetAuctionItem(kind,index) rebuild(GetAuctionItemLink(kind,index)) end

local auctionChoices, composeItems, cursorLink = nil, {}, nil
function EasyMenu(rows) auctionChoices = rows end
function GetLootSlotLink() return bagLink end
function GetLootRollItemLink() return bagLink end
function GetGuildBankItemLink() return bagLink end
function GetInboxItemLink() return bagLink end
function GetTradePlayerItemLink() return bagLink end
function GetTradeTargetItemLink() return bagLink end
function HandleModifiedItemClick(link) return ChatEdit_InsertLink(link) end
function debugstack(level)
    local call = debug.getinfo(level + 1, "Sl")
    return call and (call.short_src..":"..call.currentline) or ""
end
SendMailFrame = {visible=false, IsShown=function(self) return self.visible end}
function GetSendMailItem(i) return composeItems[i] and composeItems[i]:match("|h%[(.-)%]|h") end
function PickupContainerItem(bag, slot) cursorLink = GetContainerItemLink(bag,slot) end
function GetCursorInfo() if cursorLink then return "item", ArcanaAffixProtocol.Entry(cursorLink), cursorLink end end
function ClickSendMailItemButton(i) composeItems[i], cursorLink = cursorLink, composeItems[i] end
function SendMailAttachmentButton_OnClick(button) ClickSendMailItemButton(button:GetID()) end
function UseContainerItem(bag,slot)
    for index=1,12 do if not composeItems[index] then composeItems[index]=GetContainerItemLink(bag,slot);return end end
end

dofile("AffixProtocol.lua")
dofile("ArcanaItemAffixes.lua")
local events=frames[#frames]
local function event(name,...) events.scripts.OnEvent(events,name,...) end
local function receive(text) event("CHAT_MSG_ADDON","AAF",text,"WHISPER","Tester") end
local function tick(delta) now=now+(delta or 0); events.scripts.OnUpdate(events) end
local checks=0
local function check(value,label) checks=checks+1; assert(value,label) end
local function pack(stat, amount, level, version)
    return (version or 1)*524288+level*4096+amount*64+stat
end
local packed=pack(4,20,80)
local strength, stamina=pack(4,2,18), pack(7,4,18)
local strengthV2, staminaV2=pack(4,2,18,2), pack(7,3,18,2)
local function sync(bootBonus, revision)
    receive("SYNC"); receive("E\t10\t45809\t123\t"..packed.."\t1")
    receive("E\t17\t40711\t124\t"..packed.."\t1")
    receive("E\t7\t10411\t125\t"..(bootBonus or strength).."\t"..(revision or 1))
    receive("B\t0\t1\t10411\t201\t"..stamina.."\t1")
    receive("DONE")
end
local function latestRequest()
    return tonumber(string.match(sent[#sent],"^Q\t(%d+)"))
end
local function latestAuctionRequest()
    return tonumber(string.match(sent[#sent],"^A\t(%d+)\t[234]\t"))
end
local function reply(id,entry,guid,bonus,revision)
    assert(id, "expected a tooltip request")
    receive(table.concat({"V",id,entry,guid,bonus,revision or 1},"\t"))
end
local function rendered(text, target)
    target = target or tooltip
    local found=0
    for i=1,target:NumLines() do
        local line=_G[target.name.."TextLeft"..i]:GetText() or ""
        if line:find("|cff00ff00"..text.."|r",1,true) then found=found+1 end
    end
    return found
end
sync()
local button=named.ArcanaItemRecalibrateButton
check(button.enabled,"eligible selected ring enables recalibration")
check(button.text=="Recalibrate Item","action uses the requested label")
check(button.point[1]=="TOP" and button.point[3]=="BOTTOM" and button.point[4]==0,"recalibration is centered beneath its counter")
check(host.AffixControls[2].text=="Recalibration sigils: 1","detail shows only payment count, without repeating the Arcana bonus")
check(host.slots[17].entry==40711,"relic reaches complete equipment selector")
button.scripts.OnClick()
check(popup and popup.data.guid==123,"confirmation captures exact GUID")
host.selected=17
StaticPopupDialogs.ARCANA_AFFIX_CONFIRM.OnAccept({},popup.data)
check(sent[#sent]=="R\t10\t123\t1","selection change cannot redirect confirmed payment")
check(not button.enabled,"pending payment disables repeated clicks")
local paid=#sent
StaticPopupDialogs.ARCANA_AFFIX_CONFIRM.OnAccept({},popup.data)
check(#sent==paid,"duplicate confirmation sends no second request")
receive("RESULT\tDone"); sync()
check(button.enabled,"acknowledgement releases payment lock")
for _,kind in ipairs({"party","raid","pvp","arena","unknown"}) do
    inside=true;instanceType=kind;host:UpdateDisplay()
    check(button.enabled==(kind=="party" or kind=="raid"),kind.." location policy")
end
instanceType="none"
inside=false; combat=true; host:UpdateDisplay(); check(not button.enabled,"combat blocks remote use")
combat=false; dead=true; host:UpdateDisplay(); check(not button.enabled,"dead blocks remote use")
dead=false; tokens=0; host:UpdateDisplay(); check(not button.enabled,"missing token blocks payment")
tokens=1

local before=#sent
tooltip:SetInventoryItem("player",8)
check(rendered("+2 Strength")==1,"synchronized equipment renders without a network round trip")
check(#sent==before,"equipment snapshot avoids redundant tooltip requests")
check(GameTooltipTextLeft7:GetText()=="|cff00ff00+2 Strength|r\n+5 Stamina","green bonus immediately precedes native enchant")
check(GameTooltipTextLeft8:GetText()=="Durability 44 / 45","durability remains below bonus")
check(GameTooltipTextRight3:GetText()=="Leather" and GameTooltipTextRight3:IsShown(),"native right-hand type preserved")
check(GameTooltipTextRight15:GetText()=="9 silver 45 copper" and GameTooltipTextRight15:IsShown(),"third-party right-hand price preserved")
check(GameTooltipTextLeft12:GetText()==layout[12],"wrapped set effect preserved")
check(tooltip:NumLines()==15,"native font strings are not reordered")
for i=1,30 do
    tooltip:SetInventoryItem("player",8)
    check(rendered("+2 Strength")==1,"bonus survives native rebuild "..i)
end
check(#sent==before,"thirty unchanged rebuilds send no additional requests")

-- Authoritative bag sync prevents the first-hover resize on existing items.
before=#sent
tooltip:SetBagItem(0,1)
check(rendered("+4 Stamina")==1,"synchronized bag bonus renders on first hover")
check(#sent==before,"synchronized bag bonus needs no hover round trip")
tooltip:SetBagItem(0,2)
check(rendered("+4 Stamina")==0,"synchronized empty bag slot has no borrowed bonus")
check(#sent==before+1,"missing snapshot row resolves the current bag instance explicitly")
reply(latestRequest(),10411,202,0)
check(not tooltip.arcanaAffixLine,"confirmed absence removes the reserved line")
event("BAG_UPDATE",0)
check(rendered("+4 Stamina")==0,"bag mutation removes the synchronized value")

-- Unknown/new bag instances reserve stable space and resolve once, including
-- duplicate native item links.
tooltip:SetBagItem(0,1)
local id=latestRequest()
check(rendered("+2 Strength")==0,"bag copy does not inherit equipped copy's bonus")
check(GameTooltipTextLeft7:GetText()=="|c00000000 |r\n+5 Stamina",
    "new bag item reserves one stable bonus row")
before=#sent
for i=1,10 do
    tooltip:SetBagItem(0,1)
    check(GameTooltipTextLeft7:GetText()=="|c00000000 |r\n+5 Stamina",
        "in-flight bag rebuild retains reserved row "..i)
end
check(#sent==before,"in-flight bag request is deduplicated across clears")
reply(id,10411,201,stamina)
check(rendered("+4 Stamina")==1,"bag reply renders its own instance")
for i=1,30 do tooltip:SetBagItem(0,1); check(rendered("+4 Stamina")==1,"bag bonus survives rebuild "..i) end
check(#sent==before,"resolved bag does not poll on every rebuild")
reply(id,10411,201,stamina)
check(rendered("+4 Stamina")==1,"duplicate reply cannot duplicate the line")
tooltip:SetBagItem(0,2)
local second=latestRequest()
check(second~=id and rendered("+4 Stamina")==0,"another identical bag item requires its own reply")
reply(id,10411,201,stamina)
check(rendered("+4 Stamina")==0,"old slot reply cannot annotate an identical item")
reply(second,10411,202,strength)
check(rendered("+2 Strength")==1,"second copy gets distinct bonus")

-- Inventory mutation invalidates both cached data and outstanding replies.
event("BAG_UPDATE",0)
check(rendered("+2 Strength")==0,"bag mutation removes stale bonus immediately")
tooltip:SetBagItem(0,2); id=latestRequest()
event("BAG_UPDATE",0)
reply(id,10411,202,strength)
check(rendered("+2 Strength")==0,"pre-move reply rejected even with identical entry and link")
tooltip:SetBagItem(0,2); id=latestRequest(); reply(id,10411,203,stamina)
check(rendered("+4 Stamina")==1,"replacement in same slot resolves afresh")

-- Clear unrelated tooltip / hide / delayed replies must never restore old rows.
tooltip:SetBagItem(0,3); id=latestRequest(); rebuild(relic)
reply(id,10411,204,strength)
check(rendered("+2 Strength")==0,"unrelated tooltip cannot accept delayed response")
tooltip:SetBagItem(0,4); id=latestRequest(); tooltip:Hide()
reply(id,10411,205,strength)
check(not tooltip:IsShown() and rendered("+2 Strength")==0,"late response never resurrects a hidden tooltip")
tooltip:SetBagItem(0,5); id=latestRequest(); tick(6)
reply(id,10411,206,strength)
check(rendered("+2 Strength")==0,"expired reply is rejected")
local retry=latestRequest(); check(retry~=id,"expired request can retry without a mouse move")
reply(retry,10411,206,strength); check(rendered("+2 Strength")==1,"retry recovers display")

-- Bagnon/native bags reset the owner during hovered-slot updates. Requests
-- must survive that temporary hide but remain bound to the full slot identity.
local bagOwner=CreateFrame("Button","RegressionBagItem")
local function bagHover(slot,owner)
    tooltip:SetOwner(owner or bagOwner);tooltip:SetBagItem(0,slot or 1)
end
tooltip:Hide();tick();event("BAG_UPDATE",0);tick(0.3)
bagHover();id=latestRequest();before=#sent
for i=1,30 do
    bagHover();tick(1/60)
    check(#sent==before,"bag owner resets keep one pending request "..i)
    if i==8 then reply(id,10411,201,stamina) end
    if i>=8 then check(rendered("+4 Stamina")==1,"bag affix survives owner reset "..i) end
end
check(tooltip.arcanaAffixCache.row.guid==201,"bag owner reset retains the exact instance")
-- A real leave retires the binding; replies in the hidden interval never draw.
tooltip:Hide();tick();bagHover();id=latestRequest()
tooltip:Hide();reply(id,10411,201,stamina)
check(not tooltip:IsShown(),"hidden bag reply never opens tooltip")
tick();bagHover();check(latestRequest()~=id and rendered("+4 Stamina")==0,"actual bag leave discards hidden reply")
id=latestRequest();bagHover(2);second=latestRequest();reply(id,10411,201,stamina)
check(second~=id and rendered("+4 Stamina")==0,"same-link bag slot change rejects delayed reply")
reply(second,10411,202,strength);check(rendered("+2 Strength")==1,"same-link replacement bag slot has its own affix")
event("BAG_UPDATE",0);bagHover(2);id=latestRequest()
tooltip:SetOwner(bagOwner);event("BAG_UPDATE",0);tooltip:SetBagItem(0,2)
reply(id,10411,202,strength);check(rendered("+2 Strength")==0,"bag mutation between hide and rebuild rejects old reply")
id=latestRequest();reply(id,10411,203,stamina);check(rendered("+4 Stamina")==1,"new bag generation resolves normally")
-- An unrelated same-link tooltip is never enough to reattach a bag request.
event("BAG_UPDATE",0);bagHover();id=latestRequest()
tooltip:SetOwner(CreateFrame("Button","BagUnrelatedLink"));rebuild(boots)
reply(id,10411,201,stamina);tick()
check(rendered("+4 Stamina")==0 and tooltip.arcanaAffixCache==nil,"unrelated same-link view cannot borrow bag result")
-- Timeouts and zero-affix replies retain their existing bounded retry behavior.
bagHover();id=latestRequest();tick(6);local retryBag=latestRequest()
check(retryBag~=id,"bag owner-reset request can retry after timeout")
reply(id,10411,201,stamina);check(rendered("+4 Stamina")==0,"expired bag reply stays rejected")
reply(retryBag,10411,201,0);check(not tooltip.arcanaAffixLine,"no-affix bag reply removes placeholder")
before=#sent;for i=1,10 do bagHover();tick(1/60) end
check(#sent==before and not tooltip.arcanaAffixLine,"zero-affix bag reply survives owner resets without polling")

-- A late/incomplete snapshot must not cancel an already pending exact-bag
-- query or freeze its invisible reserved row forever.
tooltip:Hide();tick();event("BAG_UPDATE",0);tick(0.3)
bagHover();id=latestRequest()
receive("SYNC");receive("DONE")
reply(id,10411,201,stamina)
check(rendered("+4 Stamina")==1,"late snapshot absence cannot suppress an exact bag reply")
-- Native item-data completion may rebuild the tooltip without another Lua
-- SetBagItem call. Restore the verified binding once, preserving native text.
before=#sent;rebuild(boots)
check(rendered("+4 Stamina")==0,"native item-data rebuild clears the rendered affix")
tick()
check(rendered("+4 Stamina")==1 and #sent==before,"deferred bag rebuild restores the affix without another query")
check(GameTooltipTextLeft7:GetText()=="|cff00ff00+4 Stamina|r\n+5 Stamina","deferred restoration keeps enchant ordering")
for i=1,20 do rebuild(boots);tick();check(rendered("+4 Stamina")==1,"repeated asynchronous bag rebuild "..i) end
check(#sent==before,"asynchronous redraw is not network polling")
-- Only the same owner and exact live bag position may recover a redraw.
rebuild(boots);tooltip.owner=CreateFrame("Button","UnrelatedSameLinkOwner");tick()
check(rendered("+4 Stamina")==0,"same-link different owner cannot inherit retained bag affix")
bagHover();rebuild(boots);bagLink=relic;tick()
check(rendered("+4 Stamina")==0,"changed live bag position prevents deferred restoration")
bagLink=boots;bagHover();tooltip:SetHyperlink(boots);tick()
check(rendered("+4 Stamina")==0,"same-owner hyperlink tooltip cannot inherit bag affix")
-- Responses from a snapshot begun before a bag mutation are not authoritative.
event("BAG_UPDATE",0);tick(0.3);receive("SYNC");event("BAG_UPDATE",0)
receive("B\t0\t1\t10411\t200\t"..stamina.."\t1");receive("DONE")
bagHover();check(rendered("+4 Stamina")==0,"inventory mutation rejects old snapshot even for an identical link")
id=latestRequest();reply(id,10411,201,strength)
check(rendered("+2 Strength")==1,"exact query resolves the new instance after stale snapshot")

-- Bagnon reanchors personal-bank tooltips and passes a native inventory slot.
-- The server's synchronized copy for that same item uses container -1.
do
    local owner = CreateFrame("Button","RegressionMainBankSlot")
    local link = "|Hitem:16824:1:0:0:0:0:0:0:60|h[Nightslayer Boots]|h"
    local bonus = pack(38,15,60,2)
    local first, last = BankButtonIDToInvSlotID(1), BankButtonIDToInvSlotID(NUM_BANKGENERIC_SLOTS)
    local bank = {[1]=link, [NUM_BANKGENERIC_SLOTS]=link}
    local getContainer = GetContainerItemLink
    function GetContainerItemLink(bag, slot)
        if bag == BANK_CONTAINER then return bank[slot] end
        return getContainer(bag, slot)
    end
    links[first], links[last] = link, link
    local function hover(slot)
        tooltip:SetOwner(owner)
        tooltip:SetInventoryItem("player",slot)
    end
    local function queryCount()
        local count = 0
        for _, message in ipairs(sent) do
            if message:match("^Q\t") then count = count + 1 end
        end
        return count
    end
    tooltip:Hide();tick(0.3)
    receive("SYNC")
    receive("B\t-1\t1\t16824\t501\t"..bonus.."\t1")
    receive("B\t-1\t28\t16824\t502\t"..strength.."\t1")
    receive("DONE")
    local before = queryCount()
    for i=1,12 do
        hover(first);tick(0.25)
        check(rendered("+15 Attack Power")==1,"main-bank redraw always shows the exact affix")
        check(GameTooltipTextLeft7:GetText()=="|cff00ff00+15 Attack Power|r\n+5 Stamina","main-bank enchant stays below affix")
    end
    hover(last)
    check(rendered("+2 Strength")==1 and rendered("+15 Attack Power")==0,"last bank slot uses its own same-link copy")
    check(queryCount()==before,"synchronized bank redraws make no tooltip requests")
    rebuild(link);tick()
    check(rendered("+2 Strength")==1,"bank affix survives asynchronous item-data rebuild")

    event("PLAYERBANKSLOTS_CHANGED",1);hover(first)
    local old = latestRequest()
    before = queryCount()
    for i=1,8 do hover(first);tick(0.05) end
    check(queryCount()==before,"cold bank slot keeps its in-flight query across repeated owner resets")
    event("PLAYERBANKSLOTS_CHANGED",1);hover(first)
    local replacement = latestRequest()
    reply(old,16824,501,bonus)
    check(old~=replacement and rendered("+15 Attack Power")==0,"replaced bank item rejects its former reply")
    reply(replacement,16824,503,stamina)
    hover(first)
    check(rendered("+4 Stamina")==1 and rendered("+15 Attack Power")==0,"same-link replacement retains its own affix")
    event("PLAYERBANKSLOTS_CHANGED",1);hover(first)
    local pendingBank = latestRequest()
    bank[1]=nil
    event("BANKFRAME_CLOSED");before=queryCount();tick()
    reply(pendingBank,16824,503,stamina)
    check(queryCount()==before and rendered("+4 Stamina")==0,"bank close retires the binding and rejects later replies")
    GetContainerItemLink = getContainer
    links[first], links[last] = nil, nil
    tooltip:Hide();tick()
end

-- Reroll while already hovered refreshes from the new authoritative sync.
sync(); tooltip:SetInventoryItem("player",8)
receive("RESULT\tRecalibrated"); sync(stamina,2)
check(rendered("+4 Stamina")==1 and rendered("+2 Strength")==0,"reroll updates open tooltip and removes old stat")
check(GameTooltipTextLeft7:GetText()=="|cff00ff00+4 Stamina|r\n+5 Stamina","native enchant remains below rerolled bonus")
event("PLAYER_EQUIPMENT_CHANGED",8)
tooltip:SetInventoryItem("player",8); id=latestRequest()
check(rendered("+4 Stamina")==0,"identical replacement does not use stale equipment sync")
reply(id,10411,300,strength)
check(rendered("+2 Strength")==1,"equipment query resolves replacement")
sync(0,3)
check(rendered("+2 Strength")==0 and GameTooltipTextLeft7:GetText()=="+5 Stamina","no-bonus sync removes only custom text")

for _, case in ipairs({{"SetBuybackItem","MERCHANT_UPDATE"},{"SetTradeTargetItem","TRADE_TARGET_ITEM_CHANGED"},
    {"SetTradePlayerItem","TRADE_PLAYER_ITEM_CHANGED"},{"SetBagItem","PLAYERBANKSLOTS_CHANGED"}}) do
    tooltip[case[1]](tooltip,1,1); id=latestRequest(); reply(id,10411,401,strength)
    check(rendered("+2 Strength")==1,case[1].." renders")
    tooltip[case[1]](tooltip,1,1)
    check(rendered("+2 Strength")==1,case[1].." survives rebuild")
    event(case[2]); tooltip[case[1]](tooltip,1,1)
    check(rendered("+2 Strength")==0,case[2].." invalidates same-entry cache")
end

local buybackOwner = CreateFrame("Button", "TestBuybackButton")
tooltip:SetOwner(buybackOwner); tooltip:SetBuybackItem(1)
id=latestRequest()
for i=1,3 do
    tooltip:SetOwner(buybackOwner); tooltip:SetBuybackItem(1); tick()
    check(latestRequest()==id,"same buyback hover retains the pending request")
end
reply(id,10411,402,strength)
check(rendered("+2 Strength")==1,"delayed buyback reply survives native refreshes")
rebuild(bagLink); tick()
check(rendered("+2 Strength")==1,"native item rebuild restores buyback affix")
tooltip:SetBuybackItem(2); local replacement=latestRequest()
check(replacement~=id and rendered("+2 Strength")==0,"identical item in a different buyback slot needs a new reply")
event("MERCHANT_CLOSED"); reply(replacement,10411,403,stamina)
check(rendered("+4 Stamina")==0,"closing the merchant rejects pending buyback replies")
tooltip:Hide(); tooltip:SetOwner(buybackOwner); tooltip:SetBuybackItem(1)
reply(latestRequest(),10411,405,pack(43,2,18,3))
rebuild(bagLink); tick()
check(rendered("+2 Mana per 5 sec")==1,"v3 MP5 displays once after a native buyback rebuild")
tooltip:SetHyperlink(bagLink); tick()
check(rendered("+2 Mana per 5 sec")==0,"v3 MP5 stays attached to the exact buyback context")
tooltip:Hide(); coldBuyback=true; tooltip:SetOwner(buybackOwner); tooltip:SetBuybackItem(1)
coldBuyback=false; event("GET_ITEM_INFO_RECEIVED",10411,true); tick()
local warmed=latestRequest()
check(warmed~=replacement,"cold buyback link triggers a query after item data loads")
reply(warmed,10411,404,stamina)
check(rendered("+4 Stamina")==1,"cold buyback tooltip receives the correct affix")
tooltip:SetHyperlink(bagLink); tick()
check(rendered("+4 Stamina")==0,"generic tooltip with matching link never inherits buyback affix")

-- Foreign inventory is revalidated without recurring display flicker.
tooltip:SetInventoryItem("target",8); id=latestRequest(); reply(id,10411,500,strength)
now=now+2; tooltip:SetInventoryItem("target",8); id=latestRequest()
check(rendered("+2 Strength")==1,"inspection background refresh retains last verified bonus")
reply(id,10411,500,stamina,2)
check(rendered("+4 Stamina")==1 and rendered("+2 Strength")==0,"inspection refresh replaces bonus in place")

-- Snapshot contexts use the same native-style renderer.
receive("BEGIN\t0\t101"); receive("C\t101\t1\t10411\t601\t"..strength.."\t1"); receive("END\t101")
event("LOOT_OPENED"); tooltip:SetLootItem(1)
check(rendered("+2 Strength")==1,"loot snapshot uses green enchant placement")
tooltip:SetLootItem(1); check(rendered("+2 Strength")==1,"loot snapshot survives rebuild")
event("LOOT_SLOT_CLEARED",1); tooltip:SetLootItem(1)
check(rendered("+2 Strength")==0,"removed loot has no stale bonus")

-- LOOT_OPENED may beat the addon-message END event. Completion must publish
-- into the already-open window and refresh the currently hovered slot.
event("LOOT_CLOSED")
event("LOOT_OPENED"); tooltip:SetLootItem(1)
check(rendered("+4 Stamina")==0,"early loot hover waits for its snapshot")
check(GameTooltipTextLeft7:GetText()=="|c00000000 |r\n+5 Stamina",
    "early loot hover reserves stable bonus space")
receive("BEGIN\t0\t103"); receive("C\t103\t1\t10411\t902\t"..stamina.."\t1")
check(rendered("+4 Stamina")==0,"partial loot snapshot is never displayed")
receive("END\t103")
check(rendered("+4 Stamina")==1,"late loot snapshot refreshes the active hover")

-- Closing the corpse cancels both queued and in-flight context data.
event("LOOT_CLOSED")
event("LOOT_OPENED"); tooltip:SetLootItem(1)
receive("BEGIN\t0\t104"); receive("C\t104\t1\t10411\t903\t"..strength.."\t1")
event("LOOT_CLOSED"); receive("END\t104"); tooltip:SetLootItem(1)
check(rendered("+2 Strength")==0,"closed corpse rejects a late snapshot")

-- Slot identity remains authoritative for duplicate links and paged indices.
receive("BEGIN\t0\t105")
receive("C\t105\t1\t10411\t904\t"..strength.."\t1")
receive("C\t105\t17\t10411\t905\t"..stamina.."\t1")
receive("END\t105"); event("LOOT_OPENED"); tooltip:SetLootItem(17)
check(rendered("+4 Stamina")==1 and rendered("+2 Strength")==0,
    "paged duplicate loot item uses its own snapshot row")
event("LOOT_CLOSED")

-- A native asynchronous rebuild can clear the addon fields without invoking
-- SetLootItem again. The durable loot view must restore the same page slot.
receive("BEGIN	0	109")
receive("C	109	1	10411	910	"..strength.."	1")
receive("C	109	4	10411	911	"..stamina.."	1")
receive("END	109"); event("LOOT_OPENED"); tooltip:SetLootItem(4)
check(rendered("+4 Stamina")==1,"second-page loot renders before a native rebuild")
rebuild(boots)
check(rendered("+4 Stamina")==0,"native rebuild reproduces the cleared custom row")
tick()
check(rendered("+4 Stamina")==1 and rendered("+2 Strength")==0,
    "loot bonus returns after an asynchronous native rebuild without mouse movement")

-- Completion must recover even when the native rebuild discarded the ordinary
-- snapshot view while the multi-message snapshot was still in flight.
event("LOOT_CLOSED"); event("LOOT_OPENED"); tooltip:SetLootItem(4)
receive("BEGIN	0	110"); receive("C	110	4	10411	912	"..strength.."	1")
rebuild(boots)
receive("END	110")
check(rendered("+2 Strength")==1,
    "late paged snapshot survives a native tooltip rebuild")

-- A cold item cache can expose the loot slot before GetItemInfo supplies its
-- link. OnTooltipSetItem must bind the later link to the retained slot.
event("LOOT_CLOSED"); event("LOOT_OPENED"); lootLink=nil; tooltip:SetLootItem(4)
receive("BEGIN	0	111"); receive("C	111	4	10411	913	"..stamina.."	1"); receive("END	111")
check(rendered("+4 Stamina")==0,"linkless loot hover waits for native item data")
lootLink=boots; rebuild(boots); tick()
check(rendered("+4 Stamina")==1,"cold-cache loot recovers when native item data arrives")
tooltip:SetInventoryItem("player",8); tick()
check(tooltip.arcanaAffixLoot==nil,"same-link inventory tooltip cancels durable loot recovery")
tooltip:SetLootItem(4)
check(rendered("+4 Stamina")==1,"returning to the loot slot restores its own context")

-- Native slot changes redraw the retained row, while cleared slots and other
-- tooltip owners can never inherit it.
local active=tooltip.arcanaAffixLine
active.font:SetText(active.original); tooltip.arcanaAffixLine=nil
event("LOOT_SLOT_CHANGED",4); tick()
check(rendered("+4 Stamina")==1,"loot slot change restores the active row")
event("LOOT_SLOT_CLEARED",4)
check(rendered("+4 Stamina")==0 and tooltip.arcanaAffixLoot==nil,
    "cleared loot slot removes its durable view")
tooltip.owner=CreateFrame("Button","OtherOwner"); rebuild(boots); tick()
check(rendered("+4 Stamina")==0,"another tooltip owner cannot reuse a cleared loot view")
event("LOOT_CLOSED")

-- Auction tooltips match a complete listing identity instead of a page index.
local auctionIdentity=ArcanaAffixProtocol.AuctionKey(auction.link,auction.count,auction.minimum,
    auction.buyout,auction.bid,auction.owner)
receive("BEGIN\t2\t106")
receive("C\t106\t9\t10411\t906\t"..strengthV2.."\t1\t"..auctionIdentity)
receive("END\t106"); event("AUCTION_ITEM_LIST_UPDATE")
tooltip:SetAuctionItem("list",1)
check(rendered("+2 Strength")==1,"auction snapshot renders by complete listing identity")

-- Another auction addon can produce a native result event after the one-shot
-- snapshot was consumed. The active hover requests its exact visible identity.
event("AUCTION_ITEM_LIST_UPDATE")
check(rendered("+2 Strength")==0,"duplicate auction result discards the consumed page bonus")
check(GameTooltipTextLeft7:GetText()=="|c00000000 |r\n+5 Stamina",
    "pending auction recovery reserves stable bonus space")
local recovery=latestAuctionRequest()
check(recovery~=nil and sent[#sent]:find(auctionIdentity,1,true)~=nil,
    "auction recovery requests the complete visible listing identity")
receive("AV\t"..recovery.."\t1\t10411\t907\t"..staminaV2.."\t2")
check(rendered("+3 Stamina")==1 and rendered("+2 Strength")==0,
    "exact auction recovery replaces the reserved row without a mouse move")

-- AUCTION_ITEM_LIST_UPDATE may also beat addon-message END. The old recovery
-- is page-scoped, partial bulk data is hidden, and completion wins atomically.
event("AUCTION_ITEM_LIST_UPDATE")
local staleRecovery=latestAuctionRequest()
event("AUCTION_ITEM_LIST_UPDATE")
local currentRecovery=latestAuctionRequest()
check(currentRecovery~=staleRecovery,"replacement auction page gets a new recovery request")
receive("AV\t"..staleRecovery.."\t1\t10411\t908\t"..strengthV2.."\t3")
check(rendered("+2 Strength")==0,"late recovery from a replaced auction page is rejected")
receive("BEGIN\t2\t107")
receive("C\t107\t17\t10411\t909\t"..staminaV2.."\t2\t"..auctionIdentity)
check(rendered("+3 Stamina")==0,"partial auction snapshot is never displayed")
receive("END\t107")
check(rendered("+3 Stamina")==1 and rendered("+2 Strength")==0,
    "late policy-v2 auction snapshot refreshes the active hover without a mouse move")
receive("AV\t"..currentRecovery.."\t1\t10411\t909\t"..staminaV2.."\t2")
check(rendered("+3 Stamina")==1,"matching recovery reply cannot duplicate a completed bulk value")

-- An authoritative empty page removes the reserved row and any old value.
event("AUCTION_ITEM_LIST_UPDATE")
receive("BEGIN\t2\t108"); receive("END\t108")
check(rendered("+3 Stamina")==0 and GameTooltipTextLeft7:GetText()=="+5 Stamina",
    "empty auction snapshot removes pending and previous bonus text")

-- No-durability items, gems, localized text, and trailing addon rows.
for _, tail in ipairs({"Requires Level 80", "Equip: Increases haste.", "Red Socket", "Socket Bonus: +4 Strength", "Test Set (1/5)"}) do
    layout={"Item", "Soulbound", "+5 Stamina", tail, "Arcana Upgrade: 0/5"}
    tooltip:SetBagItem(0,1); id=latestRequest(); reply(id,10411,700,strength)
    check(GameTooltipTextLeft3:GetText()=="+5 Stamina\n|cff00ff00+2 Strength|r","bonus precedes "..tail)
    check(GameTooltipTextLeft4:GetText()==tail,"following native row retained: "..tail)
    tooltip:Hide()
end
DURABILITY_TEMPLATE="Haltbarkeit %1$d / %2$d"
layout={"Item", "+5 Stamina", "Haltbarkeit 44 / 45", "Arcana Upgrade: 0/5"}
tooltip:SetBagItem(0,1); id=latestRequest(); reply(id,10411,701,strength)
check(GameTooltipTextLeft2:GetText()=="+5 Stamina\n|cff00ff00+2 Strength|r","localized positional format locates native footer")

-- Native socket textures retain their own anchor, with the bonus before them.
DURABILITY_TEMPLATE="Durability %d / %d"
layout={"Item", "+5 Stamina", "+20 Strength", "Durability 44 / 45"}
local socket={IsShown=function() return true end, GetObjectType=function() return "Texture" end, GetNumPoints=function() return 1 end,
    GetPoint=function() return "LEFT", GameTooltipTextLeft3, "LEFT", -20, 0 end}
function tooltip:GetRegions() return socket end
tooltip:Hide(); tooltip:SetBagItem(0,1); id=latestRequest(); reply(id,10411,702,strength)
check(GameTooltipTextLeft2:GetText()=="+5 Stamina\n|cff00ff00+2 Strength|r","bonus precedes filled socket")
check(GameTooltipTextLeft3:GetText()=="+20 Strength","gem text remains on its original socket row")
socket.IsShown=function() return false end
tooltip:Hide(); tooltip:SetBagItem(0,1); id=latestRequest(); reply(id,10411,702,strength)
check(GameTooltipTextLeft3:GetText()=="+20 Strength\n|cff00ff00+2 Strength|r","hidden texture from previous item does not move the bonus")
function tooltip:GetRegions() end

-- A rejected inspection reply must clear the old bonus, with bounded retries.
tooltip:SetInventoryItem("target",8); id=latestRequest(); reply(id,10411,800,strength)
now=now+2; tooltip:SetInventoryItem("target",8); id=latestRequest(); reply(id,0,0,0,0)
check(rendered("+2 Strength")==0,"unavailable inspection clears the previous bonus")
before=#sent
for i=1,10 do tooltip:SetInventoryItem("target",8) end
check(#sent==before,"rejected inspection backs off instead of flooding")
now=now+2; tooltip:SetInventoryItem("target",8); id=latestRequest(); reply(id,10411,801,stamina)
check(rendered("+4 Stamina")==1,"inspection resumes after unavailable reply")

-- Unrelated cache invalidation must not erase a currently displayed snapshot.
sync(); tooltip:SetInventoryItem("player",8)
receive("BEGIN\t0\t102"); receive("C\t102\t1\t10411\t901\t"..strength.."\t1"); receive("END\t102")
event("LOOT_OPENED"); tooltip:SetLootItem(1); event("PLAYER_EQUIPMENT_CHANGED",8)
check(rendered("+2 Strength")==1,"equipment invalidation leaves current loot snapshot intact")

-- Inspection must survive the real SetOwner -> hide -> SetInventoryItem
-- cycle, including replies later than one display frame. A plain Set* rebuild
-- does not exercise this lifecycle.
local inspectOwner=CreateFrame("Button","InspectFeetSlot")
local function inspectHover(slot, owner)
    tooltip:SetOwner(owner or inspectOwner)
    tooltip:SetInventoryItem("target",slot or 8)
end
layout={"Item", "Soulbound", "Feet", "62 Armor", "+6 Agility", "+6 Stamina",
    "+5 Stamina", "Requires Level 80"}
tooltip:Hide(); tick(1)
for _, case in ipairs({{slot=8,entry=10411,bonus=strength,text="+2 Strength"},
    {slot=11,entry=45809,bonus=pack(4,20,80,2),text="+20 Strength"}}) do
    tooltip:Hide(); tick()
    inspectHover(case.slot); id=latestRequest(); before=#sent
    for i=1,30 do
        inspectHover(case.slot)
        tick(1/60)
        check(#sent==before,"inspection owner resets keep one pending request "..i)
        if i==8 then reply(id,case.entry,1100,case.bonus) end
        if i>=8 then check(rendered(case.text)==1,"inspection reply survives owner reset "..i) end
    end
    check(tooltip.arcanaAffixCache.row.guid==1100,"inspection preserves exact resolved instance")
end

-- Periodic validation keeps the last reply through refreshes, but a server
-- rejection clears it and the retry backoff survives those same resets.
tooltip:Hide(); tick(); inspectHover(); id=latestRequest(); reply(id,10411,1101,strength)
now=now+2; inspectHover(); id=latestRequest(); before=#sent
for i=1,10 do inspectHover(); tick(1/60) end
check(#sent==before and rendered("+2 Strength")==1,"owner reset preserves background validation")
reply(id,0,0,0,0)
check(rendered("+2 Strength")==0,"rejected inspection clears the retained bonus")
before=#sent
for i=1,10 do inspectHover(); tick(1/60) end
check(#sent==before,"owner reset preserves rejected-inspection backoff")
now=now+2; inspectHover(); id=latestRequest(); reply(id,10411,1101,stamina)
check(rendered("+4 Stamina")==1,"inspection recovers after rejection")

-- Genuine leave/close and unrelated same-link tooltips cannot retain or draw
-- a delayed inspection result. A hide followed by no rebuild is retired.
now=now+2; inspectHover(); id=latestRequest()
tooltip:Hide(); tick(); reply(id,10411,1101,strength)
check(not tooltip:IsShown() and tooltip.arcanaAffixCache==nil,"genuine inspection hide retires the request")
inspectHover(); check(latestRequest()~=id and rendered("+4 Stamina")==0,"reopening inspection starts fresh")
id=latestRequest(); tooltip:Hide(); reply(id,10411,1101,strength)
check(not tooltip:IsShown(),"reply during hidden interval never opens tooltip")
tick(); inspectHover(); check(latestRequest()~=id and rendered("+2 Strength")==0,"hidden reply is discarded on actual leave")
id=latestRequest(); tooltip:SetOwner(CreateFrame("Button","UnrelatedItemLink")); rebuild(boots)
reply(id,10411,1101,strength); tick()
check(rendered("+2 Strength")==0 and tooltip.arcanaAffixCache==nil,"unrelated same-link tooltip cannot reuse inspection")

-- Switching to another bot with the same native link must not borrow a bonus.
inspectHover(); id=latestRequest(); targetGuid="0x0000000000000002"; inspectHover()
local otherBot=latestRequest()
check(otherBot~=id,"another bot gets a separate request even with the same item link")
reply(id,10411,1101,strength)
check(rendered("+2 Strength")==0,"previous bot reply is rejected")
reply(otherBot,10411,1102,stamina)
check(rendered("+4 Stamina")==1,"new bot displays its own bonus")
targetGuid="0x0000000000000001"; inspectHover()
check(rendered("+4 Stamina")==0,"returning to another bot cannot reuse its predecessor")

-- Matching entries and links in different slots are also separate instances.
id=latestRequest(); links[9]=boots; inspectHover(9,CreateFrame("Button","InspectWristSlot"))
local otherSlot=latestRequest(); reply(id,10411,1101,strength)
check(otherSlot~=id and rendered("+2 Strength")==0,"same-link slot change rejects previous slot reply")
reply(otherSlot,10411,1103,stamina)
check(rendered("+4 Stamina")==1,"same-link replacement slot receives its own bonus")
links[9]=nil

-- An inventory change invalidates an identical native item replacement.
inspectHover(); id=latestRequest(); event("UNIT_INVENTORY_CHANGED","target")
reply(id,10411,1101,strength); inspectHover()
check(latestRequest()~=id and rendered("+2 Strength")==0,"inventory event invalidates pending inspection")
reply(latestRequest(),10411,1104,stamina)
check(rendered("+4 Stamina")==1,"changed inventory resolves its new instance")

-- A timeout still retries the same hovered item, and leaving inspection for
-- the owner's equipment continues using the independent synchronized bonus.
now=now+2; inspectHover(); id=latestRequest(); tick(6)
local retried=latestRequest()
check(retried~=id,"inspection timeout retries without mouse movement")
reply(id,10411,1104,strength)
check(rendered("+2 Strength")==0,"expired inspection reply is rejected")
sync(); tooltip:SetOwner(CreateFrame("Button","CharacterFeetSlot")); tooltip:SetInventoryItem("player",8)
reply(retried,10411,1104,stamina)
check(rendered("+2 Strength")==1 and rendered("+4 Stamina")==0,"self equipment cannot receive an inspection reply")


-- Heroic headers and unusable native enchants reproduce the owner's recording.
ITEM_HEROIC="Heroic"; INVTYPE_FEET="Feet"
ENCHANT_ITEM_MIN_SKILL="Enchantment Requires %s (%d)"
ENCHANT_ITEM_REQ_SKILL="Enchantment Requires %s"
ENCHANT_ITEM_REQ_LEVEL="Enchantment Requires Level %d"
layout={"Heroic Boots", "Heroic", "Soulbound", "Feet", "1980 Armor", "+121 Strength", "+137 Stamina",
    "+45 Attack Power and +15 Critical Strike Rating", "Durability 44 / 45"}
layoutColors={[2]={0,1,0},[7]={1,1,1},[8]={0,1,0}}
local function bagBonus()
    event("BAG_UPDATE",0); tooltip:Hide(); tooltip:SetBagItem(0,7); reply(latestRequest(),10411,1200,strength)
end
bagBonus()
check(GameTooltipTextLeft2:GetText()=="Heroic","Heroic header never receives the Arcana bonus")
check(GameTooltipTextLeft8:GetText()=="|cff00ff00+2 Strength|r\n+45 Attack Power and +15 Critical Strike Rating",
    "Heroic bonus follows base stats and precedes the real enchant")
ITEM_HEROIC="Heroisch"; INVTYPE_FEET="Füße"; layout[2],layout[4]="Heroisch","Füße"
bagBonus()
check(GameTooltipTextLeft2:GetText()=="Heroisch" and GameTooltipTextLeft8:GetText():find("^|cff00ff00"),
    "localized equipment boundary excludes the localized Heroic header")
-- Headers supplied by another addon are excluded by the same equipment boundary.
layout[2]="Other green header"
bagBonus()
check(GameTooltipTextLeft2:GetText()=="Other green header","other green headers stay above the stats")
ITEM_HEROIC="Heroic"; INVTYPE_FEET="Feet"; layout[2],layout[4]="Heroic","Feet"
for _, enchant in ipairs({{"+130 Attack Power", "Enchantment Requires Leatherworking (400)"},
    {"Rune of the Fallen Crusader", "Enchantment Requires Runeforging"}}) do
    layout[8],layout[9],layout[10]=enchant[1],enchant[2],"Durability 44 / 45"
    layoutColors[8],layoutColors[9]={1,0.1,0.1},{1,0.1,0.1}
    bagBonus()
    check(GameTooltipTextLeft8:GetText()=="|cff00ff00+2 Strength|r\n"..enchant[1],
        "bonus precedes unusable enchant: "..enchant[1])
    check(GameTooltipTextLeft9:GetText()==enchant[2],"red enchant requirement stays on its native row")
end
-- The reported Oracle items have green native armor, before white base stats.
-- Exercise real item entries, uncached reservation, replies, rebuilds and locale.
local savedBagLink, savedInfo = bagLink, GetItemInfo
for _, item in ipairs({{21349, "Oracle's Footwraps", "INVTYPE_FEET", "Feet", 123},
    {21352, "Trousers of the Oracle", "INVTYPE_LEGS", "Legs", 173}}) do
    bagLink="|Hitem:"..item[1]..":1:0:0:0:0:0:0:60|h["..item[2].."]|h"
    GetItemInfo=function(link) return item[2],link,4,81,60,"Armor","Cloth",1,item[3] end
    for _, locale in ipairs({{"%d Armor",item[4]}, {"%1$d Rüstung", "Ausrüstung"}}) do
        ARMOR_TEMPLATE, _G[item[3]]=locale[1],locale[2]
        local armor=tostring(item[5])..(locale[1]:find("Rüstung",1,true) and " Rüstung" or " Armor")
        layout={item[2],"Soulbound",locale[2],armor,"+20 Intellect","+15 Stamina",
            "+5 Stamina","Durability 44 / 45"}
        layoutColors={[4]={0,1,0},[7]={0,1,0}}
        event("BAG_UPDATE",0); tooltip:Hide(); tooltip:SetBagItem(0,7)
        check(GameTooltipTextLeft4:GetText()==armor,"green armor retains its native row before reply")
        check(GameTooltipTextLeft7:GetText()=="|c00000000 |r\n+5 Stamina","reservation follows base stats")
        reply(latestRequest(),item[1],1201,strength)
        check(GameTooltipTextLeft7:GetText()=="|cff00ff00+2 Strength|r\n+5 Stamina",
            "Oracle bonus follows native stats and precedes enchant")
        check(GameTooltipTextLeft6:GetText()=="+15 Stamina","last native stat remains unchanged")
        tooltip:SetBagItem(0,7)
        check(rendered("+2 Strength")==1 and GameTooltipTextLeft4:GetText()==armor,
            "native rebuild retains correct placement exactly once")
        local r,g,b=GameTooltipTextLeft4:GetTextColor()
        check(r==0 and g==1 and b==0,"native green armor color is preserved")
    end
end
bagLink, GetItemInfo = savedBagLink, savedInfo
ARMOR_TEMPLATE="%d Armor"; INVTYPE_FEET="Feet"
-- A real armor enchant must still be treated as an enchant, including its +.
layout={"Item","Soulbound","Feet","123 Armor","+20 Stamina","+120 Armor","Durability 44 / 45"}
layoutColors={[4]={0,1,0},[6]={0,1,0}}
bagBonus()
check(GameTooltipTextLeft6:GetText()=="|cff00ff00+2 Strength|r\n+120 Armor",
    "signed armor enchant is not mistaken for the native armor row")
-- No permanent enchant: green armor cannot move the bonus above base stats.
bagLink=bagLink:gsub("item:10411:1:","item:10411:0:")
layout={"Item","Soulbound","Feet","123 Armor","+20 Stamina","Durability 44 / 45"}
layoutColors={[4]={0,1,0}}
bagBonus()
check(GameTooltipTextLeft5:GetText()=="+20 Stamina\n|cff00ff00+2 Strength|r",
    "unenchanted green-armor item inserts after the native stat block")
bagLink=savedBagLink
layoutColors=nil
layout={"Item", "Soulbound", "Feet", "62 Armor", "+6 Agility", "+6 Stamina",
    "+5 Stamina", "Requires Level 80"}

-- Native inspection opens before the first hover. Prefetching shares the same
-- requests as hovering and stays bounded even with cold item links.
InspectFrame=CreateFrame("Frame","InspectFrame"); InspectFrame:Hide()
event("ADDON_LOADED","Blizzard_InspectUI")
local function openInspection()
    tooltip:Hide(); tick()
    InspectFrame.unit="target"; InspectFrame:Show()
    InspectFrame.scripts.OnShow(InspectFrame)
end
local function queryCount(slot)
    local count=0
    for _, message in ipairs(sent) do
        local queried=tonumber(message:match("^Q\t%d+\tI\t(%d+)\t"))
        if queried and (not slot or queried==slot) then count=count+1 end
    end
    return count
end
local function lastQuery()
    for i=#sent,1,-1 do
        local request,slot,guid,entry=sent[i]:match("^Q\t(%d+)\tI\t(%d+)\t([^\t]+)\t(%d+)$")
        if request then return tonumber(request),tonumber(slot),guid,tonumber(entry) end
    end
end
targetGuid="0x0000000000000100"
openInspection(); before=queryCount(); tick(0.11)
local warm,slot=lastQuery()
check(slot==8 and queryCount()==before+1,"opening inspection requests the first populated equipment slot")
for i=1,5 do tick(0.01) end
check(queryCount()==before+1,"preload requests are paced rather than sent every display frame")
inspectHover(); check(lastQuery()==warm and queryCount()==before+1,"hover shares an in-flight preload")
check(GameTooltipTextLeft7:GetText()=="|c00000000 |r\n+5 Stamina","cold inspection reserves space before the bonus arrives")
reply(warm,10411,1300,strength)
check(rendered("+2 Strength")==1,"preload completion updates the already hovered item")
-- Leaving a slot retains its request/cache only inside this same open window.
tooltip:Hide(); tick(0.11); warm,slot=lastQuery()
check(slot==11,"preload continues with another equipped slot")
reply(warm,45809,1301,stamina)
check(not tooltip:IsShown(),"unhovered preload never opens the tooltip")
before=queryCount(); inspectHover(11)
check(rendered("+4 Stamina")==1 and queryCount()==before,"first hover of a preloaded slot renders immediately")
inspectHover(8)
check(rendered("+2 Strength")==1 and queryCount()==before,"returning to another cached slot is immediate")
-- A stale cached value is visible during revalidation, but expires entirely
-- after 30 seconds without a confirming server reply.
now=now+2; inspectHover(11); warm=lastQuery()
check(rendered("+4 Stamina")==1,"cached inspection remains visible during background revalidation")
reply(warm,45809,1301,strength,2)
check(rendered("+2 Strength")==1 and rendered("+4 Stamina")==0,"revalidation replaces the preloaded value")
now=now+31; inspectHover(8)
check(rendered("+2 Strength")==0,"old unhovered cached value is not displayed after its maximum age")
-- Same links in separate equipment slots are separate cache entries.
links[9]=boots; inspectHover(9); warm=lastQuery(); reply(warm,10411,1302,stamina)
inspectHover(8); warm=lastQuery(); reply(warm,10411,1303,strength)
inspectHover(9)
check(rendered("+4 Stamina")==1 and rendered("+2 Strength")==0,"session cache keeps duplicate links in separate slots")
links[9]=nil
-- Changing a link rejects the outstanding response even before the next tick.
now=now+2; inspectHover(8); warm=lastQuery(); links[8]=ring
reply(warm,10411,1303,strength)
inspectHover(8)
check(rendered("+2 Strength")==0,"changed slot link cannot inherit its former cached bonus")
links[8]=boots
-- Unrelated inventory events do not flush/restart inspection preloading.
inspectHover(8); warm=lastQuery(); reply(warm,10411,1303,strength)
before=queryCount(); event("UNIT_INVENTORY_CHANGED","player"); inspectHover(8)
check(queryCount()==before and rendered("+2 Strength")==1,"owner inventory event preserves another character's inspection cache")
event("UNIT_INVENTORY_CHANGED","target"); inspectHover(8)
check(queryCount()==before+1 and rendered("+2 Strength")==0,"inspected equipment event clears cached instances even with identical links")
reply(lastQuery(),10411,1304,stamina)
-- Target identity is checked at reply time, not only on the next update.
now=now+2; inspectHover(8); warm=lastQuery(); targetGuid="0x0000000000000101"
reply(warm,10411,1304,strength); inspectHover(8)
check(rendered("+2 Strength")==0 and rendered("+4 Stamina")==0,"switching bots cannot borrow old cached rows or late responses")
warm=lastQuery(); InspectFrame:Hide(); reply(warm,10411,1305,strength); tick(0.11)
check(rendered("+2 Strength")==0,"closing the inspection window rejects its delayed replies")
-- A close/reopen of the same bot starts a new session.
openInspection(); before=queryCount(); inspectHover(8)
check(queryCount()==before+1 and rendered("+2 Strength")==0,"reopening the same bot cannot reuse a closed session")
reply(lastQuery(),10411,1306,stamina)
InspectFrame:Hide(); tooltip:Hide()
-- Fill every slot, including shirt/tabard, to verify the worst-case budget.
local savedLinks=links
links={}; for i=1,19 do links[i]=boots end
openInspection(); before=queryCount()
for i=1,65 do
    tick(0.11)
    local request,queried=lastQuery()
    if queryCount()>before then reply(request,10411,1400+queried,strength) end
end
check(queryCount()==before+17,"one full inspection preloads at most 17 slots and skips shirt/tabard")
for i=1,10 do tick(1) end
check(queryCount()==before+17,"idle inspection never polls the entire equipment set again")
-- An equipment event may clear replies, but cannot reset that opening's budget.
event("UNIT_INVENTORY_CHANGED","target"); tick(0.2)
check(queryCount()==before+17,"inventory notifications do not grant another full preload budget")
InspectFrame:Hide(); before=queryCount(); tick(1)
check(queryCount()==before,"closed inspection sends no preload requests")
-- Cold links can arrive after the window opens; missing slots stop being
-- scanned after five seconds and still resolve normally on a later hover.
links={}; openInspection(); before=queryCount(); tick(0.11)
check(queryCount()==before,"empty/cold slots send no speculative requests")
links[8]=boots; tick(0.11)
check(queryCount()==before+1,"late native item data starts its one preload")
warm=lastQuery(); tick(6); reply(warm,10411,1500,strength)
inspectHover(8)
check(rendered("+2 Strength")==0 and lastQuery()~=warm,"expired preload is rejected and hover retries")
reply(lastQuery(),10411,1501,stamina)
links[11]=ring; before=queryCount(); tick(1)
check(queryCount()==before,"cold-link scans stop after their bounded startup window")
inspectHover(11)
check(queryCount()==before+1,"a later hover can still request a slot missed during preload")
InspectFrame:Hide(); tooltip:Hide(); links=savedLinks

-- Hidden/unrelated same-link tooltips may warm a slot, but may never receive
-- its text; retaining a session request does not retain a tooltip binding.
openInspection(); inspectHover(8); warm=lastQuery()
tooltip:SetOwner(CreateFrame("Button","SameLinkOutsideInspect")); rebuild(boots)
reply(warm,10411,1600,strength); tick(0.11)
check(rendered("+2 Strength")==0,"session reply cannot annotate an unrelated same-link tooltip")
inspectHover(8)
check(rendered("+2 Strength")==1,"unhovered reply is available when its actual slot is hovered again")
now=now+2; inspectHover(8); warm=lastQuery(); reply(warm,0,0,0,0)
check(rendered("+2 Strength")==0,"server rejection clears a preloaded cached bonus")
before=queryCount(8)
for i=1,30 do inspectHover(8); tick(1/60) end
check(queryCount(8)==before,"session rejection retains retry backoff across native owner resets")
-- Closing and reopening rapidly does not reset the preload rate limiter.
InspectFrame:Hide(); tooltip:Hide(); openInspection(); tick(0.11); before=queryCount()
InspectFrame:Hide(); openInspection(); tick(0.01)
check(queryCount()==before,"rapid window reopening does not bypass the preload rate limit")
-- The owner snapshot is isolated even while preloads for the bot are arriving.
tick(0.11); warm,slot=lastQuery(); sync(); tooltip:SetInventoryItem("player",8)
reply(warm,slot==8 and 10411 or 45809,1601,stamina)
check(rendered("+2 Strength")==1 and rendered("+4 Stamina")==0,
    "unhovered preload cannot overwrite the owner's synchronized bonus")
InspectFrame:Hide(); tooltip:Hide()

-- Scripted containers publish the exact frozen visible rows before native
-- loot serialization, including ordinary decisions. Zero resolves the reserved
-- invisible line; reopening compacts underlying consumed-slot holes.
event("LOOT_CLOSED")
lootLink=boots
receive("BEGIN\t0\t810")
receive("C\t810\t1\t10411\t0\t"..strength.."\t1")
receive("C\t810\t2\t10411\t0\t"..stamina.."\t1")
receive("END\t810")
event("LOOT_OPENED"); tooltip:SetLootItem(2)
check(rendered("+4 Stamina")==1 and rendered("+2 Strength")==0,
    "scripted duplicate entry uses its own frozen visible row")
event("LOOT_CLOSED")
receive("BEGIN\t0\t811")
receive("C\t811\t1\t10411\t0\t"..stamina.."\t1")
receive("END\t811")
event("LOOT_OPENED"); tooltip:SetLootItem(1)
check(rendered("+4 Stamina")==1,
    "reopened partial scripted chest compacts remaining display indices")
event("LOOT_CLOSED"); event("LOOT_OPENED"); tooltip:SetLootItem(1)
check(tooltip.arcanaAffixLine and not tooltip.arcanaAffixLine.text,
    "scripted ordinary decision waits with a reserved placeholder")
receive("BEGIN\t0\t812"); receive("C\t812\t1\t10411\t0\t0\t0"); receive("END\t812")
check(tooltip.arcanaAffixLine==nil and rendered("+4 Stamina")==0,
    "explicit frozen zero resolves the invisible placeholder without inventing a bonus")
event("LOOT_CLOSED")

local nativeBoots = "|cff0070dd"..boots.."|r"
local firstToken, secondToken = string.rep("A",30), string.rep("B",30)
local function filterChat(channel, text, lineId)
    local eventName = "CHAT_MSG_"..channel
    local _, result = chatFilters[eventName]({}, eventName, text, "", "", "", "", "", 0, 0, "", 0, lineId)
    return result
end
local function notice(token, name, self)
    receive(table.concat({"LN",10411,0,0,1,self and 1 or 0,name,token},"\t"))
end
local function click(text, expectedToken)
    SetItemRef(text:match("|H([^|]+)|h"), text, "LeftButton")
    local request, entry, token = sent[#sent]:match("^L\t(%d+)\t(%d+)\t(%x+)$")
    check(entry == "10411" and token == expectedToken, "link click resolves its own token")
    return request
end
LOOT_ITEM_CREATED_SELF,LOOT_ITEM_CREATED_SELF_MULTIPLE="You create: %s.","You create: %sx%d."
do
    local ring="|cff0070dd|Hitem:20964:0:0:0:0:0:1021::60|h[Aquamarine Signet of the Whale]|h|r"
    local defense=3*524288+42*4096+4*64+12
    local created=format(LOOT_ITEM_CREATED_SELF,ring)
    local loot=format(LOOT_ITEM_SELF,ring)
    receive(table.concat({"CN",20964,1021,0,1,1,"Tester",firstToken},"\t"))
    check(filterChat("LOOT",loot,910)==loot,"loot cannot consume the pending craft")
    local posted=filterChat("LOOT",created,911)
    check(posted:find(firstToken,1,true),"crafted random-property ring with an empty seed gets its own signature")
    SetItemRef(posted:match("|H([^|]+)|h"),posted,"LeftButton")
    local id=sent[#sent]:match("^L\t(%d+)\t20964\t"..firstToken.."$")
    check(id,"click on creation looks up its own roll")
    receive("LV\t"..id.."\t20964\t"..defense); tick()
    check(rendered("+4 Defense Rating",itemRef)==1,"creation tooltip displays +4 Defense")
    receive(table.concat({"CN",20964,1021,0,2,1,"Tester",secondToken},"\t"))
    check(filterChat("LOOT",created,912)==created,"a single craft cannot consume a batch")
    check(filterChat("LOOT",format(LOOT_ITEM_CREATED_SELF_MULTIPLE,ring,2),913):find(secondToken,1,true),
        "batch craft uses its own bonus")
    check(filterChat("LOOT",created,914)==created,"an unsigned copy with the same name stays plain")
end
local ownLoot = format(LOOT_ITEM_SELF,nativeBoots)
local partyLoot = format(LOOT_ITEM,"Other",nativeBoots)
notice(firstToken,"Tester",true)
check(filterChat("LOOT",partyLoot,1000)==partyLoot,"different recipient cannot consume an identical loot link")
local firstDrop = filterChat("LOOT",ownLoot,1001)
check(firstDrop:find(firstToken,1,true)~=nil,"first award embeds its own verified token")
notice(secondToken,"Tester",true)
check(filterChat("LOOT",ownLoot,1001)==firstDrop,"all frames use the same loot-line annotation")
local secondDrop = filterChat("LOOT",ownLoot,1002)
check(secondDrop:find(secondToken,1,true)~=nil,"second same-template award gets a different token")
check(filterChat("LOOT",ownLoot,1003)==ownLoot,"ordinary loot stays plain after the award is consumed")
local firstRequest = click(firstDrop,firstToken)
local secondRequest = click(secondDrop,secondToken)
receive("LV\t"..firstRequest.."\t10411\t"..stamina);tick()
check(rendered("+4 Stamina",itemRef)==0,"late lookup cannot annotate a replacement link with the same entry")
receive("LV\t"..secondRequest.."\t10411\t"..strength);tick()
check(rendered("+2 Strength",itemRef)==1,"clicked loot shows the verified bonus")
rebuild(itemRef.link,itemRef);tick()
check(rendered("+2 Strength",itemRef)==1,"native redraw keeps the clicked link's verified bonus")
SetItemRef(boots:match("|H([^|]+)|h"),nativeBoots,"LeftButton");tick()
check(rendered("+2 Strength",itemRef)==0,"plain same-template links remain plain")
local guildLink = filterChat("GUILD",nativeBoots.."[AAF:"..firstToken.."]",1004)
local partyLink = filterChat("PARTY",nativeBoots.."[AAF:"..secondToken.."]",1005)
check(guildLink:find("[AAF:",1,true)==nil and partyLink:find("[AAF:",1,true)==nil,
    "chat keeps the normal link caption and hides protocol markers")
local shareRequest = click(guildLink,firstToken)
receive("LV\t"..shareRequest.."\t10411\t0");tick()
check(rendered("+4 Stamina",itemRef)==0,"unverified link metadata stays plain")
click(partyLink,secondToken)
local bagOwner = CreateFrame("Button","ChatShareBag")
bagLink=nativeBoots
receive("SYNC")
receive("B\t0\t1\t10411\t201\t"..stamina.."\t1\t"..firstToken)
receive("DONE")
tooltip:SetOwner(bagOwner);tooltip:SetBagItem(0,1)
editText,mouseFocus="",bagOwner
ChatEdit_InsertLink(nativeBoots)
local firstShare=chatLink
local function visibleChat(text)
    return (text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|H[^|]+|h",""):gsub("|h",""):gsub("|r",""))
end
check(visibleChat(firstShare)=="[Footpads of the Fang]","composer shows only the item caption")
check(SendChatMessage(firstShare,"WHISPER","Common","Recipient")=="sent","send wrapper preserves return value")
check(wireChat[1]==nativeBoots.."[AAF:"..firstToken.."]" and wireChat[2]=="WHISPER" and
    wireChat[3]=="Common" and wireChat[4]=="Recipient","send keeps native wire link, exact roll and destination")
check(visibleChat(filterChat("WHISPER",wireChat[1],2001))=="[Footpads of the Fang]",
    "recipient also sees only the item caption")
-- Re-sharing a received link must preserve that copy, independent of the hovered bag.
modifiedClick=true
SetItemRef(partyLink:match("|H([^|]+)|h"),partyLink,"LeftButton")
modifiedClick=false
local secondShare=chatLink
check(visibleChat(secondShare)=="[Footpads of the Fang]","re-sharing hides the identifier in the composer")
local both="Compare "..firstShare.." and "..secondShare
SendChatMessage(both,"PARTY")
check(wireChat[1]=="Compare "..nativeBoots.."[AAF:"..firstToken.."] and "..nativeBoots.."[AAF:"..secondToken.."]",
    "two identical item names keep distinct rolls")
SendChatMessage(secondShare.." then "..firstShare,"GUILD")
check(wireChat[1]==nativeBoots.."[AAF:"..secondToken.."] then "..nativeBoots.."[AAF:"..firstToken.."]",
    "editing and reordering links preserves their own metadata")
SendChatMessage("Removed both links","SAY")
check(wireChat[1]=="Removed both links","deleted links cannot leave stale metadata")
SendChatMessage(nativeBoots,"SAY")
check(wireChat[1]==nativeBoots,"plain links stay plain")
-- Typing after insertion can fill the byte budget. Keep the user's text and
-- native links, dropping optional metadata instead of truncating the message.
local boundary=string.rep("x",255-#firstShare)..firstShare
SendChatMessage(boundary,"SAY")
check(#wireChat[1]<=255 and wireChat[1]==string.rep("x",255-#firstShare)..nativeBoots,
    "send-time overflow preserves text and drops optional affix metadata")
SendChatMessage(firstShare.." |Hspell:123|h[Spell]|h|r","SAY")
check(wireChat[1]:find("|Hspell:123|h[Spell]|h|r",1,true)~=nil,"other hyperlink types are untouched")
mouseFocus=nil
ChatEdit_InsertLink(nativeBoots)
check(chatLink==nativeBoots,"plain link from another source cannot inherit the hovered copy")
editText,mouseFocus=string.rep("X",245),bagOwner
ChatEdit_InsertLink(nativeBoots)
check(chatLink==nativeBoots,"extended metadata never exceeds the native chat budget")

-- Model the native editor's raw byte allowance and atomic hyperlink insertion.
-- Unlike the old insertion spy, this exposes the third-link regression.
local function editor(limit)
    local edit = {text="", letters=limit, bytes=limit, scripts={}}
    function edit:GetText() return self.text end
    function edit:GetMaxLetters() return self.letters end
    function edit:GetMaxBytes() return self.bytes end
    function edit:SetMaxLetters(n) self.letters=n end
    function edit:SetMaxBytes(n) self.bytes=n end
    function edit:HookScript(event, fn) self.scripts[event]=fn end
    function edit:SetText(text)
        self.text=text
        if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end
    end
    function edit:Insert(text)
        local nextText = self.text..text
        if self.selection then
            nextText = self.text:sub(1,self.selection[1])..text..self.text:sub(self.selection[2]+1)
        end
        if #nextText <= math.min(self.letters,self.bytes) then self:SetText(nextText) end
        self.selection=nil
    end
    return edit
end
local function plain(text) return (text:gsub(":AAF:%x+|h", "|h")) end
local function relayPayload(start)
    local payload, nextPart, count, id = "", 1, 0
    for i=start+1,#sent do
        local sequence, part, total, hex = sent[i]:match("^RLY\t(%d+)\t(%d+)\t(%d+)\t(%x+)$")
        check(sequence~=nil and #sent[i]+4<=240,"each companion fits the existing addon request budget")
        check(tonumber(part)==nextPart and (not id or id==sequence),"companion parts are ordered and bound")
        id, nextPart, count = sequence, nextPart+1, tonumber(total)
        payload=payload..hex:gsub("%x%x",function(value) return string.char(tonumber(value,16)) end)
    end
    check(nextPart==count+1 and count<=11,"companion is complete and bounded")
    return payload
end
receive("RELAY\t1")
local baseline, enhanced = editor(255), editor(255)
mouseFocus=bagOwner
activeEdit=baseline
-- Establish the pre-affix capacity by calling the editor directly.
for i=1,6 do baseline:Insert(" "..nativeBoots) end
local nativeCount=select(2,baseline.text:gsub("|Hitem:",""))
check(nativeCount>=3,"fixture fits at least three ordinary links")
activeEdit=enhanced
for i=1,6 do ChatEdit_InsertLink(i%2==0 and secondShare or firstShare) end
check(plain(enhanced.text)==baseline.text,"affixed links retain exactly the original item capacity")
check(select(2,enhanced.text:gsub(":AAF:",""))==nativeCount,"every inserted item keeps its own affix")
check(enhanced.letters==255+35*nativeCount and enhanced.bytes==enhanced.letters,
    "raw limits compensate only for metadata actually present")
local before=#sent
SendChatMessage(enhanced.text,"WHISPER","Common","Recipient")
local expectedRecords={}
for i=1,nativeCount do expectedRecords[i]=i..":"..(i%2==0 and secondToken or firstToken) end
check(wireChat[1]==baseline.text and wireChat[2]=="WHISPER" and wireChat[4]=="Recipient",
    "wire chat preserves the complete native message and recipient")
check(relayPayload(before)=="7\t"..baseline.text.."\t"..table.concat(expectedRecords,","),
    "every crowded-message affix travels separately with its occurrence index")
local room=255-#plain(enhanced.text)
enhanced:Insert(string.rep("x",room))
enhanced:Insert("y")
check(#plain(enhanced.text)==255,"ordinary text retains the same exact 255-byte allowance")
before=#sent
SendChatMessage(enhanced.text,"CHANNEL",nil,2)
check(wireChat[1]==plain(enhanced.text) and #wireChat[1]==255 and wireChat[4]==2,
    "full native input reaches a public channel without truncation")
check(relayPayload(before)=="17\t"..plain(enhanced.text).."\t"..table.concat(expectedRecords,","),
    "send-time overflow cannot discard affixes")
enhanced:SetText(secondShare.." "..nativeBoots.." "..firstShare)
before=#sent; SendChatMessage(enhanced.text,"GUILD")
check(relayPayload(before)=="4\t"..plain(enhanced.text).."\t1:"..secondToken..",3:"..firstToken,
    "reordering and interleaving ordinary copies preserves the correct two affixes")
enhanced:SetText(firstShare)
check(enhanced.letters==290,"deleting other links releases their exact metadata allowance")
local fullBefore=string.rep("x",255-#nativeBoots)..firstShare
enhanced:SetText(fullBefore)
enhanced.selection={#fullBefore-#firstShare,#fullBefore}
ChatEdit_InsertLink(secondShare)
check(enhanced.text==fullBefore,"selected-link replacement cannot spend removed metadata as extra ordinary text")
enhanced:SetText(firstShare)
enhanced.selection={0,#firstShare}
ChatEdit_InsertLink(secondShare)
check(enhanced.text==" "..secondShare and enhanced.letters==290,"replacing a selected link retains the new copy")
enhanced:SetText("")
check(enhanced.letters==255 and enhanced.bytes==255,"clearing the editor restores native limits")
local alternate=editor(180)
activeEdit=alternate
ChatEdit_InsertLink(firstShare)
check(alternate.letters==215 and enhanced.letters==255,"separate chat windows retain their own original budgets")
before=#sent;SendChatMessage("plain text","SAY")
check(wireChat[1]=="plain text" and sent[#sent]=="RLC" and #sent==before+1,
    "ordinary sending cancels an abandoned companion")
activeEdit=nil

-- Exercise the stock/Bagnon modified-click entry point, including a cold immediate send.
do
    local ring="|cff0070dd|Hitem:20964:0:0:0:0:0:1021:0:60|h[Aquamarine Signet of the Whale]|h|r"
    local slot=1
    local parent={GetID=function() return 0 end}
    local button={GetParent=function() return parent end,GetID=function() return slot end}
    local defense=3*524288+42*4096+4*64+12
    receive("RELAY\t1\tBAG")
    receive("SYNC"); receive("B\t0\t1\t20964\t101\t"..defense.."\t1\t"..firstToken); receive("DONE")
    bagLink=ring
    tooltip:SetOwner(bagOwner); tooltip:SetBagItem(0,1)
    check(rendered("+4 Defense Rating",tooltip)==1,"exact bag contains the defense roll")
    rebuild(ring,tooltip)
    activeEdit,mouseFocus,modifiedClick=editor(255),nil,true
    ContainerFrameItemButton_OnModifiedClick(button)
    local id=sent[#sent]:match("^BC\t(%d+)\t0\t1\t20964$")
    check(id,"redrawing tooltip and detached focus still capture the clicked bag slot")
    local start=#sent
    SendChatMessage(activeEdit.text,"SAY")
    check(relayPayload(start)=="1\t "..ring.."\t1:@"..id,"immediate /say references the server capture")
    slot=2
    ContainerFrameItemButton_OnModifiedClick(button)
    local id2=sent[#sent]:match("^BC\t(%d+)\t0\t2\t20964$")
    check(id2 and id2~=id,"same-name second slot has a separate capture")
    receive("BT\t"..id2.."\t20964\t"..secondToken)
    receive("BT\t"..id.."\t20964\t"..firstToken)
    for channel,code in pairs({SAY=1,PARTY=2,PARTY_LEADER=51,RAID=3,RAID_LEADER=39,RAID_WARNING=40,
        GUILD=4,OFFICER=5,YELL=6,WHISPER=7,EMOTE=10,CHANNEL=17,BATTLEGROUND=44,BATTLEGROUND_LEADER=45}) do
        start=#sent; SendChatMessage(activeEdit.text,channel)
        check(relayPayload(start)==code.."\t "..ring.." "..ring.."\t1:"..firstToken..",2:"..secondToken,
            channel.." retains both exact rolls and full native text")
        local posted=filterChat(channel,ring.."[AAF:"..firstToken.."]",940)
        modifiedClick=false; SetItemRef(posted:match("|H([^|]+)|h"),posted,"LeftButton")
        local request=sent[#sent]:match("^L\t(%d+)\t20964\t"..firstToken.."$")
        check(request,channel.." click requests the first copy")
        receive("LV\t"..request.."\t20964\t"..defense);tick()
        check(rendered("+4 Defense Rating",itemRef)==1,channel.." displays the ring's affix")
    end
    receive("BT\t"..id2.."\t20964\t")
    start=#sent; SendChatMessage(activeEdit.text,"SAY")
    check(relayPayload(start)=="1\t "..ring.." "..ring.."\t1:"..firstToken,
        "an ordinary bag share does not discard the other ring's bonus")
    activeEdit,modifiedClick=nil,false
end
do
    receive("RELAY\t1\tBAG\t2")
    LOOT_ITEM_PUSHED_SELF, LOOT_ITEM_PUSHED_SELF_MULTIPLE = "You receive item: %s.", "You receive item: %sx%d."
    ERR_QUEST_REWARD_ITEM_S, ERR_QUEST_REWARD_ITEM_MULT_IS = "Received item: %s.", "Received %d of item: %s."
    local belt = "|cffa335ee|Hitem:23219:0:0:0:0:0:0:0:60|h[Girdle of the Mentor]|h|r"
    for i, token in ipairs({firstToken,secondToken}) do
        receive(table.concat({"PN",23219,0,0,1,1,"Tester",token},"\t"))
        local result=filterChat("LOOT",format(LOOT_ITEM_PUSHED_SELF,belt),2100+i)
        check(result:find(":AAF:"..token,1,true),"same-name satchel receipt keeps its own roll")
    end
    receive(table.concat({"QN",23219,0,0,2,1,"Tester",secondToken},"\t"))
    check(filterChat("SYSTEM",format(ERR_QUEST_REWARD_ITEM_MULT_IS,2,belt),2103):find(secondToken,1,true),
        "quest reward summary keeps the selected copies' roll")
    check(filterChat("SYSTEM","Group reward: "..belt.."[AAF:"..firstToken.."]",2104):find(":AAF:"..firstToken,1,true),
        "cooperative reward system link retains its signed roll")
    LOOT_ROLL_NEED_SELF, LOOT_ROLL_GREED = "You have selected Need for: %s", "%s has selected Greed for: %s"
    LOOT_ROLL_ROLLED_NEED, LOOT_ROLL_WON, LOOT_ROLL_ALL_PASSED = "Need Roll - %d for %s by %s", "%s won: %s", "Everyone passed on: %s"
    LOOT_ROLL_PASSED_AUTO_FEMALE="%s automatically passed on: %s because she cannot loot that item."
    local function roll(kind,self,name,number,vote,auto,text,id)
        receive(table.concat({"RN",23219,0,0,kind,self,name,number,vote,auto,firstToken},"\t"))
        check(filterChat("LOOT",text,id):find(":AAF:"..firstToken,1,true),"native group roll "..id)
    end
    roll(0,1,"Tester",0,0,0,format(LOOT_ROLL_NEED_SELF,belt),2110)
    roll(0,0,"Other",128,2,0,format(LOOT_ROLL_GREED,"Other",belt),2111)
    roll(0,0,"Other",42,1,0,format(LOOT_ROLL_ROLLED_NEED,42,belt,"Other"),2112)
    roll(1,0,"Other",42,1,0,format(LOOT_ROLL_WON,"Other",belt),2113)
    roll(2,0,"",0,0,0,format(LOOT_ROLL_ALL_PASSED,belt),2114)
    roll(0,0,"Other",128,0,1,format(LOOT_ROLL_PASSED_AUTO_FEMALE,"Other",belt),2115)
    activeEdit, modifiedClick, bagLink = editor(255), true, belt
    activeEdit.IsShown=function() return true end
    local function capture(pattern)
        check(sent[#sent]:match(pattern),"capture exact native source "..pattern)
        activeEdit:SetText("")
    end
    HandleModifiedItemClick(GetInboxItemLink(3,2))
    capture("^CC\t%d+\tS\t5\t50\t23219$")
    HandleModifiedItemClick(GetTradeTargetItemLink(3))
    capture("^CC\t%d+\tT\t1\t3\t23219$")
    HandleModifiedItemClick(GetGuildBankItemLink(2,7))
    capture("^CC\t%d+\tS\t6\t207\t23219$")
    HandleModifiedItemClick(GetLootSlotLink(4))
    capture("^CC\t%d+\tS\t0\t4\t23219$")
    receive("BEGIN\t6\t1000")
    receive("C\t1000\t207\t23219\t318\t"..strength.."\t1\t\t"..secondToken)
    receive("END\t1000")
    HandleModifiedItemClick(GetGuildBankItemLink(2,7))
    check(activeEdit.text:find(secondToken,1,true),"guild bank Shift-click uses the published copy")
    activeEdit:SetText("")
    event("START_LOOT_ROLL",51)
    HandleModifiedItemClick(GetLootRollItemLink(51))
    check(activeEdit.text:find(":AAF:D%d+|h"),"an immediate roll share stays bound while its snapshot is in flight")
    local beforeRollSend=#sent
    SendChatMessage(activeEdit.text,"WHISPER",nil,"Other")
    check(#sent==beforeRollSend,"an unresolved roll is held before sending")
    activeEdit:SetText("")
    receive("BEGIN\t1\t1001")
    receive("C\t1001\t0\t23219\t812\t"..strength.."\t1\t\t"..firstToken)
    receive("END\t1001")
    tick()
    check(wireChat[2]=="WHISPER" and wireChat[4]=="Other" and relayPayload(beforeRollSend):find(firstToken,1,true),
        "the queued message retains the original recipient and verified roll")
    HandleModifiedItemClick(GetLootRollItemLink(51))
    check(activeEdit.text:find(firstToken,1,true),"roll popup handles a late snapshot and a cold tooltip")
    activeEdit:SetText("")
    SendMailFrame.visible = true
    PickupContainerItem(0,1)
    local first=sent[#sent]:match("^BC\t(%d+)\t0\t1\t23219$")
    ClickSendMailItemButton(1)
    UseContainerItem(0,2)
    local second=sent[#sent]:match("^BC\t(%d+)\t0\t2\t23219$")
    check(first and second and first~=second,"compose remembers separate source slots for duplicate attachments")
    receive("BT\t"..first.."\t23219\t"..firstToken)
    receive("BT\t"..second.."\t23219\t"..secondToken)
    for index,token in ipairs({firstToken,secondToken}) do
        SendMailAttachmentButton_OnClick({GetID=function() return index end})
        check(activeEdit.text:find(token,1,true) and composeItems[index]==belt,"sharing an attachment keeps it attached")
        activeEdit:SetText("")
    end
    event("MAIL_CLOSED")
    auction.link=belt
    HandleModifiedItemClick(GetAuctionItemLink("list",1))
    local req=sent[#sent]:match("^AL\t(%d+)\t2\t")
    check(req and activeEdit.text=="","cold auction capture waits for the authorized listings")
    for i,token in ipairs({firstToken,secondToken}) do
        receive(table.concat({"AO",req,23219,i,i==1 and strength or stamina,1,token},"\t"))
    end
    receive("AE\t"..req)
    check(auctionChoices and #auctionChoices==3,"indistinguishable auctions offer their two signed rolls")
    auctionChoices[3].func()
    check(activeEdit.text:find(secondToken,1,true) and not activeEdit.text:find(firstToken,1,true),"auction choice shares only its selected copy")
    activeEdit,modifiedClick=nil,false
end
print("PASS: "..checks.." affix UI checks (Lua 5.1)")
