local _,R=...
-- Original screenshot coordinates, measured at 542 by 347. Keep the two diamonds
-- and asymmetric stick/grip spacing intact when the whole cluster is scaled.
R.positions={
 LB={77,68}, RB={443,68},
 Up={156,113},Left={97,145},Down={156,176},Right={217,145},
 Y={357,113},X={296,145},A={357,176},B={417,145},
 L3={213,222},R3={300,222},L4={97,233},R4={424,233},L5={76,297},R5={444,297}
}
local gold={1,.84,.48}
function R.text(parent,font,txt)
 local t=parent:CreateFontString(nil,"OVERLAY",font or "GameFontNormal")
 t:SetText(txt or "")
 return t
end
local function disk(parent,diameter,level,r,g,b,layer)
 local t=parent:CreateTexture(nil,layer or "BACKGROUND",nil,level)
 t:SetSize(diameter,diameter) t:SetPoint("CENTER")
 t:SetColorTexture(r,g,b,1)
 local m=parent:CreateMaskTexture()
 m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
 m:SetAllPoints(t) t:AddMaskTexture(m)
 return t
end
function R.orb(parent,key,diameter)
 local b=CreateFrame("Button",nil,parent)
 b:SetSize(diameter,diameter)
 disk(b,diameter,0,.065,.044,.024)
 b.rim=disk(b,diameter-2,1,.65,.47,.23)
 -- Native hover and LockHighlight light the full circumference. The inset
 -- sits above the gold disk so the centre stays clear even on an empty slot.
 b.flash=disk(b,diameter,0,1,.86,.46,"HIGHLIGHT")
 local face=CreateFrame("Frame",nil,b)
 face:SetAllPoints() face:EnableMouse(false)
 disk(face,diameter-5,0,.075,.082,.10)
 b.icon=disk(face,diameter-7,1,1,1,1)
 b.icon:Hide()
 b.cd=CreateFrame("Cooldown",nil,face,"CooldownFrameTemplate")
 b.cd:SetAllPoints(b.icon)
 if b.cd.SetDrawEdge then b.cd:SetDrawEdge(false) end
 if b.cd.SetSwipeTexture then b.cd:SetSwipeTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask") end
 b.cd.noCooldownCount=true
 if b.cd.SetDrawSwipe then b.cd:SetDrawSwipe(true) end
 if b.cd.SetSwipeColor then b.cd:SetSwipeColor(0,0,0,.8) end
 if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(true) end
 b.nativeNumbers=false
 R.safe(b.cd.SetCountdownMillisecondsThreshold,b.cd,3)
 R.safe(b.cd.SetCountdownAbbrevThreshold,b.cd,60)
 b.cd:EnableMouse(false) b.cd:Hide()
 local top=CreateFrame("Frame",nil,b)
 top:SetAllPoints() top:SetFrameLevel(b.cd:GetFrameLevel()+2)
 b.shade=disk(top,diameter-7,-5,.02,.01,.01)
 b.shade:SetAlpha(.48) b.shade:Hide()
 b.pulse=disk(top,diameter-5,-3,1,.87,.61)
 b.pulse:SetBlendMode("ADD") b.pulse:Hide()
 b.timer=R.text(top,"GameFontHighlightLarge")
 b.timer:Hide()
 b.label=R.text(top,"GameFontHighlightSmall",key)
 b.label:SetPoint("TOP",0,2)
 b.label:SetShadowOffset(1,-1)
 b.count=R.text(top,"NumberFontNormalSmall")
 b.count:SetPoint("BOTTOMRIGHT",-4,4)
 b.marker=CreateFrame("Frame",nil,top)
 b.marker:SetAllPoints() b.marker:Hide()
 b.outline=disk(b.marker,22,0,1,.2,.1)
 b.cutout=disk(b.marker,18,1,.03,.035,.038)
 b.lines={}
 for i=1,4 do
  local line=b.marker:CreateLine(nil,"ARTWORK")
  line:SetThickness(2) b.lines[i]=line
 end
 return b
end
local angles={Up=0,Down=math.pi,Left=math.pi/2,Right=-math.pi/2}
-- Feedback is visual only. Repeated presses restart the light on that
-- button, including failed casts during a cooldown.
local lights,timers={},{}
local function pulse(_,key)
 local b=R.orbs and R.orbs[key]
 if not b then return end
 lights[b]=GetTime()
 b.pulse:SetAlpha(.6) b.pulse:Show()
