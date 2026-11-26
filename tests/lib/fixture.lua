--[[
	Fresh copy of the mod on the mock inventory for every test.

		local F = require("fixture")
		local f = F.new({ settings = { append_new = true } })
		f.I            -- the script's local functions (_internals test hook)
		f.bag, f.npc   -- actor_bag (managed) and npc_bag containers
		f.set(opt, v)  -- change an MCM option
--]]

local E = require("mock_env")

local F = {}
F.SCRIPT = "gamedata/scripts/zzzz_manual_inv_layout_mcm.script"
F.E = E

function F.new(opts)
	opts = opts or {}

	E.clear_world()
	E.LOG, E.EVENTS = {}, {}
	E.NOW = 1000
	E.MOUSE.x, E.MOUSE.y = -10000, -10000
	E.CURSOR_SCALE = 1
	E.RATIO = opts.ratio or 0.75
	E.reset_counters()
	E.SETTINGS = {}
	for k, v in pairs(opts.settings or {}) do
		E.SETTINGS["manual_inv_layout/" .. k] = v
	end

	-- opts.real_mods: directory with the real Lag Reducer scripts (see mock_env.REAL_MODS_DIR)
	E.REAL_MODS_DIR = opts.real_mods
	E.SORT_METHOD = opts.sort_method
	E.FAVORITES, E.JUNK = {}, {}

	local gui = E.Inventory.new()
	E.install_globals(gui)
	_G.MIL_UNIT_TEST = true
	local env = assert(E.load_mod(F.SCRIPT))
	E.CALLBACKS.load_state({})
	E.CALLBACKS.actor_on_first_update()

	local bag = E.Container.new("actor_bag", gui, { ox = 0, oy = 0, cols = opts.cols or 10, vh = opts.vh or 2400 })
	local npc = E.Container.new("npc_bag", gui, { ox = 1000, oy = 0, cols = 10, vh = 600 })
	gui.CC = { actor_bag = bag, npc_bag = npc }

	local f = { E = E, env = env, I = env._internals, gui = gui, bag = bag, npc = npc }

	function f.set(name, value)
		E.SETTINGS["manual_inv_layout/" .. name] = value
		E.CALLBACKS.on_option_change()
	end

	-- Occupy a rectangle of the grid directly (no item behind it)
	function f.block(cc, r, c, w, h)
		f.I.ensure_rows(cc, r + h - 1)
		cc:TakeRoom(r, c, w, h)
	end

	-- Mouse in cell (r, c) of a container (screen coordinates)
	function f.mouse_on_cell(cc, r, c, dx, dy)
		local gs, gl = cc.grid_size, cc.grid_line
		E.MOUSE.x = cc.ox + ((c * gs) - gs) * E.RATIO + gl * c + (dx or 4)
		E.MOUSE.y = cc.oy + ((r * gs) - gs) + gl * r + (dy or 4) - cc.scroll_y
	end

	function f.pos(cc, id)
		local ci = cc.cell[cc.indx_id[id]]
		return ci and ci.area and ci:IsShown() and (ci.area.y .. "," .. ci.area.x) or nil
	end

	function f.cell_of(cc, id)
		return cc.cell[cc.indx_id[id]]
	end

	return f
end

return F
