-- Scripted run used to check the sandbox headlessly (SANDBOX_SELFTEST=1).
-- Drags an item, shows the preview, switches filters and saves screenshots
-- to the LÖVE save directory.
return function(E, gui)
	local GS, GL = 41, 2
	local function wait(n) for _ = 1, n or 1 do coroutine.yield() end end
	local function cell_xy(cc, r, c)
		return cc.ox + ((c * GS) - GS) * E.RATIO + GL * c + 6, cc.oy + (r * GS - GS) + GL * r + 6 - cc.scroll_y
	end
	local function shot(name)
		love.graphics.captureScreenshot(name)
		wait(3)
		print("screenshot: " .. love.filesystem.getSaveDirectory() .. "/" .. name)
	end
	local bag = gui.CC.actor_bag
	wait(10)

	-- find the pistol
	local pid
	for id, o in pairs(E.RUCK) do if o:section() == "pm" then pid = id end end
	local ci = bag.cell[bag.indx_id[pid]]
	local x, y = bag.ox + ci.cell.x + 5, bag.oy + ci.cell.y + 5
	love.mousemoved(x, y) wait(2)
	love.mousepressed(x, y, 1)
	-- first to an empty cell whose footprint hits another item (red), then to a free spot (green)
	local tx, ty = cell_xy(bag, 4, 6)
	for i = 1, 10 do love.mousemoved(x + (tx - x) * i / 10, y + (ty - y) * i / 10) wait(1) end
	wait(10)
	shot("sandbox_1_preview_blocked.png")
	tx, ty = cell_xy(bag, 9, 6)
	for _ = 1, 10 do love.mousemoved(tx, ty) wait(1) end
	wait(5)
	shot("sandbox_2_preview_free.png")
	love.mousereleased(tx, ty, 1) wait(5)
	shot("sandbox_3_after_move.png")

	-- stash -> bag drop with preview
	local npc = gui.CC.npc_bag
	local hid
	for id, o in pairs(E.STASH) do if o:section() == "helmet" then hid = id end end
	ci = npc.cell[npc.indx_id[hid]]
	x, y = npc.ox + ci.cell.x + 5, npc.oy + ci.cell.y + 5
	love.mousemoved(x, y) wait(2)
	love.mousepressed(x, y, 1)
	tx, ty = cell_xy(bag, 11, 2)
	for i = 1, 12 do love.mousemoved(x + (tx - x) * i / 12, y + (ty - y) * i / 12) wait(1) end
	wait(8)
	shot("sandbox_4_stash_preview.png")
	love.mousereleased(tx, ty, 1) wait(5)

	-- filters
	love.keypressed("8") wait(5)
	shot("sandbox_5_filter_dim.png")
	E.SETTINGS["manual_inv_layout/filter_top"] = true
	E.CALLBACKS.on_option_change()
	love.keypressed("8") wait(5)
	shot("sandbox_6_filter_top.png")
	E.SETTINGS["manual_inv_layout/filter_top"] = false
	E.CALLBACKS.on_option_change()
	love.keypressed("1") wait(5)
	shot("sandbox_7_all_again.png")

	-- cost per frame while dragging: probe scan vs fast path
	local function drag_and_wiggle(name)
		local ak
		for id, o in pairs(E.RUCK) do if o:section() == "ak74" then ak = id end end
		local c = bag.cell[bag.indx_id[ak]]
		local x0, y0 = bag.ox + c.cell.x + 5, bag.oy + c.cell.y + 5
		love.mousemoved(x0, y0) wait(2)
		love.mousepressed(x0, y0, 1)
		wait(10)
		for i = 1, 40 do
			local wx, wy = cell_xy(bag, 9 + (i % 2), 2 + (i % 3))
			love.mousemoved(wx, wy)
			wait(1)
		end
		shot(name)
		love.mousereleased(E.MOUSE.x, E.MOUSE.y, 1) wait(3)
	end
	E.SETTINGS["manual_inv_layout/fast_hit"] = false
	E.CALLBACKS.on_option_change()
	drag_and_wiggle("sandbox_8_cost_scan.png")
	E.SETTINGS["manual_inv_layout/fast_hit"] = true
	E.CALLBACKS.on_option_change()
	drag_and_wiggle("sandbox_9_cost_fast.png")
	wait(5)

	-- colour picker: a drag with the preview on screen and the picker of the "free cell" colour open
	local tid
	for id, o in pairs(E.RUCK) do if o:section() == "toolkit" then tid = id end end
	local tc = bag.cell[bag.indx_id[tid]]
	local px, py = bag.ox + tc.cell.x + 5, bag.oy + tc.cell.y + 5 - bag.scroll_y
	love.mousemoved(px, py) wait(2)
	love.mousepressed(px, py, 1)
	wait(10)
	local qx, qy = cell_xy(bag, tc.area.y, tc.area.x + 2)
	for _ = 1, 6 do love.mousemoved(qx, qy) wait(1) end
	love.sandbox_open_picker(1)
	wait(3)
	shot("sandbox_10_picker.png")
	love.mousereleased(qx, qy, 1) wait(3)
	love.event.quit(0)
end
