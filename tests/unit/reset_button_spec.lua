package.path = "tests/?.lua;tests/lib/?.lua;" .. package.path
local F = require("fixture")

describe("reset button next to the sorting tabs", function()
	local f, E, I
	before_each(function()
		f = F.new()
		E, I = f.E, f.I
	end)

	local function open()
		f.bag:Reinit(f.gui:ParseRuck())
		return f.gui.mil_reset_btn
	end

	it("is created on the first Reinit, right of the last tab", function()
		assert.is_nil(f.gui.mil_reset_btn)
		local btn = open()
		assert.truthy(btn)
		assert.are.equal("reset_btn", btn.path)
		assert.are.equal(f.gui.equ_dialog, btn.parent)
		-- sorter (20, 735) + 10 tabs * 23
		assert.are.equal(250, btn.x)
		assert.are.equal(735, btn.y)
		assert.is_true(btn.x + btn.w <= f.gui.equ_dialog.w)
		assert.is_true(btn.shown)
	end)

	it("is created only once", function()
		local btn = open()
		local n = #E.XML_FILES
		assert.are.equal(btn, open())
		assert.are.equal(n, #E.XML_FILES)
	end)

	it("a click lays the bag out like the game does and forgets the layout", function()
		local p = E.new_obj("pm")
		open()
		I.move_cell(f.bag, f.cell_of(f.bag, p:id()), 9, 9)
		assert.are.equal("9,9", f.pos(f.bag, p:id()))
		assert.is_true(f.gui:Click("mil_reset"))
		assert.are.equal("1,1", f.pos(f.bag, p:id()))
		assert.are.same({ 1, 1, "pm" }, I.get_layout().actor_bag[p:id()])
	end)

	it("keeps the active sorting tab", function()
		E.new_obj("pm")
		open()
		f.gui:On_Sort(2)
		f.gui:Click("mil_reset")
		assert.is_true(f.gui.sort_btn[2].checked)
		assert.are.equal("weapon", f.gui.tab)
	end)

	it("in the trade window the current tab is applied again", function()
		open()
		f.gui.mode = "trade"
		local n = 0
		f.gui.On_Sort = function(_, i) n = n * 10 + i end
		f.gui.sort_btn[1].checked, f.gui.sort_btn[3].checked = false, true
		f.gui:Click("mil_reset")
		assert.are.equal(3, n)
	end)

	it("is hidden by the option and when the mod is off", function()
		local btn = open()
		f.set("reset_button", false)
		open()
		assert.is_false(btn.shown)
		assert.is_false(f.gui:Click("mil_reset"))
		f.set("reset_button", true)
		f.set("enabled", false)
		open()
		assert.is_false(btn.shown)
		f.set("enabled", true)
		open()
		assert.is_true(btn.shown)
	end)

	it("a window without sorting tabs gets no button and no error", function()
		f.gui.sort_btn = nil
		assert.is_false(open())
		for _, l in ipairs(E.LOG) do assert.falsy(l:find("! [MIL]", 1, true), l) end
	end)

	it("the ui xml defines the button and its strings exist", function()
		local fh = assert(io.open("gamedata/configs/ui/ui_manual_inv_layout.xml", "rb"))
		local xml = fh:read("*a")
		fh:close()
		assert.truthy(xml:find("<reset_btn ", 1, true))
		local eng = assert(io.open("gamedata/configs/text/eng/ui_st_manual_inv_layout.xml", "rb")):read("*a")
		for id in xml:gmatch("(st_mil_[%w_]+)") do
			assert.truthy(eng:find('<string id="' .. id .. '">', 1, true), id)
		end
	end)

	it("the button is an icon like the sorting tabs: its texture states and file exist", function()
		local function read(path)
			local fh = assert(io.open(path, "rb"), path)
			local d = fh:read("*a")
			fh:close()
			return d
		end
		local xml = read("gamedata/configs/ui/ui_manual_inv_layout.xml")
		local tex = assert(xml:match("<texture>([%w_]+)</texture>"), "the button has no texture")
		assert.falsy(xml:find("<text[%s>]"), "the button must not have a caption")

		local descr = read("gamedata/configs/ui/textures_descr/ui_manual_inv_layout.xml")
		local file = assert(descr:match('<file name="ui\\([%w_]+)">'))
		local dds = read("gamedata/textures/ui/" .. file .. ".dds")
		assert.are.equal("DDS ", dds:sub(1, 4))
		local function u32(off)
			local a, b, c, d = dds:byte(off + 1, off + 4)
			return a + b * 256 + c * 65536 + d * 16777216
		end
		local h, w = u32(12), u32(16)
		assert.are.equal(128 + w * h * 4, #dds) -- uncompressed 32-bit, no mipmaps

		-- same cell as the sorting tab buttons of the game, all three states inside the texture
		for _, st in ipairs({ "e", "t", "h" }) do
			local x, y, cw, ch = descr:match('id="' .. tex .. "_" .. st .. '"%s+x="(%d+)"%s+y="(%d+)"%s+width="(%d+)"%s+height="(%d+)"')
			assert.truthy(x, "state " .. st)
			assert.are.equal(72, tonumber(cw))
			assert.are.equal(58, tonumber(ch))
			assert.is_true(x + cw <= w and y + ch <= h)
		end
	end)
end)
