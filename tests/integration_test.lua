--[[
	Offline logic test for zzzz_manual_inv_layout_mcm.script.

	Runs the real mod script against tests/mock_env.lua (a small stand-in for
	the Anomaly inventory UI) and drives it with simulated mouse input.
	Checks placement, moves, drag preview, filters, drops from other
	containers, save/load and reset. Run from the repo root:

		luajit tests/integration_test.lua
--]]

package.path = "tests/?.lua;" .. package.path
local E = require("mock_env")
local SCRIPT = "gamedata/scripts/zzzz_manual_inv_layout_mcm.script"

local gui = E.Inventory.new()
E.install_globals(gui)
E.SETTINGS = {}
local env = assert(E.load_mod(SCRIPT))
E.CALLBACKS.load_state({})
E.CALLBACKS.actor_on_first_update()

local function set_opt(name, value)
	E.SETTINGS["manual_inv_layout/" .. name] = value
	E.CALLBACKS.on_option_change()
end
set_opt("filter_dim", false)
local FAST = os.getenv("MIL_FAST") ~= "0"
set_opt("fast_hit", FAST)
print("mode: " .. (FAST and "fast cursor->cell" or "probe scan"))

local bag = E.Container.new("actor_bag", gui, { ox = 0, oy = 0, cols = 10, vh = 2400 })
local npc = E.Container.new("npc_bag", gui, { ox = 1000, oy = 0, cols = 10, vh = 600 })
local equ = E.Container.new("actor_equ", gui, { ox = 2000, oy = 0, cols = 6, vh = 200, manual = true })
gui.CC = { actor_bag = bag, npc_bag = npc, actor_equ = equ }
for slot = 1, 2 do
	local c = E.Cell.new(equ, slot, true)
	c.cell:SetWndPos(E.V():set(0, (slot - 1) * 90))
	c.cell:SetWndSize(E.V():set(250, 82))
	equ.cell[slot] = c
end

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------
local passed, failed = 0, 0
local function check(cond, msg)
	if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. msg) end
end

local function area_of(cc, id)
	local ci = cc.cell[cc.indx_id[id]]
	return ci and ci.area and ci:IsShown() and ci.area
end

local function pos(cc, id)
	local a = area_of(cc, id)
	return a and (a.y .. "," .. a.x) or "none"
end

local function cell_of(cc, id)
	return cc.cell[cc.indx_id[id]]
end

local function no_overlap(cc)
	local occ = {}
	for _, ci in pairs(cc.cell) do
		if ci:IsShown() and ci.area then
			local a = ci.area
			for r = a.y, a.y + a.h - 1 do
				for c = a.x, a.x + a.w - 1 do
					local k = r .. ":" .. c
					if occ[k] then return false end
					occ[k] = true
				end
			end
		end
	end
	return true
end

local function shown_cells(cc)
	local n = 0
	for _, ci in pairs(cc.cell) do if ci:IsShown() then n = n + 1 end end
	return n
end

local function snapshot(cc)
	local t = {}
	for id in pairs(E.RUCK) do t[id] = pos(cc, id) end
	return t
end

local function same_positions(a, b)
	for id, p in pairs(a) do
		if b[id] ~= p then return false, id end
	end
	return true
end

-- Mouse in the middle-ish of cell (r, c) of a container
local function mouse_on_cell(cc, r, c)
	local gs, gl = cc.grid_size, cc.grid_line
	E.MOUSE.x = cc.ox + ((c * gs) - gs) * E.RATIO + gl * c + 4
	E.MOUSE.y = cc.oy + ((r * gs) - gs) + gl * r + 4 - cc.scroll_y
end

local function frame()
	E.NOW = E.NOW + 16
	for _, cc in pairs(gui.CC) do cc:Update() end
end

local function preview_counts(cc)
	local st = cc.mil_state
	local g, r = 0, 0
	if st and st.ov then
		for _, o in ipairs(st.ov) do
			if o.shown then
				if o.color.r == 255 and o.color.g == 50 then r = r + 1 else g = g + 1 end
			end
		end
	end
	return g, r
end

local function bad_events()
	for _, e in ipairs(E.EVENTS) do
		if e:sub(1, 1) == "!" then return e end
	end
end

