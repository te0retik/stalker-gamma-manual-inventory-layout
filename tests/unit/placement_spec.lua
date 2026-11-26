package.path = "tests/?.lua;tests/lib/?.lua;" .. package.path
local F = require("fixture")

describe("placement of a new item", function()
	local f, I, E, bag
	before_each(function()
		f = F.new()
		I, E, bag = f.I, f.E, f.bag
	end)

	local function where(area)
		return area and (area.y .. "," .. area.x) or "none"
	end

	describe("item_wh", function()
		it("reads the icon size in cells", function()
			assert.are.same({ 5, 2 }, { I.item_wh("ak74") })
			assert.are.same({ 1, 1 }, { I.item_wh("medkit") })
		end)
		it("falls back to the section params when the axis is empty", function()
			local orig = utils_xml.get_item_axis
			utils_xml.get_item_axis = function() return { w = 0, h = 0 } end
			assert.are.same({ 3, 4 }, { I.item_wh("outfit") })
			utils_xml.get_item_axis = orig
		end)
		it("rounds float sizes", function()
			local orig = utils_xml.get_item_axis
			utils_xml.get_item_axis = function() return { w = 2.0000001, h = 0.9999999 } end
			assert.are.same({ 2, 1 }, { I.item_wh("scope") })
			utils_xml.get_item_axis = orig
		end)
	end)

	describe("place_item", function()
		it("uses the remembered spot", function()
			local o = E.new_obj("pm")
			I.set_layout({ actor_bag = { [o:id()] = { 4, 3, "pm" } } })
			assert.are.equal("4,3", where(I.place_item(bag, o, "pm")))
		end)

		it("falls back to the first free spot when the remembered one is taken", function()
			local o = E.new_obj("pm")
			I.set_layout({ actor_bag = { [o:id()] = { 1, 1, "pm" } } })
			f.block(bag, 1, 1, 1, 1)
			assert.are.equal("1,2", where(I.place_item(bag, o, "pm")))
		end)

		it("ignores a remembered spot of another section (reused id)", function()
			local o = E.new_obj("pm")
			I.set_layout({ actor_bag = { [o:id()] = { 7, 7, "medkit" } } })
			assert.are.equal("1,1", where(I.place_item(bag, o, "pm")))
			assert.is_nil(I.get_layout().actor_bag[o:id()])
		end)

		it("prefers a fresh drop target over the remembered spot", function()
			local o = E.new_obj("pm")
			I.set_layout({ actor_bag = { [o:id()] = { 4, 3, "pm" } } })
			I.get_pending()[o:id()] = { bag = "actor_bag", r = 9, c = 5, t = E.NOW }
			assert.are.equal("9,5", where(I.place_item(bag, o, "pm")))
			assert.is_nil(I.get_pending()[o:id()], "drop target is used once")
		end)

		it("ignores a stale drop target", function()
			local o = E.new_obj("pm")
			I.get_pending()[o:id()] = { bag = "actor_bag", r = 9, c = 5, t = E.NOW - 5000 }
			assert.are.equal("1,1", where(I.place_item(bag, o, "pm")))
		end)

		it("ignores a drop target of another bag", function()
			local o = E.new_obj("pm")
			I.get_pending()[o:id()] = { bag = "actor_trade_bag", r = 9, c = 5, t = E.NOW }
			assert.are.equal("1,1", where(I.place_item(bag, o, "pm")))
			assert.is_nil(I.get_pending()[o:id()])
		end)

		it("clamps a drop target to the bag width", function()
			local o = E.new_obj("ak74")
			I.get_pending()[o:id()] = { bag = "actor_bag", r = 2, c = 9, t = E.NOW }
			assert.are.equal("2,6", where(I.place_item(bag, o, "ak74")))
		end)

		it("does not put a dropped item onto a reserved spot", function()
			local o = E.new_obj("pm")
			I.res_add(I.state(bag), 999, 3, 3, 2, 1)
			I.get_pending()[o:id()] = { bag = "actor_bag", r = 3, c = 3, t = E.NOW }
			assert.are.equal("1,1", where(I.place_item(bag, o, "pm")))
		end)

		it("skips spots reserved for other items", function()
			local o = E.new_obj("pm")
			I.res_add(I.state(bag), 999, 1, 1, 3, 1)
			assert.are.equal("1,4", where(I.place_item(bag, o, "pm")))
		end)

		it("append mode puts new items below everything", function()
			f.set("append_new", true)
			f.block(bag, 1, 1, 1, 1)
			f.block(bag, 3, 5, 1, 1)
			I.res_add(I.state(bag), 999, 6, 1, 1, 1)
			local o = E.new_obj("medkit")
			assert.are.equal("7,1", where(I.place_item(bag, o, "medkit")))
		end)

		it("does not place an item wider than the bag", function()
			local o = E.new_obj("huge")
			assert.is_false(I.place_item(bag, o, "huge"))
		end)
	end)

	describe("place_below_top", function()
		it("places dimmed items under the selected ones", function()
			I.state(bag).top_end = 3
			local o = E.new_obj("helmet")
			assert.are.equal("4,1", where(I.place_below_top(bag, o, "helmet")))
		end)
		it("fills gaps below the selected ones", function()
			I.state(bag).top_end = 2
			f.block(bag, 3, 1, 4, 1)
			local o = E.new_obj("scope")
			assert.are.equal("3,5", where(I.place_below_top(bag, o, "scope")))
		end)
	end)
end)
