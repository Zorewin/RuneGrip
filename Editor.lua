local _,R=...
local pages={"Actions","Spells","Items","Macros","Mounts","Pet"}
local choices={"Base","LT","RT","LT+RT","LB","RB","All"}
local keys=R.keys
local layerLabel={Base="Alone",LT="LT",RT="RT",["LT+RT"]="LT + RT",LB="Hold LB",RB="Hold RB",Pair="LB + RB"}
local function library(group,book)
 local list={}
 local function add(a)
  if not a then return end
  local name,tex=R.describe(a)
  if a.kind=="game" then name=R.info[a.id].name end
  if a.kind=="macro" then name=name.."   ("..R.macroScope(a.id).." "..a.id..")" end
  list[#list+1]={a=a,name=name,tex=tex}
 end
 if group=="Actions" then
  for _,v in ipairs(R.game) do add(R.action("game",v[1])) end
 elseif group=="Pet" then
  for i=1,R.petSlots do add(R.action("pet",i)) end
 elseif group=="Items" then
  for _,v in ipairs(R.usableItems()) do add(R.action("item",v.id)) end
 elseif group=="Mounts" then
  return R.mountChoices()
 elseif group=="Macros" then
  R.eachMacro(add)
 else
  for _,v in pairs(book or R.spellChoices()) do add(R.action("spell",v.id)) end
  table.sort(list,function(a,b) return a.name<b.name end)
 end
 return list
end
local frame
local function plate(parent,x,y,w,h,button)
 local f=CreateFrame(button and "Button" or "Frame",nil,parent,"BackdropTemplate")
 f:SetPoint("TOPLEFT",x,-y) f:SetSize(w,h)
 f:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",
  edgeSize=10,insets={left=2,right=2,top=2,bottom=2}})
 f:SetBackdropColor(.082,.055,.036,.99)
 f:SetBackdropBorderColor(.49,.34,.17,1)
 local band=f:CreateTexture(nil,"BORDER")
 band:SetPoint("TOPLEFT",3,-3) band:SetPoint("TOPRIGHT",-3,-3)
 band:SetHeight(math.floor(h*.46)) band:SetColorTexture(1,.73,.41,.035)
 return f
end
local function label(parent,x,y,w,font,str)
 local t=R.text(parent,font or "GameFontHighlight",str)
 t:SetPoint("TOPLEFT",x,-y) t:SetJustifyH("LEFT") t:SetWidth(w)
 return t
end
local function selectTab(f,selected)
 if selected then
  f:SetBackdropColor(.35,.19,.055,1) f:SetBackdropBorderColor(1,.77,.32,1)
  f.title:SetTextColor(1,.89,.45)
 else
  f:SetBackdropColor(.132,.082,.046,1) f:SetBackdropBorderColor(.56,.39,.2,1)
  f.title:SetTextColor(.96,.82,.59)
 end
end
local function button(parent,x,y,w,h,caption,fn)
 local b=plate(parent,x,y,w,h,true)
 b.title=R.text(b,"GameFontNormal",caption)
 b.title:SetPoint("CENTER") b.title:SetWidth(w-8)
 b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight","ADD")
 b:SetScript("OnClick",fn)
 selectTab(b,false)
 return b
end
local function icon(parent,x,y,size,texture)
 local t=parent:CreateTexture(nil,"ARTWORK")
 t:SetPoint("TOPLEFT",x,-y) t:SetSize(size,size) t:SetTexture(texture)
 t:SetTexCoord(.07,.93,.07,.93)
 return t
end
local function tip(b,s)
 GameTooltip:SetOwner(b,"ANCHOR_RIGHT") GameTooltip:SetText(s) GameTooltip:Show()
end
local function leave() GameTooltip:Hide() end
local function cycleForm(step)
 local e=R.edit
 e.form=R.cycle(R.formList,e.form,step)
 R.refreshEditor()
end
local function cycleLayer(step)
 local e=R.edit
 e.layer=R.cycle(R.layers,e.layer,step)
 R.refreshEditor()
end
local function setGroup(group)
 local e=R.edit
 e.group,e.list,e.row=group,library(group),1
 R.refreshEditor()
end
-- Carry a RuneGrip action without picking up a real spell or bag item.
-- Keep the source intact until both slots have been checked on release.
local moving
local function cancelMove()
 if not moving then return end
 moving=nil
 frame.carry:SetScript("OnUpdate",nil)
 frame.carry:Hide()
end
local function validMove()
 local e=R.edit
 return e and e.page=="Bindings" and e.form==moving.form and e.layer==moving.layer
  and e.key==moving.key and not R.locked() and not GetCursorInfo()
  and R.lookup(e.form,e.layer,e.key)==moving.action
end
local function followMouse(carry)
 if GetCursorInfo() or R.locked() then
  cancelMove()
  if not R.locked() then R.refreshEditor() end
  return
 end
 local x,y=GetCursorPosition()
 local scale=carry:GetEffectiveScale()
 carry:ClearAllPoints()
 carry:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x/scale+12,y/scale-12)
end
local function startMove(self)
 local e=R.edit
 if moving or not e or e.page~="Bindings" or R.locked() or GetCursorInfo() then return end
 local a=R.lookup(e.form,e.layer,self.key)
 if not a or (a.kind=="game" and a.id=="empty") then return end
 e.key=self.key
 moving={key=e.key,form=e.form,layer=e.layer,action=a}
 GameTooltip:Hide()
 local _,tex=R.describe(a)
 local carry=frame.carry
 R.setIcon(carry.art,tex or 134400,.07)
 carry:SetScript("OnUpdate",followMouse)
 followMouse(carry)
 carry:Show()
 R.refreshEditor()
end
local function finishMove(target)
 if not moving then return end
 local e,src=R.edit,moving
 local dest=target and target.key
 local ok=validMove() and dest and dest~=src.key and R.allowed(e.layer,dest)
 cancelMove()
 if not ok then return R.refreshEditor() end
 -- Write only to the displayed form. A blank keeps an inherited or native
 -- action from firing on the vacated key until Clear override is chosen.
 local other=R.lookup(e.form,e.layer,dest)
 R.set(e.form,e.layer,src.key,other or R.action("game","empty"))
 R.set(e.form,e.layer,dest,src.action)
 e.key=dest
 R.rebuild()
