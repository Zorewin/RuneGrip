local _,R=...
R.wheelSize=12
R.holdDelay=.20
local shoulderStart={}
-- Only the picture waits for a hold. The secure layer is already ready for
-- a fast chord, and a chord commits its picture on that very press.
function R.shownLayer()
 local h=R.hub
 local layer=R.layer()
 -- In raid mode a hold can replace an arrow. Show it as soon as it owns the key.
 if h:GetAttribute("cursor") then return layer end
 if (layer=="LB" or layer=="RB") and not h:GetAttribute("used"..layer) then
  local t=h:GetAttribute("since"..layer) or shoulderStart[layer]
  if t and GetTime()-t<R.holdDelay then return h:GetAttribute("tap"..layer) or "Base" end
 end
 return layer
end
local menu={character="CharacterMicroButton",profession="ProfessionMicroButton",book="SpellbookMicroButton",
 map="WorldMapMicroButton",bags="MainMenuBarBackpackButton",quests="QuestLogMicroButton",
 mounts="CollectionsMicroButton",social="SocialsMicroButton"}
local standard={jump=4,back=3,interact=1,inspect=2}
-- A D prefix carries a native command through the same encoding as spells.
local directCodes={run="DTOGGLEAUTORUN",openchat="DOPENCHAT",ping="DTOGGLEPINGSYSTEM"}
local commands={enemy="/targetenemy",friend="/targetfriend",self="/target player",clear="/cleartarget",
 focus="/focus",last="/targetlasttarget",trade="/trade"}
local groups={Base="topBar",LT="leftBar",RT="rightBar",["LT+RT"]="bottomBar",Pair="shortcutsBar"}
local order={Left=1,Up=2,Right=3,Down=4,X=1,Y=2,B=3,A=4}
local isFace={X=true,Y=true,A=true,B=true}
function R.native(layer,key)
 local main=GamepadMainActionBarFrame
 local bars=main and main.PageUnit and main.PageUnit.actionBars
 local bar=bars and bars[groups[layer]]
 local group=bar and bar[isFace[key] and "Right" or "Left"]
 local n=order[key]
 if n and layer=="Pair" then
  local index=n+(isFace[key] and 4 or 0)
  return _G["GamepadMainActionBarFramePageUnitShortcutsActionBarActionButton"..index] or
   (group and group["ActionButton"..n])
 end
 return n and group and group["ActionButton"..n]
end
function R.slot(layer,key)
 local b=R.native(layer,key)
 if not b then return end
 if layer~="Pair" then
  local bars=GamepadMainActionBarFrame.PageUnit.actionBars
  local stance=bars.stanceBar
  if stance and stance:IsVisible() and R.safe(stance.GetActionBarLinkedWithOverrideBar,stance)==bars[groups[layer]] then
   local g=stance[isFace[key] and "Right" or "Left"]
   b=g and g["ActionButton"..order[key]] or b
  end
 end
 return b
end
function R.slotID(b)
 if not b then return end
 local slot=R.safe(b.CalculateAction,b)
 if slot and slot>0 then return slot end
 local id=b:GetID()
 if id and id>0 then return id+12*((b:GetAttribute("actionpage") or R.safe(GetActionBarPage) or 1)-1) end
end
local function press(name)
 if not name then return "" end
 return "/click "..name.." LeftButton 1\n/click "..name.." LeftButton 0"
end
local function nativeName(k)
 local b=R.native("Base",k)
 return b and b:GetName()
end
-- Build an optional second action out of combat. It uses the client's spell
-- name lookup for the learned rank and never creates or edits a saved macro.
local petActive
local function petCast(id,name,mode)
 if mode=="Ally" then return end
 local harmful=R.safe(C_Spell and C_Spell.IsSpellHarmful,id)
 if harmful==nil then harmful=R.safe(IsHarmfulSpell,name) end
 if harmful~=true and harmful~=1 then return end
 local aim=mode=="Cursor" and "[@cursor] " or ""
 return "M/petattack [@target,harm,nodead]\n/cast "..aim..name
end
function R.encode(a,withPet)
 if not a then return nil end
 local id=a.id
 if a.kind=="spell" then
  local current,n,_,row=R.resolveSpell(id)
  if not n then return "-" end
  local mode=R.aim(a)
  local extra=withPet and petCast(current,n,mode) or nil
  if mode=="Cursor" then return "M/cast [@cursor] "..n,extra end
  -- Never pin a saved or unconfirmed rank. Keep WoW's name lookup as fallback.
  if row and row.rank and not R.bookDirty and (R.safe(IsPlayerSpell,current) or R.safe(IsSpellKnown,current)) then
   n=current
  end
  return (mode=="Ally" and "H" or "S")..n,extra
 end
 if a.kind=="mount" then return "S"..(R.spell(id) or a.name) end
 if a.kind=="item" then return "Iitem:"..id end
 if a.kind=="macro" then
  local _,_,body,index=R.macroInfo(a)
  if index then return "K"..index end
  return body and "M"..body or "-"
 end
 if a.kind=="pet" then return R.isPetSlot(id) and "p"..id or "-" end
 if R.petCommands[id] then return "p/"..id end
 if directCodes[id] then return directCodes[id] end
 if id=="fish" then return "M"..R.fishingMacro() end
 if id=="mini" then
  -- Prepare the normal Map binding as fallback. Never toggle Blizzard
  -- windows from the addon-side handler for the zone overlay.
  if R.hasArt==nil then R.hasArt=R.zoneArt()~=nil end
  if R.hasArt then return "Umini" end
  id="map"
 end
 if id=="editor" or id=="look" or id=="channel" or id=="near" or id=="sheathe" then return "U"..id end
 if id=="raid" then return "Toggle" end
 if id=="context" then return "Context" end
 if id=="health" or id=="mana" then return "M"..R.sequence(R.orders[id]) end
 if R.wheels[id] then return "W"..id end
 if commands[id] then return "M"..commands[id] end
 if menu[id] then
  local name=menu[id]
  if not _G[name] and id=="map" then name="QuestLogMicroButton" end
  if not _G[name] and id=="book" then name="SpellBookMicroButton" end
  return "M/click "..name
 end
 if standard[id] then
  local n=nativeName(({"X","Y","B","A"})[standard[id]])
  if id=="jump" and n then return "J"..n end
  return "M"..press(n)
 end
 return "-"