-- Full mouse drag: press on the item in src, move to cell (r, c) of dst, release.
-- Returns the preview counts seen just before the release.
local function drag_item(src, id, dst, r, c)
	local ci = cell_of(src, id)
	E.MOUSE.x = src.ox + ci.cell.x + 3
	E.MOUSE.y = src.oy + ci.cell.y + 3 - src.scroll_y
	frame()
	src:OnMouse1(true)
	E.NOW = E.NOW + 200
	mouse_on_cell(dst, r, c)
	frame()
	frame()
	local g, red = preview_counts(dst)
	for _, cc in pairs(gui.CC) do cc:OnMouse1(false) end
	frame()
	return g, red
end

local function open_inventory()
	gui:LMode_ResetInventories()
end

-------------------------------------------------------------------------------
-- A. Manual layout
-------------------------------------------------------------------------------
E.new_obj("ak74")
local o_rifle  = E.new_obj("ak74")
local o_pistol = E.new_obj("pm")
local o_med1   = E.new_obj("medkit")
local o_med2   = E.new_obj("medkit")
local o_box    = E.new_obj("toolkit")
local o_ammo   = E.new_obj("ammo_545")
local o_vodka  = E.new_obj("vodka")
E.put(E.OBJ[1], "ground") -- the first one was only to bump ids
local R, P, M1, M2, B, A, V = o_rifle:id(), o_pistol:id(), o_med1:id(), o_med2:id(), o_box:id(), o_ammo:id(), o_vodka:id()

-- 1. First open: normal sorted layout, everything remembered
open_inventory()
local first = snapshot(bag)
check(first[R] ~= "none" and first[M1] == first[M2], "first open places items, stack shares a cell")
check(no_overlap(bag), "first layout has no overlaps")

-- 2. Re-open with another item order: same positions
local list = gui:ParseRuck()
local rev = {}
for i = #list, 1, -1 do rev[#rev + 1] = list[i] end
bag:Reinit(rev)
check(same_positions(first, snapshot(bag)), "positions survive a re-open with a different item order")

-- 3. Move the pistol to an empty spot; the preview shows 2 green cells
local g, red = drag_item(bag, P, bag, 8, 4)
check(pos(bag, P) == "8,4", "pistol moved to 8,4 (got " .. pos(bag, P) .. ")")
check(g == 2 and red == 0, "preview: 2 green cells for the pistol (got " .. g .. "/" .. red .. ")")
check(not bad_events(), "in-bag move does not reach the inventory drag&drop handler")
check(no_overlap(bag), "no overlaps after move")
g, red = preview_counts(bag)
check(g == 0 and red == 0, "preview hidden after the drop")

-- 4. Toolkit (2x2) dropped so that it would overlap the rifle -> red cells, no move
local ra = area_of(bag, R)
-- move the toolkit away first, then to 10,1
drag_item(bag, B, bag, 12, 1)
drag_item(bag, B, bag, 10, 1)
check(pos(bag, B) == "10,1", "toolkit moved to 10,1 (got " .. pos(bag, B) .. ")")
-- now drag the pistol so its 2 cells half-overlap the toolkit: cursor on 11,3 is empty, footprint 11,3-11,4
-- put the vodka (1x2) at 11,3 first to block
drag_item(bag, V, bag, 11, 4)
g, red = drag_item(bag, P, bag, 11, 3)
check(pos(bag, P) == "8,4", "pistol not moved onto vodka (got " .. pos(bag, P) .. ")")
check(red == 1 and g == 1, "preview: 1 green + 1 red cell (got " .. g .. "/" .. red .. ")")

-- 5. Drop onto another item -> the inventory handles it (action), no move
E.EVENTS = {}
drag_item(bag, P, bag, ra.y, ra.x)
check(pos(bag, P) == "8,4", "drop onto another item does not move")
check(E.EVENTS[1] and E.EVENTS[1]:find("Action") ~= nil, "drop onto another item reaches the inventory")
g, red = preview_counts(bag)
check(g == 0 and red == 0, "no preview left over an item")

-- 6. Shift the rifle one cell right (cursor over the rifle itself)
local r0 = area_of(bag, R)
local free_right = true
for row = r0.y, r0.y + 1 do
	if bag.grid[row][r0.x + 5] == false then free_right = false end
end
if free_right and r0.x + 5 <= 10 then
	drag_item(bag, R, bag, r0.y, r0.x + 1)
	local r1 = area_of(bag, R)
	check(r1.y == r0.y and r1.x == r0.x + 1, "rifle shifted one cell right")
end
check(no_overlap(bag), "no overlaps after self-shift")

-- 7. Moves persist across re-open
local snap = snapshot(bag)
open_inventory()
check(same_positions(snap, snapshot(bag)), "moves persist across re-open")

