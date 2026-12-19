-- Checks eval/scenarios/fingerprint.luau in Lune on the Studio scenario place: it reads the obby,
-- ignores last-playable's checkpoint store, sees deletions and script edits, and sees an exact restore.
-- Usage: lune run fingerprint.luau <folder with build.luau fingerprint.luau save.luau restore.luau> <out folder>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local dir, out = process.args[1], process.args[2]

local game = roblox.Instance.new("DataModel")
local env = { game = game, Instance = roblox.Instance, Vector3 = roblox.Vector3,
	BrickColor = roblox.BrickColor, UDim2 = roblox.UDim2, print = function() end }
local function run(name)
	return luau.load(fs.readFile(dir .. "/" .. name .. ".luau"), { debugName = name, environment = env })()
end

run("build")
fs.writeFile(out .. "/target.json", run("fingerprint"))
run("save")
fs.writeFile(out .. "/saved.json", run("fingerprint"))
game:GetService("Workspace").TestObby.Coins:Destroy()
game:GetService("ServerScriptService").Checkpoints.Source = "-- broken"
fs.writeFile(out .. "/broken.json", run("fingerprint"))
run("restore")
fs.writeFile(out .. "/restored.json", run("fingerprint"))
