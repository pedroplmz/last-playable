-- Runs the execute_luau chunks from command.py inside Lune, against Lune's implementation
-- of the Roblox instance model (rbx-dom), including a save and reload of a real .rbxl file.
-- Usage: lune run roundtrip.luau <folder with save.luau mark.luau diff.luau restore.luau list.luau>
-- Prints one line per check, "PASS name" or "FAIL name: detail", and exits 1 on any failure.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Instance = roblox.Instance

local dir = process.args[1]
local failures = 0
local function check(name, ok, detail)
	if ok then print("PASS " .. name) else
		failures += 1
		print("FAIL " .. name .. ": " .. tostring(detail))
	end
end

local function run(game, cmd)
	local fn = luau.load(fs.readFile(dir .. "/" .. cmd .. ".luau"), {
		debugName = cmd, environment = { game = game, Instance = Instance },
	})
	return serde.decode("json", fn())
end

local function pathOf(inst)
	local parts = {}
	while inst and inst.ClassName ~= "DataModel" do
		table.insert(parts, 1, inst.Name)
		inst = inst.Parent
	end
	return if inst then table.concat(parts, ".") else "<detached>"
end

-- Text dump of the tracked services with reference targets shown as paths.
local function dump(game)
	local lines = {}
	local function walk(x, depth)
		if x.Name == "LastPlayableCheckpoints" then return end
		local line = string.rep("  ", depth) .. x.ClassName .. " " .. x.Name
		if x:IsA("LuaSourceContainer") then line ..= " src=" .. x.Source end
		for _, prop in { "Part0", "Part1", "PrimaryPart", "Value", "Attachment0", "Attachment1" } do
			local ok, v = pcall(function() return x[prop] end)
			if ok and typeof(v) == "Instance" then line ..= " " .. prop .. "->" .. pathOf(v) end
		end
		table.insert(lines, line)
		for _, c in x:GetChildren() do walk(c, depth + 1) end
	end
	for _, name in { "Workspace", "ServerScriptService", "ReplicatedStorage", "StarterGui" } do
		walk(game:GetService(name), 0)
	end
	return table.concat(lines, "\n")
end

local game = Instance.new("DataModel")
local ws = game:GetService("Workspace")
local map = Instance.new("Model"); map.Name = "Map"; map.Parent = ws
for i = 1, 5 do local p = Instance.new("Part"); p.Name = "Platform" .. i; p.Parent = map end
local car = Instance.new("Model"); car.Name = "Car"; car.Parent = ws
local body = Instance.new("Part"); body.Name = "Body"; body.Parent = car
car.PrimaryPart = body
local weld = Instance.new("WeldConstraint"); weld.Name = "ToPlatform"
weld.Part0 = body; weld.Part1 = map.Platform2; weld.Parent = car
local a0 = Instance.new("Attachment"); a0.Name = "A0"; a0.Parent = body
local a1 = Instance.new("Attachment"); a1.Name = "A1"; a1.Parent = map.Platform4
local rope = Instance.new("RopeConstraint"); rope.Name = "Tow"
rope.Attachment0 = a0; rope.Attachment1 = a1; rope.Parent = car
local motor = Instance.new("Motor6D"); motor.Name = "Spin"
motor.Part0 = body; motor.Part1 = map.Platform5; motor.Parent = car
local sss = game:GetService("ServerScriptService")
local s = Instance.new("Script"); s.Name = "RoundManager"; s.Source = "print('round')"; s.Parent = sss
local rs = game:GetService("ReplicatedStorage")
local ref = Instance.new("ObjectValue"); ref.Name = "SpawnCar"; ref.Value = car; ref.Parent = rs
local gui = Instance.new("ScreenGui"); gui.Name = "HUD"; gui.Parent = game:GetService("StarterGui")

local before = dump(game)

local saved = run(game, "save")
check("save returns a checkpoint", saved.id == "cp-0001", saved.error or saved.id)
check("save counts scripts", saved.scripts == 1, saved.scripts)
check("mark playable", run(game, "mark").playable == true)

-- Save the place as a real .rbxl file and load it back, as Studio would on reopen.
local bytes = roblox.serializePlace(game)
game = roblox.deserializePlace(bytes)
check("checkpoints survive a place-file save and reload",
	game:GetService("ServerStorage"):FindFirstChild("LastPlayableCheckpoints") ~= nil)
check("reloaded game matches", dump(game) == before)

-- The agent wrecks the game.
for _, name in { "Workspace", "ServerScriptService", "ReplicatedStorage", "StarterGui" } do
	for _, c in game:GetService(name):GetChildren() do
		if not c:IsA("Terrain") and not c:IsA("Camera") then c:Destroy() end
	end
end
local d = run(game, "diff")
check("diff sees deleted scripts", d.scriptsThen == 1 and d.scriptsNow == 0, serde.encode("json", d))

local r = run(game, "restore")
check("restore picks last playable", r.restored == "cp-0001", r.error or r.restored)
local after = dump(game)
check("restored game equals the original, links included", after == before,
	"\n--- before\n" .. before .. "\n--- after\n" .. after)
check("weld points at the live platform",
	game:GetService("Workspace").Car.ToPlatform.Part1 == game:GetService("Workspace").Map.Platform2)

local live = game:GetService("Workspace")
check("rope and motor point at live objects",
	live.Car.Tow.Attachment1 == live.Map.Platform4.A1 and live.Car.Spin.Part1 == live.Map.Platform5)
local undo = run(game, "restore-bad")
check("unknown id is a plain error", undo.error ~= nil)

process.exit(if failures == 0 then 0 else 1)