-- 8. Hide-filter (dim off, top off): selected items stay, new items avoid hidden ones
gui:SetTab("med")
check(pos(bag, M1) == snap[M1] and shown_cells(bag) == 1, "hide filter: only medkits shown, in place")
local o_band = E.new_obj("bandage")
bag:AddItem(o_band)
local ba = area_of(bag, o_band:id())
local clash = false
for id, p in pairs(snap) do
	local y, x = p:match("(%d+),(%d+)")
	if y then
		y, x = tonumber(y), tonumber(x)
		local d = E.SECTIONS[E.OBJ[id]:section()]
		if ba.y < y + d.h and y < ba.y + ba.h and ba.x < x + d.w and x < ba.x + ba.w then clash = true end
	end
end
check(not clash, "new item avoids spots of hidden items (bandage at " .. pos(bag, o_band:id()) .. ")")
gui:SetTab("all")
check(no_overlap(bag), "no overlaps after filter round trip")
check(same_positions(snap, snapshot(bag)), "hidden items kept their spots")

-- 9. Drag from the stash onto an empty bag spot -> lands under the cursor, with preview
local o_helmet = E.new_obj("helmet", "stash")
open_inventory()
g, red = drag_item(npc, o_helmet:id(), bag, 14, 3)
check(E.RUCK[o_helmet:id()] ~= nil, "helmet taken from the stash")
check(pos(bag, o_helmet:id()) == "14,3", "helmet lands under the cursor (got " .. pos(bag, o_helmet:id()) .. ")")
check(g == 4 and red == 0, "preview for a stash item: 4 green (got " .. g .. "/" .. red .. ")")

-- 10. A stale drop target is ignored
local o_scope = E.new_obj("scope", "stash")
open_inventory()
gui.On_CC_DragDrop = false -- the item does not arrive right away
npc.hold.idx = npc.indx_id[o_scope:id()]
npc.hold.ico:Show(true)
mouse_on_cell(bag, 13, 8)
npc:On_Drag(false, 0, true)
gui.On_CC_DragDrop = nil
E.NOW = E.NOW + 10000
npc:RemoveItem_byID(o_scope:id())
E.put(o_scope, "ruck")
bag:AddItem(o_scope)
check(pos(bag, o_scope:id()) ~= "13,8" and pos(bag, o_scope:id()) ~= "none", "stale drop target is ignored (got " .. pos(bag, o_scope:id()) .. ")")

-- 11. Unequip by dragging from a slot onto an empty bag spot
local o_toz = E.new_obj("toz34")
E.put(o_toz, "slot", 2)
open_inventory()
drag_item(equ, o_toz:id(), bag, 16, 2)
check(E.RUCK[o_toz:id()] ~= nil, "shotgun unequipped")
check(pos(bag, o_toz:id()) == "16,2", "unequipped item lands under the cursor (got " .. pos(bag, o_toz:id()) .. ")")

-- 12. Equip by dragging from the bag onto a slot (the item leaves the bag)
drag_item(bag, P, equ, 1, 1)
check(E.SLOTS[1] == o_pistol and not bag.indx_id[P], "pistol equipped to slot 1")

-- 13. Too wide item is skipped (same as vanilla)
local o_huge = E.new_obj("huge")
check(bag:AddItem(o_huge) == nil, "too wide item is skipped")
E.put(o_huge, "ground")

-- 14. Save prunes items the actor no longer carries; load restores
E.put(o_vodka, "ground")
bag:RemoveItem_byID(V)
local m = {}
E.CALLBACKS.save_state(m)
local saved = m.manual_inv_layout.bags.actor_bag
check(saved[R] and saved[P] and not saved[V], "save keeps carried (incl. equipped) items, drops the rest")
snap = snapshot(bag)
E.CALLBACKS.load_state(m)
open_inventory()
check(pos(bag, R) == snap[R] and pos(bag, B) == snap[B], "positions restored after load")

-- 15. Unequip back without a drop target -> returns to its remembered spot
E.put(o_pistol, "ruck")
gui:RefreshSlots()
bag:AddItem(o_pistol)
check(pos(bag, P) == "8,4", "unequipped pistol returns to its old spot (got " .. pos(bag, P) .. ")")

-- 16. Reset layout -> next open is the sorted layout again, then remembered
env.reset_layout()
check(no_overlap(bag), "reset gives a clean layout")
local m2 = {}
E.CALLBACKS.save_state(m2)
check(m2.manual_inv_layout.bags.actor_bag and m2.manual_inv_layout.bags.actor_bag[R], "layout remembered again after reset")
check(E.FUNCTOR and E.FUNCTOR.cond(nil, "actor_bag", "loot") and not E.FUNCTOR.cond(nil, "npc_bag", "loot"), "reset context option only for the backpack")

