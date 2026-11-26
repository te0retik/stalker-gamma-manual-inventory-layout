--[[
	Unit tests. Run from the repository root:

		luajit tests/run_unit.lua                      -- all specs
		luajit tests/run_unit.lua tests/unit/grid_spec.lua
		TEST_FILTER="move_cell" luajit tests/run_unit.lua
--]]

package.path = "tests/?.lua;tests/lib/?.lua;" .. package.path

local runner = require("runner")
runner.install()

local files = { ... }
if #files == 0 then
	files = {
		"tests/unit/grid_spec.lua",
		"tests/unit/reservations_spec.lua",
		"tests/unit/placement_spec.lua",
		"tests/unit/cursor_spec.lua",
		"tests/unit/move_preview_spec.lua",
		"tests/unit/filters_spec.lua",
		"tests/unit/colors_spec.lua",
		"tests/unit/reset_button_spec.lua",
		"tests/unit/persistence_spec.lua",
		"tests/unit/real_mods_spec.lua",
		"tests/unit/strings_spec.lua",
	}
end

for _, path in ipairs(files) do
	runner.run_file(path)
end

os.exit(runner.report() and 0 or 1)
