local _, R = ...
R.base = "Base"
R.layers = {"Base","LT","RT","LT+RT","LB","RB","Pair"}
R.keys = {"Left","Up","Right","Down","X","Y","B","A","LB","RB","L3","R3","L4","R4","L5","R5","Start","Select"}
R.grips = {"L4","R4","L5","R5"}
R.physical = {Left="PADDLEFT",Up="PADDUP",Right="PADDRIGHT",Down="PADDDOWN",
 A="PAD1",B="PAD2",X="PAD3",Y="PAD4",L3="PADLSTICK",R3="PADRSTICK",
 LB="PADLSHOULDER",RB="PADRSHOULDER",LT="PADLTRIGGER",RT="PADRTRIGGER",
 Start="PADFORWARD",Select="PADBACK"}
R.game = {
 {"context","Interact / next enemy","Ability_Hunter_SniperShot"},
 {"friend","Next friendly","Spell_Holy_MindVision"},
 {"enemy","Next enemy","Ability_Hunter_SniperShot"},
 {"jump","Jump","INV_Feather_04"},
 {"run","Autorun","Ability_Rogue_Sprint"},
 {"interact","Interact / loot","INV_Misc_Bag_10"},
 {"back","Back / stop cast","Spell_Shadow_SacrificialShield"},
 {"ping","Ping","Ability_Hunter_SniperShot"},
 {"petattack","Pet attack","Ability_Hunter_BeastCall"},
 {"petfollow","Pet follow","Ability_Tracking"},
 {"petpassive","Pet passive","Ability_Seal"},
 {"character","Character","INV_Chest_Chain_05"},
 {"map","World map","INV_Misc_Map_01"},
 {"bags","Bags","INV_Misc_Bag_08"},
 {"profession","Professions","Trade_BlackSmithing"},
 {"book","Spellbook","INV_Misc_Book_09"},
 {"quests","Quest log","INV_Misc_Note_01"},
 {"raid","Raid cursor","Spell_Holy_FlashHeal"},
 {"health","Best health / stone","INV_Potion_54"},
 {"mana","Best mana","INV_Potion_76"},
 {"quest","Quest items wheel","INV_Misc_Note_02"},
 {"food","Consumables wheel","INV_Drink_07"},
 {"emote","Emotes wheel","INV_Gauntlets_04"},
 {"self","Target self","Spell_Holy_PowerWordShield"},
 {"focus","Set focus","Ability_Hunter_SniperShot"},
 {"last","Last target","Ability_Marksmanship"},
 {"clear","Clear target","Spell_Shadow_MindRot"},
 {"mounts","Open Collections","Ability_Mount_RidingHorse"},
 {"social","Friends","INV_Misc_GroupLooking"},
 {"trade","Trade with player","INV_Misc_Coin_01"},
 {"inspect","Inspect","INV_Misc_Spyglass_01"},
 {"editor","RuneGrip settings","INV_Misc_Book_07"},
 {"look","Look behind (hold)","INV_Misc_Eye_01"},
 {"chat","Quick chat","INV_Letter_15"},
 {"openchat","Open chat","INV_Misc_Note_03"},
 {"channel","Chat channel","INV_Misc_Horn_01"},
 {"fish","Fishing pole / restore gear","Trade_Fishing"},
 {"sheathe","Draw / sheathe","Ability_Warrior_DefensiveStance"},
 {"near","Pin nearest quest","INV_Misc_Map_01"},
 {"mini","Quick map","INV_Misc_Map_02"},
 {"empty","Leave blank","INV_Misc_QuestionMark"},
}
R.info={}
for _,a in ipairs(R.game) do R.info[a[1]]={name=a[2], icon="Interface\\Icons\\"..a[3]} end
R.jumpAtlas="gamepad-ability-icon-jump"
function R.say(s) print("|cffffcf70RuneGrip|r  "..s) end
function R.locked() return InCombatLockdown and InCombatLockdown() end
function R.safe(fn,...)
 if type(fn)~="function" then return end
 local ok,a,b,c,d,e=pcall(fn,...)
 if ok and not (issecretvalue and (issecretvalue(a) or issecretvalue(b) or issecretvalue(c) or issecretvalue(d) or issecretvalue(e))) then return a,b,c,d,e end
end
function R.copy(x)
 if type(x)~="table" then return x end
 local t={}
 for k,v in pairs(x) do t[k]=R.copy(v) end
 return t