-- 17. Append mode: new items go below everything
set_opt("append_new", true)
local maxrow = 0
for _, ci in pairs(bag.cell) do if ci:IsShown() then maxrow = math.max(maxrow, ci.area.y + ci.area.h - 1) end end
local o_det = E.new_obj("detector")
bag:AddItem(o_det)
check(area_of(bag, o_det:id()).y > maxrow, "append mode puts new items below everything")
set_opt("append_new", false)

-- 18. Unmanaged containers keep the normal placement
local other = E.Container.new("npc_trade_bag", gui, { ox = 3000, cols = 10 })
other:Reinit({ o_rifle })
check(pos(other, R) == "1,1", "unmanaged container uses normal placement")

-------------------------------------------------------------------------------
-- B. Filter: dim the other items
-------------------------------------------------------------------------------
set_opt("filter_dim", true)
open_inventory()
snap = snapshot(bag)
local total = shown_cells(bag)
gui:SetTab("weapon")
check(shown_cells(bag) == total, "dim filter keeps every item in the bag")
check(same_positions(snap, snapshot(bag)), "dim filter does not move anything")
check(cell_of(bag, R).color_id == "def" and cell_of(bag, B).color_id == "hide", "non-weapons are dimmed, weapons are not")

-- a dimmed item can still be moved
drag_item(bag, B, bag, 20, 1)
check(pos(bag, B) == "20,1", "dimmed item can be moved (got " .. pos(bag, B) .. ")")

-- a new non-matching item arrives dimmed
local o_band2 = E.new_obj("bandage")
gui:RefreshBag()
check(cell_of(bag, o_band2:id()) and cell_of(bag, o_band2:id()).color_id == "hide", "new non-matching item is dimmed")

-- Put all moves only the selected (weapon) items
local weapons_before = 0
for _, o in pairs(E.RUCK) do if E.SECTIONS[o:section()].kind == "weapon" then weapons_before = weapons_before + 1 end end
local ruck_before = 0
for _ in pairs(E.RUCK) do ruck_before = ruck_before + 1 end
gui:LMode_PutAll()
local ruck_after, weapons_after = 0, 0
for _, o in pairs(E.RUCK) do
	ruck_after = ruck_after + 1
	if E.SECTIONS[o:section()].kind == "weapon" then weapons_after = weapons_after + 1 end
end
check(weapons_after == 0 and ruck_after == ruck_before - weapons_before, "put all moved only the selected items")

gui:SetTab("all")
local dimmed_left = false
for _, ci in pairs(bag.cell) do if ci:IsShown() and ci.color_id == "hide" then dimmed_left = true end end
check(not dimmed_left, "no dimming on the 'all' tab")

-------------------------------------------------------------------------------
-- C. Filter: selected items at the top (temporary view)
-------------------------------------------------------------------------------
-- bring the weapons back
for _, o in pairs(E.STASH) do if E.SECTIONS[o:section()].kind == "weapon" then E.put(o, "ruck") end end
open_inventory()
snap = snapshot(bag)
local m3 = {}
E.CALLBACKS.save_state(m3)

set_opt("filter_top", true)
gui:SetTab("med") -- with dimming: medicine at the top, the rest dimmed below
local top_ok, below_ok = true, true
local top_end = bag.mil_state.top_end
for _, ci in pairs(bag.cell) do
	if ci:IsShown() then
		local kind = E.SECTIONS[ci.section].kind
		if kind == "med" and ci.area.y > top_end then top_ok = false end
		if kind ~= "med" and ci.area.y <= top_end then below_ok = false end
	end
end
check(top_end >= 1 and top_ok and below_ok, "selected items at the top, dimmed ones below (top_end " .. top_end .. ")")
check(no_overlap(bag), "temporary view has no overlaps")

-- no moves in the temporary view
E.EVENTS = {}
local some = cell_of(bag, M1).area
drag_item(bag, M1, bag, 25, 5)
check(area_of(bag, M1).y == some.y and area_of(bag, M1).x == some.x, "no moves in the temporary view")
check(not bad_events(), "temporary view swallows in-bag drops")

-- the saved layout is untouched and comes back on 'all'
local m4 = {}
E.CALLBACKS.save_state(m4)
local untouched = true
for id, p in pairs(m3.manual_inv_layout.bags.actor_bag) do
	local q = m4.manual_inv_layout.bags.actor_bag[id]
	if not q or q[1] ~= p[1] or q[2] ~= p[2] then untouched = false end
