-- A small stand-in for the parts of the Roblox engine API that last_playable.luau uses.
-- It follows the documented semantics the tests rely on:
--   * Clone() returns nil when Archivable is false, and skips non-archivable descendants.
--   * Destroy() detaches an instance and locks its Parent.
--   * Setting Parent moves an instance; GetChildren() keeps insertion order.
-- It is not Roblox. Behaviour it does not model is listed in eval/README.md.

local Mock = {}
local Props = {}
local Instance_mt = {}

local function new(className)
	local inst = setmetatable({}, Instance_mt)
	Props[inst] = {
		Name = className, ClassName = className, Parent = nil, Archivable = true,
		children = {}, attrs = {}, destroyed = false, cells = nil,
	}
	if className == "Script" or className == "LocalScript" or className == "ModuleScript" then
		Props[inst].Source = ""
	end
	return inst
end

local function detach(inst)
	local p = Props[inst]
	if p.Parent then
		local siblings = Props[p.Parent].children
		for i = #siblings, 1, -1 do
			if siblings[i] == inst then table.remove(siblings, i) end
		end
	end
	p.Parent = nil
end

local methods = {}

function methods:GetChildren()
	local copy = {}
	for i, c in ipairs(Props[self].children) do copy[i] = c end
	return copy
end

function methods:FindFirstChild(name)
	for _, c in ipairs(Props[self].children) do
		if Props[c].Name == name then return c end
	end
	return nil
end

function methods:FindFirstChildOfClass(className)
	for _, c in ipairs(Props[self].children) do
		if Props[c].ClassName == className then return c end
	end
	return nil
end

function methods:SetAttribute(k, v) Props[self].attrs[k] = v end
function methods:GetAttribute(k) return Props[self].attrs[k] end

function methods:Clone()
	local p = Props[self]
	if not p.Archivable then return nil end
	local copy = new(p.ClassName)
	local q = Props[copy]
	q.Name = p.Name
	q.Source = p.Source
	q.Value = p.Value
	q.cells = p.cells
	for k, v in pairs(p.attrs) do q.attrs[k] = v end
	for _, c in ipairs(p.children) do
		local cc = c:Clone()
		if cc then cc.Parent = copy end
	end
	return copy
end

function methods:Destroy()
	local p = Props[self]
	for _, c in ipairs(self:GetChildren()) do c:Destroy() end
	detach(self)
	p.destroyed = true
end

function methods:GetService(name)
	local svc = self:FindFirstChild(name)
	if svc == nil then error("'" .. name .. "' is not a valid Service name", 2) end
	return svc
end

-- Terrain, reduced to a list of voxel "cells".
function methods:CopyRegion(_)
	local region = new("TerrainRegion")
	local cells = {}
	for i, v in ipairs(Props[self].cells or {}) do cells[i] = v end
	Props[region].cells = cells
	return region
end
function methods:Clear() Props[self].cells = {} end
function methods:PasteRegion(region, _, _)
	local cells = {}
	for i, v in ipairs(Props[region].cells or {}) do cells[i] = v end
	Props[self].cells = cells
end

-- ChangeHistoryService
function methods:SetWaypoint(text)
	local list = Props[self].waypoints or {}
	list[#list + 1] = text
	Props[self].waypoints = list
end

Instance_mt.__index = function(inst, key)
	local m = methods[key]
	if m then return m end
	local p = Props[inst]
	if key == "MaxExtents" then return { Min = "min", Max = "max" } end
	if key == "Cells" then return p.cells end
	if key == "Waypoints" then return p.waypoints end
	if p[key] ~= nil then return p[key] end
	return methods.FindFirstChild(inst, key) -- Roblox lets you index a child by name
end

Instance_mt.__newindex = function(inst, key, value)
	local p = Props[inst]
	if key == "Parent" then
		if p.destroyed then error("The Parent property of " .. p.Name .. " is locked", 2) end
		detach(inst)
		if value ~= nil then
			p.Parent = value
			table.insert(Props[value].children, inst)
		end
	elseif key == "Cells" then
		p.cells = value
	else
		p[key] = value
	end
end

Mock.Instance = { new = new }

-- A DataModel with the services the module tracks, plus a Terrain and a Camera.
function Mock.game()
	local game = new("DataModel")
	Props[game].Name = "Game"
	local services = {
		"Workspace", "Lighting", "ReplicatedFirst", "ReplicatedStorage", "ServerScriptService",
		"ServerStorage", "StarterGui", "StarterPack", "StarterPlayer", "Teams", "SoundService",
		"ChangeHistoryService",
	}
	for _, name in ipairs(services) do
		local s = new(name)
		s.Parent = game
	end
	local ws = game:GetService("Workspace")
	local terrain = new("Terrain")
	terrain.Name = "Terrain"
	terrain.Cells = { "grass", "water" }
	terrain.Parent = ws
	local camera = new("Camera")
	camera.Name = "Camera"
	camera.Parent = ws
	return game
end

-- Deterministic text dump of a subtree, for equality checks in tests.
function Mock.dump(inst, skipName)
	local lines = {}
	local function walk(x, depth)
		local p = Props[x]
		if p.Name == skipName then return end
		local line = string.rep("  ", depth) .. p.ClassName .. " " .. p.Name
		if p.Source ~= nil then line = line .. " src=" .. p.Source end
		if p.cells ~= nil then line = line .. " cells=" .. table.concat(p.cells, ",") end
		lines[#lines + 1] = line
		for _, c in ipairs(p.children) do walk(c, depth + 1) end
	end
	walk(inst, 0)
	return table.concat(lines, "\n")
end

return Mock
