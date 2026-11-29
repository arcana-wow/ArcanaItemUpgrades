# ArcanaItemUpgrades

## Item links in chat (1.18.14)

Click an item receipt or Shift-click a physical item into chat to share its
rolled Arcana stat. A recipient with the addon can click the link or forward
it. Links signed by the matching Test server retain the roll after a restart.
The snapshot records the stat at the time of sharing.

Satchel receipts, boss loot, crafts, quest rewards, group rolls, cooperative
rewards and bot messages carry the awarded copy. The addon can also share
from bags, equipment, personal and guild banks, inspection, trade, buyback,
loot, mail and auctions. When Wrath exposes identical auction listings with
different rolls, choose the affix to share. For an outgoing attachment whose
source the client lost, reattach it from the bag and Shift-click it again.
Recipe previews and catalog entries describe an item before any copy is rolled.

## Chat capacity (1.18.10, Test)

On a server advertising affix relay version 1, linking affixed items keeps the
editor's original native-link/text allowance. Hidden local hyperlink metadata
receives only its own extra raw space; removing links or clearing the editor
releases it. Multiple copies keep their own affixes when reordered or shared.
The addon sends bounded companion packets before the unchanged native chat
message. The server verifies each signed snapshot and adds it after normal
message validation, through the original chat routing and permissions. Older
servers keep the legacy protocol. This release retains the 1.18.9 logout guards
and saved-operation reconciliation.

Lua regression coverage models native insertion limits, crowded messages,
selection replacement, separate edit boxes, and all retained metadata at send.
Actual client chat rendering and logout/exit acceptance remain manual checks.

## Heirloom satchel loot compatibility (1.18.3)

Registers the missing heirloom-quality color in Wrath's Lua UI table using the
client's own color API, preserving an existing entry from another addon.
This prevents the native loot window from stopping midway through drawing an
heirloom reward, leaving blank slots/page controls or an unclickable item after
reopening. The compatibility file loads at addon startup; no panel needs opening.
The server still unlocks the family on first opening and consumes the satchel
only when the physical copy is collected. This addon update needs no server
rebuild, client patch replacement or cache deletion. Restart WoW after installing.

## Heirlooms (1.17.0)

The compact Heirloom tab offers clearly selected **Unlocked** (discovered,
0–99%), **Completed** (100%) and **All** collections. Search sits below the
armor/weapon/slot filter and stays scoped to the selected collection. Names and
original/family IDs match literally without case sensitivity; typing is debounced
locally and sends no database request. Snapshot rows are staged and rendered once
at completion. Native icons are available without warming the item cache.

Normal/heroic versions and tier variants share a single family. Receiving an
eligible original discovers it at 0% without destroying it. Forge accepts gold,
Triumph, Frost, Wintergrasp Marks, Dogtags, Arcana Legacy Emblems, Badges of
Justice or a matching original. Legacy Emblems and Badges of Justice each add
1–3% progress, matching Triumph. Hover the
original picker or chosen copy for its actual bag tooltip. Confirmations show
hoverable payment links. Insufficient carried payment disables Forge and displays
red guidance. The server revalidates payment and exact original identity.
Spending stops at completion, retaining unused selected units; the last consumed
unit is charged in full. Green progress feedback uses the committed receipt.

At 100%, any account character can conjure permanent account-bound copies for
free. Spare copies are allowed; Unique-Equipped follows the original item.
Same-account mail is allowed. Copies cannot be recycled, sold, disenchanted or
traded. Durable receipts reconcile missed replies without duplicate charges.

Custom stats, procs and set tooltips follow levels 1–80. Heirloom set bonuses
count only distinct pieces from the same heirloom set. Both heirloom Warglaives
are required for their haste proc. Install the matching five-DBC patch-4.MPQ.
Tooltips explicitly preview stats, procs and set amounts at your current level,
including when inspecting another character. Set activation reflects the
inspected equipment; actual combat values always use the wearer's level.
Proc replacement matches native spell descriptions, preserving rating stats
and other tooltip text that also begins with `Equip:`.

Run all Lua checks with `for test_file in tests/*_test.lua; do lua5.1 "$test_file"; done`.

## Recycling (1.11.0)

The Recycle tab accepts exactly ten carried equipment items of current ilvl 187
or higher at level 80. Drag an item from a bag into an empty slot, or click an
empty slot to choose from compatible inventory items. Right-click a filled slot
to remove it. Different copies of the same item are tracked separately.

