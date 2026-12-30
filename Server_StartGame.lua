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
local function structure(t,key)
 local a=t.Structures or {}
 a[key]=1; t.Structures=a
end
local function incomeOf(pid,ids)
 local settings=GameRef.Settings
 local base=R.safeGet(settings,"MinimumArmyBonus") or 0
 local over=R.safeGet(settings,"OverriddenBonuses") or {}
 local owned={};for _,id in ipairs(ids) do owned[id]=true end
 local total=base
 for bid,b in R.byId(GameRef.Map.Bonuses) do
  local all=#b.Territories>0
  for _,t in ipairs(b.Territories) do if not owned[t] then all=false;break end end
  if all then local v=over[bid];if v==nil then v=b.Amount end;total=total+v end
 end
 return total
end
function Server_StartGame(game,standing)
 GameRef=game
 local c=R.config(Mod.Settings)
 local grades=R.parseSpec(c.FertilitySpec,1,5) or {}
 if c.AllowProvisionalFertility then
  if R.singlePlayerMode(game.Settings)~=true then
   error("Provisional fertility cannot initialize outside a single-player test. Turn it off before creating multiplayer.")
  end
  for id,details in R.byId(game.Map.Territories) do
   if grades[id]==nil then grades[id]=R.testGrade(details.Name,c.DefaultFertility) end
  end
 end
 local farms=R.parseSpec(c.FarmSpec,0,c.FarmMax) or {}
 local forts=R.parseSpec(c.FortSpec,0,c.FortMax) or {}
 local d={grades=grades,farms={},forts={},lastFort={},reserves={},owners={},stats={}}
 local holdings={}
 -- v0.33: read every province once into plain Lua tables. The phone app's
 -- engine rejected indexing standing.Territories by id inside loops.
 local terr,armies={},{}
 for id,t in R.byId(standing.Territories) do
  terr[id]=t;armies[id]=t.NumArmies.NumArmies
 end
 -- v0.73: chapter-two carry-over. Sets each listed province's owner (by
 -- slot) and armies to its chapter-one result plus the V2 growth.
 local carry=nil
 if c.ApplyCarry then
  carry=(function()
-- v0.73 chapter-two carry-over (generated from the chapter-one GameFeed, game 45967653, turn 10).
-- armies: {territoryID, slot, armies} sets owner and armies at game start (ApplyCarry on).
-- net: only nations whose season-corrected chapter-one surplus beats their size band (Austria, HRE).
-- farms: chapter-one built farms {territoryID=level}; net: {anchorTerritoryID=food net target}.
return {
armies={
{1,7,401},{2,7,1},{3,4,301},{4,4,1},{12,1,1},{13,1,1},{14,1,1},{15,1,1557},{16,1,1},{17,1,1},{18,1,1},{19,1,1},
{20,1,1},{21,28,245},{22,1,1},{24,4,633},{25,4,1},{26,4,1},{27,4,1},{28,4,1},{29,15,15},{30,4,8},{31,15,52},{32,15,21},
{33,15,405},{34,4,1},{35,4,14},{36,4,1},{37,15,31},{38,15,28},{39,4,1},{40,5,61},{41,15,30},{42,6,1},{43,6,1},{44,6,1},
{45,6,1},{46,6,1},{47,6,1},{48,6,1},{49,6,1},{50,6,1},{51,6,651},{52,2,26},{53,8,1},{54,8,16},{55,8,295},{63,2,1},
{64,2,51},{65,2,1},{68,4,1},{69,5,15},{70,5,1},{71,5,14},{72,5,2},{73,5,1},{74,5,1},{75,5,1},{76,5,306},{77,5,1},
{78,4,81},{79,4,1},{108,10,201},{109,14,1},{110,10,1},{111,14,1},{113,14,1},{114,0,105},{115,33,13},{116,33,7},{119,33,7},{120,0,1},
{121,14,1},{122,14,1},{123,0,1},{124,14,1},{125,0,1},{126,0,746},{127,0,1},{128,0,1},{129,0,11},{130,0,10},{131,0,10},{132,0,1},
{133,14,1},{134,0,11},{138,5,1},{139,5,1},{140,5,2},{141,5,2},{142,5,1},{143,5,3},{144,5,4},{145,5,1},{146,5,1},{147,5,1},
{148,5,1},{149,5,1},{150,5,3},{151,5,1},{152,5,203},{153,5,1},{154,5,1},{155,5,1},{156,5,6},{157,5,10},{158,5,1},{159,5,101},
{160,5,2},{161,5,6},{162,27,22},{163,27,19},{164,27,23},{165,23,6},{166,23,5},{167,5,1},{168,5,1},{169,5,199},{170,5,1},{171,5,30},
{172,5,4},{173,5,205},{174,5,1},{175,5,1},{176,5,2},{177,5,1},{178,5,100},{179,5,1},{180,5,1},{181,5,8},{182,5,30},{183,5,1},
{184,5,1},{185,5,1},{186,5,1},{187,5,1},{188,5,1},{189,5,1},{190,5,298},{191,5,1},{192,5,1},{193,5,1},{194,5,1},{195,5,1},
{196,5,14},{197,5,2},{198,5,12},{199,5,61},{200,5,5},{201,27,24},{202,27,51},{203,27,21},{204,27,237},{205,27,32},{206,27,19},{207,27,23},
{208,27,23},{209,23,18},{210,23,1},{211,23,1},{212,23,1},{213,23,8},{214,23,8},{215,23,1},{216,23,7},{217,23,1},{218,23,1},{219,23,1},
{220,23,1},{221,23,3},{222,23,1},{223,23,4},{224,23,11},{225,23,1},{226,23,1},{227,23,1},{228,23,1},{229,23,2},{230,23,13},{231,23,9},
{232,1,51},{233,2,26},{234,8,31},{235,18,1},{236,18,1},{237,18,1},{238,18,1},{239,10,1},{240,14,1},{241,14,1},{242,14,851},{243,14,1},
{244,4,1},{245,5,5},{246,5,1},{247,5,1},{248,18,1},{249,18,1},{250,18,1},{251,18,1},{252,18,339},{253,18,1},{254,18,1},{255,23,3},
{256,23,13},{257,23,13},{258,18,41},{259,2,51},{260,18,1},{261,18,1},{262,18,149},{263,23,13},{264,23,1},{265,23,29},{266,23,6},{267,23,1},
{268,23,20},{269,18,1},{270,18,69},{271,18,1},{272,18,1},{273,18,1},{274,23,7},{275,23,15},{276,23,3},{277,23,2},{278,23,1},{279,23,2},
{280,23,3},{281,23,2},{282,23,4},{283,23,1},{284,5,9},{285,23,18},{286,23,5},{287,23,1},{288,23,6},{289,23,21},{290,23,26},{291,23,1},
{292,23,1},{293,23,1},{294,24,1},{295,23,2},{296,24,1},{297,5,1},{298,24,1},{299,24,1},{300,24,1},{301,24,1},{302,24,1},{303,5,1},
{304,5,4},{305,24,1},{306,24,1},{307,24,1},{308,2,1},{309,2,1},{310,2,1},{311,2,41},{312,2,51},{313,2,1},{316,2,10},{317,2,1},
{318,2,1},{323,2,51},{333,1,26},{336,1,51},{349,1,40},{422,16,7},{423,33,1},{424,33,1},{425,33,1},{426,33,1},{427,33,1},{428,33,1},
{429,33,25},{430,33,1},{431,33,16},{432,34,33},{433,33,21},{434,33,5},{435,33,1},{436,33,2},{437,33,1},{438,33,1},{439,33,3},{440,2,1},
{441,33,16},{442,34,20},{443,33,53},{444,2,37},{445,2,1},{446,1,2},{447,1,1},{448,1,1},{449,2,1},{450,2,1},{451,2,1},{452,6,1},
{453,6,1},{454,6,21},{455,6,21},{456,6,21},{457,6,21},{458,6,1},{459,6,1},{460,6,1},{461,6,1},{462,6,1},{463,6,1},{464,6,1},
{465,6,1},{466,6,1},{467,6,1},{468,6,1},{469,6,1},{470,6,1},{471,0,1},{472,0,1},{473,0,1},{474,0,1},{475,0,1},{476,0,130},
{477,0,244},{478,0,1},{479,0,1},{480,0,1},{481,0,1},{482,0,1},{483,0,1},{484,0,1},{485,0,1},{486,0,298},{487,0,1},{488,0,1},
{489,0,1},{490,0,1},{491,0,1},{492,0,1},{493,0,1},{494,0,1},{495,0,1},{496,0,6},{497,0,14},{498,0,11},{499,0,215},{500,0,1},
{501,0,1},{502,0,1},{503,0,1},{504,0,1},{505,0,1},{506,0,1},{507,0,1},{508,0,1},{509,0,1},{510,0,1},{511,0,1},{512,0,1},
{513,0,1},{514,0,1},{515,0,1},{516,0,1},{517,0,1},{518,0,1},{519,0,1},{520,0,1},{521,0,1},{522,0,1},{523,0,1},{524,0,1},
{525,0,1},{526,0,1},{527,3,1},{528,0,1},{529,0,1},{530,3,1},{531,13,52},{532,3,1},{533,0,1},{534,0,1},{535,33,10},{536,5,10},
{537,20,1},{538,20,11},{539,24,1},{540,24,1},{541,24,1},{542,24,1},{543,24,1},{544,24,1},{545,24,91},{546,24,1},{547,20,1},{548,20,2},
{549,20,1},{550,20,32},{551,20,1},{552,20,176},{553,20,61},{554,20,1},{555,20,101},{556,20,12},{557,20,1},{558,20,1},{559,20,1},{560,20,1},
{561,20,1},{562,20,46},{563,0,1},{564,0,1},{565,31,5},{566,0,1},{567,31,10},{568,31,18},{569,31,41},{570,31,38},{571,0,1},{572,0,1},
{573,0,1},{574,0,1},{575,0,1},{576,31,46},{577,0,1},{578,8,5},{579,6,1},{580,8,20},{581,31,1},{582,31,41},{583,31,23},{584,31,1},
{585,31,3},{586,31,1},{587,31,106},{588,31,27},{589,31,18},{590,31,11},{591,31,1},{592,31,58},{593,31,65},{594,20,10},{595,20,1},{596,20,44},
{597,20,25},{598,9,90},{599,9,70},{600,9,1},{601,20,68},{602,9,34},{603,9,27},{604,9,128},{605,9,1},{606,9,30},{607,9,43},{608,9,141},
{609,9,49},{610,9,1},{611,9,29},{612,19,1},{613,19,1},{614,19,2},{615,9,71},{616,9,1},{617,9,1},{618,9,1},{620,9,43},{621,9,52},
{622,2,51},{623,7,26},{624,3,1},{625,3,1},{626,3,1},{627,3,1},{628,3,1},{629,3,1},{630,3,1},{631,3,1},{632,3,201},{633,3,101},
{634,3,1},{635,3,1},{636,3,1},{637,3,1},{638,3,1},{639,3,1},{640,3,1},{641,3,1},{643,3,1},{644,3,1},{645,3,1},{646,3,1},
{647,3,400},{648,3,1},{649,3,1},{650,3,1},{651,3,1},{652,3,1},{653,3,1},{654,3,1},{655,3,1},{656,3,1},{657,3,1},{658,3,1},
{659,3,1},{660,3,1},{661,3,1},{662,3,1},{663,3,1},{664,3,1},{665,3,1},{667,3,1},{668,3,1},{669,3,1},{670,3,1},{671,3,1},
{672,3,1},{673,3,1},{674,31,7},{675,31,49},{676,31,66},{677,31,37},{678,31,88},{679,3,1},{680,3,1},{681,3,1},{682,3,1},{683,3,1},
{684,3,1},{685,3,240},{686,3,1},{687,3,1},{688,3,1},{689,3,1},{690,2,1},{691,8,1},{692,8,55},{693,36,43},{694,36,10},{695,36,8},
{696,36,4},{697,36,8},{698,8,70},{699,8,105},{700,8,1},{701,8,1},{702,36,11},{703,36,1},{704,8,5},{705,8,56},{706,8,1},{707,8,1},
{708,8,1},{709,8,1},{710,8,1},{711,8,1},{712,8,1},{713,8,1},{714,8,1},{715,8,1},{716,8,1},{717,8,55},{718,8,95},{719,8,1},
{720,36,11},{721,8,1},{722,8,1},{723,8,1},{724,8,1},{725,8,5},{726,8,53},{727,36,16},{728,2,62},{729,6,1},{730,6,75},{731,6,1},
{732,2,1},{733,1,1},{734,2,1},{735,6,1},{736,6,1},{737,7,1},{739,2,1},{740,2,1},{741,1,1},{742,2,1},{743,36,3},{744,36,1},
{745,1,1},{746,6,1},{747,6,101},{748,6,1},{749,6,1},{750,6,1},{751,36,5},{752,6,1},{753,6,1},{754,6,1},{755,19,9},{756,19,9},
{757,19,1},{760,31,12},{774,26,1},{775,26,1},{776,26,14},{777,26,488},{778,26,11},{780,13,1},{781,13,1},{784,13,1},{785,13,48},{786,3,1},
{787,9,15},{788,9,23},{789,6,1},{790,6,1},{791,6,1},{795,7,26},{796,16,1},{797,16,1},{798,16,1},{799,16,1},{800,16,1},{801,16,1},
{802,16,1},{803,16,1},{804,16,1},{805,16,1},{806,16,1},{807,16,1},{808,16,1},{809,16,1},{810,16,1},{811,16,1},{812,16,1},{813,16,1},
{814,16,1},{815,16,1},{816,16,1},{817,16,1},{818,16,15},{819,16,20},{820,16,1},{821,16,1},{822,16,1},{823,16,1},{824,16,1},{825,16,27},
{831,2,300},{834,7,1},{835,7,1},{836,7,1},{841,7,1},{847,7,1},{848,8,27},{849,7,299},{851,16,41},{852,16,1},{853,16,1},{854,16,1},
{855,16,1},{856,16,1},{857,16,1},{858,16,1},{859,16,1},{860,16,1},{861,16,1},{862,16,1},{863,16,1},{864,16,1},{865,16,1},{866,16,1},
{867,16,23},{868,16,20},{869,16,12},{870,6,1},{874,1,4},{875,7,261},{876,7,201},{877,24,1},{878,24,1},{879,1,1},{882,24,191},{884,6,1},
{885,6,1},{886,8,19},{887,8,1},{888,8,8},{889,8,1},{890,16,1},{891,16,1},{892,16,1},{893,16,9},{895,16,1},{896,16,5},{897,16,11},
{898,16,4},{899,6,1},{900,6,1},{901,6,1},{902,6,1},{903,11,135},{904,2,51},{905,10,676},{906,2,190},{907,10,1},{908,11,1},{909,11,301},
{910,11,464},{911,11,1},{924,6,1},{925,6,1},{926,2,71},{927,1,1},{928,1,77},{929,34,55},{930,1,26},{931,2,101},{932,2,31},{933,2,51},
{934,2,1},{935,1,102},{936,34,27},{937,6,1},{938,6,1},{939,6,1},{941,34,14},{943,34,12},{944,34,1},{945,1,26},{946,34,28},{947,34,18},
{948,34,23},{949,6,1},{950,34,10},{951,34,14},{952,34,1},{953,34,1},{954,34,47},{955,34,26},{956,34,20},{957,33,33},{958,33,1},{959,33,1},
{960,33,34},{961,6,1},{962,33,1},{963,33,7},{964,33,1},{965,33,4},{991,2,601},{992,2,1},{993,2,1},{994,2,1},{995,2,1},{996,2,1},
{997,2,1},{998,2,37},{999,2,1},{1000,2,139},{1001,2,10},{1002,1,27},{1003,33,1},{1004,33,1},{1005,33,10},{1006,19,1},{1007,19,1},{1008,19,1},
{1009,19,67},{1010,19,7},{1011,19,1},{1012,19,1},{1013,19,69},{1014,19,89},{1015,19,1},{1016,19,1},{1017,19,63},{1018,19,1},{1019,19,1},{1020,19,1},
{1021,19,1},{1022,19,1},{1023,19,53},{1024,19,1},{1025,19,1},{1026,19,1},{1027,19,1},{1028,19,1},{1029,19,1},{1030,19,1},{1031,19,1},{1033,7,1},
{1039,29,11},{1040,29,1},{1041,29,1},{1042,29,1},{1043,29,18},{1044,29,1},{1045,29,1},{1046,29,1},{1047,29,1},{1048,29,1},{1049,29,1},{1050,29,31},
{1051,7,1},{1052,29,2},{1053,29,6},{1054,29,1},{1055,29,1},{1056,29,1},{1057,29,1},{1058,29,1},{1059,29,1},{1060,29,1},{1061,29,1},{1062,29,1},
{1063,29,1},{1064,29,1},{1065,29,1},{1066,29,1},{1067,29,1},{1068,29,1},{1069,29,1},{1070,29,1},{1071,29,19},{1072,29,20},{1073,8,20},{1074,8,15},
{1075,8,20},{1076,8,20},{1077,8,20},{1078,29,3},{1079,29,4},{1080,29,12},{1081,29,1},{1082,29,27},{1083,29,7},{1084,29,27},{1085,29,4},{1086,29,14},
{1087,29,8},{1088,29,1},{1089,29,26},{1090,29,28},{1091,8,20},{1095,8,20},{1096,8,23},{1117,14,1},{1137,23,11},{1138,23,1},{1139,23,21},{1140,23,7},
{1141,23,9},{1142,23,4},{1144,9,45},{1145,8,17},{1146,2,71},{1147,9,1},{1148,9,85},{1149,9,83},{1150,9,1},{1151,9,38},{1152,9,1},{1153,20,1},
{1154,9,81},{1155,9,18},{1156,24,1},{1157,24,1},{1158,24,51},{1159,24,1},{1160,24,1},{1165,30,11},{1166,30,29},{1167,30,10},{1168,30,20},{1171,30,1},
{1172,30,1},{1173,30,101},{1174,30,1},{1175,30,1},{1176,30,1},{1178,30,1},{1179,30,11},{1180,30,11},{1181,30,21},{1182,30,11},{1183,30,244},{1184,24,1},
{1185,30,11},{1186,30,10},{1187,8,4},{1188,30,1},{1189,30,1},{1190,30,16},{1191,30,10},{1192,38,4},{1193,38,1},{1194,38,1},{1195,38,1},{1196,38,15},
{1197,38,1},{1198,6,1},{1199,38,52},{1200,38,18},{1201,38,35},{1202,6,1},{1203,38,63},{1204,6,276},{1205,6,1},{1206,6,101},{1207,6,1},{1208,6,1},
{1209,6,175},{1210,6,1},{1211,6,1},{1212,6,1},{1213,36,14},{1214,6,1},{1215,36,5},{1216,6,1},{1217,36,5},{1218,6,1},{1219,6,1},{1220,6,1},
{1221,6,1},{1222,6,1},{1223,6,1},{1224,6,1},{1225,6,1},{1226,6,1},{1227,36,6},{1228,6,1},{1229,6,1},{1230,6,1},{1231,6,1},{1232,6,1},
{1233,6,1},{1234,6,1},{1235,6,1},{1236,6,1},{1237,6,75},{1238,36,3},{1239,6,1},{1240,6,101},{1241,6,1},{1242,6,1},{1243,6,1},{1244,6,1},
{1245,6,1},{1246,36,5},{1247,36,4},{1248,6,1},{1249,6,1},{1250,6,1},{1251,6,1},{1252,6,1},{1253,6,1},{1254,6,1},{1255,6,1},{1256,36,1},
{1257,6,1},{1258,6,1},{1259,6,1},{1260,6,1},{1261,6,1},{1262,36,1},{1263,7,201},{1264,36,38},{1265,7,1},{1266,1,51},{1500,13,1},{1501,13,1},
{1502,13,1},{1503,13,501},{1504,13,1},{1505,13,84},{1506,3,1},{1507,3,1},{1508,3,1},{1509,3,1},{1510,31,10},{1511,6,1},{1513,16,82},{1514,8,23},
{1515,13,388},{1518,6,1},{1519,6,1},
},
farms={[2]=1,[4]=1,[15]=1,[24]=1,[25]=1,[26]=1,[27]=1,[28]=1,[32]=1,[34]=1,[35]=1,[36]=1,[39]=1,[63]=1,[64]=1,[68]=1,[78]=1,[79]=1,[190]=1,[204]=1,[205]=1,[239]=1,[240]=1,[243]=1,[244]=1,[252]=1,[492]=1,[553]=1,[555]=1,[633]=1,[639]=1,[776]=1,[778]=1,[784]=1,[785]=1,[836]=2,[908]=1,[911]=1,[992]=1,[1001]=1,[1014]=1,[1172]=1,[1181]=1},
net={[24]=2077,[910]=648},
}

end)()
  local bySlot={}
  for pid,gp in pairs(game.Game.Players) do
   local sl=R.safeGet(gp,"Slot");if sl~=nil then bySlot[sl]=pid end
  end
  for _,e in ipairs(carry.armies or {}) do
   local t=terr[e[1]];local pid=bySlot[e[2]]
   if t and pid then
    t.OwnerPlayerID=pid
    t.NumArmies=WL.Armies.Create(e[3],{})
    armies[e[1]]=e[3]
   end
  end
 end
 for id,t in pairs(terr) do
  local pid=t.OwnerPlayerID
  d.owners[id]=pid
  if game.Game.PlayingPlayers[pid] then
   if not holdings[pid] then holdings[pid]={ids={},troops=0} end
   local h=holdings[pid]; h.ids[#h.ids+1]=id; h.troops=h.troops+t.NumArmies.NumArmies
   if t.NumArmies.NumArmies<1 then t.NumArmies=WL.Armies.Create(1,t.NumArmies.SpecialUnits); h.troops=h.troops+1;armies[id]=1 end
   if c.EnableFood and farms[id] then
    h.spec=true -- v0.51: a nation with any FarmSpec entry gets exactly its listed farms
    if farms[id]>0 then d.farms[id]=farms[id] end
   end
   if c.EnableForts and forts[id] and forts[id]>0 then
    d.forts[id]={level=forts[id],hp=R.fortStrength(forts[id],c),built=-(forts[id]-1)*c.FortInterval}
    d.lastFort[pid]=0
   end
  end
 end
 local clearNames={}
 for item in tostring(c.ClearProvinces or ""):gmatch("[^,;]+") do clearNames[R.normName(item)]=true end
 local clear={}
 for id,_ in pairs(terr) do if clearNames[R.normName(game.Map.Territories[id].Name)] then clear[id]=true end end
 for pid,h in pairs(holdings) do
  d.reserves[pid]=0
  table.sort(h.ids,function(a,b)
   local ga,gb=grades[a] or c.DefaultFertility,grades[b] or c.DefaultFertility
   if ga~=gb then return ga>gb end
   local aa,ab=armies[a] or 0,armies[b] or 0
   if aa~=ab then return aa>ab end
   return a<b
  end)
  local gp=game.Game.Players[pid]
  local tribal=gp and R.isTribal(R.safeGet(gp,"Slot"),c)
  if tribal then d.lastFort[pid]=d.lastFort[pid] or 0 end
  if c.EnableForts and c.StartForts and d.lastFort[pid]==nil and not tribal then
   local best
   for _,id in ipairs(h.ids) do
    if forts[id]==nil and (not best or ((armies[id] or 0)>(armies[best] or 0) or ((armies[id] or 0)==(armies[best] or 0) and id<best))) then best=id end
   end
   -- v0.73: the capital (CapitalNames) gets the fort; else largest army.
   local caps={}
   for item in tostring(c.CapitalNames or ""):gmatch("[^,;]+") do caps[R.normName(item)]=true end
   for _,id in ipairs(h.ids) do
    if caps[R.normName(game.Map.Territories[id].Name)] and forts[id]==nil then best=id;break end
   end
   if best then d.forts[best]={level=1,hp=c.FortIncrement,built=0};d.lastFort[pid]=0 end
   h.cap=best
  end
  -- Additional historical starting forts by province name. Explicit level 0 in FortSpec suppresses them.
  if c.EnableForts and c.StartForts and not tribal then
   local extra={}
   for item in tostring(c.ExtraFortNames or ""):gmatch("[^,;]+") do extra[R.normName(item)]=true end
   for _,id in ipairs(h.ids) do
    if extra[R.normName(game.Map.Territories[id].Name)] and d.forts[id]==nil and forts[id]~=0 then d.forts[id]={level=1,hp=c.FortIncrement,built=0} end
   end
  end
  -- v0.73: every nation starts with a food surplus of SurplusMin-SurplusMax
  -- over its army. FarmSpec farms (personal base levels) are kept; extra
  -- farms go on the most fertile provinces with no fort and no farm.
  -- v0.73: chapter-one farms carry over onto the province, unless it holds a
  -- fort, is a cleared province, or already has a set farm; then the farm
  -- moves to the best free neighbour of the same nation (two farms merge
  -- only if the result is level 2 or lower).
  if c.EnableFood and carry and carry.farms then
   local mine={};for _,id in ipairs(h.ids) do mine[id]=true end
   local cf={};for id,l in pairs(carry.farms) do if mine[id] then cf[#cf+1]=id end end
   table.sort(cf)
   for _,id in ipairs(cf) do
    local lvl=carry.farms[id]
    if not d.forts[id] and not clear[id] and not d.farms[id] then d.farms[id]=lvl
    else
     local best,bestScore,merge=nil,nil,false
     local function try(nid,near)
      local nt=terr[nid]
      if not (nt and nt.OwnerPlayerID==pid and not d.forts[nid] and not clear[nid]) then return end
      local g=grades[nid] or c.DefaultFertility
      if g<=1 then return end
      local have=d.farms[nid] or 0
      if have>0 and have+lvl>2 then return end
      local inner=10
      for xid,_ in R.byId(game.Map.Territories[nid].ConnectedTo or {}) do
       local xt=terr[xid];if xt and xt.OwnerPlayerID~=pid then inner=0;break end
      end
      local score=g*100+inner+(near and 1000 or 0)-(have>0 and 500 or 0)
      if not bestScore or score>bestScore or (score==bestScore and nid<best) then best,bestScore,merge=nid,score,have>0 end
     end
     for nid,_ in R.byId(game.Map.Territories[id].ConnectedTo or {}) do try(nid,true) end
     if not best then for _,nid in ipairs(h.ids) do if nid~=id then try(nid,false) end end end
     if best then d.farms[best]=(merge and (d.farms[best]+lvl)) or lvl end
    end
   end
  end
  local netT=nil
  if carry and carry.net then
   for aid,n in pairs(carry.net) do if terr[aid] and terr[aid].OwnerPlayerID==pid then netT=n end end
  end
  if c.EnableFood then
   local prod=0
   for _,id in ipairs(h.ids) do prod=prod+R.farmYield(d.farms[id] or 0,grades[id] or c.DefaultFertility) end
   if c.StartFarms and not h.spec then
    -- v0.73: surplus band by size: major powers (army >= MajorTroops)
    -- 400-450, smaller nations 300-400, tiny nations (army < TinyTroops) 250-300.
    local bmin,bmax=c.SurplusMin or 300,c.SurplusMax or 400
    if h.troops>=(c.MajorTroops or 1000) then bmin,bmax=c.MajorSurplusMin or 400,c.MajorSurplusMax or 450
    elseif h.troops<(c.TinyTroops or 200) then bmin,bmax=c.TinySurplusMin or 250,c.TinySurplusMax or 300 end
    -- v0.73: carried nations aim for their chapter-one food net (never below
    -- the normal band for their size).
    if netT then local n=math.max(netT,bmin);bmin,bmax=n-50,n+50 end
    local lo,hi=h.troops+bmin,h.troops+bmax
    local mid=math.floor((lo+hi)/2)
    local usable={}
    for _,id in ipairs(h.ids) do
     if farms[id]==nil and (grades[id] or c.DefaultFertility)>1 and not d.farms[id] and not d.forts[id] and not clear[id] then usable[#usable+1]=id end
    end
    -- v0.73: farms go in the homeland first (within HomeRadius map units of
    -- the capital), then by fertility, then nearest the capital. So Britain
    -- farms England before Hannover, the Dutch farm Holland before Java.
    local ref=h.cap
    if not ref then for _,id in ipairs(h.ids) do if not ref or (armies[id] or 0)>(armies[ref] or 0) then ref=id end end end
    local rt=ref and game.Map.Territories[ref]
    local function dist(id)
     if not rt then return 0 end
     local t=game.Map.Territories[id]
     local dx=(R.safeGet(t,"MiddlePointX") or 0)-(R.safeGet(rt,"MiddlePointX") or 0)
     local dy=(R.safeGet(t,"MiddlePointY") or 0)-(R.safeGet(rt,"MiddlePointY") or 0)
     return math.sqrt(dx*dx+dy*dy)
    end
    local D2,home,border={},{},{}
    for _,id in ipairs(usable) do
     D2[id]=dist(id);home[id]=D2[id]<=(c.HomeRadius or 300)
     -- v0.73: a border province touches land held by anyone else.
     border[id]=false
     local mt=game.Map.Territories[id]
     for nid,_ in R.byId(mt.ConnectedTo or {}) do
      local nt=terr[nid]
      if nt and nt.OwnerPlayerID~=pid then border[id]=true;break end
     end
    end
    -- v0.73: homeland first, then the most fertile land, then interior
    -- (non-border) provinces, then nearest the capital.
    table.sort(usable,function(a,b)
     if home[a]~=home[b] then return home[a] end
     local ga,gb=grades[a] or c.DefaultFertility,grades[b] or c.DefaultFertility
     if ga~=gb then return ga>gb end
     if border[a]~=border[b] then return not border[a] end
     if D2[a]~=D2[b] then return D2[a]<D2[b] end
     return a<b
    end)
    -- v0.73: farms only go on the best grade of land available (in the
    -- homeland when it has any). Poorer land is used only if the best land
    -- cannot reach the band even at high levels. Within the band: closest to
    -- the middle, fewest farms, fewest border farms. Overshooting the band a
    -- little is preferred to farming poor land.
    local cand={}
    local function fill(minGrade)
     cand={}
     for _,id in ipairs(usable) do
      if #cand>=5 then break end
      if (grades[id] or c.DefaultFertility)>=minGrade then cand[#cand+1]=id end
     end
    end
    local topGrade=#usable>0 and (grades[usable[1]] or c.DefaultFertility) or 0
    -- v0.73: main farms on the best land; a small top-up farm may go on the
    -- next-best land (never below average) when that lands the band instead
    -- of overshooting it.
    -- v0.73: all usable land is a candidate (homeland first, best grade
    -- first); the score below keeps farms on the best homeland land unless
    -- that would badly overshoot or miss the band.
    fill(2)
    local best,bestScore=nil,nil
    local levels={}
    local maxL=math.min(c.FarmMax,7)
    local function search(k,total,count)
     if k>#cand then
      local score
      local nb=0
      for j=1,#cand do
       if (levels[j] or 0)>0 then
        local g=grades[cand[j]] or c.DefaultFertility
        if border[cand[j]] then nb=nb+25 end
        nb=nb+150*math.max(0,topGrade-g)
        if g<=2 then nb=nb+150 end
        if not home[cand[j]] then nb=nb+250 end
       end
      end
      if total>=lo and total<=hi then score=math.abs(total-mid)+40*count+nb
      elseif total>hi then score=300+2*(total-hi)+40*count+nb
      else score=100000+(lo-total) end
      if not bestScore or score<bestScore then
       bestScore=score;best={}
       for j=1,#cand do best[j]=levels[j] end
      end
      return
     end
     local g=grades[cand[k]] or c.DefaultFertility
     for L=0,maxL do
      levels[k]=L
      local y=R.farmYield(L,g)
      if total+y>hi+2000 then break end
      search(k+1,total+y,count+(L>0 and (1+k/8) or 0))
     end
     levels[k]=0
    end
    if prod<lo and #cand>0 then
     search(1,prod,0)
     -- v0.73: best land alone can't reach the band: allow the next grade down.
     local g2=topGrade-1
     while bestScore and bestScore>=100000 and g2>=2 do
      fill(g2);best,bestScore=nil,nil;search(1,prod,0);g2=g2-1
     end
     for j=1,#cand do
      local L=best[j] or 0
      if L>0 then d.farms[cand[j]]=L;prod=prod+R.farmYield(L,grades[cand[j]] or c.DefaultFertility) end
     end
     -- still short (few or poor provinces): keep adding farms in order
     local i=#cand+1
     while prod<lo-100 and i<=#usable do
      local id=usable[i];local g=grades[id] or c.DefaultFertility
      local level=1
      for L=1,c.FarmMax do level=L;if prod+R.farmYield(L,g)>=lo then break end end
      d.farms[id]=level;prod=prod+R.farmYield(level,g);i=i+1
     end
    end
   end
   d.stats[pid]={production=prod,consumption=h.troops,losses=0}
  end
 end
 -- v0.73: a province holds a farm or a fort, not both. A starting farm on a
 -- fort province moves to the best neighbouring province of the same nation
 -- that has no fort (merging with a farm already there, keeping the higher
 -- level). With no such neighbour it stays.
 if c.FarmFortLock and c.EnableFood and c.EnableForts then
  local ids={};for id,_ in pairs(d.forts) do ids[#ids+1]=id end
  for id,_ in pairs(clear) do if not d.forts[id] then ids[#ids+1]=id end end
  table.sort(ids)
  for _,id in ipairs(ids) do
   local lvl=d.farms[id]
   if lvl and lvl>0 then
    local owner=terr[id] and terr[id].OwnerPlayerID
    local best,bestScore=nil,nil
    local mt=game.Map.Territories[id]
    for nid,_ in R.byId(mt.ConnectedTo or {}) do
     local nt=terr[nid]
     if nt and nt.OwnerPlayerID==owner and not d.forts[nid] and not clear[nid] then
      local g=d.grades[nid] or c.DefaultFertility
      if g>1 then
       local inner=10
       for xid,_ in R.byId(game.Map.Territories[nid].ConnectedTo or {}) do
        local xt=terr[xid]
        if xt and xt.OwnerPlayerID~=owner then inner=0;break end
       end
       local score=g*100+inner-(d.farms[nid] or 0)
       if not bestScore or score>bestScore or (score==bestScore and nid<best) then best,bestScore=nid,score end
      end
     end
    end
    if best then d.farms[best]=math.max(d.farms[best] or 0,lvl);d.farms[id]=nil end
   end
  end
  for pid,h in pairs(holdings) do
   if d.stats[pid] then
    local prod=0
    for _,id in ipairs(h.ids) do prod=prod+R.farmYield(d.farms[id] or 0,grades[id] or c.DefaultFertility) end
    d.stats[pid].production=prod
   end
  end
 end
 -- v0.29: forts use our own square fort image (custom structure); farms
 -- have no map icon.
 if c.EnableForts and c.StructureIcons then
  local k=WL.StructureType.Custom(c.FortImage or "Fort")
  for id,_ in pairs(d.forts) do local t=terr[id];if t then structure(t,k) end end
 end
 -- v0.73: starting farms get the farm structure icon.
 if c.EnableFood and c.FarmIcons and c.StructureIcons then
  local fk=WL.StructureType.Custom(c.FarmImage or "Farm")
  for id,lvl in pairs(d.farms) do local t=terr[id];if t and lvl>0 then structure(t,fk) end end
 end
 d.diag=R.badKey
 Mod.PrivateGameData=d
 -- Public information only (no army/reserve intelligence leaks through light fog).
 local marks={}
 for id,l in pairs(d.farms) do if l>0 then marks[id]={f=1} end end
 for id,_ in pairs(d.forts) do marks[id]=marks[id] or {};marks[id].t=1 end
 local public={grades=d.grades,marks=marks}
 Mod.PublicGameData=public
 local p={}
 for pid,_ in pairs(holdings) do
  local fs,ft={},{}
  for _,id in ipairs(holdings[pid].ids) do fs[id]=d.farms[id];ft[id]=d.forts[id] end
  p[pid]={reserve=0,stats=d.stats[pid],farms=fs,forts=ft,lastFort=d.lastFort[pid]}
 end
 -- v0.73: single-player setup report (every nation's forts, farms, surplus).
 if R.safeGet(game.Settings,"SinglePlayer") then
  local lines={}
  local pids={};for pid,_ in pairs(holdings) do pids[#pids+1]=pid end
  local function slotOf(pid) local gp=game.Game.Players[pid];return tostring(gp and R.safeGet(gp,"Slot") or pid) end
  table.sort(pids,function(a,b) return a<b end)
  for _,pid in ipairs(pids) do
   local h=holdings[pid];local st=d.stats[pid] or {production=0,consumption=h.troops}
   local ft,fm={},{}
   for _,id in ipairs(h.ids) do
    local nm=game.Map.Territories[id].Name
    if d.forts[id] then ft[#ft+1]=nm.." L"..d.forts[id].level end
    if (d.farms[id] or 0)>0 then fm[#fm+1]=nm.." L"..d.farms[id].." (fert "..(grades[id] or c.DefaultFertility)..")" end
   end
   local sk={};for _,id in ipairs(h.ids) do if (armies[id] or 0)>1 then sk[#sk+1]=id..":"..armies[id] end end
   lines[#lines+1]="SLOT "..slotOf(pid).." | provinces "..#h.ids.." | fighting "..(h.troops-#h.ids).." | troops "..h.troops.." | food "..st.production.." | surplus "..(st.production-h.troops).." | forts: "..table.concat(ft,", ").." | farms: "..table.concat(fm,", ").." | stacks: "..table.concat(sk,",")
  end
  local rep=table.concat(lines,"\n")
  for pid,_ in pairs(p) do p[pid].report=rep end
 end
 Mod.PlayerGameData=p
end
