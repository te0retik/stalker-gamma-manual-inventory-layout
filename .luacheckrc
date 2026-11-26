-- luacheck configuration (https://github.com/lunarmodules/luacheck)
-- Run: make lint

std = "luajit"
max_line_length = 160
codes = true

-- Anomaly / G.A.M.M.A. script environment used by the mod
stds.anomaly = {
	read_globals = {
		-- engine / _g.script
		"printf", "time_global", "vector2", "sound_object", "GetARGB", "GetCursorPosition",
		"SYS_GetParam", "RegisterScriptCallback", "spairs", "db", "level",
		-- other scripts
		"utils_xml", "ui_mcm", "custom_functor_autoinject", "CScriptXmlInit", "ui_events",
		-- only referenced to force their load order
		"aaa_rax_icon_override_mcm", "zzz_rax_sortingplus_mcm", "zzz_ray_sortingplus_mcm",
		"utils_ui_patch_scrollFix",
	},
	globals = {
		-- classes the mod wraps
		"utils_ui", "ui_inventory",
		-- module functions the game calls (each .script is its own namespace)
		"on_game_start", "on_mcm_load", "reset_layout",
		-- test hook, only defined when the unit tests set MIL_UNIT_TEST
		"_internals",
	},
}

files["gamedata/scripts/*.script"] = { std = "luajit+anomaly" }

files["tests/**/*.lua"] = {
	-- busted-style API from tests/lib/runner.lua
	read_globals = { "describe", "it", "before_each", "after_each" },
	-- engine stand-ins installed by tests/mock_env.lua; specs may patch them
	globals = { "_G", "utils_xml" },
	allow_defined_top = true,
	-- the mock keeps the engine's method signatures
	unused_args = false,
}

files["tools/sandbox/*.lua"] = {
	globals = { "love" },
}
