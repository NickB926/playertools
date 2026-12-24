-- DeathProf.lua (debug): after your next death, prints fps / worst frame for 12s and the
-- slowest respawn handlers (CharacterAdded / CharacterRemoving), to find the death lag.
local lp=game.Players.LocalPlayer local G=getgenv() if G.SB2DeathProfOn then return end G.SB2DeathProfOn=true G.SB2DeathProf={}
local function wrap(sig,name)
 local ok,cs=pcall(getconnections,sig) if not ok then return 0 end local n=0
 for _,c in ipairs(cs) do local f=c.Function if f then local src="?" pcall(function() src=debug.info(f,"s")..":"..debug.info(f,"l") end)
  pcall(function() c:Disable() end) n+=1
  sig:Connect(function(...) local t=os.clock() local ok2,err=pcall(f,...) local P=G.SB2DeathProf P[#P+1]={name=name,src=src,ms=(os.clock()-t)*1000,err=not ok2 and tostring(err) or nil} end) end end return n end
local a=wrap(lp.CharacterAdded,"Added") local r=wrap(lp.CharacterRemoving,"Removing")
local function arm(ch) local h=ch:WaitForChild("Humanoid",10) if not h then return end h.Died:Connect(function()
 local t0=os.clock() local frames,worst,total,slow=0,0,0,0 local conn conn=game:GetService("RunService").Heartbeat:Connect(function(dt) frames+=1 total+=dt if dt>0.1 then slow+=1 end if dt>worst then worst=dt end if os.clock()-t0>12 then conn:Disconnect()
  task.delay(1,function() local P=G.SB2DeathProf table.sort(P,function(x,y) return x.ms>y.ms end) local top={} for i=1,math.min(12,#P) do top[#top+1]=string.format("%s %s %.0fms%s",P[i].name,P[i].src:sub(-35),P[i].ms,P[i].err and (" ERR "..P[i].err:sub(1,60)) or "") end
  local s=string.format("[DeathProf] 12s after death: %d frames (%.0f fps), worst %.0fms, %d frames >100ms | slowest respawn handlers: %s",frames,frames/total,worst*1000,slow,table.concat(top," | "))
  print(s) pcall(appendfile,"PlayerTools/_deathprof.txt",os.date("%Y-%m-%d %H:%M:%S ")..s.."\n") G.SB2DeathProf={} end) end end) end) end
if lp.Character then task.spawn(arm,lp.Character) end lp.CharacterAdded:Connect(arm)
print("[DeathProf] armed — wrapped "..a.." CharacterAdded and "..r.." CharacterRemoving handlers; reports after your next death")
