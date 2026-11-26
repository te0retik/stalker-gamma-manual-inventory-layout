--[[
	Mock of the bits of Anomaly / G.A.M.M.A. that the mod touches:
	utils_ui.UICellContainer / UICellItem behaviour, windows with cursor hit
	tests, game objects, the actor's ruck, a stash, equipment slots and a
	tiny ui_inventory.UIInventory stand-in that does what the real inventory
	does on drag&drop (move between containers, equip, unequip).

	Used by tests/integration_test.lua, tests/unit (console) and tools/sandbox (LÖVE GUI).
	This is a simplified re-implementation written for testing, not engine code.
--]]

local M = {}

M.MOUSE = { x = -10000, y = -10000 } -- screen coordinates
M.NOW = 1000                         -- time_global() in ms
M.RATIO = 0.75                       -- utils_xml.screen_ratio()
M.LOG = {}
M.EVENTS = {}

-- Cost counters: calls that would go to the engine (UI windows, cursor) and
-- vector2 allocations. DRAG_* = the part spent in On_Drag during Update().
M.CALLS, M.ALLOCS, M.DRAG_CALLS, M.DRAG_ALLOCS = 0, 0, 0, 0
M.CURSOR_SCALE = 1 -- tests can break GetCursorPosition() on purpose
function M.reset_counters()
	M.CALLS, M.ALLOCS, M.DRAG_CALLS, M.DRAG_ALLOCS = 0, 0, 0, 0
end

-------------------------------------------------------------------------------
-- Items
-------------------------------------------------------------------------------
-- w, h: icon size in cells; stack: stacks without condition; kind: sorting tab
M.SECTIONS = {
	ak74       = { w = 5, h = 2, kind = "weapon", name = "АК-74",        en = "AK-74" },
	pm         = { w = 2, h = 1, kind = "weapon", name = "ПМ",           en = "PM" },
	toz34      = { w = 6, h = 1, kind = "weapon", name = "ТОЗ-34",       en = "TOZ-34" },
	medkit     = { w = 1, h = 1, kind = "med",    name = "Аптечка",      en = "Medkit",    stack = true },
	bandage    = { w = 1, h = 1, kind = "med",    name = "Бинт",         en = "Bandage",   stack = true },
	ammo_545   = { w = 1, h = 1, kind = "ammo",   name = "5.45",         en = "5.45",      stack = true },
	ammo_9x18  = { w = 1, h = 1, kind = "ammo",   name = "9x18",         en = "9x18",      stack = true },
	vodka      = { w = 1, h = 2, kind = "misc",   name = "Водка",        en = "Vodka",     stack = true },
	detector   = { w = 1, h = 2, kind = "misc",   name = "Детектор",     en = "Detector" },
	scope      = { w = 2, h = 1, kind = "misc",   name = "ПСО-1",        en = "PSO-1" },
	helmet     = { w = 2, h = 2, kind = "misc",   name = "Шлем",         en = "Helmet" },
	toolkit    = { w = 2, h = 2, kind = "misc",   name = "Инструменты",  en = "Toolkit" },
	outfit     = { w = 3, h = 4, kind = "misc",   name = "Комбинезон",   en = "Suit" },
	huge       = { w = 20, h = 1, kind = "misc",  name = "Слишком широкий", en = "Too wide" },
}