end
check(untouched, "temporary view does not change the saved layout")
gui:SetTab("all")
check(same_positions(snap, snapshot(bag)), "layout back in place after leaving the filter")

-- without dimming: only the selected items, at the top
set_opt("filter_dim", false)
gui:SetTab("ammo")
check(shown_cells(bag) == 1 and pos(bag, A) == "1,1", "top view without dimming shows only the selection at 1,1 (got " .. pos(bag, A) .. ")")
gui:SetTab("all")
check(same_positions(snap, snapshot(bag)), "layout back after the ammo tab")
set_opt("filter_top", false)

-------------------------------------------------------------------------------
-- D. Master switch off: normal behaviour
-------------------------------------------------------------------------------
set_opt("enabled", false)
open_inventory()
check(no_overlap(bag), "disabled: normal layout")
set_opt("enabled", true)
open_inventory()
check(same_positions(snap, snapshot(bag)), "re-enabled: layout is still remembered")

-------------------------------------------------------------------------------
-- E. Cost per frame while dragging (engine calls in On_Drag)
-------------------------------------------------------------------------------
set_opt("filter_dim", false)
open_inventory()
local maxrow2 = 0
for _, ci in pairs(bag.cell) do if ci:IsShown() then maxrow2 = math.max(maxrow2, ci.area.y + ci.area.h - 1) end end
local free_row = maxrow2 + 2

local function measure(fn, frames)
	E.reset_counters()
	for i = 1, frames do fn(i) frame() end
	return E.DRAG_CALLS / frames, E.DRAG_ALLOCS / frames
end

local ci = cell_of(bag, R)
E.MOUSE.x, E.MOUSE.y = bag.ox + ci.cell.x + 3, bag.oy + ci.cell.y + 3
frame()
bag:OnMouse1(true)
E.NOW = E.NOW + 200
mouse_on_cell(bag, free_row, 1)
frame() frame()
local bx = E.MOUSE.x
local same_calls, same_allocs = measure(function(i) E.MOUSE.x = bx + (i % 3) end, 20)
local cross_calls, cross_allocs = measure(function(i) mouse_on_cell(bag, free_row, 1 + (i % 2)) end, 20)
for _, cc in pairs(gui.CC) do cc:OnMouse1(false) end
frame()
print(string.format("drag cost per frame: same cell %.1f calls / %.1f allocs, new cell %.1f calls / %.1f allocs",
	same_calls, same_allocs, cross_calls, cross_allocs))
if FAST then
	check(same_calls <= 6, "fast mode: moving inside a cell costs almost nothing (" .. same_calls .. ")")
	check(cross_calls <= 6 + 2 * 10, "fast mode: changing the cell costs about one call per covered cell (" .. cross_calls .. ")")
	check(same_allocs <= 2, "fast mode: few allocations per frame (" .. same_allocs .. ")")
end

-------------------------------------------------------------------------------
-- F. Fast path safety net: if cursor and window coordinates disagree, the drop
--    still lands in the right cell and the mod switches to the probe scan
-------------------------------------------------------------------------------
if FAST then
	E.CURSOR_SCALE = 1.25
	ci = cell_of(bag, R)
	E.MOUSE.x, E.MOUSE.y = bag.ox + ci.cell.x + 3, bag.oy + ci.cell.y + 3
	frame()
	bag:OnMouse1(true)
	E.NOW = E.NOW + 200
	mouse_on_cell(bag, free_row, 1)   -- calibration happens here
	frame() frame()
	mouse_on_cell(bag, free_row + 9, 6) -- far away: the scaled cursor is now off by cells
	frame() frame()
	for _, cc in pairs(gui.CC) do cc:OnMouse1(false) end
	frame()
	check(pos(bag, R) == (free_row + 9) .. ",6", "drop lands in the right cell despite bad cursor coords (got " .. pos(bag, R) .. ")")
	check(bag.mil_state.fast_bad == true, "fast path disabled after a mismatch")
	local warned = false
	for _, l in ipairs(E.LOG) do if l:find("mismatch") then warned = true end end
	check(warned, "mismatch is reported in the log")
	E.CURSOR_SCALE = 1
	bag.mil_state.fast_bad = nil
end

for _, l in ipairs(E.LOG) do if l:find("^!") and not l:find("mismatch") then print("LOG: " .. l) end end
local be = bad_events()
if be then print("EVENT: " .. be) end
print(string.format("passed: %d, failed: %d", passed, failed))
os.exit(failed == 0 and 0 or 1)
