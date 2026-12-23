-- Run from the repository root with Lua 5.1. No test framework required.
local suites = {"core", "paladin", "scanner", "casting", "downranking"}
local direct = arg[0]:match("([^/\\]+)_test%.lua$")
local filter = arg[1]
if direct and direct ~= "assistant" then
    filter = filter and (direct .. "." .. filter) or direct
end
local list = filter == "--list"
local passed, failed = 0, 0

-- Compile each scenario with its own globals, including the mock WoW APIs,
-- addon namespace, saved variables, clock and local helpers in the suite.
local function loadSuite(path, withMocks)
    local env = setmetatable({SUITE_LOADER=true}, {__index=_G})
    env._G = env
    if withMocks then
        setfenv(assert(loadfile("tests/mock_wow.lua")), env)()
    end
    return setfenv(assert(loadfile(path)), env)()
end

for _,suite in ipairs(suites) do
    local path = "tests/" .. suite .. "_test.lua"
    if list or not filter or filter == suite or filter:match("^([^.]+)%.") == suite then
        local names = {}
        for name in pairs(loadSuite(path, false)) do names[#names+1] = name end
        table.sort(names)
        for _,name in ipairs(names) do
            local id = suite .. "." .. name
            if list then
                print(id)
            elseif not filter or filter == suite or filter == id then
                local ok, err = xpcall(function()
                    loadSuite(path, true)[name]()
                end, debug.traceback)
                if ok then
                    passed = passed + 1
                    print("PASS " .. id)
                else
                    failed = failed + 1
                    print("FAIL " .. id .. "\n" .. err)
                end
            end
        end
    end
end

if list then return end
if passed + failed == 0 then
    io.stderr:write("No matching tests. Use lua tests/run.lua --list\n")
    os.exit(2)
end
print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