end

-- Set up the fixed gameplay bindings only on entry or when a game window releases them.
-- A separate owner swaps just direct commands and modified menu keys during combat.
local rebind=[=[
self:ClearBindings()
local extra=self:GetFrameRef("extra")
extra:ClearBindings()
if not self:GetAttribute("enabled") or self:GetAttribute("state-pass")=="yes" then return end
if self:GetAttribute("state-combat")~="yes" then
 if self:GetAttribute("panel") then return end
 if self:GetAttribute("edit") then
  -- Clearing our overrides alone would reveal Blizzard's gameplay actions.
  -- Claim the navigation keys for the editor until it closes.
  for i=1,self:GetAttribute("keyCount") do
   local k=self:GetAttribute("key"..i)
   local nav=self:GetAttribute("nav"..k)
   if nav then
    local pad=self:GetAttribute("pad"..k)
    for p=1,self:GetAttribute("mods"..k) do
     self:SetBindingClick(true,self:GetAttribute("prefix"..p)..pad,nav,"LeftButton")
    end
   end
  end
  return
 end
end
for i=1,self:GetAttribute("keyCount") do
 local k=self:GetAttribute("key"..i)
 local pad=self:GetAttribute("pad"..k)
 if pad and k~="Start" and k~="Select" and not self:GetAttribute("blocked"..k) then
  for p=1,self:GetAttribute("mods"..k) do
   self:SetBindingClick(true,self:GetAttribute("prefix"..p)..pad,"RuneGripPress"..k,"LeftButton")
  end
 end
end
self:RunAttribute("change")
]=]
local change=[=[
local extra=self:GetFrameRef("extra")
extra:ClearBindings()
if not self:GetAttribute("enabled") or self:GetAttribute("state-pass")=="yes" then return end
if (self:GetAttribute("edit") or self:GetAttribute("panel")) and self:GetAttribute("state-combat")~="yes" then return end
if self:GetAttribute("wheel") then
 if self:GetAttribute("state-combat")=="yes" then
  for p=1,self:GetAttribute("prefixCount") do
   local key=self:GetAttribute("prefix"..p).."PADRSTICK"
   extra:SetBindingClick(true,key.."UP","RuneGripWheelStick","UP")
   extra:SetBindingClick(true,key.."RIGHT","RuneGripWheelStick","RIGHT")
   extra:SetBindingClick(true,key.."DOWN","RuneGripWheelStick","DOWN")
   extra:SetBindingClick(true,key.."LEFT","RuneGripWheelStick","LEFT")
  end
  if not self:GetAttribute("wheelInput") then self:RunAttribute("aim") end
 end
 return
end
local layer=self:GetAttribute("layer") or "Base"
local form=self:GetAttribute("state-form") or "Base"
local active=self:GetAttribute("cursor")
for i=1,self:GetAttribute("dynamicN") do
 local k=self:GetAttribute("dynamic"..i)
 local pad=self:GetAttribute("pad"..k)
 local act=self:GetAttribute(form..":"..layer..":"..k)
 local arrow=active and self:GetAttribute("arrow"..layer..k) and act~="Toggle"
 local special=(k=="Start" or k=="Select")
 local binding
 if pad and not self:GetAttribute("blocked"..k) and act and not arrow then
  binding=act:sub(1,1)=="D" and act:sub(2) or nil
  if binding or special then
   for p=1,self:GetAttribute("mods"..k) do
    local key=self:GetAttribute("prefix"..p)..pad
    if binding then extra:SetBinding(true,key,binding)
    else extra:SetBindingClick(true,key,"RuneGripPress"..k,"LeftButton") end
   end
  end
 end
 -- Record the requested command independently of the underlying click.
 self:SetAttribute("command"..k,binding)
end
]=]
-- Store the choice on the secure hub so a centred stick, the D-pad and A
-- all refer to the same entry. Only hardware input and state changes call this.
local aim=[=[
local button,down=...
local kind=self:GetAttribute("wheel")
if not kind or not self:GetAttribute("enabled") or self:GetAttribute("state-pass")=="yes" then return end
local page=self:GetAttribute("page") or 1
local n=self:GetAttribute("size"..kind..page..":") or 0
if n==0 then return end
local pad=GetGamePadState()
local stick=pad and pad.sticks and pad.sticks[2]
local x=stick and stick.x or 0
local y=stick and stick.y or 0
local length=x*x+y*y
if button then
 -- A direction can arrive before the analogue sample, or only come up
 -- if the stick was moving when we bound it. Ignore spring-back after
 -- a choice, but allow a turn around the rim to refine the sector.
 local prior=self:GetAttribute("wheelInput")
 if not down and prior and (prior=="step" or length<.49) then return end
 if length<.12 then
  x=button=="RIGHT" and 1 or button=="LEFT" and -1 or 0
  y=button=="UP" and 1 or button=="DOWN" and -1 or 0
  if x==0 and y==0 then return end
 end
elseif length<=.16 then return end
local best,score=1,-10
for j=1,n do
 local dot=x*self:GetAttribute("x"..n..":"..j)+y*self:GetAttribute("y"..n..":"..j)
 if dot>score then best,score=j,dot end
end
self:SetAttribute("pick",best)
self:SetAttribute("wheelInput","stick")
]=]
local axis=[=[
self:GetFrameRef("hub"):RunAttribute("aim",button,down)
return false
]=]
-- Shared by delivered presses, a quick chord before the modifier event,
-- and resuming gameplay after a window consumed a release. A sample is
-- for this press only and must never change the displayed layer.
local chooseLayer=[=[
local sample=...
local lb,rb,lt,rt
if sample then
 local state=GetGamePadState()
 local buttons=state and state.buttons
 if not buttons then return "Base" end
 lb=buttons[self:GetAttribute("lbIndex") or 0]
 rb=buttons[self:GetAttribute("rbIndex") or 0]
 lt=buttons[self:GetAttribute("ltIndex") or 0]
 rt=buttons[self:GetAttribute("rtIndex") or 0]
else
 lb,rb=self:GetAttribute("heldLB"),self:GetAttribute("heldRB")
 lt,rt=self:GetAttribute("heldLT"),self:GetAttribute("heldRT")
end
local layer=lb and rb and "Pair" or lb and "LB" or rb and "RB"
 or lt and rt and "LT+RT" or lt and "LT" or rt and "RT" or "Base"
if not sample then self:SetAttribute("layer",layer) end
return layer
]=]
-- Only a hardware press may execute an action. This snippet is compiled by WoW's
-- secure handler. It reads a preconfigured table, never the insecure visual icons.
local click=[=[
local h=self:GetFrameRef("hub")
local k=self:GetAttribute("key")
self:SetAttribute("type",nil)
self:SetAttribute("typerelease",nil)
self:SetAttribute("unit",nil)
self:SetAttribute("macro",nil)
self:SetAttribute("macrotext",nil)
self:SetAttribute("pressAndHoldAction",nil)
self:SetAttribute("useOnKeyDown",true)
if not h:GetAttribute("enabled") or h:GetAttribute("state-pass")=="yes" then return end
if (h:GetAttribute("panel") or h:GetAttribute("edit")) and h:GetAttribute("state-combat")~="yes" then return end
local bumper=k=="LB" or k=="RB"
local trigger=k=="LT" or k=="RT"
local layer=h:GetAttribute("layer") or "Base"
if self:GetAttribute("rear") and down==false then
 self:SetAttribute("rear",nil)
 self:CallMethod("Utility","front")
 return
end
local tap=nil
local wheel=h:GetAttribute("wheel")
local form=h:GetAttribute("state-form") or "Base"
if down==false then
 -- The opener (e.g. RB + Right) may be released while already aiming.
 if wheel and not h:GetAttribute("wheelInput") and h:GetAttribute("state-combat")=="yes" then
  h:RunAttribute("aim")
 end
 local up=self:GetAttribute("upMacro")
 self:SetAttribute("upMacro",nil)
 if up then
  self:SetAttribute("useOnKeyDown",false)
  self:SetAttribute("type","macro")
  self:SetAttribute("macrotext",up)
  return
 end
end
if bumper and down and not wheel and (layer=="LT" or layer=="RT" or layer=="LT+RT")
 and h:GetAttribute(form..":"..layer..":"..k)=="Ulook" then
 self:SetAttribute("rear",true)
 self:CallMethod("Utility","rear")
 return
end
if bumper or trigger then
 local prior=h:GetAttribute("held"..k)
 if down then
  h:SetAttribute("held"..k,true)
  if bumper then
   h:SetAttribute("used"..k,nil)
   h:SetAttribute("since"..k,GetTime and GetTime() or nil)
   local other=k=="LB" and "RB" or "LB"
   if h:GetAttribute("held"..other) then
    h:SetAttribute("used"..k,true)
    h:SetAttribute("used"..other,true)
   end
   h:SetAttribute("tap"..k,layer)
   if wheel then
    h:SetAttribute("used"..k,true)
    local pages=h:GetAttribute("pages"..wheel) or 1
    if pages>1 then
     local page=((h:GetAttribute("page") or 1)-1+(k=="RB" and 1 or -1))%pages+1
     h:SetAttribute("page",page)
     h:SetAttribute("pick",1)
     h:SetAttribute("wheelInput","step")
    end
   end
  else
   if h:GetAttribute("heldLB") then h:SetAttribute("usedLB",true) end
   if h:GetAttribute("heldRB") then h:SetAttribute("usedRB",true) end
  end
 else
  h:SetAttribute("held"..k,nil)
  if bumper and prior and not wheel and not h:GetAttribute("used"..k) then
   local t=h:GetAttribute("since"..k)
   if not t or not GetTime or GetTime()-t<h:GetAttribute("holdDelay") then tap=h:GetAttribute("tap"..k) or "Base" end
  end
 end
 layer=h:RunAttribute("chooseLayer")
 -- All modifier variants are already bound while a wheel is up.
 if not wheel then
  h:RunAttribute("change")
  if h:GetAttribute("cursor") then h:CallMethod("RaidView",true) end
 end
 if not tap then return end
 layer=tap
 self:SetAttribute("useOnKeyDown",false)
else
 if down==false then return end
 if h:GetAttribute("heldLB") then h:SetAttribute("usedLB",true) end
 if h:GetAttribute("heldRB") then h:SetAttribute("usedRB",true) end
 -- While selecting allies, trust only delivered modifier events. A raw
 -- sample can still report a released trigger or a partial squeeze.
 if layer=="Base" and not h:GetAttribute("cursor") then
  layer=h:RunAttribute("chooseLayer",true)
 end
end
local path=form..":"..layer..":"..k
local action=h:GetAttribute(path)
local dir=h:GetAttribute("cursor") and h:GetAttribute("arrow"..layer..k)
if wheel then
 local page=h:GetAttribute("page") or 1
 local prefix=wheel..page..":"
 local n=h:GetAttribute("size"..prefix) or 0
 if k=="Left" or k=="Up" or k=="Right" or k=="Down" then
  local i=h:GetAttribute("pick") or 1
  if n>0 then
   h:SetAttribute("pick",(i-1+((k=="Right" or k=="Down") and 1 or -1))%n+1)
   h:SetAttribute("wheelInput","step")
  end
  return
 end
 if k~="A" and k~="B" then return end
 if k=="A" then h:RunAttribute("aim") end
 local i=h:GetAttribute("pick") or 1
 h:SetAttribute("wheel",nil)
 h:CallMethod("WheelMode",false)
 h:RunAttribute("change")
 if k=="B" or n==0 then return end
 action=h:GetAttribute("entry"..prefix..i)
elseif dir and action~="Toggle" then
 local i=h:GetAttribute("index") or 1
 local n=h:GetAttribute("members") or 1
 for j=1,n do
  i=h:GetAttribute(dir..i) or 1
  local u=h:GetAttribute("unit"..i)
  if u and SecureCmdOptionParse("[@"..u..",exists] yes; no")=="yes" then
   h:SetAttribute("index",i)
   h:SetAttribute("picked",u)
   h:CallMethod("RaidView",false)
   break
  end
 end
 return
end
if not action or action=="-" then return end
if not wheel then h:CallMethod("Pulse",k) end
-- Check the pet and target on this press, including pet changes in combat.
-- Wheel and raid navigation have priority over any spell behind the button.
local sendPet=not wheel and h:GetAttribute("petKey"..k)
 and SecureCmdOptionParse("[@pet,exists,nodead] y; n")=="y"
 and SecureCmdOptionParse("[@target,harm,nodead] y; n")=="y"
if sendPet then action=h:GetAttribute("petCast:"..path) or action end
if action=="Toggle" then
 h:SetAttribute("cursor",not h:GetAttribute("cursor"))
 h:RunAttribute("change")
 h:CallMethod("RaidView",true)
 return
end
if action=="FriendOrClear" then
 -- Decide once on this tap. Clearing must never fall through to a friendly unit.
 action=SecureCmdOptionParse("[@target,harm] y; n")=="y" and "M/cleartarget" or "M/targetfriend"
elseif action=="Context" then
 local state=SecureCmdOptionParse("[@softinteract,exists,dead] corpse; [nocombat,@softinteract,exists,noharm] talk; [nocombat] world; [harm,nodead][@softenemy,harm,nodead][@softinteract,exists][help,noplayer,nodead] enemy; try")
 local interact=h:GetAttribute("interact") or ""
 local use=state=="corpse" or state=="talk" or (state=="world" and h:GetAttribute("nearObject"))
 if state~="corpse" and state~="try" and h:GetAttribute("tooFar") and SecureCmdOptionParse("[nocombat] y; n")=="y" then use=false end
 if use and interact~="" then action="M"..interact
 elseif state=="try" and interact~="" then action="M"..interact.."\n/targetenemy"
 else action="M/targetenemy" end
end
local kind=action:sub(1,1)
local value=action:sub(2)
if kind=="W" then
 h:SetAttribute("page",1)
 h:SetAttribute("pick",1)
 h:SetAttribute("wheelInput",nil)
 h:SetAttribute("wheel",value)
 h:RunAttribute("change")
 h:CallMethod("WheelMode",true)
elseif kind=="p" then
 if SecureCmdOptionParse("[@pet,exists,nodead] y; n")~="y" then return end
 local slot=tonumber(value)
 if slot then
  self:SetAttribute("action",slot)
  self:SetAttribute("type","pet")
 else
  self:SetAttribute("macrotext",value)
  self:SetAttribute("type","macro")
 end
elseif kind=="K" then
 self:SetAttribute("macro",tonumber(value))
 self:SetAttribute("type","macro")
elseif kind=="U" then
 if value=="look" then
  if down then self:SetAttribute("rear",true) self:CallMethod("Utility","rear") end
 else self:CallMethod("Utility",value) end
elseif kind=="M" and value~="" then
 self:SetAttribute("macrotext",value)
 self:SetAttribute("type","macro")
elseif kind=="S" or kind=="H" then
 if kind=="H" and h:GetAttribute("cursor") then
  local who=h:GetAttribute("picked")
  if not who or SecureCmdOptionParse("[@"..who..",exists,help] y; n")~="y" then
   h:CallMethod("TraceCast",value.." skipped, no friendly selection")
   return
  end
  self:SetAttribute("unit",who)
  h:CallMethod("TraceCast",value.." to "..who)
 else h:CallMethod("TraceCast",value.." using normal targeting") end
 self:SetAttribute("spell",tonumber(value) or value)
 self:SetAttribute("type","spell")
elseif kind=="I" then
 self:SetAttribute("item",value)
 self:SetAttribute("type","item")
elseif kind=="J" then
 local release="/click "..value.." LeftButton 0"
 local start="/click "..value.." LeftButton 1"
 if down then self:SetAttribute("upMacro",release) else start=start.."\n"..release end
 self:SetAttribute("macrotext",start)
 self:SetAttribute("type","macro")
elseif kind=="N" then
 local b=h:GetFrameRef("slot"..value)
 local stance=h:GetFrameRef("stance"..k)
 if stance and stance:IsVisible() and h:GetAttribute("covered")==layer then b=stance end
 if b then
  local id=b:GetID()
  if id and id>0 and layer~="Pair" then
   id=id+12*((b:GetAttribute("actionpage") or GetActionBarPage())-1)
   local what,spell=GetActionInfo(id)
   local routing=what=="spell" and spell and h:GetAttribute("nativeSpell"..spell)
   if sendPet and what=="spell" and spell then
    routing=h:GetAttribute("petNative"..spell) or routing
   end
   if routing and routing:sub(1,1)=="M" then
    self:SetAttribute("macrotext",routing:sub(2))
    self:SetAttribute("type","macro")
   else
    if routing=="H" and h:GetAttribute("cursor") then
     local who=h:GetAttribute("picked")
     if not who or SecureCmdOptionParse("[@"..who..",exists,help] y; n")~="y" then return end
     self:SetAttribute("unit",who)
    end
    self:SetAttribute("action",id)
    self:SetAttribute("type","action")
   end
  else
   self:SetAttribute("macrotext",h:GetAttribute("click"..value))
   self:SetAttribute("type","macro")
  end
 end
end
]=]
R.secure={click=click,rebind=rebind,change=change,aim=aim,axis=axis,chooseLayer=chooseLayer}