end
local function stopDrag(self)
 if not moving or moving.key~=self.key then return end
 for _,b in pairs(frame.cells) do
  if b:IsVisible() and b:IsMouseOver() then return finishMove(b) end
 end
 finishMove()
end
local function pick(a)
 if moving then return finishMove() end
 local e=R.edit
 if not e then return end
 if R.set(e.form,e.layer,e.key,a) then R.rebuild()
 else R.say("That slot is reserved. Choose another key or trigger.") end
end
-- Review the source slot, so an inherited copy does not create per-form overrides.
function R.reviewLinks()
 if R.locked() then return end
 if R.macrosDirty then R.rebuild() end
 local _,offer=next(R.linkOffers)
 if not offer then return R.say("No pending macro links. You can also select a slot and choose Macros.") end
 R.open(offer.key)
 R.edit.form,R.edit.layer=offer.form,offer.layer
 R.edit.review=true
 setGroup("Macros")
 for i,v in ipairs(R.edit.list) do
  if v.a.id==offer.macro.id then R.edit.row=i break end
 end
 R.refreshEditor()
end
local function reviewChoice(link)
 local e=R.edit
 if not e then return end
 local a=R.lookup(e.form,e.layer,e.key)
 local offer=R.linkOffers[a]
 if not offer or offer.form~=e.form then return end
 if R.locked() or moving then return true end
 local m=offer.macro
 local current=R.macro(m.id)
 if link and (R.macrosDirty or not current or current.name~=m.name or current.body~=m.body) then
  R.macrosDirty=true R.rebuild()
  R.say("Macros changed. Review the current text before linking.")
  return true
 end
 if link then pick(current)
 else
  local copy=R.copy(a)
  copy.keepCopy=true
  pick(copy)
 end
 if e.review then
  if next(R.linkOffers) then R.reviewLinks()
  else e.review=nil R.say("Macro review complete.") end
 end
 return true
end
local function changeAim()
 if reviewChoice(false) then return end
 local e=R.edit
 local a=R.copy(R.lookup(e.form,e.layer,e.key))
 if a and a.kind=="spell" then
  a.aim=R.cycle({"Auto","Ally","Normal","Cursor"},a.aim or "Auto",1)
  pick(a)
 end
end
local function toggleShared()
 if reviewChoice(true) then return end
 local e=R.edit
 local a=R.copy(R.lookup(e.form,e.layer,e.key))
 if a and a.kind=="item" and e.form=="Base" then a.shared=not a.shared pick(a) end
end
local function stopLearn()
 R.editorPad(false)
 frame:EnableKeyboard(false)
 if frame.SetPropagateKeyboardInput then frame:SetPropagateKeyboardInput(true) end
 if R.edit then R.edit.learn=nil R.edit.warn=nil end
end
function R.learn(k)
 if R.locked() or not R.edit then return end
 R.edit.learn=k R.edit.warn=nil
 R.editorPad(not R.hub:GetAttribute("panel"))
 frame:EnableKeyboard(true)
 if frame.SetPropagateKeyboardInput then frame:SetPropagateKeyboardInput(false) end
 R.refreshEditor()
end
local function hear(_,key)
 local e=R.edit
 if not e or not e.learn or R.locked() then return end
 if key=="ESCAPE" or key=="PAD2" then stopLearn() R.refreshEditor() return end
 if key:match("SHIFT$") or key:match("ALT$") or key:match("CTRL$") or key=="UNKNOWN" then return end
 if key~="DELETE" then
  for _,code in pairs(R.physical) do if key==code then return R.say("Choose a distinct Steam Input key for this grip.") end end
  for k,code in pairs(R.db.opts.grips) do if key==code and k~=e.learn then return R.say("Already used by "..k) end end
  local clash=GetBindingAction(key,true)
  if clash and clash~="" and e.warn~=key and key~=R.db.opts.grips[e.learn] then
   e.warn=key
   frame.prompt:SetText(key.." is bound to "..clash..". Press it again to override during play.")
   return
  end
 end
 local code=key
 if key=="DELETE" then code=nil end
 R.db.opts.grips[e.learn]=code
 e.key=e.learn
 stopLearn() R.rebuild()
end
local function togglePointer()
 if R.locked() or not R.pointerTimeout() then return end
 R.db.opts.keepPointer=R.db.opts.keepPointer==false
 R.rebuild()
end
local function toggleClearEnemyLB()
 if R.locked() then return end
 R.db.opts.clearEnemyLB=not R.db.opts.clearEnemyLB or nil
 R.rebuild()
end
local function toggleMinimap()
 if R.locked() then return end
 local o=R.db.opts
 o.showMinimap=o.showMinimap==false
 frame.showMinimap:SetChecked(o.showMinimap)
 R.syncMinimap()
end
local function toggleVendor(key)
 if R.locked() then return end
 local opts=R.db.opts
 opts[key]=opts[key]~=true
 frame[key]:SetChecked(opts[key])
end
local petKeys={"A","X","B","Y"}
local function petCount(pets)
 local count=0
 for _,k in ipairs(petKeys) do if pets and pets[k] then count=count+1 end end
 return count
end
local function togglePet(key)
 if R.locked() then return end
 local pets=R.db.opts.petAttack or {}
 if key=="All" then
  local enable=petCount(pets)<#petKeys
  for _,k in ipairs(petKeys) do pets[k]=enable or nil end
 else
  pets[key]=not pets[key] or nil
 end
 R.db.opts.petAttack=next(pets) and pets or nil
 R.rebuild()
end
local function editPets()
 if not R.edit or R.locked() then return end
 R.edit.pets=not R.edit.pets
 R.refreshEditor()
