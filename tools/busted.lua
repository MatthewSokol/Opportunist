-- A tiny busted-style runner for the specs in StandingOrders_Professional/Tests (the same API Mechanic's sandbox.test
-- provides): describe, it, and the assert functions the specs use. Results go to RESULTS.
RESULTS = { passed = 0, failed = 0, lines = {} }
local stack = {}

function describe(name, fn)
  stack[#stack + 1] = name
  fn()
  stack[#stack] = nil
end

function it(name, fn)
  local label = table.concat(stack, " > ") .. " > " .. name
  local ok, err = pcall(fn)
  if ok then
    RESULTS.passed = RESULTS.passed + 1
    RESULTS.lines[#RESULTS.lines + 1] = "pass  " .. label
  else
    RESULTS.failed = RESULTS.failed + 1
    RESULTS.lines[#RESULTS.lines + 1] = "FAIL  " .. label .. "\n        " .. tostring(err)
  end
end

local function fail(msg, level) error(msg, (level or 2) + 1) end
local function show(v) return type(v) == "string" and ("%q"):format(v) or tostring(v) end

local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

assert = setmetatable({
  equals = function(e, a) if e ~= a then fail("expected " .. show(e) .. ", got " .. show(a)) end end,
  not_equals = function(e, a) if e == a then fail("expected something other than " .. show(e)) end end,
  is_true = function(v) if v ~= true then fail("expected true, got " .. show(v)) end end,
  is_false = function(v) if v ~= false then fail("expected false, got " .. show(v)) end end,
  truthy = function(v) if not v then fail("expected a truthy value, got " .. show(v)) end end,
  falsy = function(v) if v then fail("expected a falsy value, got " .. show(v)) end end,
  is_nil = function(v) if v ~= nil then fail("expected nil, got " .. show(v)) end end,
  is_not_nil = function(v) if v == nil then fail("expected a value, got nil") end end,
  is_near = function(e, a, t) if math.abs(e - a) > t then fail("expected " .. e .. " +/- " .. t .. ", got " .. a) end end,
  match = function(p, s) if not tostring(s):match(p) then fail(show(s) .. " doesn't match " .. show(p)) end end,
  same = function(e, a) if not same(e, a) then fail("tables differ") end end,
  has_error = function(fn, p)
    local ok, err = pcall(fn)
    if ok then fail("expected an error") end
    if p and not tostring(err):match(p) then fail("error " .. show(err) .. " doesn't match " .. show(p)) end
  end,
}, { __call = function(_, v, msg) if not v then fail(msg or "assertion failed") end return v end })

-- require("Core.Names") loads StandingOrders_Professional/Core/Names.lua from MODULES (filled in by run.js), once.
local loaded = {}
function require(name)
  if loaded[name] ~= nil then return loaded[name] end
  local src = MODULES[name]
  if not src then error("module '" .. name .. "' not found in the addon folder", 2) end
  local chunk, err = load(src, "@" .. name:gsub("%.", "/") .. ".lua")
  if not chunk then error(err, 2) end
  local result = chunk(name)
  loaded[name] = result == nil and true or result
  return loaded[name]
end