local prefixes={"","SHIFT-","CTRL-","ALT-","CTRL-SHIFT-","ALT-SHIFT-","ALT-CTRL-","ALT-CTRL-SHIFT-"}
-- Clear everything only on mode changes (editor, pause, disconnect).
local function resetLayer()
 local h=R.hub
 for _,k in ipairs({"LT","RT","LB","RB"}) do
  h:SetAttribute("held"..k,nil)
  h:SetAttribute("used"..k,nil)
 end
 h:SetAttribute("layer","Base")
 h:SetAttribute("wheel",nil)
 if R.ring then R.stopWheel() end
 if R.rear then R.utility(nil,"front") end
end
-- Native windows can replace our bindings while a modifier is still down,
-- and consume its eventual release. Sample only during those transitions.
local modIndex={LB="lbIndex",RB="rbIndex",LT="ltIndex",RT="rtIndex"}
local function syncHeld(h)
 local state=R.safe(C_GamePad and C_GamePad.GetDeviceMappedState)
 local buttons=state and state.buttons
 if not buttons or R.rear or R.edit or not h:GetAttribute("enabled") or h:GetAttribute("state-pass")=="yes" then return end
 local changed=false
 for key,attr in pairs(modIndex) do
  local index=h:GetAttribute(attr)
  local down=buttons[index or 0]
  if type(down)=="boolean" and down~=(h:GetAttribute("held"..key)==true) then
   h:SetAttribute("held"..key,down or nil)
   -- A recovered shoulder press has no trustworthy start time. Never tap it.
   h:SetAttribute("used"..key,down or nil)
   changed=true
  end
 end
 if changed then SecureHandlerExecute(h,[[self:RunAttribute("chooseLayer")]]) end
 return changed
