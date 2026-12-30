-- Generated from source/ by build_mod.py; edit source instead.
local R=(function()
-- 1722 AD campaign rules. MIT license. Pure Lua; no War.app objects.
local R = {}
R.defaults = {
  ReserveCap=15000, FarmMax=20, StartingFarmLevel=3, StartingFoodSurplus=300, FortCost=250, FortInterval=30,
  FortIncrement=50, FortMax=5, FortCooldown=30, BombPercent=15,
  DefaultFertility=3, ApplyCarry=false, AllowProvisionalFertility=false, ShowSetupTools=false, StartFarms=true, StartForts=true, AIManageFarms=true,
  EnableFood=true, EnableForts=true,
  ExtraFortNames="Kiev, New York City, Quebec City, Buenos Aires, Rio de Janeiro, Belgium, Cairo", TribalSlots="AH,AI,AK,AM,Q,X,AD",
  FertilitySpec="", FarmSpec="", FortSpec="",
  EnableSeasons=true, StartMonth=3, StartYear=1722, WinterPercent=0, TropicalWinterPercent=20, SouthernSeasons=true,
  TropicNorthY=843, TropicSouthY=1550,
  BigEconomyIncome=130, MediumEconomyIncome=60, SmallFoodSurplus=50,
  FortImage="Fort", FarmMarkers=true,
  EnableFoodGifts=true, FoodGiftPercent=30, FarmIcons=true, FarmImage="Farm",
  StructureIcons=true, TextMarkers=false, FortPrice=75, FarmFortLock=true,
  SurplusMin=300, SurplusMax=400, HomeRadius=300, MajorTroops=1000, TinyTroops=200, MajorSurplusMin=400, MajorSurplusMax=450, TinySurplusMin=250, TinySurplusMax=300, ClearProvinces="Mexico City",
  CapitalNames="Saint Petersburg, St. Petersburg, Paris, London, Beijing, Vienna, Istanbul, Madrid, Amsterdam, Lisbon, New Delhi, Berlin, Munich, Stockholm, Tokyo, Warsaw, Rome, Denmark, Bangkok, Ifsahan, Muscat, Urumqi, Seoul, Fez, Switzerland, Bahir Dar, Tashkent, Banda Aceh, Kumasi, Uige", MarkerOffsets="", MarkerOffsetY=22, MarkerFontSize=9
}
R.factors={0,0.5,1,1.25,1.5}
R.fertilityNames={"Barren","Poor","Average","Fertile","Exceptional"}
-- War.app proxy objects throw if a key is missing. Client_CreateGame
-- gets a GameTemplate in the live web client, not the documented GameSettings.
function R.safeGet(obj,key)
 if not obj then return nil end
 -- Proxy metadata is explicitly supported by the War.app API.
 -- Its sandbox does not expose Lua's protected-call function.
 if obj.proxyType then
  for _,readable in ipairs(obj.readableKeys or {}) do
   if readable==key then return obj[key] end
  end
  return nil
 end
 return obj[key]
end
-- Never write keys absent from the engine's writable proxy metadata.
function R.trySet(obj,key,value)
 if obj.proxyType then
  for _,k in ipairs(obj.writableKeys or {}) do
   if k==key then obj[key]=value;return true end
  end
  return false
 end
 obj[key]=value;return true
end
-- Resolve using the actual game card table, not a stale saved card ID.
-- Template proxies do not always expose Cards; validate once game exists.
-- Mod IDs this campaign mod has been published under (v0.42 adds its new ID).
function R.command(payload)
 if type(payload)~="string" then return nil end
 local action,a,b=payload:match("^1722|([a-z_]+)|(%d+)|(%d+)$")
 return action,tonumber(a),tonumber(b)
end
function R.singlePlayerMode(obj)
 local single=R.safeGet(obj,"SinglePlayer")
 if type(single)=="boolean" then return single end
 local multi=R.safeGet(obj,"MultiPlayer")
 if type(multi)=="boolean" then return not multi end
 return nil -- mode is not exposed in this hook; enforce on actual game settings
end
function R.config(s)
  local c={}
  for k,v in pairs(R.defaults) do
    if s and s[k]~=nil then c[k]=s[k] else c[k]=v end
  end
  -- Migrate the previous standard fort price in saved templates. An explicitly
  -- chosen different price in a v0.39+ configuration is left alone.
  local ver=s and tonumber(s.ConfigVersion)
  if c.FortCost==500 and (not ver or ver<0.39) then c.FortCost=250 end
  -- v0.41: existing saved chapter-one templates still contain Moscow in the
  -- named starting-fort field. Move it to Kiev and add the requested colonial
  -- and Mediterranean forts. Retain any other existing named placements.
  if not ver or ver<0.41 then
    local names,seen={},{}
    local function include(list)
      for item in tostring(list or ""):gmatch("[^,;]+") do
        local name=item:match("^%s*(.-)%s*$")
        local key=name:lower():gsub("[^%a%d]","")
        if key~="" and key~="moscow" and not seen[key] then
          seen[key]=true;names[#names+1]=name
        end
      end
    end
    include(c.ExtraFortNames);include(R.defaults.ExtraFortNames)
    c.ExtraFortNames=table.concat(names,", ")
  end
  if s and s.CardID then c.CardID=s.CardID end
  return c
end
function R.int(v,lo,hi)
  local n=tonumber(v)
  if not n or n~=math.floor(n) or n<lo or n>hi then return nil end
  return n
end
R.monthNames={"January","February","March","April","May","June","July","August","September","October","November","December"}
-- One turn is one month. displayTurn counts from 1 (server passes T+1).
function R.date(displayTurn,c)
 local i=(c.StartMonth-1)+math.max(1,displayTurn or 1)-1
 return (i%12)+1, c.StartYear+math.floor(i/12)
end
function R.seasonOf(month)
 if month==12 or month<=2 then return "Winter" end
 if month<=5 then return "Spring" end
 if month<=8 then return "Summer" end
 return "Fall"
end
-- Climate zone from map Y (Geopolitical Earth 2016): tropics between the
-- calibrated Tropic of Cancer and Tropic of Capricorn lines.
function R.zone(y,c)
 if type(y)~="number" then return "N" end
 if y<c.TropicNorthY then return "N" end
 if y<=c.TropicSouthY then return "T" end
 return "S"
end
-- Farm output percent for a month and zone. Winter is lean, the fall harvest
-- makes up exactly what winter loses, so a full year averages 100%.
function R.seasonPercent(month,zone,c)
 if not c.EnableSeasons then return 100 end
 local m=month
 if zone=="S" and c.SouthernSeasons then m=(month+5)%12+1 end
 local winter=zone=="T" and c.TropicalWinterPercent or c.WinterPercent
 local s=R.seasonOf(m)
 if s=="Winter" then return winter end
 if s=="Fall" then return 200-winter end
 return 100
end
function R.seasonalYield(level,grade,month,zone,c)
 return math.floor(R.farmYield(level,grade)*R.seasonPercent(month,zone,c)/100)
end
function R.dateText(displayTurn,c)
 local m,y=R.date(displayTurn,c)
 return R.monthNames[m].." "..y..(c.EnableSeasons and (" ("..R.seasonOf(m)..")") or "")
end
-- Turns until the next northern winter month (0 if already winter).
function R.turnsToWinter(displayTurn,c)
 for k=0,11 do
  local m=R.date(displayTurn+k,c)
  if R.seasonOf(m)=="Winter" then return k end
 end
 return 0
end
-- v0.30: native War.app structure icons (drawn exactly like cities).
function R.nativeIcons(c)
 return WL.StructureType[c.FortIcon] or WL.StructureType.ArmyCamp, WL.StructureType[c.FarmIcon] or WL.StructureType.ResourceCache
end
function R.structureKey(hasFarm,hasFort)
 if hasFarm and hasFort then return "FarmFort" end
 if hasFarm then return "Farm" end
 if hasFort then return "Fort" end
 return nil
end
function R.farmBase(level)
  if level<=0 then return 0 end
  if level<=4 then return 100*2^(level-1) end
  return 800+400*(level-4)
end
function R.farmCost(level) return math.floor(R.farmBase(level)+0.5) end
function R.farmYield(level,grade)
  return math.floor(R.farmBase(level)*(R.factors[grade] or 1))
end
function R.food(production,consumption,reserve,cap)
  reserve=math.max(0,math.min(cap,reserve))
  local balance=production-consumption
  if balance>=0 then return math.min(cap,reserve+balance),0,0 end
  local charge=10*math.ceil(-balance/10)
  local paid=math.min(charge,reserve)
  return reserve-paid,charge-paid,charge
end
function R.starvation(territories,loss,random)
  -- Randomly select an eligible province for each loss. Large losses use
  -- randomized proportional allocation first to remain fast on large maps.
  local eligible,removed={},{}
  local total=0
  for id,n in pairs(territories) do
    if n>1 then eligible[#eligible+1]={id=id,available=n-1}; total=total+n-1 end
  end
  table.sort(eligible,function(a,b) return a.id<b.id end)
  local wanted=math.min(total,loss)
  local remain=wanted
  random=random or math.random
  if remain>3000 and total>0 then
    for _,e in ipairs(eligible) do
      local take=math.min(e.available,math.floor(wanted*e.available/total))
      e.available=e.available-take; remain=remain-take
      if take>0 then removed[e.id]=take end
    end
  end
  for i=#eligible,1,-1 do if eligible[i].available<=0 then table.remove(eligible,i) end end
  while remain>0 and #eligible>0 do
    local i=random(#eligible); local e=eligible[i]
    removed[e.id]=(removed[e.id] or 0)+1
    e.available=e.available-1; remain=remain-1
    if e.available==0 then eligible[i]=eligible[#eligible]; eligible[#eligible]=nil end
  end
  return removed,wanted-remain
end
function R.fortLevel(turn,built,c)
  return math.min(c.FortMax,1+math.max(0,math.floor((turn-built)/c.FortInterval)))
end
function R.fortStrength(level,c) return level*c.FortIncrement end
function R.fortUpgrade(f,turn,c)
  local level=R.fortLevel(turn,f.built,c)
  if level>f.level then
    f.hp=math.min(R.fortStrength(level,c),f.hp+(level-f.level)*c.FortIncrement)
    f.level=level
  end
end
function R.absorb(f,damage)
  local n=math.min(f.hp,math.max(0,damage)); f.hp=f.hp-n
  return damage-n,n
end
-- Native regular-army casualties are capped by the real defenders. Supply
-- the missing uncapped damage for an extra pool of stationary fort defenders.
-- In the standard 0%-luck campaign the result is straight-round combat.
function R.fortCombat(hp,attackers,attackPower,defenders,defensePower,nativeAttackLoss,nativeDefLoss,offRate,defRate)
  hp=math.max(0,hp)
  local function round(n) return math.floor(n+0.5) end
  -- If the original attacker damage was NOT capped, preserve it (including
  -- the engine's luck/rounding). Otherwise recover damage using the kill rate.
  local damage=nativeDefLoss
  if nativeDefLoss>=defenders then damage=math.max(damage,round(attackPower*offRate)) end
  local absorbed=math.min(hp,math.max(0,damage))
  local regularLost=math.min(defenders,math.max(0,damage-absorbed))
  local attackerLost=math.min(attackers,math.max(nativeAttackLoss,round((defensePower+hp)*defRate)))
  return {absorbed=absorbed,remaining=hp-absorbed,defenderLoss=regularLost,attackerLoss=attackerLost}
end
function R.canBuildFort(turn,last,c) return true end
-- A few obvious examples allow exercising fertility multipliers in the test.
-- All other unclassified provinces use the explicit default grade. This is
-- not a historical agricultural dataset; never use it in a multiplayer game.
R.testGrades={
 ["Paris"]=5,["Kiev"]=5,["Kyiv"]=5,["Moscow"]=4,["London"]=4,
 ["Amsterdam"]=5,["Cairo"]=5,["Asyut"]=5,["Luxor"]=5,
 ["Khartoum"]=3,["Bangui"]=4,["Kinshasa"]=4,["Agra"]=5,
 ["Shanghai"]=5,["Tokyo"]=4,["Ajdabiya"]=1,["Adrar"]=1,
 ["Agadez"]=1,["Arar"]=1,["Arkhangelsk"]=2,["Arkhangelsk Islands"]=1,
 ["Anchorage"]=2,["Akureyri"]=2,["Atyrau"]=2,["Al Jawf"]=1
}
function R.testGrade(name,default)
 return R.testGrades[name] or default
end
function R.parseSpec(s,lo,hi)
  local t={}
  if not s or s:match("^%s*$") then return t end
  for entry in s:gmatch("[^;]+") do
    local a,b=entry:match("^%s*(%d+)%s*:%s*(%d+)%s*$")
    local id=R.int(a,1,2147483647); local val=R.int(b,lo,hi)
    if not id or not val then return nil,"Invalid entry: "..entry end
    if t[id]~=nil then return nil,"Duplicate territory ID: "..id end
    t[id]=val
  end
  return t
end
-- Province names compared lower-case, letters and digits only.
local function normName(n) return (tostring(n or ""):lower():gsub("[^%a%d]","")) end
R.normName=normName
-- v0.31: tribal nations (by template slot letters) get no forts.
-- War.app slot numbers are 0-based: 0=A ... 25=Z, 26=AA ...
function R.slotName(n)
 if type(n)~="number" or n<0 then return nil end
 local s=""
 n=n+1
 while n>0 do local r=(n-1)%26;s=string.char(65+r)..s;n=math.floor((n-1)/26) end
 return s
end
function R.isTribal(slot,c)
 local name=R.slotName(slot)
 if not name then return false end
 for item in tostring(c.TribalSlots or ""):gmatch("[^,;%s]+") do
  if item:upper()==name then return true end
 end
 return false
end
-- v0.34: the phone app stores mod game data with text keys ("123"), the
-- web keeps numbers. Province/player ids are numbers everywhere in the mod,
-- so turn numeric text keys back into numbers on every read.
local function hasTextKeys(v,depth)
 if type(v)~="table" or v.proxyType or depth>12 then return false end
 for k,x in pairs(v) do
  if type(k)=="string" and k:match("^%-?%d+$") then return true end
  if hasTextKeys(x,depth+1) then return true end
 end
 return false
end
function R.fixKeys(v,depth)
 if type(v)~="table" or v.proxyType then return v end
 depth=depth or 0
 if depth==0 and not hasTextKeys(v,0) then return v end
 if depth>12 then return v end
 local out={}
 for k,x in pairs(v) do
  if type(k)=="string" and k:match("^%-?%d+$") then k=tonumber(k) end
  out[k]=R.fixKeys(x,depth+1)
 end
 return out
end
-- v0.35: the phone app hands out War.app dictionary keys (province, bonus,
-- player ids) as objects rather than numbers. Take the id from the value.
function R.kid(k,v)
 if type(k)=="number" then return k end
 local n=tonumber(k); if n then return n end
 if v~=nil and type(v)~="number" and type(v)~="string" and type(v)~="boolean" then
  local i=v.ID
  if type(i)=="number" then return i end
  n=tonumber(i); if n then return n end
  if type(i)=="table" then for _,f in ipairs({"Value","ID","Id"}) do n=tonumber(rawget(i,f)); if n then return n end end end
 end
 if type(k)=="table" then
  for _,f in ipairs({"Value","ID","Id","Key",1}) do n=tonumber(rawget(k,f)); if n then return n end end
  n=tonumber(tostring(k)); if n then return n end
 end
 if not R.badKey then
  local vid=nil
  if v~=nil and type(v)~="number" and type(v)~="string" and type(v)~="boolean" then vid=v.ID end
  R.badKey="key "..type(k).."="..tostring(k).." | value "..type(v).." ID "..type(vid).."="..tostring(vid)
 end
 return nil
end
-- Iterate a War.app dictionary by numeric id, skipping keys we cannot read.
function R.byId(coll)
 local f,s0,k=pairs(coll)
 return function()
  while true do
   local key,v=f(s0,k)
   k=key
   if key==nil then return nil end
   local id=R.kid(key,v)
   if id~=nil then return id,v end
  end
 end
end
return R

end)()
-- 1722 AD Campaign Systems v0.73: farms, food (incl. food gifts) and forts ONLY.
-- Diplomacy, gifting, cards and income are handled by War.app settings and
-- ready-made mods; that code has been deleted from this mod.
local D,C,T
local bombChecks,bombSeq,farmBuilt,seenOwner,pendingBuilds,pendingForts,foodSent,fortAt
local function current(game) return game.ServerGame.LatestTurnStanding end
local function active(game,p) return game.Game.PlayingPlayers[p]~=nil end
local function event(pid,msg,mods) return WL.GameOrderEvent.Create(pid,msg,{},mods) end
local function tell(pid,msg,add) add(event(pid,msg)) end
local function reject(pid,msg,skip,add)
 skip(WL.ModOrderControl.SkipAndSupressSkippedMessage);tell(pid,msg,add)
end
local function iconMod(game,id,where)
 -- v0.29: forts get our own square fort image; farms have no map icon.
 -- Also clears leftovers from earlier test versions.
 -- v0.37: never pass a non-number id to the engine (phone app crash).
 if type(id)~="number" then
  local n=R.kid(id,nil)
  if type(n)~="number" then
   R.badKey=R.badKey or ("iconMod("..tostring(where)..") got "..type(id).."="..tostring(id))
   return nil
  end
  id=n
 end
 local st=current(game).Territories[id]
 if not st then return nil end
 local prev=st.Structures or {}
 local delta={}
 local fortK=WL.StructureType.Custom(C.FortImage or "Fort")
 local farmK=WL.StructureType.Custom(C.FarmImage or "Farm")
 for _,key in ipairs({"Farm","FarmFort","Fort"}) do
  local k=WL.StructureType.Custom(key)
  if k~=fortK and k~=farmK and (prev[k] or 0)>0 then delta[k]=-prev[k] end
 end
 local want=(C.StructureIcons and C.EnableForts and D.forts[id]) and 1 or 0
 if (prev[fortK] or 0)~=want then delta[fortK]=want-(prev[fortK] or 0) end
 -- v0.73: farms show War.app's own structure icon (placed beside the army
 -- number, never on top of it, on web and phone).
 local wantFarm=(C.StructureIcons and C.FarmIcons and C.EnableFood and (D.farms[id] or 0)>0) and 1 or 0
 if (prev[farmK] or 0)~=wantFarm then delta[farmK]=wantFarm-(prev[farmK] or 0) end
 local m=WL.TerritoryModification.Create(id);m.AddStructuresOpt=delta;return m
end
local function name(game,pid)
 local gp=game.Game.Players[pid]
 if gp then
  -- v0.74: War.app's sandbox has no pcall; call DisplayName directly.
  local n=gp.DisplayName(nil,false)
  if n then return n end
 end
 return "Player "..tostring(pid)
end
local function everyone(game)
 local ids={}
 for pid,_ in R.byId(game.Game.Players) do ids[#ids+1]=pid end
 return ids
end
local function cost(order,expected)
 local c=order.CostOpt
 return (c and c[WL.ResourceType.Gold] or 0)==expected
end
local function province(game,id)
 return id and current(game).Territories[id] or nil
end
local function owned(game,p,id)
 local t=province(game,id);return t and t.OwnerPlayerID==p
end
-- A fort is lost when its province changes hands.
local function updateOwner(game,id,add)
 local t=province(game,id)
 if not t then return end
 local owner=t.OwnerPlayerID
 if seenOwner[id]~=nil and seenOwner[id]~=owner and D.forts[id] then
  D.forts[id]=nil
  add(event(owner,"Fort destroyed when province changed hands",{iconMod(game,id,"owner")}))
 end
 seenOwner[id]=owner;D.owners[id]=owner
end
local function zoneOf(game,id)
 D.zones=D.zones or {}
 local z=D.zones[id]
 if not z then
  local d=game.Map.Territories[id]
  z=R.zone(d and d.MiddlePointY,C);D.zones[id]=z
 end
 return z
end
function Server_AdvanceTurn_Start(game,add)
 C=R.config(Mod.Settings);D=R.fixKeys(Mod.PrivateGameData);if D then Mod.PrivateGameData=D end;T=game.Game.TurnNumber
 D.farms=D.farms or {};D.forts=D.forts or {};D.owners=D.owners or {};D.reserves=D.reserves or {};D.stats=D.stats or {};D.lastFort=D.lastFort or {};D.grades=D.grades or {}
 seenOwner={};farmBuilt={};bombChecks={};bombSeq=0;pendingBuilds={};pendingForts={};foodSent={};fortAt={};D.ships=D.ships or {}
 for id,t in R.byId(current(game).Territories) do seenOwner[id]=t.OwnerPlayerID end
end
local function commands(game,o,skip,add)
 local payload=o.Payload
 if not payload or payload:sub(1,5)~="1722|" then return end
 local action,a,b=payload:match("^1722|([a-z_]+)|(%d+)|(%d+)$")
 local p=o.PlayerID;a=R.int(a,0,2147483647);b=R.int(b,0,2147483647)
 if not active(game,p) or not action or not a or not b then reject(p,"Invalid campaign order",skip,add);return end
 local t=province(game,a)
 if action=="farm" then
  if t then updateOwner(game,a,add) end
  local level=(D.farms[a] or 0)+1
  local grade=D.grades[a] or C.DefaultFertility
  if C.FarmFortLock and (D.forts[a] or fortAt[a]) then
   reject(p,"Farm order rejected: this province has a fort. A province can hold a farm or a fort, not both.",skip,add);return
  end
  if not C.EnableFood or not owned(game,p,a) or grade==1 or level>C.FarmMax or farmBuilt[a] or b~=level or not cost(o,R.farmCost(level)) then
   reject(p,"Farm order invalid: ownership, fertility, price, level or one upgrade per turn.",skip,add);return
  end
  farmBuilt[a]=true
  pendingBuilds[#pendingBuilds+1]={p=p,id=a,kind="farm",level=level,price=R.farmCost(level)}
 elseif action=="fort" then
  if t then updateOwner(game,a,add) end
  local gp=game.Game.Players[p]
  if gp and R.isTribal(R.safeGet(gp,"Slot"),C) then reject(p,"Tribal nations cannot build forts.",skip,add);return end
  -- v0.73: one fort action per turn: build a new level-1 fort (b<=1) or
  -- upgrade an existing fort by one level (b=new level). Flat price.
  local price=C.FortPrice or 75
  local f=D.forts[a]
  local upgrade=b>=2
  local ok=C.EnableForts and owned(game,p,a) and not pendingForts[p]
  if ok and upgrade then ok=f~=nil and b==f.level+1 and b<=C.FortMax
  elseif ok then ok=f==nil end
  if ok and not upgrade and C.FarmFortLock and ((D.farms[a] or 0)>0 or farmBuilt[a]) then
   reject(p,"Fort order rejected: this province has a farm. A province can hold a farm or a fort, not both.",skip,add);return
  end
  -- v0.74: one fort build or upgrade per FortCooldown turns (starting forts
  -- count as built on turn 0).
  local cd=C.FortCooldown or 30
  local last=D.lastFort[p]
  if ok and cd>0 and last~=nil and T-last<cd then
   reject(p,"Fort order rejected: one fort build or upgrade every "..cd.." turns. Next fort action allowed on turn "..(last+cd)..".",skip,add);return
  end
  if not ok or not cost(o,price) then
   reject(p,"Fort order invalid: own the province, one fort action per turn, upgrade one level at a time (max "..C.FortMax.."), price "..price.." gold.",skip,add);return
  end
  pendingForts[p]=true;fortAt[a]=true
  pendingBuilds[#pendingBuilds+1]={p=p,id=a,kind="fort",level=upgrade and b or 1,price=price}
 elseif action=="food" then
  -- v0.73 food gift: a=receiving player ID, b=amount. Leaves storage now,
  -- arrives at the end of next turn, announced to everyone.
  local to=a
  local cap=math.floor(((D.stats[p] or {}).production or 0)*(C.FoodGiftPercent or 30)/100)
  local have=D.reserves[p] or 0
  local sent=foodSent[p] or 0
  if not C.EnableFood or not C.EnableFoodGifts or to==p or not active(game,to) or b<1 or sent+b>have or sent+b>cap then
   reject(p,"Food shipment invalid: needs a nation still playing, food in storage and at most "..(C.FoodGiftPercent or 30).."% of last turn's food production ("..cap..") per turn.",skip,add);return
  end
  foodSent[p]=sent+b
  D.reserves[p]=have-b
  D.ships[#D.ships+1]={from=p,to=to,amount=b,arrive=T+1}
  add(WL.GameOrderEvent.Create(p,name(game,p).." shipped "..b.." food to "..name(game,to).." (arrives next turn)",everyone(game),nil))
 else reject(p,"Unknown campaign order",skip,add) end
end
function Server_AdvanceTurn_Order(game,o,result,skip,add)
 if not D then return end
 if o.proxyType=="GameOrderCustom" then
  -- v0.76: server-made bomb check (see below). Only checks this server
  -- created earlier in the same turn are honoured; anything else is ignored.
  local key=o.Payload and o.Payload:match("^1722bomb|(%d+)$")
  if key then
   skip(WL.ModOrderControl.SkipAndSupressSkippedMessage)
   local chk=bombChecks[key];bombChecks[key]=nil
   if chk then
    local tt=current(game).Territories[chk.tid]
    local now=tt and tt.NumArmies.NumArmies or chk.before
    local killed=chk.before-now
    local want=math.floor(chk.before*(C.BombPercent or 15)/100+0.5)
    local back=killed-want
    if killed>0 and back>0 then
     local m=WL.TerritoryModification.Create(chk.tid);m.AddArmies=back
     add(WL.GameOrderEvent.Create(chk.pid,"Bomb strike at "..game.Map.Territories[chk.tid].Name..": "..want.." armies killed ("..(C.BombPercent or 15).."%)",{},{m}))
    end
   end
   return
  end
  commands(game,o,skip,add);return
 end
 -- Bomb card kills BombPercent% (default 15%) instead of War.app's fixed
 -- 50%. v0.76: the give-back is only added once the bomb has really landed.
 -- Right after the bomb order a hidden check order runs; it compares the
 -- target's armies before and after. If another mod (Advanced Diplo:
 -- bombing a nation you are at peace with, AI's don't play cards) cancelled
 -- the bomb, nothing died and nothing is given back.
 if o.proxyType=="GameOrderPlayCardBomb" then
  local bp=game.Game.Players[o.PlayerID]
  if bp and bp.IsAIOrHumanTurnedIntoAI then skip(WL.ModOrderControl.SkipAndSupressSkippedMessage);return end
  local tid=o.TargetTerritoryID
  local tt=tid and current(game).Territories[tid]
  if tt then
   bombSeq=bombSeq+1;local key=tostring(bombSeq)
   bombChecks[key]={tid=tid,pid=o.PlayerID,before=tt.NumArmies.NumArmies}
   add(WL.GameOrderCustom.Create(o.PlayerID,"Bomb check","1722bomb|"..key))
  end
  return
 end
 if o.proxyType~="GameOrderAttackTransfer" or not result or result.IsNullified then return end
 local p=o.PlayerID;local from=province(game,o.From);local to=province(game,o.To)
 if not from or not to or from.OwnerPlayerID~=p then return end
 updateOwner(game,o.From,add);updateOwner(game,o.To,add)
 if not result.IsAttack then return end
 local f=C.EnableForts and D.forts[o.To] or nil
 local atk=result.ActualArmies.NumArmies
 local def=to.NumArmies.NumArmies
 local oldAtk=result.AttackingArmiesKilled
 local oldDef=result.DefendingArmiesKilled
 local battle=nil
 local success=result.IsSuccessful
 if f and f.hp>0 then
  local off=tonumber(R.safeGet(game.Settings,"OffenseKillRate")) or 0.6
  local rate=tonumber(R.safeGet(game.Settings,"DefenseKillRate")) or 0.7
  local power=tonumber(R.safeGet(result.ActualArmies,"AttackPower")) or atk
  local defense=tonumber(R.safeGet(to.NumArmies,"DefensePower")) or def
  battle=R.fortCombat(f.hp,atk,power,def,defense,oldAtk.NumArmies,oldDef.NumArmies,off,rate)
  success=(battle.remaining==0 and battle.defenderLoss>=def and atk>battle.attackerLoss and result.IsSuccessful)
 end
 if battle then
  -- IsSuccessful is engine-owned. Write only the two supported Armies
  -- casualty fields, retaining native special-unit lists when applicable.
  local defenderUnits=oldDef.SpecialUnits
  if battle.remaining>0 or battle.defenderLoss<def then
   defenderUnits=nil
  end
  if defenderUnits and #defenderUnits==0 then defenderUnits=nil end
  local attackerUnits=oldAtk.SpecialUnits
  if attackerUnits and #attackerUnits==0 then attackerUnits=nil end
  result.DefendingArmiesKilled=WL.Armies.Create(battle.defenderLoss,defenderUnits)
  result.AttackingArmiesKilled=WL.Armies.Create(battle.attackerLoss,attackerUnits)
  f.hp=battle.remaining
  if f.hp<=0 then
   D.forts[o.To]=nil
   local icon=iconMod(game,o.To,"fortfall")
   add(event(p,"Fort destroyed: "..battle.absorbed.." strength lost; "..battle.attackerLoss.." attacking regular armies lost",icon and {icon} or nil),true)
  else
   tell(p,"Fort: "..battle.absorbed.." strength lost ("..f.hp.." remaining); "..battle.attackerLoss.." attacking regular armies lost",add)
  end
 end
end
function Server_AdvanceTurn_End(game,add)
 local s=current(game)
 for id,idV_ in R.byId(s.Territories) do updateOwner(game,id,add) end
 local finished={}
 for _,b in ipairs(pendingBuilds or {}) do
  if owned(game,b.p,b.id) then
   if b.kind=="farm" then D.farms[b.id]=b.level
   elseif b.level>1 and D.forts[b.id] then
    local f=D.forts[b.id];f.level=b.level;f.hp=math.min(R.fortStrength(b.level,C),f.hp+C.FortIncrement);D.lastFort[b.p]=T
   else D.forts[b.id]={level=1,hp=C.FortIncrement,built=T+1};D.lastFort[b.p]=T end
   local msg=(b.kind=="farm" and ("Farm level "..b.level.." completed at ") or (b.level>1 and ("Fort upgraded to level "..b.level.." at ") or "Fort completed at "))..game.Map.Territories[b.id].Name
   local f=finished[b.id]
   if not f then f={p=b.p,messages={},labels={}};finished[b.id]=f end
   f.messages[#f.messages+1]=msg
   f.labels[#f.labels+1]=b.kind=="farm" and ("FARM L"..b.level.." READY") or "FORT READY"
   f.icon=b.kind=="farm" and "Farm.png" or "Fort.png"
  else
   local e=event(b.p,"Construction cancelled: province lost; "..b.price.." gold refunded")
   e.AddResourceOpt={[b.p]={[WL.ResourceType.Gold]=b.price}};add(e)
  end
 end
 local builtIDs={};for id in pairs(finished) do builtIDs[#builtIDs+1]=id end;table.sort(builtIDs)
 for _,id in ipairs(builtIDs) do
  local f=finished[id]
  -- v0.73: the owner alone gets the details (levels); the map change goes
  -- out separately with no level or food information.
  add(event(f.p,table.concat(f.messages,"; ")))
  add(event(f.p,"Construction at "..game.Map.Territories[id].Name,{iconMod(game,id,"built")}))
 end
 -- v0.73: deliver food shipped last turn.
 local keep={}
 for _,sh in ipairs(D.ships or {}) do
  if sh.arrive<=T then
   if active(game,sh.to) then
    D.reserves[sh.to]=math.min(C.ReserveCap,(D.reserves[sh.to] or 0)+sh.amount)
    add(WL.GameOrderEvent.Create(sh.to,sh.amount.." food from "..name(game,sh.from).." arrived in "..name(game,sh.to).."'s storage",everyone(game),nil))
   end
  else keep[#keep+1]=sh end
 end
 D.ships=keep
 local holdings={}
 local month=R.date(T,C)
 for id,t in R.byId(s.Territories) do
  updateOwner(game,id,add)
  local p=t.OwnerPlayerID
  if active(game,p) then
   if not holdings[p] then holdings[p]={prod=0,cons=0,armies={},ids={}} end
   local h=holdings[p]
   h.ids[#h.ids+1]=id;h.armies[id]=t.NumArmies.NumArmies
   local lvl,gr=D.farms[id] or 0,D.grades[id] or C.DefaultFertility
   h.base=(h.base or 0)+R.farmYield(lvl,gr)
   h.prod=h.prod+R.seasonalYield(lvl,gr,month,zoneOf(game,id),C)
   h.cons=h.cons+t.NumArmies.NumArmies
  end
 end
 -- Next-turn state is visible to players before they submit orders. Upgrade
 -- here as well as at Start (idempotent) to show original L2 forts on turn 31.
 local playerData={}
 for p,h in pairs(holdings) do
  -- AI assistance uses remaining gold only; cannot spend gold already used in base orders.
  if C.EnableFood and C.AIManageFarms and game.Game.Players[p].IsAIOrHumanTurnedIntoAI and (h.base or 0)<h.cons then
   local gold=tonumber(s.NumResources(p,WL.ResourceType.Gold)) or 0
   local bestID=nil
   local bestScore=0
   for _,id in ipairs(h.ids) do
    local level=(D.farms[id] or 0)+1
    local grade=D.grades[id] or C.DefaultFertility
    local price=R.farmCost(level)
    local gain=R.farmYield(level,grade)-R.farmYield(level-1,grade)
    if type(id)=="number" and not farmBuilt[id] and level<=C.FarmMax and not (C.FarmFortLock and D.forts[id]) and
      type(price)=="number" and price>0 and price<=gold and type(gain)=="number" and gain>0 then
     local score=gain/price
     if score>bestScore then
      bestID=id
      bestScore=score
     end
    end
   end
   -- Requote the selected province immediately before charging. Do not carry
   -- potentially unset price/gain locals across the engine event callback.
   if type(bestID)=="number" then
    local level=(D.farms[bestID] or 0)+1
    local grade=D.grades[bestID] or C.DefaultFertility
    local price=R.farmCost(level)
    local gain=R.farmYield(level,grade)-R.farmYield(level-1,grade)
    if type(price)=="number" and price>0 and price<=gold and type(gain)=="number" and gain>0
      and level<=C.FarmMax and not farmBuilt[bestID] then
     local charges={}
     charges[WL.ResourceType.Gold]=0-price
     local resources={}
     resources[p]=charges
     D.farms[bestID]=level
     local a=event(p,"AI purchased farm upgrade")
     add(event(p,"Construction at "..game.Map.Territories[bestID].Name,{iconMod(game,bestID,"ai")}))
     a.AddResourceOpt=resources
     h.base=(h.base or 0)+gain
     add(a)
    end
   end
  end
  local reserve,loss,charge=0,0,0
  if C.EnableFood then reserve,loss,charge=R.food(h.prod,h.cons,D.reserves[p] or 0,C.ReserveCap) end
  D.reserves[p]=reserve
  local removed,actual=R.starvation(h.armies,loss)
  local mods={}
  for id,n in pairs(removed) do local m=WL.TerritoryModification.Create(id);m.AddArmies=-n;mods[#mods+1]=m end
   local msg=C.EnableFood and (R.dateText(T,C)..": Food +"..h.prod.." / -"..h.cons.."; reserves "..reserve.."/"..C.ReserveCap) or "Campaign turn update"
  if actual>0 then msg=msg.."; starvation lost "..actual.." armies" end
  if actual<loss then msg=msg.." (minimum garrisons protected)" end
  -- v0.73: food numbers are private (no territory changes attached, so
  -- nobody else can see them); starvation losses go out separately with a
  -- neutral message.
  if C.EnableFood then add(WL.GameOrderEvent.Create(p,msg,{},nil)) end
  if #mods>0 then add(WL.GameOrderEvent.Create(p,"Campaign update",{},mods)) end
  D.stats[p]={production=h.prod,baseProduction=h.base or 0,consumption=h.cons,losses=actual,charge=charge}
  local fs,ft={},{}
  for _,id in ipairs(h.ids) do fs[id]=D.farms[id];ft[id]=D.forts[id] end
  local inc=0
  for _,sh in ipairs(D.ships) do if sh.to==p then inc=inc+sh.amount end end
  playerData[p]={reserve=reserve,stats=D.stats[p],farms=fs,forts=ft,lastFort=D.lastFort[p],incoming=inc}
 end
 local diag=R.badKey or D.diag
 if diag and not D.diagShown then
  local who=nil
  for p,_ in R.byId(game.Game.PlayingPlayers) do if not who or p<who then who=p end end
  if who then D.diagShown=true;add(WL.GameOrderEvent.Create(who,"1722 AD debug: "..tostring(diag),nil,{})) end
 end
 Mod.PrivateGameData=D
 local marks={}
 for id,l in pairs(D.farms) do if l>0 then marks[id]={f=1} end end
 for id,_ in pairs(D.forts) do marks[id]=marks[id] or {};marks[id].t=1 end
 Mod.PublicGameData={grades=D.grades,marks=marks}
 Mod.PlayerGameData=playerData
end