Total vendor value, the 50% recycling tax and the gold returned are displayed
before confirmation. Rewards arrive inside an **Arcana Salvage Satchel**. Open it
from your bags to collect gold and any successful independent bonus rolls:
50% Tempering, 15% Recalibration and 5% Ascension on SYS-1 Test. Expand the
Ascension tier odds to see the tier distribution after a successful Ascension
roll. At an average ilvl of 284, an eligible batch has a 3.8365% chance of Apex.

Recycling destroys the selected items and their gems, enchants, Tempering and
Affixes. A quote lasts 30 seconds and is invalidated by inventory changes.
The addon checks the saved result after a missed reply or reload, so reconnecting
does not submit another batch. Timed Tempering rewards expire 24 hours after
recycling even while the satchel is unopened. Full bags or the gold cap leave
unclaimed contents inside the satchel.

Run `lua5.1 tests/recycling_protocol_test.lua` and
`lua5.1 tests/recycling_ui_test.lua` from this addon directory. CI also runs all
existing item-service Lua suites. Actual UI scale and native bag-addon dragging
still require review in the 3.3.5a client.

The optional World of Warcraft 3.3.5a companion UI for Arcana's server-side
item upgrade system.

## Features

- Adds a draggable Arcane Focus minimap shortcut and saves its position.
- Uses a 3.3.5a-compatible addon-message initialization path and retries
  minimap-button installation after entering the world.
- Adds a compact, top-layer **Upgrades** shortcut to the character sheet.
- Lists eligible equipped items and their server-owned rank from 0/5 to 5/5.
- Uses a bounded scrolling list that cannot overlap the footer at maximum
  equipment capacity.
- Provides one **Upgrade** button, followed by an exact choice between every
  available payment item. Each choice shows the consumed item's full server
  name, quality color, icon, count, and normal item tooltip. The always-visible
  icon and full source name are centered together within the choice button, and
  an open chooser follows selection changes.
- Confirms every consumption, with a stronger confirmation for a Legendary
  token that jumps an item directly to 5/5.
- Adds the rank, distinct stat and armor bonuses, and server-calculated
  effective armor, stats, resistances, block, and weapon damage to upgraded
  equipped-item tooltips.
- Synchronizes automatically after entering the world, equipment changes, and
  successful addon or NPC upgrades, with bounded retries so tooltips do not
  depend on opening the upgrade panel.
- Supports `/upgrades` and `/itemupgrades`.

The addon never calculates or writes a rank. It sends a request to the realm,
which revalidates the equipped item, payment item, expiry, rank, combat state,
and location before applying an upgrade.

Remote upgrades are available only while the character is alive, out of
combat, in the open world or PvE dungeons and raids. Battlegrounds and arenas
remain blocked. The Item
Upgrader NPC in major cities is the full fallback and does not require this
addon.

## Install

Copy the `ArcanaItemUpgrades` directory into the client's `Interface/AddOns`
directory so this file exists:

```text
Interface/AddOns/ArcanaItemUpgrades/ArcanaItemUpgrades.toc
```

Fully restart the client after first installation. Open the panel with the
minimap button, character-sheet button, or `/upgrades`.

## Compatibility

- Client interface: `30300` (Wrath of the Lich King 3.3.5a).
- Server: Arcana's `arcana-mod-item-upgrader` module and its addon bridge.
- Protocol prefix: `AUI` over a self-whisper addon message.

Ordinary clients without this addon remain fully supported through the NPC.

## Protocol

Client requests:

```text
CMD<TAB>SYNC
CMD<TAB>UPGRADE<TAB>equipment-slot<TAB>UNCOMMON_MATCH|RARE_WILD|EPIC_MATCH|EPIC_WILD|DUP|LEGEND
```

Server replies are framed with `BEGIN` and `END`; `BEGIN` carries the maximum
rank plus the distinct general-stat and armor percentages per rank. Each `SLOT`
line contains the equipped entry, authoritative rank, family, exact payment
counts, and the item entry represented by each payment choice. `STAT`, `VALUE`,
and `DAMAGE` lines
contain authoritative base and effective item values. `RESULT` and `ERROR`
carry the player-facing outcome. The server consumes the control messages so
they are never relayed as chat.

## Repository and releases

This addon intentionally lives in its own private repository in the Arcana
GitHub organization. Tagged release archives must contain one top-level
`ArcanaItemUpgrades` directory ready to extract into `Interface/AddOns`.

## Security boundary

