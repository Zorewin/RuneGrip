local _,R=...
-- Controller Forever v1 payload in a CF2 envelope. Decode data only.
local digits={}
local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
for i=1,64 do digits[alphabet:byte(i)]=i-1 end
local LIMIT=524288
local function check(ok,why) if not ok then error(why or "Invalid export data.",0) end end
local function unpack64(s)
 check(#s%4==0 and s:match("^[%w%+/]+=*%s*$"),"Incomplete Base64. Paste the entire code.")
 local parts={}
 for j=1,#s,4 do
  local a,b,c,d=s:byte(j,j+3)
  check(digits[a] and digits[b] and (c~=61 or d==61))
  local v=((digits[a]*64+digits[b])*64+(digits[c] or 0))*64+(digits[d] or 0)
  local bytes=string.char(math.floor(v/65536),math.floor(v/256)%256,v%256)
  parts[#parts+1]=bytes:sub(1,c==61 and 1 or d==61 and 2 or 3)
 end
 return table.concat(parts)
end
local function expand(s)
 check(#s>=2 and #s%2==0,"Incomplete compressed export.")
 local entries,blocks,previous,n={}, {},nil,0
 for i=0,255 do entries[i+1]=string.char(i) end
 for i=1,#s,2 do
  local hi,lo=s:byte(i,i+1)
  local j=hi*256+lo+1
  local phrase=entries[j]
  if j==#entries+1 and previous then phrase=previous..previous:sub(1,1) end
  check(phrase,"Invalid compressed export.")
  n=n+#phrase
  check(n<=LIMIT,"Expanded export exceeds 512 KiB.")
  if previous and #entries<65536 then entries[#entries+1]=previous..phrase:sub(1,1) end
  previous=phrase
  blocks[#blocks+1]=phrase
 end
 return table.concat(blocks)
end
local function parse(s)
 local pos,left=1,60000
 local function token(depth)
  left=left-1
  check(left>=0 and depth<=14 and pos<=#s,"Broken or oversized export.")
  local tag=s:sub(pos,pos)
  pos=pos+1
  if tag=="{" then
   local obj={}
   while s:byte(pos)~=125 do
    local k=token(depth+1)
    check((type(k)=="string" or type(k)=="number") and obj[k]==nil)
    obj[k]=token(depth+1)
   end
   pos=pos+1
   return obj
  elseif tag=="T" or tag=="F" then return tag=="T" end
  check(tag=="n" or tag=="s")
  local endAt=s:find(tag=="n" and ";" or ":",pos,true)
  check(endAt and endAt-pos<=24)
  local num=tonumber(s:sub(pos,endAt-1))
  check(num and math.abs(num)<1e16)
  pos=endAt+1
  if tag=="n" then return num end
  check(num>=0 and num%1==0 and pos+num<=#s+1)
  pos=pos+num
  return s:sub(pos-num,pos-1)
 end
 local root=token(0)
 check(pos==#s+1 and type(root)=="table" and root.v==1,"Unknown payload version.")
 return root
end
local function decode(input)
 check(type(input)=="string" and #input<=262144,"Code too long.")
 local compact=input:gsub("%s","")
 local mode,digest,body=compact:match("^CF2!([LR])(%x%x%x%x%x%x%x%x)!([%w%+/=]+)$")
 check(body,"Paste a complete ControllerForever CF2! binds code.")
 local plain=unpack64(body)
 if mode=="L" then plain=expand(plain) end
 local a,b=1,0
 for i=1,#plain do
  a=(a+plain:byte(i))%65521
  b=(b+a)%65521
 end
 check(b*65536+a==tonumber(digest,16),"Checksum mismatch. Copy the complete code again.")
 return parse(plain)
end

local hold={"Left","Up","Right","Down","X","Y","B","A","L3","R3","L4","R4","L5","R5"}
local keys={ST="Start",SE="Select"}
local layerNames={bare="Base",lt="LT",rt="RT",ltrt="LT+RT",lbhold="LB",rbhold="RB",lbrb="Pair"}
local formNames={none="Base",aquatic="water",shadowform="shadow",["dire bear"]="bear"}
local supported={Base=true,bear=true,cat=true,travel=true,water=true,moonkin=true,prowl=true,
 battle=true,defensive=true,berserker=true,stealth=true,shadow=true}
local function nativeLayout()
 local util=GamepadActionBarBindingUtil and GamepadActionBarBindingUtil.GetGamepadStorageSlotIndexFromPageAndPageUnitSlotID
 local fallback,live={},{}
 local slot,count=180,0
 for _,l in ipairs({"Base","LT","RT","LT+RT"}) do
  for i=1,l=="Base" and 4 or 8 do
   local k=hold[i]
   slot=slot+1
   fallback[slot]={l,k}
   local f=R.native(l,k)
   local unit=f and R.safe(f.GetGamepadPageUnitSlotID,f)
   local id=unit and R.safe(util,1,unit)
   if id and id>0 and not live[id] then live[id]={l,k} count=count+1 end
  end
 end
 if count==28 then return live,"client" end
 return fallback,"standard"
end
local equivalents={
 ControllerForeverHealMode="raid",ControllerForeverHealToggle="raid",
 ControllerForeverHealPotion="health",ControllerForeverManaPotion="mana",
 ControllerForeverBagsOpen="bags",ControllerForeverMenuToggle="editor",
 ControllerForeverQuickChatOpen="chat",ControllerForeverVoiceChannel="channel",
 ControllerForeverFishingPole="fish",ControllerForeverQuestItem="quest",
 ControllerForeverMapPinQuest="near",ControllerForeverWalkMapToggle="mini",
 ControllerForeverEmoteWheelOpen="emote",ControllerForeverConsumeOpen="food",
 CharacterMicroButton="character",ProfessionMicroButton="profession",WorldMapMicroButton="map",
 QuestLogMicroButton="map",MainMenuBarBackpackButton="bags",
}
local direct={["/targetfriend"]="friend",["/targetenemy"]="enemy",["/cr autorun"]="run",["/cr openchat"]="openchat",
 ["/cr lookbehind"]="look",["/run if ToggleSheath then ToggleSheath() end"]="sheathe"}
local safeCommands={use=true,cast=true,castsequence=true,cancelform=true,cancelaura=true,
 stopcasting=true,stopmacro=true,startattack=true,stopattack=true,dismount=true,ping=true}
local function allowedMacro(text)
 if #text>255 then return false end
 -- Party text and Follow must be standalone commands, visible in Preview.
 -- They stay in the macro body for WoW to run only on a button press.
 local cmd,arg=text:match("^/(%a+) +(%S.*)$")
 if cmd and not text:find("[%c|]") then
  cmd=cmd:lower()
  if cmd=="p" or cmd=="party" then return true end
  if cmd=="follow" then return not arg:find("%s") end
 end
 for line in text:gmatch("[^\n]+") do
  local op=line:match("^%s*/(%S+)")
  if not (line:match("^%s*#show") or line:match("^%s*$") or (op and safeCommands[op:lower()])) then return false end
 end
 return true
end
-- Export labels are untrusted. Keep a single short line for each skipped entry.
local function label(value)
 if type(value)~="string" and type(value)~="number" then return "?" end
 return (tostring(value):sub(1,72):gsub("[%c|]",""))
end
local function translate(a,k,l)
 if a.cleared or a.enabled==false then return R.action("game","empty") end
 local kind=a.kind or a.actionType
 if kind=="spell" or kind=="item" then
  local id=tonumber(a.spellID or a.itemID or a.id)
  if not (id and id>0 and id%1==0 and id<2147483648) then return nil,"Invalid spell or item ID" end
  return R.action(kind,id)
 end
 if kind~="macro" then return nil,"Unsupported action" end
 local text=a.macroText or a.body
 if type(text)~="string" or #text>1024 or text:find("%z") then return end
 text=text:gsub("\r",""):match("^%s*(.-)%s*$")
 if text=="" then return end
 -- Translate only the complete standalone command from a trusted list.
 local order=text:match("^/(%a+)$")
 if order and R.petCommands[order:lower()] then return R.action("game",order:lower()) end
 local cmd=direct[text]
 local button=text:match("^/click%s+([%w_]+)")
 if button then
  cmd=equivalents[button]
  if button:match("^GamepadMainActionBarFramePageUnitTopCenteredAnchorTopBarActionButton%d$") then
   cmd=({["5"]="interact",["6"]="inspect",["7"]="back",["8"]="jump"})[button:sub(-1)]
  end
 end
 if cmd then
  if cmd=="enemy" and k=="RB" and l=="Base" then cmd="context" end
  return R.action("game",cmd)
 end
 if not allowedMacro(text) then return end
 local name=a.macroName or a.name
 return {kind="macro",name=type(name)=="string" and name:sub(1,64):gsub("|","") or "Imported macro",
  icon=tonumber(a.macroIcon) or 134400,body=text,imported=true}
end
function R.planImport(data)
 check(type(data.binds)=="table","This is a settings export. Choose Export Binds.")
 check(not data.class or data.class==R.class,"This code belongs to a different class. Switch to the matching character.")
 local p={sets={Base={}},counts={spell=0,item=0,macro=0,game=0},total=0,reserved=0,empty=0,
  skipped={},keep={},forms={},changes={},rows={}}
 local b=data.binds
 local function skip(path,entry,reason)
  local name=type(entry)=="table" and (entry.macroName or entry.name)
  if type(name)=="string" and name~="" then path=path.."    "..label(name) end
  p.skipped[#p.skipped+1]=path.."    ("..reason..")"
 end
 local function entries(group,path)
  if type(group)=="table" then return pairs(group) end
  if group~=nil then
   p.total=p.total+1
   skip(path,nil,"Invalid binding group")
  end
  return pairs({})
 end
 local function put(form,layer,key,entry)
  if type(entry)=="table" and not next(entry) then return end
  local f=formNames[form] or form
  local l=layerNames[layer] or layer
  local k=keys[key] or key
  p.total=p.total+1
  local path=label(f).." / "..label(l).." / "..label(k)
  if (k=="Start" or k=="Select") and l=="Base" then p.reserved=p.reserved+1 return end
  if not supported[f] or not (layerNames[layer] or l=="LB" or l=="RB" or l=="Pair" or l=="Base" or l=="LT" or l=="RT" or l=="LT+RT")
   or not (R.physical[k] or k=="L4" or k=="R4" or k=="L5" or k=="R5") or k=="LT" or k=="RT" or not R.allowed(l,k) then
   return skip(path,entry,"Unsupported slot")
  end
  local a,reason
  if type(entry)=="table" then a,reason=translate(entry,k,l) else reason="Invalid binding" end
  if not a then
   p.keep[#p.keep+1]={f,l,k}
   return skip(path,entry,reason or "Unsupported macro")
  end
  p.sets[f]=p.sets[f] or {}
  p.sets[f][l]=p.sets[f][l] or {}
  if p.sets[f][l][k] then return skip(path,entry,"Duplicate slot, kept first binding") end
  p.sets[f][l][k]=a
  p.forms[f]=(p.forms[f] or 0)+1
  if a.id=="empty" then p.empty=p.empty+1 else p.counts[a.kind]=p.counts[a.kind]+1 end
  if a.kind=="game" and a.id~="empty" then p.changes[a.id]=true end
  local title=R.describe(a)
  if a.kind=="game" then title=R.info[a.id].name end
  p.rows[#p.rows+1]=path.."    "..title..(a.body and ("\n    "..a.body:gsub("|","||"):gsub("\n","\n    ")) or "")
 end
 local slots,method=nativeLayout()
 p.method=method
 for id,a in entries(data.bars,"Action bars") do
  local address=slots[tonumber(id)]
  if address then put("Base",address[1],address[2],a)
  elseif a then p.total=p.total+1 skip("Bar slot "..label(id),a,"Unsupported slot") end
 end
 -- CF saves an enabled spell record even for an unassigned face button.
 -- Keep that button idle on Base. In a form, inherit unless explicitly cleared.
 local function face(form,k,a)
  if type(a)=="table" and a.face==k and (k=="A" or k=="B" or k=="X" or k=="Y")
   and a.enabled==true and a.actionType=="spell" and not a.cleared and a.kind==nil
   and a.spellID==nil and a.itemID==nil and a.id==nil and a.macroText==nil then
   if form~="Base" and form~="none" then return end
   a={cleared=true}
  end
  put(form,"bare",k,a)
 end
 for k,a in entries(b.slots,"Face buttons") do face("Base",k,a) end
 for f,group in entries(b.formSlots,"Form buttons") do
  for k,a in entries(group,label(f)) do face(f,k,a) end
 end
 for f,group in entries(b.formBinds,"Form bindings") do
  for layer,row in entries(group,label(f)) do
   for k,a in entries(row,label(f).." / "..label(layer)) do put(f,layer,k,a) end
  end
 end
 local function shoulders(form,buttons)
  for k,bindings in entries(buttons,label(form).." shoulders") do
   for l,a in entries(bindings,label(form).." / "..label(k)) do put(form,l,k,a) end
  end
 end
 shoulders("Base",b.shoulders)
 for f,group in entries(b.formShoulders,"Form shoulders") do shoulders(f,group) end
 for field,l in pairs({holdLb="LB",holdRb="RB",lbLayer="Pair",ltLb="ltlb",rtRb="rtrb",ltLt="ltlt",rtRt="rtrt"}) do
  for index,entry in entries(b[field],field) do put("Base",l,hold[tonumber(index)] or tostring(index),entry) end
 end
 check(#p.rows>0 or #p.skipped>0,"No compatible bindings in this export.")
 table.sort(p.skipped)
 table.sort(p.rows)
 return p
end
function R.preview(code)
 local ok,result=pcall(function() return R.planImport(decode(code)) end)
 if ok then result.layoutSpec=R.char.layoutSpec return result end
 if type(result)~="string" or result:find("%.lua:%d+") then return nil,"Invalid bind data. Nothing changed." end
 return nil,result
end
function R.canApplyImport(plan)
 return plan~=nil and #plan.rows>plan.empty
end
function R.applyImport(plan)
 if R.locked() then return false,"Leave combat to import bindings." end
 if not R.canApplyImport(plan) then return false,"No usable bindings. Nothing changed." end
 if not R.layoutReady(plan.layoutSpec) then return false,"Spec changed. Wait for the switch and preview again." end
 local c=R.char
 local old,backup=c.live,c.preImport
 local nextDB={sets=R.copy(plan.sets),opts=R.copy(old.opts)}
 -- Preserve only explicit assignments for skipped buttons. Never turn an
 -- inherited spell into an override or overwrite a compatible duplicate.
 for _,slot in ipairs(plan.keep) do
  local f,l,k=slot[1],slot[2],slot[3]
  local prior=old.sets[f] and old.sets[f][l] and old.sets[f][l][k]
  if prior then
   local sets=nextDB.sets
   sets[f]=sets[f] or {}
   sets[f][l]=sets[f][l] or {}
   if not sets[f][l][k] then sets[f][l][k]=R.copy(prior) end
  end
 end
 -- Publish both halves of the swap together so that any subsequent
 -- spec refresh parks the backup alongside its own bindings.
 c.live,c.preImport,R.db=nextDB,old,nextDB
 local ok,msg=pcall(R.rebuild)
 if not ok then
  c.live,c.preImport,R.db=old,backup,old
  pcall(R.rebuild)
  return false,"Import rolled back. "..tostring(msg)
 end
 if #plan.skipped>0 then
  return true,string.format("Imported %d. Skipped %d. See the Import tab for details. Use Restore previous to undo.",#plan.rows,#plan.skipped)
 end
 return true,"Bindings imported. Use Restore previous to undo."
end
function R.undoImport()
 if R.locked() then return false,"Leave combat to restore bindings." end
 if not R.layoutReady() then return false,"Wait for the active spec to finish switching." end
 local c=R.char
 if not c.preImport then return false,"No previous import backup for this spec." end
 -- Only the bindings change. HUD and controller options stay with the character.
 c.live.opts,c.preImport.opts=c.preImport.opts,c.live.opts
 c.live,c.preImport=c.preImport,c.live
 R.db=c.live
 R.rebuild()
 return true
end
