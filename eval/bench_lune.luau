-- Scale check for last-playable inside Lune: how long save and restore take, and how much
-- each checkpoint grows the place file, for games of increasing size.
-- Usage: lune run eval/bench_lune.luau <folder with save.luau and restore-cp1.luau>
-- Lune timings are not Roblox Studio timings; place-file sizes use Lune's rbxl writer.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Instance = roblox.Instance
local dir = process.args[1]

local function run(game, cmd)
	local fn = luau.load(fs.readFile(dir .. "/" .. cmd .. ".luau"), {
		debugName = cmd, environment = { game = game, Instance = Instance },
	})
	return serde.decode("json", fn())
end

local function build(parts)
	local game = Instance.new("DataModel")
	local ws = game:GetService("Workspace")
	local models = math.max(1, parts // 50)
	for m = 1, models do
		local model = Instance.new("Model"); model.Name = "Model" .. m; model.Parent = ws
		for p = 1, 50 do
			local part = Instance.new("Part"); part.Name = "Part" .. p; part.Parent = model
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = model:FindFirstChild("Part1"); weld.Part1 = model:FindFirstChild("Part2")
		weld.Parent = model
	end
	local sss = game:GetService("ServerScriptService")
	for s = 1, math.max(1, parts // 500) do
		local script = Instance.new("Script"); script.Name = "Script" .. s
		script.Source = string.rep("-- gameplay code\n", 100); script.Parent = sss
	end
	return game
end

print("| parts | save (s) | restore (s) | place before (KB) | +1 checkpoint (KB) | +5 checkpoints (KB) |")
print("|---|---|---|---|---|---|")
for _, parts in { 1000, 5000, 20000, 50000 } do
	local game = build(parts)
	local base = #roblox.serializePlace(game)
	local t0 = os.clock()
	local saved = run(game, "save")
	local tSave = os.clock() - t0
	assert(saved.id == "cp-0001", saved.error)
	local one = #roblox.serializePlace(game)
	for _ = 1, 4 do run(game, "save") end
	local five = #roblox.serializePlace(game)
	t0 = os.clock()
	local r = run(game, "restore-cp1")
	local tRestore = os.clock() - t0
	assert(r.restored == "cp-0001", r.error)
	print(string.format("| %d | %.2f | %.2f | %d | %d | %d |", parts, tSave, tRestore,
		base // 1024, (one - base) // 1024, (five - base) // 1024))
end
