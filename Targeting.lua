local _,R=...
local ground={}
local helpful={}
local casterOnly={}
local animalForms={bear=true,cat=true,prowl=true,travel=true,water=true,moonkin=true}
-- Visual cue only. A caster heal remains usable from an animal form.
function R.inheritedCaster(form,source,a)
 return R.class=="DRUID" and source=="Base" and animalForms[form] and a and a.kind=="spell" and casterOnly[a.id]
end
-- Known friendly casts share the regular secure spell + unit route.
-- Include dispels even if the client's helpful-spell query is unavailable.
local heals={2061,2060,2050,2054,139,17,596,2006,47540,20473,19750,635,633,1022,7328,331,8004,1064,2008,774,8936,5185,18562,20484,1126,
 2782,8946,2893,475,1152,4987,527,988,528,552,526,2870,
 -- Forever Penance heals or deals damage. Only an active raid cursor forces an ally.
 402174,1240720,1240721,1316995}
local fields={10,2120,5740,16914,1510,1543,30283,32375,43265,62618,73920,6544,1725,116011,190356,152280,61882,88747,113724}
function R.classify()
 if R.class=="DRUID" then
  local names={}
  for _,id in ipairs({5185,774,8936,18562,740,20484,2782,8946,2893}) do
   local n=R.spell(id)
   if n then names[n]=true end
  end
  for _,row in pairs(R.db.sets.Base) do
   for _,a in pairs(row) do
    if a.kind=="spell" then casterOnly[a.id]=names[R.spell(a.id)] end
   end
  end
 end
 for _,id in ipairs(fields) do
  local n=R.spell(id)
  if n then ground[n]=true end
 end
 for _,id in ipairs(heals) do
  helpful[id]=true
  local n=R.spell(id)
  if n then helpful[n]=true end
 end
end
function R.aim(a)
 if a.aim and a.aim~="Auto" then return a.aim end
 local n=R.spell(a.id)
 if ground[n] then return "Cursor" end
 if helpful[a.id] or helpful[n] or R.safe(C_Spell and C_Spell.IsSpellHelpful,a.id) or R.safe(IsHelpfulSpell,n) then return "Ally" end
 return "Normal"
end

-- Only a definite "out of range" should paint an icon red. An unknown
-- answer (no target, no range check, or unavailable data) is neutral.
function R.outOfRange(a,spell,item,slot)
 local h=R.hub
 local unit="target"
 if spell then
  if a.kind=="spell" then
   local aim=R.aim(a)
   if aim=="Cursor" then return false end
   if aim=="Ally" and h:GetAttribute("cursor") then unit=h:GetAttribute("picked") end
  end
 elseif slot and slot>0 then
  local kind,id=R.safe(GetActionInfo,slot)
  if kind=="spell" and id then
   local route=h:GetAttribute("nativeSpell"..id)
   if route=="H" and h:GetAttribute("cursor") then
    spell=id unit=h:GetAttribute("picked")
   elseif route and route~="H" then return false end
  end
 elseif not item or R.locked() then
  -- Forever protects the item range API in combat.
  return false
 end
 if not unit or not R.safe(UnitExists,unit) then return false end
 local answer
 if spell then
  if C_Spell and C_Spell.IsSpellInRange then
   answer=R.safe(C_Spell.IsSpellInRange,spell,unit)
  elseif IsSpellInRange then
   local name=type(spell)=="string" and spell or R.spell(spell)
   if name then answer=R.safe(IsSpellInRange,name,unit) end
  end
 elseif item then
  answer=R.safe(C_Item and C_Item.IsItemInRange or IsItemInRange,item,unit)
 else
  answer=R.safe(IsActionInRange,slot)
 end
 return answer==false or answer==0
end

-- Map real frame positions to a small directional graph. No protected frame is moved.
local function unitOf(f)
 if not f or not f.IsVisible or not f:IsVisible() then return end
 local u=f.displayedUnit or f.unit or f:GetAttribute("unit")
 if not (issecretvalue and issecretvalue(u)) then return u end
