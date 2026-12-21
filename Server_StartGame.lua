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
 if c.EnableElite and R.safeGet(game.Settings,"OneArmyStandsGuard")==true then
  error("EnableElite requires native guard off. Disable One Army Stands Guard in Army Settings and restart.")
 end
 if c.EnableArtillery and not R.artilleryCard(game.Settings,c) then
  print("1722 AD: Field Artillery is not registered; re-save the mod settings before a new game.")
 end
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
 local d={grades=grades,farms={},forts={},lastFort={},reserves={},occupations={},owners={},wars={},peaceOffers={},alliances={},allianceOffers={},stats={}}
 local holdings={}
 -- v0.33: read every province once into plain Lua tables. The phone app's
 -- engine rejected indexing standing.Territories by id inside loops.
 local terr,armies={},{}
 for id,t in R.byId(standing.Territories) do
  terr[id]=t;armies[id]=t.NumArmies.NumArmies
 end
 for id,t in pairs(terr) do
  local pid=t.OwnerPlayerID
  d.owners[id]=pid
  if game.Game.PlayingPlayers[pid] then
   if not holdings[pid] then holdings[pid]={ids={},troops=0} end
   local h=holdings[pid]; h.ids[#h.ids+1]=id; h.troops=h.troops+t.NumArmies.NumArmies
   if t.NumArmies.NumArmies<1 then t.NumArmies=WL.Armies.Create(1,t.NumArmies.SpecialUnits); h.troops=h.troops+1;armies[id]=1 end
   if c.EnableFood and farms[id] and farms[id]>0 then d.farms[id]=farms[id] end
   if c.EnableForts and forts[id] and forts[id]>0 then
    d.forts[id]={level=forts[id],hp=R.fortStrength(forts[id],c),built=-(forts[id]-1)*c.FortInterval}
    d.lastFort[pid]=0
   end
  end
 end
 for pid,h in pairs(holdings) do
  d.reserves[pid]=0
  table.sort(h.ids,function(a,b)
   local ga,gb=grades[a] or c.DefaultFertility,grades[b] or c.DefaultFertility
   if ga~=gb then return ga>gb end
   local aa,ab=armies[a] or 0,armies[b] or 0
   if aa~=ab then return aa>ab end
   return a<b
  end)
  if c.EnableFood then
   local prod=0
   for _,id in ipairs(h.ids) do prod=prod+R.farmYield(d.farms[id] or 0,grades[id] or c.DefaultFertility) end
   if c.StartFarms then
    -- v0.14 tiered starting farms. Big economies (template income over 130,
    -- i.e. over 130*IncomePercent% in game) get a few high-level farms giving
    -- about +StartingFoodSurplus food over their army. Medium economies get
    -- 1-2 level-2 farms, small ones 1-2 level-1 farms, just covering their
    -- army plus SmallFoodSurplus. Seasons average 100%, so this is the yearly
    -- net; fall harvest builds the winter stockpile.
    local income=incomeOf(pid,h.ids)
    local scale=c.IncomePercent/100
    local usable={}
    for _,id in ipairs(h.ids) do
     if farms[id]==nil and (grades[id] or c.DefaultFertility)>1 and not d.farms[id] then usable[#usable+1]=id end
    end
    local function place(id,level)
     local grade=grades[id] or c.DefaultFertility
     d.farms[id]=level;prod=prod+R.farmYield(level,grade)
    end
    if income>=c.BigEconomyIncome*scale then
     local target=h.troops+c.StartingFoodSurplus
     local i=1
     while prod<target and i<=#usable do
      local id=usable[i];local grade=grades[id] or c.DefaultFertility
      local need=target-prod;local level=0
      for L=c.FarmMax,1,-1 do if R.farmYield(L,grade)<=need then level=L;break end end
      if level<3 then
       -- top up with small farms only: L1 if it finishes the job, else L2
       level=need<=R.farmYield(1,grade) and 1 or 2
      end
      place(id,level);i=i+1
     end
    else
     local level=income>=c.MediumEconomyIncome*scale and 2 or 1
     local target=h.troops+c.SmallFoodSurplus
     local count=0
     for _,id in ipairs(usable) do
      if prod>=target then break end
      place(id,level);count=count+1
      -- never start in food debt: a third farm only if two cannot cover the army
     end
    end
   end
   d.stats[pid]={production=prod,consumption=h.troops,losses=0}
  end
  local gp=game.Game.Players[pid]
  local tribal=gp and R.isTribal(R.safeGet(gp,"Slot"),c)
  if tribal then d.lastFort[pid]=d.lastFort[pid] or 0 end
  if c.EnableForts and c.StartForts and d.lastFort[pid]==nil and not tribal then
   local best
   for _,id in ipairs(h.ids) do
    if forts[id]==nil and (not best or ((armies[id] or 0)>(armies[best] or 0) or ((armies[id] or 0)==(armies[best] or 0) and id<best))) then best=id end
   end
   for _,id in ipairs(h.ids) do
    local name=game.Map.Territories[id].Name:lower():gsub("[^%a]","")
    if (name=="stpetersburg" or name=="saintpetersburg") and forts[id]==nil then best=id;break end
   end
   if best then d.forts[best]={level=1,hp=c.FortIncrement,built=0};d.lastFort[pid]=0 end
  end
  -- Additional historical starting forts by province name. Explicit level 0 in FortSpec suppresses them.
  if c.EnableForts and c.StartForts and not tribal then
   local extra={}
   for item in tostring(c.ExtraFortNames or ""):gmatch("[^,;]+") do extra[R.normName(item)]=true end
   for _,id in ipairs(h.ids) do
    if extra[R.normName(game.Map.Territories[id].Name)] and d.forts[id]==nil and forts[id]~=0 then d.forts[id]={level=1,hp=c.FortIncrement,built=0} end
   end
  end
 end
 -- v0.29: forts use our own square fort image (custom structure); farms
 -- have no map icon.
 if c.EnableForts then
  local k=WL.StructureType.Custom(c.FortImage or "Fort")
  for id,_ in pairs(d.forts) do local t=terr[id];if t then structure(t,k) end end
 end
 d.diag=R.badKey
 Mod.PrivateGameData=d
 -- Public information only (no army/reserve intelligence leaks through light fog).
 local public={grades=d.grades,wars=d.wars,alliances=d.alliances}
 if c.AllowProvisionalFertility then
  local income={}
  local base=R.safeGet(game.Settings,"MinimumArmyBonus") or 0
  local overrides=R.safeGet(game.Settings,"OverriddenBonuses") or {}
  for pid,_ in pairs(holdings) do income[pid]=base end
  for bid,bonus in R.byId(game.Map.Bonuses) do
   local owner=nil;local complete=true
   for _,id in ipairs(bonus.Territories) do
    local t=terr[id]
    if not t or not holdings[t.OwnerPlayerID] or (owner and owner~=t.OwnerPlayerID) then complete=false;break end
    owner=t.OwnerPlayerID
   end
   if complete and owner then
    local v=overrides[bid];if v==nil then v=bonus.Amount end
    income[owner]=income[owner]+v
   end
  end
  local lines={}
  for pid,h in pairs(holdings) do
   local st=d.stats[pid] or {production=0,consumption=h.troops}
   lines[#lines+1]={p=pid,provinces=#h.ids,income=income[pid],food=st.production,consumption=st.consumption}
  end
  table.sort(lines,function(a,b)return a.p<b.p end)
  d.testAudit=lines;public.testAudit=lines
 end
 Mod.PublicGameData=public
 local p={}
 for pid,_ in pairs(holdings) do
  local fs,ft={},{}
  for _,id in ipairs(holdings[pid].ids) do fs[id]=d.farms[id];ft[id]=d.forts[id] end
  p[pid]={giftGold=R.giftLimit(incomeOf(pid,holdings[pid].ids),c),giftFood=R.giftLimit((d.stats[pid] or {}).baseProduction or (d.stats[pid] or {}).production,c),reserve=0,stats=d.stats[pid],farms=fs,forts=ft,lastFort=d.lastFort[pid],occupations={}}
 end
 Mod.PlayerGameData=p
end
