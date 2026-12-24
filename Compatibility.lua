local _,R=...
-- A linked button always executes the real WoW macro. Only standalone
-- bindings may supply literal macro text, even when a live link disappears.
function R.macro(id)
 if not id then return end
 local name,icon,body=R.safe(GetMacroInfo,id)
 if name and body and body~="" then return {kind="macro",id=id,name=name,icon=icon,body=body} end
end
function R.macroScope(id)
 return id>(MAX_ACCOUNT_MACROS or 120) and "Character" or "Account"
end
function R.macroInfo(a)
 if a.id and not a.imported then
  if not a.missing then
   local name,icon,body=R.safe(GetMacroInfo,a.id)
   if name==a.name and body and body~="" then return name,icon,body,a.id end
  end
  return a.name or "Macro",134400
 end
 local icon=a.icon
 if a.body and (not icon or icon==134400) then
  local spell=R.safe(GetMacroSpell,a.name)
  if spell then icon=select(2,R.spell(spell)) end
 end
 return a.name or "Macro",icon or 134400,a.body
end
function R.eachMacro(add)
 local shared,own=R.safe(GetNumMacros)
 if not shared or not own then return false end
 for i=1,shared do add(R.macro(i)) end
 for i=1,own do add(R.macro((MAX_ACCOUNT_MACROS or 120)+i)) end
 return true
end
local function equalText(a,b)
 -- The WoW editor can append a trailing newline. Preserve all commands
 -- and internal whitespace, including leading spaces in chat text.
 return a and b and a:gsub("\r\n","\n"):gsub("\n+$","")==b:gsub("\r\n","\n"):gsub("\n+$","")
