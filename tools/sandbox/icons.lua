--[[
	Icons of the sandbox.

	Items: taken from the game's icon atlas (ui_icon_equipment.dds of G.A.M.M.A.)
	when it has been downloaded with `make env-icons` (.game-res/, not committed);
	otherwise silhouettes drawn with LÖVE primitives.
	Sorting tabs: the buttons of the game's inventory window atlas (ui_actor_menu.dds,
	downloaded by the same command), or pictograms drawn here. That atlas has eight
	buttons; the "medicine" one comes from another mod and is always drawn.

		icons.load_atlas(path)                   -- true if the item atlas was loaded
		icons.load_menu(path)                    -- true if the window atlas was loaded

		icons.item(section, x, y, w, h, alpha)   -- item of cw x ch cells in the rectangle
		icons.tab(id, cx, cy, scale, color, cut) -- pictogram centred at cx, cy

	Item icons are described in units of 10 per inventory cell (an AK of 5x2
	cells is drawn in a 50x20 box) and scaled to the rectangle.
--]]

local g = love.graphics
local icons = {}

local A = 1 -- alpha of the icon being drawn
local function col(r, gg, b, a) g.setColor(r, gg, b, (a or 1) * A) end
local function rect(x, y, w, h, r) g.rectangle("fill", x, y, w, h, r, r) end
local function poly(...) g.polygon("fill", ...) end

local function steel() col(0.30, 0.31, 0.33) end
local function steel_dark() col(0.17, 0.18, 0.20) end
local function wood() col(0.45, 0.29, 0.16) end
local function olive() col(0.33, 0.36, 0.22) end
local function brass() col(0.78, 0.62, 0.28) end

local ITEM = {}

function ITEM.ak74()
	wood() poly(1, 8.5, 11, 7, 11, 12, 1, 14.5)          -- stock
	steel() rect(11, 6.5, 16, 5.5, 0.6)                    -- receiver
	steel_dark() rect(13, 6.5, 9, 1.2)                     -- dust cover line
	steel() rect(27, 8.2, 20, 1.6)                         -- barrel
	rect(27, 6.2, 13, 1.5)                                 -- gas tube
	wood() rect(27, 7.6, 10, 4.2, 0.8)                     -- handguard
	steel() rect(44.5, 4.8, 1.2, 4.2)                      -- front sight
	rect(47, 7.6, 2.5, 2.8)                                -- muzzle brake
	steel_dark() poly(20, 12, 25.5, 12, 28.5, 19, 23.5, 19) -- magazine
	wood() poly(14, 12, 17.5, 12, 16.5, 17.5, 13, 17.5)    -- pistol grip
end

function ITEM.pm()
	steel() rect(3, 2, 14, 3, 0.5)                         -- slide
	steel_dark() rect(5, 4.6, 9, 1.4)                      -- frame
	g.setLineWidth(0.5) g.rectangle("line", 7.5, 5.6, 3.6, 2.2, 0.8, 0.8)
	wood() poly(11.5, 5, 16.5, 5, 17.5, 9.3, 12.8, 9.3)    -- grip
end

function ITEM.toz34()
	wood() poly(1, 5, 15, 3.4, 15, 6.8, 1, 8.8)            -- stock
	steel() rect(15, 3, 7, 4, 0.6)                         -- receiver
	steel_dark() rect(22, 3.3, 37, 1.3)                    -- barrels
	rect(22, 4.9, 37, 1.3)
	wood() rect(23, 6.1, 11, 1.6, 0.6)                     -- forend
end

function ITEM.medkit()
	col(0.66, 0.18, 0.15) rect(1.3, 2.4, 7.4, 5.8, 0.8)
	col(0.45, 0.11, 0.10) rect(1.3, 2.4, 7.4, 1.1, 0.8)
	col(0.93, 0.93, 0.90) rect(4.3, 3.9, 1.4, 3.6) rect(3.2, 5, 3.6, 1.4)
end

function ITEM.bandage()
	col(0.88, 0.86, 0.80) g.ellipse("fill", 4.6, 5.2, 3.2, 2.7)
	rect(4.6, 6.4, 4.2, 1.5)
	col(0.62, 0.60, 0.55) g.ellipse("fill", 4.6, 5.2, 1.1, 0.9)
	g.setLineWidth(0.3) g.ellipse("line", 4.6, 5.2, 2.2, 1.8)
end