end
local checking
function R.checkRelease()
 if not checking or R.locked() or GetTime()<checking then return end
 checking=GetTime()+.10
 local h=R.hub
 if h:GetAttribute("layer")=="Base" then checking=nil return end
 if syncHeld(h) then SecureHandlerExecute(h,change) end
end
function R.padOn()
 local cv=C_CVar and C_CVar.GetCVar or GetCVar
 return R.safe(cv,"GamePadEnable")~="0" and R.safe(cv,"InputDeviceInterfaceStyle")~="0"
end
function R.physicalFor(key)
 return R.physical[key] or R.db.opts.grips[key]
end
-- Some native windows clear their footer before the replacement is ready.
-- While Blizzard retains focus, keep the same face and D-pad reservations
-- as its input catcher. Stacked bindings still own their specific keys.
local function gameKeys(owner)
 local m=GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
 local keys={}
 if owner=="window" then
  for k in pairs(order) do keys[R.physical[k]]=true end
 end
 for _,set in ipairs(m and m.bindingSetStack or {}) do
  if not set.treatBindsAsCore and set.name~="Core" then
   for key,binding in pairs(set.bindings or {}) do
    if type(key)=="string" and binding~=nil then keys[key:match("[^%-]+$")]=true end
   end
  end
 end
 return keys