The UI is convenience only. Editing Lua state or crafting addon messages does
not bypass server checks. The module is the sole authority for ranks, token
ownership, token expiry, eligible slots, and payment consumption.

## Arcana bonuses and recalibration (1.6)

The equipment panel includes a Recalibrate button for the separate random
bonus, including bonus-eligible relics with no native upgradable stats. A
confirmation captures the exact equipped item and its bonus revision. The
server consumes one permanent Arcana Recalibration Sigil after committing the
replacement. The next stat is different and its amount may be lower.

The AAF self-whisper protocol supplies per-instance bonuses for bags,
equipment, bank, buyback, trade, inspection, loot, rolls, mail and auctions.
Bonuses appear as green `+N Stat` text in the enchant area, immediately above
a permanent native enchant when present and before sockets, durability or
requirements. Enchant placement starts below the localized equipment-type row,
so green Heroic/header labels stay at the top. Red profession/runeforging
enchants are recognized by their localized enchant requirement. The renderer
extends a native left-hand text row; existing right-hand prices, wrapped set
text and socket font strings retain their contents and anchors.

An unchanged hover reuses its resolved bonus through native tooltip rebuilds.
Equipment, bags and bank slots use one current authoritative synchronization.
If a newly moved bag item is hovered before that synchronization completes, an
invisible reserved line prevents the tooltip from changing height while its
exact instance reply arrives. Cold inspection hovers reserve the same space.
Other items are cached only for the exact tooltip context and slot, never by
item entry or link alone. Inventory, equipment, bank, buyback and trade events
invalidate those contexts; rerolls refresh an open tooltip. In-flight requests
are deduplicated and expire after five seconds.

Opening the native inspection window preloads at most 17 equipped slots,
excluding shirt and tabard, at one request per 100 ms. Native links that arrive
late can join this initial pass for five seconds; there is no repeated full-gear
refresh. The existing AAF server protocol supplies authoritative bonuses from
memory without a new server build or database query. Preloads and hovers share
requests and a cache bound to the open window, character GUID, equipment slot,
and complete item link. A reply may warm an unhovered slot but cannot draw on
another item or reopen a hidden tooltip. Closing inspection, changing character,
or an inventory event for the inspected character clears those cached instances.
Inventory events cannot reset that opening's 17-request preload budget.

Inspection retains its binding through native `SetOwner` hide/rebuild cycles.
Leaving a slot clears the tooltip binding while the open window can retain its
reply for up to 30 seconds. Hovering a cached slot displays the last confirmed
value immediately and revalidates it after one second; rejected replies clear
it with bounded retry backoff. Other inspection providers without a native
window use the existing per-hover lifecycle. A cold first hover can still wait
for a server round trip. Snapshot publication is order-independent:
a complete loot, mail or auction snapshot is paired with its native window
whether the addon message or the native UI event arrives first. Loot tooltips
retain an owner- and window-bound slot across native tooltip clears, asynchronous
item-data completion, page updates, and loot-slot changes. A delayed redraw can
therefore restore the same bonus without another mouse movement, while closing
the corpse, clearing the slot, or changing tooltip context invalidates that
retained view. If another auction addon raises an extra or delayed result event
after that one-shot snapshot has been consumed, hovering a listing requests
that exact visible identity from the server's bounded current-page cache.
Replies are tied to the current auction-page epoch, so a delayed reply cannot annotate a replacement
page.

The stock auction API cannot distinguish listings with identical native item
links, seller and prices. If their bonuses differ, the addon displays an
ambiguity message rather than another listing's bonus.

Run lua5.1 tests/affix_protocol_test.lua and lua5.1 tests/affix_ui_test.lua from
this repository. Actual client rendering requires an in-game check.

### Tooltip regression checks (1.6.8)

CI runs the protocol and UI suites under Lua 5.1 and includes all three Lua
files in the install archive. The UI model clears and rebuilds native tooltip
font strings on every `Set*` call. It covers enchant placement, repeated
rebuilds, same-link items in different slots, inventory invalidation, rerolls,
stale/duplicate/expired replies, request deduplication, inspection, snapshots,
localized boundaries, socket anchors, permanent-enchant ordering, synchronized
bag and bank bonuses, late loot completion, closed-context rejection, paged
duplicate loot items, native loot-tooltip rebuilds, cold-cache item data,
loot-slot changes, owner and same-link context isolation, early and late auction
snapshots, replacement auction pages, exact auction recovery after duplicate
result events, stale recovery rejection, both persisted stat-policy versions,
and native/third-party text preservation. Inspection regressions also model
`SetOwner` hide/rebuild cycles, delayed replies at low level and level 80,
background revalidation and rejection backoff, genuine leave/close, hidden
replies, identical links on different bots or slots, inventory replacement,
timeouts and transitions back to the owner's equipment. Coverage also includes
Heroic/localized headers, red enchants, reserved inspection space, shared preload
requests, immediate warm hovers, cache age, identical links in separate slots,
window/character/equipment invalidation, cold links, expired preload replies,
and the 17-slot/rate/startup bounds. Actual tooltip sizing
and interaction with installed addons still require an in-game check. Restart
the client after installing an update.