M.OBJ = {}      -- [id] = obj
M.RUCK = {}     -- [id] = obj   (actor's backpack)
M.STASH = {}    -- [id] = obj   (opened stash)
M.SLOTS = {}    -- [slot] = obj (equipment)
M.next_id = 1

local ACTOR = { _id = 0 }
function ACTOR:id() return 0 end
M.ACTOR = ACTOR

local Obj = {}
Obj.__index = Obj
function Obj:id() return self._id end
function Obj:section() return self._sec end
function Obj:parent() return self._parent end

-- where: "ruck" (default), "stash", "ground"
function M.new_obj(sec, where, id)
	id = id or M.next_id
	if id >= M.next_id then M.next_id = id + 1 end
	local o = setmetatable({ _id = id, _sec = sec }, Obj)
	M.OBJ[id] = o
	M.put(o, where or "ruck")
	return o
end

-- Move an object between the actor's ruck, the stash, the ground and slots
function M.put(o, where, slot)
	local id = o:id()
	M.RUCK[id], M.STASH[id] = nil, nil
	for s, so in pairs(M.SLOTS) do if so == o then M.SLOTS[s] = nil end end
	if where == "ruck" then
		M.RUCK[id] = o
		o._parent = ACTOR
	elseif where == "slot" then
		M.SLOTS[slot] = o
		o._parent = ACTOR
	elseif where == "stash" then
		M.STASH[id] = o
		o._parent = M.STASH_OBJ
	else
		o._parent = nil
	end
end
M.STASH_OBJ = setmetatable({ _id = 60000 }, Obj)

function ACTOR:iterate_ruck(fn, p)
	local ids = {}
	for id in pairs(M.RUCK) do ids[#ids + 1] = id end
	table.sort(ids)
	for _, id in ipairs(ids) do fn(p, M.RUCK[id]) end
end

-------------------------------------------------------------------------------
-- Windows (CUIWindow stand-in)
-------------------------------------------------------------------------------
local function V()
	M.ALLOCS = M.ALLOCS + 1
	local v = { x = 0, y = 0 }
	function v:set(x, y) self.x, self.y = x, y return self end
	return v
end
M.V = V

local Window = {}
Window.__index = Window
M.Window = Window
-- owner: container whose scrolled content ("st") this window lives in
function Window.new(owner)
	return setmetatable({ x = 0, y = 0, w = 0, h = 0, shown = true, owner = owner }, Window)
end
local function call() M.CALLS = M.CALLS + 1 end
function Window:SetWndPos(v) call() self.x, self.y = v.x, v.y end
function Window:SetWndSize(v) call() self.w, self.h = v.x, v.y end
function Window:GetWndPos() call() return V():set(self.x, self.y) end
function Window:GetWidth() call() return self.w end
function Window:GetHeight() call() return self.h end
function Window:Show(s) call() self.shown = s end
function Window:IsShown() call() return self.shown end
function Window:InitTexture(t) call() self.texture = t end
function Window:SetStretchTexture() call() end
function Window:SetTextureColor(c) call() self.color = c end
function Window:GetCheck() return self.checked end
function Window:SetCheck(v) self.checked = v end
-- Geometric test only (like CUIWindow::CursorOverWindow): ignores visibility and clipping
function Window:IsCursorOverWindow()
	call()
	local o = self.owner
	local cx = M.MOUSE.x - o.ox
	local cy = M.MOUSE.y - o.oy + o.scroll_y
	return cx >= self.x and cx < self.x + self.w and cy >= self.y and cy < self.y + self.h
end

-------------------------------------------------------------------------------
-- Cells (UICellItem stand-in)
-------------------------------------------------------------------------------
local Cell = {}
Cell.__index = Cell
M.Cell = Cell
function Cell.new(cont, indx, manual)
	local c = setmetatable({ container = cont, indx = indx, manual = manual,
		grid_size = cont.grid_size, grid_line = cont.grid_line,
		cell = Window.new(cont), hl = Window.new(cont), flags = {} }, Cell)
	c.cell.shown = false
	return c
end
function Cell:Set(obj, area)
	local sec = obj:section()
	local d = M.SECTIONS[sec]
	self.ID, self.section, self.area = obj:id(), sec, area
	local ratio, gs, gl = M.RATIO, self.grid_size, self.grid_line
	if area and not self.manual then
		self.cell:SetWndPos(V():set(((area.x * gs) - gs) * ratio + gl * area.x, (area.y * gs - gs) + gl * area.y))
		self.cell:SetWndSize(V():set(d.w * gs * ratio, d.h * gs))
	end
	self.cell:Show(true)
	return self:Update(obj)
end
function Cell:Update(obj)
	self:Colorize("def")
	return true
end
function Cell:Colorize(clr) self.color_id = clr end
function Cell:IsShown() return self.cell.shown end
function Cell:IsCursorOverWindow() return self.cell:IsCursorOverWindow() end
function Cell:AddChild(obj)
	if obj:id() == self.ID then return false end
	self.childs = self.childs or {}
	self.childs[obj:id()] = 1
	return true
end
function Cell:CountChilds()
	local n = 0
	for _ in pairs(self.childs or {}) do n = n + 1 end
	return n
end
function Cell:Reset()
	if self.area and self.cell.shown and not self.manual then
		local a = self.area
		self.container:FreeRoom(a.y, a.x, a.w, a.h)
	end
	self.ID, self.section, self.childs = nil, nil, nil
	self.cell:Show(false)
end

-------------------------------------------------------------------------------
-- Containers (UICellContainer stand-in)
-------------------------------------------------------------------------------
local Container = {}
Container.__index = Container
M.Container = Container

-- opts: ox, oy (screen pos), vw, vh (view size), cols, manual
function Container.new(id, owner, opts)
	opts = opts or {}
	local self = setmetatable({}, Container)
	self.ID, self.owner = id, owner
	self.cols = opts.cols or 10
	self.manual = opts.manual or false
	self.grid_size, self.grid_line = 41, 2
	-- "kind": the game's sorting by item type (see FindFreeCell); otherwise the simple packing the tests use
	self.sort_method = opts.sort_method or M.SORT_METHOD or "pack"
	self.rKind = { last = false, current = false, row = 1 }
	self.ox, self.oy = opts.ox or 0, opts.oy or 0
	self.vw = opts.vw or math.ceil(self.cols * (41 * M.RATIO + 2) + 2)
	self.vh = opts.vh or 600
	self.scroll_y = 0
	self.shown = true
	self.grid, self.cell, self.indx_id, self.indx_sec = {}, {}, {}, {}
	self.idxer, self.row_end, self.col_end = 0, 0, 0
	self.hold = { idx = false, ico = Window.new(self), tg = 0 }
	self.hold.ico.shown = false
	self.hover = { idx = false }
	self.db = { idx = false, tg = 0 }
	self.windows = {}
	local cont = self
	self.path = "container"
	self.xml = { InitStatic = function(_, path, parent)
		local w = Window.new(cont)
		cont.windows[#cont.windows + 1] = w
		return w
	end }
	self.st = Window.new(self)
	self.scroll = {
		GetCurrentScrollPos = function() call() return cont.scroll_y end,
		GetHeight = function() call() return cont.vh end,
	}
	self.callbacks = {}
	return self
end
function Container:GetID(obj) return obj:id() end
function Container:AddIndex(id, sec, indx)
	self.indx_id[id] = indx
	self.indx_sec[sec] = self.indx_sec[sec] or {}
	self.indx_sec[sec][id] = indx
end
function Container:FindSimilar(obj, sec)
	if not M.SECTIONS[sec].stack then return false end
	for _, ci in pairs(self.cell) do
		if ci:IsShown() and ci.section == sec then return ci end
	end
	return false
end
function Container:Grow()
	local r = #self.grid + 1
	self.grid[r] = {}
	for c = 1, self.cols do self.grid[r][c] = true end
end
function Container:IsFreeRoom(r, c, w, h)
	for row = r, r + h - 1 do
		for col = c, c + w - 1 do
			if not self.grid[row] then return false end
			if col > self.cols or self.grid[row][col] == false then return false end
		end
	end
	return true
end
function Container:TakeRoom(r, c, w, h)
	for row = r, r + h - 1 do
		for col = c, c + w - 1 do self.grid[row][col] = false end
	end
	if r + h - 1 > self.row_end then self.row_end = r + h - 1 end
	return { y = r, x = c, w = w, h = h }
end
function Container:FreeRoom(r, c, w, h)
	for row = r, r + h - 1 do
		for col = c, c + w - 1 do
			if self.grid[row] then self.grid[row][col] = true end
		end
	end
end
-- "Native" sorter: first free spot from the top, items come pre-sorted.
-- With sort_method "kind" it works like utils_ui.UICellContainer:FindFreeCell of the
-- game: every new kind of items starts on the row below everything placed so far, and
-- the items of one kind fill the gaps from that row on.
function Container:FindFreeCell(obj, sec)
	local d = M.SECTIONS[sec]
	if d.w > self.cols then return false end
	if self.sort_method == "kind" then
		self.rKind.current = M.KIND_ORDER[d.kind] or 99
		if self.rKind.last ~= self.rKind.current then
			self.rKind.last = self.rKind.current
			self.rKind.row = self.row_end + 1
		end
	end
	for r = self.rKind.row, #self.grid do
		for c = 1, self.cols + 1 - d.w do
			if self:IsFreeRoom(r, c, d.w, d.h) then return self:TakeRoom(r, c, d.w, d.h) end
		end
	end
	self:Grow()
	return self:FindFreeCell(obj, sec)
end
function Container:AddItemInCell(obj, sec, indx, area)
	self.cell[indx] = self.cell[indx] or Cell.new(self, indx)
	return self.cell[indx]:Set(obj, area)
end
function Container:AddItem(obj, sec)
	sec = sec or obj:section()
	local id = obj:id()
	if self.indx_id[id] then return end
	local ci = self:FindSimilar(obj, sec)
	if ci then
		if ci:AddChild(obj) then
			self:AddIndex(id, sec, ci.indx)
			return ci.indx
		end
	else
		local area = self:FindFreeCell(obj, sec)
		if area then
			local indx = self.idxer + 1
			if self:AddItemInCell(obj, sec, indx, area) then
				self:AddIndex(id, sec, indx)
				self.idxer = indx
				return indx
			end
		end
	end
end
function Container:RemoveItem_byID(id)
	local indx = self.indx_id[id]
	local ci = indx and self.cell[indx]
	self.indx_id[id] = nil
	if not ci then return end
	if ci.childs and ci.childs[id] then
		ci.childs[id] = nil
	elseif ci.ID == id then
		local nid = ci.childs and next(ci.childs)
		if nid then
			ci.childs[nid] = nil
			ci.ID = nid
		else
			ci:Reset()
		end
	end
end
function Container:GetObj(idx)
	local ci = self.cell[idx]
	return ci and ci.ID and M.OBJ[ci.ID]
end
function Container:Reset()
	for _, ci in pairs(self.cell) do ci:Reset() end
	self.idxer, self.row_end, self.col_end = 0, 0, 0
	self.indx_id, self.indx_sec = {}, {}
	self.hover.idx, self.hold.idx = false, false
	self.hold.ico.shown = false
	self.rKind.last, self.rKind.current, self.rKind.row = false, false, 1
	for _, row in pairs(self.grid) do for c in pairs(row) do row[c] = true end end
end
-- sort like a real inventory would (by kind, then size, then section)
-- the sandbox uses finer kinds (one per sorting tab of the game); the tests only the first four
local kind_order = { weapon = 1, ammo = 2, med = 3, misc = 4, outfit = 5, artefact = 6, tool = 7, food = 8, upgrade = 9 }
local function less(a, b)
	local da, db_ = M.SECTIONS[a:section()], M.SECTIONS[b:section()]
	if da.kind ~= db_.kind then return kind_order[da.kind] < kind_order[db_.kind] end
	if da.w * da.h ~= db_.w * db_.h then return da.w * da.h > db_.w * db_.h end
	if a:section() ~= b:section() then return a:section() < b:section() end
	return a:id() < b:id()
end
-- The game's sort_by_kind: kind (in the order of the sorting tabs), then wider, taller,
-- section name, newer id first
M.KIND_ORDER = { weapon = 1, outfit = 2, ammo = 3, artefact = 4, tool = 5, food = 6, med = 7, upgrade = 8, misc = 9 }
local function less_kind(a, b)
	local da, db_ = M.SECTIONS[a:section()], M.SECTIONS[b:section()]
	local ka, kb = M.KIND_ORDER[da.kind] or 99, M.KIND_ORDER[db_.kind] or 99
	if ka ~= kb then return ka < kb end
	if da.w ~= db_.w then return da.w > db_.w end
	if da.h ~= db_.h then return da.h > db_.h end
	if a:section() ~= b:section() then return a:section() < b:section() end
	return a:id() > b:id()
end
function M.sort_kind_fn(t, a, b) return less_kind(t[a], t[b]) end
function M.sort_list(list)
	table.sort(list, less)
	return list
end
function M.sort_fn(t, a, b) return less(t[a], t[b]) end
-- Anomaly's spairs: iterate a table in the order given by f(t, a, b)
function M.spairs(t, f)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	if f then table.sort(keys, function(a, b) return f(t, a, b) end) else table.sort(keys) end
	local i = 0
	return function()
		i = i + 1
		if keys[i] ~= nil then return keys[i], t[keys[i]] end
	end
end
function Container:Reinit(t)
	self:Reset()
	if not t then return end
	if self.sort_method == "kind" then
		local sorted = {}
		for _, obj in ipairs(t) do sorted[#sorted + 1] = obj end
		table.sort(sorted, less_kind)
		t = sorted
	end
	for _, obj in ipairs(t) do self:AddItem(obj) end
end
function Container:Callback(name, ...)
	table.insert(self.callbacks, { name, ... })
	local f = self.owner and self.owner[name]
	if f then return f(self.owner, ...) end
end
function Container:Scroll_Reinit() end
function Container:Print() end -- debug output of utils_ui, used by the real mods' code
function Container:GetSortMethod()
	return self.sort_method == "kind" and M.sort_kind_fn or M.sort_fn
end
function Container:IsShown() return self.shown end
function Container:IsCursorOverWindow()
	M.CALLS = M.CALLS + 2 -- prof:IsShown() + prof:IsCursorOverWindow()
	return self.shown and M.MOUSE.x >= self.ox and M.MOUSE.x < self.ox + self.vw
		and M.MOUSE.y >= self.oy and M.MOUSE.y < self.oy + self.vh
end
function Container:GetCell_Focused()
	if self:IsShown() and self:IsCursorOverWindow() then
		for idx, ci in pairs(self.cell) do
			if (self.manual or ci:IsShown()) and ci:IsCursorOverWindow() then
				return self.ID, idx, self:GetObj(idx)
			end
		end
	end
end
-- base drag logic
function Container:On_Drag(idx, tg, set)
	if set then
		if (not idx) and self.hold.idx and (self.hold.idx ~= self.hover.idx) then
			self:Callback("On_CC_DragDrop", self.ID, self.hold.idx)
		end
		if idx and not (self.cell[idx] and self.cell[idx]:IsShown()) then
			return
		end
		self.hold.idx = idx
		self.hold.tg = tg
		self.hold.ico:Show(false)
		return
	end
	if self.hold.idx and tg - self.hold.tg > 100 then
		self.hold.ico:Show(true)
	end
end
-- base per-frame update: drag + hover
function Container:Update()
	local c0, a0 = M.CALLS, M.ALLOCS
	self:On_Drag(false, M.NOW)
	M.DRAG_CALLS = M.DRAG_CALLS + (M.CALLS - c0)
	M.DRAG_ALLOCS = M.DRAG_ALLOCS + (M.ALLOCS - a0)
	if self:IsCursorOverWindow() then
		for idx, ci in pairs(self.cell) do
			if ci:IsShown() and ci:IsCursorOverWindow() then
				self.hover.idx = idx
				return true
			end
		end
	end
	self.hover.idx = false
	return false
end
-- base mouse handling (M1 press / release)
function Container:OnMouse1(pressed)
	local idx = self.hover.idx
	if pressed then
		if idx then self:On_Drag(idx, M.NOW, true) end
	else
		self:On_Drag(false, 0, true)
		if idx then self.selected = idx end
	end
end

-- Keep the original methods so the mod can be loaded again (hot reload)
local function snapshot(cls)
	local b = {}
	for k, v in pairs(cls) do b[k] = v end
	return b
end
local function restore(cls, b)
	for k in pairs(cls) do cls[k] = nil end
	for k, v in pairs(b) do cls[k] = v end
end
local BASE_CONTAINER, BASE_CELL = snapshot(Container), snapshot(Cell)
local BASE_INVENTORY
function M.restore_container_methods()
	restore(Container, BASE_CONTAINER)
	restore(Cell, BASE_CELL)
	if BASE_INVENTORY then restore(M.Inventory, BASE_INVENTORY) end
end

-------------------------------------------------------------------------------
-- UIInventory stand-in (owner of the containers)
-------------------------------------------------------------------------------
local Inventory = {}
Inventory.__index = Inventory
M.Inventory = Inventory

function M.event(fmt, ...)
	M.EVENTS[#M.EVENTS + 1] = string.format(fmt, ...)
end

-- Sorting tabs like in ui_inventory.xml: a "sorter" static inside the equipment
-- window with 10 check buttons, 23 wide each
M.TABS = { "all", "weapon", "outfit", "ammo", "artefact", "tool", "food", "med", "upgrade", "misc" }
function Inventory.new()
	local gui = setmetatable({ CC = {}, mode = "loot", shown = true, tab = "all", possible_kind = { s_all = true } }, Inventory)
	gui.equ_dialog = Window.new()
	gui.equ_dialog.w, gui.equ_dialog.h = 273, 768
	gui.sort_dialog = Window.new()
	gui.sort_dialog.x, gui.sort_dialog.y, gui.sort_dialog.w, gui.sort_dialog.h = 20, 735, 244, 29
	gui.sort_btn = {}
	for i = 1, #M.TABS do
		local b = Window.new()
		b.x, b.y, b.w, b.h, b.checked = (i - 1) * 23, 0, 23, 29, i == 1
		gui.sort_btn[i] = b
	end
	gui.controls, gui.handlers = {}, {}
	return gui
end
-- CUIScriptWnd: named controls and their event handlers
function Inventory:Register(wnd, name) self.controls[name] = wnd end
function Inventory:AddCallback(name, event, fn, obj)
	self.handlers[name .. ":" .. event] = function() return fn(obj) end
end
-- A click on a registered button (nothing happens if it is hidden)
function Inventory:Click(name)
	local wnd, fn = self.controls[name], self.handlers[name .. ":" .. M.BUTTON_CLICKED]
	if wnd and wnd.shown and fn then fn() return true end
	return false
end
-- like UIInventory:On_Sort
function Inventory:On_Sort(i)
	for k, b in ipairs(self.sort_btn) do b.checked = (k == i) end
	self:SetTab(M.TABS[i])
end
function Inventory:IsShown() return self.shown end
function Inventory:PlaySND() end
-- like UIInventory:On_Sort: set the tab filter and rebuild the lists
function Inventory:SetTab(tab)
	self.tab = tab
	self.possible_kind = (tab == "all") and { s_all = true } or { [tab] = true }
	self:LMode_ResetInventories()
end
-- like UIInventory:ParseInventory: the actor's ruck, filtered by the tab unless ignore_kind
function Inventory:ParseInventory(npc, all, id_list, ignore_kind)
	local t = {}
	if npc ~= ACTOR then return t end
	for id, o in pairs(M.RUCK) do
		local k = M.SECTIONS[o:section()].kind
		if ignore_kind or self.possible_kind.s_all or self.possible_kind[k] then
			if id_list then t[id] = o else t[#t + 1] = o end
		end
	end
	if not id_list then M.sort_list(t) end
	return t
end
function Inventory:ParseRuck()
	return self:ParseInventory(ACTOR)
end
-- like UIInventory:Cond_Move: lets scripts veto a move
function Inventory:Cond_Move(obj, bag)
	local flags = { ret_value = true }
	local cb = M.CALLBACKS.ActorMenu_on_item_before_move
	if cb then cb(flags, 0, obj, self.mode, 1) end
	return flags.ret_value
end
-- like UIInventory:LMode_PutAll: everything listed in the bag goes to the stash
function Inventory:LMode_PutAll()
	local bag, npc = self.CC.actor_bag, self.CC.npc_bag
	local ids = {}
	for id in pairs(bag.indx_id) do ids[#ids + 1] = id end
	local n = 0
	for _, id in ipairs(ids) do
		local o = M.OBJ[id]
		if o and self:Cond_Move(o, "actor_bag") then
			bag:RemoveItem_byID(id)
			M.put(o, "stash")
			npc:AddItem(o)
			n = n + 1
		end
	end
	M.event("Put all: moved %d", n)
end
function Inventory:ParseStash()
	local t = {}
	for _, o in pairs(M.STASH) do t[#t + 1] = o end
	return M.sort_list(t)
end
function Inventory:RefreshSlots()
	local equ = self.CC.actor_equ
	if not equ then return end
	for slot, ci in ipairs(equ.cell) do
		local o = M.SLOTS[slot]
		if o then
			ci:Set(o)
			equ.indx_id[o:id()] = slot
		else
			if ci.ID then equ.indx_id[ci.ID] = nil end
			ci.ID, ci.section = nil, nil
			ci.cell:Show(false)
		end
	end
end
function Inventory:RefreshBag()
	local bag = self.CC.actor_bag
	local inv = self:ParseInventory(ACTOR, nil, true)
	for id, o in pairs(inv) do
		if not bag.indx_id[id] then bag:AddItem(o) end
	end
	local ids = {}
	for id in pairs(bag.indx_id) do ids[#ids + 1] = id end
	for _, id in ipairs(ids) do
		if not inv[id] then bag:RemoveItem_byID(id) end
	end
end
function Inventory:IMode_ResetInventories()
	if self.CC.actor_bag then self.CC.actor_bag:Reinit(self:ParseRuck()) end
end
function Inventory:LMode_ResetInventories()
	self:IMode_ResetInventories()
	if self.CC.npc_bag then self.CC.npc_bag:Reinit(self:ParseStash()) end
	self:RefreshSlots()
end
local function obj_name(o)
	return o and (M.SECTIONS[o:section()].name .. " #" .. o:id()) or "?"
end
M.obj_name = obj_name
-- For log lines: section and id, like the mod's own [MIL] messages (no display names)
local function log_name(o)
	return o and (o:section() .. " #" .. o:id()) or "?"
end
M.log_name = log_name

-- What the real inventory does when a drag ends (simplified)
function Inventory:On_CC_DragDrop(bag_from, idx_from)
	local cc_from = self.CC[bag_from]
	local obj = cc_from:GetObj(idx_from)
	if not obj then return end

	local bag_to, idx_to, obj_to
	for _, cc in pairs(self.CC) do
		bag_to, idx_to, obj_to = cc:GetCell_Focused()
		if bag_to then break end
	end
	if not bag_to then
		for name, cc in pairs(self.CC) do
			if cc:IsCursorOverWindow() then bag_to = name break end
		end
	end
	if not bag_to then return end

	local bag, npc, equ = self.CC.actor_bag, self.CC.npc_bag, self.CC.actor_equ

	-- onto an equipment slot
	if bag_to == "actor_equ" and equ then
		local slot = idx_to
		if not slot then return end
		if M.SECTIONS[obj:section()].kind ~= "weapon" then
			M.event("Slot takes weapons only: %s", log_name(obj))
			return
		end
		local old = M.SLOTS[slot]
		cc_from:RemoveItem_byID(obj:id())
		M.put(obj, "slot", slot)
		if old and old ~= obj then
			M.put(old, "ruck")
			bag:AddItem(old)
		end
		self:RefreshSlots()
		M.event("Equipped: %s", log_name(obj))
		return
	end

	-- onto another item: the game runs an action (load ammo, attach, charge...)
	if obj_to then
		if obj_to ~= obj then
			M.event("Action: %s -> %s (handled by the game)", log_name(obj), log_name(obj_to))
		end
		return
	end

	if bag_to == bag_from then
		M.event("! Drop on an empty spot of the same container reached the inventory: %s", log_name(obj))
		return
	end

	if bag_to == "actor_bag" then
		if bag_from == "npc_bag" then
			npc:RemoveItem_byID(obj:id())
			M.put(obj, "ruck")
			bag:AddItem(obj)
			M.event("Taken from the stash: %s", log_name(obj))
		elseif bag_from == "actor_equ" then
			M.put(obj, "ruck")
			self:RefreshSlots()
			bag:AddItem(obj)
			M.event("Unequipped: %s", log_name(obj))
		end
	elseif bag_to == "npc_bag" then
		if bag_from == "actor_bag" then
			bag:RemoveItem_byID(obj:id())
		elseif bag_from == "actor_equ" then
			self:RefreshSlots()
		end
		M.put(obj, "stash")
		npc:AddItem(obj)
		self:RefreshSlots()
		M.event("Put into the stash: %s", log_name(obj))
	end
end

BASE_INVENTORY = snapshot(Inventory)

-------------------------------------------------------------------------------
-- Globals + loading the mod
-------------------------------------------------------------------------------
M.BUTTON_CLICKED = 17
M.XML_FILES = {} -- names passed to CScriptXmlInit():ParseFile
M.CALLBACKS = {}
M.SETTINGS = nil -- set to a table to emulate MCM: ["manual_inv_layout/<opt>"] = value

function M.install_globals(gui)
	_G.printf = function(fmt, ...)
		local ok, s = pcall(string.format, fmt, ...)
		M.LOG[#M.LOG + 1] = ok and s or ("printf error: " .. tostring(s))
	end
	_G.time_global = function() return M.NOW end
	_G.vector2 = V
	_G.sound_object = function() return {} end
	_G.GetARGB = function(a, r, g, b) return { a = a, r = r, g = g, b = b } end
	_G.GetCursorPosition = function()
		M.CALLS = M.CALLS + 1
		return V():set(M.MOUSE.x * M.CURSOR_SCALE, M.MOUSE.y * M.CURSOR_SCALE)
	end
	_G.SYS_GetParam = function(_, sec, key, def)
		local d = M.SECTIONS[sec]
		if key == "inv_grid_width" then return d.w end
		if key == "inv_grid_height" then return d.h end
		if key == "kind" then return d.kind end
		return def
	end
	_G.utils_xml = {
		screen_ratio = function() return M.RATIO end,
		get_item_axis = function(sec, gs)
			local d = M.SECTIONS[sec]
			return { w = d.w * gs, h = d.h * gs }
		end,
		sync_element = function(e, b)
			e:SetWndPos(b:GetWndPos())
			e:SetWndSize(V():set(b:GetWidth(), b:GetHeight()))
		end,
	}
	_G.utils_ui = { UICellContainer = Container, UICellItem = Cell }
	_G.ui_inventory = { GUI = gui, UIInventory = M.Inventory }
	_G.spairs = M.spairs
	_G.ui_events = { BUTTON_CLICKED = M.BUTTON_CLICKED }
	_G.CScriptXmlInit = function()
		local xml = {}
		function xml:ParseFile(name)
			assert(io.open("gamedata/configs/ui/" .. name, "rb"), "no such ui xml: " .. name):close()
			M.XML_FILES[#M.XML_FILES + 1] = name
		end
		function xml:Init3tButton(path, parent)
			local b = Window.new()
			b.w, b.h, b.path, b.parent = 23, 29, path, parent
			return b
		end
		return xml
	end
	_G.db = { actor = ACTOR }
	_G.level = { object_by_id = function(id) return M.OBJ[id] end }
	_G.RegisterScriptCallback = function(name, fn) M.CALLBACKS[name] = fn end
	_G.ui_mcm = { get = function(k) return M.SETTINGS and M.SETTINGS[k] end }
	_G.custom_functor_autoinject = {
		add_functor = function(name, cond, fname, cond2, action, override)
			M.FUNCTOR = { name = name, cond = cond, fname = fname, action = action }
		end,
	}
end

-- Real scripts of Inventory Open Lag Reducer (downloaded by `make env-mods`, not in
-- the repository). When M.REAL_MODS_DIR is set they are loaded before the mod, in
-- the game's order, each as its own namespace:
--   seax_sortingplus_opt_sort_by_kind - the comparator and FindFreeCell of SortingPlus, optimised
--   zzz_ray_sortingplus_mcm           - replaces UICellContainer.Reinit and, during it,
--                                       puts FindFreeCell on the container instance
-- SortingPlus itself is replaced by a table with the state those scripts read from it
-- (the SortingPlus build of G.A.M.M.A. that exports this state is not on GitHub).
M.REAL_MODS_DIR = nil
M.REAL_MODS = { "seax_sortingplus_opt_sort_by_kind", "zzz_ray_sortingplus_mcm" }
M.FAVORITES, M.JUNK = {}, {} -- [section] = "favorites" / "junk", as SortingPlus keeps them

function M.real_mods_available(dir)
	for _, name in ipairs(M.REAL_MODS) do
		local fh = io.open(dir .. "/" .. name .. ".script", "rb")
		if not fh then return false end
		fh:close()
	end
	return true
end

local function load_real_mods()
	for _, name in ipairs(M.REAL_MODS) do _G[name] = nil end
	_G.zzz_rax_sortingplus_mcm = nil
	if not M.REAL_MODS_DIR then return end

	local order = { favorites = 0, junk = 100, na = 99 }
	for k, v in pairs(M.KIND_ORDER) do order[k] = v end
	_G.zzz_rax_sortingplus_mcm = {
		SORTFAVS = true, SORTJUNK = true,
		favorite_itms = M.FAVORITES, junk_itms = M.JUNK,
		item_order = order,
		get_sort_kind = function(sec) return M.SECTIONS[sec].kind end,
	}
	for _, name in ipairs(M.REAL_MODS) do
		local chunk = assert(loadfile(M.REAL_MODS_DIR .. "/" .. name .. ".script"))
		local env = setmetatable({}, { __index = _G })
		setfenv(chunk, env)
		chunk()
		_G[name] = env
	end
end

-- Load (or reload) the mod script; returns its module environment
function M.load_mod(path)
	M.restore_container_methods()
	load_real_mods()
	M.CALLBACKS = {}
	local chunk, e = loadfile(path)
	if not chunk then return nil, e end
	local env = setmetatable({}, { __index = _G })
	setfenv(chunk, env)
	local ok, e2 = pcall(chunk)
	if not ok then return nil, e2 end
	env.on_game_start()
	return env
end

function M.clear_world()
	M.OBJ, M.RUCK, M.STASH, M.SLOTS = {}, {}, {}, {}
	M.next_id = 1
end

return M
