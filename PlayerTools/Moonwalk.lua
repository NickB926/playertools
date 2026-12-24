-- PlayerTools/Moonwalk.lua: while moving, face the opposite way and play the run animation in reverse
local G=getgenv() if G.SB2Moonwalk then pcall(G.SB2Moonwalk.stop) end
local RS=game:GetService("RunService") local lp=game:GetService("Players").LocalPlayer local turned=false
local function step() local ch=lp.Character local h=ch and ch:FindFirstChildOfClass("Humanoid") local r=ch and ch:FindFirstChild("HumanoidRootPart") if not (h and r) then return end
 local v=r.AssemblyLinearVelocity local flat=Vector3.new(v.X,0,v.Z) local md=Vector3.new(h.MoveDirection.X,0,h.MoveDirection.Z)
 local dir = flat.Magnitude>4 and flat.Unit or (md.Magnitude>0.05 and md.Unit or nil)
 if dir then turned=true h.AutoRotate=false r.CFrame=CFrame.lookAt(r.Position,r.Position-dir)
 elseif turned then turned=false h.AutoRotate=true end
 local an=h:FindFirstChildOfClass("Animator") if an then for _,t in ipairs(an:GetPlayingAnimationTracks()) do if t.Animation and t.Animation.Name=="Running" and t.Speed>0 then t:AdjustSpeed(-t.Speed) end end end end
RS:BindToRenderStep("SB2Moonwalk",Enum.RenderPriority.Last.Value+100,step)
local M={c=RS.Heartbeat:Connect(step),c2=RS.Stepped:Connect(step)} G.SB2Moonwalk=M
function M.stop() M.c:Disconnect() M.c2:Disconnect() pcall(function() RS:UnbindFromRenderStep("SB2Moonwalk") end) local h=lp.Character and lp.Character:FindFirstChildOfClass("Humanoid") if h then h.AutoRotate=true end end
print("[Moonwalk] on")