end
-- Match the key label's actual typeface, including custom UI fonts.
-- Centre both renderers on the icon, with one unit of baseline correction.
local function styleTimer(b,font,size)
 local face=R.safe(b.label.GetFont,b.label) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
 local ok,set=pcall(font.SetFont,font,face,size,"THICKOUTLINE")
 if not ok or set==false then
  R.safe(font.SetFont,font,STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF",size,"THICKOUTLINE")
 end
 font:ClearAllPoints()
 font:SetPoint("CENTER",b.icon,"CENTER",0,1)
 font:SetJustifyH("CENTER") font:SetJustifyV("MIDDLE")
 font:SetShadowOffset(0,-1)
 font:SetTextColor(1,1,1)
end
local function styleNative(b)
 local cd=b.cd
 local font=R.safe(cd.GetCountdownFontString,cd)
 if not font and cd.GetRegions then
  for _,region in ipairs({cd:GetRegions()}) do
   if R.safe(region.GetObjectType,region)=="FontString" then font=region break end
  end
 end
 if font and b.nativeFont~=font then
  styleTimer(b,font,23)
  b.nativeFont=font
 end
end
local function timerFont(b,label)
 local size=#label<=2 and 26 or #label==3 and 22 or 18
 if size==b.timerSize then return end
 styleTimer(b,b.timer,size)
 b.timerSize=size
end
local function timeLabel(b,remaining)
 if remaining<=0 then
  timers[b]=nil b.labelTime=nil
  b.timer:Hide() b.shade:Hide()
  return
 end
 -- Account for small timestamp subtraction errors at exact tenths.
 local tenths=math.max(1,math.ceil(remaining*10-.000001))
 local secs=math.ceil(tenths/10)
 local label
 if secs>=3600 then label=math.ceil(secs/3600).."h"
 elseif secs>=600 then label=math.ceil(secs/60).."m"
 elseif secs>=60 then label=string.format("%d:%02d",math.floor(secs/60),secs%60)
 elseif remaining<3 then label=string.format("%.1f",tenths/10)
 else label=tostring(secs) end
 if b.labelTime~=label then
  b.labelTime=label
  timerFont(b,label)
  b.timer:SetText(label)
  if remaining<3 then b.timer:SetTextColor(1,.79,.24) else b.timer:SetTextColor(1,1,1) end
  b.shade:Show() b.timer:Show()
 end
end
local function cooldown(b,spell,item,slot,petSlot)
 local start,duration,rate,numbered,object=R.cooldownTimes(spell,item,slot,petSlot)
 if not object and not b.nativeTimer and start==b.start and duration==b.duration and rate==b.rate and numbered==b.numbered then return end
 local cd=b.cd
 local numbers=object and numbered or false
 if b.nativeNumbers~=numbers then
  if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(not numbers) end
  b.nativeNumbers=numbers
 end
 b.nativeTimer=object~=nil
 if object then
  b.start,b.duration,b.rate,b.numbered=nil,nil,nil,nil
  timeLabel(b,0)
  cd:Show()
  if not cd.SetCooldownFromDurationObject or not pcall(cd.SetCooldownFromDurationObject,cd,object,true) then
   cd:Clear() cd:Hide()
  elseif numbers then
   R.safe(styleNative,b)
  end
  return
 end
 b.start,b.duration,b.rate,b.numbered=start,duration,rate,numbered
 local now=GetTime()
 if start and duration and start+duration>now then
  cd:SetCooldown(start,duration,rate) cd:Show()
  if numbered then
   timers[b]=start+duration
   timeLabel(b,timers[b]-now)
   return
  end
 else cd:Clear() cd:Hide() end
 timeLabel(b,0)
end
local nextCount=0
function R.updateEffects()
 if not next(lights) and not next(timers) then return end
 local now=GetTime()
 for b,t in pairs(lights) do
  local fade=1-(now-t)/.18
  if fade<=0 then b.pulse:Hide() lights[b]=nil
  else b.pulse:SetAlpha(.6*fade*fade) end
 end
 if now<nextCount then return end
 nextCount=now+.04
 for b,finish in pairs(timers) do
  if finish<=now then b.cd:Clear() b.cd:Hide() end
  timeLabel(b,finish-now)
 end
end
local function marker(b,style)
 if b.lastMark==style then return end
 b.lastMark=style b.marker:SetShown(style~=nil)
 if not style then return end
 local direction=angles[style]
 b.outline:SetShown(not direction) b.cutout:SetShown(not direction)
 local good=style=="friend" or direction
 local r,g=good and .55 or 1,good and 1 or .18
 b.outline:SetColorTexture(r,g,.13,1)
 local function point(x,y)
  local c,s=math.cos(direction or 0),math.sin(direction or 0)
  return x*c-y*s,x*s+y*c
 end
 local function stroke(i,x,y,u,v)
  local line=b.lines[i]
  line:SetStartPoint("CENTER",b.marker,point(x,y))
  line:SetEndPoint("CENTER",b.marker,point(u,v))
  line:SetColorTexture(r,g,.13,1)
 end
 b.lines[4]:SetShown(not direction)
 if direction then
  stroke(1,0,-12,0,12) stroke(2,-9,3,0,12) stroke(3,9,3,0,12)
 else
  stroke(1,0,7,0,14) stroke(2,0,-7,0,-14) stroke(3,-7,0,-14,0) stroke(4,7,0,14,0)
 end
end
function R.setIcon(region,tex,crop)
 if tex==R.jumpAtlas then
  if region.SetAtlas and pcall(region.SetAtlas,region,tex,false) then return end
  tex=R.info.jump.icon
 end
 region:SetTexture(tex)
 crop=crop or 0
 region:SetTexCoord(crop,1-crop,crop,1-crop)
end
local function paint(b,a,layer,key,arrow,inherited)
 local title,tex,body,macroIndex,spell,petFar,petSlot=R.describe(a)
 local can,mana,qty,slot,castName
 local kind=a and a.kind
 local id=a and a.id
 local item=kind=="item" and id or kind=="game" and R.nextItem(id)
 local reticle=kind=="game" and (id=="friend" or id=="context" or id=="enemy")
 marker(b,arrow or (reticle and id) or nil)
 if arrow or reticle then tex=nil
 elseif item then
  qty=R.count(item)
  can=qty>0
 elseif kind=="pet" or (kind=="game" and R.petCommands[id]) then
  can=R.safe(UnitExists,"pet") and not R.safe(UnitIsDeadOrGhost,"pet") or false
  if kind=="pet" then
   local usable=R.safe(GetPetActionSlotUsable,id)
   if not petSlot or usable==false or usable==0 then can=false end
  end
 elseif kind=="spell" or kind=="mount" then
  castName=title
 elseif kind=="macro" and not body then
  can=false
 elseif kind=="macro" then
  local auto
  spell,castName,auto=R.hudMacro(body,macroIndex or a.name,a.imported)
  if spell and (auto or tex==134400) then tex=select(2,R.spell(spell)) or tex end
  if not spell then
   local _,link=R.safe(GetMacroItem,macroIndex or a.name)
   item=type(link)=="string" and tonumber(link:match("item:(%d+)")) or nil
  end
 elseif kind=="game" and (id=="health" or id=="mana" or id=="quest" or id=="food") then
  can=R.wheels[id] and #R.wheels[id]>0 or false
 elseif kind=="game" and id=="empty" then tex=nil
 elseif not a and not R.dual then
  local native=R.slot(layer,key)
  slot=R.slotID(native)
  if slot and slot>0 then
   tex=R.safe(GetActionTexture,slot)
   can,mana=R.safe(IsUsableAction,slot)
   qty=R.safe(GetActionCount,slot)
  end
 end
 if spell then can,mana=R.hudUsable(spell,castName) end
 if tex then
  if b.texture~=tex then R.setIcon(b.icon,tex,.055) b.texture=tex end
  b.icon:Show()
  local far=petFar or R.outOfRange(a,spell,item,slot)
  b.icon:SetDesaturated((inherited or (can==false and not mana)) and not far)
  if far then b.icon:SetVertexColor(1,.17,.14)
  elseif mana then b.icon:SetVertexColor(.42,.54,1)
  elseif inherited then b.icon:SetVertexColor(.76,.76,.76)
  elseif can==false then b.icon:SetVertexColor(.52,.52,.52)
  else b.icon:SetVertexColor(1,1,1) end
 else b.icon:Hide() end
 b.count:SetText(qty and (qty>1 or item) and qty or "")
 cooldown(b,spell,tex and item,tex and slot,tex and petSlot)
end
-- Keep Blizzard's own rank when the tooltip already shows it.
local function hasRank(line,rank)
 if not line or not line:IsShown() then return false end
 local text=line:GetText()
 if (issecretvalue and issecretvalue(text)) or type(text)~="string" then return false end
 text=text:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
 return tonumber((text:lower():match("%f[%a]rank%s*(%d+)")))==rank
end
function R.spellHint(id,compact)
 local current,_,_,row=R.resolveSpell(id)
 if not compact then GameTooltip:SetSpellByID(current) end
 if not row or not row.rank then return end
 local name=GameTooltip:GetName()
 if name and not compact then
  for i=1,GameTooltip:NumLines() do
   if hasRank(_G[name.."TextLeft"..i],row.rank) or hasRank(_G[name.."TextRight"..i],row.rank) then return end
  end
 end
 GameTooltip:AddLine("Rank "..row.rank,unpack(gold))
end
function R.petHint(a)
 if not R.safe(GameTooltip.SetPetAction,GameTooltip,a.id) then GameTooltip:SetText(R.describe(a) or "Pet") end
 GameTooltip:AddLine("Follows pet bar slot "..a.id.." when you switch pets.",.9,.8,.6,true)
end
local function hint(b)
 if not R.hub or R.locked() then return end
 local a,owner=R.lookup(R.current(),R.shownLayer(),b.key)
 GameTooltip:SetOwner(b,"ANCHOR_RIGHT")
 if a and a.kind=="spell" then R.spellHint(a.id)
 elseif a and a.kind=="pet" then R.petHint(a)
 elseif a and a.kind=="mount" then GameTooltip:SetSpellByID(a.id)
 elseif a and a.kind=="item" then GameTooltip:SetItemByID(a.id)
 else GameTooltip:SetText(R.describe(a) or b.key) end
 if owner and owner~=R.current() then GameTooltip:AddLine("Inherited from "..R.formName[owner],unpack(gold)) end
 GameTooltip:AddLine("Shift-drag to move the HUD. Right-click to edit.",.8,.78,.62)
 GameTooltip:Show()
end
function R.refreshSpellHint()
 if not GameTooltip or not GameTooltip:IsShown() then return end
 local owner=R.safe(GameTooltip.GetOwner,GameTooltip)
 if not owner then return end
 for _,b in pairs(R.orbs) do
  if b==owner then
   local a=R.lookup(R.current(),R.shownLayer(),b.key)
   if a and a.kind=="spell" then hint(b) end
   return
  end
 end
end
function R.layer() return R.hub:GetAttribute("layer") or "Base" end
-- Plain Start remains Blizzard's menu. Position it in its own UI units,
-- independently of the protected action buttons and the HUD's drag frame.
local startMenu,original,startDirty
local function restoreStart(f)
 if not original then return end
 f:ClearAllPoints()
 for _,point in ipairs(original) do f:SetPoint(unpack(point,1,5)) end
 original=nil
end
local function placeStart()
 local f=GamepadRadial
 if not f or R.locked() then return end
 startDirty=nil
 if f~=startMenu then
  -- Record only. Never change a Blizzard frame during its focus callback.
  f:HookScript("OnShow",function(self)
   if self==GamepadRadial then startDirty=true end
  end)
  startMenu,original=f,nil
 end
 if not R.hub:GetAttribute("enabled") or R.char.paused then
  restoreStart(f)
  return
 end
 local count=f:GetNumPoints()
 if count==0 then return end
 local scale=f:GetEffectiveScale()
 if not scale or scale<=0 then return end
 local screen=UIParent:GetEffectiveScale()/scale
 local hud=R.hud:GetEffectiveScale()/scale
 local halfW,halfH=UIParent:GetWidth()*screen/2,UIParent:GetHeight()*screen/2
 -- The visible HUD is asymmetric inside its 542-wide frame. Use the
 -- shoulder midpoint. Reserve the title and Emotes strip beyond the ring.
 local middle=(R.positions.LB[1]+R.positions.RB[1])/2-271
 local edge=math.max(0,halfW-math.max(280,f:GetWidth()/2)-10)
 local x=math.max(-edge,math.min(edge,(R.db.opts.x+middle)*hud))
 local top=(R.db.opts.y+347-R.positions.LB[2]+30)*hud
 local room=math.max(0,halfH-math.max(430,f:GetHeight()/2)-10)
 local y=math.min(room,math.max(0,top+math.max(402,f:GetHeight()/2)+12-halfH))
 local p,parent,rel,ox,oy=f:GetPoint(1)
 if count==1 and p=="CENTER" and parent==UIParent and rel=="CENTER"
  and math.abs(ox-x)<.25 and math.abs(oy-y)<.25 then return end
 if not original then
  original={}
  for i=1,count do original[i]={f:GetPoint(i)} end
 end
 f:ClearAllPoints()
 if not pcall(f.SetPoint,f,"CENTER",UIParent,"CENTER",x,y) then restoreStart(f) end
end
-- Slider coordinates use the same bottom-centre anchor as /rg move.
-- Only poll the mouse during a drag. The angle follows the minimap scale.
local minimapButton
local function pinButton(b)
 local angle=R.db.opts.minimapAngle or -2.35
 local x,y=math.cos(angle),math.sin(angle)
 if R.safe(GetMinimapShape)=="SQUARE" then
  local m=math.max(math.abs(x),math.abs(y))
  x,y=x/m,y/m
 end
 b:ClearAllPoints()
 b:SetPoint("CENTER",Minimap,"CENTER",x*(Minimap:GetWidth()/2+3),y*(Minimap:GetHeight()/2+3))
end
local function stopPin(b) b:SetScript("OnUpdate",nil) end
local function dragPin(b)
 if R.locked() then return stopPin(b) end
 local cx,cy=Minimap:GetCenter()
 if not cx or not cy then return end
 local x,y=GetCursorPosition()
 local scale=Minimap:GetEffectiveScale()
 x,y=x/scale-cx,y/scale-cy
 if x*x+y*y<1 then return end
 R.db.opts.minimapAngle=math.atan2(y,x)
 pinButton(b)
end
function R.syncMinimap()
 if not Minimap or R.locked() then return end
 if R.db.opts.showMinimap==false then
  if minimapButton then minimapButton:Hide() end
  return
 end
 if not minimapButton then
  local b=CreateFrame("Button","RuneGripMinimapButton",Minimap)
  minimapButton=b
  b:SetSize(30,30) b:SetFrameLevel(Minimap:GetFrameLevel()+8)
  disk(b,30,0,.08,.04,.01)
  disk(b,28,1,.84,.59,.22)
  local art=disk(b,24,0,1,1,1,"ARTWORK")
  art:SetTexture("Interface\\AddOns\\RuneGrip\\RuneGrip")
  disk(b,30,0,1,.82,.38,"HIGHLIGHT"):SetAlpha(.24)
  b:RegisterForClicks("LeftButtonUp","RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnClick",function(_,button)
   SlashCmdList.RUNEGRIP(button=="RightButton" and "options" or "")
  end)
  b:SetScript("OnEnter",function(self)
   GameTooltip:SetOwner(self,"ANCHOR_LEFT")
   GameTooltip:SetText("RuneGrip")
   GameTooltip:AddLine("Left-click for bindings. Right-click for options.",1,1,1)
   GameTooltip:AddLine("Drag around the minimap to move.",unpack(gold))
   GameTooltip:Show()
  end)
  b:SetScript("OnLeave",function() GameTooltip:Hide() end)
  b:SetScript("OnDragStart",function(self)
   if not R.locked() then self:SetScript("OnUpdate",dragPin) end
  end)
  b:SetScript("OnDragStop",stopPin)
  b:SetScript("OnHide",stopPin)
 end
 pinButton(minimapButton)
 minimapButton:Show()
end
-- Leave room for the visible orbs, including the labels, at each edge.
function R.moveLimits()
 local scale=R.db.opts.scale
 local x=math.max(0,math.floor(UIParent:GetWidth()/(2*scale)-225))
 local y=math.max(0,math.floor(UIParent:GetHeight()/scale-318))
 return x,y
end
function R.move(x,y)
 local o=R.db.opts
 local mx,my=R.moveLimits()
 o.x=math.max(-mx,math.min(mx,math.floor((x or o.x)+.5)))
 o.y=math.max(-16,math.min(my,math.floor((y or o.y)+.5)))
 R.hud:ClearAllPoints()
 R.hud:SetScale(o.scale)
 R.hud:SetPoint("BOTTOM",UIParent,"BOTTOM",o.x,o.y)
 R.safe(placeStart)
 if R.edit and R.edit.page=="Options" then R.syncSliders() end
end
local function dragUpdate(b)
 if R.locked() then b:SetScript("OnUpdate",nil) b.moving=nil return end
 local x,y=GetCursorPosition()
 local scale=R.hud:GetEffectiveScale()
 R.move(b.startX+(x-b.mouseX)/scale,b.startY+(y-b.mouseY)/scale)
end
local function dragStart(b)
 if R.locked() or not IsShiftKeyDown() or GetCursorInfo() then return end
 GameTooltip:Hide()
 b.startX,b.startY=R.db.opts.x,R.db.opts.y
 b.mouseX,b.mouseY=GetCursorPosition()
 b.moving=true b:SetScript("OnUpdate",dragUpdate)
end
local function dragStop(b)
 if not b.moving then return end
 dragUpdate(b)
 b.moving=nil b:SetScript("OnUpdate",nil)
end
-- Direction buttons are needed only while combat prevents the display
-- from saving its analogue pick. Leave a player's existing setting alone.
local axisSetting="GamePadStickAxisButtons"
function R.wheelAxes(on)
 local db=R.account
 if not db or (not on and not db.wheelAxis) then return end
 local get=C_CVar and C_CVar.GetCVar or GetCVar
 local set=C_CVar and C_CVar.SetCVar or SetCVar
 local value=R.safe(get,axisSetting)
 if value==nil or not set then return end
 value=tostring(value)
 if on then
  if value=="1" then return end
  db.wheelAxis=value
  R.safe(set,axisSetting,"1")
 elseif value=="1" then
  R.safe(set,axisSetting,db.wheelAxis)
 else
  db.wheelAxis=nil
 end
 local current=R.safe(get,axisSetting)
 if current~=nil and tostring(current)~="1" then db.wheelAxis=nil end
end
-- Intercept only the camera part of a right-stick gesture. Forever reports
-- raw sticks before the corresponding Movement and Camera events.
function R.stopWheel()
 R.wheelAxes(false)
 local w=R.ring
 if not w then return end
 w.running,w.settle,w.left,w.pending=nil,nil,nil,nil
 w.watch:Hide() w.gate:Hide() w:Hide()
end
local function wheelMode(_,active)
 local w=R.ring
 R.dirty=true
 if active then
  R.stopZoom()
  w.running=true w.settle=nil w.left=nil w.pending=nil w.items=nil
  w.watch:Show()
  w.gate:SetShown(not w.split)
  if R.locked() then R.wheelAxes(true) end
 elseif w.running then
  R.wheelAxes(false)
  w:Hide()
  w.settle=0
 end
end
local function wheelInput(w)
 R.wheelAxes(false)
 local function listener(strata)
  local f=CreateFrame("Frame",nil,UIParent)
  f:Hide() f:SetAllPoints(UIParent) f:SetFrameStrata(strata)
  if f.EnableGamePadStick then f:EnableGamePadStick(true) end
  return f
 end
 local watch,gate=listener("BACKGROUND"),listener("TOOLTIP")
 w.watch,w.gate=watch,gate
 -- Configure propagation now, outside combat. Only visibility changes later.
 w.split=pcall(function()
  watch:SetPropagateKeyboardInput(true)
  gate:SetPropagateKeyboardInput(false)
  if watch.GetPropagateKeyboardInput then assert(watch:GetPropagateKeyboardInput()) end
 end)
 watch:SetScript("OnGamePadStick",function(_,stick,x,y,length)
  if not w.split then return end
  if stick=="Left" then
   w.left=(length or 0)>0 or (x or 0)~=0 or (y or 0)~=0
  elseif stick=="Right" and ((length or 0)>0 or (x or 0)~=0 or (y or 0)~=0) then
   if w.left then w.pending=true else gate:Show() end
  elseif stick=="Movement" then
   w.left=nil
   if w.pending then w.pending=nil gate:Show() end
  end
 end)
 gate:SetScript("OnGamePadStick",function(self,stick)
  if w.split and stick=="Camera" then self:Hide() end
  return false
 end)
 watch:SetScript("OnUpdate",function(_,dt)
  if w.split then gate:Hide() w.left=nil w.pending=nil end
  if not R.hub:GetAttribute("enabled") or R.hub:GetAttribute("state-pass")=="yes" or R.edit then
   R.stopWheel()
  elseif w.settle then
   w.settle=w.settle+dt
   local pad=R.safe(C_GamePad and C_GamePad.GetDeviceMappedState)
   local s=pad and pad.sticks and pad.sticks[2]
   if w.settle>.8 or (w.settle>.04 and (not s or s.x*s.x+s.y*s.y<.0225)) then R.stopWheel() end
  elseif not R.hub:GetAttribute("wheel") then R.stopWheel() end
 end)
 R.hub.WheelMode=wheelMode
end
-- A hollow bronze band made from short curved sections. The shared mesh
-- is resized only when the item count changes. No files or fixed 8-way art.
local tau=2*math.pi
local radii={160,163,222,284,287}
local function colors(...)
 local palette={...}
 for i,rgb in ipairs(palette) do
  if CreateColor then palette[i]=CreateColor(rgb[1],rgb[2],rgb[3],1) end
 end
 return palette
end
local bronze=colors({.16,.09,.04},{.63,.43,.19},{.13,.08,.05},{.33,.25,.17},
 {.33,.25,.17},{.13,.08,.045},{.57,.38,.17},{.105,.06,.035})
local amber=colors({.52,.25,.04},{1,.89,.45},{.40,.19,.04},{.74,.47,.13},
 {.74,.47,.13},{.37,.16,.03},{1,.89,.43},{.45,.22,.04})
local function metal(t,band,lit)
 local palette=lit and amber or bronze
 if t.SetGradient and CreateColor then
  t:SetGradient("VERTICAL",palette[2*band-1],palette[2*band])
 elseif lit then t:SetColorTexture(.60,.34,.08,1)
 else t:SetColorTexture(.25,.18,.11,1) end
end
local function shape(w,at,a,b,i)
 local t=w.mesh[at]
 if not t then
  t=w:CreateTexture(nil,"BACKGROUND",nil,0)
  w.mesh[at]=t
  t:SetPoint("CENTER") t:SetSize(576,576)
  t:SetTexture("Interface\\Buttons\\WHITE8X8")
  if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false) end
  if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
 end
 local ax,ay,bx,by=math.sin(a),math.cos(a),math.sin(b),math.cos(b)
 local r,s=radii[i],radii[i+1]
 t:SetVertexOffset(1,ax*s+288,ay*s-288)
 t:SetVertexOffset(2,ax*r+288,ay*r+288)
 t:SetVertexOffset(3,bx*s-288,by*s-288)
 t:SetVertexOffset(4,bx*r-288,by*r+288)
 metal(t,i,false)
 t:Show()
