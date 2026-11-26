package.path = "tests/?.lua;tests/lib/?.lua;" .. package.path
local F = require("fixture")

describe("reservations", function()
	local f, I, st
	before_each(function()
		f = F.new()
		I = f.I
		st = I.state(f.bag)
	end)

	it("reserve, overlap, release", function()
		I.res_add(st, 1, 2, 3, 2, 2)
		assert.is_true(I.res_overlap(st, 3, 4, 1, 1))
		assert.is_false(I.res_overlap(st, 1, 1, 2, 1))
		assert.are.equal(3, st.res_max)
		I.res_remove(st, 1)
		assert.is_false(I.res_overlap(st, 3, 4, 1, 1))
	end)

	it("ignores a second reservation for the same item", function()
		I.res_add(st, 1, 1, 1, 1, 1)
		I.res_add(st, 1, 1, 1, 1, 1)
		I.res_remove(st, 1)
		assert.is_false(I.res_overlap(st, 1, 1, 1, 1))
	end)

	it("counts overlapping reservations (stacks share a spot)", function()
		I.res_add(st, 1, 1, 1, 2, 1)
		I.res_add(st, 2, 1, 1, 2, 1)
		I.res_remove(st, 1)
		assert.is_true(I.res_overlap(st, 1, 2, 1, 1))
		I.res_remove(st, 2)
		assert.is_false(I.res_overlap(st, 1, 2, 1, 1))
	end)

	it("removing an unknown item is a no-op", function()
		I.res_remove(st, 12345)
		assert.is_false(I.res_overlap(st, 1, 1, 10, 10))
	end)

	it("res_clear forgets everything", function()
		I.res_add(st, 1, 4, 4, 1, 1)
		I.res_clear(st)
		assert.is_false(I.res_overlap(st, 4, 4, 1, 1))
		assert.are.equal(0, st.res_max)
	end)

	describe("build_reservations", function()
		it("reserves saved spots of items in the backpack only", function()
			local E = f.E
			local a = E.new_obj("ak74", "ruck")
			local b = E.new_obj("pm", "stash")
			local c = E.new_obj("medkit", "ruck")
			I.set_layout({ actor_bag = {
				[a:id()] = { 3, 2, "ak74" },
				[b:id()] = { 6, 1, "pm" },       -- not in the backpack
				[c:id()] = { 8, 8, "bandage" },  -- id reused by another item
			} })
			I.build_reservations(f.bag, st)
			assert.is_true(I.res_overlap(st, 4, 6, 1, 1))  -- inside the AK (3,2 5x2)
			assert.is_false(I.res_overlap(st, 6, 1, 2, 1))
			assert.is_false(I.res_overlap(st, 8, 8, 1, 1))
		end)

		it("clamps saved columns to the bag width", function()
			local a = f.E.new_obj("ak74", "ruck")
			I.set_layout({ actor_bag = { [a:id()] = { 1, 9, "ak74" } } })
			I.build_reservations(f.bag, st)
			assert.is_true(I.res_overlap(st, 1, 6, 1, 1))
			assert.is_true(I.res_overlap(st, 2, 10, 1, 1))
		end)
	end)
end)