local function ammo_box(r, gg, b)
	col(r, gg, b) rect(1.6, 3.4, 6.8, 5, 0.4)
	col(r * 0.65, gg * 0.65, b * 0.65) rect(1.6, 3.4, 6.8, 1.2, 0.4)
	col(0.86, 0.84, 0.74) rect(2.6, 5.6, 4.8, 1.6)
	brass() for i = 0, 2 do g.circle("fill", 3.2 + i * 1.8, 2.5, 0.7) end
end
function ITEM.ammo_545() ammo_box(0.30, 0.36, 0.24) end
function ITEM.ammo_9x18() ammo_box(0.46, 0.30, 0.20) end

function ITEM.vodka()
	col(0.62, 0.70, 0.72, 0.9) rect(3, 8, 4, 10.5, 0.8) rect(4.2, 3.2, 1.6, 5.5)
	col(0.75, 0.20, 0.18) rect(4, 2, 2, 1.6, 0.3)
	col(0.92, 0.90, 0.84) rect(3, 11, 4, 4.2)
	col(0.70, 0.18, 0.16) rect(3, 12.6, 4, 0.9)
end

function ITEM.detector()
	steel() g.setLineWidth(0.6) g.line(5, 5.2, 5, 1.6)
	olive() rect(2.4, 5, 5.2, 11.5, 0.9)
	col(0.10, 0.14, 0.10) rect(3.2, 6.4, 3.6, 3.8, 0.3)
	col(0.35, 0.85, 0.45) rect(3.6, 6.8, 2.8, 3, 0.2)
	col(0.10, 0.14, 0.10) g.circle("fill", 5, 8.3, 0.5)
	steel_dark() g.circle("fill", 3.9, 12.6, 0.8) g.circle("fill", 6.1, 12.6, 0.8)
	col(0.75, 0.20, 0.18) g.circle("fill", 5, 14.6, 0.6)
end

function ITEM.scope()
	steel_dark() rect(2.5, 4, 15, 2.4, 0.5)                -- tube
	steel() rect(14, 3.1, 4.6, 4.2, 0.7)                   -- objective
	rect(1, 3.4, 3.6, 3.6, 0.7)                            -- eyepiece
	rect(8.6, 2.2, 2.2, 2)                                 -- turret
	steel_dark() rect(6.8, 6.3, 5.6, 1.7)                  -- mount
	col(0.45, 0.62, 0.75, 0.8) rect(17.6, 3.6, 0.8, 3.2)   -- lens
end

function ITEM.helmet()
	olive() g.arc("fill", 10, 11.5, 7.2, math.pi, 2 * math.pi, 24)
	col(0.25, 0.28, 0.17) rect(2.6, 11.2, 14.8, 1.9, 0.5)  -- rim
	col(0.14, 0.15, 0.11) g.setLineWidth(0.6)
	g.line(4.8, 13, 7.5, 16.6, 12.5, 16.6, 15.2, 13)        -- chin strap
	col(0.43, 0.46, 0.30, 0.6) g.arc("fill", 8.6, 10.5, 4.2, math.pi * 1.1, math.pi * 1.6, 12)
end

function ITEM.toolkit()
	col(0.20, 0.21, 0.23) g.setLineWidth(0.9)
	g.rectangle("line", 7, 3.6, 6, 3.6, 1, 1)               -- handle
	col(0.24, 0.36, 0.52) rect(3, 8.6, 14, 8, 0.7)          -- box
	col(0.19, 0.29, 0.43) rect(2.4, 7, 15.2, 2.6, 0.6)      -- lid
	col(0.78, 0.74, 0.60) rect(9, 8.8, 2, 2.2, 0.3)         -- latch
	col(0.17, 0.26, 0.38) rect(3, 12.4, 14, 0.7)
end

function ITEM.outfit()
	local function body() col(0.29, 0.33, 0.21) end
	col(0.22, 0.25, 0.16) g.circle("fill", 15, 4.6, 3.3)    -- hood
	col(0.10, 0.11, 0.09) g.ellipse("fill", 15, 5, 1.9, 2.1)
	body()
	poly(9, 7, 21, 7, 22, 22.5, 8, 22.5)                    -- torso
	poly(9, 7, 4.2, 10, 2.8, 22, 6.6, 22.6)                 -- left arm
	poly(21, 7, 25.8, 10, 27.2, 22, 23.4, 22.6)             -- right arm
	poly(8.2, 22, 14.4, 22, 13.8, 38, 8.6, 38)              -- legs
	poly(15.6, 22, 21.8, 22, 21.4, 38, 16.2, 38)
	col(0.16, 0.17, 0.12) rect(8, 21, 14, 1.8)              -- belt
	rect(8.2, 37, 6, 1.8, 0.4) rect(15.8, 37, 6, 1.8, 0.4)  -- boots
	col(0.38, 0.42, 0.28) rect(10.2, 10.5, 3.6, 3.8, 0.4) rect(16.2, 10.5, 3.6, 3.8, 0.4) -- pockets
	rect(9.2, 26, 3.6, 4.4, 0.4) rect(17.2, 26, 3.6, 4.4, 0.4)
	col(0.16, 0.17, 0.12) g.setLineWidth(0.4) g.line(15, 7.4, 15, 21)
