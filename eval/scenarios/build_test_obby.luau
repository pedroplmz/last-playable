--!nocheck
-- Builds the same small obby every time, as the starting place for the Studio comparison scenarios.
-- Pass this whole file to the Roblox Studio MCP tool execute_luau in an EMPTY baseplate place.
-- It refuses to run if Workspace already has a TestObby, so it never touches real work.
-- Contents: 12 stages, 3 checkpoints, 20 coins, a welded moving-platform rig, and 3 scripts:
-- coins + leaderstats (server), checkpoints (server), coin HUD (client).

local ws = game:GetService("Workspace")
if ws:FindFirstChild("TestObby") then
	return '{"error":"TestObby already exists; open an empty baseplate first"}'
end

local function part(name, parent, pos, size, color)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Position = pos
	p.Size = size
	p.BrickColor = BrickColor.new(color)
	p.Parent = parent
	return p
end

local obby = Instance.new("Model")
obby.Name = "TestObby"
obby.Parent = ws

local stages = Instance.new("Folder"); stages.Name = "Stages"; stages.Parent = obby
for i = 1, 12 do
	part("Stage" .. i, stages, Vector3.new(i * 12, 4 + i * 2, 0), Vector3.new(8, 1, 8), "Medium stone grey")
end

local checkpoints = Instance.new("Folder"); checkpoints.Name = "Checkpoints"; checkpoints.Parent = obby
for i, stage in ipairs({ 1, 5, 9 }) do
	local s = Instance.new("SpawnLocation")
	s.Name = "Checkpoint" .. i
	s.Anchored = true
	s.Neutral = true
	s.Size = Vector3.new(6, 1, 6)
	s.Position = Vector3.new(stage * 12, 5.5 + stage * 2, 0)
	s:SetAttribute("Order", i)
	s.Parent = checkpoints
end

local coins = Instance.new("Folder"); coins.Name = "Coins"; coins.Parent = obby
for i = 1, 20 do
	local stage = ((i - 1) % 12) + 1
	local c = part("Coin" .. i, coins, Vector3.new(stage * 12 + ((i % 3) - 1) * 2, 7 + stage * 2, 2),
		Vector3.new(1, 1, 1), "Bright yellow")
	c.CanCollide = false
	c:SetAttribute("Value", 1)
end

local rig = Instance.new("Model"); rig.Name = "MovingPlatform"; rig.Parent = obby
local base = part("Base", rig, Vector3.new(150, 30, 0), Vector3.new(8, 1, 8), "Bright blue")
local rail = part("Rail", rig, Vector3.new(150, 31, 4), Vector3.new(8, 1, 1), "Bright blue")
rig.PrimaryPart = base
local weld = Instance.new("WeldConstraint"); weld.Name = "RailWeld"
weld.Part0 = base; weld.Part1 = rail; weld.Parent = rig

local config = Instance.new("ModuleScript")
config.Name = "ObbyConfig"
config.Source = [[
return {
	coinValue = 1,
	respawnAtLastCheckpoint = true,
}
]]
config.Parent = game:GetService("ReplicatedStorage")

local sss = game:GetService("ServerScriptService")

local coinsScript = Instance.new("Script")
coinsScript.Name = "Coins"
coinsScript.Source = [[
local Players = game:GetService("Players")
local config = require(game:GetService("ReplicatedStorage"):WaitForChild("ObbyConfig"))

Players.PlayerAdded:Connect(function(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Parent = stats
	stats.Parent = player
end)

for _, coin in workspace.TestObby.Coins:GetChildren() do
	local taken = {}
	coin.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if not player or taken[player] then return end
		taken[player] = true
		player.leaderstats.Coins.Value += coin:GetAttribute("Value") or config.coinValue
		coin.Transparency = 1
	end)
end
]]
coinsScript.Parent = sss

local cpScript = Instance.new("Script")
cpScript.Name = "Checkpoints"
cpScript.Source = [[
local Players = game:GetService("Players")
local reached = {}

for _, cp in workspace.TestObby.Checkpoints:GetChildren() do
	cp.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if not player then return end
		local best = reached[player]
		if not best or cp:GetAttribute("Order") > best:GetAttribute("Order") then
			reached[player] = cp
			player.RespawnLocation = cp
		end
	end)
end

Players.PlayerRemoving:Connect(function(player) reached[player] = nil end)
]]
cpScript.Parent = sss

local gui = Instance.new("ScreenGui"); gui.Name = "CoinHUD"; gui.ResetOnSpawn = false
local label = Instance.new("TextLabel"); label.Name = "CoinLabel"
label.Size = UDim2.new(0, 200, 0, 40); label.Text = "Coins: 0"; label.Parent = gui
local hud = Instance.new("LocalScript"); hud.Name = "CoinHUDController"
hud.Source = [[
local player = game:GetService("Players").LocalPlayer
local label = script.Parent:WaitForChild("CoinLabel")
local coins = player:WaitForChild("leaderstats"):WaitForChild("Coins")
local function show() label.Text = "Coins: " .. coins.Value end
coins.Changed:Connect(show)
show()
]]
hud.Parent = gui
gui.Parent = game:GetService("StarterGui")

return '{"built":"TestObby","stages":12,"checkpoints":3,"coins":20,"scripts":4}'