end
-- A conversation can lead directly to a bank or quest. Their gamepad
-- footers can own A/B even while the stack has only core bindings.
-- Observe visibility without opening, closing or focusing Blizzard panels.
local panels={"PlayerSpellsFrame","TalentFrame","PlayerTalentFrame","ClassTalentFrame",
 "ClassTalentsFrame","TalentsFrame","SpellBookFrame","GamepadRadial",
 "GossipFrame","BankFrame","QuestFrame"}
local closing
function R.panelOwner()
 for i=1,#panels do
  local f=rawget(_G,panels[i])
  if type(f)=="table" and f.IsVisible and f:IsVisible() then
   closing=nil
   return panels[i]
  end
 end
 -- Cover the gap between Start disappearing and the selected window
 -- appearing. Let Blizzard finish removing the old footer on B/Escape.
 if R.hub:GetAttribute("panel") then
  closing=closing or GetTime()+.15
  if GetTime()<closing then return "closing" end
 else closing=nil end
end
-- Panels yield the whole controller. Other windows share it per button.
-- This lookup avoids allocating a binding table on each UI frame.
function R.inputOwner()
 if R.panelOwner() then return "panel" end
 local m=GamepadMode and GamepadMode.FrameControlsManager
 if m and m.isUIFocused then return "window" end
 return "gameplay"