end

function ITEM.huge()
	steel_dark() rect(2, 3.5, 196, 3, 1)
end

-------------------------------------------------------------------------------
-- Game atlas: 50 px per inventory cell. { x, y, width, height } in cells, the
-- values of inv_grid_x / inv_grid_y / inv_grid_width / inv_grid_height of a real
-- item (from the G.A.M.M.A. configs where they are on GitHub, the rest found by
-- looking at the atlas). The size of the real icon may differ from the footprint
-- of the sandbox item: the picture is fitted into it, keeping its proportions.
-------------------------------------------------------------------------------
local ATLAS_CELL = 50
local ATLAS = {
	ak74      = { 20, 0, 5, 2 },   -- AK-74
	pm        = { 61, 80, 2, 1 },  -- wpn_pm
	toz34     = { 25, 30, 5, 1 },  -- wpn_toz34
	medkit    = { 2, 66, 1, 1 },
	bandage   = { 0, 66, 1, 1 },
	ammo_545  = { 55, 14, 2, 1 },  -- ammo_5.45x39_fmj
	ammo_9x18 = { 58, 0, 2, 1 },   -- ammo_9x18_fmj
	vodka     = { 1, 61, 1, 1 },
	detector  = { 8, 27, 1, 1 },   -- detector_simple
	scope     = { 0, 29, 2, 1 },   -- PSO-1
	helmet    = { 80, 8, 2, 2 },
	toolkit   = { 6, 58, 2, 2 },
	outfit    = { 86, 0, 2, 3 },
}
local atlas, quads = nil, {}

function icons.load_atlas(path)
	atlas, quads = nil, {}
	local f = io.open(path, "rb")
	if not f then return false end
	local data = f:read("*a")
	f:close()
	local ok, img = pcall(function()
		return g.newImage(love.image.newCompressedData(love.filesystem.newFileData(data, "atlas.dds")))
	end)
	if not ok then return false, tostring(img) end
	atlas = img
	return true
end

function icons.has_atlas() return atlas ~= nil end

local function atlas_item(section, x, y, w, h, alpha)
	local a = atlas and ATLAS[section]
	if not a then return false end
	local q = quads[section]
	if not q then
		q = g.newQuad(a[1] * ATLAS_CELL, a[2] * ATLAS_CELL, a[3] * ATLAS_CELL, a[4] * ATLAS_CELL, atlas:getDimensions())
		quads[section] = q
	end
	local pw, ph = a[3] * ATLAS_CELL, a[4] * ATLAS_CELL
	local k = math.min(w / pw, h / ph)
	g.setColor(1, 1, 1, alpha or 1)
	g.draw(atlas, q, x + (w - pw * k) / 2, y + (h - ph * k) / 2, 0, k, k)
	return true
end

-- Draw the icon of `section` (cw x ch cells) inside the rectangle
function icons.item(section, cw, ch, x, y, w, h, alpha)
	if atlas_item(section, x, y, w, h, alpha) then return true end
	local fn = ITEM[section]
	if not fn then return false end
	A = alpha or 1
	local lw = g.getLineWidth()
	g.push()
	g.translate(x, y)
	g.scale(w / (cw * 10), h / (ch * 10))
	fn()
	g.pop()
	g.setLineWidth(lw)
	return true
end

-------------------------------------------------------------------------------
-- Sorting tab pictograms, drawn in a 24x24 box around the origin.
-- color: the pictogram; cut: the button background (for the "holes")
-------------------------------------------------------------------------------
local TAB = {}

function TAB.all(c, cut) -- rucksack
	g.setColor(c) rect(-8, -5, 16, 14, 3) rect(-9, -9, 18, 6, 2.5)
	g.setColor(cut) g.setLineWidth(1.2) g.line(-8, -2.6, 8, -2.6)
	rect(-1.5, -4, 3, 4, 0.8)
end

