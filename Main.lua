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
  if not ready then return end
  -- A new prompt can arrive just before combat and before our queued refresh.
  local source=R.combatFrame
  if source and not R.locked() then
   local focus=GamepadMode and GamepadMode.FrameControlsManager
   local frames=focus and focus.shownFrames
   if (frames and (#frames>1 or (frames[1] and frames[1]~=source)))
    or (focus and focus.focusedFrame and focus.focusedFrame~=source) then
    R.combatFrame=nil
    R.hub:SetAttribute("combatKeyCount",nil)
   end
  end
  if waiting then return end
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
-- Only a recent switch warrants checking every gameplay key. Otherwise
-- check A and dynamic commands. Never treat a UI prompt as a lost bind.
local specRefresh,checkUntil
local checkingKeys,repairedAt
local function checkBindings()
 if conflict or R.locked() or R.edit or R.char.paused then return end
 if R.bindingsLost(checkUntil and GetTime()<checkUntil) then
  repairedAt=GetTime()
  R.bind(false)
 end
end
local function verifyGameplayKeys()
 if checkingKeys or R.locked() or R.edit or R.char.paused or R.inputOwner()~="gameplay" then return end
 -- Debounce the burst without discarding the last changed key.
 local wait=repairedAt and math.max(.1,repairedAt+.6-GetTime()) or .1
 checkingKeys=true
 C_Timer.After(wait,function()
  checkBindings()
  checkingKeys=nil
 end)
end
-- Wait for talents to close. A newer switch cancels the old callback.
local function settleSpec()
 if not specRefresh then return end
 if R.hub:GetAttribute("panel") then return end
 local token=specRefresh
 if token.queued then return end
 token.queued=true
 checkUntil=GetTime()+2
 C_Timer.After(.4,function()
  if token~=specRefresh then return end
  specRefresh=nil
  if conflict or R.char.paused or R.edit then return end
  if R.locked() then R.windowPending=true R.pending=true return end
  checkBindings()
 end)
end
-- Native controls may change without adding a non-core binding set.
-- Run on our update, outside Blizzard's window and focus callbacks.
local function watchPanels()
 local h=R.hub
 if R.locked() or not h:GetAttribute("enabled") then return end
 local owner=R.inputOwner()
 if owner~=R.boundOwner then
  if owner~="panel" and R.pending then R.rebuild()
  else R.bind("window") settleSpec() end
 end
 return owner=="panel"
end
function R.rebuild(reason)
 if R.locked() then R.pending=true return end
 if not R.hub then return end
 local previousDual=R.dual
 local switched=R.syncSpec()
 if switched then specRefresh={} checkUntil=nil end
 -- The trainer can still own the gamepad when its spellbook update arrives.
 local bookChanged=not R.displayBook or R.bookDirty
 if bookChanged then
  R.displayBook=R.spellChoices()
  R.bookDirty=nil
  R.refreshSpellHint()
 end
 -- Late spell or form updates affect the action table, not wheel contents,
 -- controller reservations or HUD position. A real switch always runs setup.
 if reason=="book" and ready and previousDual==R.dual and not switched
  and not R.pending and not R.rescan and not R.macrosDirty then
  R.configure(true)
  R.refreshEditor(bookChanged)
  R.dirty=true
  return
 end
 R.syncMinimap()
 if not switched and ready and not R.char.paused and not R.edit and R.inputOwner()=="panel" and R.padOn() then
  R.pending=true R.bind("window")
  return
 end
 R.pending=nil
 local updateMacros=R.macrosDirty
 R.syncMacros()
 R.configure()
 R.bind(switched)
 settleSpec()
 R.move()
 R.rosterDirty=true
 R.refreshEditor(bookChanged,updateMacros and R.edit and R.edit.group=="Macros" and "Macros" or "Items")
 R.draw()
 watchInput()
end
local function defer(delay,kind)
 if R.locked() then R.pending=true return end
 -- Unlike requests in the same burst need a full pass. Repeated requests
 -- for just wheels or the spellbook retain their cheaper path.
 kind=kind or "full"
 if queued then
  if kind~=queued then queued="full" end
  return
 end
 queued=kind
 C_Timer.After(delay or .12,function()
  local pending=queued
  queued=nil
  if not ready or conflict then return end
  if pending=="wheels" then
   R.refreshBagWheels()
   if R.edit and R.edit.group=="Items" then R.refreshEditor(false,"Items") end
  else R.rebuild(pending) end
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
local function windowName()
 return R.panelOwner() or R.inputOwner()
end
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
 lastBlock=tostring(action or "?").."  "..windowName()
 if #list>0 then lastBlock=lastBlock.."  "..table.concat(list,", ") end
end
local function status()
 local h=R.hub
 local spec=R.specLabel()
 R.say(string.format("v%s   %s   %s / %s   gamepad %s   A %s",readVersion(),
  h:GetAttribute("enabled") and "active" or "paused",(spec and spec.." / " or "")..R.current(),R.layer(),R.padOn() and "on" or "off",GetBindingAction("PAD1",true) or "?"))
 R.say("B  "..(GetBindingAction("PAD2",true) or "?").."    Window  "..windowName())
 if lastBlock then R.say("Last block  "..lastBlock) end
 local fm=GamepadMode and GamepadMode.FrameControlsManager
 local focus=fm and fm.isUIFocused and fm.focusedFrame
 local title=type(focus)=="table" and R.safe(focus.GetName,focus)
 local nav=SmartNavigation
 local navState=not nav and "unknown" or (not nav.enabled and "off" or (nav.isCursorSuspended and "suspended" or "on"))
 R.say("Gamepad focus  "..(title or (fm and fm.isUIFocused and "active" or "none")).."    Navigation  "..navState)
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
 elseif cmd=="undoimport" then
  local ok,msg=R.undoImport()
  R.say(ok and "Switched import backups." or msg)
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
 "ACTIVE_TALENT_GROUP_CHANGED","ACTIVE_COMBAT_CONFIG_CHANGED","PLAYER_TALENT_UPDATE",
 "LOOT_OPENED","LOOT_CLOSED","UI_ERROR_MESSAGE",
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
 elseif event=="ACTIVE_TALENT_GROUP_CHANGED" or event=="ACTIVE_COMBAT_CONFIG_CHANGED" or event=="PLAYER_TALENT_UPDATE" then
  -- Apply a confirmed switch now. Spellbook and form updates can arrive later.
  local id=R.activeSpec()
  if id and id~=R.char.layoutSpec then
   -- syncSpec already refreshes the book, forms and bindings in this pass.
   -- Later spell and form events still invalidate their own data.
   R.rebuild()
  else
   -- Some clients report the new group after the first event.
   R.bookDirty=true
   defer(.15,"book")
  end
 elseif event=="NEW_MOUNT_ADDED" then
  if R.edit and R.edit.group=="Mounts" and not R.locked() then R.refreshEditor(false,"Mounts") end
 elseif event=="LOOT_OPENED" then
  -- The first two event arguments are auto-loot and opened from an item.
  R.lootState=arg and not ok and not R.safe(IsFishingLoot) and "auto" or nil
  if R.combatFrame then R.markCombatKeys() end
 elseif event=="LOOT_CLOSED" then
  R.lootState=nil
 elseif event=="UI_ERROR_MESSAGE" then
  if R.lootState=="auto" and ERR_INV_FULL and not (issecretvalue and issecretvalue(ok)) and ok==ERR_INV_FULL then
   R.lootState="full"
   R.markCombatKeys()
  end
 elseif event=="MERCHANT_SHOW" then R.openMerchant()
 elseif event=="MERCHANT_CLOSED" then R.closeMerchant()
 elseif event=="PLAYER_LOGOUT" or event=="PLAYER_LEAVING_WORLD" then
  R.lootState=nil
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
  if R.dual then return end
  if type(arg)=="number" and arg>0 then R.readNative(arg) else R.rescan=true defer(.25) end
  R.dirty=true
 elseif event=="BAG_UPDATE_COOLDOWN" then
  R.dirty=true
  if R.cooldownChanged() then defer() end
 elseif event=="SPELLS_CHANGED" or event=="UPDATE_SHAPESHIFT_FORMS" then
  R.bookDirty=true R.dirty=true defer(.20,"book")
 elseif event=="LEARNED_SPELL_IN_SKILL_LINE" or event=="PLAYER_LEVEL_UP" or event=="PLAYER_ENTERING_WORLD" then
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
  defer(.30,"wheels")
 elseif event=="GET_ITEM_INFO_RECEIVED" or event=="ITEM_DATA_LOAD_RESULT" then
  if ok~=false and R.bag and R.bag[arg] then defer(.25,R.waiting[arg] and "full" or "wheels") end
 elseif event=="UPDATE_MACROS" then
  R.macrosDirty=true
  defer(.05)
 elseif event=="GROUP_ROSTER_UPDATE" then
  R.rosterDirty=true defer(.25)
 elseif event=="UPDATE_BINDINGS" then
  verifyGameplayKeys()
 else
  R.dirty=true defer(.20)
 end
end)