### 1.6.9: colored armor tooltip placement

Native armor values stay with the base item stats even when shown in green.
Arcana bonus lines appear after those stats and before enchantments. Localized
armor templates, cold-cache placeholders and repeated tooltip rebuilds are
covered by the Lua 5.1 UI regressions.

### 1.7.0: exact-instance upgrade tooltips

Equipment, bag and bank upgrade tooltips request the exact owned position with
`CMD<TAB>ITEM<TAB>request<TAB>E|B<TAB>first<TAB>second<TAB>expected-entry`.
Inventory positions are native client slots 1–74 with second=0; bag positions use the
native bag ID and one-based slot (including bank bag -1). The server resolves
ownership and eligibility, reads the rank by GUID, and returns `IBEGIN` with
request, GUID, entry, rank, maximum rank, stat percent and armor percent.
Existing STAT/VALUE/DAMAGE rows use `I<request>` instead of equipment slot;
`IEND` publishes the complete result. `IMISS` represents unavailable/ineligible
items, not rank zero. Requests are limited to 20 per second per player.

Identical native links never share results across positions. Equipment/bag/bank
changes, upgrade syncs and level changes invalidate pending and cached values.
Delayed replies cannot annotate a moved item, another hover, or a closed tooltip.
Requests expire after five seconds with at most three attempts per unchanged
position. Unknown tooltips and other players do not borrow owned-item ranks.
BEGIN advertises tooltip protocol version 2 in its fifth field. No hover
requests are sent before that capability is received. This requires the
corresponding server module update; old servers safely leave
upgrade tooltip information unavailable. The equipped-item upgrade panel and
NPC operations retain their existing protocol. Run `lua5.1 tests/upgrade_tooltip_test.lua`
alongside the existing affix suites before packaging.


## Three upgrade tabs (1.8.0)

Open `/upgrades`, or choose **Item Upgrades** in ArcanaPartyDraft. **Tempering**
raises the existing rank; **Affixes** recalibrates the independent bonus;
**Ascension** raises item level through 200, 226, 245, 264 and 284. Select an
equipped item, hover the next-tier preview, then confirm its token cost.
Ascension requires level 80, alive and out of combat. PvE dungeons and raids
are supported.
The Item Upgrades NPC supplies all three services and sells the tokens.

Install the matching Ascension `patch-4.MPQ` while the client is closed. Native
item links and inspection then show ascended stats, art, sockets and procs.
The addon also resolves mixed-tier set bonuses from the realm for self and
nearby inspection tooltips; cached responses are bounded and stale/spoofed
responses are discarded. Server confirmation always validates the exact item.

Run all `tests/*_test.lua` with Lua 5.1. The Ascension tests cover all tiers,
three-tab behavior, confirmation, eligibility, stale selection/replies,
timeouts, mixed-set descriptions and inspection ownership.

## Catalogue and clarity update (1.9.0)

The Affixes list shows the actual bonus and Ascension shows only each equipped
item's current ilvl. Its token instruction is a clickable item link, with no
owned-count label. Missing payment still disables Ascend Item.

In Ascension, type a name or item ID in Search. As of 1.9.1, at least one
non-whitespace character is required; an empty field sends no request. Results show
original items, including named native suffix variants. Hover previews the next
eligible tier; click opens a scrollable original/all-tier comparison. Set
descriptions come from the server's scaled set mapping. Previews omit personal
Tempering and Arcana affixes. Use Results to return to the list and My equipment
to return to the upgrade controls.

Search waits 500 ms after typing stops. Pages contain 20 results. Search and
detail requests share a 550 ms client spacing and an independent server limit
of two requests per second. Both caches are limited to 64 entries and reset on
world entry; stale, partial and foreign replies never populate the view.

