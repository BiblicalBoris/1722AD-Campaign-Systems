-- Generated from source/ by build_mod.py; edit source instead.
local M=(function()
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
local M={}
local function add(game,action,a,b,text,cost)
 if not game.Us then return end
 local gold=cost and cost>0 and {[WL.ResourceType.Gold]=cost} or nil
 -- v0.73: the order text other players could see says nothing about
 -- farms, levels or food amounts (food shipments are announced publicly anyway).
 local shown=action=="food" and text or "Campaign order"
 local o=WL.GameOrderCustom.Create(game.Us.ID,shown,"1722|"..action.."|"..a.."|"..b,gold)
 -- Custom phase assignments were removed in War.app 5.31.
 -- Let the native engine place custom orders in its supported phase.
 local orders=game.Orders
 for _,pending in ipairs(orders) do
  if pending.proxyType=="GameOrderCustom" and pending.Payload==o.Payload then UI.Alert("This order is already queued.");return end
 end
 -- Native order proxies are immutable on the web client. The supported
 -- constructor, queue labels and pending map layer supply the UI instead.
 orders[#orders+1]=o;game.Orders=orders
 if (action=="farm" or action=="fort") and CampaignPendingLayer and CampaignPendingLayer.IsVisible() then CampaignPendingLayer.Rebuild() end
end
local function confirmConstruction(game,id,name,kind,level,price)
 price=math.floor((price or 0)+0.5)
 game.CreateDialog(function(parent,max,scroll,g,done)
  local root=UI.CreateVerticalLayoutGroup(parent)
  local label=kind=="farm" and ("Farm level "..level) or (level>1 and ("Fort upgrade to level "..level) or "New fort")
  UI.CreateLabel(root).SetText(label.." at "..name)
  UI.CreateLabel(root).SetText(price.." gold - active next turn")
  UI.CreateButton(root).SetText("Build").SetOnClick(function()
   add(game,kind,id,level,kind=="farm" and ("Farm "..name.." level "..level.." ("..price.." gold)") or (level>1 and ("Upgrade fort at "..name.." to level "..level) or ("Build fort at "..name)),price)
   done()
  end)
  UI.CreateButton(root).SetText("Cancel").SetOnClick(function() done() end)
 end)
end
local function territoryPicker(game,fn,close)
 -- v0.39: works on the phone app. A list of your provinces opens first;
 -- "Tap a province on the map" starts the map pick only after every
 -- pop-up has closed (a pop-up cancelled the pick on the phone).
 if close then close() end
 local mine={}
 local st=game.LatestStanding and game.LatestStanding.Territories
 if st and game.Us then
  for id,t in R.byId(st) do
   if t.OwnerPlayerID==game.Us.ID then
    local d=game.Map.Territories[id]
    mine[#mine+1]={id=id,name=d and d.Name or tostring(id)}
   end
  end
 end
 table.sort(mine,function(a,b) return a.name<b.name end)
 local options={{text="Tap a province on the map",selected=function()
  UI.InterceptNextTerritoryClick(function(details)
   if details then fn(details.ID,details.Name) end
  end)
 end}}
 for _,m in ipairs(mine) do
  local pick=m
  options[#options+1]={text=pick.name,selected=function() fn(pick.id,pick.name) end}
 end
 UI.PromptFromList("Choose a province",options)
end
-- v0.77: campaign rules shown in-game (Game > 1722 AD Campaign Systems > Campaign Rules)
local RULES={
  "1722 ALTERNATE HISTORY ROLEPLAY RULES",
  "",
  "GENERAL RULES",
  "- Declare war publicly before attacking. Post it in public chat on the turn you declare in the diplo mod, and give a reason: territorial expansion, political fallout, defense of an ally, a broken treaty, a trade dispute, and so on.",
  "- No attacking without a declaration. Any attack on a nation you haven't publicly declared war on breaks the rules.",
  "- Announce peace and alliances publicly. When you make peace or form an alliance, post it in public chat with the terms.",
  "- Stay realistic to your nation and its people. Your wars, alliances and deals should make sense for your nation in 1722: its interests, its neighbors, its rivals, and what its people would support.",
  "- High Tribunal rulings are final.",
  "",
  "GIFTING TERRITORY (GIFT CARD)",
  "- You can only gift a province to an ally of at least 12 turns.",
  "- The ally has to be a nation you border, or the province has to be coastal.",
  "- The province has to be behind the front lines, not in the path of an enemy attack.",
  "- The receiving ally must declare war the same turn you gift it, so the province can be attacked the turn they receive it.",
  "- Announce the gift in public chat on the turn you play the card, the same way you'd announce a declaration of war.",
  "- You can't gift your capital.",
  "- You can't gift land if you'd have none left the next turn.",
  "",
  "SELLING AND BUYING LAND",
  "- Land that's being sold or bought doesn't follow the gifting rules above.",
  "- You can sell or buy land with any nation, as long as the deal isn't used to block an enemy's route to attack.",
  "",
  "GIFTING GOLD",
  "- You can gift up to 30% of the gold your nation makes per turn.",
  "",
  "GIFTING FOOD",
  "- You can gift up to 30% of the food your nation makes per turn.",
  "",
  "BREAKING THE RULES",
  "- Anyone who breaks these rules can be declared a Public Enemy (PE). The High Tribunal will then keep sanctioning that nation until it's making effectively no gold per turn and is helpless."
}
local function showRules(game)
 game.CreateDialog(function(parent,setMax,setScroll,g,done)
  setMax(600,700);setScroll(false,true)
  local r=UI.CreateVerticalLayoutGroup(parent)
  for _,l in ipairs(RULES) do
   local lab=UI.CreateLabel(r).SetText(l)
   if l~="" and l:sub(1,1)~="-" then lab.SetColor("#EAC86D") end
  end
  UI.CreateButton(r).SetText("Close").SetOnClick(function() done() end)
 end)
end
function M.render(rootParent,game,close,purchaseOnly)
 local root=UI.CreateVerticalLayoutGroup(rootParent)
 local c=R.config(Mod.Settings)
 local function heading(s) UI.CreateLabel(root).SetText(s).SetColor("#EAC86D") end
 local function btn(text,fn) UI.CreateButton(root).SetText(text).SetOnClick(fn) end
 if not purchaseOnly then btn("Campaign Rules",function() showRules(game) end) end
 if not game.Us then UI.CreateLabel(root).SetText("Campaign statistics are private.");return end
 local data=R.fixKeys(Mod.PlayerGameData or {});local pub=R.fixKeys(Mod.PublicGameData or {})
 local stats=data.stats or {};local pid=game.Us.ID
 if not purchaseOnly then
  heading("Game actions")
  local turn=game.Game.TurnNumber
  local m,y=R.date(turn,c)
  UI.CreateLabel(root).SetText(R.monthNames[m].." "..y.." | Turn "..turn).SetColor("#FFFFFF")
  if c.EnableSeasons then
   local south=c.SouthernSeasons and (m+5)%12+1 or m
   UI.CreateLabel(root).SetText("Season: North "..R.seasonOf(m).." | South "..R.seasonOf(south))
  end
  if c.EnableSeasons and c.EnableFood then
   UI.CreateLabel(root).SetText("Farm output: N "..R.seasonPercent(m,"N",c).."% | Tropics "..R.seasonPercent(m,"T",c).."% | S "..R.seasonPercent(m,"S",c).."%")
  end
  if c.EnableFood then
   local production=stats.production or 0
   local consumption=stats.consumption or 0
   local balance=production-consumption
   UI.CreateLabel(root).SetText("Food storage: "..(data.reserve or 0).." / "..c.ReserveCap).SetColor("#C6D99C")
   UI.CreateLabel(root).SetText("Net food: "..(balance>=0 and "+" or "")..balance.." / turn (last turn)").SetColor(balance>=0 and "#C6D99C" or "#FF8888")
   UI.CreateLabel(root).SetText("Produced: "..production.." | Used: "..consumption)
   if (stats.charge or 0)>0 then UI.CreateLabel(root).SetText("Food shortage: "..stats.charge).SetColor("#FF8888") end
   if (stats.losses or 0)>0 then UI.CreateLabel(root).SetText("Starvation losses: "..stats.losses).SetColor("#FF8888") end
   if (data.incoming or 0)>0 then UI.CreateLabel(root).SetText("Food arriving next turn: "..data.incoming).SetColor("#C6D99C") end
  end
 end
 if c.EnableFood or c.EnableForts then heading("Construction") end
 if c.EnableFood then btn("Build or upgrade farm",function()
  territoryPicker(game,function(id,name)
   local t=game.LatestStanding.Territories[id]
   if not t or t.OwnerPlayerID~=pid then UI.Alert("Choose one of your provinces.");return end
   local grade=(pub.grades or {})[id] or c.DefaultFertility
   local n=((data.farms or {})[id] or 0)+1
   if c.FarmFortLock and (data.forts or {})[id] then UI.Alert(name.." has a fort. A province can hold a farm or a fort, not both.");return end
   if grade==1 or n>c.FarmMax then UI.Alert("Barren or maximum farm level.");return end
   local price=R.farmCost(n)
   confirmConstruction(game,id,name,"farm",n,price)
  end,close)
 end) end
  local tribal=R.isTribal(R.safeGet(game.Us,"Slot"),c)
 if c.EnableForts and not tribal then btn("Build or upgrade fort ("..(c.FortPrice or 75).." gold)",function()
  for _,o in ipairs(game.Orders) do
   local action=R.command(o.proxyType=="GameOrderCustom" and o.Payload or nil)
   if action=="fort" then UI.Alert("One fort build or upgrade per turn; remove the queued fort order first.");return end
  end
  -- v0.74: one fort build or upgrade every FortCooldown turns.
  local cd=c.FortCooldown or 30
  if cd>0 and data.lastFort~=nil and game.Game.TurnNumber-data.lastFort<cd then
   UI.Alert("Forts can be built or upgraded once every "..cd.." turns. Your next fort action is allowed on turn "..(data.lastFort+cd)..".");return
  end
  territoryPicker(game,function(id,name)
   local t=game.LatestStanding.Territories[id]
   if not t or t.OwnerPlayerID~=pid then UI.Alert("Choose one of your provinces.");return end
   local f=(data.forts or {})[id]
   if f then
    if f.level>=c.FortMax then UI.Alert("This fort is already at the maximum level ("..c.FortMax..").");return end
    confirmConstruction(game,id,name,"fort",f.level+1,c.FortPrice or 75)
   else
    if c.FarmFortLock and ((data.farms or {})[id] or 0)>0 then UI.Alert(name.." has a farm. A province can hold a farm or a fort, not both.");return end
    confirmConstruction(game,id,name,"fort",1,c.FortPrice or 75)
   end
  end,close)
 end) end

 -- v0.73: send food to another nation (separate from the Gift Gold mod).
 if c.EnableFood and c.EnableFoodGifts and not purchaseOnly then
  heading("Trade")
  btn("Send food",function()
   local cap=math.floor((stats.production or 0)*(c.FoodGiftPercent or 30)/100)
   local queuedFood=0
   for _,o in ipairs(game.Orders or {}) do
    local action,_,amt=R.command(o.proxyType=="GameOrderCustom" and o.Payload or nil)
    if action=="food" then queuedFood=queuedFood+amt end
   end
   local left=math.min((data.reserve or 0),cap)-queuedFood
   if left<1 then UI.Alert("No food can be sent this turn. Limit: "..(c.FoodGiftPercent or 30).."% of last turn's production ("..cap..") and only from storage ("..(data.reserve or 0)..").");return end
   local options={}
   for p2,gp in R.byId(game.Game.PlayingPlayers) do
    if p2~=pid then
     local who=gp.DisplayName(nil,false)
     options[#options+1]={text=who,selected=function()
      game.CreateDialog(function(parent,max,scroll,g,done)
       local r=UI.CreateVerticalLayoutGroup(parent)
       UI.CreateLabel(r).SetText("Send food to "..who)
       UI.CreateLabel(r).SetText("You can send up to "..left.." this turn. It arrives next turn and everyone is told.")
       local amt=UI.CreateNumberInputField(r).SetSliderMinValue(1).SetSliderMaxValue(left).SetValue(left)
       UI.CreateButton(r).SetText("Ship food").SetOnClick(function()
        local n=math.floor(tonumber(amt.GetValue()) or 0)
        if n<1 or n>left then UI.Alert("Choose 1 to "..left);return end
        add(game,"food",p2,n,"Ship "..n.." food to "..who,0)
        done()
       end)
       UI.CreateButton(r).SetText("Cancel").SetOnClick(function() done() end)
      end)
     end}
    end
   end
   table.sort(options,function(x,y) return x.text<y.text end)
   if close then close() end
   UI.PromptFromList("Send food to which nation?",options)
  end)
 end
 if not purchaseOnly then
 local queued={}
 for _,o in ipairs(game.Orders or {}) do
  local action,id,level=R.command(o.proxyType=="GameOrderCustom" and o.Payload or nil)
  if action=="farm" or action=="fort" then
   local t=game.Map.Territories[id]
   if t then queued[#queued+1]=t.Name..": "..(action=="farm" and ("Farm L"..level) or (level>1 and ("Fort L"..level) or "New fort")).." (building - next turn)" end
  elseif action=="food" then
   local gp=game.Game.Players[id]
   queued[#queued+1]="Food shipment: "..level.." to "..(gp and gp.DisplayName(nil,false) or "?")
  end
 end
 if #queued>0 then UI.CreateLabel(root).SetText(table.concat(queued,"\n")).SetColor("#D8B766") end
 if data.report and R.safeGet(game.Settings,"SinglePlayer") then
  btn("Setup report (single-player)",function()
   game.CreateDialog(function(parent,max,scroll,g,done)
    local r=UI.CreateVerticalLayoutGroup(parent)
    UI.CreateLabel(r).SetText(data.report)
   end)
  end)
 end
 btn("Inspect province",function()
  territoryPicker(game,function(id,name)
   local g=(pub.grades or {})[id] or c.DefaultFertility
   local l=(data.farms or {})[id] or 0
   local f=(data.forts or {})[id]
   local text=name.." | Fertility: "..R.fertilityNames[g].."\nFarm level "..l.." | Food: "..R.farmYield(l,g)
   if f then text=text.."\nFort level "..f.level.." | Strength: "..f.hp end
   UI.Alert(text)
  end,close)
 end)

 end
end
return M

end)()
function Client_PresentMenuUI(rootParent,setMaxSize,setScrollable,game,close)
 setScrollable(false,true)
 M.render(rootParent,game,close,false)
end
