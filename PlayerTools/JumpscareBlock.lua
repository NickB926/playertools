--[[
	PlayerTools/JumpscareBlock.lua  (jumpscare-block-v1)

	Stops the Halloween "MemeJumpscare" trick (a random meme image + sound that fills the screen
	when you get tricked). The game clones a ScreenGui from the HalloweenEvents module's
	"Jumpscares" folder into PlayerGui with an "InitJumpscare" script inside it. This removes
	that ScreenGui the moment it arrives, before it can show, and also swaps the trick's
	function for one that only plays the NPC's laugh. Nothing else about tricks/treats changes.

	  getgenv().SB2JumpscareBlock.blocked   -- how many it has stopped
	  getgenv().SB2JumpscareBlock.unload()
]]
local G = getgenv()
local BUILD = 'jumpscare-block-v1'
if G.SB2JumpscareBlock and G.SB2JumpscareBlock.unload then
	pcall(G.SB2JumpscareBlock.unload)
end
local S = { build = BUILD, blocked = 0, patched = false }
G.SB2JumpscareBlock = S

local Players = game:GetService('Players')
local LP = Players.LocalPlayer
local pg = LP:WaitForChild('PlayerGui', 60)
local conns = {}

-- names of every jumpscare ScreenGui the game can clone
local names = {}
-- one name search per place it can be in; walking the whole game (160k things) froze it for 0.1-0.2 s each time
local ROOTS = { 'ReplicatedStorage', 'ReplicatedFirst', 'StarterGui', 'StarterPlayer', 'Players', 'Workspace' }
local function found(spread)
	local out = {}
	for _, root in ipairs(ROOTS) do
		out[#out + 1] = game:GetService(root):FindFirstChild('Jumpscares', true)
		if spread then
			task.wait()
		end
	end
	return out
end
local function learn(spread)
	for _, d in ipairs(found(spread)) do
		if d.Parent and d.Parent:FindFirstChild('InitJumpscare') then
			for _, j in ipairs(d:GetChildren()) do
				names[j.Name] = true
			end
			-- patch the trick itself (the module table is shared, so this sticks)
			if d.Parent:IsA('ModuleScript') and not S.patched then
				pcall(function()
					local mod = require(d.Parent)
					local t = type(mod) == 'table' and mod.Tricks and mod.Tricks.MemeJumpscare
					if t and type(t.Function) == 'function' then
						S.original = t.Function
						t.Function = function(npc, _, plr)
							pcall(function()
								npc:Emote(plr, 'Laugh')
							end)
							S.blocked += 1
						end
						S.patched = true
					end
				end)
			end
		end
	end
end
pcall(learn)

local function isJumpscare(g)
	return g:FindFirstChild('InitJumpscare') ~= nil or names[g.Name] == true
end
local function kill(g)
	pcall(function()
		if g:IsA('ScreenGui') then
			g.Enabled = false
		end
		local init = g:FindFirstChild('InitJumpscare')
		if init and init:IsA('BaseScript') then
			init.Enabled = false
		end
		g:Destroy()
	end)
	S.blocked += 1
end

if pg then
	for _, g in ipairs(pg:GetChildren()) do
		if isJumpscare(g) then
			kill(g)
		end
	end
	table.insert(conns, pg.ChildAdded:Connect(function(g)
		if isJumpscare(g) then
			kill(g)
		else
			-- InitJumpscare is parented before the gui, but check again a frame later just in case
			task.defer(function()
				if g.Parent == pg and isJumpscare(g) then
					kill(g)
				end
			end)
		end
	end))
end

-- the module may load later (e.g. after joining the Halloween place): re-learn once in a while
task.spawn(function()
	for _ = 1, 12 do
		if G.SB2JumpscareBlock ~= S or S.patched then
			break
		end
		task.wait(10)
		pcall(learn, true)
	end
end)

function S.unload()
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	conns = {}
	if S.patched and S.original then
		pcall(function()
			for _, d in ipairs(found()) do
				if d.Parent:IsA('ModuleScript') then
					local mod = require(d.Parent)
					mod.Tricks.MemeJumpscare.Function = S.original
				end
			end
		end)
	end
	S.patched = false
end

local n = 0
for _ in pairs(names) do
	n += 1
end
print(('[JumpscareBlock] loaded %s (%d jumpscare images known, trick patched: %s)'):format(BUILD, n, tostring(S.patched)))
return S
