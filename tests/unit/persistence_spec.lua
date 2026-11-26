package.path = "tests/?.lua;tests/lib/?.lua;" .. package.path
local F = require("fixture")

describe("saved positions", function()
	local f, I, E
	before_each(function()
		f = F.new()
		I, E = f.I, f.E
	end)

	describe("get_saved", function()
		it("returns a valid entry", function()
			I.set_layout({ actor_bag = { [5] = { 3, 4, "pm" } } })
			assert.are.same({ 3, 4 }, { I.get_saved("actor_bag", 5, "pm") })
		end)
		it("drops an entry of another section", function()
			I.set_layout({ actor_bag = { [5] = { 3, 4, "pm" } } })
			assert.is_nil(I.get_saved("actor_bag", 5, "ak74"))
			assert.is_nil(I.get_layout().actor_bag[5])
		end)
		it("drops garbage rows", function()
			I.set_layout({ actor_bag = { [5] = { 0, 4, "pm" }, [6] = { 5000, 1, "pm" } } })
			assert.is_nil(I.get_saved("actor_bag", 5, "pm"))
			assert.is_nil(I.get_saved("actor_bag", 6, "pm"))
		end)
		it("knows nothing about unknown bags", function()
			assert.is_nil(I.get_saved("npc_bag", 1, "pm"))
		end)
	end)

	describe("save_state", function()
		it("keeps items the actor carries (backpack and slots) and drops the rest", function()
			local a = E.new_obj("ak74")
			local p = E.new_obj("pm")
			local m = E.new_obj("medkit")
			local s = E.new_obj("scope")
			E.put(p, "slot", 1)
			E.put(m, "ground")
			E.put(s, "stash")
			I.set_layout({ actor_bag = {
				[a:id()] = { 1, 1, "ak74" },
				[p:id()] = { 3, 1, "pm" },
				[m:id()] = { 4, 1, "medkit" },
				[s:id()] = { 5, 1, "scope" },
				[a:id() + 100] = { 6, 1, "ak74" }, -- object does not exist
			} })
			local data = {}
			I.save_state(data)
			assert.are.same({ v = 1, bags = { actor_bag = {
				[a:id()] = { 1, 1, "ak74" },
				[p:id()] = { 3, 1, "pm" },
			} } }, data.manual_inv_layout)
		end)

		it("drops entries whose id now belongs to another section", function()
			local a = E.new_obj("ak74")
			I.set_layout({ actor_bag = { [a:id()] = { 1, 1, "pm" } } })
			local data = {}
			I.save_state(data)
			assert.are.same({}, data.manual_inv_layout.bags)
		end)

		it("does not write empty bags", function()
			I.set_layout({ actor_bag = {}, actor_trade_bag = {} })
			local data = {}
			I.save_state(data)
			assert.are.same({}, data.manual_inv_layout.bags)
		end)
	end)

	describe("load_state", function()
		it("restores the layout and clears drop targets", function()
			I.get_pending()[1] = { bag = "actor_bag", r = 1, c = 1, t = 0 }
			I.load_state({ manual_inv_layout = { v = 1, bags = { actor_bag = { [7] = { 2, 2, "pm" } } } } })
			assert.are.same({ actor_bag = { [7] = { 2, 2, "pm" } } }, I.get_layout())
			assert.is_nil(next(I.get_pending()))
		end)
		it("starts empty on a save without the mod", function()
			I.set_layout({ actor_bag = { [1] = { 1, 1, "pm" } } })
			I.load_state({})
			assert.are.same({}, I.get_layout())
		end)
	end)

	describe("first open and reset", function()
		it("the first open uses the normal sorter and remembers the result", function()
			local a, p = E.new_obj("ak74"), E.new_obj("pm")
			f.bag:Reinit(f.gui:ParseRuck())
			local l = I.get_layout().actor_bag
			assert.are.same({ 1, 1, "ak74" }, l[a:id()])
			assert.is_not_nil(l[p:id()])
		end)
		it("with the game's sorting by kind the first layout keeps every kind on its own rows", function()
			f.bag.sort_method = "kind"
			local m1, a1 = E.new_obj("medkit"), E.new_obj("ammo_545")
			local pm, ak = E.new_obj("pm"), E.new_obj("ak74")
			f.bag:Reinit(f.gui:ParseRuck())
			-- weapons first (wider first), then ammo from a new row, then medicine from a new row
			assert.are.equal("1,1", f.pos(f.bag, ak:id()))
			assert.are.equal("1,6", f.pos(f.bag, pm:id()))
			assert.are.equal("3,1", f.pos(f.bag, a1:id()))
			assert.are.equal("4,1", f.pos(f.bag, m1:id()))
			-- and that is what the mod remembers
			local l = I.get_layout().actor_bag
			assert.are.same({ 3, 1, "ammo_545" }, l[a1:id()])
			assert.are.same({ 4, 1, "medkit" }, l[m1:id()])
			-- a later Reinit uses the saved places, not the sorter
			I.move_cell(f.bag, f.cell_of(f.bag, m1:id()), 1, 9)
			f.bag:Reinit(f.gui:ParseRuck())
			assert.are.equal("1,9", f.pos(f.bag, m1:id()))
			-- the reset sorts by kind again
			f.env.reset_layout()
			assert.are.equal("4,1", f.pos(f.bag, m1:id()))
		end)
		it("reset_layout forgets both bags and lays the bag out again", function()
			local p = E.new_obj("pm")
			f.bag:Reinit(f.gui:ParseRuck())
			I.move_cell(f.bag, f.cell_of(f.bag, p:id()), 9, 9)
			I.get_layout().actor_trade_bag = { [p:id()] = { 2, 2, "pm" } }
			f.env.reset_layout()
			assert.are.equal("1,1", f.pos(f.bag, p:id()))
			assert.is_nil(I.get_layout().actor_trade_bag)
		end)
	end)
end)