end
-- The player can have both a party row and a separate portrait. Resolve
-- the live row first, including aliases such as raid4 for the player.
local compactNames={}
for i=1,5 do compactNames[#compactNames+1]="CompactPartyFrameMember"..i end
for i=1,40 do compactNames[#compactNames+1]="CompactRaidFrame"..i end
for g=1,8 do
 for i=1,5 do compactNames[#compactNames+1]="CompactRaidGroup"..g.."Member"..i end
end
local function matches(f,u)
 if not f then return end
 local token=R.safe(unitOf,f)
 if token and (token==u or R.safe(UnitIsUnit,token,u)) and R.safe(f.GetEffectiveAlpha,f)~=0 then return f end
end
function R.frameFor(u)
 if not u then return end
 for _,name in ipairs(compactNames) do
  local f=_G[name]
  if f and matches(f,u) then return f,true end
 end
 local p=u:match("^party(%d)$")
 if p then
  return matches(PartyFrame and PartyFrame["MemberFrame"..p],u) or matches(_G["PartyMemberFrame"..p],u)
 end
 return matches(PlayerFrame,u)
end
local dirs={Up={0,-1},Down={0,1},Left={-1,0},Right={1,0}}
function R.neighbor(nodes,i,dir)
 local from=nodes[i]
 local x,y=unpack(dirs[dir])
 local winner,best
 for j,to in ipairs(nodes) do
  if j~=i then
   local dx,dy=to.x-from.x,to.y-from.y
   local ahead,across=dx*x+dy*y,math.abs(dx*y-dy*x)
   if ahead>0.5 and across<=ahead*1.35 then
    local score=4*across+ahead
    if not best or score<best then best=score winner=j end
   end
  end
 end
 return winner or (i-1+x+y)%#nodes+1
end
function R.roster(h)
 local raid=IsInRaid()
 local nodes={}
 local useFrames=true
 local function add(token,col,row)
  local f,compact=R.frameFor(token)
  if not raid and not compact then useFrames=false end
  local x,y
  if f and f.GetCenter then x,y=R.safe(f.GetCenter,f) end
  local scale=f and R.safe(f.GetEffectiveScale,f) or 1
  if x and y and not (issecretvalue and issecretvalue(y)) then x,y=x*scale,-y*scale else x,y=nil,nil end
  nodes[#nodes+1]={token=token,x=x,y=y,col=col,row=row}
 end
 if raid then
  local groups={}
  for i=1,40 do
   local name,_,g=GetRaidRosterInfo(i)
   if name then
    g=g or math.ceil(i/5)
    groups[g]=(groups[g] or 0)+1
    add("raid"..i,g,groups[g])
   end
  end
 else
  add("player",1,1)
  for i=1,4 do if UnitExists("party"..i) then add("party"..i,1,i+1) end end
 end
 if #nodes==0 then add("player",1,1) end
 for _,n in ipairs(nodes) do if not n.x then useFrames=false end end
 if not useFrames then
  for _,n in ipairs(nodes) do n.x,n.y=n.col,n.row end
 elseif not raid and #nodes>1 then
  -- In a single row or column, wrap in visible order even after role sorting.
  local left,right,top,bottom=nodes[1].x,nodes[1].x,nodes[1].y,nodes[1].y
  for _,n in ipairs(nodes) do
   left,right=math.min(left,n.x),math.max(right,n.x)
   top,bottom=math.min(top,n.y),math.max(bottom,n.y)
  end
  local axis=right-left>bottom-top and "x" or "y"
  table.sort(nodes,function(a,b)
   if a[axis]==b[axis] then return a.row<b.row end
   return a[axis]<b[axis]
  end)
 end
 local old=h:GetAttribute("picked")
 local first,kept=1
 for i,n in ipairs(nodes) do
  if R.safe(UnitIsUnit,n.token,"player") then first=i end
  if old==n.token then kept=i end
  h:SetAttribute("unit"..i,n.token)
  for dir in pairs(dirs) do h:SetAttribute(dir..i,R.neighbor(nodes,i,dir)) end
 end
 h:SetAttribute("members",#nodes)
 h:SetAttribute("index",kept or first)
 -- A missing selected unit is not an implicit request to target self.
 if not kept and h:GetAttribute("cursor") then h:SetAttribute("picked",nil)
 else h:SetAttribute("picked",nodes[kept or first].token) end
end
function R.arrow(key,layer)
 local options=R.db.opts
 if options.arrows~="All" and layer~=options.arrows then return end
 if options.cluster=="Faces" then return ({X="Left",Y="Up",A="Down",B="Right"})[key] end
 if dirs[key] then return key end
end
function R.interaction()
 local h=R.hub
 if not h or R.locked() then return end
 local object=R.safe(UnitIsGameObject,"softinteract")
 local guid=R.safe(UnitGUID,"softinteract")
 local known=object or (type(guid)=="string" and guid:match("^GameObject"))
 local far=(known or R.safe(UnitExists,"softinteract")) and R.safe(UnitIsInInteractRange,"softinteract")==false
 h:SetAttribute("nearObject",known and not far and true or nil)
 h:SetAttribute("tooFar",far or nil)
end
