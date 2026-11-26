package.path = "tests/?.lua;tests/lib/?.lua;" .. package.path
local F = require("fixture")

local function read(path)
	local fh = assert(io.open(path, "rb"))
	local s = fh:read("*a")
	fh:close()
	return s
end

local function ids(xml)
	local t = {}
	for id in xml:gmatch('<string id="([^"]+)">') do t[id] = true end
	return t
end

local function count(s, pat)
	local n = 0
	for _ in s:gmatch(pat) do n = n + 1 end
	return n
end

describe("string tables and MCM", function()
	local eng = read("gamedata/configs/text/eng/ui_st_manual_inv_layout.xml")
	local rus = read("gamedata/configs/text/rus/ui_st_manual_inv_layout.xml")
	local f = F.new()
	local mcm = f.env.on_mcm_load()

	local options = {}
	for _, o in ipairs(mcm.gr) do
		if o.type == "check" or o.type == "track" then options[#options + 1] = o.id end
	end

	it("MCM options match the settings of the script", function()
		local from_cfg = {}
		for k in pairs(f.I.cfg) do from_cfg[#from_cfg + 1] = k end
		table.sort(from_cfg)
		local from_mcm = { unpack(options) }
		table.sort(from_mcm)
		assert.are.same(from_cfg, from_mcm)
	end)

	it("MCM defaults match the script defaults", function()
		for _, o in ipairs(mcm.gr) do
			if o.type == "check" or o.type == "track" then
				assert.are.equal(f.I.cfg[o.id], o.def, o.id)
			end
		end
	end)

	for _, lang in ipairs({ { "eng", eng }, { "rus", rus } }) do
		local name, xml = lang[1], lang[2]
		local have = ids(xml)

		it(name .. ": every MCM option has a label and a description", function()
			for _, id in ipairs(options) do
				assert.is_true(have["ui_mcm_manual_inv_layout_" .. id] == true, name .. " label " .. id)
				assert.is_true(have["ui_mcm_manual_inv_layout_" .. id .. "_desc"] == true, name .. " desc " .. id)
			end
		end)

		it(name .. ": menu, title and context option strings exist", function()
			assert.is_true(have["ui_mcm_menu_manual_inv_layout"] == true)
			assert.is_true(have["ui_mcm_title_manual_inv_layout"] == true)
			assert.is_true(have["st_mil_reset_layout"] == true)
		end)

		it(name .. ": tags are balanced", function()
			assert.are.equal(count(xml, "<string "), count(xml, "</string>"))
			assert.are.equal(count(xml, "<text>"), count(xml, "</text>"))
			assert.are.equal(1, count(xml, "<string_table>"))
			assert.are.equal(1, count(xml, "</string_table>"))
		end)

		it(name .. ": declares windows-1251", function()
			assert.truthy(xml:find('encoding="windows-1251"', 1, true))
		end)
	end

	it("both languages have the same strings", function()
		assert.are.same(ids(eng), ids(rus))
	end)

	it("the Russian file is cp1251, not UTF-8", function()
		assert.falsy(rus:find("[\208\209][\128-\191]"), "UTF-8 Cyrillic found")
		assert.truthy(rus:find("[\192-\255]"), "no cp1251 Cyrillic found")
	end)

	it("the script only uses strings that exist", function()
		local script = read(F.SCRIPT)
		local have = ids(eng)
		for id in script:gmatch('"(st_mil_[%w_]+)"') do
			assert.is_true(have[id] == true, id)
		end
		for id in script:gmatch('"(ui_mcm_[%w_]+)"') do
			assert.is_true(have[id] == true, id)
		end
	end)
end)
