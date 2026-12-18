--!nocheck
-- last-playable: save and restore whole-game checkpoints inside Roblox Studio.
--
-- Runs through the official Roblox Studio MCP server's execute_luau tool. It is written in
-- the Lua 5.1 subset of Luau on purpose, so the same file runs in the offline tests.
--
-- Checkpoints are deep clones of the tracked services, kept inside the place file in
-- ServerStorage.LastPlayableCheckpoints. Scripts stored there never run. Saving the place
-- (Ctrl+S or File > Publish) keeps them with the game.

local LastPlayable = {}
LastPlayable.VERSION = "0.1.0"

LastPlayable.TRACKED = {
	"Workspace", "Lighting", "ReplicatedFirst", "ReplicatedStorage", "ServerScriptService",
	"ServerStorage", "StarterGui", "StarterPack", "StarterPlayer", "Teams", "SoundService",
}
LastPlayable.STORE = "LastPlayableCheckpoints"
LastPlayable.KEEP = 20 -- checkpoints kept in total; the newest playable one is never pruned
local NEVER_COPY = { Terrain = true, Camera = true }
local SCRIPT_CLASSES = { Script = true, LocalScript = true, ModuleScript = true }

-- Reference properties fixed up after cloning. Roblox's Clone() only remaps references that
-- stay inside one cloned subtree; a weld between two models, or an ObjectValue in
-- ReplicatedStorage pointing at a Workspace model, would otherwise point at the old copy.
-- Checked by class, so a game with 50,000 parts doesn't pay for failed property reads.
LastPlayable.REF_PROPS = {
	{ "ObjectValue", { "Value" } },
	{ "JointInstance", { "Part0", "Part1" } },
	{ "WeldConstraint", { "Part0", "Part1" } },
	{ "NoCollisionConstraint", { "Part0", "Part1" } },
	{ "Constraint", { "Attachment0", "Attachment1" } },
	{ "Beam", { "Attachment0", "Attachment1" } },
	{ "Trail", { "Attachment0", "Attachment1" } },
	{ "Model", { "PrimaryPart" } },
	{ "GuiBase3d", { "Adornee" } },
	{ "SurfaceGuiBase", { "Adornee" } },
	{ "BillboardGui", { "Adornee" } },
	{ "Highlight", { "Adornee" } },
	{ "Sound", { "SoundGroup" } },
}

local function service(game, name)
	local ok, svc = pcall(function() return game:GetService(name) end)
	if ok then return svc end
	return nil
end

local function store(game, create)
	local storage = service(game, "ServerStorage")
	local folder = storage:FindFirstChild(LastPlayable.STORE)
	if folder == nil and create then
		folder = Instance.new("Folder")
		folder.Name = LastPlayable.STORE
		folder:SetAttribute("Next", 1)
		folder.Parent = storage
	end
	return folder
end

local function waypoint(game, text)
	pcall(function() game:GetService("ChangeHistoryService"):SetWaypoint(text) end)
end

-- Clone each instance, then point references between any of the originals at the matching
-- copies. Returns the copies (nil where an instance is not Archivable), in input order.
local function cloneTogether(originals)
	local map = {}
	local copies = {}
	local function pair(orig, copy)
		map[orig] = copy
		local ok = orig:GetChildren()
		local ck = copy:GetChildren()
		local j = 1
		for i = 1, #ok do
			if ok[i].Archivable then
				if ck[j] then pair(ok[i], ck[j]) end
				j = j + 1
			end
		end
	end
	for i = 1, #originals do
		local orig = originals[i]
		local copy = nil
		if orig.Archivable then copy = orig:Clone() end
		copies[i] = copy
		if copy then pair(orig, copy) end
	end
	for _, copy in pairs(map) do
		for _, rule in ipairs(LastPlayable.REF_PROPS) do
			if copy:IsA(rule[1]) then
				for _, prop in ipairs(rule[2]) do
					local ok, target = pcall(function() return copy[prop] end)
					if ok and target ~= nil and map[target] ~= nil then
						pcall(function() copy[prop] = map[target] end)
					end
				end
			end
		end
	end
	return copies
end

local function skipped(child, folder)
	return child == folder or NEVER_COPY[child.ClassName] == true
end

