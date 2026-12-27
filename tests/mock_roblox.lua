-- A small stand-in for the parts of the Roblox engine API that last_playable.luau uses.
-- It follows the documented semantics the tests rely on:
--   * Clone() returns nil when Archivable is false, and skips non-archivable descendants.
--   * Destroy() detaches an instance and locks its Parent.
--   * Setting Parent moves an instance; GetChildren() keeps insertion order.
--   * Clone() remaps reference properties (Part0, Value, ...) that point inside the cloned
--     subtree to the matching copy; references to anything outside stay as they were.
-- It is not Roblox. Real Clone() details, Terrain limits and Team Create are not modelled.

local Mock = {}
local Props = {}
local Instance_mt = {}

local function new(className)
	local inst = setmetatable({}, Instance_mt)
	Props[inst] = {
		Name = className, ClassName = className, Parent = nil, Archivable = true,
		children = {}, attrs = {}, refs = {}, destroyed = false, cells = nil,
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

-- Just enough of the class tree for the classes the tests use.
local SUPER = {
	Weld = "JointInstance", Motor6D = "JointInstance", RopeConstraint = "Constraint",
	HingeConstraint = "Constraint", SelectionBox = "GuiBase3d", SurfaceGui = "SurfaceGuiBase",
}
function methods:IsA(className)
	local c = Props[self].ClassName
	while c do
		if c == className then return true end
		c = SUPER[c]
	end
	return className == "Instance"
end

function methods:SetAttribute(k, v) Props[self].attrs[k] = v end
function methods:GetAttribute(k) return Props[self].attrs[k] end

local function copyTree(inst, map)
	local p = Props[inst]
	if not p.Archivable then return nil end
	local copy = new(p.ClassName)
	map[inst] = copy
	local q = Props[copy]
	q.Name = p.Name
	q.Source = p.Source
	q.Value = p.Value
	q.cells = p.cells
	for k, v in pairs(p.attrs) do q.attrs[k] = v end
	for k, v in pairs(p.refs) do q.refs[k] = v end
	for _, c in ipairs(p.children) do
		local cc = copyTree(c, map)
		if cc then cc.Parent = copy end
	end
	return copy
end

function methods:Clone()
	local map = {}
	local copy = copyTree(self, map)
	for _, c in pairs(map) do
		local refs = Props[c].refs
		for k, v in pairs(refs) do
			if map[v] then refs[k] = map[v] end
		end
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
	if p.refs[key] ~= nil then return p.refs[key] end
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
	elseif type(value) == "table" and Props[value] ~= nil then
		p.refs[key] = value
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

local function path(x)
	local parts = {}
	while x ~= nil do
		local p = Props[x]
		if p.destroyed then return "<destroyed " .. p.Name .. ">" end
		table.insert(parts, 1, p.Name)
		x = p.Parent
	end
	if parts[1] ~= "Game" then return "<detached>" end
	return table.concat(parts, ".")
end
Mock.path = path

-- Deterministic text dump of a subtree, for equality checks in tests. References are shown
-- as the full path of their target, so a restore that leaves a weld pointing at a dead or
-- stored copy shows up as a difference.
function Mock.dump(inst, skipName)
	local lines = {}
	local function walk(x, depth)
		local p = Props[x]
		if p.Name == skipName then return end
		local line = string.rep("  ", depth) .. p.ClassName .. " " .. p.Name
		if p.Source ~= nil then line = line .. " src=" .. p.Source end
		if p.cells ~= nil then line = line .. " cells=" .. table.concat(p.cells, ",") end
		local keys = {}
		for k in pairs(p.refs) do keys[#keys + 1] = k end
		table.sort(keys)
		for _, k in ipairs(keys) do line = line .. " " .. k .. "->" .. path(p.refs[k]) end
		lines[#lines + 1] = line
		for _, c in ipairs(p.children) do walk(c, depth + 1) end
	end
	walk(inst, 0)
	return table.concat(lines, "\n")
end

return Mock
