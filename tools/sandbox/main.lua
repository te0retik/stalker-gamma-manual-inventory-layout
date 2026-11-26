--[[
	Manual Inventory Layout — sandbox (LÖVE 11.x)

	Runs the real mod script (gamedata/scripts/zzzz_manual_inv_layout_mcm.script)
	on top of tests/mock_env.lua, a small stand-in for the Anomaly inventory UI,
	so the logic can be tried with the mouse without starting the game.

	Run from the repository root:   love tools/sandbox
	or drag the tools/sandbox folder onto love.exe (Windows).
--]]

local E           -- tests/mock_env.lua
local env         -- the mod's script environment
local gui         -- UIInventory stand-in
local ROOT        -- repository root
local SCRIPT_REL = "gamedata/scripts/zzzz_manual_inv_layout_mcm.script"

local font, font_small
local icons, scene -- tools/sandbox/icons.lua, canvas from tools/sandbox/scene.lua
local buttons = {}
local logview = {}
local seen_log, seen_events = 0, 0
local saved_game = nil
local status_msg = ""
local stats = { calls = 0, drag = 0, allocs = 0, peak = 0, peak_t = 0 }

local GS, GL = 41, 2

-------------------------------------------------------------------------------
-- Settings shown as toggles (MCM stand-in)
-------------------------------------------------------------------------------
local OPTIONS = {
	{ id = "enabled",        label = "Ручная раскладка",          def = true },
	{ id = "drop_to_cursor", label = "Класть под курсор",          def = true },
	{ id = "append_new",     label = "Новые вещи в конец",         def = false },
	{ id = "preview",        label = "Подсветка клеток",           def = true },
	-- shown in the filter row, next to the tabs they affect
	{ id = "filter_dim",     label = "Остальные вещи полупрозрачные", def = true,  filter = true },
	{ id = "filter_top",     label = "Выбранные вещи вверху (временный вид)", def = false, filter = true },
	{ id = "fast_hit",       label = "Быстрый расчёт клетки",      def = true },
	{ id = "debug",          label = "Отладочный лог",             def = true },
}

-- The ten sorting tabs of G.A.M.M.A., in the game's order. The id is the item
-- kind the tab selects (the game takes the kinds from button_sort_tab_N).
local TABS = {
	{ id = "all",      label = "Все" },
	{ id = "weapon",   label = "Оружие" },
	{ id = "outfit",   label = "Броня" },
	{ id = "ammo",     label = "Патроны" },
	{ id = "artefact", label = "Артефакты" },
	{ id = "tool",     label = "Инструменты" },
	{ id = "food",     label = "Еда и питьё" },
	{ id = "med",      label = "Медицина" },
	{ id = "upgrade",  label = "Обвесы и апгрейды" },
	{ id = "misc",     label = "Прочее" },
}
-- Kinds of the sandbox items for these tabs (the tests keep the coarser kinds of mock_env)
local KINDS = { helmet = "outfit", outfit = "outfit", vodka = "food", toolkit = "tool", scope = "upgrade" }

-- Screen layout: the toolbar of the sandbox on top, then the "game screen", then
-- the log. The game screen repeats the loot window of the game and is built from
-- the proportions of its textures (ui_actor_menu.dds): a side panel is 928x1536,
-- the middle column (equipment, artefact belt, stats, sort buttons) 662x1536.
-- The other inventory is on the left, the player's backpack on the right.
local GAME_Y, GAME_H = 130, 600
local PANEL_Y, PANEL_H = GAME_Y + 6, GAME_H - 12
local K = PANEL_H / 1536 -- texture pixels -> screen
local SIDE_W, CENTER_W = math.floor(928 * K + 0.5), math.floor(662 * K + 0.5)
local P_LEFT   = { x = math.floor((1400 - 2 * SIDE_W - CENTER_W - 12) / 2), w = SIDE_W }
local P_CENTER = { x = P_LEFT.x + SIDE_W + 6, w = CENTER_W }
local P_RIGHT  = { x = P_CENTER.x + CENTER_W + 6, w = SIDE_W }
local GRID_Y, GRID_H = PANEL_Y + 90, 462     -- item area of a side panel
local BAR_Y, BAR_H = PANEL_Y + 561, 22       -- its bottom bar
local LOG_Y = GAME_Y + GAME_H + 6
-- In the middle column, in texture pixels: the two weapon slots and the sorter bar
local SLOTS = { { 11, 144, 197, 472 }, { 456, 144, 198, 472 } } -- SECONDARY, PRIMARY
local SORTER = { 22, 1459, 618, 74 }

-- Weight of the sandbox items, kg (for the "weight" line of the panels)
local WEIGHT = {
	ak74 = 3.3, pm = 0.73, toz34 = 3.2, medkit = 0.1, bandage = 0.05, ammo_545 = 0.33, ammo_9x18 = 0.2,
	vodka = 0.6, detector = 0.4, scope = 0.6, helmet = 1.2, toolkit = 3.0, outfit = 5.0, huge = 10,
}