-- Count instances, scripts and script source bytes below each root, skipping the store.
local function measure(roots, folder)
	local m = { instances = 0, scripts = 0, sourceBytes = 0 }
	local function walk(inst)
		m.instances = m.instances + 1
		if SCRIPT_CLASSES[inst.ClassName] then
			m.scripts = m.scripts + 1
			local ok, src = pcall(function() return inst.Source end)
			if ok and type(src) == "string" then m.sourceBytes = m.sourceBytes + #src end
		end
		local kids = inst:GetChildren()
		for i = 1, #kids do walk(kids[i]) end
	end
	for r = 1, #roots do
		local kids = roots[r]:GetChildren()
		for i = 1, #kids do
			if not skipped(kids[i], folder) then walk(kids[i]) end
		end
	end
	return m
end

local function liveRoots(game)
	local roots = {}
	for _, name in ipairs(LastPlayable.TRACKED) do
		local svc = service(game, name)
		if svc then roots[#roots + 1] = svc end
	end
	return roots
end

local function checkpointRoots(cp)
	local roots = {}
	for _, name in ipairs(LastPlayable.TRACKED) do
		local f = cp:FindFirstChild(name)
		if f then roots[#roots + 1] = f end
	end
	return roots
end

local function sorted(folder)
	local list = {}
	if folder == nil then return list end
	local kids = folder:GetChildren()
	for i = 1, #kids do
		if kids[i]:GetAttribute("Seq") ~= nil then list[#list + 1] = kids[i] end
	end
	table.sort(list, function(a, b) return a:GetAttribute("Seq") < b:GetAttribute("Seq") end)
	return list
end

local function describe(cp)
	return {
		id = cp.Name,
		label = cp:GetAttribute("Label") or "",
		playable = cp:GetAttribute("Playable") == true,
		createdAt = cp:GetAttribute("CreatedAt") or 0,
		instances = cp:GetAttribute("Instances") or 0,
		scripts = cp:GetAttribute("Scripts") or 0,
	}
end

local function find(game, id, wantPlayable)
	local list = sorted(store(game, false))
	if id ~= nil then
		for i = 1, #list do if list[i].Name == id then return list[i] end end
		return nil
	end
	for i = #list, 1, -1 do
		if not wantPlayable or list[i]:GetAttribute("Playable") == true then return list[i] end
	end
	return nil
end

local function prune(folder)
	local list = sorted(folder)
	local newestPlayable = nil
	for i = #list, 1, -1 do
		if list[i]:GetAttribute("Playable") == true then newestPlayable = list[i]; break end
	end
	local extra = #list - LastPlayable.KEEP
	local removed = 0
	for i = 1, #list do
		if extra <= 0 then break end
		if list[i] ~= newestPlayable then
			list[i]:Destroy()
			extra = extra - 1
			removed = removed + 1
		end
	end
	return removed
end

function LastPlayable.save(game, label)
	local folder = store(game, true)
	local seq = folder:GetAttribute("Next") or 1
	folder:SetAttribute("Next", seq + 1)
	local cp = Instance.new("Folder")
	cp.Name = string.format("cp-%04d", seq)
	cp:SetAttribute("Seq", seq)
	cp:SetAttribute("Label", label or "")
	cp:SetAttribute("Playable", false)
	cp:SetAttribute("CreatedAt", os.time())
	cp:SetAttribute("Version", LastPlayable.VERSION)
	local notCopied = {}
	local originals, holders, labels = {}, {}, {}
	for _, name in ipairs(LastPlayable.TRACKED) do
		local svc = service(game, name)
		if svc then
			local holder = Instance.new("Folder")
			holder.Name = name
			holder.Parent = cp
			local kids = svc:GetChildren()
			for i = 1, #kids do
				if not skipped(kids[i], folder) then
					originals[#originals + 1] = kids[i]
					holders[#originals] = holder
					labels[#originals] = name .. "." .. kids[i].Name
				end
			end
			if name == "Workspace" then
				local terrain = svc:FindFirstChildOfClass("Terrain")
				if terrain then
					local ok, region = pcall(function() return terrain:CopyRegion(terrain.MaxExtents) end)
					if ok and region then
						region.Name = "TerrainRegion"
						region.Parent = cp
					else
						notCopied[#notCopied + 1] = "Workspace.Terrain"
					end
				end
			end
		end
	end
	local copies = cloneTogether(originals)
	for i = 1, #originals do
		if copies[i] then copies[i].Parent = holders[i] else notCopied[#notCopied + 1] = labels[i] end
	end
	local m = measure(checkpointRoots(cp), nil)
	cp:SetAttribute("Instances", m.instances)
	cp:SetAttribute("Scripts", m.scripts)
	cp.Parent = folder
	local removed = prune(folder)
	waypoint(game, "last-playable: saved " .. cp.Name)
	local out = describe(cp)
	out.notCopied = notCopied
	out.pruned = removed
	return out
end

function LastPlayable.markPlayable(game, id)
	local cp = find(game, id, false)
	if cp == nil then return { error = "no checkpoint to mark; save one first" } end
	cp:SetAttribute("Playable", true)
	return describe(cp)
end

function LastPlayable.list(game)
	local list = sorted(store(game, false))
	local out = {}
	for i = #list, 1, -1 do out[#out + 1] = describe(list[i]) end
	return { checkpoints = out }
end

-- Compare the game now with a checkpoint (default: last playable, else latest).
function LastPlayable.diff(game, id)
	local cp = find(game, id, id == nil)
	if cp == nil and id == nil then cp = find(game, nil, false) end
	if cp == nil then return { error = "no checkpoint to compare with" } end
	local now = measure(liveRoots(game), store(game, false))
	local before = measure(checkpointRoots(cp), nil)
	return {
		against = cp.Name,
		playable = cp:GetAttribute("Playable") == true,
		instancesNow = now.instances, instancesThen = before.instances,
		scriptsNow = now.scripts, scriptsThen = before.scripts,
		sourceBytesNow = now.sourceBytes, sourceBytesThen = before.sourceBytes,
	}
end

-- Put a checkpoint back (default: the last playable one). Saves the current state first,
-- so a restore can itself be undone.
function LastPlayable.restore(game, id)
	local cp = find(game, id, id == nil)
	if cp == nil then
		if id ~= nil then return { error = "unknown checkpoint " .. tostring(id) } end
		return { error = "no playable checkpoint yet: playtest, then mark one playable" }
	end
	local target = cp.Name
	local safety = LastPlayable.save(game, "before restoring " .. target)
	cp = find(game, target, false)
	if cp == nil then return { error = "checkpoint " .. target .. " was pruned; raise KEEP" } end
	local folder = store(game, false)
	local stored, targets = {}, {}
	for _, name in ipairs(LastPlayable.TRACKED) do
		local svc = service(game, name)
		local saved = cp:FindFirstChild(name)
		if svc and saved then
			local kids = svc:GetChildren()
			for i = 1, #kids do
				local child = kids[i]
				if not skipped(child, folder) and child.Archivable then child:Destroy() end
			end
			local copies = saved:GetChildren()
			for i = 1, #copies do
				stored[#stored + 1] = copies[i]
				targets[#stored] = svc
			end
		end
	end
	local fresh = cloneTogether(stored)
	for i = 1, #stored do
		if fresh[i] then fresh[i].Parent = targets[i] end
	end
	local region = cp:FindFirstChild("TerrainRegion")
	local workspace = service(game, "Workspace")
	local terrain = workspace and workspace:FindFirstChildOfClass("Terrain")
	if region and terrain then
		pcall(function()
			terrain:Clear()
			terrain:PasteRegion(region, terrain.MaxExtents.Min, true)
		end)
	end
	waypoint(game, "last-playable: restored " .. target)
	return { restored = target, playable = cp:GetAttribute("Playable") == true, undoWith = safety.id }
end

-- Minimal JSON so results read the same in Studio and in tests.
local function encode(v)
	local t = type(v)
	if t == "table" then
		if #v > 0 or next(v) == nil then
			local parts = {}
			for i = 1, #v do parts[i] = encode(v[i]) end
			return "[" .. table.concat(parts, ",") .. "]"
		end
		local keys = {}
		for k in pairs(v) do keys[#keys + 1] = tostring(k) end
		table.sort(keys)
		local parts = {}
		for i = 1, #keys do parts[i] = encode(keys[i]) .. ":" .. encode(v[keys[i]]) end
		return "{" .. table.concat(parts, ",") .. "}"
	elseif t == "string" then
		return '"' .. v:gsub('[%c"\\]', function(c)
			return string.format("\\u%04x", string.byte(c))
		end) .. '"'
	elseif t == "number" or t == "boolean" then
		return tostring(v)
	end
	return "null"
end
LastPlayable.encode = encode

function LastPlayable.run(game, command, arg)
	local actions = {
		save = LastPlayable.save, mark = LastPlayable.markPlayable, list = LastPlayable.list,
		diff = LastPlayable.diff, restore = LastPlayable.restore,
	}
	local action = actions[command]
	if action == nil then return encode({ error = "unknown command " .. tostring(command) }) end
	local ok, result = pcall(action, game, arg)
	if not ok then return encode({ error = tostring(result) }) end
	return encode(result)
end

return LastPlayable