function TAB.weapon(c, cut) -- pistol
	g.setColor(c) rect(-10, -6, 20, 5.5, 1)
	poly(3, -1, 9.5, -1, 11, 8, 5, 8)
	rect(-3, -1, 7, 4.5, 1.5)
	g.setColor(cut) rect(-1.6, 0.2, 4, 2.2, 1)
end

function TAB.ammo(c) -- three cartridges
	g.setColor(c)
	for i = -1, 1 do
		local x = i * 6.5
		rect(x - 2, -2.5, 4, 9.5)
		poly(x - 2, -3, x + 2, -3, x, -10)
		rect(x - 2.6, 7.6, 5.2, 1.6)
	end
end

function TAB.med(c, cut) -- first aid kit
	g.setColor(c) rect(-10, -6, 20, 14, 2)
	g.setLineWidth(1.6) g.rectangle("line", -4, -9.5, 8, 4, 1.5, 1.5)
	g.setColor(cut) rect(-1.6, -3.6, 3.2, 9.2) rect(-4.6, -0.6, 9.2, 3.2)
end

function TAB.outfit(c) -- vest
	g.setColor(c)
	rect(-8, -4, 16, 13, 1) rect(-7, -9, 4, 6) rect(3, -9, 4, 6)
end

function TAB.artefact(c) -- crystal
	g.setColor(c) poly(0, -10, 7, -2, 0, 10, -7, -2)
end

function TAB.food(c) -- drop
	g.setColor(c) g.circle("fill", 0, 3, 6) poly(-5, 0, 0, -10, 5, 0)
end

function TAB.upgrade(c, cut) -- crossed screwdriver and hammer
	g.push()
	g.rotate(math.pi / 4)
	g.setColor(c) rect(-1.5, -10, 3, 20) rect(-5, -11, 10, 5, 1)
	g.pop()
	g.push()
	g.rotate(-math.pi / 4)
	g.setColor(cut) rect(-2.6, -10, 5.2, 20)
	g.setColor(c) rect(-1.2, -10, 2.4, 12) rect(-2.4, 2, 4.8, 8, 1.5)
	g.pop()
end

function TAB.misc(c) -- flashlight
	g.push()
	g.rotate(math.pi / 4)
	g.setColor(c) rect(-2.6, -3, 5.2, 13, 1) poly(-5, -10, 5, -10, 2.6, -3, -2.6, -3)
	g.pop()
end

function TAB.tool(c, cut) -- wrench
	g.push()
	g.rotate(math.pi / 4)
	g.setColor(c) rect(-1.8, -6, 3.6, 13)
	g.circle("fill", 0, -7.5, 4.6)
	g.circle("fill", 0, 8, 3.2)
	g.setColor(cut) rect(-1.7, -13, 3.4, 5.6)
	g.circle("fill", 0, 8, 1.2)
	g.pop()
end

-- Pieces of ui_actor_menu.dds (4096x2048, uncompressed BGRA), { x, y, w, h } in
-- pixels. Found by looking at the atlas: the texture description xml is not on GitHub.
--   tabs    sort buttons: a row of 72x58 px cells, the checked state right below it
--   side    inventory panel with a header (name box, portrait box) and a bottom bar
--   center  the middle column of the window exactly as in the game: equipment
--           slots, artefact belt, the character's stats, the bar of the sort buttons
local REGIONS = {
	tabs   = { 0, 1686, 576, 116 },
	side   = { 2996, 0, 928, 1536 },
	center = { 1629, 0, 662, 1536 },
}
local MENU = { cw = 72, ch = 58 }
-- column of the button; "med" and "upgrade" come from another mod and are drawn here
local MENU_TAB = { all = 0, weapon = 1, outfit = 2, ammo = 3, artefact = 4, tool = 5, food = 6, misc = 7 }
local menu_img, menu_quads = {}, {}
local menu = nil -- the "tabs" image