end
local function sector(w,i,lit)
 if not i or not w.perSlice then return end
 local offset=(i-1)*w.perSlice
 for j=1,w.perSlice do metal(w.mesh[offset+j],(j-1)%4+1,lit) end
end
local function layoutRing(w,n)
 w.n=n w.pick=nil
 local slices=math.max(1,n)
 local pieces=math.ceil(60/slices)
 local step=tau/slices
 local gap=slices>1 and .011 or 0
 local at=0
 if w.faceted then
  w.perSlice=4*pieces
  for i=1,slices do
   local first=(i-1.5)*step+gap
   local width=(step-2*gap)/pieces
   for j=1,pieces do
    local nextAngle=first+j*width
    for band=1,4 do
     at=at+1
     shape(w,at,nextAngle-width,nextAngle,band)
    end
   end
  end
  for i=at+1,#w.mesh do w.mesh[i]:Hide() end
 end
 for i,b in ipairs(w.slots) do
  b:SetShown(i<=n)
  b.halo:Hide()
  b.rim:SetColorTexture(.76,.55,.18,1)
  if i<=n then
   local v=R.directions[n][i]
   b:ClearAllPoints() b:SetPoint("CENTER",w,"CENTER",v[1]*224,v[2]*224)
  end
 end
end
local function medallion(w)
 local b=CreateFrame("Frame",nil,w)
 b:SetSize(62,62)
 b.halo=disk(b,79,-4,1,.73,.23) b.halo:SetAlpha(.38)
 disk(b,69,-3,.03,.016,.005):SetAlpha(.38)
 disk(b,64,-2,.055,.028,.005)
 b.rim=disk(b,61,-1,.76,.55,.18)
 disk(b,56,0,.05,.024,.01)
 b.icon=disk(b,53,1,1,1,1)
 b.count=R.text(b,"NumberFontNormal")
 b.count:SetPoint("BOTTOMRIGHT",-6,4)
 b.count:SetShadowOffset(1,-1)
 return b
