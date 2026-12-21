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

-- Convert map centers into the coordinate frame of the requested blue-line
-- screenshots; Moscow and Tuva are the two fixed reference provinces.
local function interpolate(points,v)
 if v<=points[1][1] then return points[1][2] end
 for i=2,#points do
  local a,b=points[i-1],points[i]
  if v<=b[1] then return a[2]+(b[2]-a[2])*(v-a[1])/(b[1]-a[1]) end
 end
 return points[#points][2]
end
local eastLine={{197,637},{258,680},{295,636},{340,635},{370,667},{414,760},{429,865},{450,805},{480,830},{515,824},{555,891},{600,902},{625,850},{640,802},{715,759}}
local tundraLine={{210,238},{230,278},{278,325},{310,380},{420,383},{515,402},{620,374},{630,305},{770,320},{890,343}}
local function zone(t,moscow,tuva)
 if not moscow or not tuva or tuva.MiddlePointX<=moscow.MiddlePointX then return nil end
 local scale=(1191-335)/(tuva.MiddlePointX-moscow.MiddlePointX)
 local x=335+(t.MiddlePointX-moscow.MiddlePointX)*scale
 local y=469+(t.MiddlePointY-moscow.MiddlePointY)*scale
 if x>=interpolate(eastLine,y) then return "east" end
 if y<interpolate(tundraLine,x) then return "tundra" end
 return "west"
end

-- Constrained, deterministic proportional apportionment. Baselines and caps
-- are respected first, then whole gold is distributed by largest remainder.
local function allocate(rows,target)
 local sum,weight=0,0
 for _,r in ipairs(rows) do r.new=r.lo;sum=sum+r.new end
 target=math.max(target,sum)
 while sum<target do
  local remaining=target-sum
  weight=0
  for _,r in ipairs(rows) do
   if r.new<r.hi then weight=weight+math.max(1,r.weight) end
  end
  if weight==0 then break end
  local remainders={}
  for _,r in ipairs(rows) do
   if r.new<r.hi then
    local quota=remaining*math.max(1,r.weight)/weight
    local n=math.min(r.hi-r.new,math.floor(quota))
    r.new=r.new+n;sum=sum+n
    if r.new<r.hi then remainders[#remainders+1]={row=r,frac=quota-math.floor(quota)} end
   end
  end
  table.sort(remainders,function(a,b) if a.frac~=b.frac then return a.frac>b.frac end return a.row.bid<b.row.bid end)
  for _,cell in ipairs(remainders) do
   if sum>=target then break end
   cell.row.new=cell.row.new+1;sum=sum+1
  end
 end
 return sum
end

-- The confirmed live Russian Chapter 1 roster (76 provinces). Preserve
-- 232 total starting gold at the default 80% chapter economy (220 province
-- gold + 12 base), while assigning the capitals and tundra explicitly.
local russianChapter1={
 ["aktobe"]=2,
 ["altai"]=1,
 ["altai republic"]=1,
 ["arkhangelsk"]=1,
 ["arkhangelsk islands"]=1,
 ["astana"]=2,
 ["atyrau"]=1,
 ["bashkortosan"]=3,
 ["bryansk"]=3,
 ["buryatia"]=1,
 ["chatanga"]=1,
 ["chelyabinsk"]=2,
 ["dagestan"]=3,
 ["donetsk"]=3,
 ["dudinka"]=1,
 ["estonia"]=4,
 ["georgia"]=3,
 ["gomel"]=3,
 ["irkutsk"]=2,
 ["kalmykia"]=3,
 ["kamchatka"]=1,
 ["karagandy"]=1,
 ["kemerova"]=1,
 ["khantia-mansia"]=1,
 ["kharkiv"]=3,
 ["kiev"]=20,
 ["kirov"]=3,
 ["komi"]=1,
 ["kostanay"]=2,
 ["kostroma"]=3,
 ["krasnoyarsk"]=1,
 ["krasnoyarsk islands"]=1,
 ["kurgan"]=2,
 ["kursk"]=3,
 ["lipetsk"]=3,
 ["magadan"]=1,
 ["mordovia"]=3,
 ["moscow"]=20,
 ["murmansk"]=1,
 ["nenetsia"]=1,
 ["nizhny novgorod"]=3,
 ["novgorod"]=4,
 ["novosibirsk"]=2,
 ["omsk"]=2,
 ["oral"]=2,
 ["orenburg"]=3,
 ["oskemen"]=1,
 ["pavlodar"]=1,
 ["perm"]=3,
 ["petropavi"]=2,
 ["petrozavodsk"]=1,
 ["poltava"]=4,
 ["pskov"]=4,
 ["ryazan"]=4,
 ["saint petersburg"]=20,
 ["sakha"]=1,
 ["sakha islands"]=1,
 ["samara"]=3,
 ["saratov"]=3,
 ["smolensk"]=3,
 ["stavropol"]=3,
 ["sverdlovsk"]=2,
 ["tatarstan"]=3,
 ["tomsk"]=1,
 ["tula"]=4,
 ["tuva"]=1,
 ["tver"]=4,
 ["tyumen"]=2,
 ["vinnytsia"]=3,
 ["vitebsk"]=3,
 ["volgograd"]=3,
 ["vologda"]=2,
 ["voronezh"]=3,
 ["yamalia"]=1,
 ["yaroslavl"]=4,
 ["zabaykalsk"]=1,
}


-- v0.14 regional distribution. Every nation keeps exactly its total. The
-- capital (largest template value) and big core cities keep ~80% of their
-- proportional share; core provinces within 260 map units of the capital get
-- a floor of up to 8 gold; the freed gold favours provinces near the capital
-- and richer land; far colonies stay 1-4; worthless (0) land stays 0.
local function regional(rows,target,territories)
 local sum,maxo,cap=0,0,nil
 for _,r in ipairs(rows) do
  sum=sum+r.old
  if r.old>maxo or (r.old==maxo and cap and r.bid<cap.bid) then maxo=r.old;cap=r end
 end
 for _,r in ipairs(rows) do r.new=0 end
 if target<=0 or not cap or maxo<=0 then return 0 end
 local cx,cy=territories[cap.id].MiddlePointX,territories[cap.id].MiddlePointY
 local cities,rest,coreRest={},{},0
 for _,r in ipairs(rows) do
  local t=territories[r.id]
  r.dist=math.sqrt((t.MiddlePointX-cx)^2+(t.MiddlePointY-cy)^2)
  r.core=r.dist<=260
  r.share=r.old*target/sum
  if r.old<=0 then r.skip=true
  elseif r==cap or (r.core and r.old>=math.max(8,0.25*maxo)) then cities[#cities+1]=r
  else rest[#rest+1]=r; if r.core then coreRest=coreRest+1 end end
 end
 local F=1
 if coreRest>0 then F=math.max(1,math.min(8,math.floor(0.5*target/(coreRest+#cities)))) end
 local floors,cs=0,0
 for _,r in ipairs(rest) do r.new=r.core and F or 1;floors=floors+r.new end
 for _,r in ipairs(cities) do r.new=math.max(F+4,math.floor(0.8*r.share+0.5));cs=cs+r.new end
 if floors+cs>target and cs>0 then
  local k=math.max(0,target-floors)/cs;cs=0
  for _,r in ipairs(cities) do r.new=math.max(F+2,math.floor(r.new*k));cs=cs+r.new end
 end
 for _,r in ipairs(rest) do
  local w=(0.6+2*math.sqrt(r.old/maxo))*(r.core and (1+1.2*math.exp(-r.dist/90)) or 0.5)
  r.w=w
 end
 table.sort(rest,function(a,b) if a.w~=b.w then return a.w>b.w end return a.bid<b.bid end)
 local remaining=target-floors-cs
 for _=1,60 do
  if remaining<=0 then break end
  local W=0;for _,r in ipairs(rest) do W=W+r.w end
  if W<=0 then break end
  local added=0
  for _,r in ipairs(rest) do local q=math.floor(remaining*r.w/W);r.new=r.new+q;added=added+q end
  remaining=remaining-added
  if added==0 then
   for _,r in ipairs(rest) do if remaining<=0 then break end;r.new=r.new+1;remaining=remaining-1 end
  end
 end
 -- big cities stay above the ordinary provinces around them
 local function topCore()
  local best
  for _,r in ipairs(rest) do if r.core and r.new>F and (not best or r.new>best.new) then best=r end end
  return best
 end
 for _,c in ipairs(cities) do
  if c~=cap then
   local top=topCore()
   while top and c.new<=top.new do top.new=top.new-1;c.new=c.new+1;top=topCore() end
  end
 end
 -- exact total (rounding / tiny budgets)
 local total=0;for _,r in ipairs(rows) do total=total+r.new end
 while total<target do cap.new=cap.new+1;total=total+1 end
 while total>target do
  local big;for _,r in ipairs(rows) do if r.new>0 and (not big or r.new>big.new) then big=r end end
  if not big then break end
  big.new=big.new-1;total=total-1
 end
 return total
end

function Server_Created(game,settings)
 local c=R.config(Mod.Settings)
 if c.EnableElite and R.safeGet(settings,"OneArmyStandsGuard")==true then
  if not R.trySet(settings,"OneArmyStandsGuard",false) then
   print("1722 AD: native guard could not be changed; disable it in Army Settings before starting elite tests.")
  end
 end
 -- Restrict these campaign-specific changes to the official map and scenario.
 if settings.MapID~=55149 then return end
 local sc=R.safeGet(settings,"CustomScenario")
 if not sc then print("1722 AD income: no custom scenario exposed at creation");return end
 local originalBase=R.safeGet(settings,"MinimumArmyBonus")
 if type(originalBase)~="number" then print("1722 AD income: base income not exposed at creation");return end
 if settings.proxyType then
  local writable={}
  for _,key in ipairs(settings.writableKeys or {}) do writable[key]=true end
  if not writable.MinimumArmyBonus or not writable.OverriddenBonuses then
   print("1722 AD income: game engine does not permit write to native bonus settings");return
  end
 end
 local territories=game.Map.Territories
 local scenario=R.safeGet(sc,"Territories")
 if not scenario then print("1722 AD income: scenario territories unavailable");return end
 local byName={}
 for id,t in R.byId(territories) do byName[t.Name:lower()]=id end
 local mid=byName["moscow"]
 local tid=byName["tuva"]
 local russian=mid and scenario[mid] and scenario[mid].Slot
 local moscow=mid and territories[mid]
 local tuva=tid and territories[tid]
 local old=R.safeGet(settings,"OverriddenBonuses") or {}
 local revised={}
 for id,value in pairs(old) do revised[id]=value end
 local groups={}
 for bid,b in R.byId(game.Map.Bonuses) do
  if #b.Territories==1 then
   local id=b.Territories[1]
   local terr=scenario[id]
   local slot=terr and terr.Slot
   if slot~=nil then
    local v=old[bid]
    if v==nil then v=b.Amount end
    local g=groups[slot]
    if not g then g={rows={},sum=0};groups[slot]=g end
    g.sum=g.sum+v
    local r={bid=bid,id=id,old=v,lo=0,hi=100000,weight=math.max(0,v)}
    if slot==russian and moscow and tuva then
     local z=zone(territories[id],moscow,tuva)
     if z=="west" then r.lo=4;r.weight=math.max(1,v-4)
     elseif z=="east" then r.lo=1;r.hi=v>=2 and 2 or 1;r.weight=1
     elseif z=="tundra" then r.hi=math.max(0,v);r.lo=math.min(1,r.hi);r.weight=1 end
    elseif v==0 then
     r.hi=0 -- preserve previously worthless territory
    end
    g.rows[#g.rows+1]=r
   end
  end
 end
 local groupCount=0;for _ in pairs(groups) do groupCount=groupCount+1 end
 if groupCount<2 then print("1722 AD income: expected nation slots, found "..groupCount);return end
 local newBase=math.floor(originalBase*c.IncomePercent/100+0.5)
 settings.MinimumArmyBonus=newBase
 for slot,g in pairs(groups) do
  local usePreset=slot==russian and #g.rows==76 and c.IncomePercent==80 and newBase==12
  local seenNames={}
  if usePreset then
   for _,r in ipairs(g.rows) do
    local name=territories[r.id].Name:lower()
    if not russianChapter1[name] or seenNames[name] then usePreset=false;break end
    seenNames[name]=true
   end
  end
  if usePreset then
   local total=0
   for _,r in ipairs(g.rows) do
    r.new=russianChapter1[territories[r.id].Name:lower()]
    total=total+r.new
   end
   print("1722 AD Russia: "..total.." province gold + "..newBase.." base; "..(total+newBase).." total.")
  else
   local target=math.max(0,math.floor((originalBase+g.sum)*c.IncomePercent/100+0.5)-newBase)
   local result
   -- Russia's named Chapter 1 table did not match (renamed/missing province):
   -- use the capital-weighted regional rule, never the old flat west-min-4 rule.
   if slot==russian then print("1722 AD Russia: named roster did not match; using regional distribution") end
   result=regional(g.rows,target,territories)
   if result~=target then print("1722 AD income floor: requested "..target..", province minimum requires "..result) end
  end
  for _,r in ipairs(g.rows) do revised[r.bid]=r.new end
 end
 settings.OverriddenBonuses=revised
end