Requires the matching catalogue-enabled server modules. The Ascension MPQ and
ArcanaPartyDraft 0.19.1 are unchanged. All eight Lua test scripts run in CI.

### 1.9.1: compact upgrade controls and catalogue navigation

Each tab describes the selected item's eligibility. Temper Item and Recalibrate
Item are centered directly beneath those details; Affixes shows only its sigil
counter there, while the equipment rows retain their actual bonus values.
Unavailable Tempering items are labeled consistently in the row and selection.

Search is below Ascend Item. Its results contain original item names only, with
an X to return to equipment from either the results or comparison. Double-click
an equipped item in Ascension to open its original/all-tier comparison directly;
the exact native suffix family is retained. Comparison cards copy native socket
graphics, including meta sockets, beside the localized socket labels. Search
retains its 500 ms debounce, shared rate limit, bounded caches and stale-response
checks. Clearing/closing the search cancels pending requests and previews.
Background refreshes leave unrelated equipment tooltips open.

Only clicking the required token's name opens its item tooltip. Hovering that
name or the surrounding instruction does nothing. Payment confirmations and
server validation remain authoritative. Actual rendering still needs in-game
review at the owner's UI scale.

### 1.10.0 — comparisons and permanent equip stats

Search results and comparison cards use solid backgrounds. Results preview the
original item on hover; click to view all versions. Double-clicking equipped
items opens comparison directly without changing the search field. Clearing
the field cancels the search while preserving focus; clicking outside or Escape
releases it. Shift-clicking an item while focused inserts its name and performs
an exact item-ID lookup through the existing 500 ms debounce and bounded cache.
Focus survives the native Shift-click mouse press until the item link is inserted
on release; modified clicks outside that insert no item still release focus.

The unchecked-by-default **Compare items** box beside the preview button enables
current equipment on the left and the next Ascension template on the right. The
current tooltip includes personal enchants, gems, Affixes and Tempering; the next
version is a base template preview. Closing, switching tabs or leaving the button
hides both. Selected headings contain only the item name, with feature-specific
eligibility and explicit rank-5/item-level-284 completion messages below.

Tempering tooltips accept the realm's permanent equip-stat projection, including
Attack Power effects on original trinkets. The server applies the same cached
effect mask to eligibility, effective-value reporting and aura scaling.

### 1.10.1 — concise confirmations

Ascension confirmation shows the selected item, destination item level and exact
Ascension token consumed. Recalibration confirmation shows the selected item and
its current bonus stat and amount. This is an addon-only text update; the server
protocol and payment validation are unchanged.

### 1.12.1 — recycling review and bag affix fixes

The Recycle tab shows ten item slots and four concise description bullets.
Item names omit PvP/PvE tags; the status line, value breakdown and odds controls
are removed. The return remains floor(50% of the total vendor value) and all
server eligibility, category probabilities and reward rules remain unchanged.
Failures use the normal game error area rather than a status row.

Recycle opens an opaque confirmation containing the destruction warning, ten
item names, a final question, and Recycle/Cancel buttons. Cancel and Escape keep
the selected batch. Expired quotes renew automatically while this tab is open;
renewal never commits or reopens confirmation. Inventory changes, restrictions,
stale responses and duplicate clicks still fail closed, with durable STATUS
recovery after an uncertain commit.

Bag affixes retain a pending reply across a provider's SetOwner/hide/SetBagItem
refresh. An actual leave retires the binding on the next update; different
positions, links or inventory generations never share an affix result.

Install alongside the updated client patch containing Arcana Salvage Satchel
194800 with stock display 56915 (`INV_Misc_Bag_15`). No server rebuild is needed.
Run every `tests/*_test.lua` with Lua 5.1 before packaging. Regression coverage
includes cancellation/expiry/renewal, exact batch recovery, delayed/duplicate
replies, restrictions, opaque modal input, and bag-provider refresh cycles.
Actual game rendering and interaction still require a client check.

### 1.12.2 — average level and native bag tooltip completion

The Recycle tab again shows the selected items' average ilvl above smaller
bullet text. The average resets while inventory is invalid and after completion.

Bag affixes resolve an exact position when a snapshot has no row, instead of
treating a missing row as a permanent no-affix decision. A snapshot spanning a
bag mutation is not considered fresh. Native item-data tooltip rebuilds restore
the already verified affix on the next update, only while owner, live position,
full link and inventory generation still match. Hyperlinks, other tooltip
contexts and genuine leaves discard this retained binding. No item bonus is
changed or rolled by these display fixes.