end
local function makeRing()
 local w=CreateFrame("Frame",nil,UIParent)
 R.ring=w
 w:SetSize(576,576) w:SetPoint("CENTER")
 w:SetFrameStrata("DIALOG") w:Hide()
 wheelInput(w)
 local shade=disk(w,586,-8,.026,.016,.009)
 w.faceted=type(shade.SetVertexOffset)=="function"
 shade:SetAlpha(w.faceted and .46 or .8)
 w.mesh={} w.slots={}
 for i=1,R.wheelSize do w.slots[i]=medallion(w) end
 w.title=R.text(w,"GameFontNormalLarge") w.title:SetPoint("CENTER",0,34)
 w.title:SetShadowOffset(1,-2)
 w.nameText=R.text(w,"GameFontHighlight") w.nameText:SetSize(242,42)
 w.nameText:SetPoint("CENTER",0,-1) w.nameText:SetShadowOffset(1,-1)
 local effect=R.text(w,"GameFontHighlight")
 w.effectText=effect
 effect:SetPoint("CENTER",0,-19)
 effect:SetSize(264,94)
 effect:SetJustifyH("CENTER")
 effect:SetTextColor(.53,1,.48)
 effect:SetShadowOffset(1,-1)
 if effect.SetWordWrap then effect:SetWordWrap(true) end
 w.help=R.text(w,"GameFontNormalSmall") w.help:SetPoint("CENTER",0,-42)
 w.page=R.text(w,"GameFontHighlightSmall") w.page:SetPoint("CENTER",0,-67)
