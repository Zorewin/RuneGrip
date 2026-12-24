local addon,R=...
local bus=CreateFrame("Frame")
local queued,ready,conflict,watch
local function readVersion() return C_AddOns and C_AddOns.GetAddOnMetadata(addon,"Version") or "0.1" end
local function hasConflict()
 local check=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
 return R.safe(check,"ControllerForever") or _G.ControllerForever~=nil
end
local function reminder()
 R.say("Standing by while ControllerForever is loaded. Disable ControllerForever and reload before using RuneGrip.")
end
local function watchInput()
 local m=GamepadSharedUtility and GamepadSharedUtility.InputBindingManager
 if not m or watch==m then return end
 watch=m
 local waiting=false
 local function changed()
  if waiting or not ready then return end
  waiting=true
  C_Timer.After(0,function()
   waiting=false
   if R.locked() then R.pending=true R.windowPending=true
   elseif not R.hub:GetAttribute("panel") then R.bind("window") end
  end)
 end
 for _,method in ipairs({"AddBindingSet","RemoveSet","ClearBindings"}) do
  if type(m[method])=="function" then hooksecurefunc(m,method,changed) end
 end
end
-- Native controls may change without adding a non-core binding set.
-- Run on our update, outside Blizzard's window and focus callbacks.
local function watchPanels()
 local h=R.hub
 if R.locked() or not h:GetAttribute("enabled") then return end
 if R.panelOwner() then
  if not h:GetAttribute("panel") then R.bind("window") end
  return true
 elseif h:GetAttribute("panel") then
  if R.pending then R.rebuild() else R.bind("window") end
 end
end
function R.rebuild()
 if R.locked() then R.pending=true return end
 if not R.hub then return end
 R.syncMinimap()
 -- The trainer can still own the gamepad when its spellbook update arrives.
 local bookChanged=not R.displayBook or R.bookDirty
 if bookChanged then
  R.displayBook=R.spellChoices()
  R.bookDirty=nil
  R.refreshSpellHint()
 end
 if ready and not R.char.paused and not R.edit and R.panelOwner() and R.padOn() then
  R.pending=true R.bind("window")
  return
 end
 R.pending=nil
 local updateMacros=R.macrosDirty
 R.syncMacros()
 R.configure()
 R.bind(false)
 R.move()
 R.rosterDirty=true
 R.refreshEditor(bookChanged,updateMacros and R.edit and R.edit.group=="Macros" and "Macros" or "Items")
 R.draw()
 watchInput()
end
local function defer(delay,wheelsOnly)
 if R.locked() then R.pending=true return end
 -- Combine bursts of quest and item events. A full rebuild takes priority.
 local scheduled=queued
 if not wheelsOnly then queued="full" elseif not queued then queued="wheels" end
 if scheduled then return end
 C_Timer.After(delay or .12,function()
  local wheels=queued=="wheels"
  queued=nil
  if not ready then return end
  if wheels then
   R.refreshBagWheels()
   if R.edit and R.edit.group=="Items" then R.refreshEditor(false,"Items") end
  else R.rebuild() end
 end)
end
local lastForm,lastLayer,lastPick,lastWheel,elapsed,redraw=nil,nil,nil,nil,0,0
local function tick(_,dt)
 if not ready then return end
 R.updateArtwork()
 R.updateEffects()
 if watchPanels() then return end
 if not R.ring.settle then R.zoomTick(dt) end
 elapsed=elapsed+dt redraw=redraw+dt
 if elapsed<.035 then
  -- Follow stick motion at display rate without redrawing the entire HUD.
  if R.ring.running and not R.ring.settle then R.drawWheel() end
  return
 end
 elapsed=0
 local h=R.hub
 R.checkRelease()
 local f,l,p,w=R.current(),R.shownLayer(),h:GetAttribute("cursor") and h:GetAttribute("picked"),h:GetAttribute("wheel")
 if f~=lastForm or l~=lastLayer or p~=lastPick or w~=lastWheel or redraw>=.22 or R.dirty then
  redraw=0 R.dirty=nil lastForm,lastLayer,lastPick,lastWheel=f,l,p,w
  R.draw()
 elseif w then R.drawWheel() end