local KIND_COLOR = {
	weapon = { 0.58, 0.46, 0.30 },
	ammo   = { 0.62, 0.56, 0.22 },
	med    = { 0.30, 0.56, 0.36 },
	misc   = { 0.36, 0.42, 0.58 },
}

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------
local function addlog(s)
	logview[#logview + 1] = s
	if #logview > 400 then table.remove(logview, 1) end
end

local function pull_logs()
	for i = seen_log + 1, #E.LOG do addlog(E.LOG[i]) end
	seen_log = #E.LOG
	for i = seen_events + 1, #E.EVENTS do addlog("> " .. E.EVENTS[i]) end
	seen_events = #E.EVENTS
end

local function opt_key(id) return "manual_inv_layout/" .. id end

local function apply_options()
	if E.CALLBACKS.on_option_change then E.CALLBACKS.on_option_change() end
end

local function script_path()
	return ROOT .. "/" .. SCRIPT_REL
end

local function make_containers()
	local bag = E.Container.new("actor_bag", gui, { ox = P_RIGHT.x + 9, oy = GRID_Y, cols = 10, vh = GRID_H })
	local npc = E.Container.new("npc_bag", gui, { ox = P_LEFT.x + 9, oy = GRID_Y, cols = 10, vh = GRID_H })
	local equ = E.Container.new("actor_equ", gui, { ox = P_CENTER.x, oy = PANEL_Y, cols = 6,
		vw = P_CENTER.w, vh = math.floor(980 * K), manual = true })
	for slot, r in ipairs(SLOTS) do
		local c = E.Cell.new(equ, slot, true)
		c.cell:SetWndPos(E.V():set(r[1] * K, r[2] * K))
		c.cell:SetWndSize(E.V():set(r[3] * K, r[4] * K))
		c.cell:Show(false)
		equ.cell[slot] = c
	end
	gui.CC = { actor_bag = bag, npc_bag = npc, actor_equ = equ }
end

local function open_inventory()
	gui:LMode_ResetInventories()
end

local function new_world()
	E.clear_world()
	for _, s in ipairs({ "ak74", "pm", "medkit", "medkit", "medkit", "bandage", "bandage",
		"ammo_545", "ammo_545", "ammo_9x18", "vodka", "detector", "scope", "helmet", "toolkit", "outfit" }) do
		E.new_obj(s, "ruck")
	end
	for _, s in ipairs({ "toz34", "ammo_545", "helmet", "medkit", "scope", "vodka" }) do
		E.new_obj(s, "stash")
	end
	E.put(E.new_obj("ak74", "ruck"), "slot", 2)
end

local function load_mod()
	local m = {}
	if env and E.CALLBACKS.save_state then E.CALLBACKS.save_state(m) end
	-- the reloaded script has to create its button again (the old one calls the old script)
	gui.mil_reset_btn, gui.controls, gui.handlers = nil, {}, {}
	local new_env, e = E.load_mod(script_path())
	if not new_env then
		status_msg = "Ошибка загрузки скрипта: " .. tostring(e)
		addlog("! Script failed to load: " .. tostring(e))
		return false
	end
	env = new_env
	apply_options()
	E.CALLBACKS.load_state(m)
	if E.CALLBACKS.actor_on_first_update then E.CALLBACKS.actor_on_first_update() end
	status_msg = "Скрипт загружен: " .. SCRIPT_REL
	return true
end

local function world_snapshot()
	local w = {}
	for id, o in pairs(E.OBJ) do
		local where, slot = "ground", nil
		if E.RUCK[id] then where = "ruck" elseif E.STASH[id] then where = "stash" end
		for s, so in pairs(E.SLOTS) do if so == o then where, slot = "slot", s end end
		w[#w + 1] = { id = id, sec = o:section(), where = where, slot = slot }
	end
	return w
end

local function deep_copy(t)
	if type(t) ~= "table" then return t end
	local r = {}
	for k, v in pairs(t) do r[k] = deep_copy(v) end
	return r
end

local function save_game()
	local m = {}
	E.CALLBACKS.save_state(m)
	saved_game = { m = deep_copy(m), world = world_snapshot() }
	local n = 0
	for _ in pairs(m.manual_inv_layout.bags.actor_bag or {}) do n = n + 1 end
	status_msg = "Сохранено (позиций в рюкзаке: " .. n .. ")"
end

local function load_game()
	if not saved_game then status_msg = "Сначала сохрани игру" return end
	E.clear_world()
	for _, w in ipairs(saved_game.world) do
		E.new_obj(w.sec, w.where, w.id)
		if w.where == "slot" then E.put(E.OBJ[w.id], "slot", w.slot) end
	end
	make_containers() -- the UI is created anew after loading, like in the game
	E.CALLBACKS.load_state(deep_copy(saved_game.m))
	open_inventory()
	status_msg = "Загружено"
end

local PICKUP = { "ak74", "pm", "medkit", "bandage", "ammo_545", "ammo_9x18", "vodka", "detector", "scope", "helmet", "toolkit", "outfit", "toz34" }

local function pickup_random()
	local s = PICKUP[love.math.random(#PICKUP)]
	local o = E.new_obj(s, "ruck")
	gui:RefreshBag()
	addlog("> Picked up: " .. E.log_name(o))
end

local function stash_random()
	local s = PICKUP[love.math.random(#PICKUP)]
	local o = E.new_obj(s, "stash")
	gui.CC.npc_bag:AddItem(o)
	addlog("> Appeared in the stash: " .. E.log_name(o))
end

local function set_tab(i)
	gui:On_Sort(i)
end

-------------------------------------------------------------------------------
-- Controls
-------------------------------------------------------------------------------
-- Toolbar of the sandbox (above the game screen), split into rows by what the
-- buttons do; every row has a caption on the left and its own colour:
--   game   - what the player does in the game
--   mcm    - settings of the mod (on/off switches)
--   filter - the two settings that change what the sorting tabs do
--   dev    - sandbox service actions
-- Controls that exist in the game are inside the game screen and look like there:
-- the sorting tabs with the mod's reset button, "put all".
local GROUP_X, ROW_H = 150, 30
local SWITCH_W = 30
local GROUPS = {
	game = { label = "Действия в игре",  color = { 0.24, 0.30, 0.42 } },
	mcm  = { label = "Настройки MCM",    color = { 0.20, 0.20, 0.23 } },
	filter = { label = "Фильтр по вкладке", color = { 0.36, 0.30, 0.18 } },
	dev  = { label = "Песочница",        color = { 0.34, 0.22, 0.30 } },
}
local group_rows = {} -- { { id, y } } in drawing order
local sorter = { x = 0, y = 0, w = 0, h = 0 } -- background of the tab bar

-- Colours of the mod (MCM sliders 0..255), edited with a pop-up picker
local COLORS = {
	{ id = "free",  label = "Свободная клетка", ch = { "free_r", "free_g", "free_b", "free_a" } },
	{ id = "block", label = "Занятая клетка",   ch = { "block_r", "block_g", "block_b", "block_a" } },
	{ id = "dim",   label = "Скрытые фильтром", ch = { "dim_alpha" } },
}
local CH_NAME = { "R", "G", "B", "A" }
local picker = nil -- { color = COLORS[i], x, y, w, h, drag = channel index being dragged }
local PICK = { w = 268, pad = 12, row = 24, sx = 34, sw = 170 }

-- Default of an MCM option, from the mod's own menu description
local function option_default(id)
	for _, o in ipairs(env.on_mcm_load().gr) do
		if o.id == id then return o.def end
	end
end

local function color_value(id)
	local v = E.SETTINGS[opt_key(id)]
	if v == nil then v = option_default(id) end
	return v
end

-- r, g, b, a (0..1) of a COLORS entry
local function color_rgba(c)
	if #c.ch == 1 then
		return 1, 1, 1, color_value(c.ch[1]) / 255
	end
	return color_value(c.ch[1]) / 255, color_value(c.ch[2]) / 255, color_value(c.ch[3]) / 255, color_value(c.ch[4]) / 255
end

local function open_picker(c, b)
	if picker and picker.color == c then picker = nil return end
	local h = PICK.pad * 2 + #c.ch * PICK.row + 34
	picker = { color = c, x = math.min(b.x, 1400 - PICK.w - 8), y = b.y + b.h + 4, w = PICK.w, h = h }
end

local function picker_set(i, mx)
	local t = math.max(0, math.min(1, (mx - (picker.x + PICK.sx)) / PICK.sw))
	E.SETTINGS[opt_key(picker.color.ch[i])] = math.floor(t * 255 + 0.5)
	apply_options()
end

-- true if the click belongs to the picker
local function picker_pressed(mx, my)
	if not picker then return false end
	if mx < picker.x or mx >= picker.x + picker.w or my < picker.y or my >= picker.y + picker.h then
		return false
	end
	local c = picker.color
	for i = 1, #c.ch do
		local y = picker.y + PICK.pad + (i - 1) * PICK.row
		if my >= y and my < y + PICK.row then
			picker.drag = i
			picker_set(i, mx)
			return true
		end
	end
	local by = picker.y + PICK.pad + #c.ch * PICK.row + 6
	if my >= by and my < by + 22 then -- "как в игре": back to the defaults of the mod
		for _, id in ipairs(c.ch) do E.SETTINGS[opt_key(id)] = nil end
		-- nil means "not set in MCM": the mod keeps what it has, so write the defaults explicitly
		for _, id in ipairs(c.ch) do E.SETTINGS[opt_key(id)] = option_default(id) end
		apply_options()
		open_inventory()
	end
	return true
end

local function toggle_option(id)
	local k = opt_key(id)
	E.SETTINGS[k] = not E.SETTINGS[k]
	apply_options()
	open_inventory()
end

-- The button the mod itself adds next to the sorting tabs
local function reset_button_shown()
	local b = gui.mil_reset_btn
	return b and b.shown and true or false
end

local function layout_buttons()
	buttons, group_rows = {}, {}
	local x, y, group = GROUP_X, 8 - ROW_H, nil
	local function row(id)
		group = id
		x, y = GROUP_X, y + ROW_H
		group_rows[#group_rows + 1] = { id = id, y = y }
	end
	local function btn(label, fn, w)
		w = w or (font:getWidth(label) + 22)
		if x + w > 1380 then
			x, y = GROUP_X, y + ROW_H
		end
		local b = { x = x, y = y, w = w, h = 26, label = label, fn = fn, group = group }
		buttons[#buttons + 1] = b
		x = x + w + 8
		return b
	end
	local function switch(o)
		btn(o.label, function() toggle_option(o.id) end, font:getWidth(o.label) + SWITCH_W + 22).opt = o.id
	end

	row("game")
	btn("Подобрать вещь", pickup_random)
	btn("Вещь в тайник", stash_random)
	btn("Упорядочить рюкзак (контекстное меню)", function() env.reset_layout() end)

	row("mcm")
	for _, o in ipairs(OPTIONS) do
		if not o.filter then switch(o) end
	end

	row("filter")
	for _, o in ipairs(OPTIONS) do
		if o.filter then switch(o) end
	end

	-- colour swatches of the mod, in the same row after their own caption
	x = x + 30
	buttons[#buttons + 1] = { x = x, y = y, w = font_small:getWidth("Цвета") + 6, h = 26, label = "Цвета",
		style = "caption", group = group, fn = function() end }
	x = x + buttons[#buttons].w + 6
	for _, c in ipairs(COLORS) do
		local col = c
		local b = btn(c.label, nil, font:getWidth(c.label) + 46)
		b.color, b.style = col, "color"
		b.fn = function() open_picker(col, b) end
		b.hint = "Нажми, чтобы выбрать цвет"
	end

	row("dev")
	btn("Открыть заново (F5)", open_inventory)
	btn("Сохранить (Ctrl+S)", save_game)
	btn("Загрузить (Ctrl+L)", load_game)
	btn("Перезагрузить скрипт (Ctrl+R)", function() load_mod() open_inventory() end)
	-- The new items get the same ids and sections as the old ones (ids start from 1 again),
	-- so the remembered layout would still match them: forget it explicitly.
	btn("Сбросить вещи", function() new_world() make_containers() env.reset_layout() end)

	-- Inside the game screen ---------------------------------------------------
	group = "mcm"
	-- sorting tabs on the bar at the bottom of the middle column; the reset button
	-- of the mod takes the right end of the bar, after the last tab, as in the game
	local n = #TABS
	sorter.x, sorter.y = P_CENTER.x + SORTER[1] * K, PANEL_Y + SORTER[2] * K
	sorter.w, sorter.h = SORTER[3] * K, SORTER[4] * K
	local tw = (sorter.w - 4) / (n + 1) -- the reset button is one more cell of the same size
	for i, t in ipairs(TABS) do
		local tab = t
		buttons[#buttons + 1] = { x = sorter.x + 2 + (i - 1) * tw, y = sorter.y, w = tw, h = sorter.h, label = t.label,
			fn = function() set_tab(i) end, tab = tab.id, num = i, group = group, hint = i .. ". " .. t.label }
	end
	buttons[#buttons + 1] = { x = sorter.x + 2 + n * tw, y = sorter.y, w = tw, h = sorter.h,
		label = "С", fn = function() gui:Click("mil_reset") end, style = "reset", group = group,
		visible = reset_button_shown,
		hint = "Кнопка мода: отсортировать рюкзак как в игре без мода (раскладка забывается)" }

	-- "put all" on the bottom bar of the backpack
	buttons[#buttons + 1] = { x = P_RIGHT.x + 9, y = BAR_Y, w = 130, h = BAR_H, label = "Положить всё",
		fn = function() gui:LMode_PutAll() end, style = "game", group = group, hint = "Shift+P" }
end

local function button_at(mx, my)
	for _, b in ipairs(buttons) do
		if mx >= b.x and mx < b.x + b.w and my >= b.y and my < b.y + b.h
			and not (b.visible and not b.visible()) then
			return b
		end
	end
end

-------------------------------------------------------------------------------
-- LÖVE callbacks
-------------------------------------------------------------------------------
function love.load()
	local src = love.filesystem.getSource()
	ROOT = src .. "/../.."
	package.path = ROOT .. "/tests/?.lua;" .. package.path
	E = require("mock_env")
	for sec, kind in pairs(KINDS) do E.SECTIONS[sec].kind = kind end
	E.SORT_METHOD = "kind" -- containers sort like the game: by item type, a new type from a new row
	-- the real sorting code of Inventory Open Lag Reducer, if `make env-mods` has downloaded it
	local mods_dir = ROOT .. "/.game-res/scripts"
	if E.real_mods_available(mods_dir) then E.REAL_MODS_DIR = mods_dir end
	print(E.REAL_MODS_DIR and ("sorting: Inventory Open Lag Reducer scripts from " .. mods_dir)
		or "sorting: the mock's own sort by kind (run `make env-mods` for the real scripts)")
	icons = require("icons")
	-- real item icons, if `make env-icons` has downloaded the atlas
	local atlas_path = os.getenv("MIL_ICON_ATLAS") or (ROOT .. "/.game-res/ui_icon_equipment.dds")
	local ok, e = icons.load_atlas(atlas_path)
	if e then print("icon atlas not loaded: " .. e) end
	print(ok and ("item icons: " .. atlas_path) or "item icons: drawn (run `make env-icons` for the game's icons)")
	local menu_path = os.getenv("MIL_MENU_ATLAS") or (ROOT .. "/.game-res/ui_actor_menu.dds")
	ok, e = icons.load_menu(menu_path)
	if e then print("window atlas not loaded: " .. e) end
	print(ok and ("sorting tabs: " .. menu_path) or "sorting tabs: drawn")
	ok, e = icons.load_reset(ROOT .. "/gamedata/textures/ui/ui_manual_inv_layout.dds")
	if not ok then print("reset button texture not loaded: " .. tostring(e)) end
	scene = require("scene").build(1400, GAME_H)

	font = love.graphics.newFont("DejaVuSansCondensed.ttf", 13)
	font_small = love.graphics.newFont("DejaVuSansCondensed.ttf", 11)
	love.graphics.setFont(font)

	E.RATIO = 0.75 -- 16:9 screen, like in the game
	E.SETTINGS = {}
	for _, o in ipairs(OPTIONS) do E.SETTINGS[opt_key(o.id)] = o.def end

	gui = E.Inventory.new()
	E.install_globals(gui)
	new_world()
	make_containers()
	load_mod()
	open_inventory()
	layout_buttons()

	-- for the scripted run: open the colour picker of COLORS[i]
	love.sandbox_open_picker = function(i)
		for _, b in ipairs(buttons) do
			if b.color == COLORS[i] then b.fn() end
		end
	end

	if os.getenv("SANDBOX_SELFTEST") then
		love.selftest = coroutine.create(function() require("selftest")(E, gui) end)
	end
end

function love.update(dt)
	E.NOW = E.NOW + math.floor(dt * 1000 + 0.5)
	E.reset_counters()
	for _, cc in pairs(gui.CC) do
		if cc:IsShown() then cc:Update() end
	end
	stats.calls, stats.drag, stats.allocs = E.CALLS, E.DRAG_CALLS, E.DRAG_ALLOCS
	if stats.drag >= stats.peak or E.NOW - stats.peak_t > 1000 then
		stats.peak, stats.peak_t = stats.drag, E.NOW
	end
	pull_logs()
	if love.selftest then
		local ok, e = coroutine.resume(love.selftest)
		if not ok then print("selftest error: " .. tostring(e)) love.event.quit(1) end
		if coroutine.status(love.selftest) == "dead" then love.selftest = nil end
	end
end

function love.mousemoved(x, y)
	E.MOUSE.x, E.MOUSE.y = x, y
	if picker and picker.drag then picker_set(picker.drag, x) end
end

local function container_under_mouse()
	for _, cc in pairs(gui.CC) do
		if cc:IsCursorOverWindow() then return cc end
	end
end

function love.mousepressed(x, y, button)
	E.MOUSE.x, E.MOUSE.y = x, y
	if button == 1 then
		if picker_pressed(x, y) then return end
		local b = button_at(x, y)
		if picker and not (b and b.color) then picker = nil end -- a click elsewhere closes the picker
		if b then b.fn() return end
		for _, cc in pairs(gui.CC) do cc:Update() end
		for _, cc in pairs(gui.CC) do cc:OnMouse1(true) end
	elseif button == 2 then
		-- right click: quick actions
		local cc = container_under_mouse()
		if not cc then return end
		cc:Update()
		local idx = cc.hover.idx
		local o = idx and cc:GetObj(idx)
		if not o then return end
		if cc.ID == "actor_bag" then
			cc:RemoveItem_byID(o:id())
			E.put(o, "ground")
			addlog("> Dropped: " .. E.log_name(o))
		elseif cc.ID == "npc_bag" then
			cc:RemoveItem_byID(o:id())
			E.put(o, "ruck")
			gui.CC.actor_bag:AddItem(o)
			addlog("> Taken from the stash: " .. E.log_name(o))
		elseif cc.ID == "actor_equ" then
			E.put(o, "ruck")
			gui:RefreshSlots()
			gui.CC.actor_bag:AddItem(o)
			addlog("> Unequipped: " .. E.log_name(o))
		end
	end
end

function love.mousereleased(x, y, button)
	E.MOUSE.x, E.MOUSE.y = x, y
	if button == 1 and picker and picker.drag then
		picker.drag = nil
		open_inventory() -- the dimming of hidden items is applied when the cells are refreshed
		return
	end
	if button == 1 then
		for _, cc in pairs(gui.CC) do cc:OnMouse1(false) end
	end
end

function love.wheelmoved(_dx, dy)
	local cc = container_under_mouse()
	if not cc or cc.manual then return end
	local rh = cc.grid_size + cc.grid_line
	local content = (math.max(cc.row_end, 1) + 3) * rh
	local maxs = math.max(0, content - cc.vh)
	cc.scroll_y = math.max(0, math.min(maxs, cc.scroll_y - dy * rh))
end

function love.keypressed(key)
	local ctrl = love.keyboard.isDown("lctrl", "rctrl")
	local shift = love.keyboard.isDown("lshift", "rshift")
	if key == "f5" then open_inventory()
	elseif ctrl and key == "s" then save_game()
	elseif ctrl and key == "l" then load_game()
	elseif ctrl and key == "r" then load_mod() open_inventory()
	elseif shift and key == "p" then gui:LMode_PutAll()
	elseif key == "escape" then love.event.quit()
	else
		local n = tonumber(key)
		if n == 0 then n = 10 end
		if n and TABS[n] then set_tab(n) end
	end
end


-------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------
local G = love.graphics
local C_TEXT   = { 0.80, 0.78, 0.70 }
local C_DIM    = { 0.50, 0.49, 0.44 }
local C_FRAME  = { 0.33, 0.32, 0.28 }
local C_PANEL  = { 0.065, 0.065, 0.06 }

local function hovered(b)
	local mx, my = love.mouse.getPosition()
	return mx >= b.x and mx < b.x + b.w and my >= b.y and my < b.y + b.h
end

-- Four kinds of controls, drawn differently so they cannot be mixed up:
--   action  - toolbar button (rounded rectangle, centred caption)
--   option  - an on/off switch: a pill with a knob, green and to the right when on
--   tab     - sorting tab with a pictogram and its number, like in the game
--   game    - a button of the game window (flat, framed)
local function draw_button(b)
	if b.visible and not b.visible() then return end
	local hover = hovered(b)
	local cy = b.y + b.h / 2

	if b.opt then
		local on = E.SETTINGS[opt_key(b.opt)] and true or false
		if hover then
			G.setColor(1, 1, 1, 0.06)
			G.rectangle("fill", b.x, b.y, b.w, b.h, 4, 4)
		end
		local sx, sy, sh = b.x + 6, cy - 8, 16
		G.setColor(on and { 0.26, 0.62, 0.38 } or { 0.30, 0.30, 0.34 })
		G.rectangle("fill", sx, sy, SWITCH_W, sh, sh / 2, sh / 2)
		G.setColor(on and { 0.95, 0.98, 0.95 } or { 0.62, 0.62, 0.66 })
		G.circle("fill", on and (sx + SWITCH_W - sh / 2) or (sx + sh / 2), cy, sh / 2 - 2.5)
		G.setColor(on and { 0.92, 0.92, 0.92 } or { 0.60, 0.60, 0.64 })
		G.print(b.label, sx + SWITCH_W + 7, b.y + 5)
		return
	end

	if b.tab then
		local on = gui.tab == b.tab
		if icons.has_menu_tab(b.tab) then
			-- the game's own button: black when idle, glowing white when checked
			if on then
				icons.menu_tab(b.tab, b.x + b.w / 2, cy, b.h - 4, true)
			else
				icons.menu_tab(b.tab, b.x + b.w / 2, cy, b.h - 4, false)
				if hover then icons.menu_tab(b.tab, b.x + b.w / 2, cy, b.h - 4, true, 0.35) end
			end
		else
			local bg = { 0.17, 0.17, 0.16 }
			local c = on and { 1, 1, 1 } or (hover and { 0.45, 0.45, 0.43 } or { 0.02, 0.02, 0.02 })
			icons.tab(b.tab, b.x + b.w / 2, cy, (b.h - 6) / 30, c, bg)
		end
		G.setFont(font_small)
		G.setColor(0.45, 0.50, 0.80, on and 0.9 or 0.6)
		G.printf(b.num, b.x, b.y + b.h - 13, b.w - 1, "right")
		G.setFont(font)
		return
	end

	if b.style == "reset" then
		-- the mod's button: the same kind of icon as the tabs, from the mod's own texture
		local state = hover and (love.mouse.isDown(1) and "t" or "h") or "e"
		if not icons.reset(b.x + b.w / 2, cy, b.h - 4, state) then
			G.setColor(hover and { 1, 1, 1 } or { 0.02, 0.02, 0.02 })
			G.printf(b.label, b.x, cy - 8, b.w, "center")
		end
		return
	end

	if b.style == "caption" then
		G.setFont(font_small)
		G.setColor(0.72, 0.72, 0.76)
		G.print(b.label, b.x, b.y + 7)
		G.setFont(font)
		return
	end

	if b.style == "color" then
		local open = picker and picker.color == b.color
		G.setColor(open and { 0.30, 0.30, 0.34 } or (hover and { 0.26, 0.26, 0.30 } or { 0.18, 0.18, 0.21 }))
		G.rectangle("fill", b.x, b.y, b.w, b.h, 4, 4)
		G.setColor(open and { 0.75, 0.75, 0.80 } or { 0.45, 0.45, 0.5 })
		G.rectangle("line", b.x, b.y, b.w, b.h, 4, 4)
		-- the swatch on a dark tile, as the colour looks over the inventory
		local r, g, bl, a = color_rgba(b.color)
		G.setColor(0.07, 0.07, 0.06)
		G.rectangle("fill", b.x + 6, b.y + 5, 22, 16)
		G.setColor(r, g, bl, a)
		G.rectangle("fill", b.x + 6, b.y + 5, 22, 16)
		G.setColor(0.6, 0.6, 0.64)
		G.rectangle("line", b.x + 6.5, b.y + 5.5, 21, 15)
		G.setColor(0.92, 0.92, 0.92)
		G.print(b.label, b.x + 35, b.y + 5)
		return
	end

	if b.style == "game" then
		G.setColor(hover and { 0.20, 0.20, 0.18 } or { 0.13, 0.13, 0.12 })
		G.rectangle("fill", b.x, b.y, b.w, b.h, 2, 2)
		G.setColor(hover and { 0.55, 0.53, 0.45 } or C_FRAME)
		G.rectangle("line", b.x + 0.5, b.y + 0.5, b.w - 1, b.h - 1, 2, 2)
		G.setColor(hover and { 1, 1, 1 } or C_TEXT)
		G.printf(b.label, b.x, cy - 8, b.w, "center")
		return
	end

	local base = GROUPS[b.group].color
	local lift = hover and 0.10 or 0
	G.setColor(base[1] + lift, base[2] + lift, base[3] + lift)
	G.rectangle("fill", b.x, b.y, b.w, b.h, 4, 4)
	G.setColor(0.45, 0.45, 0.5)
	G.rectangle("line", b.x, b.y, b.w, b.h, 4, 4)
	G.setColor(0.92, 0.92, 0.92)
	G.printf(b.label, b.x, b.y + 5, b.w, "center")
end

-- Toolbar background, row captions and the lines between the button groups
local function draw_groups()
	G.setColor(0.07, 0.07, 0.08)
	G.rectangle("fill", 0, 0, 1400, GAME_Y)
	G.setFont(font_small)
	for i, r in ipairs(group_rows) do
		local g = GROUPS[r.id]
		G.setColor(g.color[1] + 0.25, g.color[2] + 0.25, g.color[3] + 0.25)
		G.rectangle("fill", 20, r.y + 3, 4, 20, 2, 2)
		G.setColor(0.72, 0.72, 0.76)
		G.print(g.label, 32, r.y + 6)
		if i > 1 then
			G.setColor(0.22, 0.22, 0.25)
			G.line(20, r.y - 2.5, 1380, r.y - 2.5)
		end
	end
	G.setFont(font)
end

-- Diagonal hatching, as on the empty slots and bars of the game window
local function hatch(x, y, w, h, step, alpha)
	G.setScissor(x, y, w, h)
	G.setColor(1, 1, 1, alpha or 0.035)
	G.setLineWidth(1)
	for i = -h, w, step or 6 do
		G.line(x + i, y + h, x + i + h, y)
	end
	G.setScissor()
end

-- Window panel of the game screen: dark, nearly opaque, thin frame
local function draw_panel(p)
	local x, y, w, h = p.x, PANEL_Y, p.w, PANEL_H
	G.setColor(C_PANEL[1], C_PANEL[2], C_PANEL[3], 0.93)
	G.rectangle("fill", x, y, w, h)
	G.setColor(0, 0, 0, 0.9)
	G.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1)
	G.setColor(C_FRAME[1], C_FRAME[2], C_FRAME[3], 0.7)
	G.rectangle("line", x + 2.5, y + 2.5, w - 5, h - 5)
end

-- Head-and-shoulders placeholder for the portrait in a panel header
local function draw_portrait(x, y, s, frame, box)
	G.setColor(0.12, 0.13, 0.13)
	G.rectangle("fill", x, y, s, s)
	G.setScissor(x, y, s, s)
	if box then
		-- an open crate, as the game shows for a stash
		local cx, cy, u = x + s / 2, y + s / 2, s / 56
		G.setColor(0.62, 0.62, 0.60)
		G.polygon("fill", cx - 15 * u, cy - 2 * u, cx + 3 * u, cy + 2 * u, cx + 3 * u, cy + 17 * u, cx - 15 * u, cy + 12 * u)
		G.setColor(0.80, 0.80, 0.78)
		G.polygon("fill", cx + 3 * u, cy + 2 * u, cx + 16 * u, cy - 3 * u, cx + 16 * u, cy + 11 * u, cx + 3 * u, cy + 17 * u)
		G.setColor(0.30, 0.30, 0.29)
		G.polygon("fill", cx - 15 * u, cy - 2 * u, cx - 2 * u, cy - 7 * u, cx + 16 * u, cy - 3 * u, cx + 3 * u, cy + 2 * u)
		G.setColor(0.72, 0.72, 0.70)
		G.polygon("fill", cx - 2 * u, cy - 7 * u, cx + 16 * u, cy - 3 * u, cx + 13 * u, cy - 17 * u, cx - 5 * u, cy - 19 * u)
	else
		G.setColor(0.27, 0.28, 0.26)
		G.circle("fill", x + s / 2, y + s * 0.40, s * 0.19)
		G.ellipse("fill", x + s / 2, y + s * 1.02, s * 0.38, s * 0.36)
	end
	G.setScissor()
	G.setColor(frame)
	G.rectangle("line", x + 0.5, y + 0.5, s - 1, s - 1)
end

-- Side panel: header (name, subtitle, portrait) and the bottom bar. With the
-- game's window atlas the whole panel is its texture and the texts go into its boxes.
local function draw_side_panel(p, name, sub, frame, cc, bar_x, box)
	local hx, hy, px, py, ps
	if icons.menu_draw("side", p.x, PANEL_Y, p.w, PANEL_H) then
		local tw, th = icons.menu_size("side")
		local kx, ky = p.w / tw, PANEL_H / th
		hx, hy = p.x + 12 * kx, PANEL_Y + 16 * ky
		ps = math.min(252 * kx, 186 * ky) - 8
		px, py = p.x + 658 * kx + (252 * kx - ps) / 2, PANEL_Y + 18 * ky + (186 * ky - ps) / 2
	else
		draw_panel(p)
		local x, y, w = p.x + 8, PANEL_Y + 8, p.w - 16
		G.setColor(0.11, 0.11, 0.10)
		G.rectangle("fill", x, y, w, 56)
		hatch(x, y + 38, w - 62, 18, 6, 0.03)
		hx, hy, px, py, ps = x, y, x + w - 56, y, 56
		local bx = bar_x or x
		G.setColor(0.11, 0.11, 0.10)
		G.rectangle("fill", bx, BAR_Y, x + w - bx, BAR_H)
	end
	G.setColor(C_TEXT)
	G.print(name, hx + 10, hy + 7)
	G.setFont(font_small)
	G.setColor(C_DIM)
	G.print(sub, hx + 10, hy + 23)
	G.setFont(font)
	draw_portrait(px, py, ps, frame, box)

	-- bottom bar: total weight of the container, as in the game
	local kg = 0
	for _, ci in pairs(cc.cell) do
		if ci.section and ci:IsShown() then
			kg = kg + (WEIGHT[ci.section] or 0) * (1 + (ci.CountChilds and ci:CountChilds() or 0))
		end
	end
	local right = p.x + p.w - 8
	G.setFont(font_small)
	G.setColor(C_DIM)
	G.printf("Вес", right - 200, BAR_Y + 5, 200 - 64, "right")
	G.setColor(C_TEXT)
	G.printf(string.format("%.1f кг", kg), right - 200, BAR_Y + 5, 200 - 10, "right")
	G.setFont(font)
end

local function stack_count(ci)
	return 1 + (ci.CountChilds and ci:CountChilds() or 0)
end

-- An item as in the game: its picture straight on the window, no tile under it
-- (a very faint one is kept so the occupied cells can be told apart)
local function draw_item(ci, x, y, w, h, alpha, no_tile)
	local d = E.SECTIONS[ci.section]
	local dim = (tonumber(E.SETTINGS and E.SETTINGS[opt_key("dim_alpha")]) or 70) / 255
	local a = ((ci.color_id == "hide") and dim or 1) * (alpha or 1)
	if not no_tile then
		G.setColor(1, 1, 1, 0.045 * a)
		G.rectangle("fill", x + 1, y + 1, w - 2, h - 2, 2, 2)
	end
	if not icons.item(ci.section, d.w, d.h, x, y, w, h, a) then
		local col = KIND_COLOR[d.kind] or { 0.5, 0.5, 0.5 }
		G.setColor(col[1], col[2], col[3], a)
		G.rectangle("fill", x + 3, y + 3, w - 6, h - 6, 3, 3)
	end
	local n = stack_count(ci)
	if n > 1 then
		G.setFont(font_small)
		G.setColor(0.86, 0.84, 0.74, a)
		G.print("x" .. n, x + 3, y + h - 14)
		G.setFont(font)
	end
end

local function draw_grid_container(cc)
	local ox, oy, vw, vh = cc.ox, cc.oy, cc.vw, cc.vh

	G.setScissor(ox, oy, vw, vh)
	G.push()
	G.translate(ox, oy - cc.scroll_y)

	-- the grid is barely visible in the game; here just enough to aim at a cell
	local ratio = E.RATIO
	local rh = GS + GL
	local first = math.floor(cc.scroll_y / rh) + 1
	local last = first + math.ceil(vh / rh) + 1
	G.setColor(1, 1, 1, 0.028)
	for r = first, last do
		for c = 1, cc.cols do
			local x = ((c * GS) - GS) * ratio + GL * c
			local y = (r * GS - GS) + GL * r
			G.rectangle("fill", x, y, GS * ratio, GS)
		end
	end

	for idx, ci in pairs(cc.cell) do
		if ci:IsShown() and not (cc.hold.idx == idx and cc.hold.ico.shown) then
			local w = ci.cell
			draw_item(ci, w.x, w.y, w.w, w.h)
		end
	end
	-- the dragged item stays faintly in place
	if cc.hold.idx and cc.hold.ico.shown then
		local ci = cc.cell[cc.hold.idx]
		if ci and ci:IsShown() then
			G.setColor(1, 1, 1, 0.25)
			G.rectangle("line", ci.cell.x + 1, ci.cell.y + 1, ci.cell.w - 2, ci.cell.h - 2, 3, 3)
		end
	end

	-- preview overlays created by the mod
	for _, w in ipairs(cc.windows) do
		if w.shown and w.texture and w.color then
			local c = w.color
			G.setColor(c.r / 255, c.g / 255, c.b / 255, c.a / 255)
			G.rectangle("fill", w.x, w.y, w.w, w.h)
		end
	end

	G.pop()
	G.setScissor()

	-- scroll bar
	local rows = math.max(cc.row_end + 3, 1)
	local content = rows * rh
	if content > vh then
		local h = vh * vh / content
		local y = oy + (vh - h) * (cc.scroll_y / (content - vh))
		G.setColor(0.42, 0.42, 0.40)
		G.rectangle("fill", ox + vw + 5, y, 5, h)
	end
end

local SLOT_NAMES = { "SECONDARY", "PRIMARY" }

-- Weapon slots are tall, the weapon in them stands upright (muzzle up), as in the game
local function draw_equipment(cc)
	for slot, ci in ipairs(cc.cell) do
		local w = ci.cell
		local x, y = cc.ox + w.x, cc.oy + w.y
		if not icons.has_menu() then
			G.setColor(0.10, 0.10, 0.095)
			G.rectangle("fill", x, y, w.w, w.h)
			hatch(x, y, w.w, w.h, 5, 0.045)
			G.setColor(C_FRAME[1], C_FRAME[2], C_FRAME[3], 0.6)
			G.rectangle("line", x + 0.5, y + 0.5, w.w - 1, w.h - 1)
			G.setFont(font_small)
			G.setColor(C_TEXT)
			G.print(SLOT_NAMES[slot], x + 2, y - 14)
			G.setFont(font)
		end
		if ci.ID and ci:IsShown() and not (cc.hold.idx == slot and cc.hold.ico.shown) then
			local d = E.SECTIONS[ci.section]
			local iw, ih = d.w * GS * E.RATIO, d.h * GS
			local k = math.min((w.h - 16) / iw, (w.w - 8) / ih)
			G.push()
			G.translate(x + w.w / 2, y + w.h / 2)
			G.rotate(-math.pi / 2)
			draw_item(ci, -iw * k / 2, -ih * k / 2, iw * k, ih * k, nil, true)
			G.pop()
		end
	end
end

-- The numbers the game prints next to the stat icons of the middle column. The
-- sandbox has no character, so these are fixed sample values, for the look only.
-- { x, y of the icon in the texture, text }
local STATS = {
	{ 43, 1181, "100%" }, { 200, 1181, "71%" }, { 360, 1181, "83%" }, { 515, 1181, "73%" },
	{ 43, 1243, "8%" },  { 261, 1243, "1%" },  { 480, 1243, "1%" },
	{ 43, 1298, "8%" },  { 261, 1298, "1%" },
	{ 43, 1354, "4%" },  { 261, 1354, "13%" }, { 480, 1354, "1%" },
	{ 43, 1408, "11%" }, { 261, 1408, "5%" },
}

local HELP =
	"ЛКМ — перетащить: на пустое место — переложить, на другой предмет — действие игры (зарядить и т.п.).\n" ..
	"ПКМ: в рюкзаке — выбросить, в тайнике — взять, в слоте — снять.\n" ..
	"Колесо — прокрутка. 1–9, 0 — вкладки. Esc — выход."

local function draw_center_panel()
	if icons.menu_draw("center", P_CENTER.x, PANEL_Y, P_CENTER.w, PANEL_H) then
		G.setFont(font_small)
		G.setColor(C_TEXT)
		for _, st in ipairs(STATS) do
			G.print(st[3], P_CENTER.x + st[1] * K + 13, PANEL_Y + st[2] * K - 7)
		end
		G.setFont(font)
	else
		draw_panel(P_CENTER)
		G.setColor(0.17, 0.17, 0.16)
		G.rectangle("fill", sorter.x, sorter.y, sorter.w, sorter.h, 3, 3)
		G.setColor(C_FRAME[1], C_FRAME[2], C_FRAME[3], 0.8)
		G.rectangle("line", sorter.x + 0.5, sorter.y + 0.5, sorter.w - 1, sorter.h - 1, 3, 3)
	end
	draw_equipment(gui.CC.actor_equ)
end

local function draw_ghost()
	for _, cc in pairs(gui.CC) do
		if cc.hold.idx and cc.hold.ico.shown then
			local ci = cc.cell[cc.hold.idx]
			if ci and ci.section then
				local d = E.SECTIONS[ci.section]
				local w, h = d.w * GS * E.RATIO, d.h * GS
				draw_item(ci, E.MOUSE.x, E.MOUSE.y, w, h, 0.6)
			end
		end
	end
end

-- Pop-up with one slider per channel of the colour being edited
local function draw_picker()
	if not picker then return end
	local c, x, y = picker.color, picker.x, picker.y
	G.setColor(0.10, 0.10, 0.12, 0.98)
	G.rectangle("fill", x, y, picker.w, picker.h, 5, 5)
	G.setColor(0.50, 0.50, 0.56)
	G.rectangle("line", x + 0.5, y + 0.5, picker.w - 1, picker.h - 1, 5, 5)
	G.setFont(font_small)
	for i, id in ipairs(c.ch) do
		local ry = y + PICK.pad + (i - 1) * PICK.row
		local v = color_value(id)
		local name = #c.ch == 1 and "A" or CH_NAME[i]
		G.setColor(0.80, 0.80, 0.84)
		G.print(name, x + PICK.pad, ry + 4)
		local sx, sw = x + PICK.sx, PICK.sw
		G.setColor(0.22, 0.22, 0.26)
		G.rectangle("fill", sx, ry + 9, sw, 4, 2, 2)
		local tint = ({ { 0.85, 0.30, 0.30 }, { 0.35, 0.80, 0.40 }, { 0.35, 0.50, 0.90 }, { 0.80, 0.80, 0.80 } })[#c.ch == 1 and 4 or i]
		G.setColor(tint)
		G.rectangle("fill", sx, ry + 9, sw * v / 255, 4, 2, 2)
		G.setColor(0.95, 0.95, 0.95)
		G.circle("fill", sx + sw * v / 255, ry + 11, 6)
		G.setColor(0.80, 0.80, 0.84)
		G.printf(tostring(v), sx + sw + 8, ry + 4, 40, "right")
	end
	local by = y + PICK.pad + #c.ch * PICK.row + 6
	local mx, my = love.mouse.getPosition()
	local hover = mx >= x and mx < x + picker.w and my >= by and my < by + 22
	G.setColor(hover and { 0.30, 0.30, 0.34 } or { 0.20, 0.20, 0.23 })
	G.rectangle("fill", x + PICK.pad, by, picker.w - 2 * PICK.pad, 22, 4, 4)
	G.setColor(0.92, 0.92, 0.92)
	G.printf("Как в игре (по умолчанию)", x + PICK.pad, by + 5, picker.w - 2 * PICK.pad, "center")
	G.setFont(font)
end

-- Hint near the cursor: the name of the item or what the hovered control does
local function draw_hint()
	local text
	local b = button_at(E.MOUSE.x, E.MOUSE.y)
	if b and b.hint then
		text = b.hint
	else
		for _, cc in pairs(gui.CC) do
			if cc.hold.idx and cc.hold.ico.shown then return end
			local o = cc.hover.idx and cc:GetObj(cc.hover.idx)
			if o then
				local n = stack_count(cc.cell[cc.hover.idx])
				text = E.SECTIONS[o:section()].name .. (n > 1 and (" x" .. n) or "")
			end
		end
	end
	if not text then return end
	G.setFont(font_small)
	local w = math.min(260, font_small:getWidth(text)) + 14
	local _, lines = font_small:getWrap(text, w - 14)
	local h = #lines * font_small:getHeight() + 10
	local x = math.min(E.MOUSE.x + 14, 1400 - w - 4)
	local y = E.MOUSE.y - h - 6
	if y < 2 then y = E.MOUSE.y + 20 end
	G.setColor(0.05, 0.05, 0.045, 0.96)
	G.rectangle("fill", x, y, w, h)
	G.setColor(C_FRAME)
	G.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1)
	G.setColor(C_TEXT)
	G.printf(text, x + 7, y + 5, w - 14, "left")
	G.setFont(font)
end

local function hover_info()
	local bag = gui.CC.actor_bag
	local s = ""
	if bag:IsCursorOverWindow() then
		local r = math.floor((E.MOUSE.y - bag.oy + bag.scroll_y) / (GS + GL)) + 1
		local c = math.floor((E.MOUSE.x - bag.ox) / (GS * E.RATIO + GL)) + 1
		s = string.format("Клетка под курсором: ряд %d, столбец %d", r, c)
	end
	for _, cc in pairs(gui.CC) do
		local o = cc.hover.idx and cc:GetObj(cc.hover.idx)
		if o then
			local ci = cc.cell[cc.hover.idx]
			s = s .. "   |   " .. E.obj_name(o)
			if ci.area then s = s .. string.format(" @ %d,%d (%dx%d)", ci.area.y, ci.area.x, ci.area.w, ci.area.h) end
		end
	end
	return s
end

local function draw_log()
	local ly, lh = LOG_Y, 900 - LOG_Y - 6
	G.setColor(0.10, 0.10, 0.11)
	G.rectangle("fill", 20, ly, 1360, lh)
	G.setColor(0.85, 0.85, 0.6)
	G.print(status_msg, 28, ly + 6)
	G.setColor(0.75, 0.85, 0.95)
	G.print(hover_info(), 28, ly + 24)
	G.setColor(0.95, 0.75, 0.5)
	G.printf(string.format(
		"За кадр: вызовов движка %d, из них перетаскивание и подсветка %d (пик за секунду %d), новых vector2 %d",
		stats.calls, stats.drag, stats.peak, stats.allocs), 700, ly + 6, 670, "right")
	G.setFont(font_small)
	G.setColor(0.55, 0.55, 0.58)
	G.printf(HELP, 900, ly + 48, 470, "left")
	local lines = math.floor((lh - 48) / 15)
	for i = 1, lines do
		local s = logview[#logview - lines + i]
		if s then
			if s:sub(1, 1) == "!" then G.setColor(1, 0.45, 0.45)
			elseif s:sub(1, 1) == ">" then G.setColor(0.7, 0.9, 0.7)
			else G.setColor(0.7, 0.7, 0.75) end
			G.print(s, 28, ly + 44 + (i - 1) * 15)
		end
	end
	G.setFont(font)
end

function love.draw()
	G.clear(0.07, 0.07, 0.08)

	-- the game screen: the world, darkened as behind an open inventory, and the windows
	G.setColor(1, 1, 1)
	G.draw(scene, 0, GAME_Y)
	G.setColor(0, 0, 0, 0.45)
	G.rectangle("fill", 0, GAME_Y, 1400, GAME_H)

	draw_side_panel(P_LEFT, "Тайник", "", { 0.36, 0.36, 0.26 }, gui.CC.npc_bag, nil, true)
	draw_grid_container(gui.CC.npc_bag)
	draw_center_panel()
	draw_side_panel(P_RIGHT, "Сталкер", "Одиночка", { 0.30, 0.50, 0.30 }, gui.CC.actor_bag, P_RIGHT.x + 180)
	draw_grid_container(gui.CC.actor_bag)

	draw_groups()
	for _, b in ipairs(buttons) do draw_button(b) end
	draw_log()

	draw_ghost()
	draw_picker()
	draw_hint()
end
