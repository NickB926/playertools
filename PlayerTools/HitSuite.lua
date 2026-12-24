if game:GetService('Players').LocalPlayer.Name~='NickB926' then return end
local G=getgenv()
if G.SB2HitSuiteRunning then print('HRS already running') return end
G.SB2HitSuiteRunning=true G.SB2HitSuiteStop=false
local lp=game:GetService('Players').LocalPlayer
local RS=game.ReplicatedStorage
local P=RS.Profiles[lp.Name]
local Items=RS.Database.Items
local A=require(RS.CardinalClient.MainModule.Services.Actions)
local C=require(RS.CardinalClient.MainModule.Services.Combat)
local Run=game:GetService('RunService')
local swing
for _,v in pairs(A) do if type(v)=='function' then local ok,env=pcall(getfenv,v) if ok and type(env)=='table' and type(rawget(env,'Swing'))=='function' then swing=rawget(env,'Swing') break end end end
local IDX=6
local dummy=workspace.Mobs:FindFirstChild('Iris Dominus Dummy')
local RESULTS='PlayerTools/hit_suite.csv'
writefile(RESULTS,'style,pack,burst,secs,anims,sent,registered,best10_sent,best10_reg,gap,anim_lens,dist\n')
local origR,origL=P.Equip.Right.Value,P.Equip.Left.Value
local origAnim={} for _,c in ipairs(P.AnimSettings:GetChildren()) do origAnim[c.Name]=c.Value end
local function itemById(id) for _,it in ipairs(P.Inventory:GetChildren()) do if it.Value==id then return it end end end
local function classOf(it) local db=Items:FindFirstChild(it.Name) local c=db and db:FindFirstChild('Class') return c and c.Value end
local function findItems(class,n)
  local r={} for _,it in ipairs(P.Inventory:GetChildren()) do
    if classOf(it)==class then r[#r+1]=it if #r>=n then break end end end
  return r
end
local function equip(it,side) return pcall(function() return RS.Function:InvokeServer('Equipment',{'EquipWeapon',it,side}) end) end
local function unequip(it) return pcall(function() return RS.Function:InvokeServer('Equipment',{'Unequip',it}) end) end
local function setPack(class,pack)
  local sv=P.AnimSettings:FindFirstChild(class) if not sv then return end
  local cur=sv.Value
  if pack=='' then if cur~='' then RS.Event:FireServer('CashShop',{'SetAnimPack',cur}) end
  elseif cur~=pack then RS.Event:FireServer('CashShop',{'SetAnimPack',pack}) end
  local t=os.clock() while os.clock()-t<3 and sv.Value~=pack do task.wait(0.1) end
end
local function style() local s='?' pcall(function() s=C.CalculateCombatStyle(true) end) return s end
local function waitStyle(want) local t=os.clock() while os.clock()-t<6 do if style()==want then task.wait(1) return true end task.wait(0.2) end return false end
local function best(ts) local b=0 for i=1,#ts do local n=0 for j=i,#ts do if ts[j]-ts[i]<10 then n+=1 else break end end b=math.max(b,n) end return b end
local function runTest(label,pack,burst,secs)
  local char=lp.Character local hrp=char and char:FindFirstChild('HumanoidRootPart')
  if not (hrp and dummy and dummy.Parent) then return 'no char/dummy' end
  local hp=dummy.Entity.Health
  local deals,drops,anims,lens={}, {}, {}, {}
  local oD=C.DealDamage
  C.DealDamage=function(t,...) if t==dummy then deals[#deals+1]=os.clock() end return oD(t,...) end
  local last=hp.Value
  local hc=hp.Changed:Connect(function(v) if v<last then drops[#drops+1]=os.clock() end last=v end)
  local ac=char.Humanoid.Animator.AnimationPlayed:Connect(function(t) if t.Priority==Enum.AnimationPriority.Action2 then anims[#anims+1]=os.clock() task.delay(0.1,function() lens[string.format('%.2f',t.Length)]=true end) end end)
  local function zero() if type(debug.getupvalue(swing,IDX))=='number' and debug.getupvalue(swing,IDX)~=0 then debug.setupvalue(swing,IDX,0) end end
  zero() task.wait(0.8) zero()
  local pre if not burst then pre=Run.PreRender:Connect(zero) end
  local on,live=true,0
  local hb=Run.Heartbeat:Connect(function()
    if not burst then zero() end
    if not on or live>=4 then return end
    local pos=dummy.HumanoidRootPart.Position hrp.CFrame=CFrame.lookAt(hrp.Position,Vector3.new(pos.X,hrp.Position.Y,pos.Z))
    live+=1 task.spawn(function() pcall(swing) live-=1 end)
  end)
  local t0=os.clock()
  while os.clock()-t0<secs and not G.SB2HitSuiteStop do task.wait(0.2) end
  on=false hb:Disconnect() task.wait(1.5) if pre then pre:Disconnect() end
  C.DealDamage=oD hc:Disconnect() ac:Disconnect()
  local gap=0
  if burst then local s,n=0,0 for i=math.max(2,#deals-10),#deals do s+=deals[i]-deals[i-1] n+=1 end gap=n>0 and s/n or 0
  else local s,n=0,0 for i=2,#deals do s+=deals[i]-deals[i-1] n+=1 end gap=n>0 and s/n or 0 end
  local L={} for k in pairs(lens) do L[#L+1]=k end table.sort(L)
  local dist=(dummy.HumanoidRootPart.Position-hrp.Position).Magnitude
  local row=table.concat({label,pack=='' and 'None' or pack,burst and 'full' or 'none',secs,#anims,#deals,#drops,best(deals),best(drops),string.format('%.3f',gap),table.concat(L,' '),string.format('%.1f',dist)},',')
  appendfile(RESULTS,row..'\n')
  print('HRS '..row)
  return nil
end
local one=findItems('1HSword',2)
local plans={
  {style='SingleSword', class='SingleSword', pack='Noble',     right=function() return one[1] end},
  {style='DualWield',   class='DualWield',   pack='Vigilante', right=function() return one[1] end, left=function() return one[2] end},
  {style='SwordShield', class=nil,           pack=nil,         right=function() return one[1] end, left=function() return findItems('Shield',1)[1] end},
  {style='2HSword',     class='2HSword',     pack='Berserker', right=function() return findItems('2HSword',1)[1] end},
  {style='Katana',      class='Katana',      pack='Ninja',     right=function() return findItems('Katana',1)[1] end},
  {style='Rapier',      class='Rapier',      pack='SwissSabre',right=function() return findItems('Rapier',1)[1] end},
  {style='Spear',       class='Spear',       pack='Swiftstrike',right=function() return findItems('Spear',1)[1] end},
  {style='Scythe',      class='Scythe',      pack='Reaper',    right=function() return findItems('Scythe',1)[1] end},
}
local SECS=20
task.spawn(function()
  local ok,err=pcall(function()
    for _,pl in ipairs(plans) do
      if G.SB2HitSuiteStop then break end
      local curL=itemById(P.Equip.Left.Value) if curL then unequip(curL) task.wait(0.8) end
      local r=pl.right() if not r then print('HRS skip '..pl.style..': no right item') continue end
      if P.Equip.Right.Value~=r.Value then equip(r,'Right') task.wait(1) end
      if pl.left then local l=pl.left() if not l then print('HRS skip '..pl.style..': no left item') continue end equip(l,'Left') task.wait(1) end
      if not waitStyle(pl.style) then print('HRS skip '..pl.style..': style is '..style()) continue end
      local packs = pl.pack and {'',pl.pack} or {''}
      for _,pk in ipairs(packs) do
        if pl.class then setPack(pl.class,pk) task.wait(0.5) end
        for _,b in ipairs({false,true}) do
          if G.SB2HitSuiteStop then break end
          local e=runTest(pl.style,pk,b,SECS) if e then print('HRS error '..e) G.SB2HitSuiteStop=true break end
        end
      end
    end
  end)
  if not ok then print('HRS crashed: '..tostring(err)) end
  pcall(function()
    local curL=itemById(P.Equip.Left.Value) if curL then unequip(curL) task.wait(0.8) end
    local r=itemById(origR) if r then equip(r,'Right') task.wait(1) end
    if origL~=0 then local l=itemById(origL) if l then equip(l,'Left') task.wait(1) end end
    for class,v in pairs(origAnim) do setPack(class,v) end
  end)
  local a={} for _,c in ipairs(P.AnimSettings:GetChildren()) do if c.Value~='' then a[#a+1]=c.Name..'='..c.Value end end
  print(('HRS DONE restored R=%s (want %s) L=%s (want %s) packs: %s'):format(tostring(P.Equip.Right.Value),tostring(origR),tostring(P.Equip.Left.Value),tostring(origL),table.concat(a,', ')))
  G.SB2HitSuiteRunning=false
end)
print('HRS started: '..#plans..' loadouts, '..SECS..'s per run')