end
local synced
R.linkOffers={}
function R.syncMacros()
 if synced==R.db and not R.macrosDirty then return end
 local notify=synced~=R.db or not next(R.linkOffers)
 synced=R.db
 R.macrosDirty=nil
 R.linkOffers={}
 if not GetNumMacros then return end
 local byName={}
 local available=R.eachMacro(function(m)
  if m then
   local list=byName[m.name] or {}
   list[#list+1]=m
   byName[m.name]=list
  end
 end)
 -- An unreadable collection is not evidence that the macro was deleted.
 if not available then R.macrosDirty=true return end
 for form,layers in pairs(R.db.sets) do
  for layer,row in pairs(layers) do
   for key,a in pairs(row) do
    if a.kind=="macro" then
     local list=byName[a.name]
     if a.imported and not a.keepCopy and list and #list==1 then
      local m=list[1]
      if equalText(a.body,m.body) then
       row[key]=R.copy(m)
      else
       R.linkOffers[a]={form=form,layer=layer,key=key,macro=m}
      end
     elseif a.id and not a.imported and not a.missing then
      -- WoW renumbers slots when macros move. Never cross between the
      -- account and character lists or guess which duplicate was edited.
      local match,count=nil,0
      for _,m in ipairs(list or {}) do
       if R.macroScope(m.id)==R.macroScope(a.id) then
        count=count+1
        if count==1 or m.id==a.id then match=m end
       end
      end
      if count==1 or (match and match.id==a.id and equalText(a.body,match.body)) then
       a.id,a.icon,a.body=match.id,match.icon,match.body
      else
       a.missing=true
      end
     end
    end
   end
  end
 end
 if notify and next(R.linkOffers) then
  R.say("Imported macros differ from WoW. Use /rg links to review them. Copies stay active until linked.")
 end
end

-- Duration objects stay inside Blizzard's countdown renderer. We never
-- derive a number from protected combat timings or send them to SetCooldown.
local function hidden(v)
 return issecretvalue and issecretvalue(v)
end
local function nativeTime(get,id,gcd)
 if not get then return end
 -- When the GCD flag is unavailable let the client filter the shared
 -- cooldown. With a known global cooldown, request its swipe only.
 local duration=R.safe(get,id,gcd==nil) or R.safe(get,id)
 if duration then return nil,nil,nil,gcd~=true,duration end
end
local function recharge(spell)
 local info=R.safe(C_Spell and C_Spell.GetSpellCharges,spell)
 if type(info)~="table" then return end
 local count=info.currentCharges
 if hidden(count) then
  if hidden(info.isActive) or not info.isActive then return end
 elseif count~=0 then return end
 local s,d,r=info.cooldownStartTime,info.cooldownDuration,info.chargeModRate
 if hidden(count) or hidden(s) or hidden(d) or hidden(r) then
  return nil,nil,nil,true,R.safe(C_Spell.GetSpellChargeDuration,spell)
 end
 if s and d and d>0 then return s,d,r or 1,true end
end
function R.cooldownTimes(spell,item,slot,petSlot)
 local start,duration,enabled,rate,gcd,active,getDuration
 if spell then
  getDuration=C_Spell and C_Spell.GetSpellCooldownDuration
  start,duration,enabled,rate=R.safe(C_Spell and C_Spell.GetSpellCooldown,spell)
  if start==nil then start,duration,enabled,rate=R.safe(GetSpellCooldown,spell) end
 elseif petSlot then
  start,duration,enabled=R.safe(GetPetActionCooldown,petSlot)
 elseif item then
  start,duration,enabled=R.itemCD(item)
 elseif slot and slot>0 then
  getDuration=C_ActionBar and C_ActionBar.GetActionCooldownDuration
  start,duration,enabled,rate=R.safe(GetActionCooldown or (C_ActionBar and C_ActionBar.GetActionCooldown),slot)
 else return end
 if type(start)=="table" then
  local info=start
  start,duration,enabled,rate=info.startTime,info.duration,info.isEnabled,info.modRate
  if not hidden(info.isOnGCD) then gcd=info.isOnGCD end
  if not hidden(info.isActive) then active=info.isActive end
 end
 local restricted=hidden(start) or hidden(duration) or hidden(rate)
 if spell and (active==false or gcd or (not restricted and (not duration or duration<=1.5))) then
  local s,d,r,n,obj=recharge(spell)
  if d or obj then return s,d,r,n,obj end
 end
 if active==false or (not hidden(enabled) and (enabled==false or enabled==0)) then return end
 -- Some clients return a table of restricted fields, others return
 -- no readable tuple at all. Refresh the object even on the same slot.
 if restricted or not start or not duration or (duration==0 and R.locked()) then
  return nativeTime(getDuration,spell or slot,gcd)
 end
 if duration<=0 then return end
 return start,duration,rate or 1,gcd==false or duration>1.5
end

local function baseName(name)
 if name then return (name:gsub("%s*%([Rr]ank %d+%)$","")) end
end
local function rankNumber(text)
 if (issecretvalue and issecretvalue(text)) or type(text)~="string" then return end
 local rank=tonumber((text:match("^%D*(%d+)%D*$")))
 if rank and rank>0 then return rank end
end
function R.spellChoices()
 local sb=C_SpellBook
 local types=Enum and Enum.SpellBookItemType
 local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
 local tabs=R.safe(sb and sb.GetNumSpellBookSkillLines or GetNumSpellTabs) or 0
 local best={}
 for t=1,tabs do
  local meta=R.safe(sb and sb.GetSpellBookSkillLineInfo,t)
  local _,_,off,num=R.safe(GetSpellTabInfo,t)
  if meta then off,num=meta.itemIndexOffset,meta.numSpellBookItems end
  for i=(off or 0)+1,(off or 0)+(num or 0) do
   local entry=R.safe(sb and sb.GetSpellBookItemInfo,i,bank)
   local kind,id=R.safe(GetSpellBookItemInfo,i,"spell")
   local passive=R.safe(sb and sb.IsSpellBookItemPassive,i,bank) or R.safe(IsPassiveSpell,i,"spell")
   if entry then id=entry.spellID end
   local future=entry and types and types.FutureSpell and entry.itemType==types.FutureSpell
   if type(id)=="number" and id>0 and (entry or kind=="SPELL") and not passive and not future and not (entry and entry.isOffSpec) then
    local name,tex=R.spell(id)
    name=name or (entry and entry.name)
    if name then
     local _,legacy=R.safe(GetSpellBookItemName,i,"spell")
     local rank=rankNumber(entry and entry.subName) or rankNumber(legacy)
       or rankNumber(R.safe(C_Spell and C_Spell.GetSpellSubtext or GetSpellSubtext,id))
       or tonumber((name:match("%([Rr]ank (%d+)%)$")))
     name=baseName(name)
     local prev=best[name]
     if not prev or (rank or 0)>(prev.rank or 0) or (rank==prev.rank and i>prev.i) then
      best[name]={id=id,i=i,rank=rank,bank=bank,tex=tex}
     end
    end
   end
  end
 end
 return best
end

-- Preserve the saved ID as a reference to the spell across rank upgrades.
-- Only direct bindings are resolved here. Explicit ranks in macros stay intact.
function R.resolveSpell(id)
 local name,tex=R.spell(id)
 name=baseName(name)
 local row=R.displayBook and R.displayBook[name]
 if row then return row.id,name,row.tex or tex,row end
 return id,name,tex
end
local function learned(name)
 local row=R.displayBook and R.displayBook[name]
 return row and row.id
end
local function spellByName(name)
 if C_Spell and C_Spell.GetSpellInfo then
  local info=C_Spell.GetSpellInfo(name)
  if info then return info.spellID end
 end
 if GetSpellInfo then return select(7,GetSpellInfo(name)) end
end
-- Read only the cast the macro would display. The client evaluates any
-- conditions. An imported macro is separate from a live one of the same name.
function R.hudMacro(body,ref,imported)
 local auto=false
 if type(body)=="string" then
  for line in body:gmatch("[^\r\n]+") do
   local cmd,args=line:match("^%s*([#/][^%s]+)%s*(.-)%s*$")
   cmd=cmd and cmd:lower()
   if cmd=="#showtooltip" or cmd=="#show" then
    auto=args==""
   elseif cmd=="/cast" then
    local conditional=args:find("[",1,true)
    if not imported and not conditional then break end
    local name=args
    if conditional or args:find(";",1,true) then name=R.safe(SecureCmdOptionParse,args) end
    if type(name)~="string" or name=="" then return end
    name=name:match("^%s*!?%s*(.-)%s*$")
    local id=learned(name) or R.safe(spellByName,name)
    if id then return id,name,auto end
    -- A valid name is still usable on clients with no numeric lookup.
    if R.spell(name) then return name,name,auto end
    return
   end
  end
 end
 return R.safe(GetMacroSpell,ref)
end
function R.hudUsable(spell,name)
 local check=C_Spell and C_Spell.IsSpellUsable or IsUsableSpell
 local can,low=R.safe(check,spell)
 if name and not can and not low then
  if name~=spell then
   local byName,short=R.safe(check,name)
   if byName or short then return byName,short end
   if can==nil then can=byName end
  end
  -- The book is a last check for a learned rank. Its indices can move
  -- when a new spell is learned, so skip it until the next safe rebuild.
  local row=R.displayBook and R.displayBook[name]
  if row and row.id==spell and not R.bookDirty and C_SpellBook and C_SpellBook.IsSpellBookItemUsable then
   local ready,short=R.safe(C_SpellBook.IsSpellBookItemUsable,row.i,row.bank)
   if ready~=nil then return ready,short end
  end
 end
 return can,low
end

local function position()
 local map=R.safe(C_Map and C_Map.GetBestMapForUnit,"player")
 local p=map and R.safe(C_Map.GetPlayerMapPosition,map,"player")
 if p then return map,p.x,p.y end
end
local function pin()
 local map,x,y=position()
 local best,d
 local quests=map and R.safe(C_QuestLog and C_QuestLog.GetQuestsOnMap,map)
 for _,q in pairs(quests or {}) do
  if q.x and q.y and q.questID and q.x>0 and q.y>0 then
   local dist=(q.x-x)^2+(q.y-y)^2
   if not d or dist<d then best,d=q,dist end
  end
 end
 if not best then return R.say("No quest locations found on this map.") end
 local point=R.safe(UiMapPoint and UiMapPoint.CreateFromCoordinates,map,best.x,best.y)
 if point and C_Map.SetUserWaypoint then
  local ok=pcall(C_Map.SetUserWaypoint,point)
  if ok and C_SuperTrack then R.safe(C_SuperTrack.SetSuperTrackedUserWaypoint,true) end
 else R.safe(C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID,best.questID) end
 R.say(R.safe(C_QuestLog.GetTitleForQuestID,best.questID) or "Nearest quest selected.")
end
local quick
function R.hideTools()
 if quick then quick:Hide() end
 if R.rear then R.utility(nil,"front") end
end
function R.zoneArt()
 local map=position()
 local info=map and R.safe(C_Map.GetMapArtLayers,map)
 local meta=info and info[1]
 local art=meta and R.safe(C_Map.GetMapArtLayerTextures,map,1)
 if art and art[1] and meta.layerWidth and meta.layerHeight and meta.tileWidth and meta.tileHeight then
  return map,meta,art
 end
end
local function quickMap()
 if quick and quick:IsShown() then quick:Hide() return end
 local map,meta,art=R.zoneArt()
 if not map then return R.say("Zone map unavailable. Use your World map button.") end
 if not quick then
  quick=CreateFrame("Frame","RuneGripQuickMap",UIParent,"BackdropTemplate")
  quick:SetFrameStrata("HIGH") quick:SetPoint("TOP",0,-60)
  quick:SetBackdrop({edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=14})
  quick.tiles={}
  quick.dot=R.text(quick,"GameFontNormalLarge","●")
  quick.dot:SetTextColor(1,.95,.1)
  quick:SetScript("OnUpdate",function(f,dt)
   f.elapsed=(f.elapsed or 0)+dt
   if f.elapsed<.15 then return end
   f.elapsed=0
   local here,x,y=position()
   if here~=f.map then f:Hide() return end
   f.dot:ClearAllPoints()
   f.dot:SetPoint("CENTER",f,"TOPLEFT",x*f.w,-y*f.h)
  end)
 end
 local W,H,tw,th=meta.layerWidth,meta.layerHeight,meta.tileWidth,meta.tileHeight
 local scale=430/W
 quick.map,quick.w,quick.h=map,W*scale,H*scale
 quick:SetSize(quick.w,quick.h)
 for _,tex in ipairs(quick.tiles) do tex:Hide() end
 for i,file in ipairs(art) do
  local x=((i-1)%math.ceil(W/tw))*tw
  local y=math.floor((i-1)/math.ceil(W/tw))*th
  local width,height=math.min(W-x,tw),math.min(H-y,th)
  if width>0 and height>0 then
   local t=quick.tiles[i] or quick:CreateTexture(nil,"BACKGROUND")
   quick.tiles[i]=t
   t:ClearAllPoints() t:SetPoint("TOPLEFT",x*scale,-y*scale)
   t:SetSize(width*scale,height*scale)
   t:SetTexture(file) t:SetTexCoord(0,width/tw,0,height/th) t:SetAlpha(.87) t:Show()
  end
 end
 quick:Show()
end
function R.fishingMacro()
 local function isPole(id)
  if not id then return false end
  local lookup=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
  if not lookup then return false end
  local _,_,_,_,_,category,sub=lookup(id)
  return category==2 and sub==20
 end
 local active=R.safe(GetInventoryItemID,"player",16)
 local pole=isPole(active) and active
 for id in pairs(R.bag) do if not pole and isPole(id) then pole=id end end
 if not pole then return "" end
 if active and active~=pole then
  R.char.lastTools={active,R.safe(GetInventoryItemID,"player",17)}
 end
 local old=R.char.lastTools
 if not old or not old[1] then return "/equip item:"..pole end
 local category=R.safe(C_Item and C_Item.GetItemSubClassInfo or GetItemSubClassInfo,2,20) or "Fishing Poles"
 local cond="[equipped:"..category.."] "
 local macro="/equip "..cond.."item:"..old[1].."; item:"..pole
 if old[2] then macro=macro.."\n/equipslot "..cond.."17 item:"..old[2] end
 return macro
end
local channels={"say","party","raid","guild"}
local lines={"Hello!","Thank you!","Ready!","One moment, please.","I need mana.","On my way.","Well played!","Goodbye!"}
function R.chatWheel()
 local list={}
 for i,line in ipairs(lines) do
  list[i]={name=line,icon="Interface\\Icons\\INV_Letter_15",code="Uphrase"..i}
 end
 return list
end
function R.chatChannel()
 for _,name in ipairs(channels) do
  if name==R.db.opts.channel then return name end
 end
 return "say"
end
-- Called synchronously by the wheel's A press. Let WoW display the message
-- in its channel. Never take chat focus, retry or queue a blocked message.
local function sendPhrase(line)
 if not line then return end
 local api=C_ChatInfo
 if api and api.InChatMessagingLockdown and R.safe(api.InChatMessagingLockdown)~=false then
  return R.say("WoW has restricted chat here. Message not sent.")
 end
 local send=api and api.SendChatMessage or SendChatMessage
 if type(send)~="function" then return R.say("Quick Chat is unavailable.") end
 local channel=R.chatChannel():upper()
 local ok,sent=pcall(send,line,channel)
 if not ok or sent==false then R.say("Could not send to "..channel..".") end
end
function R.utility(_,id)
 if id=="editor" then if not R.locked() then C_Timer.After(0,function() R.open() end) end
 elseif id=="channel" then
  R.db.opts.channel=R.cycle(channels,R.db.opts.channel or "say",1)
  R.say("Quick chat channel  /"..R.db.opts.channel)
 elseif id:match("^phrase%d$") then
  sendPhrase(lines[tonumber(id:sub(-1))])
 elseif id=="sheathe" then R.safe(ToggleSheath)
 elseif id=="near" then pin()
 elseif id=="mini" then quickMap()
 elseif id=="rear" and not R.rear and FlipCameraYaw then
  R.rear=pcall(FlipCameraYaw,180) or nil
 elseif id=="front" and R.rear then
  R.rear=nil R.safe(FlipCameraYaw,-180)
 end
end


-- The game normally enters camera zoom through its own shoulder handlers.
-- RuneGrip owns those buttons, so use the paired layer as the camera clutch.
local speedKeys={"GamePadCameraPitchSpeed","GamePadCameraYawSpeed"}
local function readSpeed(k)
 local value=R.safe(C_CVar and C_CVar.GetCVar or GetCVar,k)
 return value,tonumber(value)
end
local function writeSpeed(k,v)
 R.safe(C_CVar and C_CVar.SetCVar or SetCVar,k,v)
end
-- In Forever a gamepad-only interval can hide the mouse and move it to
-- the reticle. Give Steam's mouse input a long overlap without changing
-- freelook, the aiming point, cursor emulation or either stick.
local pointerKey,overlap="GamePadOverlapMouseMs",3600000
local usingPointer=false
function R.pointerTimeout()
 local _,ms=readSpeed(pointerKey)
 return ms
end
function R.keepCursor(active)
 local want=active and R.db.opts.keepPointer~=false or false
 local saved=R.account.pointerReturn
 if want==usingPointer and (want or not saved) then return end
 local raw,ms=readSpeed(pointerKey)
 if not ms then return end
 usingPointer=want
 if want then
  if ms>=overlap then return end
  R.account.pointerReturn=raw
  writeSpeed(pointerKey,tostring(overlap))
  local actual=R.pointerTimeout()
  if actual and actual~=overlap then
   if actual~=ms then writeSpeed(pointerKey,raw) end
   R.account.pointerReturn=nil
  end
 elseif saved then
  -- Another addon or the player may have changed it since we started.
  if ms==overlap then writeSpeed(pointerKey,saved) end
  local current=R.pointerTimeout()
  if current and current~=overlap then R.account.pointerReturn=nil end
 end
end
local function restoreLook()
 local original=R.account.zoomLook
 if not original then return end
 for _,k in ipairs(speedKeys) do
  if original[k] then
   local _,v=readSpeed(k)
   if v and math.abs(v-.1)<.0001 then
    writeSpeed(k,original[k])
    _,v=readSpeed(k)
   end
   -- Keep a newer player setting, even if it changed mid-zoom.
   if v and math.abs(v-.1)>=.0001 then original[k]=nil end
  end
 end
 if not next(original) then R.account.zoomLook=nil end
end
local function slowLook()
 local original=R.account.zoomLook or {}
 for _,k in ipairs(speedKeys) do
  local raw,v=readSpeed(k)
  if v and v>.1001 then
   original[k]=raw
   writeSpeed(k,"0.1")
  end
 end
 if next(original) then R.account.zoomLook=original end
end
local function deflected(x,y)
 return (x or 0)^2+(y or 0)^2>.000001
end
local captured,walking,untilCenter,axisX,axisY
function R.recoverZoom()
 if not walking then restoreLook() end
end
local function capture(on)
 if captured==on then return end
 captured=on
 axisX,axisY=nil,nil
 R.zoomFrame:SetShown(on)
end
function R.stopZoom()
 capture(false)
 walking,untilCenter=nil,nil
 restoreLook()
end
function R.initZoom()
 restoreLook()
 local f=CreateFrame("Frame",nil,UIParent)
 f:Hide()
 R.zoomFrame=f
 captured=false
 if f.EnableGamePadStick then
  f:EnableGamePadStick(true)
  f:SetScript("OnGamePadStick",function(_,stick,x,y)
   if stick=="Camera" or stick=="Right" then
    axisX,axisY=x,y
    return false
   end
   if (stick=="Movement" or stick=="Left") and deflected(x,y) then capture(false) end
   return true
  end)
 end
end
function R.zoomTick(dt)
 local h=R.hub
 local pair=h:GetAttribute("layer")=="Pair"
 if not pair and not captured and not walking then return end
 if R.edit or R.rear or not h:GetAttribute("enabled") or h:GetAttribute("wheel")
  or h:GetAttribute("state-pass")=="yes" or h:GetAttribute("blockedLB") or h:GetAttribute("blockedRB") then
  return R.stopZoom()
 end
 local pad=R.safe(C_GamePad and C_GamePad.GetDeviceMappedState)
 local sticks=pad and pad.sticks
 local right=sticks and sticks[2]
 if not right then return R.stopZoom() end
 local left=sticks[1]
 local moving=left and deflected(left.x,left.y)
 -- Use this frame's direct report if present. Never keep a stale deflection.
 local x,y=axisX or right.x,axisY or right.y or 0
 axisX,axisY=nil,nil
 if not deflected(x,y) then return R.stopZoom() end
 -- Cross-check for releases that went to a Blizzard window.
 local buttons=pad.buttons
 if pair and buttons and (buttons[h:GetAttribute("lbIndex")]==false or buttons[h:GetAttribute("rbIndex")]==false) then
  pair=R.safe(IsKeyDown,"PADLSHOULDER") and R.safe(IsKeyDown,"PADRSHOULDER")
 end
 if not pair then
  -- No more zoom. Avoid a camera kick as the stick springs back.
  untilCenter=untilCenter or GetTime()+.8
  if not captured or moving or GetTime()>=untilCenter then R.stopZoom() end
  return
 end
 untilCenter=nil
 -- A stick-capturing frame can swallow both axes. While walking let the
 -- client keep movement and temporarily reduce camera sensitivity instead.
 capture(not moving)
 if moving and not walking then
  if math.abs(y)>=.25 then slowLook() walking=true end
 elseif walking and not moving then
  restoreLook() walking=nil
 end
 if math.abs(y)<.25 then return end
 local step=12*(math.abs(y)-.2)*math.min(dt,.1)
 if y>0 then R.safe(CameraZoomIn,step) else R.safe(CameraZoomOut,step) end
end
