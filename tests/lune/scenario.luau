-- Checks the Studio scenario starting place in Lune: it builds, its scripts compile, it refuses
-- to build twice, and last-playable can save and restore it exactly.
-- Usage: lune run scenario.luau <folder with build.luau save.luau mark.luau restore.luau>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local dir = process.args[1]
local failures = 0
local function check(name, ok, detail)
	if ok then print("PASS " .. name) else
		failures += 1
		print("FAIL " .. name .. ": " .. tostring(detail))
	end
end

local game = roblox.Instance.new("DataModel")
local env = { game = game, Instance = roblox.Instance, Vector3 = roblox.Vector3,
	BrickColor = roblox.BrickColor, UDim2 = roblox.UDim2 }
local function run(name)
	return serde.decode("json", luau.load(fs.readFile(dir .. "/" .. name .. ".luau"),
		{ debugName = name, environment = env })())
end

local built = run("build")
check("builds the test obby", built.built == "TestObby", built.error)
check("refuses to build twice", run("build").error ~= nil)

local count, compiled = 0, 0
for _, inst in game:GetDescendants() do
	if inst:IsA("LuaSourceContainer") then
		count += 1
		local ok, err = pcall(luau.compile, inst.Source)
		if ok then compiled += 1 else print("  compile error in " .. inst.Name .. ": " .. tostring(err)) end
	end
end
check("all 4 scripts compile", count == 4 and compiled == 4, compiled .. "/" .. count)

local function snapshot()
	local lines = {}
	for _, inst in game:GetDescendants() do
		local p, inStore = inst, false
		while p do if p.Name == "LastPlayableCheckpoints" then inStore = true end p = p.Parent end
		-- Services appear when first asked for (GetService), so leave them out.
		if not inStore and inst.Parent ~= game then
			local line = inst:GetFullName() .. " " .. inst.ClassName
			if inst:IsA("BasePart") then line ..= " " .. tostring(inst.Position) end
			if inst:IsA("LuaSourceContainer") then line ..= " #" .. #inst.Source end
			table.insert(lines, line)
		end
	end
	table.sort(lines)
	return table.concat(lines, "\n")
end

local before = snapshot()
check("save", run("save").id == "cp-0001")
check("mark", run("mark").playable == true)
game:GetService("Workspace").TestObby:Destroy()
game:GetService("ServerScriptService").Coins.Source = "error('the agent broke this')"
local r = run("restore")
check("restore last playable", r.restored == "cp-0001", r.error)
local after = snapshot()
if after ~= before then
	local b, a = {}, {}
	for l in before:gmatch("[^\n]+") do b[l] = true end
	for l in after:gmatch("[^\n]+") do a[l] = true end
	for l in b do if not a[l] then print("  missing: " .. l) end end
	for l in a do if not b[l] then print("  extra: " .. l) end end
end
check("obby is back exactly", after == before)
local rig = game:GetService("Workspace").TestObby.MovingPlatform
check("platform weld and PrimaryPart point at live parts",
	rig.RailWeld.Part1 == rig.Rail and rig.PrimaryPart == rig.Base)

process.exit(if failures == 0 then 0 else 1)
