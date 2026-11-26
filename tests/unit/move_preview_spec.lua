package.path = "tests/?.lua;tests/lib/?.lua;" .. package.path
local F = require("fixture")

describe("moving cells", function()
	local f, I, E, bag
	local ak, pm, med1, med2
	before_each(function()
		f = F.new()
		I, E, bag = f.I, f.E, f.bag
		ak = E.new_obj("ak74")
		pm = E.new_obj("pm")
		med1 = E.new_obj("medkit")
		med2 = E.new_obj("medkit")
		bag:Reinit(f.gui:ParseRuck()) -- first open: sorted layout, remembered
	end)

	it("moves to a free spot and remembers it", function()
		local ci = f.cell_of(bag, pm:id())
		local old = ci.area
		assert.is_true(I.move_cell(bag, ci, 6, 3))
		assert.are.equal("6,3", f.pos(bag, pm:id()))
		assert.is_false(bag.grid[6][4], "new cells taken")
		assert.is_true(bag.grid[old.y][old.x], "old cells freed")
		assert.are.same({ 6, 3, "pm" }, I.get_layout().actor_bag[pm:id()])
	end)

	it("remembers the spot for every item of a stack", function()
		local ci = f.cell_of(bag, med1:id())
		assert.are.equal(ci, f.cell_of(bag, med2:id()))
		I.move_cell(bag, ci, 7, 7)
		local l = I.get_layout().actor_bag
		assert.are.same({ 7, 7, "medkit" }, l[med1:id()])
		assert.are.same({ 7, 7, "medkit" }, l[med2:id()])
	end)

	it("refuses a spot that overlaps another item and keeps the old one", function()
		local ci = f.cell_of(bag, pm:id())
		local before = f.pos(bag, pm:id())
		local a = f.cell_of(bag, ak:id()).area
		assert.is_false(I.move_cell(bag, ci, a.y + 1, a.x + 4))
		assert.are.equal(before, f.pos(bag, pm:id()))
		assert.is_false(bag.grid[ci.area.y][ci.area.x], "old room still taken")
	end)

	it("refuses a spot reserved for a hidden item", function()
		I.res_add(I.state(bag), 999, 8, 1, 2, 1)
		assert.is_false(I.move_cell(bag, f.cell_of(bag, pm:id()), 8, 1))
	end)

	it("does nothing when dropped on its own spot", function()
		local ci = f.cell_of(bag, ak:id())
		assert.is_false(I.move_cell(bag, ci, ci.area.y, ci.area.x))
	end)

	it("can shift into its own old cells", function()
		local ci = f.cell_of(bag, ak:id())
		I.move_cell(bag, ci, 10, 1)
		assert.is_true(I.move_cell(bag, ci, 10, 2))
		assert.are.equal("10,2", f.pos(bag, ak:id()))
	end)

	it("keeps a wide item inside the bag", function()
		I.move_cell(bag, f.cell_of(bag, ak:id()), 5, 9)
		assert.are.equal("5,6", f.pos(bag, ak:id()))
	end)

	it("updates row_end both ways", function()
		local ci = f.cell_of(bag, pm:id())
		I.move_cell(bag, ci, 20, 1)
		assert.are.equal(20, bag.row_end)
		I.move_cell(bag, ci, 3, 1)
		assert.is_true(bag.row_end < 20)
	end)

	it("positions the icon like the inventory does", function()
		local ci = f.cell_of(bag, pm:id())
		I.move_cell(bag, ci, 4, 3)
		local x = ((3 * 41) - 41) * 0.75 + 2 * 3
		local y = ((4 * 41) - 41) + 2 * 4
		assert.are.equal(x, ci.cell.x)
		assert.are.equal(y, ci.cell.y)
		assert.are.equal(x, ci.hl.x, "highlight follows")
	end)
end)

describe("drag preview", function()
	local f, I, E, bag
	before_each(function()
		f = F.new()
		I, E, bag = f.I, f.E, f.bag
		E.new_obj("ak74")
		bag:Reinit(f.gui:ParseRuck()) -- AK at 1,1 (5x2)
	end)

	local function counts()
		local g, r = 0, 0
		for i, o in ipairs(I.state(bag).ov or {}) do
			if o.shown then
				if I.state(bag).ovs[i].blocked then r = r + 1 else g = g + 1 end
			end
		end
		return g, r
	end

	it("free cells are green", function()
		I.show_preview(bag, bag, 5, 1, 2, 2)
		assert.are.same({ 4, 0 }, { counts() })
	end)

	it("cells of another item are red", function()
		I.show_preview(bag, bag, 2, 5, 2, 1) -- 2,5 is the AK, 2,6 is free
		assert.are.same({ 1, 1 }, { counts() })
	end)

	it("cells of the dragged item itself are green", function()
		local own = f.cell_of(bag, next(E.RUCK)).area
		I.show_preview(bag, bag, 1, 2, 5, 2, own) -- shift the AK one cell right
		assert.are.same({ 10, 0 }, { counts() })
		I.show_preview(bag, bag, 1, 2, 5, 2) -- same spot for another item: the AK blocks it
		assert.are.same({ 2, 8 }, { counts() })
	end)

	it("reserved cells are red", function()
		I.res_add(I.state(bag), 999, 6, 1, 1, 1)
		I.show_preview(bag, bag, 6, 1, 2, 1)
		assert.are.same({ 1, 1 }, { counts() })
	end)

	it("only sends changes to the engine", function()
		I.show_preview(bag, bag, 5, 1, 2, 2)
		E.reset_counters()
		I.show_preview(bag, bag, 6, 1, 2, 2)
		assert.are.equal(4, E.CALLS, "one SetWndPos per cell, nothing else")
	end)

	it("hides the unused part of the pool", function()
		I.show_preview(bag, bag, 5, 1, 3, 3)
		I.show_preview(bag, bag, 5, 1, 1, 1)
		assert.are.same({ 1, 0 }, { counts() })
		I.hide_preview()
		assert.are.same({ 0, 0 }, { counts() })
	end)

	-- Regression: the red cell used to flash for one frame and vanish, because the
	-- preview was hidden as soon as the inventory reported another item under the cursor
	for _, fast in ipairs({ true, false }) do
		it("stays red while the item is held over another one (fast_hit=" .. tostring(fast) .. ")", function()
			f.set("fast_hit", fast)
			local pm = E.new_obj("pm")
			bag:Reinit(f.gui:ParseRuck())
			local function frame()
				E.NOW = E.NOW + 16
				bag:Update()
			end
			local r, c = f.pos(bag, pm:id()):match("(%d+),(%d+)")
			f.mouse_on_cell(bag, tonumber(r), tonumber(c))
			frame()
			bag:OnMouse1(true)
			E.NOW = E.NOW + 200
			frame()
			f.mouse_on_cell(bag, 2, 3) -- inside the AK
			for i = 1, 5 do
				frame()
				local g, red = counts()
				assert.is_true(g == 0 and red > 0, "frame " .. i .. ": " .. g .. " green, " .. red .. " red")
			end
			f.mouse_on_cell(bag, 8, 3) -- free cell
			frame()
			local g, red = counts()
			assert.is_true(g > 0 and red == 0, "free spot: " .. g .. " green, " .. red .. " red")
		end)
	end
end)