end
function R.makeDisplay()
 local f=CreateFrame("Frame","RuneGripDisplay",UIParent)
 f:SetSize(542,347) f:SetFrameStrata("MEDIUM")
 R.hud=f R.orbs={}
 R.hub.Pulse=pulse
 R.hub.RaidView=R.raidView
 R.move()
 for k,xy in pairs(R.positions) do
  local b=R.orb(f,k,55)
  b:SetPoint("CENTER",f,"TOPLEFT",xy[1],-xy[2])
  R.orbs[k]=b b.key=k
  b:SetScript("OnEnter",hint)
  b:SetScript("OnLeave",function() GameTooltip:Hide() end)
  b:RegisterForClicks("LeftButtonUp","RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart",dragStart)
  b:SetScript("OnDragStop",dragStop)
  b:SetScript("OnHide",dragStop)
  b:SetScript("OnReceiveDrag",function(self) R.drop(R.current(),R.shownLayer(),self.key) end)
  b:SetScript("OnClick",function(self,button)
   if GetCursorInfo() then R.drop(R.current(),R.shownLayer(),self.key)
   elseif button=="RightButton" then R.open(self.key) end
  end)
 end
 R.notice=R.text(f,"GameFontNormal")
 R.notice:SetPoint("TOP",0,-36)
 R.notice:SetTextColor(.56,1,.43)
 -- Solid green with a one-pixel dark edge against bright class colours.
 -- Keep the centre clear and leave all clicks with the unit frame.
 local box=CreateFrame("Frame",nil,UIParent)
 box:SetFrameStrata("HIGH") box:EnableMouse(false) box:Hide()
 box.edges={}
 local function side(a,b,horizontal)
  for inset=0,1 do
   local t=box:CreateTexture(nil,inset==0 and "BACKGROUND" or "ARTWORK")
   local width=6-2*inset
   if horizontal then t:SetHeight(width) else t:SetWidth(width) end
   for _,corner in ipairs({a,b}) do
    t:SetPoint(corner,box,corner,corner:find("LEFT") and inset or -inset,corner:find("TOP") and -inset or inset)
   end
   if inset==0 then t:SetColorTexture(0,.05,0,.95)
   else t:SetColorTexture(.3,1,.18,1) box.edges[#box.edges+1]=t end
  end
 end
 side("TOPLEFT","TOPRIGHT",true)
 side("BOTTOMLEFT","BOTTOMRIGHT",true)
 side("TOPLEFT","BOTTOMLEFT")
 side("TOPRIGHT","BOTTOMRIGHT")
 R.highlight=box
 makeRing()
end
local wheelNames={quest="Quest items",food="Consumables",emote="Emotes",chat="Quick chat"}
local function highlight(w,i,on)
 if not i then return end
 local b=w.slots[i]
 b.halo:SetShown(on)
 if on then b.rim:SetColorTexture(1,.92,.44,1)
 else b.rim:SetColorTexture(.76,.55,.18,1) end
 sector(w,i,on)
end
local function wheelCenter(w,expanded)
 if w.expanded==expanded then return end
 w.expanded=expanded
 local function place(label,y)
  label:ClearAllPoints()
  label:SetPoint("CENTER",0,y)
 end
 place(w.title,expanded and 79 or 34)
 place(w.nameText,expanded and 46 or -1)
 place(w.help,expanded and -86 or -42)
 place(w.page,expanded and -108 or -67)
 w.effectText:SetShown(expanded)
end
local function describe(w,item,now)
 local text=R.itemEffect(item)
 w.retryAt=nil
 if not text and w.attempt<5 then
  w.attempt=w.attempt+1
  w.retryAt=now+.3
  text="Loading effect..."
 end
 local font=w.effectText
 -- Measure before applying the height limit, so long food descriptions
 -- switch to the smaller Blizzard font before any text is clipped.
 font:SetHeight(0)
 font:SetFontObject(GameFontHighlight)
 font:SetText(text or "Effect unavailable")
 if GameFontHighlightSmall and (R.safe(font.GetStringHeight,font) or 0)>92 then
  font:SetFontObject(GameFontHighlightSmall)
 end
 font:SetHeight(94)
end
function R.drawWheel()
 local w,h=R.ring,R.hub
 if R.edit or not h:GetAttribute("enabled") or h:GetAttribute("state-pass")=="yes" then return R.stopWheel() end
 local kind=h:GetAttribute("wheel")
 if not kind then
  w:Hide()
  if w.running and not w.settle then wheelMode(nil,false) end
  return
 end
 if not w.running or w.settle then wheelMode(nil,true) end
 -- Check once when opening. Item details may have arrived without an event.
 if kind=="quest" and not w.items and not R.locked() then R.refreshBagWheels() end
 local items=R.wheels[kind]
 local page=h:GetAttribute("page") or 1
 local pages=h:GetAttribute("pages"..kind) or 1
 local first=(page-1)*R.wheelSize
 local n=math.max(0,math.min(R.wheelSize,#items-first))
 local changed=w.items~=items or w.currentPage~=page or w.n~=n
 if w.n~=n then
  if not pcall(layoutRing,w,n) then
   -- Keep the icons usable if this client cannot deform textures.
   for _,t in ipairs(w.mesh) do t:Hide() end
   w.faceted=false w.perSlice=nil
   layoutRing(w,n)
  end
 end
 if changed then
  w.currentPage=page w.items=items w.countTime=nil
  wheelCenter(w,kind=="food" and n>0)
  w.title:SetText(wheelNames[kind])
  w.page:SetText(pages>1 and ("LB     "..page.." / "..pages.."     RB") or "")
  local label=(kind=="quest" or kind=="food") and "Use" or "Choose"
  if kind=="chat" then label="Send  ("..R.chatChannel():gsub("^%l",string.upper)..")" end
  local help=n==0 and "" or ("|cff9ae862A|r  "..label.."      ")
  w.help:SetText(help.."|cffff7760B|r  Close")
  for i=1,n do R.setIcon(w.slots[i].icon,items[first+i].icon or 134400,.06) end
 end
 local now=GetTime()
 if not w.countTime or now>=w.countTime then
  w.countTime=now+.2
  for i=1,n do
   local id=items[first+i].id
   local count=id and R.count(id)
   local b=w.slots[i]
   b.count:SetText(count or "")
   b.icon:SetDesaturated(count==0)
  end
 end
 local scale=math.max(.25,math.min(1,(UIParent:GetWidth()-30)/586,(UIParent:GetHeight()-30)/586))
 if w.size~=scale then w.size=scale w:SetScale(scale) end
 local pick=n>0 and (h:GetAttribute("pick") or 1) or nil
 local pad=R.safe(C_GamePad and C_GamePad.GetDeviceMappedState)
 local stick=pad and pad.sticks and pad.sticks[2]
 if stick and stick.x and stick.y and stick.x*stick.x+stick.y*stick.y>.16 then
  local best=-10
  for i=1,n do
   local v=R.directions[n][i]
   local dot=stick.x*v[1]+stick.y*v[2]
   if dot>best then pick,best=i,dot end
  end
  -- The D-pad and A both use this same value when the stick recentres.
  if pick and not R.locked() and h:GetAttribute("pick")~=pick then
   h:SetAttribute("pick",pick)
  end
 end
 if pick~=w.pick then
  highlight(w,w.pick,false)
  highlight(w,pick,true)
  w.pick=pick
  changed=true
 end
 if changed then
  w.nameText:SetText(pick and items[first+pick].name or "No usable items")
  w.retryAt=nil w.attempt=0
  if not w.expanded then w.effectText:SetText("") end
 end
 if w.expanded and pick and (changed or (w.retryAt and now>=w.retryAt)) then
  describe(w,items[first+pick],now)
 end
 w:Show()
end
local hidden,watched,writing,repaint={},{},{},{}
local function fade(f)
 writing[f]=true
 f:SetAlpha(0)
 writing[f]=nil
end
local function suppress(f)
 if type(f)~="table" or not f.SetAlpha or not f.GetAlpha then return end
 if hidden[f]==nil then hidden[f]=f:GetAlpha() end
 if not watched[f] and hooksecurefunc then
  watched[f]=true
  pcall(hooksecurefunc,f,"SetAlpha",function(self,v)
   if hidden[self]~=nil and not writing[self] and type(v)=="number" then
    hidden[self]=v
    repaint[self]=v~=0 or nil
   end
  end)
 end
 if f:GetAlpha()~=0 then fade(f) end
end
-- Native bar callbacks only mark their art dirty. Apply cosmetic changes
-- from our own update, outside the game's binding and focus changes.
function R.updateArtwork()
 if (startDirty or GamepadRadial~=startMenu) and not R.locked() then R.safe(placeStart) end
 for obj in pairs(repaint) do
  repaint[obj]=nil
  if hidden[obj]~=nil and obj:GetAlpha()~=0 then fade(obj) end
 end
end
local prefixes={"TopCenteredAnchorTopBar","RightCenteredAnchorRightBar","LeftCenteredAnchorLeftBar",
 "BottomCenteredAnchorBottomBar","TopCenteredAnchorStanceBar","FriendlyTargetingActionBar",
 "HostileTargetingActionBar","ShortcutsActionBar"}
local concealNext=0
function R.hideNative(hide)
 if not hide then
  concealNext=0
  for f,alpha in pairs(hidden) do hidden[f]=nil f:SetAlpha(alpha) end
  return
 end
 local now=GetTime()
 if now<concealNext then return end
 concealNext=now+.65
 local main=GamepadMainActionBarFrame
 local unit=main and main.PageUnit
 if not unit then return end
 -- The shoulder tabs and class-action glyphs are siblings of the bars.
 -- Keep the page logically visible for native paging, jump and interaction.
 suppress(unit)
 for _,side in ipairs({"Left","Right"}) do
  for _,part in ipairs({"ShoulderBackground","ShoulderIcon","ShoulderHighlight","ClassAction"}) do
   local field=side..part
   suppress(unit[field])
   suppress(_G["GamepadMainActionBarFramePageUnit"..field])
  end
 end
 local bars=unit.actionBars
 for _,name in ipairs({"topBar","rightBar","leftBar","bottomBar","stanceBar","friendlyTargetingBar","hostileTargetingBar","shortcutsBar"}) do
  suppress(bars and bars[name])
 end
 for _,field in ipairs({"LeftInputPrompt","RightInputPrompt","LeftIcon","RightIcon","CenteredIcons",
  "FriendlyTargetingActionBar","HostileTargetingActionBar","StanceBar"}) do suppress(unit[field]) end
 if type(unit.ModifierIcons)=="table" then for _,obj in pairs(unit.ModifierIcons) do suppress(obj) end end
 for _,name in ipairs(prefixes) do
  local id="GamepadMainActionBarFramePageUnit"..name
  suppress(_G[id])
  for n=1,8 do suppress(_G[id.."ActionButton"..n]) end
 end
end
function R.draw()
 local h=R.hub
 local show=h:GetAttribute("enabled") and h:GetAttribute("state-pass")~="yes"
 if GamepadRadial~=startMenu or (original and R.char.paused) then R.safe(placeStart) end
 R.hud:SetShown(show)
 R.hideNative(show)
 if not show then R.lastUnit=nil R.highlight:Hide() R.stopWheel() return end
 R.raidView(h,true)
 R.drawWheel()
end

-- Also called synchronously from the secure navigation handler. Only
-- paint our own frames here. Never touch native bars or change bindings.
local function drawBars(h)
 local f,l=R.current(),R.shownLayer()
 for k,b in pairs(R.orbs) do
  local page=(k=="LB" or k=="RB") and (l=="LB" or l=="RB" or l=="Pair") and "Base" or l
  local a,source=R.lookup(f,page,k)
  local arrow=h:GetAttribute("cursor") and not h:GetAttribute("blocked"..k)
   and h:GetAttribute("arrow"..page..k)
  if h:GetAttribute(f..":"..page..":"..k)=="Toggle" then arrow=nil end
  paint(b,a,page,k,arrow or nil,R.inheritedCaster(f,source,a))
  local hold=h:GetAttribute("held"..k)
  if hold then b.rim:SetColorTexture(1,.95,.45,1)
  elseif source and source~=f then b.rim:SetColorTexture(.55,.48,.36,1)
  else b.rim:SetColorTexture(.68,.49,.25,1) end
 end
end
function R.raidView(h,bars)
 if bars then drawBars(h) end
 local unit=h:GetAttribute("cursor") and h:GetAttribute("picked")
 -- Compact frames can appear late or be recycled without a new selection.
 local p=unit and R.frameFor(unit)
 if R.lastUnit~=unit or R.lastFrame~=p or R.rosterDirty then
  R.lastUnit=unit R.lastFrame=p R.rosterDirty=nil
  R.highlight:Hide()
  R.highlight:ClearAllPoints()
  if p then
   R.highlight:SetPoint("TOPLEFT",p,"TOPLEFT",-4,4)
   R.highlight:SetPoint("BOTTOMRIGHT",p,"BOTTOMRIGHT",4,-4)
   R.highlight:Show()
  end
 end
 R.notice:SetText(unit and ("+  "..(R.safe(UnitName,unit) or unit)) or
  (h:GetAttribute("cursor") and "Select an ally" or ""))
end
