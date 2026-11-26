--[[
	The "game world" behind the inventory windows: an overcast wasteland drawn
	once into a canvas with LÖVE primitives (procedural, no image files). The
	random generator is seeded, so the picture is the same on every run.

		local scene = require("scene").build(w, h)
		love.graphics.draw(scene, x, y)
--]]

local g = love.graphics
local M = {}

local function tree(rng, x, y, angle, len, width, depth)
	local x2, y2 = x + math.cos(angle) * len, y + math.sin(angle) * len
	g.setLineWidth(width)
	g.line(x, y, x2, y2)
	if depth <= 0 then return end
	for _ = 1, rng:random(2, 3) do
		tree(rng, x2, y2, angle + (rng:random() - 0.5) * 1.3, len * (0.62 + rng:random() * 0.16),
			math.max(1, width * 0.62), depth - 1)
	end
end

-- Lattice power pylon standing at (x, base), `s` pixels tall; returns the wire points
local function pylon(x, base, s)
	local top = base - s
	local hw = s * 0.11
	g.setLineWidth(math.max(1, s / 110))
	g.line(x - hw, base, x - hw * 0.25, top)
	g.line(x + hw, base, x + hw * 0.25, top)
	for i = 0, 5 do -- cross bracing
		local t1, t2 = i / 6, (i + 1) / 6
		local w1, w2 = hw * (1 - 0.75 * t1), hw * (1 - 0.75 * t2)
		local y1, y2 = base - s * t1, base - s * t2
		g.line(x - w1, y1, x + w2, y2)
		g.line(x + w1, y1, x - w2, y2)
	end
	local pts = {}
	for i, k in ipairs({ 0.72, 0.86, 0.98 }) do
		local arm = s * (0.26 - i * 0.045)
		local y = base - s * k
		g.line(x - arm, y, x + arm, y)
		pts[#pts + 1] = { x - arm, y }
		pts[#pts + 1] = { x + arm, y }
	end
	return pts
end

local function wire(a, b, sag)
	local pts = {}
	for i = 0, 16 do
		local t = i / 16
		pts[#pts + 1] = a[1] + (b[1] - a[1]) * t
		pts[#pts + 1] = a[2] + (b[2] - a[2]) * t + math.sin(t * math.pi) * sag
	end
	g.setLineWidth(1)
	g.line(pts)
end

function M.build(w, h)
	local cv = g.newCanvas(w, h)
	local rng = love.math.newRandomGenerator(1986)
	g.push("all")
	g.setCanvas(cv)
	g.origin()
	g.setScissor()
	g.clear(0, 0, 0, 1)

	local hz = math.floor(h * 0.60) -- horizon

	-- overcast sky, lighter towards the horizon
	for y = 0, hz do
		local t = (y / hz) ^ 1.6
		g.setColor(0.20 + 0.36 * t, 0.22 + 0.35 * t, 0.23 + 0.30 * t)
		g.rectangle("fill", 0, y, w, 1)
	end
	for _ = 1, 70 do -- cloud layers
		local dark = rng:random() < 0.6
		g.setColor(dark and 0.09 or 0.75, dark and 0.10 or 0.76, dark and 0.11 or 0.72, 0.035 + rng:random() * 0.04)
		g.ellipse("fill", rng:random(0, w), rng:random(-20, hz - 70), rng:random(90, 320), rng:random(10, 38))
	end
	for i = 14, 1, -1 do -- the sun behind the clouds
		g.setColor(0.95, 0.90, 0.70, 0.010)
		g.circle("fill", w * 0.70, hz * 0.50, i * 15)
	end

	-- far forest line in the haze
	local yv = hz - 22
	for x = 0, w, 3 do
		yv = math.max(hz - 40, math.min(hz - 10, yv + rng:random(-3, 3)))
		g.setColor(0.33, 0.36, 0.33)
		g.rectangle("fill", x, yv, 3, hz - yv)
	end
	-- nearer forest, darker
	yv = hz - 10
	for x = 0, w, 3 do
		yv = math.max(hz - 22, math.min(hz - 3, yv + rng:random(-3, 3)))
		g.setColor(0.22, 0.25, 0.21)
		g.rectangle("fill", x, yv, 3, hz - yv)
	end

	-- ground
	for y = hz, h do
		local t = (y - hz) / (h - hz)
		g.setColor(0.27 - 0.13 * t, 0.28 - 0.13 * t, 0.19 - 0.09 * t)
		g.rectangle("fill", 0, y, w, 1)
	end
	for _ = 1, 260 do -- patches of dry grass and mud
		local y = rng:random(hz + 4, h)
		local t = (y - hz) / (h - hz)
		local c = rng:random()
		g.setColor(0.20 + 0.20 * c, 0.21 + 0.17 * c, 0.12 + 0.06 * c, 0.10)
		g.ellipse("fill", rng:random(0, w), y, 30 + 160 * t, 2 + 9 * t)
	end

	-- cracked road going to the horizon
	g.setColor(0.22, 0.22, 0.21)
	g.polygon("fill", w * 0.425, hz, w * 0.445, hz, w * 0.66, h, w * 0.24, h)
	g.setColor(0.30, 0.30, 0.28, 0.5)
	g.polygon("fill", w * 0.433, hz, w * 0.437, hz, w * 0.47, h, w * 0.43, h)

	-- power line receding along the road
	g.setColor(0.13, 0.14, 0.14)
	local p1 = pylon(w * 0.14, hz + (h - hz) * 0.50, h * 0.74)
	g.setColor(0.20, 0.22, 0.21)
	local p2 = pylon(w * 0.30, hz + (h - hz) * 0.16, h * 0.36)
	g.setColor(0.29, 0.31, 0.30)
	local p3 = pylon(w * 0.385, hz + (h - hz) * 0.04, h * 0.17)
	g.setColor(0.15, 0.16, 0.16, 0.8)
	for i = 1, #p1 do
		wire(p1[i], p2[i], 26)
		wire(p2[i], p3[i], 10)
		wire(p1[i], { p1[i][1] - w * 0.2, p1[i][2] - 30 }, 30)
	end

	-- abandoned building on the right
	local bx, by, bw, bh = w * 0.74, hz - h * 0.20, w * 0.17, h * 0.26
	g.setColor(0.24, 0.25, 0.23)
	g.rectangle("fill", bx, by, bw, bh)
	g.setColor(0.20, 0.21, 0.19)
	g.rectangle("fill", bx + bw, by + bh * 0.25, bw * 0.45, bh * 0.75)
	g.rectangle("fill", bx + bw * 0.60, by - bh * 0.12, bw * 0.16, bh * 0.12)
	for r = 0, 3 do
		for c = 0, 6 do
			if rng:random() < 0.85 then
				g.setColor(0.07, 0.08, 0.08, 0.9)
				g.rectangle("fill", bx + 10 + c * (bw - 14) / 7, by + 10 + r * (bh - 22) / 4, (bw - 14) / 7 - 9, (bh - 22) / 4 - 13)
			end
		end
	end
	g.setColor(0.17, 0.18, 0.16) -- concrete fence
	for i = 0, 11 do
		g.rectangle("fill", w * 0.62 + i * 34, hz + 6 + i * 1.5, 31, 20 + i * 1.6)
	end

	-- dead trees and bushes
	g.setColor(0.10, 0.10, 0.09)
	tree(rng, w * 0.55, hz + (h - hz) * 0.22, -math.pi / 2 + 0.08, h * 0.085, 4, 5)
	tree(rng, w * 0.93, hz + (h - hz) * 0.50, -math.pi / 2 - 0.10, h * 0.14, 7, 6)
	g.setColor(0.07, 0.07, 0.06)
	tree(rng, w * 0.045, hz + (h - hz) * 0.92, -math.pi / 2 + 0.16, h * 0.20, 11, 6)
	g.setColor(0.17, 0.18, 0.15)
	tree(rng, w * 0.48, hz + 6, -math.pi / 2, h * 0.04, 2, 4)
	tree(rng, w * 0.665, hz + 8, -math.pi / 2 + 0.1, h * 0.05, 2, 4)
	for _ = 1, 420 do -- grass blades in the foreground
		local y = rng:random(hz + 30, h)
		local t = (y - hz) / (h - hz)
		local x = rng:random(0, w)
		g.setColor(0.24, 0.24, 0.13, 0.5)
		g.setLineWidth(1)
		g.line(x, y, x + rng:random(-5, 5) * t, y - (6 + 20 * t) * rng:random())
	end

	-- fog over the ground and a vignette
	for i = 0, 40 do
		g.setColor(0.60, 0.62, 0.58, 0.022)
		g.rectangle("fill", 0, hz - 46 + i * 3, w, 130 - i * 3)
	end
	for i = 0, 30 do
		g.setColor(0, 0, 0, 0.016)
		g.setLineWidth(18)
		g.rectangle("line", i * 9, i * 9, w - i * 18, h - i * 18)
	end
	for _ = 1, 5000 do -- film grain
		local v = rng:random()
		g.setColor(v, v, v, 0.045)
		g.points(rng:random(0, w), rng:random(0, h))
	end

	g.pop()
	return cv
end

return M
