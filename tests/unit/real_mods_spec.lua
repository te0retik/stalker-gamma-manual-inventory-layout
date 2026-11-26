package.path = "tests/?.lua;tests/lib/?.lua;" .. package.path
local F = require("fixture")

-- The mod on top of the real sorting code of Inventory Open Lag Reducer
-- (`make env-mods` downloads it into .game-res/scripts; without it these tests are skipped).
local DIR = ".game-res/scripts"

describe("with the real Inventory Open Lag Reducer scripts", function()
	if not F.E.real_mods_available(DIR) then
		it("skipped: run `make env-mods` to download the scripts", function() end)
		return
	end

	local ITEMS = { "medkit", "ammo_545", "pm", "ak74", "vodka", "helmet", "bandage", "toz34", "ammo_9x18", "scope" }
	local function fill(E)
		local ids = {}
		for i, sec in ipairs(ITEMS) do ids[i] = E.new_obj(sec):id() end
		return ids
	end
	local function positions(f, ids)
		local t = {}
		for i, id in ipairs(ids) do t[i] = ITEMS[i] .. "=" .. tostring(f.pos(f.bag, id)) end
		return table.concat(t, " ")
	end

	it("the mod's wrappers stay outermost and nothing is reported", function()
		local f = F.new({ real_mods = DIR, sort_method = "kind" })
		assert.is_not_nil(_G.zzz_ray_sortingplus_mcm)
		for _, l in ipairs(f.E.LOG) do assert.falsy(l:find("! [MIL]", 1, true), l) end
	end)

	it("the first layout is the one their sorter makes (same as the mock's sort by kind)", function()
		local f = F.new({ real_mods = DIR, sort_method = "kind" })
		local ids = fill(f.E)
		f.bag:Reinit(f.gui:ParseRuck())
		local real = positions(f, ids)
		-- every kind on its own rows: weapons from row 1, the widest first
		assert.are.equal("1,1", f.pos(f.bag, ids[8])) -- toz34, 6 wide
		-- during Reinit they put their FindFreeCell on the instance and then put the original back
		assert.are.equal(f.E.Container.FindFreeCell, f.bag.FindFreeCell)

		local g = F.new({ sort_method = "kind" })
		local ids2 = fill(g.E)
		g.bag:Reinit(g.gui:ParseRuck())
		assert.are.equal(positions(g, ids2), real)
	end)

	it("the layout is remembered and survives their Reinit", function()
		local f = F.new({ real_mods = DIR, sort_method = "kind" })
		local ids = fill(f.E)
		f.bag:Reinit(f.gui:ParseRuck())
		f.I.move_cell(f.bag, f.cell_of(f.bag, ids[1]), 12, 9)
		local before = positions(f, ids)
		f.bag:Reinit(f.gui:ParseRuck())
		assert.are.equal(before, positions(f, ids))
		assert.are.equal("12,9", f.pos(f.bag, ids[1]))
	end)

	it("a new item goes to the first free gap, not where their sorter would put it", function()
		local f = F.new({ real_mods = DIR, sort_method = "kind" })
		fill(f.E)
		f.bag:Reinit(f.gui:ParseRuck())
		local o = f.E.new_obj("detector")
		f.bag:AddItem(o)
		local r = tonumber(f.pos(f.bag, o:id()):match("^(%d+)"))
		assert.is_true(r <= f.bag.row_end)
		f.bag:Reinit(f.gui:ParseRuck())
		assert.are.equal(r, tonumber(f.pos(f.bag, o:id()):match("^(%d+)")))
	end)

	it("reset sorts with their code again, junk goes below everything", function()
		local f = F.new({ real_mods = DIR, sort_method = "kind" })
		local ids = fill(f.E)
		f.bag:Reinit(f.gui:ParseRuck())
		local first = positions(f, ids)
		f.I.move_cell(f.bag, f.cell_of(f.bag, ids[4]), 14, 1)
		f.env.reset_layout()
		assert.are.equal(first, positions(f, ids))

		f.E.JUNK.pm = "junk" -- what SortingPlus stores for an item marked as junk
		f.env.reset_layout()
		local pm_row = tonumber(f.pos(f.bag, ids[3]):match("^(%d+)"))
		for i, id in ipairs(ids) do
			if i ~= 3 then
				assert.is_true(tonumber(f.pos(f.bag, id):match("^(%d+)")) < pm_row, ITEMS[i])
			end
		end
	end)
end)
