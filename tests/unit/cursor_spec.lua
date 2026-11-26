package.path = "tests/?.lua;tests/lib/?.lua;" .. package.path
local F = require("fixture")

describe("cursor -> cell", function()
	local f, I, E, bag
	before_each(function()
		f = F.new()
		I, E, bag = f.I, f.E, f.bag
	end)

	it("pitch is the cell size plus the grid line", function()
		local cw, rh = I.pitch(bag)
		assert.are.equal(41 * 0.75 + 2, cw)
		assert.are.equal(43, rh)
	end)

	describe("probe scan", function()
		it("finds the cell under the cursor", function()
			f.mouse_on_cell(bag, 3, 4)
			assert.are.same({ 3, 4 }, { I.cursor_cell_scan(bag) })
		end)
		it("treats the right margin as the last column", function()
			f.mouse_on_cell(bag, 2, 10, 40)
			assert.are.same({ 2, 10 }, { I.cursor_cell_scan(bag) })
		end)
		it("returns nothing below the visible rows", function()
			bag.vh = 200
			f.mouse_on_cell(bag, 30, 1)
			assert.is_nil(I.cursor_cell_scan(bag))
		end)
	end)

	describe("fast path", function()
		it("calibrates once and then computes cells arithmetically", function()
			f.mouse_on_cell(bag, 5, 6)
			assert.are.same({ 5, 6 }, { I.cursor_cell_fast(bag) })
			assert.truthy(I.state(bag).origin)
			E.reset_counters()
			f.mouse_on_cell(bag, 9, 2)
			assert.are.same({ 9, 2 }, { I.cursor_cell_fast(bag) })
			assert.is_true(E.CALLS <= 3, "O(1) engine calls, got " .. E.CALLS)
		end)

		it("follows the scroll", function()
			f.mouse_on_cell(bag, 2, 2)
			I.cursor_cell_fast(bag)
			bag.scroll_y = 3 * 43
			f.mouse_on_cell(bag, 8, 3)
			assert.are.same({ 8, 3 }, { I.cursor_cell_fast(bag) })
		end)

		it("works with another screen ratio", function()
			f = F.new({ ratio = 1.0 })
			f.mouse_on_cell(f.bag, 4, 7)
			assert.are.same({ 4, 7 }, { f.I.cursor_cell_fast(f.bag) })
			f.mouse_on_cell(f.bag, 1, 1)
			assert.are.same({ 1, 1 }, { f.I.cursor_cell_fast(f.bag) })
		end)

		it("clamps the column to the bag", function()
			f.mouse_on_cell(bag, 2, 2)
			I.cursor_cell_fast(bag)
			f.mouse_on_cell(bag, 2, 14)
			assert.are.same({ 2, 10 }, { I.cursor_cell_fast(bag) })
		end)

		it("is unavailable after a mismatch", function()
			I.state(bag).fast_bad = true
			f.mouse_on_cell(bag, 2, 2)
			assert.is_false(I.cursor_cell_fast(bag))
		end)

		it("reports a failed calibration", function()
			local probe = (function()
				f.mouse_on_cell(bag, 1, 1)
				I.cursor_cell_scan(bag) -- creates the probe
				return I.state(bag).probe
			end)()
			probe.IsCursorOverWindow = function() return false end
			assert.is_false(I.cursor_cell_fast(bag))
			assert.is_false(I.state(bag).origin)
		end)

		it("reset_calibration forgets the bag origin", function()
			f.mouse_on_cell(bag, 2, 2)
			I.cursor_cell_fast(bag)
			I.reset_calibration(f.gui)
			assert.is_nil(I.state(bag).origin)
		end)
	end)

	describe("cursor_cell_exact", function()
		it("agrees with the fast path normally", function()
			f.mouse_on_cell(bag, 2, 2)
			I.cursor_cell_fast(bag)
			f.mouse_on_cell(bag, 7, 9)
			assert.are.same({ 7, 9 }, { I.cursor_cell_exact(bag) })
			assert.falsy(I.state(bag).fast_bad)
		end)

		it("uses the scan and disables the fast path on a mismatch", function()
			E.CURSOR_SCALE = 1.5
			f.mouse_on_cell(bag, 2, 2)
			I.cursor_cell_fast(bag)
			f.mouse_on_cell(bag, 12, 8)
			assert.are.same({ 12, 8 }, { I.cursor_cell_exact(bag) })
			assert.is_true(I.state(bag).fast_bad)
			local logged = false
			for _, l in ipairs(E.LOG) do if l:find("mismatch", 1, true) then logged = true end end
			assert.is_true(logged)
		end)
	end)

	describe("hovered cell", function()
		local function add_two()
			local a, b = E.new_obj("ak74"), E.new_obj("pm")
			bag:Reinit(f.gui:ParseRuck())
			return bag.indx_id[a:id()], bag.indx_id[b:id()]
		end

		it("finds another item under the cursor", function()
			local ia, ib = add_two()
			local ci = bag.cell[ib]
			E.MOUSE.x, E.MOUSE.y = ci.cell.x + 2, ci.cell.y + 2
			assert.is_true(I.cursor_over_other_cell(bag, ia))
			assert.is_false(I.cursor_over_other_cell(bag, ib))
		end)
	end)
end)
