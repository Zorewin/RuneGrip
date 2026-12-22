local _,R=...
-- Rank by healing or mana restored, strongest first. Item IDs work across locales.
local ranks={
 stone={22103,19013,19012,9421,19011,19010,5510,19009,19008,5509,19007,19006,5511,19005,19004,5512},
 health={33447,22829,13446,17348,3928,18839,17349,1710,929,858,4596,118},
 mana={33448,22832,13444,13443,17351,6149,18841,17352,3827,3385,2455},
}
local pvp={[17348]=true,[17349]=true,[17351]=true,[17352]=true,[18839]=true,[18841]=true}
local function count(id)
 return R.safe(C_Item and C_Item.GetItemCount or GetItemCount,id,false,false) or 0
end
R.count=count
function R.itemCD(id)
 local a,b,c=R.safe(C_Container and C_Container.GetItemCooldown or GetItemCooldown,id)
 if type(a)=="table" then return a.startTime,a.duration,a.isEnabled end
 return a or 0,b or 0,c
end
local function ready(id)
 local t,d=R.itemCD(id)
 return d<=1.5 or t+d<=GetTime()+0.1
end
function R.buildOrder(kind,bag)
 local out={}
 local function include(group,stone)
  for _,id in ipairs(ranks[group]) do
   local e=bag[id]
   if e and e.eligible and (not stone or ready(id)) then
    out[#out+1]=id
    if stone then return end
   end
  end
 end
 if kind=="health" then include("stone",true) end
 include(kind)
 return out
end
function R.sequence(order)
 if #order==0 then return "" end
 if #order==1 then return "/use item:"..order[1] end
 local steps={}
 for _,id in ipairs(order) do
  for i=1,math.min(16-#steps,count(id)) do steps[#steps+1]="item:"..id end
  if #steps==16 then break end
 end
 if #steps==0 then return "" end
 return "/castsequence reset=combat "..table.concat(steps,",")
end
function R.nextItem(kind)
 local order=R.orders and R.orders[kind]
 if order then
  for _,id in ipairs(order) do if count(id)>0 then return id end end
 end
end
local gestures={"WAVE","HELLO","THANK","CHEER","LAUGH","DANCE","BOW","APPLAUD","SALUTE","POINT","BYE","LOVE"}
local gesturesIcon={"INV_Gauntlets_04","INV_Misc_Head_Human_01","INV_Misc_Note_01","Ability_Warrior_BattleShout",
 "Spell_Shadow_Charm","Spell_Nature_Sleep","Ability_Rogue_Feint","INV_Gauntlets_05","Ability_Warrior_RallyingCry",
 "Ability_Hunter_SniperShot","Spell_Arcane_Blink","INV_ValentinesCandy"}
local emotes={}
for i,v in ipairs(gestures) do
 emotes[i]={name=v:sub(1,1)..v:sub(2):lower(),icon="Interface\\Icons\\"..gesturesIcon[i],
 text="/"..v:lower()}
end
-- Read a Use line for quest tools without spell data and for the selected consumable.
local function plain(s)
 if type(s)~="string" or (issecretvalue and issecretvalue(s)) then return "" end
 return (s:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|cn[^:]+:",""):gsub("|r","")
  :gsub("|H.-|h(.-)|h","%1"):gsub("|T.-|t",""):gsub("|A.-|a","")
  :gsub("|n"," "):gsub("%s+"," "):match("^%s*(.-)%s*$"))
end
local function useText(id)
 local api=C_TooltipInfo
 if not api then return end
 local tip=R.safe(api.GetItemByID,id) or R.safe(api.GetHyperlink,"item:"..id)
 if not tip or type(tip.lines)~="table" then return end
 local prefix=plain(ITEM_SPELL_TRIGGER_ONUSE):gsub("%s*%%s.*$","")
 if prefix=="" then prefix="Use:" end
 for _,line in ipairs(tip.lines) do
  local s=plain(line.leftText)
  if s:sub(1,#prefix)==prefix then
   local text=s:sub(#prefix+1):gsub("^%s*:?%s*","")
   if text~="" then return text end
  end
 end
end
-- A quest can expose a usable tool in the tracker before its bag slot
-- gets a quest flag or a spell. Only match these links to carried items.
local function questTools()
 local tools={}
 local log=C_QuestLog
 local special=GetQuestLogSpecialItemInfo or (log and log.GetQuestLogSpecialItemInfo)
 if not special then return tools end
 local n=R.safe(log and log.GetNumQuestLogEntries or GetNumQuestLogEntries) or 0
 for i=1,n do
  local link=R.safe(special,i)
  local id=type(link)=="string" and tonumber(link:match("item:(%d+)"))
  if id then tools[id]=true end
 end
 return tools
end
local function lastBag()
 return NUM_TOTAL_EQUIPPED_BAG_SLOTS or ((NUM_BAG_SLOTS or 4)+1)
end
-- Only poor-quality stacks that WoW explicitly marks as sellable. The
-- caller rechecks the same slot just before selling, in case bags moved.
local function junkID(b,s,tools)
 local info=C_Container.GetContainerItemInfo(b,s)
 if not info or info.quality~=0 or info.isLocked or info.hasNoValue~=false then return end
 local id=info.itemID
 if not id or tools[id] then return end
 local _,_,_,_,_,class=(C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant)(id)
 if not class or class==12 then return end
 local query=C_Container.GetContainerItemQuestInfo or GetContainerItemQuestInfo
 if query then
  local flag,q,active=query(b,s)
  if type(flag)=="table" then flag,q,active=flag.isQuestItem,flag.questID,flag.isActive end
  if flag or active or (q and q~=0) then return end
 end
 return id
end
local function repairGear()
 if not R.safe(CanMerchantRepair) or not RepairAllItems then return end
 local cost,can=R.safe(GetRepairAllCost)
 if not can or not cost or cost<=0 then return end
 local money=R.safe(GetMoney)
 if not money then return end
 if money<cost then return R.say("Not enough gold to repair all gear.") end
 if pcall(RepairAllItems,false) then
  R.say(("Repair cost  %dg %ds %dc"):format(math.floor(cost/10000),math.floor(cost/100)%100,cost%100))
 end
end
local visit
function R.closeMerchant() visit=nil end
function R.openMerchant()
 local opts=R.db.opts
 if visit or R.char.paused or R.locked() or not (opts.autoSellJunk or opts.autoRepair) then return end
 local queue={}
 visit=queue
 -- LT emulates Shift on the controller. Only keyboard Shift skips a visit.
 if R.safe(IsShiftKeyDown) then
  local state=R.safe(C_GamePad and C_GamePad.GetDeviceMappedState)
  local buttons=state and state.buttons
  if not (buttons and buttons[R.hub:GetAttribute("ltIndex") or 0] or R.hub:GetAttribute("heldLT")) then return end
 end
 if opts.autoRepair==true then repairGear() end
 if opts.autoSellJunk~=true or not (C_Container and C_Container.UseContainerItem) then return end
 local tools=questTools()
 for b=0,lastBag() do
  for s=1,R.safe(C_Container.GetContainerNumSlots,b) or 0 do
   local id=R.safe(junkID,b,s,tools)
   if id then queue[#queue+1]={b,s,id} end
  end
 end
 if #queue==0 then return end
 R.say("Selling "..#queue..(#queue==1 and " grey stack." or " grey stacks."))
 local i=0
 local function sell()
  if visit~=queue or R.char.paused or R.locked() or R.db.opts.autoSellJunk~=true then return end
  if not MerchantFrame or not MerchantFrame:IsShown() then return end
  i=i+1
  local b,s,id=unpack(queue[i])
  if R.safe(junkID,b,s,tools)==id then R.safe(C_Container.UseContainerItem,b,s) end
  if i<#queue then C_Timer.After(.20,sell) end
 end
 C_Timer.After(.10,sell)
end
local function sort(a,b)
 if (not not a.active)~=(not not b.active) then return a.active and true or false end
 return a.name<b.name or (a.name==b.name and a.id<b.id)
end
local function hasUseSpell(id)
 local name,spell=R.safe(C_Item and C_Item.GetItemSpell or GetItemSpell,id)
 return (type(name)=="string" and name~="") or (type(spell)=="number" and spell>0)
end
-- Only the open picker needs a sorted, filtered list. A cooldown or missing
-- target does not take a binding away. The rest of the addon sees all bags.
function R.usableItems()
 local items,tools={},questTools()
 for id,entry in pairs(R.bag or {}) do
  if tools[id] or hasUseSpell(id) or R.safe(useText,id) then items[#items+1]=entry end
 end
 table.sort(items,sort)
 return items
end
-- A wheel refresh does not rebuild profiles, potions, forms or keybindings.
function R.scan(wheelsOnly)
 if R.locked() then return end
 local bag,quest,food={},{},{}
 local _,zone=IsInInstance()
 local level=UnitLevel("player")
 local C=C_Container or _G
 local get=C_Item and C_Item.GetItemInfo or GetItemInfo
 local instant=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
 local questFn=C.GetContainerItemQuestInfo or GetContainerItemQuestInfo
 local waiting,tools={},questTools()
 for b=0,lastBag() do
  for i=1,R.safe(C.GetContainerNumSlots,b) or 0 do
   local id=C.GetContainerItemID(b,i)
   if id and not bag[id] then
    local _,_,_,_,icon,class,sub=instant(id)
    local flag,q,active=R.safe(questFn,b,i)
    if type(flag)=="table" then flag,q,active=flag.isQuestItem,flag.questID,flag.isActive end
    local isQuest=tools[id] or flag or (q and q~=0) or class==12
    -- Some pickups have a name before their use effect is cached. Ask
    -- once on arrival, never in a loop for passive quest objectives.
    if not wheelsOnly and (isQuest or not class) and C_Item and not (R.bag and R.bag[id])
     and not R.safe(C_Item.IsItemDataCachedByID,id) then
     R.safe(C_Item.RequestLoadItemDataByID,id)
    end
    local consumable=class==0 or (class==7 and sub==2) or id==5512
    local wheel
    if isQuest or consumable then
     local usable=tools[id] or hasUseSpell(id)
     if usable or (isQuest and R.safe(useText,id)) then wheel=isQuest and quest or food end
    end
    bag[id]=true
    if not wheelsOnly or wheel then
     local name,req
     if not wheelsOnly then
      local n,_,_,_,r=get(id)
      name,req=n,r
      if not name then waiting[id]=true end
     end
     local label,tex=R.item(id)
     local e={id=id,name=name or label,icon=icon or tex,text="/use item:"..id,active=tools[id] or active,
      eligible=(not req or req<=level) and (not pvp[id] or zone=="pvp")}
     bag[id]=e
     if wheel then wheel[#wheel+1]=e end
    end
   end
  end
 end
 table.sort(quest,sort) table.sort(food,sort)
 if wheelsOnly then return quest,food end
 R.bag,R.waiting=bag,waiting
 R.orders={health=R.buildOrder("health",bag),mana=R.buildOrder("mana",bag)}
 R.wheels={quest=quest,food=food,emote=emotes}
end
function R.itemEffect(entry)
 if entry.effect then return entry.effect end
 local text=R.safe(useText,entry.id)
 if not text then
  local _,spell=R.safe(C_Item and C_Item.GetItemSpell or GetItemSpell,entry.id)
  if type(spell)=="number" and spell>0 then
   local desc=plain(R.safe(C_Spell and C_Spell.GetSpellDescription or GetSpellDescription,spell))
   if desc~="" then text=desc
   elseif not entry.requested then
    entry.requested=true
    R.safe(C_Spell and C_Spell.RequestLoadSpellData,spell)
   end
  end
 end
 entry.effect=text
 return text
end
function R.cooldownChanged()
 if R.locked() or not R.bag then return end
 local current=R.buildOrder("health",R.bag)
 return current[1]~=R.orders.health[1]
end
