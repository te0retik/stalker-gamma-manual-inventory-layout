package.path = "tests/?.lua;tests/lib/?.lua;" .. package.path
local F = require("fixture")

describe("colours from the settings", function()
	local f, I, E, bag
	before_each(function()
		f = F.new()
		I, E, bag = f.I, f.E, f.bag
		E.new_obj("ak74")
		bag:Reinit(f.gui:ParseRuck()) -- AK at 1,1 (5x2)
	end)

	local function argb(c)
		return { c.a, c.r, c.g, c.b }
	end

	it("defaults", function()
		local free, block, dim, shadow = I.colors()
		assert.are.same({ 30, 100, 255, 150 }, argb(free))
		assert.are.same({ 40, 255, 50, 50 }, argb(block))
		assert.are.same({ 70, 255, 255, 255 }, argb(dim))
		assert.are.same({ 70, 20, 20, 20 }, argb(shadow))
	end)

	it("an option change rebuilds the colours", function()
		f.set("free_r", 10)
		f.set("free_a", 200)
		f.set("block_b", 255)
		local free, block = I.colors()
		assert.are.same({ 200, 10, 255, 150 }, argb(free))
		assert.are.same({ 40, 255, 50, 255 }, argb(block))
	end)

	it("values are rounded and kept inside 0..255", function()
		f.set("free_r", -5)
		f.set("free_g", 999)
		f.set("free_b", 12.6)
		f.set("free_a", "oops")
		assert.are.same({ 30, 0, 255, 13 }, argb((I.colors())))
	end)

	it("the preview uses them, and a shown overlay is recoloured", function()
		I.show_preview(bag, bag, 2, 5, 2, 1) -- 2,5 is the AK (red), 2,6 is free (green)
		local ov = I.state(bag).ov
		assert.are.same({ 40, 255, 50, 50 }, argb(ov[1].color))
		assert.are.same({ 30, 100, 255, 150 }, argb(ov[2].color))

		f.set("block_g", 200)
		f.set("free_a", 60)
		I.show_preview(bag, bag, 2, 5, 2, 1)
		assert.are.same({ 40, 255, 200, 50 }, argb(ov[1].color))
		assert.are.same({ 60, 100, 255, 150 }, argb(ov[2].color))
	end)

	describe("dimmed items", function()
		local function fake_cell()
			local function part()
				return { SetTextureColor = function(self, c) self.color = c end }
			end
			return {
				ico = part(), ico_scope = part(), shadow = part(), layer = { part(), part() },
				Colorize = function(self, id) self.color_id = id end,
			}
		end

		it("default opacity: just the game's own hide colour", function()
			local ci = fake_cell()
			I.dim_cell(ci)
			assert.are.equal("hide", ci.color_id)
			assert.is_nil(ci.ico.color)
			assert.is_nil(ci.shadow.color)
		end)

		it("custom opacity is applied to the icon, its layers and the shadow", function()
			f.set("dim_alpha", 150)
			local ci = fake_cell()
			I.dim_cell(ci)
			assert.are.equal("hide", ci.color_id)
			assert.are.same({ 150, 255, 255, 255 }, argb(ci.ico.color))
			assert.are.same({ 150, 255, 255, 255 }, argb(ci.ico_scope.color))
			assert.are.same({ 150, 255, 255, 255 }, argb(ci.layer[2].color))
			assert.are.same({ 150, 20, 20, 20 }, argb(ci.shadow.color))
		end)
	end)
end)