The accompanying Test data migration shortens item 194800's description to
"Contains your recycling proceeds." The existing satchel icon MPQ is retained.


### Recycling restriction messages (1.13.1)

Clicking an empty recycling slot reports the actual restriction: level 80,
being alive and out of combat, finishing a cast, or leaving an instance.
Other server restrictions, including an open trade window or temporary service
unavailability, keep their original message across repeated clicks. Refresh
is requested only when the inventory snapshot is unavailable. Reaching level
80 refreshes eligibility automatically. All recycling eligibility and commit
checks remain enforced. This addon-only update requires no server build,
restart, client MPQ replacement or item-cache reset.

### Recycling picker (1.13.0)

The item picker shows only names and ilvls, stays open while filling the next
empty slot (wrapping after slot 10), and closes when ten items are selected.
Drag its title bar to move it within the screen. Clear all appears alongside
the average ilvl when anything is selected. Autofill highest ilvl replaces the
selection with the ten highest eligible carried instances, with bag/slot order
for ties; with fewer than ten it selects what is available and stays open.
Autofill has no tooltip. Both actions invalidate old quotes and cannot change a
batch awaiting its durable commit receipt. Recycling still requires explicit
confirmation. The compact nine-row picker preserves and clamps scrolling as
selected items leave the list.


## Version 1.14.0 — PvE instance access

Tempering, affix rerolls and Ascension are available inside dungeons and raids
while alive and out of combat. Server checks still enforce ownership, costs,
eligibility and transaction safety. Arena and battleground access is blocked.
Recycling keeps its existing location restrictions.

### 1.16.0 — heirloom browsing

Heirlooms use compact icon/name/status rows with a selection highlight, matching
the other upgrade lists. One grouped Filter menu covers armor, weapons and
accessories; its active selection and Clear button are visible beside it.
Progressing/Unlocked and search previews remain available. The separate drop
sources section has been removed. Forge quotes, confirmations and account
progression use the unchanged authoritative server protocol.

## Heirloom crafting and tooltip correction (1.18.0)

Unlocked items sort by progress, then name. Collection selectors share a fixed
window/list size. Forge uses a compact item/currency-link confirmation and a
gold coin icon. The green gain sits beside current progress.

Conjure automatically accepts its free server quote, then uses the server's
three-second crafting spell. The cast bar says Creating: <item>. Interruptions
award nothing; the existing durable receipt remains the authority for retries.
Requires the matching certified server and client Spell.dbc (spell 310000).

Every catalogue item gets the level-range line, including stat-only items.
Native item effect wording identifies proc lines before replacement, preserving
ratings, enchants and unrelated addon text. First catalogue previews wait for a
level-matched server acknowledgement; warm hovers reuse a per-level cache and
rapid hover changes are coalesced. Search remains local and debounced.

## Original-item Forge selection (1.18.1)

Original-item confirmations say **destroy**. The quantity and Amount label are
hidden for this source; each Forge uses exactly one explicitly selected copy.
Switching heirlooms clears the old copy and its dropdown label. Available copies
show a selection prompt instead of a missing-currency error, and selecting a
matching bag item enables Forge. Stale menu callbacks, wrong-family items and
changed bag slots cannot be submitted. These checks are local and do not add
server requests; the server still validates the item GUID and payment.

Addon-only update for the existing 1.18.0 Test server/client patch.

## 1.18.2 Test balance catalogue

Heirloom effect descriptions now follow approved catalogue v3.2, including
Classic/TBC/Wrath rare budgets at levels 60/61 and 70/71, and the 70% original
ceiling through each original's required level. Requires the matching certified
server balance release and client patch. No saved collection state is reset.

## Equipment list presentation (1.18.4)

Cloaks appear immediately after shoulders. Shirts and tabards are omitted from
the equipment services. Ascension lists only equipment with a server-provided
next ascension path; level and token availability still appear as eligibility
messages. Filtering preserves native equipment IDs and resets hidden selection
and excessive scroll offsets. Run all Lua 5.1 suites before packaging.

### SYS-1 Ascension gear Test preview

Version 1.18.11 aligns wearer-level Primal Blessing, Redemption and Nordrassil
set descriptions and the restored percentage bonuses with the Test balance
data. The incomplete Hakkari heirloom pair omits its unreachable bonus.
Ascension catalogue previews show the lower qualifying or native bonus where
a selected tier lacks enough distinct pieces. Use the paired Test patch.
