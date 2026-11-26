--[[
	Minimal test runner with a subset of the busted API, so the specs run with
	plain LuaJIT (no luarocks needed):

		describe(name, fn)   it(name, fn)   before_each(fn)   after_each(fn)
		assert(v, msg)       assert.are.equal(expected, actual[, msg])
		assert.are.same(expected, actual[, msg])   (deep compare)
		assert.is_true / is_false / is_nil / is_not_nil / truthy / falsy (v[, msg])
		assert.has_error(fn[, msg])

	Tests run in declaration order; declare before_each before the `it`s it applies to.
--]]

local R = {}

local results = { passed = 0, failed = 0, failures = {} }
local stack = {} -- describe blocks: { name, before = {}, after = {} }
local only = os.getenv("TEST_FILTER")

-------------------------------------------------------------------------------
-- Assertions
-------------------------------------------------------------------------------
local function fmt(v, depth)
	depth = depth or 0
	if type(v) == "string" then
		return string.format("%q", v)
	elseif type(v) ~= "table" then
		return tostring(v)
	elseif depth > 2 then
		return "{...}"
	end
	local keys = {}
	for k in pairs(v) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
	local parts = {}
	for _, k in ipairs(keys) do
		parts[#parts + 1] = "[" .. fmt(k) .. "]=" .. fmt(v[k], depth + 1)
	end
	return "{" .. table.concat(parts, ", ") .. "}"
end

local function deep_eq(a, b)
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for k, v in pairs(a) do
		if not deep_eq(v, b[k]) then return false end
	end
	for k in pairs(b) do
		if a[k] == nil then return false end
	end
	return true
end

local function fail(msg, extra)
	error((extra and (extra .. ": ") or "") .. msg, 3)
end

local A = {}
A.are, A.is = {}, {}

function A.are.equal(expected, actual, msg)
	if expected ~= actual then
		fail("expected " .. fmt(expected) .. ", got " .. fmt(actual), msg)
	end
end
function A.are.same(expected, actual, msg)
	if not deep_eq(expected, actual) then
		fail("expected " .. fmt(expected) .. ", got " .. fmt(actual), msg)
	end
end
function A.is_true(v, msg) if v ~= true then fail("expected true, got " .. fmt(v), msg) end end
function A.is_false(v, msg) if v ~= false then fail("expected false, got " .. fmt(v), msg) end end
function A.is_nil(v, msg) if v ~= nil then fail("expected nil, got " .. fmt(v), msg) end end
function A.is_not_nil(v, msg) if v == nil then fail("expected a value, got nil", msg) end end
function A.truthy(v, msg) if not v then fail("expected truthy, got " .. fmt(v), msg) end end
function A.falsy(v, msg) if v then fail("expected falsy, got " .. fmt(v), msg) end end
function A.has_error(fn, msg)
	if pcall(fn) then fail("expected an error", msg) end
end
A.equal, A.equals, A.same = A.are.equal, A.are.equal, A.are.same
A.is.equal, A.is.same, A.is.truthy, A.is.falsy = A.are.equal, A.are.same, A.truthy, A.falsy

setmetatable(A, {
	__call = function(_, v, msg, ...)
		if not v then
			error(msg or "assertion failed!", 2)
		end
		return v, msg, ...
	end,
})

-------------------------------------------------------------------------------
-- describe / it
-------------------------------------------------------------------------------
local function full_name(name)
	local parts = {}
	for _, d in ipairs(stack) do parts[#parts + 1] = d.name end
	parts[#parts + 1] = name
	return table.concat(parts, " > ")
end

function R.describe(name, fn)
	stack[#stack + 1] = { name = name, before = {}, after = {} }
	local ok, e = pcall(fn)
	if not ok then
		results.failed = results.failed + 1
		results.failures[#results.failures + 1] = { name = full_name("(describe)"), err = tostring(e) }
	end
	stack[#stack] = nil
end

function R.before_each(fn)
	local d = stack[#stack]
	if d then d.before[#d.before + 1] = fn end
end

function R.after_each(fn)
	local d = stack[#stack]
	if d then d.after[#d.after + 1] = fn end
end

function R.it(name, fn)
	local fname = full_name(name)
	if only and not fname:find(only, 1, true) then
		return
	end
	local ok, e = true, nil
	for _, d in ipairs(stack) do
		for _, b in ipairs(d.before) do
			if ok then ok, e = pcall(b) end
		end
	end
	if ok then
		ok, e = xpcall(fn, function(err) return debug.traceback(tostring(err), 2) end)
	end
	for i = #stack, 1, -1 do
		for _, a in ipairs(stack[i].after) do
			local ok2, e2 = pcall(a)
			if ok and not ok2 then ok, e = ok2, e2 end
		end
	end
	if ok then
		results.passed = results.passed + 1
	else
		results.failed = results.failed + 1
		results.failures[#results.failures + 1] = { name = fname, err = tostring(e) }
		io.write("F")
		return
	end
	io.write(".")
end

function R.install()
	_G.describe, _G.it = R.describe, R.it
	_G.before_each, _G.after_each = R.before_each, R.after_each
	_G.assert = A
end

function R.run_file(path)
	local chunk, e = loadfile(path)
	if not chunk then
		results.failed = results.failed + 1
		results.failures[#results.failures + 1] = { name = path, err = tostring(e) }
		return
	end
	local ok, e2 = pcall(chunk)
	if not ok then
		results.failed = results.failed + 1
		results.failures[#results.failures + 1] = { name = path, err = tostring(e2) }
	end
end

function R.report()
	io.write("\n")
	for _, f in ipairs(results.failures) do
		print("FAIL: " .. f.name)
		print("  " .. f.err:gsub("\n", "\n  "))
	end
	print(string.format("unit tests: %d passed, %d failed", results.passed, results.failed))
	return results.failed == 0
end

return R
