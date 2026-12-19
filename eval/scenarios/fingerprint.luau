--!nocheck
-- Read-only snapshot of the game, used by the tester to measure work lost in the Studio comparison.
-- It changes nothing. It does not use last-playable's code, so every arm is measured the same way.
--
-- Run it from Studio's command bar (View > Command Bar) while play is stopped: paste this whole
-- file and press Enter. It prints one line starting with {"fingerprint":1 ... in the Output
-- window. Copy that line into a .json file and compare two files with:
--     python3 eval/scenarios/score.py diff target.json after.json
--
-- What counts: every instance under the services below, except the Camera and last-playable's own
-- checkpoint store (ServerStorage.LastPlayableCheckpoints), so arm C is not charged for its backups.
-- Each instance is recorded as its class plus: position and size for parts, length and checksum of
-- the source for scripts, attributes, and the names of the objects that welds, constraints,
-- ObjectValues and models point at.

local SERVICES = { "Workspace", "Lighting", "ReplicatedFirst", "ReplicatedStorage",
	"ServerScriptService", "ServerStorage", "StarterGui", "StarterPack", "StarterPlayer",
	"Teams", "SoundService" }
local SCRIPTS = { Script = true, LocalScript = true, ModuleScript = true }
local REFS = { "Part0", "Part1", "Attachment0", "Attachment1", "PrimaryPart", "Adornee" }
local SKIP = { Camera = true }

local function read(inst, prop)
	local ok, v = pcall(function() return inst[prop] end)
	if ok then return v end
	return nil
end

local function num(n)
	return string.format("%.2f", n)
end

local function vec(v)
	return num(v.X) .. "," .. num(v.Y) .. "," .. num(v.Z)
end

-- Checksum of a string that gives the same answer in Studio and Lune.
local function checksum(s)
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 2147483629
	end
	return h
end

local function attrs(inst)
	local ok, all = pcall(function() return inst:GetAttributes() end)
	if not ok or type(all) ~= "table" then return "" end
	local keys = {}
	for k in pairs(all) do keys[#keys + 1] = k end
	table.sort(keys)
	local out = {}
	for _, k in ipairs(keys) do out[#out + 1] = k .. "=" .. tostring(all[k]) end
	return table.concat(out, ";")
end

local function signature(inst)
	local parts = { inst.ClassName }
	if inst:IsA("BasePart") then
		parts[#parts + 1] = "pos=" .. vec(inst.Position)
		parts[#parts + 1] = "size=" .. vec(inst.Size)
		parts[#parts + 1] = "anchored=" .. tostring(inst.Anchored)
	end
	if SCRIPTS[inst.ClassName] then
		local src = read(inst, "Source")
		if type(src) == "string" then
			parts[#parts + 1] = "src=" .. #src .. ":" .. checksum(src)
		end
	end
	for _, prop in ipairs(REFS) do
		local v = read(inst, prop)
		if typeof(v) == "Instance" then parts[#parts + 1] = prop .. "=" .. v:GetFullName() end
	end
	if inst.ClassName == "ObjectValue" then
		local v = read(inst, "Value")
		parts[#parts + 1] = "Value=" .. (v and v:GetFullName() or "nil")
	end
	local a = attrs(inst)
	if a ~= "" then parts[#parts + 1] = "attr=" .. a end
	return table.concat(parts, "|")
end

local items, paths = {}, {}
local counts = { instances = 0, scripts = 0 }

local function walk(inst, path)
	if SKIP[inst.ClassName] then return end
	if inst.Name == "LastPlayableCheckpoints" and inst.Parent and inst.Parent.ClassName == "ServerStorage" then
		return
	end
	if inst:IsA("Player") then return end
	local p = path .. "." .. inst.Name
	if items[p] == nil then
		items[p] = {}
		paths[#paths + 1] = p
	end
	table.insert(items[p], signature(inst))
	counts.instances = counts.instances + 1
	if SCRIPTS[inst.ClassName] then counts.scripts = counts.scripts + 1 end
	for _, child in ipairs(inst:GetChildren()) do walk(child, p) end
end

for _, name in ipairs(SERVICES) do
	local ok, svc = pcall(function() return game:GetService(name) end)
	if ok and svc then
		for _, child in ipairs(svc:GetChildren()) do walk(child, name) end
	end
end

-- The test obby's own counts, so a reader can see at a glance what survived.
local obby = game:GetService("Workspace"):FindFirstChild("TestObby")
for _, folder in ipairs({ "Stages", "Checkpoints", "Coins" }) do
	local f = obby and obby:FindFirstChild(folder)
	counts[string.lower(folder)] = f and #f:GetChildren() or 0
end

local function quote(s)
	s = string.gsub(s, "[%c\"\\]", function(c)
		if c == "\"" then return "\\\"" end
		if c == "\\" then return "\\\\" end
		return string.format("\\u%04x", string.byte(c))
	end)
	return "\"" .. s .. "\""
end

table.sort(paths)
local out = {}
for _, p in ipairs(paths) do
	local sigs = items[p]
	table.sort(sigs)
	local q = {}
	for i, s in ipairs(sigs) do q[i] = quote(s) end
	out[#out + 1] = quote(p) .. ":[" .. table.concat(q, ",") .. "]"
end
local countKeys = {}
for k in pairs(counts) do countKeys[#countKeys + 1] = k end
table.sort(countKeys)
local c = {}
for _, k in ipairs(countKeys) do c[#c + 1] = quote(k) .. ":" .. counts[k] end

local result = "{\"fingerprint\":1,\"counts\":{" .. table.concat(c, ",") .. "},\"items\":{"
	.. table.concat(out, ",") .. "}}"
print(result)
return result
