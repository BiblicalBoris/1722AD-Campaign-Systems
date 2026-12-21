-- Generated from source/ by build_mod.py; edit source instead.
local R=(function()
-- 1722 AD campaign rules. MIT license. Pure Lua; no War.app objects.
local R = {}
R.defaults = {
  ReserveCap=15000, FarmMax=20, StartingFarmLevel=3, StartingFoodSurplus=300, IncomePercent=80, FortCost=250, FortInterval=30,
  FortIncrement=50, FortMax=5, OccupationTurns=3, Garrison=10,
  ArtilleryCost=2000, ArtilleryPercent=15, EliteCost=3, ElitePower=2,
  DefaultFertility=3, AllowProvisionalFertility=false, ShowSetupTools=false, StartFarms=true, StartForts=true, AIManageFarms=true,
  EnableFood=true, EnableOccupation=true, EnableForts=true, EnableArtillery=true, EnableFoodGifts=true, EnableGoldGifts=true, GiftPercent=30, ShipDelay=2, EnableProvinceGifts=true, GiftAllyTurns=20, ProvGiftCooldown=5, ProvGiftDelay=3, PortSpec="", NotPortSpec="", ExtraFortNames="Kiev, New York City, Quebec City, Buenos Aires, Rio de Janeiro, Belgium, Cairo", TribalSlots="AH,AI,AK,AM,Q,X,AD",
  EnableElite=false, EnableDiplomacy=true, AIAutoDeclare=false, FertilitySpec="", FarmSpec="", FortSpec="",
  EnableSeasons=true, StartMonth=3, StartYear=1722, WinterPercent=0, TropicalWinterPercent=20, SouthernSeasons=true,
  TropicNorthY=843, TropicSouthY=1550,
  BigEconomyIncome=130, MediumEconomyIncome=60, SmallFoodSurplus=50,
  UseFortTactics=false, StartFortTactics=false, FortImage="Fort"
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
function R.artilleryCard(settings,c)
 local cards=R.safeGet(settings,"Cards")
 local saved=tonumber(c.CardID)
 if not cards then return saved end
 local match=nil
 for id,card in pairs(cards) do
  local name=R.safeGet(card,"Name")
  local mod=R.safeGet(card,"ModID")
  local pieces=R.safeGet(card,"NumPieces")
  local custom=card.proxyType=="CardGameCustom" or name=="Field Artillery"
  -- Some web-client card proxies omit inherited properties from readableKeys.
  -- The unique custom card belongs to this mod, or matches a saved ID and
  -- exact name. Never mistake a vanilla or other mod's card for artillery.
  if custom and (pieces==nil or pieces==1) and
     ((mod==1261 and (name==nil or name=="Field Artillery")) or
      (id==saved and name=="Field Artillery" and (mod==nil or mod==1261))) then
   if match~=nil and match~=id then return nil end
   match=id
  end
 end
 return match
end
function R.garrison(turn,captured,c)
 return R.occupied(turn,captured,c) and c.Garrison or 1
end
function R.resumeTurn(captured,c)
 -- engine counts from zero, displayed game turn counts from one.
 return captured+c.OccupationTurns+1
end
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
function R.canBuildFort(turn,last,c) return last==nil or turn-last>=c.FortInterval end
function R.occupied(turn,captureTurn,c)
  -- Capture on resolved turn T: T+1, T+2, T+3 are occupied.
  return c.EnableOccupation and captureTurn~=nil and turn<=captureTurn+c.OccupationTurns
end
function R.artilleryDamage(armies,c)
  return math.min(math.max(0,armies-1),math.floor(armies*c.ArtilleryPercent/100))
end
function R.pair(a,b)
  if a>b then a,b=b,a end
  return tostring(a)..":"..tostring(b)
end
function R.isWar(wars,a,b,turn)
  local v=wars[R.pair(a,b)]
  return v~=nil and v<=turn
end
function R.transfer(reserves,from,to,amount,cap)
  if from==to or not R.int(amount,1,cap) then return false,"Invalid gift" end
  if (reserves[from] or 0)<amount then return false,"Insufficient food reserves" end
  if (reserves[to] or 0)+amount>cap then return false,"Recipient has insufficient reserve capacity" end
  reserves[from]=reserves[from]-amount
  reserves[to]=(reserves[to] or 0)+amount
  return true
end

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
-- v0.30: gift limit. A nation may send at most GiftPercent of its own income
-- per turn: gold against its gold income, food against its monthly food output.
function R.giftLimit(income,c)
  return math.max(0,math.floor((income or 0)*(c.GiftPercent or 30)/100))
end
function R.giftAllowed(sent,turn,kind,amount,limit)
  local used=(sent and sent.t==turn and sent[kind]) or 0
  if used+amount>limit then return false,math.max(0,limit-used) end
  return true,limit-used-amount
end
-- v0.30: alliance age. Alliances store the turn they began (older saves: true = 0).
function R.allianceAge(alliances,a,b,turn)
  local v=alliances and alliances[R.pair(a,b)]
  if not v then return nil end
  local start=type(v)=="number" and v or 0
  return turn-start
end
-- v0.30: coastal ("port") provinces. Default list by map territory name
-- (lower-case, letters only), plus host-editable PortSpec / NotPortSpec
-- (comma-separated names or IDs).
R.ports=R.ports or {}
local function normName(n) return (tostring(n or ""):lower():gsub("[^%a%d]","")) end
R.normName=normName
local function listSet(spec)
  local set={}
  for item in tostring(spec or ""):gmatch("[^,;]+") do
    local k=normName(item); if k~="" then set[k]=true end
  end
  return set
end
function R.isPort(id,name,c)
  local key=normName(name);local sid=tostring(id)
  local no=listSet(c.NotPortSpec)
  if no[key] or no[sid] then return false end
  local yes=listSet(c.PortSpec)
  if yes[key] or yes[sid] then return true end
  if R.ports[key] then return true end
  return not R.inland[key]
end
-- v0.30: provinces with no sea coast (landlocked lakes incl. Caspian, Great Lakes, Lake Victoria do not count).
R.inland={["aba"]=true,["abakaliki"]=true,["abch"]=true,["abuja"]=true,["adama"]=true,["adamawa"]=true,["addamir"]=true,["addisababa"]=true,["adrar"]=true,["afder"]=true,["agadez"]=true,["agra"]=true,["aguascalientes"]=true,["aizawl"]=true,["akobo"]=true,["aktau"]=true,["aktobe"]=true,["albacete"]=true,["albany"]=true,["aleppo"]=true,["alfashir"]=true,["alfulah"]=true,["aljawf"]=true,["almaty"]=true,["altai"]=true,["altairepublic"]=true,["altay"]=true,["alubayyid"]=true,["amman"]=true,["amtiman"]=true,["amur"]=true,["ankara"]=true,["annai"]=true,["arar"]=true,["arizona"]=true,["arkansas"]=true,["armenia"]=true,["arras"]=true,["ashgabat"]=true,["assaba"]=true,["astana"]=true,["asuncion"]=true,["asyut"]=true,["atar"]=true,["ati"]=true,["atlanta"]=true,["atyrau"]=true,["austin"]=true,["azerbaijan"]=true,["baghdad"]=true,["bagui"]=true,["bahianegra"]=true,["bahirdar"]=true,["baise"]=true,["balkanabat"]=true,["bambari"]=true,["bandandu"]=true,["bangui"]=true,["barcelos"]=true,["barda"]=true,["bardere"]=true,["bashkortosan"]=true,["bayingol"]=true,["baykonur"]=true,["bchar"]=true,["bedourie"]=true,["belgrade"]=true,["belohorizonte"]=true,["bengalore"]=true,["beonde"]=true,["berlin"]=true,["bertoua"]=true,["bhutan"]=true,["biltine"]=true,["birao"]=true,["bishkek"]=true,["bloemfontein"]=true,["boavista"]=true,["bogot"]=true,["bondoukou"]=true,["borno"]=true,["bossangoa"]=true,["brak"]=true,["brasilia"]=true,["brazzaville"]=true,["brest"]=true,["bria"]=true,["bryansk"]=true,["bucaramanga"]=true,["budapest"]=true,["bukavu"]=true,["bulawayo"]=true,["buraidah"]=true,["burundi"]=true,["buryatia"]=true,["cajamarca"]=true,["calgary"]=true,["campogrande"]=true,["canberra"]=true,["carauari"]=true,["carnot"]=true,["catamarca"]=true,["changchun"]=true,["changsha"]=true,["charyan"]=true,["chelyabinsk"]=true,["chengdu"]=true,["chenzhou"]=true,["chiangmai"]=true,["chicago"]=true,["chipata"]=true,["choibalsan"]=true,["choma"]=true,["chongqing"]=true,["cincinnati"]=true,["ciudadbolivar"]=true,["ciudadjurez"]=true,["cloncurry"]=true,["cochabanga"]=true,["colorado"]=true,["columbus"]=true,["comodoro"]=true,["cooberpedy"]=true,["crdoba"]=true,["cubette"]=true,["cuiaba"]=true,["cusco"]=true,["czechrepublic"]=true,["dagestan"]=true,["dahingganling"]=true,["dalanzagad"]=true,["dallas"]=true,["damascus"]=true,["damaturu"]=true,["dasoguz"]=true,["datong"]=true,["daugavpils"]=true,["debrecen"]=true,["dehradun"]=true,["denizli"]=true,["deriezzor"]=true,["detroit"]=true,["dhaka"]=true,["dhangadhi"]=true,["diffa"]=true,["dijon"]=true,["dimapur"]=true,["diyarbakir"]=true,["djelfa"]=true,["dodoma"]=true,["dongola"]=true,["dresden"]=true,["dsseldorf"]=true,["dubbo"]=true,["dushanbe"]=true,["edmonton"]=true,["eenhana"]=true,["ejin"]=true,["elbayadh"]=true,["elouad"]=true,["erbil"]=true,["erdenet"]=true,["eromanga"]=true,["errachidia"]=true,["erzurum"]=true,["eskiehir"]=true,["fada"]=true,["fairbanks"]=true,["faranah"]=true,["fayalargeau"]=true,["fez"]=true,["formosa"]=true,["franceville"]=true,["fuyang"]=true,["gaborone"]=true,["ganzhou"]=true,["gao"]=true,["garoua"]=true,["gemena"]=true,["ghanzi"]=true,["ghardaa"]=true,["giza"]=true,["goinia"]=true,["gomel"]=true,["gorgol"]=true,["griffith"]=true,["guiyang"]=true,["gusau"]=true,["guwahati"]=true,["gweru"]=true,["hail"]=true,["haixi"]=true,["harare"]=true,["harbin"]=true,["hawassa"]=true,["hefei"]=true,["herat"]=true,["hinggan"]=true,["hotan"]=true,["hpakan"]=true,["hulunbuir"]=true,["hun"]=true,["hyderabad"]=true,["idaho"]=true,["ifsahan"]=true,["ilebo"]=true,["illizi"]=true,["indiana"]=true,["indore"]=true,["innamincka"]=true,["innsbruck"]=true,["iowa"]=true,["iquitos"]=true,["irkutsk"]=true,["isiro"]=true,["islamabad"]=true,["ivanofrankivsk"]=true,["jaipur"]=true,["jijiga"]=true,["jilin"]=true,["jiuquan"]=true,["johannesburg"]=true,["juba"]=true,["kabul"]=true,["kaduqli"]=true,["kalemie"]=true,["kalmykia"]=true,["kamina"]=true,["kampala"]=true,["kandahar"]=true,["kangye"]=true,["kankan"]=true,["kano"]=true,["kansas"]=true,["karagandy"]=true,["karakol"]=true,["kashgar"]=true,["kathmandu"]=true,["kayes"]=true,["kelowna"]=true,["kemerova"]=true,["kentucky"]=true,["kerman"]=true,["kermanshah"]=true,["khantiamansia"]=true,["kharkiv"]=true,["khartoum"]=true,["khorog"]=true,["khovd"]=true,["khuzdar"]=true,["kidal"]=true,["kiev"]=true,["kigoma"]=true,["kikwit"]=true,["kimberley"]=true,["kindu"]=true,["kirov"]=true,["kisangani"]=true,["kolda"]=true,["kolhapur"]=true,["kolwezi"]=true,["komi"]=true,["konya"]=true,["korhogo"]=true,["kostanay"]=true,["kostroma"]=true,["koulikoro"]=true,["krakow"]=true,["krasnoyarsk"]=true,["krongbattambang"]=true,["krongkacheh"]=true,["kuito"]=true,["kumasi"]=true,["kumul"]=true,["kunduz"]=true,["kunming"]=true,["kuopio"]=true,["kurgan"]=true,["kursk"]=true,["lahkargah"]=true,["lahore"]=true,["laocai"]=true,["lapazbolivia"]=true,["lappland"]=true,["larioja"]=true,["len"]=true,["lesotho"]=true,["lhasa"]=true,["liangshan"]=true,["lichinga"]=true,["lincang"]=true,["lipetsk"]=true,["lira"]=true,["lisala"]=true,["luang"]=true,["lubango"]=true,["lublin"]=true,["lubumbashi"]=true,["lucapa"]=true,["lucknow"]=true,["luena"]=true,["lusaka"]=true,["luxembourg"]=true,["luxor"]=true,["lviv"]=true,["lyon"]=true,["macedonia"]=true,["madrid"]=true,["magdeburg"]=true,["makokou"]=true,["malakal"]=true,["malanje"]=true,["malawi"]=true,["man"]=true,["manaus"]=true,["mandalay"]=true,["mansa"]=true,["mao"]=true,["maraba"]=true,["maradi"]=true,["mariental"]=true,["marquette"]=true,["marsabit"]=true,["mary"]=true,["masvingo"]=true,["maun"]=true,["mayom"]=true,["mazansharif"]=true,["mbandaka"]=true,["mbeya"]=true,["mboki"]=true,["mendoza"]=true,["menogue"]=true,["merida"]=true,["meridavenezuela"]=true,["mexicocity"]=true,["milan"]=true,["minna"]=true,["minnesota"]=true,["minsk"]=true,["missouri"]=true,["moldavia"]=true,["moldova"]=true,["mongu"]=true,["montana"]=true,["monterrey"]=true,["mopti"]=true,["mordovia"]=true,["morqueta"]=true,["moscow"]=true,["moshi"]=true,["mosul"]=true,["multan"]=true,["munich"]=true,["murzuk"]=true,["musoma"]=true,["mweneditu"]=true,["myitkyina"]=true,["nagpur"]=true,["nagqu"]=true,["nairobi"]=true,["najaf"]=true,["najran"]=true,["nalut"]=true,["nanchang"]=true,["nanyang"]=true,["nashik"]=true,["navoiy"]=true,["naypyitaw"]=true,["ndjamena"]=true,["nebraska"]=true,["neuqun"]=true,["nevada"]=true,["newdelhi"]=true,["newmexico"]=true,["ngari"]=true,["ni"]=true,["niamey"]=true,["nizhnynovgorod"]=true,["nma"]=true,["northdakota"]=true,["northerntibet"]=true,["novgorod"]=true,["novosibirsk"]=true,["nuijiang"]=true,["nukus"]=true,["nyala"]=true,["oklahoma"]=true,["omsk"]=true,["omuthiya"]=true,["ondjiva"]=true,["oral"]=true,["orenburg"]=true,["oromia"]=true,["oskemen"]=true,["ottowa"]=true,["packsaddle"]=true,["pacoa"]=true,["palmas"]=true,["panjab"]=true,["paran"]=true,["patna"]=true,["pavlodar"]=true,["perm"]=true,["petropavi"]=true,["philadelphia"]=true,["phitsanulok"]=true,["phnompenh"]=true,["pittsburgh"]=true,["polokwane"]=true,["poltava"]=true,["portovelho"]=true,["posadas"]=true,["pozna"]=true,["pskov"]=true,["pucallpa"]=true,["puno"]=true,["quetta"]=true,["quito"]=true,["rafai"]=true,["raipur"]=true,["ramadi"]=true,["ranchi"]=true,["rasht"]=true,["razavikhorasan"]=true,["rebro"]=true,["regina"]=true,["resistencia"]=true,["riobranco"]=true,["riyadh"]=true,["roanoke"]=true,["rovaniemi"]=true,["rumah"]=true,["rumbek"]=true,["rundu"]=true,["rustenburg"]=true,["ruvuma"]=true,["rwanda"]=true,["ryazan"]=true,["sabha"]=true,["sacramento"]=true,["sakakah"]=true,["salta"]=true,["saltillo"]=true,["salto"]=true,["samara"]=true,["sanaa"]=true,["sangha"]=true,["sanjuan"]=true,["sanluis"]=true,["sanluispotos"]=true,["santacruzdelasierra"]=true,["santafe"]=true,["santarem"]=true,["santarosa"]=true,["santiagodelestero"]=true,["saratov"]=true,["sarh"]=true,["sari"]=true,["satna"]=true,["saurimo"]=true,["savannahkhet"]=true,["seinjoki"]=true,["semera"]=true,["semnan"]=true,["sennar"]=true,["serowe"]=true,["sgou"]=true,["sharga"]=true,["shimla"]=true,["shiyan"]=true,["shykment"]=true,["sikasso"]=true,["sinop"]=true,["slovakia"]=true,["smolensk"]=true,["soei"]=true,["sofia"]=true,["sojosdoriopreto"]=true,["solwezi"]=true,["southdakota"]=true,["southkhorasan"]=true,["spokane"]=true,["springfield"]=true,["srinagar"]=true,["stavropol"]=true,["strasbourg"]=true,["stuttgart"]=true,["sverdlovsk"]=true,["swaziland"]=true,["switzerland"]=true,["tabriz"]=true,["tagant"]=true,["tahoua"]=true,["taiyuan"]=true,["tamale"]=true,["tamanrasset"]=true,["tamatama"]=true,["tampere"]=true,["tarapaca"]=true,["taraz"]=true,["tarija"]=true,["tashkent"]=true,["tatarstan"]=true,["tbessa"]=true,["tehran"]=true,["telfer"]=true,["tennessee"]=true,["teresina"]=true,["tete"]=true,["thunderbay"]=true,["tindouf"]=true,["tiriszemmour"]=true,["tirupati"]=true,["tombouctou"]=true,["tomsk"]=true,["transylvania"]=true,["trinidad"]=true,["tsabong"]=true,["tula"]=true,["turkmenabat"]=true,["tuva"]=true,["tver"]=true,["tyumen"]=true,["uberlndia"]=true,["udaipur"]=true,["uige"]=true,["ulaanbaatar"]=true,["uluru"]=true,["uraniumcity"]=true,["urmia"]=true,["urumqi"]=true,["utah"]=true,["uyuni"]=true,["valladolid"]=true,["van"]=true,["victoriadedurango"]=true,["vienna"]=true,["vietiane"]=true,["vijayapura"]=true,["vilnius"]=true,["vinnytsia"]=true,["vitebsk"]=true,["vitriadaconquista"]=true,["volgograd"]=true,["vologda"]=true,["voronezh"]=true,["wadmadari"]=true,["wallachia"]=true,["warburton"]=true,["warsaw"]=true,["washington"]=true,["wau"]=true,["westvirginia"]=true,["windhoek"]=true,["winnipeg"]=true,["wisconsin"]=true,["wuhai"]=true,["wuhan"]=true,["wuzhou"]=true,["wyoming"]=true,["xian"]=true,["xigaze"]=true,["xilingol"]=true,["yamoussoukro"]=true,["yanzhou"]=true,["yaound"]=true,["yaroslavl"]=true,["yasothon"]=true,["yazd"]=true,["yinchuan"]=true,["yola"]=true,["yopal"]=true,["yuendumu"]=true,["yulin"]=true,["zabaykalsk"]=true,["zagreb"]=true,["zhengzhou"]=true,["zinder"]=true,["zining"]=true}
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
local D,C,T
local farmBuilt,seenOwner,pendingBuilds,pendingForts
local giftedNow={}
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
 for _,key in ipairs({"Farm","FarmFort","Fort"}) do
  local k=WL.StructureType.Custom(key)
  if k~=fortK and (prev[k] or 0)>0 then delta[k]=-prev[k] end
 end
 local want=(C.EnableForts and D.forts[id]) and 1 or 0
 if (prev[fortK] or 0)~=want then delta[fortK]=want-(prev[fortK] or 0) end
 local m=WL.TerritoryModification.Create(id);m.AddStructuresOpt=delta;return m
end
-- Gold income = base + fully owned bonuses + cities. (The engine's Income()
-- call crashed the server hook live in v0.29, so it is not used.)
local function goldIncome(game,p)
 local st=current(game);local total=R.safeGet(game.Settings,"MinimumArmyBonus") or 0
 local over=R.safeGet(game.Settings,"OverriddenBonuses") or {}
 for bid,b in R.byId(game.Map.Bonuses) do
  local all=#b.Territories>0
  for _,id in ipairs(b.Territories) do local t=st.Territories[id];if not t or (giftedNow[id] or t.OwnerPlayerID)~=p then all=false;break end end
  if all then local val=over[bid];if val==nil then val=b.Amount end;total=total+val end
 end
 for id,t in R.byId(st.Territories) do if (giftedNow[id] or t.OwnerPlayerID)==p then total=total+((t.Structures or {})[WL.StructureType.City] or 0) end end
 return total
end
local function foodIncome(p)
 local s=D.stats and D.stats[p];return s and (s.baseProduction or s.production) or 0
end
local function spendGift(p,kind,amount,limit)
 D.sent=D.sent or {}
 local ok,left=R.giftAllowed(D.sent[p],T,kind,amount,limit)
 if not ok then return false,left end
 local s=D.sent[p];if not s or s.t~=T then s={t=T,gold=0,food=0};D.sent[p]=s end
 s[kind]=s[kind]+amount;return true,left
end
local function pname(game,p)
 local x=game.Game.Players[p];if not x then return "Nation "..tostring(p) end
 return x.DisplayName(nil,false)
end
-- Public ledger: every shipment and province gift is announced to everyone.
local function ledger(line)
 D.ledger=D.ledger or {}
 table.insert(D.ledger,1,line)
 while #D.ledger>20 do table.remove(D.ledger) end
end
local function announce(p,msg,add) ledger(msg);add(WL.GameOrderEvent.Create(p,msg,nil,nil)) end
local function nationTouches(game,detail,target)
 -- ConnectedTo uses TerritoryConnection values with a documented numeric
 -- ID. On a client/runtime where neither key nor value resolves to an ID,
 -- retry numeric indexing rather than incorrectly ruling out a border.
 local links=detail and detail.ConnectedTo
 if not links then return false end
 local st=current(game)
 local unreadable=false
 for key,value in pairs(links) do
  local near=R.kid(key,value)
  if near then
   local t=st.Territories[near]
   if t and t.OwnerPlayerID==target then return true end
  else unreadable=true end
 end
 if unreadable then
  for id,t in R.byId(st.Territories) do
   if t.OwnerPlayerID==target and links[id] then return true end
  end
 end
 return false
end
local function nationsBorder(game,p,q)
 local st=current(game)
 for id,t in R.byId(st.Territories) do
  if t.OwnerPlayerID==p and nationTouches(game,game.Map.Territories[id],q) then return true end
 end
 return false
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
local function updateOwner(game,id,add)
 local t=province(game,id)
 if not t then return end
 local owner=t.OwnerPlayerID
 if giftedNow[id] then return end
 if seenOwner[id]~=nil and seenOwner[id]~=owner then
  D.occupations[id]=C.EnableOccupation and active(game,owner) and T or nil
  if D.forts[id] then
    D.forts[id]=nil
    add(event(owner,"Fort destroyed when province changed hands",{iconMod(game,id,"owner")}))
  end
 end
 seenOwner[id]=owner;D.owners[id]=owner
end
local function war(game,p,q)
 if p==q or not active(game,q) then return false end
 return not C.EnableDiplomacy or R.isWar(D.wars,p,q,T)
end
local function adjacent(game,p,id)
 return nationTouches(game,game.Map.Territories[id],p)
end
-- Climate zones are cached; MiddlePointY is a documented TerritoryDetails field.
local function zoneOf(game,id)
 D.zones=D.zones or {}
 local z=D.zones[id]
 if not z then
  local d=game.Map.Territories[id]
  z=R.zone(d and d.MiddlePointY,C);D.zones[id]=z
 end
 return z
end
local function eliteCount(t)
 local n=0
 for _,unit in ipairs(t.NumArmies.SpecialUnits or {}) do
  if unit.proxyType=="CustomSpecialUnit" and unit.ModData=="1722_ELITE" then
   n=n+(unit.Health or 0)
  end
 end
 return n
end
local function eliteUnit(p,n)
 local b=WL.CustomSpecialUnitBuilder.Create(p)
 b.Name="Professional Regiment";b.ImageFilename="Elite.png";b.ModData="1722_ELITE"
 b.Health=n;b.AttackPower=C.ElitePower*n;b.DefensePower=C.ElitePower*n
 b.CombatOrder=1731 -- Native health overhead auto-updates after combat.
 b.IsVisibleToAllPlayers=false
 b.CanBeGiftedWithGiftCard=false;b.CanBeTransferredToTeammate=false
 b.CanBeAirliftedToSelf=false;b.CanBeAirliftedToTeammate=false
 return b.Build()
end
function Server_AdvanceTurn_Start(game,add)
 C=R.config(Mod.Settings);D=R.fixKeys(Mod.PrivateGameData);if D then Mod.PrivateGameData=D end;T=game.Game.TurnNumber
 D.wars=D.wars or {};D.peaceOffers=D.peaceOffers or {};D.alliances=D.alliances or {};D.allianceOffers=D.allianceOffers or {}
 seenOwner={};farmBuilt={};pendingBuilds={};pendingForts={};giftedNow={}
 C.CardID=R.artilleryCard(game.Settings,C)
 for id,t in R.byId(current(game).Territories) do seenOwner[id]=t.OwnerPlayerID end
 for _,f in pairs(D.forts) do R.fortUpgrade(f,T,C) end
 if C.EnableDiplomacy and C.AIAutoDeclare then
  local borders={}
  for id,t in R.byId(current(game).Territories) do
   local p=t.OwnerPlayerID
   if active(game,p) and game.Game.Players[p].IsAIOrHumanTurnedIntoAI then
    for near,nearV_ in R.byId(game.Map.Territories[id].ConnectedTo) do
     local q=current(game).Territories[near].OwnerPlayerID
     local key=R.pair(p,q)
     if p~=q and active(game,q) and not D.wars[key] and not D.alliances[key] then
      if not borders[p] or q<borders[p] then borders[p]=q end
     end
    end
   end
  end
  local ps={};for p in pairs(borders) do ps[#ps+1]=p end;table.sort(ps)
  for _,p in ipairs(ps) do
   local q=borders[p];local key=R.pair(p,q)
   if not D.wars[key] then
    D.wars[key]=T+1;D.peaceOffers[key]=nil;D.allianceOffers[key]=nil
    add(WL.GameOrderEvent.Create(p,"AI declared war on "..game.Game.Players[q].DisplayName(nil,false).."; effective next turn",nil))
   end
  end
 end
end
local function commands(game,o,skip,add)
 local payload=o.Payload
 if not payload or payload:sub(1,5)~="1722|" then return end
 local action,a,b=payload:match("^1722|([a-z_]+)|(%d+)|(%d+)$")
 local p=o.PlayerID;a=R.int(a,0,2147483647);b=R.int(b,0,2147483647)
 if not active(game,p) or not action or not a or not b then reject(p,"Invalid campaign order",skip,add);return end
 local names=game.Map.Territories
 local t=province(game,a)
 if action=="farm" then
  if t then updateOwner(game,a,add) end
  local level=(D.farms[a] or 0)+1
  local grade=D.grades[a] or C.DefaultFertility
  if not C.EnableFood or not owned(game,p,a) or grade==1 or level>C.FarmMax or farmBuilt[a] or b~=level or not cost(o,R.farmCost(level)) then
   reject(p,"Farm order invalid: ownership, fertility, price, level or one upgrade per turn.",skip,add);return
  end
  farmBuilt[a]=true
  pendingBuilds[#pendingBuilds+1]={p=p,id=a,kind="farm",level=level,price=R.farmCost(level)}
 elseif action=="fort" then
  if t then updateOwner(game,a,add) end
  local gp=game.Game.Players[p]
  if gp and R.isTribal(R.safeGet(gp,"Slot"),C) then reject(p,"Tribal nations cannot build forts.",skip,add);return end
  if not C.EnableForts or not owned(game,p,a) or D.forts[a] or pendingForts[p] or not R.canBuildFort(T,D.lastFort[p],C) or not cost(o,C.FortCost) then
   reject(p,"Fort order invalid: must own province, no fort there, construction cooldown and correct price.",skip,add);return
  end
  pendingForts[p]=true
  pendingBuilds[#pendingBuilds+1]={p=p,id=a,kind="fort",price=C.FortCost}
 elseif action=="buy_artillery" then
  if not C.EnableArtillery or not cost(o,C.ArtilleryCost) or not C.CardID then reject(p,"Artillery purchase rejected: incorrect price or card not registered. Re-save mod settings before starting a new game.",skip,add);return end
  local e=event(p,"Purchased Field Artillery card for "..C.ArtilleryCost.." gold")
  e.AddCardPiecesOpt={[p]={[C.CardID]=1}};add(e,true)
 elseif action=="gift_food" then
  if not C.EnableFood or not C.EnableFoodGifts or not active(game,a) or not cost(o,0) then reject(p,"Invalid recipient or cost.",skip,add);return end
  local limit=R.giftLimit(foodIncome(p),C)
  local okLimit,left=R.giftAllowed((D.sent or {})[p],T,"food",b or 0,limit)
  if not okLimit then reject(p,"Gift limit: you may send at most "..limit.." food per turn ("..C.GiftPercent.."% of your food output). "..left.." left this turn.",skip,add);return end
  if p==a or (b or 0)<1 then reject(p,"Invalid gift",skip,add);return end
  if (D.reserves[p] or 0)<b then reject(p,"Insufficient food reserves",skip,add);return end
  D.reserves[p]=D.reserves[p]-b
  spendGift(p,"food",b,limit)
  D.ship=D.ship or {}
  table.insert(D.ship,{from=p,to=a,kind="food",amount=b,due=T+C.ShipDelay})
  announce(p,pname(game,p).." -> "..pname(game,a)..": "..b.." food shipped (arrives "..R.dateText(T+1+C.ShipDelay,C)..")",add)
 elseif action=="gift_gold" then
  local amount=b or 0
  if not C.EnableGoldGifts or p==a or not active(game,a) or amount<1 or not cost(o,amount) then reject(p,"Invalid gold gift.",skip,add);return end
  local limit=R.giftLimit(goldIncome(game,p),C)
  local ok,left=spendGift(p,"gold",amount,limit)
  if not ok then reject(p,"Gift limit: you may send at most "..limit.." gold per turn ("..C.GiftPercent.."% of your income). "..left.." left this turn.",skip,add);return end
  D.ship=D.ship or {}
  table.insert(D.ship,{from=p,to=a,kind="gold",amount=amount,due=T+C.ShipDelay})
  announce(p,pname(game,p).." -> "..pname(game,a)..": "..amount.." gold shipped (arrives "..R.dateText(T+1+C.ShipDelay,C)..")",add)
 elseif action=="gift_prov" then
  -- a = recipient, b = province ID
  local id=b;local terr=province(game,id);local nm=names[id] and names[id].Name or "?"
  D.provGiftStatus=D.provGiftStatus or {}
  local function refused(msg)
   D.provGiftStatus[p]=msg
   reject(p,msg,skip,add)
  end
  D.provGifts=D.provGifts or {};D.lastProvGift=D.lastProvGift or {}
  if not C.EnableProvinceGifts or p==a or not active(game,a) or not cost(o,0) or not owned(game,p,id) then refused("Province gift invalid: you must own the province and choose another active nation.");return end
  local age=R.allianceAge(D.alliances,p,a,T+1)
  if not age or age<C.GiftAllyTurns then refused("Province gift refused: you must have been allied with "..pname(game,a).." for "..C.GiftAllyTurns.." turns"..(age and (" ("..age.." so far)") or " (not allied)")..".");return end
  local last=D.lastProvGift[p]
  if last and T-last<C.ProvGiftCooldown then refused("Province gift refused: one gift every "..C.ProvGiftCooldown.." turns (next on turn "..(last+C.ProvGiftCooldown+1)..").");return end
  for _,g in ipairs(D.provGifts) do if g.id==id then refused(nm.." already has a pending gift.");return end end
  if not nationsBorder(game,p,a) and not R.isPort(id,nm,C) then refused("Province gift refused: "..nm.." is not a coastal province and your nations do not share a border.");return end
  D.lastProvGift[p]=T
  table.insert(D.provGifts,{id=id,from=p,to=a,due=T+C.ProvGiftDelay})
  local msg="PENDING GIFT: "..pname(game,p).." gives "..nm.." to "..pname(game,a).." (takes effect end of turn "..(T+C.ProvGiftDelay+1)..", "..R.dateText(T+C.ProvGiftDelay+1,C)..")"
  D.provGiftStatus[p]=msg
  announce(p,msg,add)
 elseif action=="declare" or action=="peace_offer" or action=="peace_accept" or action=="alliance_offer" or action=="alliance_accept" or action=="alliance_end" then
  if not C.EnableDiplomacy or p==a or not active(game,a) or not cost(o,0) then reject(p,"Invalid diplomacy order",skip,add);return end
  local pair=R.pair(p,a)
  local name=game.Game.Players[a].DisplayName(nil,false)
  if action=="declare" then
   if D.alliances[pair] then reject(p,"End the alliance before declaring war.",skip,add);return end
   if D.wars[pair] then reject(p,"War already declared.",skip,add);return end
   D.wars[pair]=T+1;D.peaceOffers[pair]=nil;D.allianceOffers[pair]=nil
   add(WL.GameOrderEvent.Create(p,"Declared war on "..name.."; effective next turn",nil),true)
  elseif action=="peace_offer" then
   if not D.wars[pair] then reject(p,"Not at war.",skip,add);return end
   D.peaceOffers[pair]=p
   if C.AllowProvisionalFertility and R.singlePlayerMode(game.Settings)==true and game.Game.Players[a].IsAIOrHumanTurnedIntoAI then
    D.peaceAt=D.peaceAt or {};D.peaceAt[pair]=T+1;D.peaceOffers[pair]=nil
    add(WL.GameOrderEvent.Create(p,"Test AI accepted peace with "..name.."; effective next turn",nil),true)
   else add(WL.GameOrderEvent.Create(p,"Offered peace to "..name,nil),true) end
  elseif action=="peace_accept" then
   if D.peaceOffers[pair]~=a then reject(p,"No pending peace offer.",skip,add);return end
   -- Peace takes effect at next turn, not in the middle of current attacks.
   D.peaceAt=D.peaceAt or {};D.peaceAt[pair]=T+1;D.peaceOffers[pair]=nil
   add(WL.GameOrderEvent.Create(p,"Accepted peace with "..name.."; effective next turn",nil),true)
  elseif action=="alliance_offer" then
   if D.wars[pair] or D.alliances[pair] then reject(p,"Alliance requires peace.",skip,add);return end
   D.allianceOffers[pair]=p
   if C.AllowProvisionalFertility and R.singlePlayerMode(game.Settings)==true and game.Game.Players[a].IsAIOrHumanTurnedIntoAI then
    D.allianceOffers[pair]=nil;D.alliances[pair]=T+1
    add(WL.GameOrderEvent.Create(p,"Test AI accepted alliance with "..name,nil),true)
   else add(WL.GameOrderEvent.Create(p,"Offered alliance to "..name,nil),true) end
  elseif action=="alliance_accept" then
   if D.wars[pair] or D.allianceOffers[pair]~=a then reject(p,"No eligible alliance offer.",skip,add);return end
   D.alliances[pair]=T+1;D.allianceOffers[pair]=nil
   add(WL.GameOrderEvent.Create(p,"Allied with "..name,nil),true)
  else
   if not D.alliances[pair] then reject(p,"Not allied.",skip,add);return end
   D.alliances[pair]=nil;add(WL.GameOrderEvent.Create(p,"Ended alliance with "..name,nil),true)
  end
 elseif action=="elite" then
  if not C.EnableElite or not owned(game,p,a) or not R.int(b,1,10000) or not cost(o,b*C.EliteCost) then
   reject(p,"Invalid elite recruitment",skip,add);return
  end
  local count=0
  for _,terr in pairs(current(game).Territories) do
   if terr.OwnerPlayerID==p then
    for _,u in ipairs(terr.NumArmies.SpecialUnits or {}) do if u.proxyType=="CustomSpecialUnit" and u.ModData=="1722_ELITE" then count=count+1 end end
   end
  end
  if count>=3 then reject(p,"Maximum 3 professional regiments per nation in prototype.",skip,add);return end
  local m=WL.TerritoryModification.Create(a);m.AddSpecialUnits={eliteUnit(p,b)}
  add(event(p,"Recruited professional regiment ("..b.." elite armies)",{m}),true)
 else reject(p,"Unknown campaign order",skip,add) end
end
function Server_AdvanceTurn_Order(game,o,result,skip,add)
 if not D then return end
 -- Fort Tactics (mod 757) build orders carry a payload starting "FortX".
 -- Enforce one fort per FortInterval turns per nation (starting fort = turn 0).
 if C.UseFortTactics and o.proxyType=="GameOrderCustom" and type(o.Payload)=="string" and o.Payload:sub(1,5)=="FortX" then
  local p=o.PlayerID;D.ftLast=D.ftLast or {}
  local last=D.ftLast[p];local nextTurn=last and (last+C.FortInterval+1) or 1
  if T+1<nextTurn then
   reject(p,"Fort cooldown: one fort every "..C.FortInterval.." turns. Next fort allowed on turn "..nextTurn..".",skip,add)
   return
  end
  D.ftLast[p]=T+1
  return
 end
 if o.proxyType=="GameOrderCustom" then commands(game,o,skip,add);return end
 if C.EnableArtillery and o.proxyType=="GameOrderPlayCardCustom" and o.CustomCardID==C.CardID then
  local p=o.PlayerID;local id=R.int(o.ModData,1,2147483647);local t=province(game,id)
  if not t or not war(game,p,t.OwnerPlayerID) or not adjacent(game,p,id) then
   reject(p,"Artillery requires an adjacent enemy province and active war.",skip,add);return
  end
  local killed=R.artilleryDamage(t.NumArmies.NumArmies,C)
  local m=WL.TerritoryModification.Create(id);m.AddArmies=-killed
  local e=WL.GameOrderEvent.Create(p,"Field Artillery: "..killed.." armies lost at "..game.Map.Territories[id].Name,nil,{m})
  add(e,true)
  return
 end
 if o.proxyType~="GameOrderAttackTransfer" or not result or result.IsNullified then return end
 local p=o.PlayerID;local from=province(game,o.From);local to=province(game,o.To)
 if not from or not to or from.OwnerPlayerID~=p then return end
 updateOwner(game,o.From,add);updateOwner(game,o.To,add)
 if result.IsAttack and to.OwnerPlayerID~=WL.PlayerID.Neutral and active(game,to.OwnerPlayerID) and not war(game,p,to.OwnerPlayerID) then
  reject(p,"Attack blocked: no active war.",skip,add);return
 end
 local minimum=R.garrison(T,D.occupations[o.From],C)
 if from.NumArmies.NumArmies-result.ActualArmies.NumArmies<minimum then
  reject(p,"Movement blocked: minimum garrison of "..minimum.." armies must remain.",skip,add);return
 end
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
 local captureMinimum=C.EnableOccupation and C.Garrison or 1
 local attackerLoss=battle and battle.attackerLoss or oldAtk.NumArmies
 if success and atk-attackerLoss<captureMinimum then
  reject(p,"Capture blocked: fewer than "..captureMinimum.." surviving regular armies for occupation.",skip,add);return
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
local function calcIncome(game,stand,turn)
 local deductions={}
 for bid,bonus in R.byId(game.Map.Bonuses) do
  local owner=nil;local complete=true;local occupied=false
  for _,id in ipairs(bonus.Territories) do
   local t=stand.Territories[id]
   if not t or not active(game,t.OwnerPlayerID) or (owner and owner~=t.OwnerPlayerID) then complete=false;break end
   owner=t.OwnerPlayerID
   if R.occupied(turn,D.occupations[id],C) then occupied=true end
  end
  if complete and occupied and owner then
   local val=(game.Settings.OverriddenBonuses or {})[bid]
   if val==nil then val=bonus.Amount end
   if val>0 then deductions[owner]=(deductions[owner] or 0)+val end
  end
 end
 -- In commerce, each city generates one gold for its owner per turn.
 for id,t in R.byId(stand.Territories) do
  if active(game,t.OwnerPlayerID) and R.occupied(turn,D.occupations[id],C) then
   local cities=(t.Structures or {})[WL.StructureType.City] or 0
   deductions[t.OwnerPlayerID]=(deductions[t.OwnerPlayerID] or 0)+cities
  end
 end
 return deductions
end
-- Elite units' health is a troop count; refresh power and overhead after
-- combat, and spend any starvation losses that regular troops cannot absorb.
-- This remains experimental: live engine tests must confirm mid-turn damage
-- interactions and replacement-unit behavior.
local function refreshElites(stand,p,ids,remaining)
 local mods={};local removed=0
 for _,id in ipairs(ids) do
  local t=stand.Territories[id]
  local remove,replace={},{}
  for _,u in ipairs(t.NumArmies.SpecialUnits or {}) do
   if not giftedNow[id] and u.OwnerID==p and u.proxyType=="CustomSpecialUnit" and u.ModData=="1722_ELITE" then
    local hp=math.max(0,u.Health or 0)
    local loss=math.min(hp,remaining)
    remaining=remaining-loss;removed=removed+loss
    local n=hp-loss
    if n~=hp or u.AttackPower~=C.ElitePower*n or u.DefensePower~=C.ElitePower*n then
     remove[#remove+1]=u.ID
     if n>0 then replace[#replace+1]=eliteUnit(p,n) end
    end
   end
  end
  if #remove>0 then
   local m=WL.TerritoryModification.Create(id);m.RemoveSpecialUnitsOpt=remove
   if #replace>0 then m.AddSpecialUnits=replace end
   mods[#mods+1]=m
  end
 end
 return mods,removed
end
local function deliver(game,add)
 local keep={}
 for _,sh in ipairs(D.ship or {}) do
  if sh.due<=T then
   local who=active(game,sh.to) and sh.to or sh.from
   if sh.kind=="gold" then
    if active(game,who) then
     local msg=(who==sh.to) and (pname(game,sh.from).." -> "..pname(game,sh.to)..": "..sh.amount.." gold arrived") or ("Shipment of "..sh.amount.." gold returned to "..pname(game,sh.from))
     local e=WL.GameOrderEvent.Create(who,msg,nil,nil);e.AddResourceOpt={[who]={[WL.ResourceType.Gold]=sh.amount}}
     ledger(msg);add(e)
    end
   else
    local room=math.max(0,C.ReserveCap-(D.reserves[who] or 0));local got=math.min(room,sh.amount)
    D.reserves[who]=(D.reserves[who] or 0)+got
    announce(who,(who==sh.to) and (pname(game,sh.from).." -> "..pname(game,sh.to)..": "..got.." food arrived"..(got<sh.amount and (" ("..(sh.amount-got).." spoiled, granary full)") or "")) or ("Shipment of "..got.." food returned to "..pname(game,sh.from)),add)
   end
  else keep[#keep+1]=sh end
 end
 D.ship=keep
 local pend={}
 for _,g in ipairs(D.provGifts or {}) do
  local nm=game.Map.Territories[g.id].Name
  local t=current(game).Territories[g.id]
  local age=R.allianceAge(D.alliances,g.from,g.to,T+1)
  local reason=nil
  if not t or t.OwnerPlayerID~=g.from then reason="province no longer owned by giver"
  elseif not active(game,g.to) then reason="recipient is no longer active"
  elseif not age or age<C.GiftAllyTurns then reason="qualifying alliance ended" end
  D.provGiftStatus=D.provGiftStatus or {}
  if reason then
   local msg="GIFT CANCELLED: "..nm.." ("..pname(game,g.from).." -> "..pname(game,g.to)..") - "..reason
   D.provGiftStatus[g.from]=msg
   announce(g.from,msg,add)
  elseif g.due<=T then
    local m=WL.TerritoryModification.Create(g.id);m.SetOwnerOpt=g.to
    -- The giver's special units (elites) cannot change owner: they disband
    -- into ordinary armies that pass to the new owner with the province.
    local rem,extra={},0
    for _,u in ipairs(t.NumArmies.SpecialUnits or {}) do
     if u.OwnerID==g.from then rem[#rem+1]=u.ID;if u.proxyType=="CustomSpecialUnit" and u.ModData=="1722_ELITE" then extra=extra+(u.Health or 0) end end
    end
    if #rem>0 then m.RemoveSpecialUnitsOpt=rem end
    if extra>0 then m.AddArmies=extra end
    giftedNow[g.id]=g.to;seenOwner[g.id]=g.to;D.owners[g.id]=g.to;D.occupations[g.id]=nil
    local msg="GIFT COMPLETE: "..pname(game,g.from).." gave "..nm.." to "..pname(game,g.to)
    D.provGiftStatus[g.from]=msg
    ledger(msg);add(WL.GameOrderEvent.Create(g.from,msg,nil,{m}))
  else pend[#pend+1]=g end
 end
 D.provGifts=pend
end
function Server_AdvanceTurn_End(game,add)
 local s=current(game)
 deliver(game,add)
 -- Resolve ownership first, then queued construction. No new fort can
 -- protect against an attack during the construction turn.
 for id,idV_ in R.byId(s.Territories) do updateOwner(game,id,add) end
 local finished={}
 for _,b in ipairs(pendingBuilds or {}) do
  if owned(game,b.p,b.id) and not giftedNow[b.id] then
   if b.kind=="farm" then D.farms[b.id]=b.level
   else D.forts[b.id]={level=1,hp=C.FortIncrement,built=T+1};D.lastFort[b.p]=T end
   local msg=(b.kind=="farm" and ("Farm level "..b.level.." completed at ") or "Fort completed at ")..game.Map.Territories[b.id].Name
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
  local e=event(f.p,table.concat(f.messages,"; "),{iconMod(game,id,"built")})
  add(e)
 end
 local holdings={}
 local month=R.date(T,C)
 for id,t in R.byId(s.Territories) do
  updateOwner(game,id,add)
  local p=giftedNow[id] or t.OwnerPlayerID
  if active(game,p) then
   if not holdings[p] then holdings[p]={prod=0,cons=0,armies={},ids={}} end
   local h=holdings[p]
   h.ids[#h.ids+1]=id;h.armies[id]=t.NumArmies.NumArmies
   local lvl,gr=D.farms[id] or 0,D.grades[id] or C.DefaultFertility
   h.base=(h.base or 0)+R.farmYield(lvl,gr)
   h.prod=h.prod+R.seasonalYield(lvl,gr,month,zoneOf(game,id),C)
   h.cons=h.cons+t.NumArmies.NumArmies+eliteCount(t)
  end
 end
 for id,turn in pairs(D.occupations) do
  if not R.occupied(T+1,turn,C) then D.occupations[id]=nil end
 end
 -- Next-turn state is visible to players before they submit orders. Upgrade
 -- here as well as at Start (idempotent) to show original L2 forts on turn 31.
 for _,f in pairs(D.forts) do R.fortUpgrade(f,T+1,C) end
 local deduction=C.EnableOccupation and calcIncome(game,s,T+1) or {}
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
    if type(id)=="number" and not farmBuilt[id] and level<=C.FarmMax and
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
     local a=event(p,"AI purchased farm upgrade")
     a.AddResourceOpt=resources
     D.farms[bestID]=level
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
  -- If guard setting is disabled (elite prototype), restore one guard only
  -- on territories whose regular count has become zero.
  if C.EnableElite then
   local eliteMods,lost=refreshElites(s,p,h.ids,loss-actual)
   actual=actual+lost
   for _,m in ipairs(eliteMods) do mods[#mods+1]=m end
   for id,n in pairs(h.armies) do
    if n==0 then local m=WL.TerritoryModification.Create(id);m.AddArmies=1;mods[#mods+1]=m end
   end
  end
  local income={}
  if (deduction[p] or 0)>0 then income[1]=WL.IncomeMod.Create(p,-deduction[p],"Occupied territories ("..C.OccupationTurns.."-turn income delay)",nil) end
  local msg=C.EnableFood and (R.dateText(T,C)..": Food +"..h.prod.." / -"..h.cons.."; reserves "..reserve.."/"..C.ReserveCap) or "Campaign turn update"
  if actual>0 then msg=msg.."; starvation lost "..actual.." armies" end
  if actual<loss then msg=msg.." (minimum garrisons protected)" end
  if C.EnableFood or #mods>0 or #income>0 then
   local e=WL.GameOrderEvent.Create(p,msg,{},#mods>0 and mods or nil,nil,#income>0 and income or nil);add(e)
  end
  D.stats[p]={production=h.prod,baseProduction=h.base or 0,consumption=h.cons,losses=actual,charge=charge,occupiedGold=deduction[p] or 0}
  local fs,ft,occ={},{},{}
  for _,id in ipairs(h.ids) do fs[id]=D.farms[id];ft[id]=D.forts[id];occ[id]=D.occupations[id] end

  playerData[p]={giftGold=R.giftLimit(goldIncome(game,p),C),giftFood=R.giftLimit(foodIncome(p),C),reserve=reserve,stats=D.stats[p],farms=fs,forts=ft,lastFort=D.lastFort[p],ftLast=(D.ftLast or {})[p],occupations=occ,lastProvGift=(D.lastProvGift or {})[p],provGiftStatus=(D.provGiftStatus or {})[p]}
 end
 for pair,turn in pairs(D.peaceAt or {}) do
  if turn<=T+1 then D.wars[pair]=nil;D.peaceAt[pair]=nil end
 end
 -- Report unreadable dictionary keys detected at any stage of this turn.
 local diag=R.badKey or D.diag
 if diag and not D.diagShown then
  local who=nil
  for p,_ in R.byId(game.Game.PlayingPlayers) do if not who or p<who then who=p end end
  if who then
   D.diagShown=true
   add(WL.GameOrderEvent.Create(who,"1722 AD debug: "..tostring(diag),nil,{}))
  end
 end
 Mod.PrivateGameData=D
 Mod.PublicGameData={ledger=D.ledger,provGifts=D.provGifts,ship=D.ship,grades=D.grades,wars=D.wars,alliances=D.alliances,peaceOffers=D.peaceOffers,allianceOffers=D.allianceOffers,testAudit=D.testAudit}
 Mod.PlayerGameData=playerData
end