end
function R.cycle(list,here,step)
 for n,v in ipairs(list) do if v==here then return list[1+(n-1+step)%#list] end end
 return list[1]
end
function R.spell(id)
 local s=R.safe(C_Spell and C_Spell.GetSpellInfo,id)
 if s then return s.name,s.iconID end
 local name,_,tex=R.safe(GetSpellInfo,id)
 return name,tex
end
function R.item(id)
 local name=R.safe(C_Item and C_Item.GetItemNameByID or GetItemInfo,id)
 local icon=R.safe(C_Item and C_Item.GetItemIconByID or GetItemIcon,id)
 return name or ("Item "..id), icon or 134400
end
function R.action(kind,id) return {kind=kind,id=id} end
-- Journal IDs identify collection entries. The secure button needs the
-- summon spell. A mount can be learned even while indoors or swimming.
local function playerFaction()
 local side=R.safe(UnitFactionGroup,"player")
 if side=="Alliance" then return 1 elseif side=="Horde" then return 0 end
end
local function mountAction(id,side)
 local info=C_MountJournal and C_MountJournal.GetMountInfoByID
 if not info or not id or id<=0 or id==268435455 then return end
 local ok,name,spell,icon,_,_,_,favorite,specific,faction,hidden,collected=pcall(info,id)
 if not ok or not collected or hidden or type(spell)~="number" or spell<=0 then return end
 if specific and side and faction and faction~=side then return end
 if not name or name=="" then name=R.spell(spell) end
 if not name then return end
 return {kind="mount",id=spell,name=name,icon=icon or select(2,R.spell(spell)) or 134400},favorite
end
function R.mountChoices()
 local list,seen,side={},{},playerFaction()
 local ids=R.safe(C_MountJournal and C_MountJournal.GetMountIDs)
 for _,id in ipairs(ids or {}) do
  local a,favorite=mountAction(id,side)
  if a and not seen[a.id] then
   seen[a.id]=true
   list[#list+1]={a=a,name=a.name,tex=a.icon,favorite=not not favorite}
  end
 end
 table.sort(list,function(a,b)
  if a.favorite~=b.favorite then return a.favorite end
  return a.name<b.name or (a.name==b.name and a.a.id<b.a.id)
 end)
 return list
end
-- Keep named orders independent of the pet bar. Numbered slots follow
-- whatever is on the current bar, including a new demon summoned in combat.
R.petCommands={petattack="PET_ACTION_ATTACK",petfollow="PET_ACTION_FOLLOW",petpassive="PET_MODE_PASSIVE"}
R.petSlots=NUM_PET_ACTION_SLOTS or 10
function R.isPetSlot(id)
 return type(id)=="number" and id>=1 and id<=R.petSlots and id%1==0
end
local function petInfo(slot)
 local name,tex,token,_,_,_,spell,checks,inRange=GetPetActionInfo(slot)
 if token then name,tex=_G[name] or name,_G[tex] or tex end
 local far=false
 if not (issecretvalue and (issecretvalue(checks) or issecretvalue(inRange))) then
  far=(checks==true or checks==1) and (inRange==false or inRange==0)
 end
 if token or (issecretvalue and issecretvalue(spell)) then spell=nil end
 return name,tex,far,spell
end
function R.describe(a)
 if not a then return "Unassigned" end
 if a.kind=="spell" then
  local id,n,i=R.resolveSpell(a.id)
  return n or ("Spell "..a.id),i or 134400,nil,nil,id
 end
 if a.kind=="mount" then return a.name,a.icon,nil,nil,a.id end
 if a.kind=="item" then return R.item(a.id) end
 if a.kind=="macro" then return R.macroInfo(a) end
 if a.kind=="pet" then
  local name,tex,far=R.safe(petInfo,a.id)
  return "Pet "..a.id.."    "..(name or "Empty"),tex or R.info.petattack.icon,nil,nil,nil,far,name and a.id
 end
 local data=R.info[a.id]
 if not data then return "Unknown" end
 local pet=R.petCommands[a.id]
 if pet then return data.name,_G[pet.."_TEXTURE"] or data.icon end
 local id=R.nextItem and R.nextItem(a.id)
 if id then return R.item(id) end
 return data.name,a.id=="jump" and R.jumpAtlas or data.icon
end
local function fresh()
 local p={sets={Base={Base={},["LT+RT"]={}}}, opts={scale=1,x=0,y=14,arrows="Base",cluster="D-pad",grips={}}}
 local b=p.sets.Base
 for k,id in pairs({A="jump",B="back",X="interact",Y="inspect",LB="friend",RB="context",L3="run",R3="raid"}) do
  b.Base[k]=R.action("game",id)
 end
 b.LT={Select=R.action("game","editor")}
 for k,id in pairs({A="emote",X="food",B="quest",Y="map",Left="health",Right="mana",Up="bags",Down="character"}) do
  b["LT+RT"][k]=R.action("game",id)
 end
 return p
end
function R.initDB()
 RuneGripDB=RuneGripDB or {}
 RuneGripCharDB=RuneGripCharDB or {}
 local c=RuneGripCharDB
 c.live=c.live or R.copy(RuneGripDB.default) or fresh()
 c.profiles=c.profiles or {}
 -- The single layout from older versions belongs to Primary.
 c.layoutSpec=c.layoutSpec==2 and 2 or 1
 R.db,R.char,R.account=c.live,c,RuneGripDB
 c.live.opts.editorScale=c.live.opts.editorScale or .9
 R.class=select(2,UnitClass("player"))
end
function R.activeSpec()
 -- The talent window can be previewing a different group.
 local id=R.safe(C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup or GetActiveSpecGroup or GetActiveTalentGroup)
 if id==1 or id==2 then return id end
end
function R.specLabel()
 if R.char.layoutSpec==2 then return DUAL_SPEC_SECONDARY or "Secondary" end
 if R.dual then return DUAL_SPEC_PRIMARY or "Primary" end
end
function R.syncSpec()
 local c,id=R.char,R.activeSpec()
 -- Blank slots in either spec must not pick up spells from the native bars.
 R.dual=id==2 or c.layoutSpec==2 or c.otherSets~=nil or (R.safe(GetNumSpecGroups) or 1)>1
 -- A missing API result during login must not reset a saved Secondary.
 if not id or id==c.layoutSpec then return false end
 -- Only park the inactive bars. Options and the list of profiles stay shared.
 local sets=c.otherSets or R.copy(c.live.sets)
 c.otherSets=c.live.sets
 c.live={sets=sets,opts=c.live.opts}
 c.preImport,c.otherPreImport=c.otherPreImport,c.preImport
 c.layoutSpec=id
 R.db=c.live
 R.bookDirty,R.macrosDirty,R.rescan=true,true,true
 return true
end
-- The active group can change before the event which refreshes the editor.
-- Keep the displayed layout immutable during that handoff.
function R.layoutReady(expected)
 local id=R.activeSpec()
 return (not expected or expected==R.char.layoutSpec)
  and (id==R.char.layoutSpec or (not id and not R.dual))
end
function R.allowed(layer,key)
 if key=="Start" or key=="Select" then return layer=="LT" or layer=="RT" or layer=="LT+RT" end
 if key=="LB" or key=="RB" then return layer~="LB" and layer~="RB" and layer~="Pair" end
 return true
end
function R.set(form,layer,key,action)
 if R.locked() or not R.allowed(layer,key) or not R.layoutReady() then return false end
 local f=R.db.sets
 f[form]=f[form] or {}
 f[form][layer]=f[form][layer] or {}
 local old=f[form][layer][key]
 if (old and old.kind=="macro") or (action and action.kind=="macro") then R.macrosDirty=true end
 f[form][layer][key]=R.copy(action)
 return true
end
function R.lookup(form,layer,key)
 if not R.allowed(layer,key) then return end
 while form do
  local s=R.db.sets[form]
  local a=s and s[layer] and s[layer][key]
  if a then return a,form end
  if form=="Base" then break end
  form=(form=="prowl" and "cat") or "Base"
 end
end
function R.shared()
 local p={sets={Base={}},opts=R.copy(R.db.opts)}
 -- Sending a pet is opt-in per character, even with a shared layout.
 p.opts.petAttack=nil
 for layer,slots in pairs(R.db.sets.Base or {}) do
  p.sets.Base[layer]={}
  for k,a in pairs(slots) do
   if R.allowed(layer,k) and ((a.kind=="game" and not R.petCommands[a.id]) or a.shared) then
    p.sets.Base[layer][k]=R.copy(a)
   end
  end
 end
 return p
end
function R.profile(cmd,name)
 if R.locked() then return R.say("Finish combat before changing profiles.") end
 name=name and name:match("^%s*(.-)%s*$") or ""
 if cmd~="list" and not R.layoutReady() then return R.say("Wait for the active spec to finish switching.") end
 local saved=R.char.profiles
 if cmd=="default" then
  R.account.default=R.shared()
  return R.say("Layout, grips, settings and shared actions saved for new characters.")
 elseif cmd=="list" then
  local t={}
  for n in pairs(saved) do t[#t+1]=n end
  table.sort(t)
  return R.say(#t>0 and table.concat(t,", ") or "No character profiles yet.")
 elseif cmd=="apply" then
  local p=R.account.default
  if not p then return R.say("Save a default first.") end
  local pets=R.db.opts.petAttack
  R.db.opts=R.copy(p.opts)
  R.db.opts.petAttack=pets
  for l,slots in pairs(p.sets.Base) do
   for k,a in pairs(slots) do R.set("Base",l,k,a) end
  end
 elseif name=="" or #name>48 then return R.say("Give the profile a name of 1–48 characters.")
 elseif cmd=="save" then saved[name]=R.copy(R.db) return R.say("Saved "..name)
 elseif cmd=="load" and saved[name] then R.char.live=R.copy(saved[name]) R.db=R.char.live
 else return R.say("Profile not found. Use /rg list.") end
 R.rebuild()
 R.say("Layout applied.")
end

local canonical={[5487]="bear",[9634]="bear",[768]="cat",[783]="travel",[1066]="water",[24858]="moonkin",
 [2457]="battle",[71]="defensive",[2458]="berserker",[1784]="stealth",[15473]="shadow"}
function R.forms()
 local list={"Base"}
 R.formIcons={Base=R.class=="DRUID" and "Interface\\Icons\\Spell_Nature_WispSplode" or "Interface\\Icons\\INV_Misc_Book_09",
  prowl=select(2,R.spell(5215)),stealth=select(2,R.spell(1784))}
 local names={Base=R.class=="WARRIOR" and "All stances" or R.class=="DRUID" and "Caster" or "Base"}
 local rules={}
 local function add(key,label,cond)
  if not names[key] then list[#list+1]=key names[key]=label end
  rules[#rules+1]="["..cond.."] "..key
 end
 if R.class=="ROGUE" then add("stealth",R.spell(1784) or "Stealth","stealth") end
 for i=1,GetNumShapeshiftForms() do
  local icon,_,_,id=GetShapeshiftFormInfo(i)
  local key=canonical[id] or (R.class=="ROGUE" and "stealth") or "s"..(id or i)
  local title=id and R.spell(id) or "Form "..i
  if key=="cat" then add("prowl",R.spell(5215) or "Prowl","form:"..i..",stealth") end
  R.formIcons[key]=icon or (id and select(2,R.spell(id)))
  add(key,title,"form:"..i)
 end
 R.formList,R.formName=list,names
 rules[#rules+1]="Base"
 return table.concat(rules,"; ")
end
function R.current() return R.hub and R.hub:GetAttribute("state-form") or "Base" end
function R.capture()
 local kind,a,b,c=GetCursorInfo()
 if kind=="petaction" then
  -- Pet cursors carry a spell ID, not a bar position. Never guess a
  -- command from the small numbers shared by the different control tokens.
  if type(a)=="number" and a>4 and GetPetActionInfo then
   for slot=1,R.petSlots do
    local _,_,_,spell=R.safe(petInfo,slot)
    if spell==a then return R.action("pet",slot) end
   end
  end
  return nil,"Choose a command under Actions or a slot under Pet."
 elseif kind=="mount" then
  local mount=mountAction(tonumber(a),playerFaction())
  if not mount then return nil,"Choose a collected mount in RuneGrip's Mounts tab." end
  return mount
 elseif kind=="spell" then
  local id=tonumber(c)
  if not id and C_SpellBook then id=R.safe(C_SpellBook.GetSpellBookItemSpellID,a,b) end
  if id and id>0 then return R.action("spell",id) end
 elseif kind=="macro" then
  return R.macro(tonumber(a))
 elseif kind=="item" then
  local id=tonumber(a) or tonumber(tostring(b):match("item:(%d+)"))
  if id then return R.action("item",id) end
 end
end
function R.drop(f,l,k)
 if R.locked() then return R.say("Bind after combat.") end
 local a,reason=R.capture()
 if a and R.set(f,l,k,a) then ClearCursor() R.rebuild() return true end
 R.say(reason or "Drop a spell, mount, macro or bag item on an unlocked slot.")
end