-- LÖVE reads only compressed DDS, so the needed pieces are copied by hand
function icons.load_menu(path)
	menu, menu_img, menu_quads = nil, {}, {}
	local f = io.open(path, "rb")
	if not f then return false end
	local data = f:read("*a")
	f:close()
	local ok, e = pcall(function()
		local ffi = require("ffi")
		local hdr = ffi.cast("const uint32_t*", data)
		local h, w = hdr[3], hdr[4]
		assert(data:sub(1, 4) == "DDS " and hdr[21] == 0 and hdr[22] == 32, "not an uncompressed 32-bit DDS")
		assert(#data >= 128 + w * h * 4, "truncated file")
		local src = ffi.cast("const uint8_t*", data) + 128
		local imgs = {}
		for name, r in pairs(REGIONS) do
			local rx, ry, sw, sh = r[1], r[2], r[3], r[4]
			assert(w >= rx + sw and h >= ry + sh, "unexpected atlas size")
			local img = love.image.newImageData(sw, sh, "rgba8")
			local dst = ffi.cast("uint8_t*", img:getFFIPointer())
			for y = 0, sh - 1 do
				local sp = src + ((ry + y) * w + rx) * 4
				local d = dst + y * sw * 4
				for p = 0, sw * 4 - 4, 4 do
					d[p], d[p + 1], d[p + 2], d[p + 3] = sp[p + 2], sp[p + 1], sp[p], sp[p + 3] -- BGRA -> RGBA
				end
			end
			imgs[name] = g.newImage(img)
		end
		menu_img = imgs
		menu = imgs.tabs
	end)
	if not ok then return false, tostring(e) end
	return true
end

-- Size of a piece in the atlas, to place things relative to it
function icons.has_menu() return menu ~= nil end

function icons.menu_size(name)
	local r = REGIONS[name]
	return r[3], r[4]
end

-- Draw a piece of the window atlas stretched to the rectangle; false if not loaded
function icons.menu_draw(name, x, y, w, h, alpha)
	local img = menu_img[name]
	if not img then return false end
	g.setColor(1, 1, 1, alpha or 1)
	g.draw(img, x, y, 0, w / img:getWidth(), h / img:getHeight())
	return true
end

function icons.has_menu_tab(id) return menu ~= nil and MENU_TAB[id] ~= nil end

-- The game's button: `checked` picks the bright state; h is the height on screen
function icons.menu_tab(id, cx, cy, h, checked, alpha)
	local column = menu and MENU_TAB[id]
	if not column then return false end
	local key = id .. (checked and "+" or "-")
	local q = menu_quads[key]
	if not q then
		q = g.newQuad(column * MENU.cw, checked and MENU.ch or 0, MENU.cw, MENU.ch, menu:getDimensions())
		menu_quads[key] = q
	end
	local k = h / MENU.ch
	g.setColor(1, 1, 1, alpha or 1)
	g.draw(menu, q, cx - MENU.cw * k / 2, cy - h / 2, 0, k, k)
	return true
end

-- The button the mod adds to the game (gamedata/textures/ui/ui_manual_inv_layout.dds,
-- made by tools/gen_reset_icon.py): cells of 72x58 px for the states e / t / h
local reset_img, reset_quads = nil, {}
local RESET_X = { e = 0, t = 72, h = 144 }

function icons.load_reset(path)
	reset_img, reset_quads = nil, {}
	local f = io.open(path, "rb")
	if not f then return false end
	local data = f:read("*a")
	f:close()
	local ok, e = pcall(function()
		local ffi = require("ffi")
		local hdr = ffi.cast("const uint32_t*", data)
		local h, w = hdr[3], hdr[4]
		assert(data:sub(1, 4) == "DDS " and hdr[21] == 0 and hdr[22] == 32 and #data >= 128 + w * h * 4, "unexpected DDS")
		local img = love.image.newImageData(w, h, "rgba8")
		local dst = ffi.cast("uint8_t*", img:getFFIPointer())
		local src = ffi.cast("const uint8_t*", data) + 128
		for p = 0, w * h * 4 - 4, 4 do
			dst[p], dst[p + 1], dst[p + 2], dst[p + 3] = src[p + 2], src[p + 1], src[p], src[p + 3]
		end
		reset_img = g.newImage(img)
	end)
	if not ok then return false, tostring(e) end
	return true
end

-- state: "e" idle, "h" under the cursor, "t" pressed
function icons.reset(cx, cy, h, state)
	if not reset_img then return false end
	local q = reset_quads[state]
	if not q then
		q = g.newQuad(RESET_X[state], 0, MENU.cw, MENU.ch, reset_img:getDimensions())
		reset_quads[state] = q
	end
	local k = h / MENU.ch
	g.setColor(1, 1, 1)
	g.draw(reset_img, q, cx - MENU.cw * k / 2, cy - h / 2, 0, k, k)
	return true
end

function icons.tab(id, cx, cy, scale, color, cut)
	local fn = TAB[id]
	if not fn then return false end
	local lw = g.getLineWidth()
	g.push()
	g.translate(cx, cy)
	g.scale(scale, scale)
	fn(color, cut)
	g.pop()
	g.setLineWidth(lw)
	return true
end

return icons