end
local function navigate(_,key)
 local e=R.edit
 if not e or R.locked() then return end
 if e.learn then return hear(nil,key) end
 if moving then return finishMove() end
 if key=="PADLSTICK" then R.showPage(e.page=="Bindings" and "Options" or "Bindings") return end
 if e.page=="Options" then
  if key=="PADRSTICK" then return editPets() end
  if e.pets then
   if key=="PADBACK" then return editPets() end
   if key=="PADLTRIGGER" then return togglePet("All") end
   for _,k in ipairs(petKeys) do if key==R.physical[k] then return togglePet(k) end end
   return
  end
  if key=="PADLTRIGGER" then return toggleClearEnemyLB() end
  if key=="PADRTRIGGER" then return toggleMinimap() end
  if key=="PADLSHOULDER" then return toggleVendor("autoSellJunk") end
  if key=="PADRSHOULDER" then return toggleVendor("autoRepair") end
  if key=="PAD4" then return togglePointer() end
  if key=="PAD1" then
   e.position=not e.position
   R.refreshEditor()
   return
  end
  if key=="PADDLEFT" or key=="PADDRIGHT" or key=="PADDUP" or key=="PADDDOWN" then
   local option=(key=="PADDLEFT" or key=="PADDRIGHT") and "scale" or "editorScale"
   local delta=(key=="PADDLEFT" or key=="PADDDOWN") and -5 or 5
   if e.position then
    local o=R.db.opts
    R.move(o.x+(option=="scale" and delta or 0),o.y+(option=="editorScale" and delta or 0))
    return
   end
   local limits=option=="scale" and {40,175} or {60,120}
   local v=math.floor((R.db.opts[option] or .9)*100+.5)+delta
   frame.sliders[option]:SetValue(math.min(limits[2],math.max(limits[1],v)))
   return
  end
 end
 if e.page~="Bindings" then
  if key=="PAD2" or key=="PADBACK" then R.showPage("Bindings") end
  return
 end
 if key=="PADRSTICK" then reviewChoice(true)
 elseif key=="PAD2" or key=="PADBACK" then R.close()
 elseif key=="PAD1" then if e.list[e.row] then pick(e.list[e.row].a) end
 elseif key=="PAD3" then pick(nil)
 elseif key=="PAD4" then setGroup(R.cycle(pages,e.group,1))
 elseif key=="PADLSHOULDER" or key=="PADRSHOULDER" then cycleLayer(key=="PADLSHOULDER" and -1 or 1)
 elseif key=="PADLTRIGGER" or key=="PADRTRIGGER" then cycleForm(key=="PADLTRIGGER" and -1 or 1)
 elseif key=="PADDLEFT" or key=="PADDRIGHT" then
  e.key=R.cycle(keys,e.key,key=="PADDLEFT" and -1 or 1)
  R.refreshEditor()
 elseif key=="PADDUP" or key=="PADDDOWN" then
  e.row=1+(e.row-1+(key=="PADDUP" and -1 or 1))%math.max(1,#e.list)
  R.refreshEditor()
 end
end
local per=11
local function turn(step)
 local e=R.edit
 e.row=1+(math.floor((e.row-1)/per)+step)%math.max(1,math.ceil(#e.list/per))*per
 R.refreshEditor()
end
local function resize()
 local scale=R.db.opts.editorScale or .9
 if UIParent.GetWidth and UIParent:GetWidth()>0 then
  scale=math.min(scale,(UIParent:GetWidth()-20)/944,(UIParent:GetHeight()-20)/666)
 end
 frame:SetScale(math.max(.45,scale))
end
local function changeOption(key,value)
 R.db.opts[key]=value R.rebuild()
end
local function setSlot(self,button)
 local e=R.edit
 if not e or e.page~="Bindings" or R.locked() then return end
 if GetCursorInfo() then
  cancelMove()
  e.key=self.key
  R.drop(e.form,e.layer,e.key)
 elseif moving then
  return finishMove(button~="RightButton" and self)
 elseif button=="RightButton" then
  return startMove(self)
 else
  e.key=self.key
 end
 R.refreshEditor()
end
-- A spec can add or remove a form while the editor exists. Reuse its tabs.
local function refreshForms()
 if frame.formList==R.formList then return end
 frame.formList=R.formList
 local wide=math.floor(903/math.max(1,#R.formList))
 for f,b in pairs(frame.forms) do if not R.formName[f] then b:Hide() end end
 for i,f in ipairs(R.formList) do
  local b=frame.forms[f]
  if not b then
   b=button(frame.panels.Bindings,0,106,wide-2,55,"",function(self)
    R.edit.form=self.form R.refreshEditor()
   end)
   b.form=f frame.forms[f]=b
   b.title:ClearAllPoints() b.title:SetPoint("LEFT",46,0) b.title:SetJustifyH("LEFT")
   b.image=R.orb(b,"",37)
   b.image:SetPoint("LEFT",6,0) b.image:EnableMouse(false)
  end
  b:ClearAllPoints() b:SetPoint("TOPLEFT",20+(i-1)*wide,-106) b:SetWidth(wide-2)
  b.title:SetWidth(wide-53) b.title:SetText(R.formName[f])
  b.image.icon:SetTexture(R.formIcons[f] or 134400) b.image.icon:Show()
  b:Show()
 end
end
local function drawBindings(parent)
 frame.layers={}
 for i,l in ipairs(R.layers) do
  local b=button(parent,20+(i-1)*129,68,127,33,layerLabel[l],function(self)
   R.edit.layer=self.layer R.refreshEditor()
  end)
  b.layer=l frame.layers[l]=b
 end
 frame.forms={}
 local deck=plate(parent,20,168,504,420)
 frame.diamond=CreateFrame("Frame",nil,deck)
 frame.diamond:SetSize(520,324) frame.diamond:SetScale(.92) frame.diamond:SetPoint("TOP",0,-2)
 local centre=frame.diamond
 frame.slotTitle=R.text(deck,"GameFontNormal")
 frame.slotTitle:SetPoint("TOP",0,-17)
 local carry=plate(frame,0,0,42,42)
 carry:SetFrameStrata("TOOLTIP") carry:EnableMouse(false)
 carry:SetBackdropBorderColor(1,.79,.32,1)
 carry.art=icon(carry,4,4,34,134400)
 carry:Hide()
 frame.carry=carry
 frame.cells={}
 for _,k in ipairs(keys) do
  local b
  local xy=R.positions[k]
  if xy then
   b=R.orb(centre,k,56) b:SetPoint("CENTER",centre,"TOPLEFT",xy[1],-xy[2])
  else
   b=button(centre,k=="Select" and 147 or 264,263,109,43,k,setSlot)
   b.art=icon(b,7,9,24,134400)
   b.title:ClearAllPoints() b.title:SetPoint("LEFT",32,0) b.title:SetWidth(71)
  end
  b.key=k frame.cells[k]=b
  b:RegisterForClicks("LeftButtonUp","RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart",startMove)
  b:SetScript("OnDragStop",stopDrag)
  b:SetScript("OnClick",setSlot)
  b:SetScript("OnReceiveDrag",function(self)
   if moving or GetCursorInfo() then setSlot(self) end
  end)
  b:SetScript("OnEnter",function(self)
   local e=R.edit
   if not e or moving then return end
   if not R.allowed(e.layer,self.key) then return tip(self,"Reserved here. Choose LT, RT or LT + RT to bind.") end
   local a,owner=R.lookup(e.form,e.layer,self.key)
   local name=R.describe(a)
   tip(self,self.key.."    "..name)
   if a and a.kind=="spell" then R.spellHint(a.id,true) end
   if owner and owner~=e.form then GameTooltip:AddLine("Inherited from "..R.formName[owner]) end
   if a and a.kind=="macro" then
    local _,_,body,id=R.macroInfo(a)
    GameTooltip:AddLine(id and ("Linked to WoW  "..R.macroScope(id)) or body and "Standalone copy" or "Needs relinking")
    if body then GameTooltip:AddLine(body:gsub("|","||"),.9,.8,.58,true) end
   end
   GameTooltip:Show()
  end)
  b:SetScript("OnLeave",leave)
 end
 frame.current=label(deck,18,314,470,"GameFontNormalLarge")
 frame.hint=label(deck,18,341,470,"GameFontHighlightSmall")
 button(deck,13,370,119,33,"Clear override",function() pick(nil) end)
 frame.aim=button(deck,136,370,132,33,"",changeAim)
 frame.share=button(deck,272,370,218,33,"",toggleShared)
 frame.share:SetScript("OnEnter",function(self)
  local e=R.edit
  if not e then return end
  local a=R.lookup(e.form,e.layer,e.key)
  local offer=R.linkOffers[a]
  if not offer or e.form~=offer.form then return end
  local m=offer.macro
  tip(self,"Link this slot to "..R.macroScope(m.id).." macro "..m.id.."?")
  GameTooltip:AddLine("Imported copy")
  GameTooltip:AddLine(a.body:gsub("|","||"),.9,.8,.58,true)
  GameTooltip:AddLine("WoW macro (follows future edits)")
  GameTooltip:AddLine(m.body:gsub("|","||"),.7,1,.75,true)
  GameTooltip:Show()
 end)
 frame.share:SetScript("OnLeave",leave)
 local shelf=plate(parent,530,168,392,420)
 frame.groups={}
 local step=math.floor(375/#pages)
 for i,name in ipairs(pages) do
  local b=button(shelf,9+(i-1)*step,9,step-1,30,name,function(self) setGroup(self.group) end)
  b.group=name frame.groups[name]=b
 end
 frame.rows={}
 for i=1,per do
  local b=button(shelf,10,43+(i-1)*30,372,30,"",function(self)
   R.edit.row=self.index pick(R.edit.list[self.index].a)
  end)
  b.art=icon(b,6,3,24,134400)
  b.title:ClearAllPoints() b.title:SetPoint("LEFT",39,0) b.title:SetWidth(325) b.title:SetJustifyH("LEFT")
  b:SetScript("OnEnter",function(self)
   local e=R.edit
   local v=e and e.list[self.index]
   if not v then return end
   GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
   if v.a.kind=="spell" then R.spellHint(v.a.id)
   elseif v.a.kind=="mount" then GameTooltip:SetSpellByID(v.a.id)
   elseif v.a.kind=="item" then GameTooltip:SetItemByID(v.a.id)
   elseif v.a.kind=="pet" then R.petHint(v.a)
   elseif v.a.id=="ping" then
    GameTooltip:SetText("Ping")
    GameTooltip:AddLine("Tap to ping or hold for Blizzard's ping wheel. LB and RB only ping on tap.",.9,.8,.6,true)
   elseif R.petCommands[v.a.id] then
    GameTooltip:SetText(v.name)
    GameTooltip:AddLine("Keeps this command when you change pets or rearrange the pet bar.",.9,.8,.6,true)
   else
    GameTooltip:SetText(v.name)
    if v.a.kind=="macro" then
     local _,_,body=R.macroInfo(v.a)
     if body then GameTooltip:AddLine(body:gsub("|","||"),.9,.8,.6,true) end
    end
   end
   GameTooltip:Show()
  end)
  b:SetScript("OnLeave",leave)
  frame.rows[i]=b
 end
 frame.noEntries=R.text(shelf,"GameFontHighlight","No entries available")
 frame.noEntries:SetPoint("CENTER")
 button(shelf,11,378,84,31,"Previous",function() turn(-1) end)
 button(shelf,296,378,84,31,"Next",function() turn(1) end)
 frame.num=R.text(shelf) frame.num:SetPoint("BOTTOM",0,19)
 shelf:EnableMouseWheel(true)
 shelf:SetScript("OnMouseWheel",function(_,d) turn(-d) end)
 label(parent,28,604,891,"GameFontHighlight","Drag spells, mounts, items or macros onto a slot. Right-click to move a binding. Start and Select need LT or RT.")
 label(parent,28,631,891,"GameFontNormalSmall","LB / RB  Layer     LT / RT  Form     Left / Right  Slot     Up / Down  List     A  Assign     X  Clear     Y  Category     L3  Options     B  Close")
end
function R.syncSliders()
 if not frame or frame.syncing then return end
 frame.syncing=true
 local o=R.db.opts
 local mx,my=R.moveLimits()
 for key,bar in pairs(frame.sliders) do
  local lo,hi=bar.min,bar.max
  if key=="x" then lo,hi=-mx,mx elseif key=="y" then lo,hi=-16,my end
  if lo~=bar.lo or hi~=bar.hi then
   bar.lo,bar.hi=lo,hi
   bar:SetMinMaxValues(lo,math.max(lo+1,hi))
  end
  local v=bar.position and o[key] or math.floor((o[key] or .9)*100+.5)
  if not bar.drag then bar:SetValue(v) end
  bar.readout:SetText(bar.position and tostring(v) or v.."%")
 end
 frame.syncing=nil
end
local function slider(parent,x,y,text,key,min,max,default)
 local line=plate(parent,x,y,447,75)
 label(line,17,14,237,"GameFontNormalLarge",text)
 local rail=plate(line,16,45,413,14)
 local bar=CreateFrame("Slider",nil,line)
 bar.min,bar.max=min,max
 bar.position=key=="x" or key=="y"
 bar.readout=label(line,268,16,72,"GameFontHighlight")
 bar:SetOrientation("HORIZONTAL")
 bar:SetSize(407,27) bar:SetPoint("CENTER",rail)
 bar:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
 bar:GetThumbTexture():SetSize(30,34)
 bar:SetValueStep(1)
 if bar.SetObeyStepOnDrag then bar:SetObeyStepOnDrag(true) end
 bar:SetScript("OnValueChanged",function(_,value)
  if frame.syncing then return end
  local v=math.floor(value+.5)
  if bar.position then
   if key=="x" then R.move(v,nil) else R.move(nil,v) end
  else
   R.db.opts[key]=v*.01
   bar.readout:SetText(v.."%")
   if key=="scale" then R.move() elseif not bar.drag then resize() end
  end
 end)
 bar:SetScript("OnMouseDown",function()
  bar.drag=true
  if key~="editorScale" then
   if line.SetIgnoreParentAlpha then line:SetIgnoreParentAlpha(true) end
   frame:SetAlpha(.18)
  end
 end)
 local function finish()
  if not bar.drag then return end
  bar.drag=nil frame:SetAlpha(1)
  if line.SetIgnoreParentAlpha then line:SetIgnoreParentAlpha(false) end
  R.syncSliders() resize()
 end
 bar:SetScript("OnMouseUp",finish)
 bar:SetScript("OnHide",finish)
 button(line,343,7,88,30,"Reset",function() bar:SetValue(default) end)
 frame.sliders[key]=bar
end
local function vendorCheck(parent,y,key,caption,pad,help)
 local box=CreateFrame("CheckButton",nil,parent,"UICheckButtonTemplate")
 frame[key]=box
 box:SetSize(32,32) box:SetPoint("TOPLEFT",11,-y)
 box:SetHitRectInsets(0,-267,0,0)
 label(box,36,9,214,"GameFontHighlight",caption)
 label(box,267,9,32,"GameFontNormal",pad)
 box:SetScript("OnClick",function() toggleVendor(key) end)
 box:SetScript("OnEnter",function(self) tip(self,help) end)
 box:SetScript("OnLeave",leave)
end
local function drawPets(parent)
 local row=plate(parent,20,536,902,61)
 frame.petTitle=label(row,17,10,285,"GameFontNormalLarge")
 label(row,17,34,285,"GameFontHighlightSmall","Offensive spells on every layer")
 frame.petBoxes={}
 local function box(key,x)
  local b=CreateFrame("CheckButton",nil,row,"UICheckButtonTemplate")
  frame.petBoxes[key]=b
  b:SetSize(32,32) b:SetPoint("TOPLEFT",x,-15)
  b:SetHitRectInsets(0,-36,0,0)
  label(b,34,9,34,"GameFontHighlight",key)
  b:SetScript("OnClick",function() togglePet(key) end)
  b:SetScript("OnEnter",function(self)
   tip(self,"Send your pet to attack your current enemy.\nThis works even if the spell is on cooldown.\nUncheck all four buttons to turn it off.")
  end)
  b:SetScript("OnLeave",leave)
 end
 box("All",302)
 for i,k in ipairs(petKeys) do box(k,396+(i-1)*77) end
 frame.petEdit=button(row,710,14,175,33,"",editPets)
end
local function footerCheck(parent,x,key,caption,toggle,help)
 local box=CreateFrame("CheckButton",nil,parent,"UICheckButtonTemplate")
 frame[key]=box
 box:SetSize(30,30) box:SetPoint("TOPLEFT",x,-598)
 box:SetHitRectInsets(0,-201,0,0)
 label(box,33,8,198,"GameFontHighlight",caption)
 box:SetScript("OnClick",toggle)
 box:SetScript("OnEnter",function(self) tip(self,help) end)
 box:SetScript("OnLeave",leave)
end
local function drawOptions(parent)
 frame.sliders={}
 slider(parent,20,70,"Action bar size","scale",40,175,100)
 slider(parent,475,70,"Editor size","editorScale",60,120,100)
 slider(parent,20,151,"HUD left / right","x",nil,nil,0)
 slider(parent,475,151,"HUD down / up","y",nil,nil,14)
 local grips=plate(parent,20,232,902,104)
 label(grips,17,14,500,"GameFontNormalLarge","Rear buttons")
 frame.grips={}
 for i,k in ipairs(R.grips) do
  local b=button(grips,15+(i-1)*219,40,213,34,"",function(self) R.learn(self.key) end)
  b.key=k frame.grips[i]=b
 end
 frame.prompt=label(grips,17,84,865,"GameFontHighlightSmall")
 local heal=plate(parent,20,342,902,80)
 label(heal,16,14,400,"GameFontNormalLarge","Raid cursor")
 frame.cluster=button(heal,15,41,220,32,"",function()
  changeOption("cluster",R.db.opts.cluster=="Faces" and "D-pad" or "Faces")
 end)
 frame.arrows=button(heal,243,41,263,32,"",function()
  changeOption("arrows",R.cycle(choices,R.db.opts.arrows,1))
 end)
 label(heal,522,14,350,"GameFontNormalLarge","Steam trackpad")
 frame.pointer=button(heal,521,41,362,32,"",togglePointer)
 frame.pointer:SetScript("OnEnter",function(self)
  tip(self,"Keep the mouse where you left it while using the sticks. WoW waits up to an hour to switch back to its controller pointer.")
 end)
 frame.pointer:SetScript("OnLeave",leave)
 local settings=plate(parent,20,428,571,102)
 label(settings,17,14,536,"GameFontNormalLarge","Shared layout for new characters")
 label(settings,17,42,536,"GameFontHighlightSmall","Applying a default replaces your settings and matching shared slots.")
 button(settings,14,65,161,31,"Save as default",function() R.profile("default") end)
 button(settings,181,65,185,31,"Apply saved default",function() R.profile("apply") end)
 button(settings,372,65,184,31,"Reset HUD position",function() R.move(0,14) end)
 local vendors=plate(parent,599,428,323,102)
 label(vendors,17,14,120,"GameFontNormalLarge","Vendors")
 label(vendors,159,17,153,"GameFontHighlightSmall","Hold Shift to skip")
 vendorCheck(vendors,33,"autoSellJunk","Auto-sell grey junk","LB","Sell grey items with a vendor price when you open a shop. Quest items are kept.")
 vendorCheck(vendors,65,"autoRepair","Auto-repair gear","RB","Pay for repairs with your own gold at repair vendors.")
 drawPets(parent)
 frame.controls=label(parent,24,632,894,"GameFontNormalSmall")
 footerCheck(parent,22,"showMinimap","Show minimap button   RT",toggleMinimap,
  "Use /rg options to restore the minimap button.")
 footerCheck(parent,262,"clearEnemyLB","LB clears enemy first   LT",toggleClearEnemyLB,
  "Applies to Next friendly on LB alone.\nTap to clear an enemy, then tap again to select a friendly.\nWith no enemy targeted, LB cycles friendlies as usual.")
 label(parent,507,606,410,"GameFontNormalSmall","Shift-drag to move HUD.    /rg save NAME    /rg load NAME    /rg list")
end
local function region(parent,y,height)
 local shell=plate(parent,23,y,895,height)
 local s=CreateFrame("ScrollFrame",nil,shell,"UIPanelScrollFrameTemplate")
 s:SetPoint("TOPLEFT",11,-9) s:SetPoint("BOTTOMRIGHT",-33,9)
 local box=CreateFrame("EditBox",nil,s)
 box:SetWidth(843) box:SetHeight(height-19)
 box:SetMultiLine(true) box:SetFontObject(ChatFontNormal or GameFontHighlight)
 box:SetAutoFocus(false) box:SetMaxLetters(262144)
 if box.SetMaxBytes then box:SetMaxBytes(262144) end
 box:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
 box:SetScript("OnCursorChanged",function(self,x,offset,_,line)
  if not self:HasFocus() then return end
  local h,top=s:GetHeight(),s:GetVerticalScroll()
  if -offset<top then s:SetVerticalScroll(-offset)
  elseif -offset+line>top+h then s:SetVerticalScroll(math.max(0,-offset+line-h)) end
 end)
 s:SetScrollChild(box)
 return box,s
end
local function importDetails(plan,applied)
 local lines={}
 if not applied then
  lines={"Review all commands. Exact, unique name and text matches link to WoW. Use /rg links for changed copies.",
   "Plain Start and Select stay with Blizzard. Your existing rear keys and options are preserved.",
   "Quick Chat sends with A. B cancels. Use Chat channel to cycle Say, Party, Raid and Guild.",""}
 end
 if #plan.skipped>0 then
  lines[#lines+1]=applied and "Skipped bindings" or "Will skip these entries. Existing assignments on skipped buttons are kept."
  for _,row in ipairs(plan.skipped) do lines[#lines+1]=row end
  lines[#lines+1]=""
 end
 if #plan.rows>0 then
  lines[#lines+1]=applied and "Imported bindings" or "Bindings to import"
  for _,row in ipairs(plan.rows) do lines[#lines+1]=row end
 end
 frame.details:SetText(table.concat(lines,"\n"))
 frame.details:SetCursorPosition(0)
 frame.detailScroll:SetVerticalScroll(0)
end
local function review()
 frame.code:ClearFocus()
 local plan,err=R.preview(frame.code:GetText())
 frame.plan=plan
 local ready=R.canApplyImport(plan)
 frame.apply:SetEnabled(ready)
 frame.apply:SetAlpha(ready and 1 or .43)
 if not plan then
  frame.result:SetText(err)
  frame.details:SetText("")
  return
 end
 local c=plan.counts
 frame.result:SetText(string.format("%d entries     %d spells     %d macros     %d items     %d actions     %d blank     %d locked     %d skipped",
  plan.total,c.spell,c.macro,c.item,c.game,plan.empty,plan.reserved,#plan.skipped))
 if not ready then frame.result:SetText("No usable bindings in this export. Your layout is unchanged.") end
 importDetails(plan,false)
end
local function drawImport(parent)
 label(parent,25,79,890,"GameFontNormalLarge","Import ControllerForever bindings")
 label(parent,26,109,887,"GameFontHighlight","Paste the complete CF2! code from Export Binds. Preview checks it without changing your layout.")
 frame.code=region(parent,133,100)
 frame.code:SetScript("OnTextChanged",function()
  frame.plan=nil frame.apply:SetEnabled(false) frame.apply:SetAlpha(.43)
  frame.details:SetText("") frame.result:SetText("Press Preview to check the code.")
 end)
 button(parent,24,242,166,35,"Preview",review)
 button(parent,196,242,100,35,"Clear",function() frame.code:SetText("") frame.code:SetFocus() end)
 button(parent,707,242,208,35,"Restore previous",function()
  local ok,msg=R.undoImport()
  frame.result:SetText(ok and "Previous layout restored. Press again to switch back." or msg)
 end)
 frame.result=label(parent,27,292,890,"GameFontNormal")
 frame.details,frame.detailScroll=region(parent,319,239)
 frame.details:EnableMouse(false)
 frame.details:EnableKeyboard(false)
 label(parent,27,579,643,"GameFontHighlight","Applying replaces the active spec's bindings. RuneGrip backs up its previous layout.")
 frame.apply=button(parent,697,577,221,42,"Apply bindings",function()
  local plan=frame.plan
  if not plan then return end
  local ok,msg=R.applyImport(plan)
  frame.result:SetText(msg)
  if ok then
   importDetails(plan,true)
   frame.plan=nil frame.apply:SetEnabled(false) frame.apply:SetAlpha(.43)
   R.say(msg)
  end
 end)
 frame.apply:SetEnabled(false) frame.apply:SetAlpha(.43)
 frame.result:SetText("Press Preview to check the code.")
end
function R.showPage(name)
 if not R.edit or not frame then return end
 if R.edit.learn then stopLearn() end
 R.edit.pets=nil
 R.edit.page=name
 for k,p in pairs(frame.panels) do
  p:SetShown(k==name)
  selectTab(frame.nav[k],k==name)
 end
 if name=="Import" then frame.code:SetFocus() frame.code:HighlightText()
 else frame.code:ClearFocus() end
 R.refreshEditor()
end
function R.makeEditor()
 frame=CreateFrame("Frame","RuneGripEditor",UIParent,"BackdropTemplate")
 frame:Hide() frame:SetSize(944,666) frame:SetPoint("CENTER")
 frame:SetFrameStrata("DIALOG") frame:EnableMouse(true)
 frame:SetMovable(true) frame:RegisterForDrag("LeftButton") frame:SetClampedToScreen(true)
 frame:SetScript("OnDragStart",frame.StartMoving) frame:SetScript("OnDragStop",frame.StopMovingOrSizing)
 frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
  edgeSize=25,insets={left=7,right=7,top=7,bottom=7}})
 frame:SetBackdropColor(.115,.073,.043,1)
 -- Only the bound button navigates. A second raw handler would double-step.
 for k,code in pairs(R.physical) do
  local name=R.hub:GetAttribute("nav"..k)
  if name then
   local b=CreateFrame("Button",name,frame)
   b:SetSize(1,1) b:SetPoint("TOPLEFT",UIParent,"TOPLEFT",-20,20)
   b:RegisterForClicks("AnyDown")
   b:SetScript("OnClick",function(self,_,down)
    if down~=false and not R.hub:GetAttribute("panel") then navigate(self,code) end
   end)
  end
 end
 -- Unbound hardware paddles can still be learned directly.
 frame:SetScript("OnGamePadButtonDown",function(self,key)
  if not R.edit or not R.edit.learn then return end
  for _,code in pairs(R.physical) do if key==code then return end end
  hear(self,key)
 end)
 frame:SetScript("OnKeyDown",hear)
 frame:SetScript("OnHide",function() if R.edit then R.close() end end)
 table.insert(UISpecialFrames,"RuneGripEditor")
 local head=plate(frame,15,12,914,48)
 local crest=R.orb(head,"",51) crest:SetPoint("LEFT",2,0)
 crest.icon:SetTexture("Interface\\Icons\\INV_Gauntlets_04") crest.icon:Show() crest:EnableMouse(false)
 label(head,61,14,192,"GameFontNormalLarge","RuneGrip")
 frame.spec=label(head,726,16,139,"GameFontNormal","")
 frame.spec:SetJustifyH("CENTER")
 frame.panels={} frame.nav={}
 for i,name in ipairs({"Bindings","Options","Import"}) do
  local nav=button(head,258+(i-1)*154,7,150,35,name,function(self) R.showPage(self.page) end)
  nav.page=name frame.nav[name]=nav
  local p=CreateFrame("Frame",nil,frame)
  p:SetAllPoints() p:Hide()
  frame.panels[name]=p
 end
 local close=CreateFrame("Button",nil,head,"UIPanelCloseButton")
 close:SetPoint("RIGHT",-5,0) close:SetScript("OnClick",R.close)
 drawBindings(frame.panels.Bindings)
 drawOptions(frame.panels.Options)
 drawImport(frame.panels.Import)
 resize()
end
function R.refreshEditor(bookChanged,group)
 local e=R.edit
 if not e or not frame then return end
 if frame.layoutSpec~=R.char.layoutSpec then
  frame.layoutSpec=R.char.layoutSpec
  e.review=nil
  cancelMove()
  if frame.plan then
   frame.plan=nil frame.apply:SetEnabled(false) frame.apply:SetAlpha(.43)
   frame.details:SetText("") frame.result:SetText("Spec changed. Preview again before applying bindings.")
  end
 end
 frame.spec:SetText(R.specLabel() or "")
 refreshForms()
 if not R.formName[e.form] then e.form="Base" end
 if (bookChanged and e.group=="Spells") or (group and e.group==group) then
  local selected=e.list[e.row]
  e.list=library(e.group,R.displayBook)
  e.row=math.min(e.row,math.max(1,#e.list))
  if selected then
   for i,v in ipairs(e.list) do if v.a.id==selected.a.id then e.row=i break end end
  end
 end
 if moving and not validMove() then cancelMove() end
 local o=R.db.opts
 for l,b in pairs(frame.layers) do selectTab(b,e.layer==l) end
 for f,b in pairs(frame.forms) do selectTab(b,e.form==f) end
 for k,b in pairs(frame.groups) do selectTab(b,e.group==k) end
 frame.slotTitle:SetText((R.formName[e.form] or e.form).."   •   "..layerLabel[e.layer])
 for k,b in pairs(frame.cells) do
  local allowed=R.allowed(e.layer,k)
  b:SetAlpha(moving and moving.key==k and .4 or allowed and 1 or .59)
  local a,owner=R.lookup(e.form,e.layer,k)
  local _,tex=R.describe(a)
  if a and a.kind=="game" and a.id=="empty" then tex=nil end
  if b.rim then
   if tex then R.setIcon(b.icon,tex) b.icon:Show() else b.icon:Hide() end
   if k==e.key then b.rim:SetColorTexture(1,.82,.22,1) b:LockHighlight()
   else b.rim:SetColorTexture(.74,.53,.27,1) b:UnlockHighlight() end
   b.icon:SetAlpha(owner and owner~=e.form and .55 or 1)
  else
   selectTab(b,k==e.key)
   b.art:SetShown(not allowed or tex~=nil)
   R.setIcon(b.art,allowed and (tex or 134400) or "Interface\\Icons\\INV_Misc_Key_03",.07)
  end
 end
 local a,from=R.lookup(e.form,e.layer,e.key)
 local n=R.describe(a)
 if a and a.kind=="game" then n=R.info[a.id].name end
 local allowed=R.allowed(e.layer,e.key)
 frame.current:SetText(e.key.."    "..(allowed and n or "Locked on this layer"))
 frame.hint:SetText(moving and "Choose a slot to move or swap. Right-click a slot to cancel." or
  not allowed and "Select LT, RT or LT + RT to customize this key." or
  e.group=="Pet" and "Slots follow your pet bar. For fixed Attack and Follow, choose Actions." or
  (from and from~=e.form and ("Inherited from "..R.formName[from]) or "Choose a new action from the list on the right."))
 local offer=a and from==e.form and R.linkOffers[a]
 if a and a.kind=="macro" and not moving then
  local _,_,body,id=R.macroInfo(a)
  local status=id and ("Linked to WoW  "..R.macroScope(id).." "..id) or
   (body and "Standalone copy" or "Needs relinking  -  choose a macro on the right")
  if from~=e.form then status=status.."   /   "..(R.formName[from] or from) end
  frame.hint:SetText(offer and "Text differs. Hover over Link to compare. R3 links this slot." or status)
 end
 local aim=a and a.kind=="spell"
 frame.aim.title:SetText(offer and "Keep copy" or aim and ("Aim   "..(a.aim or "Auto")) or "Spell aim")
 local enabled=not not (aim or offer)
 frame.aim:SetEnabled(enabled) frame.aim:SetAlpha(enabled and 1 or .46)
 frame.share.title:SetText(offer and "Link WoW macro" or a and a.shared and "Item in default" or "Character item")
 local share=offer and true or a and a.kind=="item" and e.form=="Base"
 frame.share:SetEnabled(share or false) frame.share:SetAlpha(share and 1 or .46)
 for i,b in ipairs(frame.grips) do b.title:SetText("Back "..i.."    "..b.key.."    "..(o.grips[b.key] or "Learn")) end
 local ms=R.pointerTimeout()
 local mode=not ms and "Unavailable" or o.keepPointer==false and "Off" or ms>=3600000 and "On" or "Inactive"
 frame.pointer.title:SetText("Keep cursor position    "..mode)
 frame.pointer:SetEnabled(ms~=nil)
 selectTab(frame.pointer,mode=="On")
 frame.showMinimap:SetChecked(o.showMinimap~=false)
 frame.clearEnemyLB:SetChecked(o.clearEnemyLB==true)
 frame.autoSellJunk:SetChecked(o.autoSellJunk==true)
 frame.autoRepair:SetChecked(o.autoRepair==true)
 local count=petCount(o.petAttack)
 frame.petTitle:SetText("Pet attack    "..(count==0 and "Off" or count.." / 4"))
 frame.petBoxes.All:SetChecked(count==#petKeys)
 for _,k in ipairs(petKeys) do frame.petBoxes[k]:SetChecked(o.petAttack and o.petAttack[k]==true or false) end
 frame.petEdit.title:SetText(e.pets and "R3   Done" or "R3   Choose buttons")
 selectTab(frame.petEdit,e.pets)
 frame.cluster.title:SetText("Buttons    "..o.cluster)
 frame.arrows.title:SetText("Arrows    "..(layerLabel[o.arrows] or o.arrows))
 if not e.warn then frame.prompt:SetText(e.learn and ("Press a key for "..e.learn..". Delete unlinks. Esc cancels.") or "Click a grip to learn its Steam Input key.") end
 frame.controls:SetText(e.pets and "Pet attack       A / X / B / Y   Toggle button       LT   All or none       R3   Done" or
  e.position and "D-pad   Move HUD       A   Adjust size       Y   Trackpad       L3   Bindings" or
  "Left / Right   Action bar size       Up / Down   Editor size       A   Move HUD       Y   Trackpad       L3   Bindings")
 R.syncSliders()
 resize()
 local page=math.floor((e.row-1)/per)
 frame.num:SetText(e.group.."   "..(page+1).." / "..math.max(1,math.ceil(#e.list/per)))
 frame.noEntries:SetText(e.group=="Mounts" and "No collected mounts available" or e.group=="Items" and "No usable items in your bags" or "No entries available")
 frame.noEntries:SetShown(#e.list==0)
 for i,b in ipairs(frame.rows) do
  b.index=i+page*per
  local entry=e.list[b.index]
  b:SetShown(entry~=nil)
  if entry then
   R.setIcon(b.art,entry.tex or 134400,.07) b.title:SetText(entry.name)
   selectTab(b,b.index==e.row)
  end
 end
end
-- Keep spellbook drag-and-drop available while the native footer has focus.
function R.editorPad(on)
 if frame and frame.EnableGamePadButton then frame:EnableGamePadButton(on and R.edit and R.edit.learn~=nil or false) end
end
function R.close()
 if not R.edit then return end
 cancelMove()
 stopLearn()
 frame.code:ClearFocus()
 frame.code:SetText("")
 R.edit=nil frame:Hide()
 R.editorPad(false)
 if not R.locked() then R.bind(true) else R.pending=true end
end
function R.open(key)
 if R.locked() then return R.say("Edit bindings out of combat.") end
 if not frame then R.makeEditor() end
 cancelMove()
 R.edit={form=R.current(),layer=R.shownLayer(),key=key or "A",page="Bindings"}
 stopLearn()
 R.bind(true)
 setGroup("Actions")
 frame:Show()
 R.showPage("Bindings")
end
