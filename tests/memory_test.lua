-- Memory and redraw check with a simulated clock (WoW API mock, not a game-client test).
local frames={}
local methods={}
local meta;meta={__index=function(self,key)
 if key=='queued' then return nil end
 if key=='GetFrameLevel' then return function()return 1 end end
 if key=='GetWidth' then return function()return self.width or 1200 end end
 if key=='GetHeight' then return function()return self.height or 900 end end
 if key=='GetEffectiveScale' then return function()return 1 end end
 if key=='GetCenter' then return function()return 0,0 end end
 if key=='GetValue' then return function()return self.value or 0 end end
 if key=='GetMinMaxValues' then return function()return 0,self.maximum or 0 end end
 if key=='IsShown' then return function()return self.shown~=false end end
 if key=='IsVisible' then return function()return self.shown~=false end end
 if key=='GetText' then return function()return self.text or '' end end
 if key=='GetStringWidth' then return function()return #tostring(self.text or '')*7 end end
 if key=='GetThumbTexture' then return function()return rawget(self,'thumb') end end
 if key=='GetHighlightTexture' then return function()return rawget(self,'highlight') end end
 if key=='CreateFontString' or key=='CreateTexture' then return function() OBJ=(OBJ or 0)+1;return setmetatable({},meta) end end
 if key=='SetScript' then return function(_,name,callback)local scripts=rawget(self,'scripts') or {};rawset(self,'scripts',scripts);scripts[name]=callback end end
 if key=='SetText' then return function(_,value) self.text=value;SEEN_TEXT=SEEN_TEXT or {};SEEN_TEXT[tostring(value)]=true end end
 if key=='SetSize' then return function(_,w,h)self.width=w;self.height=h end end
 if key=='SetHeight' then return function(_,h)self.height=h end end
 if key=='SetWidth' then return function(_,w)self.width=w end end
 if key=='GetChecked' then return function() return self.checked==true end end
 if key=='SetChecked' then return function(_,v) self.checked=(v==true) end end
 if key=='SetValue' then return function(_,v)self.value=v end end
 if key=='SetMinMaxValues' then return function(_,min,max)self.maximum=max end end
 if key=='Hide' then return function()self.shown=false end end
 if key=='Show' then return function()self.shown=true;local scripts=rawget(self,'scripts');if scripts and scripts.OnShow then scripts.OnShow(self) end end end
 if key=='GetNumChildren' then return function()return 0 end end
 return function() end
end}
local allFrames={}
function CreateFrame(_,name,parent,template) local t=setmetatable({shown=true,template=template},meta);allFrames[#allFrames+1]=t;if name then frames[name]=t;_G[name]=t end;return t end
UIParent=setmetatable({width=1400,height=1000},meta)
Minimap=setmetatable({},meta)
DEFAULT_CHAT_FRAME=setmetatable({},meta)
GameTooltip=setmetatable({},meta)
UISpecialFrames={};SlashCmdList={};_G=_G
function GetGuildInfo()return 'Testgilde' end
function UnitName()return 'Tester' end
function GetRealmName()return 'Everlook' end
-- Items 1-280 are known; the rest never load: the client answers every request with an event.
REQ=0;EVENTFRAMES={}
function GetItemInfo(x) local id=tonumber(x) or tonumber(tostring(x):match('item:(%d+)'));if id<=280 then return 'Ding '..id,nil,id%5,id%80,1,'Klasse '..id%9,'Sorte '..id%31,20,'',134400 end
  REQ=REQ+1;PENDING=PENDING or {};PENDING[id]=true end

function GetItemIcon()return 134400 end
NOW=os.time();function time()return math.floor(NOW) end;function GetTime() return NOW end
function date(...) return os.date(...) end
function GetCursorPosition()return 0,0 end
function GetLocale()return 'deDE' end
function GetBuildInfo()return '5.5.4','70531','Jul 1 2026',50504 end
function GetGuildBankTabInfo()return 'Tab',nil,true end
function GetNumGuildBankTabs()return 8 end
function GetCurrentGuildBankTab()return 1 end
function GetGuildBankItemInfo()return nil,nil end
function GetGuildBankItemLink()return nil end
QUEUE={};C_Timer={After=function(s,f) QUEUE[#QUEUE+1]={at=NOW+s,f=f} end}
MAXQ=0;RUNS=0
function Advance(sec) local stop=NOW+sec;while true do local b;for i,t in ipairs(QUEUE) do if t.at<=stop and (not b or t.at<QUEUE[b].at) then b=i end end;if not b then break end;local t=table.remove(QUEUE,b);NOW=math.max(NOW,t.at);RUNS=RUNS+1;t.f();MAXQ=math.max(MAXQ,#QUEUE) end;NOW=stop end
local root=arg[1] or '.'
-- Load exactly what the client loads: the file list of the .toc.
local modules={}
for line in io.lines(root..'/Banklord.toc') do
  if line:match('^[%w_]+%.lua%s*$') then modules[#modules+1]=line:match('^([%w_]+%.lua)') end
end
assert(#modules>=10,'toc module list incomplete')
for _,name in ipairs(modules) do
  local f,err=loadfile(root..'/'..name);assert(f,err)
  local ok,message=pcall(f);assert(ok,name..': '..tostring(message))
end
assert(type(Banklord.ToggleUI)=='function','UI init incomplete')
local A=Banklord
local initEvent=A.frame.scripts.OnEvent
assert(initEvent,'core OnEvent missing')
initEvent(A.frame,'ADDON_LOADED','Banklord')
assert(A.db,'savedvars init incomplete')

local objects=function() return #allFrames+(OBJ or 0) end
local items={};for id=1,300 do local k='item:'..id..':0:0:0:0:0:0:0:0';items[id]={itemID=id,itemKey=k,count=id%20+1,itemLink=id<=280 and '|cffffffff|H'..k..'|h[Ding '..id..']|h|r' or nil} end
IsInGuild=function() return true end
local sent=0;C_ChatInfo={SendAddonMessage=function() sent=sent+1;return 0 end,RegisterAddonMessagePrefix=function() end}
local g,r=A:CurrentGuild()
A.db.fullScans={{mode='all',quality='unverified',skippedTabs=0,guild=g,guildRealm=r,realm=r,capturedAt=time()-60,scannedTabs=1,totalTabs=1,items=items,tabs={}}}
Banklord_ServerState={generatedAt=time(),orders={},outbox={},connections={{server='https://x.example',guildId=1,guild=g,guildRealm=r,manager=true}},manage={}}
local ev=A._manageEvents.scripts.OnEvent
A:ToggleUI();BanklordWindow:Show()
local function mem() collectgarbage();collectgarbage();return collectgarbage('count') end
local redraws=0;local real=A.RefreshUI;function A:RefreshUI() redraws=redraws+1;return real(self) end
local function minutes(n,extra) for i=1,n*60*2 do
  Advance(.5);if extra then extra(i) end
  local p=PENDING or {};PENDING={}
  for id in pairs(p) do for _,f in ipairs(allFrames) do local s=rawget(f,'scripts');if f~=A.frame and f~=A._manageEvents and s and s.OnEvent and f~=BanklordWindow then pcall(s.OnEvent,f,'GET_ITEM_INFO_RECEIVED',id,false) end end end
end end
minutes(2)
local o0,m0,r0,s0=objects(),mem(),redraws,sent
minutes(10)
print(('idle 10 min: redraws %d, objects %+d, memory %+d KB, timers %d, sent %d'):format(redraws-r0,objects()-o0,mem()-m0,#QUEUE,sent-s0))
assert(redraws-r0==0,'unknown items must not redraw the window for ever')
assert(objects()==o0 and mem()-m0<50,'idle window keeps its memory')
r0=redraws
for _,f in ipairs(allFrames) do local s=rawget(f,'scripts');if f~=A.frame and f~=A._manageEvents and f~=BanklordWindow and s and s.OnEvent then for _=1,5 do pcall(s.OnEvent,f,'GET_ITEM_INFO_RECEIVED',290,true);Advance(1) end end end
assert(redraws-r0==1,'a loaded item redraws once, got '..(redraws-r0))
o0,m0,r0,s0=objects(),mem(),redraws,sent
minutes(10,function(i) if i%4==0 then ev(nil,'PLAYER_GUILD_UPDATE') end end)
print(('guild events: objects %+d, memory %+d KB, timers %d, sent %d'):format(objects()-o0,mem()-m0,#QUEUE,sent-s0))
o0,m0=objects(),mem()
collectgarbage('stop');local a=collectgarbage('count');for _=1,20 do real(A) end;local per=(collectgarbage('count')-a)/20;collectgarbage('restart')
for _,t in ipairs({'items','cart','wanted','feedback','advanced','bank'}) do for _=1,300 do A:ShowTab(t) end end
print(('1800 tab changes: objects %+d, memory %+d KB, %.0f KB garbage per redraw'):format(objects()-o0,mem()-m0,per))
assert(objects()-o0==0 and mem()-m0<100,'tab changes reuse their widgets')
assert(#QUEUE<40,'timers do not pile up')
assert(A:MemoryNote():find('alle Addons %d'),'memory note')
print('PASS: memory stays flat, no endless redraws')
