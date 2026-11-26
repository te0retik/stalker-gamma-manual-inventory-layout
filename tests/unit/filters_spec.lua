package.path = "tests/?.lua;tests/lib/?.lua;" .. package.path
local F = require("fixture")

describe("which containers are managed", function()
	local f, I, E
	before_each(function()
		f = F.new()
		I, E = f.I, f.E
	end)

	it("the player's backpack of the inventory UI", function()
		assert.is_true(I.is_actor_bag(f.bag))
		assert.is_true(I.is_managed(f.bag))
	end)
	it("not other containers", function()
		assert.is_false(I.is_actor_bag(f.npc))
		local equ = E.Container.new("actor_bag", f.gui, { manual = true })
		assert.is_false(I.is_actor_bag(equ), "manual containers are not bags")
	end)
	it("not containers of another UI", function()
		local other = E.Container.new("actor_bag", { CC = {} }, {})
		assert.is_false(I.is_actor_bag(other))
	end)
	it("trade bag follows its option", function()
		local tb = E.Container.new("actor_trade_bag", f.gui, {})
		assert.is_true(I.is_managed(tb))
		f.set("trade_bag", false)
		assert.is_false(I.is_managed(tb))
		assert.is_true(I.is_actor_bag(tb), "still a bag for dimming")
	end)
	it("master switch", function()
		f.set("enabled", false)
		assert.is_false(I.is_managed(f.bag))
	end)
end)

describe("sorting tab filter", function()
	local f, I, E, gui
	before_each(function()
		f = F.new()
		I, E, gui = f.I, f.E, f.gui
	end)

	it("no filter on the 'all' tab", function()
		gui.possible_kind = { s_all = true }
		assert.is_nil(I.filter_kinds(gui))
	end)
	it("kinds of the selected tab", function()
		gui.possible_kind = { med = true }
		assert.are.same({ med = true }, I.filter_kinds(gui))
	end)
	it("dims items that do not match", function()
		gui.possible_kind = { med = true }
		assert.is_false(I.is_dimmed(gui, "medkit"))
		assert.is_true(I.is_dimmed(gui, "ak74"))
	end)
	it("does not dim when the option is off", function()
		f.set("filter_dim", false)
		gui.possible_kind = { med = true }
		assert.is_false(I.is_dimmed(gui, "ak74"))
	end)
	it("temporary 'at the top' view only with a filter and the option", function()
		gui.possible_kind = { med = true }
		assert.is_false(I.is_temp_view(f.bag))
		f.set("filter_top", true)
		assert.is_true(I.is_temp_view(f.bag))
		gui.possible_kind = { s_all = true }
		assert.is_false(I.is_temp_view(f.bag))
	end)

	it("the backpack list ignores the tab when dimming", function()
		E.new_obj("ak74")
		E.new_obj("medkit")
		gui.possible_kind = { med = true }
		assert.are.equal(2, #gui:ParseInventory(E.ACTOR))
		f.set("filter_dim", false)
		assert.are.equal(1, #gui:ParseInventory(E.ACTOR))
	end)

	it("dimmed cells are drawn semi-transparent", function()
		local ak, med = E.new_obj("ak74"), E.new_obj("medkit")
		gui:SetTab("med")
		assert.are.equal("hide", f.cell_of(f.bag, ak:id()).color_id)
		assert.are.equal("def", f.cell_of(f.bag, med:id()).color_id)
		gui:SetTab("all")
		assert.are.equal("def", f.cell_of(f.bag, ak:id()).color_id)
	end)

	it("'put all' moves only the selected items", function()
		E.new_obj("ak74")
		local med = E.new_obj("medkit")
		gui:SetTab("med")
		gui:LMode_PutAll()
		assert.is_not_nil(E.STASH[med:id()])
		local left = 0
		for _ in pairs(E.RUCK) do left = left + 1 end
		assert.are.equal(1, left)
	end)

	it("the move veto applies only during 'put all'", function()
		local ak = E.new_obj("ak74")
		gui.possible_kind = { med = true }
		local flags = { ret_value = true }
		I.on_item_before_move(flags, 0, ak, "loot", 1)
		assert.is_true(flags.ret_value)
	end)
end)