end
-- Only chat and failed auto-loot lend their keys back on combat entry.
-- Keep the snapshot through a close until the queued rebind actually runs.
local lootKeys={"A","B","X","Y","Left","Right","Up","Down","LT","RT"}
local chatKeys=R.copy(lootKeys)
chatKeys[#chatKeys+1]="LB" -- docked chat tabs
chatKeys[#chatKeys+1]="RB"
local function combatSource()
 local m=GamepadMode and GamepadMode.FrameControlsManager
 local frames=m and m.shownFrames
 local f=m and m.focusedFrame
 if frames and #frames>1 then return end
 if f and f==LootFrame then
  if R.lootState=="full" and m.isUIFocused and frames and frames[1]==f and f:IsVisible() then
   return f,lootKeys
  end
  return
 end
 -- The binding stack can update before FrameControlsManager has focus.
 -- Match a real Blizzard chat box, never a search box or a text prompt.
 if not f then
  local box=R.safe(GetCurrentKeyBoardFocus) or R.safe(ChatFrameUtil and ChatFrameUtil.GetActiveWindow)
  local name=box and R.safe(box.GetName,box)
  local parent=name and name:match("^(ChatFrame%d+)EditBox$")
  f=parent and rawget(_G,parent)
  if not f or f.editBox~=box then return end
 end
 if frames and frames[1] and frames[1]~=f then return end
 local name=R.safe(f.GetName,f)
 if name and name:match("^ChatFrame%d+$") and rawget(_G,name)==f then return f,chatKeys end
end
function R.markCombatKeys()
 if R.locked() then return end
 local h=R.hub
 local n=0
 local frame,keys=combatSource()
 if keys and not R.edit and h:GetAttribute("enabled") then
  for _,k in ipairs(keys) do
   if h:GetAttribute("blocked"..k) then
    n=n+1 h:SetAttribute("combatKey"..n,k)
   end
  end
 end
 R.combatFrame=n>0 and frame or nil
 h:SetAttribute("combatKeyCount",n>0 and n or nil)
end
-- Only the gamepad intro tracker pushes newly learned spells onto the
-- hidden gamepad bars. Leave regular action bars and their contents alone.
local introEvents={"SPELL_PUSHED_TO_ACTIONBAR","SPELL_PUSHED_TO_FLYOUT_ON_ACTIONBAR"}
local mutedIntro,mutedEvents
local function syncIntros(enabled)
 local tracker=enabled and R.dual and GamepadIconIntroTracker or nil
 if mutedIntro==tracker then return end
 if mutedIntro then
  for _,ev in ipairs(mutedEvents) do mutedIntro:RegisterEvent(ev) end
  mutedIntro,mutedEvents=nil,nil
 end
 if not tracker or not tracker.IsEventRegistered then return end
 mutedIntro,mutedEvents=tracker,{}
 for _,ev in ipairs(introEvents) do
  if tracker:IsEventRegistered(ev) then
   tracker:UnregisterEvent(ev)
   mutedEvents[#mutedEvents+1]=ev
  end
 end
end
-- Verify the command that actually won the secure layer/raid decision.
-- A surviving click is not sufficient when the layer requests a direct bind.
local function missing(h,key,modified)
 local pad=R.physical[key]
 local command=h:GetAttribute("command"..key)
 for i=1,modified and #prefixes or 1 do
  local actual=GetBindingAction(prefixes[i]..pad,true) or ""
  if command then
   if actual~=command then return true end
  elseif not actual:find("RuneGripPress"..key,1,true) then return true end
 end
 return false
end
function R.bindingsLost(wide)
 local h=R.hub
 if not h:GetAttribute("enabled") or h:GetAttribute("state-pass")=="yes"
  or h:GetAttribute("wheel") or R.boundOwner~="gameplay"
  or R.inputOwner()~="gameplay" or not R.padOn() or next(gameKeys()) then return false end
 -- Outside a switch only check A and controls with a native command on
 -- some layer. That also catches a ping left behind after releasing RB.
 if not wide and missing(h,"A") then return true end
 local count=wide and #R.allKeys or h:GetAttribute("dynamicN")
 for i=1,count do
  local key=wide and R.allKeys[i] or h:GetAttribute("dynamic"..i)
  if R.physical[key] and key~="Start" and key~="Select" and missing(h,key,wide) then return true end
 end
 return false
end
function R.bind(reset)
 if R.locked() then R.pending=true return end
 local h=R.hub
 local enabled=not R.char.paused and R.padOn()
 syncIntros(enabled)
 R.keepCursor(enabled)
 local owner=enabled and R.inputOwner() or nil
 local panel=owner=="panel" or nil
 local previous=h:GetAttribute("panel")
 if panel and previous and reset~=true then return end
 local blocked=panel and {} or gameKeys(owner)
 R.boundOwner=owner
 h:SetAttribute("enabled",enabled)
 h:SetAttribute("panel",panel)
 if R.edit then R.editorPad(not panel) end
 if panel then R.stopZoom() end
 if panel or reset==true or not enabled then
  checking=nil resetLayer()
 elseif previous or reset=="window" or R.windowPending then
  syncHeld(h)
  checking=h:GetAttribute("layer")~="Base" and 0 or nil
 end
 R.windowPending=nil
 if not h:GetAttribute("enabled") then R.hideTools() end
 h:SetAttribute("edit",R.edit~=nil)
 for _,k in ipairs(R.allKeys) do
  local code=R.physicalFor(k)
  h:SetAttribute("pad"..k,code)
  h:SetAttribute("mods"..k,code and code:match("^PAD") and #prefixes or 1)
  h:SetAttribute("blocked"..k,code and blocked[code] or nil)
 end
 if R.combatFrame or owner=="window" or next(blocked) then R.markCombatKeys() end
 SecureHandlerExecute(h,rebind)
end
function R.createHub()
 local h=CreateFrame("Frame","RuneGripHub",UIParent,"SecureHandlerStateTemplate")
 R.hub=h
 local extra=CreateFrame("Frame","RuneGripDirect",UIParent,"SecureHandlerBaseTemplate")
 SecureHandlerSetFrameRef(h,"extra",extra)
 h:SetAttribute("holdDelay",R.holdDelay)
 h.TraceCast=function(_,detail)
  if not R.traceUntil then return end
  if GetTime()<=R.traceUntil then R.say("Requested "..detail) end
  R.traceUntil=nil
 end
 h:SetAttribute("chooseLayer",chooseLayer)
 h:SetAttribute("aim",aim)
 h:SetAttribute("change",change)
 h:SetAttribute("rebind",rebind)
 h:SetAttribute("enabled",false)
 R.allKeys=R.copy(R.keys)
 table.insert(R.allKeys,"LT") table.insert(R.allKeys,"RT")
 h:SetAttribute("keyCount",#R.allKeys)
 h:SetAttribute("prefixCount",#prefixes)
 for i,p in ipairs(prefixes) do h:SetAttribute("prefix"..i,p) end
 local stick=CreateFrame("Button","RuneGripWheelStick",UIParent,"SecureActionButtonTemplate,SecureHandlerBaseTemplate")
 stick:SetSize(1,1) stick:SetPoint("TOPLEFT",UIParent,"TOPLEFT",-50,50)
 stick:RegisterForClicks("AnyDown","AnyUp")
 stick:SetAttribute("pressAndHoldAction",true)
 SecureHandlerSetFrameRef(stick,"hub",h)
 SecureHandlerWrapScript(stick,"OnClick",stick,axis)
 for i,k in ipairs(R.allKeys) do
  local b=CreateFrame("Button","RuneGripPress"..k,UIParent,"SecureActionButtonTemplate,SecureHandlerBaseTemplate")
  b:SetSize(1,1) b:SetPoint("TOPLEFT",UIParent,"TOPLEFT",-50,50)
  b:RegisterForClicks("AnyDown","AnyUp")
  b.Utility=R.utility
  b:SetAttribute("key",k)
  h:SetAttribute("key"..i,k)
  if R.physical[k] and k~="Start" then h:SetAttribute("nav"..k,"RuneGripMenu"..k) end
  SecureHandlerSetFrameRef(b,"hub",h)
  SecureHandlerWrapScript(b,"OnClick",b,click)
  if k=="LB" or k=="RB" then
   b:HookScript("OnClick",function(self,_,down)
    self.token=(self.token or 0)+1
    local serial=self.token
    -- Some secure environments don't expose GetTime. The HUD still has a clock.
    shoulderStart[k]=down and GetTime() or nil
    if down then C_Timer.After(R.holdDelay,function()
     if not R.locked() and self.token==serial and h:GetAttribute("held"..k) then h:SetAttribute("used"..k,true) end
    end) end
   end)
  end
 end
 R.directions={}
 for n=1,R.wheelSize do
  R.directions[n]={}
  for i=1,n do
   local angle=math.pi*2*(i-1)/n
   local x,y=math.sin(angle),math.cos(angle)
   R.directions[n][i]={x,y}
   h:SetAttribute("x"..n..":"..i,x)
   h:SetAttribute("y"..n..":"..i,y)
  end
 end
 h:SetAttribute("_onstate-form",change)
 h:SetAttribute("_onstate-pass",[[
  if newstate=="yes" then self:SetAttribute("wheel",nil) end
 ]]..rebind)
 h:SetAttribute("_onstate-combat",[[
  if newstate=="yes" then self:SetAttribute("edit",nil) end
  -- At combat end, give chat or loot its keys until the live UI refreshes.
  for i=1,self:GetAttribute("combatKeyCount") or 0 do
   self:SetAttribute("blocked"..self:GetAttribute("combatKey"..i),newstate~="yes" and true or nil)
  end
 ]]..rebind)
 resetLayer()
 RegisterStateDriver(h,"pass","[vehicleui][overridebar][possessbar] yes; no")
 RegisterStateDriver(h,"combat","[combat] yes; no")
end
local function rememberNative(h)
 h:SetAttribute("interact",press(nativeName("X")))
 local main=GamepadMainActionBarFrame
 local bars=main and main.PageUnit and main.PageUnit.actionBars
 local stance=bars and bars.stanceBar
 local cover=stance and R.safe(stance.GetActionBarLinkedWithOverrideBar,stance)
 h:SetAttribute("covered",nil)
 R.nativeKeys={}
 for layer,group in pairs(groups) do
  if cover and bars[group]==cover then h:SetAttribute("covered",layer) end
  for key in pairs(order) do
   local b=R.native(layer,key)
   local path=layer..key
   if b then
    SecureHandlerSetFrameRef(h,"slot"..path,b)
    h:SetAttribute("click"..path,press(b:GetName()))
    R.nativeKeys[path]="N"..path
   end
  end
 end
 if stance then
  for k,index in pairs(order) do
   local side=stance[isFace[k] and "Right" or "Left"]
   local btn=side and side["ActionButton"..index]
   if btn then SecureHandlerSetFrameRef(h,"stance"..k,btn) end
  end
 end
end
-- Cache only spell targeting rules. The slot itself is read at press time so a
-- Blizzard page or stance change cannot keep a stale button active.
function R.readNative(id)
 if R.dual or not GetActionInfo then return end
 if R.locked() then R.rescan=true return end
 local what,spell=R.safe(GetActionInfo,id)
 if what=="spell" and spell then
  local code,extra=R.encode(R.action("spell",spell),petActive)
  if petActive then R.hub:SetAttribute("petNative"..spell,extra) end
  if code:sub(1,1)=="M" or code:sub(1,1)=="H" then
   R.hub:SetAttribute("nativeSpell"..spell,code:sub(1,1)=="H" and "H" or code)
  end
 end
end
local function bindWheel(kind,entries)
 local h=R.hub
 local pages=math.max(1,math.ceil(#entries/R.wheelSize))
 if h:GetAttribute("wheel")==kind then
  local p,i=h:GetAttribute("page") or 1,h:GetAttribute("pick") or 1
  -- A newly active quest can sort ahead of the item currently highlighted.
  local old=R.ring and R.ring.items
  local selected=old and old[(p-1)*R.wheelSize+i]
  if kind=="quest" and selected and selected.id then
   for j,e in ipairs(entries) do
    if e.id==selected.id then
     p=math.ceil(j/R.wheelSize) i=(j-1)%R.wheelSize+1
     break
    end
   end
  end
  p=math.min(pages,p)
  h:SetAttribute("page",p)
  h:SetAttribute("pick",math.max(1,math.min(#entries-(p-1)*R.wheelSize,i)))
 end
 h:SetAttribute("pages"..kind,pages)
 for page=1,pages do
  local prefix=kind..page..":"
  local size=math.min(R.wheelSize,#entries-R.wheelSize*(page-1))
  h:SetAttribute("size"..prefix,size)
  for i=1,size do
   local entry=entries[(page-1)*R.wheelSize+i]
   h:SetAttribute("entry"..prefix..i,entry.code or ("M"..entry.text))
  end
 end
end
local function updateWheel(kind,entries)
 local old=R.wheels[kind]
 if #entries==#old then
  local same=true
  for i,e in ipairs(entries) do
   local prev=old[i]
   if prev.id~=e.id or prev.name~=e.name or prev.icon~=e.icon then same=false break end
  end
  if same then return end
 end
 R.wheels[kind]=entries
 bindWheel(kind,entries)
 R.dirty=true
end
function R.refreshBagWheels()
 if R.locked() then R.pending=true return end
 local quest,food=R.scan(true)
 updateWheel("quest",quest)
 updateWheel("food",food)
end
local function prepareControls(h,pets)
 if pets and not petActive then R.rescan=true end
 petActive=pets~=nil
 -- Native spell routing is only used by single-spec fallback slots.
 if R.dual then
  R.scanned,R.rescan=nil,nil
 elseif not R.scanned or R.rescan then
  for i=1,1000 do R.readNative(i) end
  R.scanned=true R.rescan=nil
 end
 R.scan()
 R.hasArt=nil
 R.wheels.chat=R.chatWheel()
 R.roster(h)
 rememberNative(h)
 R.interaction()
 for k,attr in pairs(modIndex) do
  local i=R.safe(C_GamePad and C_GamePad.ButtonBindingToIndex,R.physical[k])
  h:SetAttribute(attr,i and i+1 or 0)
 end
 for kind,entries in pairs(R.wheels) do bindWheel(kind,entries) end
 for _,key in ipairs(R.keys) do
  for _,layer in ipairs(R.layers) do
   h:SetAttribute("arrow"..layer..key,R.arrow(key,layer) or nil)
  end
 end
end
function R.configure(bookOnly)
 local h=R.hub
 local driver=R.forms()
 R.classify()
 local pets=R.db.opts.petAttack
 if not bookOnly then prepareControls(h,pets) end
 local dynamic=0
 for _,key in ipairs(R.keys) do
  local direct=key=="Start" or key=="Select"
  local withPet=isFace[key] and pets and pets[key]==true
  if isFace[key] then h:SetAttribute("petKey"..key,withPet) end
  for _,layer in ipairs(R.layers) do
   local clearFirst=key=="LB" and layer=="Base" and R.db.opts.clearEnemyLB==true
   for _,form in ipairs(R.formList) do
    -- Inherited spells take the same secure casting path as form overrides.
    local act=R.lookup(form,layer,key)
    local code,extra=R.encode(act,withPet)
    if clearFirst and act and act.kind=="game" and act.id=="friend" then code="FriendOrClear" end
    if not code and not R.dual then code=R.nativeKeys[layer..key] end
    local path=form..":"..layer..":"..key
    if withPet then h:SetAttribute("petCast:"..path,extra) end
    -- Bumpers own the hold layers, so only a completed tap can ping here.
    if code==directCodes.ping and (key=="LB" or key=="RB") then code="M/ping" end
    if code and code:sub(1,1)=="D" then direct=true end
    if not bookOnly or h:GetAttribute(path)~=code then h:SetAttribute(path,code) end
   end
  end
  if direct then dynamic=dynamic+1 h:SetAttribute("dynamic"..dynamic,key)
  else h:SetAttribute("command"..key,nil) end
 end
 h:SetAttribute("dynamicN",dynamic)
 if driver~=R.lastDriver then
  if R.lastDriver then UnregisterStateDriver(h,"form") end
  RegisterStateDriver(h,"form",driver)
  R.lastDriver=driver
 end
end