end
-- Blizzard supplies no Lua stack for a forbidden call. Keep one read-only
-- snapshot for /rg status, in memory only, without touching error handling.
local lastBlock
local function rememberBlock(action)
 local list={}
 local function inspect(obj,fields)
  if type(obj)~="table" or not issecurevariable then return end
  for key in fields:gmatch("%S+") do
   local secure,source=R.safe(issecurevariable,obj,key)
   if secure==false and source==addon then list[#list+1]=key end
  end
 end
 inspect(GamepadMode and GamepadMode.FrameControlsManager,"focusedFrame shownFrames isUIFocused")
 inspect(GamepadSharedUtility and GamepadSharedUtility.InputBindingManager,"bindingSetStack activeBindings currentCoreBindingActive")
 inspect(GamepadMainActionBarFrame and GamepadMainActionBarFrame.PageUnit,"activeBar currentPage")
 lastBlock=tostring(action or "?").."  "..(R.panelOwner() or "gameplay")
 if #list>0 then lastBlock=lastBlock.."  "..table.concat(list,", ") end
end
local function status()
 local h=R.hub
 R.say(string.format("v%s   %s   %s / %s   gamepad %s   A %s",readVersion(),
  h:GetAttribute("enabled") and "active" or "paused",R.current(),R.layer(),R.padOn() and "on" or "off",GetBindingAction("PAD1",true) or "?"))
 R.say("B  "..(GetBindingAction("PAD2",true) or "?").."    Window  "..(R.panelOwner() or "gameplay"))
 if lastBlock then R.say("Last block  "..lastBlock) end
 local ms=R.pointerTimeout()
 R.say("Mouse overlap  "..(ms and (ms.." ms") or "unavailable").."    D-pad Up  "..(GetBindingAction("PADDUP",true) or "?"))
 local stone=R.nextItem("health")
 local mana=R.nextItem("mana")
 R.say("Health: "..(stone and R.item(stone) or "empty").."    Mana: "..(mana and R.item(mana) or "empty"))
end
-- An opt-in, one-shot check of what the client reports, independent of the HUD.
local rankWatch
local function checkRank(filter)
 rankWatch=rankWatch or CreateFrame("Frame")
 local f,ev=rankWatch,"UNIT_SPELLCAST_SUCCEEDED"
 local function stop()
  f:UnregisterEvent(ev)
  f:SetScript("OnEvent",nil)
 end
 local function report(_,_,unit,_,id)
  if unit~="player" or (issecretvalue and issecretvalue(id)) or type(id)~="number" then return end
  local best,name,_,row=R.resolveSpell(id)
  if not name or (filter~="" and name:lower()~=filter:lower()) or (filter=="" and not row) then return end
  stop()
  local msg=name.." cast ID "..id
  if row and not R.bookDirty then
   local rank=row.rank and ("Rank "..row.rank..", ") or ""
   msg=msg.."   Spellbook "..rank.."ID "..best..(best==id and " (match)" or " (different ID)")
  else msg=msg.."   Spellbook entry unavailable." end
  R.say(msg)
 end
 f:SetScript("OnEvent",report)
 f:RegisterUnitEvent(ev,"player")
 R.say("Use "..(filter~="" and filter or "a spellbook ability").." within 60 seconds to check the cast ID.")
 C_Timer.After(60,function()
  if f:GetScript("OnEvent")==report then stop() R.say("No matching cast ID was readable.") end
 end)
end
local function slash(s)
 if conflict then return reminder() end
 if not ready then return R.say("Waiting for the gamepad UI or the end of combat.") end
 local cmd,args=s:match("^%s*(%S*)%s*(.-)%s*$")
 cmd=cmd:lower()
 if cmd=="status" then return status() end
 if cmd=="rank" then return checkRank(args) end
 if cmd=="trace" then
  R.traceUntil=GetTime()+60
  return R.say("Press a bound spell within 60 seconds to print the requested target once.")
 end
 if R.locked() then return R.say("Change settings out of combat.") end
 if cmd=="links" then R.reviewLinks()
 elseif cmd=="import" then R.open() R.showPage("Import")
 elseif cmd=="options" then R.open() R.showPage("Options")
 elseif cmd=="undoimport" then if R.undoImport() then R.say("Switched import backups.") end
 elseif cmd=="" or cmd=="menu" then
  if R.edit then R.close() else R.open() end
 elseif cmd=="on" or cmd=="off" then
  if cmd=="off" then R.closeMerchant() end
  R.close() R.char.paused=cmd=="off" R.bind(true) R.rebuild() status()
 elseif cmd=="move" then
  local x,y=args:match("^(-?%d+)%s+(-?%d+)$")
  if x and y then
   R.move(tonumber(x),tonumber(y))
  else R.say("Use /rg move 0 14 for the default bottom-centre position.") end
 elseif cmd=="scale" then
  R.db.opts.scale=math.min(1.75,math.max(.4,tonumber(args) or 1)) R.move()
 elseif cmd=="save" or cmd=="load" or cmd=="list" or cmd=="default" or cmd=="apply" then
  R.profile(cmd,args)
 elseif cmd=="grip" and R.grips[tonumber(args)] then R.open() R.showPage("Options") R.learn(R.grips[tonumber(args)])
 elseif cmd=="refresh" then R.bookDirty=true R.rebuild()
 else R.say("/rg   •   options, import, undoimport, links, on, off, status, trace, rank [SPELL], save NAME, load NAME, list, default, apply, move X Y, scale NUMBER, grip 1–4, refresh") end
end
local function start()
 if ready or conflict then return end
 if hasConflict() then conflict=true reminder() return end
 if R.locked() then return end
 R.initDB()
 R.initZoom()
 R.createHub()
 R.makeDisplay()
 R.rebuild()
 ready=true
 bus:SetScript("OnUpdate",tick)
 R.say("Open /rg for bindings or /rg options for settings. /rg off releases your keys.")
 C_Timer.After(1,function() if ready then defer() end end)
end
local rankPending
local events={"ADDON_ACTION_FORBIDDEN","PLAYER_LOGIN","PLAYER_LOGOUT","PLAYER_LEAVING_WORLD","PLAYER_ENTERING_WORLD","ZONE_CHANGED_NEW_AREA","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED",
 "MERCHANT_SHOW","MERCHANT_CLOSED","NEW_MOUNT_ADDED","UNIT_PET","PET_BAR_UPDATE","PET_BAR_UPDATE_COOLDOWN","PET_BAR_UPDATE_USABLE",
 "UPDATE_SHAPESHIFT_FORMS","UPDATE_SHAPESHIFT_FORM","UPDATE_STEALTH","GROUP_ROSTER_UPDATE","SPELLS_CHANGED","LEARNED_SPELL_IN_SKILL_LINE",
 "PLAYER_LEVEL_UP","BAG_UPDATE","BAG_UPDATE_DELAYED","BAG_UPDATE_COOLDOWN","GET_ITEM_INFO_RECEIVED","ITEM_DATA_LOAD_RESULT","UPDATE_BINDINGS",
 "GAME_PAD_CONFIGS_CHANGED","GAME_PAD_CONNECTED","GAME_PAD_DISCONNECTED","ACTIONBAR_PAGE_CHANGED","ACTIONBAR_SLOT_CHANGED",
 "PLAYER_SOFT_INTERACT_CHANGED","PLAYER_TARGET_CHANGED","PLAYER_EQUIPMENT_CHANGED","UPDATE_MACROS","CVAR_UPDATE",
 "UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","QUEST_LOG_UPDATE","QUEST_ACCEPTED","QUEST_REMOVED","ADDON_LOADED","ACTIONBAR_UPDATE_COOLDOWN","SPELL_UPDATE_COOLDOWN","SPELL_UPDATE_CHARGES",
 "SPELL_UPDATE_USABLE","ACTIONBAR_UPDATE_USABLE"}
for _,event in ipairs(events) do pcall(bus.RegisterEvent,bus,event) end
bus:SetScript("OnEvent",function(_,event,arg,ok)
 if event=="PLAYER_LOGIN" then
  SLASH_RUNEGRIP1="/runegrip"
  SLASH_RUNEGRIP2="/rg"
  SlashCmdList.RUNEGRIP=slash
  start()
  return
 end
 if conflict then return end
 if not ready then
  if event=="PLAYER_REGEN_ENABLED" then start() end
  return
 end
 if event=="ADDON_ACTION_FORBIDDEN" then
  if arg==addon then rememberBlock(ok) end
 elseif event=="UNIT_PET" or event=="PET_BAR_UPDATE" or event=="PET_BAR_UPDATE_COOLDOWN" or event=="PET_BAR_UPDATE_USABLE" then
  if event=="UNIT_PET" and arg~="player" then return end
  R.dirty=true
  if R.edit and not R.locked() and (event=="UNIT_PET" or event=="PET_BAR_UPDATE") then R.refreshEditor(false,"Pet") end
 elseif event=="NEW_MOUNT_ADDED" then
  if R.edit and R.edit.group=="Mounts" and not R.locked() then R.refreshEditor(false,"Mounts") end
 elseif event=="MERCHANT_SHOW" then R.openMerchant()
 elseif event=="MERCHANT_CLOSED" then R.closeMerchant()
 elseif event=="PLAYER_LOGOUT" or event=="PLAYER_LEAVING_WORLD" then
  R.closeMerchant()
  if event=="PLAYER_LOGOUT" then R.keepCursor(false) end
  R.stopZoom() R.stopWheel()
 elseif event=="PLAYER_REGEN_DISABLED" then
  R.closeMerchant()
  R.dirty=true
  if R.edit then R.close() end
  if R.hub:GetAttribute("wheel") then R.wheelAxes(true) end
 elseif event=="PLAYER_REGEN_ENABLED" then R.dirty=true R.wheelAxes(false) R.recoverZoom() defer(.05)
 elseif event=="GAME_PAD_DISCONNECTED" then
  R.stopZoom() R.stopWheel()
  if not R.locked() then R.bind(true) else R.windowPending=true end
  defer()
 elseif event=="ADDON_LOADED" then
  if arg=="ControllerForever" then
   R.stopZoom() R.char.paused=true R.bind(true) R.draw() conflict=true reminder()
  elseif arg and arg:lower():find("gamepad") then defer() end
 elseif event=="PLAYER_SOFT_INTERACT_CHANGED" or event=="PLAYER_TARGET_CHANGED" then
  R.interaction()
  if event=="PLAYER_TARGET_CHANGED" then R.dirty=true end
 elseif event=="ACTIONBAR_SLOT_CHANGED" then
  if type(arg)=="number" and arg>0 then R.readNative(arg) else R.rescan=true defer(.25) end
  R.dirty=true
 elseif event=="BAG_UPDATE_COOLDOWN" then
  R.dirty=true
  if R.cooldownChanged() then defer() end
 elseif event=="SPELLS_CHANGED" or event=="LEARNED_SPELL_IN_SKILL_LINE" or event=="PLAYER_LEVEL_UP" or event=="PLAYER_ENTERING_WORLD" then
  R.bookDirty=true R.dirty=true defer(.20)
  -- A training notification can arrive before the book exposes the new rank.
  if event=="LEARNED_SPELL_IN_SKILL_LINE" and not rankPending then
   rankPending=true
   C_Timer.After(1,function()
    rankPending=nil
    if not ready or conflict then return end
    R.bookDirty=true R.rebuild()
   end)
  end
 elseif event=="SPELL_UPDATE_COOLDOWN" or event=="SPELL_UPDATE_CHARGES" or event=="ACTIONBAR_UPDATE_COOLDOWN"
  or event=="SPELL_UPDATE_USABLE" or event=="ACTIONBAR_UPDATE_USABLE"
  or event=="UPDATE_STEALTH" or event=="UPDATE_SHAPESHIFT_FORM" then R.dirty=true
 elseif event=="UI_SCALE_CHANGED" or event=="DISPLAY_SIZE_CHANGED" then
  R.move() R.syncMinimap() R.refreshEditor()
 elseif event=="CVAR_UPDATE" then
  local name=tostring(arg):lower()
  if name=="gamepadenable" or name=="inputdeviceinterfacestyle" then defer() end
 elseif event=="QUEST_LOG_UPDATE" then
  defer(.30,true)
 elseif event=="GET_ITEM_INFO_RECEIVED" or event=="ITEM_DATA_LOAD_RESULT" then
  if ok~=false and R.bag and R.bag[arg] then defer(.25,not R.waiting[arg]) end
 elseif event=="UPDATE_MACROS" then
  R.macrosDirty=true
  defer(.05)
 elseif event=="GROUP_ROSTER_UPDATE" then
  R.rosterDirty=true defer(.25)
 elseif event=="UPDATE_BINDINGS" then
  if not R.locked() and not R.edit and not R.char.paused and not R.panelOwner() and R.padOn() and not R.gameKeys().PAD1
    and R.hub:GetAttribute("state-pass")~="yes" and not tostring(GetBindingAction("PAD1",true)):find("RuneGrip") then defer() end
 else
  R.dirty=true defer(.20)
 end
end)
