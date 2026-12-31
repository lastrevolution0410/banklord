-- Banklord MoP Classic: offline-capable, durable LOCAL outbox for peer DRAFTS.
-- This does NOT provide HTTP, guaranteed peer delivery, or server order confirmation.
local A=Banklord
-- Retail keeps these in C_Item; never define Blizzard globals ourselves.
local function GetItemInfo(...) local f=_G.GetItemInfo or (C_Item and C_Item.GetItemInfo);if f then return f(...) end end
local PREFIX='BLSYNC1'
local PART=150
local MAX_PARTS=30
local MAX_PENDING=50
local MAX_PEER_ROWS=12 -- Compatible with the deployed 0.5.1 PHP peer importer.
local RETRY_SECONDS=120
local TICK_SECONDS=15
A.peerParts={}
local function now() return (time and time()) or 0 end
local function safeName(s)
  return type(s)=='string' and #s>0 and #s<=120 and not s:find('[|%c]') and not s:find('^%s') and not s:find('%s$') and not s:find('%s%s')
end
local function peerNameEquals(a,b)
  return type(a)=='string' and type(b)=='string' and a:lower()==b:lower()
end
local function validTransfer(s)
  if type(s)~='string' or #s<12 or #s>4000 or s:sub(1,4)~='BL1|' then return false end
  local count=0
  for part in (s:sub(5)..'|'):gmatch('(.-)|') do
    if part=='' then return false end
    local id,quantity,key=part:match('^(%d+),(%d+),(item:[%d:%-]+)$')
    id=tonumber(id);quantity=tonumber(quantity)
    if not id or id<1 or id>4294967295 or not quantity or quantity<1 or quantity>1000000 or
       not key or key:sub(1,#tostring(id)+6)~='item:'..tostring(id)..':' then return false end
    count=count+1
    if count>50 then return false end
  end
  return count>0
end
-- One outgoing lane for every Banklord message ------------------------------
-- WoW allows about 10 messages at once and then one per second and prefix; more
-- are refused, and a refused message is simply gone unless the addon looks at
-- the result. So everything is queued per prefix, sent in order, repeated while
-- WoW throttles or locks messages, and the caller learns whether it left.
local BURST,REFILL=10,1
local lanes={}
local function clock() return GetTime and GetTime() end
local function rawSend(prefix,payload,channel,target)
  local f=(C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
  if type(f)~='function' then return 'fail' end
  local ok,value=pcall(f,prefix,payload,channel,target)
  if not ok or value==false then return 'fail' end
  if type(value)~='number' or value==0 then return 'sent' end
  if value==3 or value==8 then return 'wait',1.5 end -- throttled
  if value==11 then return 'wait',10 end             -- locked during encounters
  return 'fail'
end
-- Large transfers wait while the player fights or is inside a dungeon or raid.
local function busy()
  if InCombatLockdown and InCombatLockdown() then return true end
  if IsInInstance then local inside=IsInInstance();return inside==true or inside==1 end
  return false
end
A._commBusy=busy
local pump
local function wake(prefix,lane,seconds)
  if lane.waiting or not (C_Timer and C_Timer.After) then return end
  lane.waiting=true
  C_Timer.After(seconds,function() lane.waiting=false;pump(prefix) end)
end
pump=function(prefix)
  local lane=lanes[prefix]
  if not lane or lane.pumping then return end
  lane.pumping=true
  while lane[1] do
    local t=clock()
    if t then
      lane.tokens=math.min(BURST,(lane.tokens or BURST)+(t-(lane.at or t))*REFILL);lane.at=t
    end
    local m=lane[1]
    if t and t-m.at>m.ttl then
      table.remove(lane,1);if m.done then m.done(false) end
    elseif t and m.bulk and busy() then
      wake(prefix,lane,5);break
    elseif t and lane.tokens<1 then
      wake(prefix,lane,1);break
    else
      local result,delay=rawSend(prefix,m.payload,m.channel,m.target)
      if result=='wait' and t and C_Timer then
        lane.tokens=0;wake(prefix,lane,delay);break
      end
      if t then lane.tokens=lane.tokens-1 end
      table.remove(lane,1)
      if m.done then m.done(result=='sent') end
    end
  end
  lane.pumping=false
end
-- opt: ttl = give up after so many seconds, bulk = not during fights.
function A:CommSend(prefix,payload,channel,target,done,opt)
  if type(payload)~='string' or #payload==0 or #payload>255 then if done then done(false) end return false end
  local lane=lanes[prefix];if not lane then lane={};lanes[prefix]=lane end
  lane[#lane+1]={payload=payload,channel=channel,target=target,done=done,at=clock() or 0,ttl=opt and opt.ttl or 300,bulk=opt and opt.bulk}
  pump(prefix)
  return true
end
function A:CommGuild(prefix,payload,done,opt)
  if not (IsInGuild and IsInGuild()) then if done then done(true) end return false end
  return self:CommSend(prefix,payload,'GUILD',nil,done,opt)
end
local function outbox(self)
  if not self.db then return nil end
  if type(self.db.peerOutbox)~='table' then self.db.peerOutbox={} end
  return self.db.peerOutbox
end
local function sendQueued(self,row)
  if row.status=='peer_ack' or row.status=='cancelled' or row.sending then return false end
  if not safeName(row.target) or not validTransfer(row.code) then
    row.status='invalid';return false
  end
  if not self.peerEnabled then return false end
  local total=math.ceil(#row.code/PART)
  if total>MAX_PARTS then row.status='invalid';return false end
  row.sending=true
  row.status='transmitting'
  row.attempts=(tonumber(row.attempts) or 0)+1
  row.lastAttempt=now()
  for index=1,total do
    local chunk=row.code:sub((index-1)*PART+1,index*PART)
    local packet='D|'..row.messageId..'|'..index..'|'..total..'|'..chunk
    local function transmit()
      -- Timers from an old attempt must not send if status changed.
      if row.status~='transmitting' or not row.sending then return end
      self:CommSend(PREFIX,packet,'WHISPER',row.target,function(accepted)
        if row.status~='transmitting' then return end
        if not accepted then
          row.status='retry_pending';row.sending=false
          if not row.told then
            row.told=true
            self:Message(A:Tr('%s ist gerade nicht erreichbar. Dein Warenkorb wird später von selbst zugestellt.'):format(row.target))
          end
        elseif index==total then
          row.status='waiting_peer_ack';row.sending=false
        end
      end,{ttl=60})
    end
    transmit()
  end
  return true
end
-- true / false from the guild roster, nil when the player is not listed there.
function A:GuildMemberOnline(name)
  if not (GetNumGuildMembers and GetGuildRosterInfo) then return nil end
  local want=self:PlainName(name):lower()
  for i=1,(GetNumGuildMembers() or 0) do
    local full,_,_,_,_,_,_,_,online=GetGuildRosterInfo(i)
    if full and self:PlainName(full):lower()==want then return online and true or false end
  end
end
local MAX_AGE=14*86400
-- Longer and longer pauses: 2, 4, 8 ... at most 60 minutes.
local function retryPause(row) return math.min(3600,RETRY_SECONDS*2^math.min(5,math.max(0,(tonumber(row.attempts) or 0)-1))) end
function A:RetryPendingPeers(force)
  local pending=outbox(self)
  if not pending or not self.peerEnabled then return end
  for _,row in ipairs(pending) do
    if row.status~='peer_ack' and row.status~='cancelled' and row.status~='invalid' and not row.sending then
      -- Whispering to somebody offline only fills the chat with error lines.
      if (force or now()-(tonumber(row.lastAttempt) or 0)>=retryPause(row)) and self:GuildMemberOnline(row.target)~=false then
        if sendQueued(self,row) then break end -- One request per tick, avoid throttling.
      end
    end
  end
end
function A:InitPeer()
  local ok=false
  if C_ChatInfo and type(C_ChatInfo.RegisterAddonMessagePrefix)=='function' then
    ok=pcall(C_ChatInfo.RegisterAddonMessagePrefix,PREFIX)
  elseif type(RegisterAddonMessagePrefix)=='function' then
    ok=pcall(RegisterAddonMessagePrefix,PREFIX)
  end
  self.peerEnabled=ok
  -- A /reload in the middle of a transfer must not block that entry for good;
  -- delivered and very old entries are no longer needed.
  local rows=outbox(self) or {}
  for i=#rows,1,-1 do
    local row=rows[i]
    if type(row)~='table' then table.remove(rows,i)
    else
      if row.sending or row.status=='transmitting' then row.sending=false;row.status='retry_pending' end
      row.told=nil
      local age=now()-(tonumber(row.createdAt) or 0)
      if age>MAX_AGE or ((row.status=='peer_ack' or row.status=='cancelled' or row.status=='invalid') and age>86400) then table.remove(rows,i) end
    end
  end
  if not ok then self:Message(A:Tr('Ingame-Kommunikation nicht verfügbar; Entwürfe bleiben lokal.')) end
  -- Initial retry AFTER login; and periodic bounded retry while WoW is running.
  -- Does not rely on a permanent online bank administrator.
  if C_Timer and type(C_Timer.After)=='function' then
    C_Timer.After(10,function()if A.db then A:RetryPendingPeers(true) end end)
    local function tick()
      if A.db then A:RetryPendingPeers(false) end
      C_Timer.After(TICK_SECONDS,tick)
    end
    C_Timer.After(TICK_SECONDS,tick)
  end
end
function A:ValidOrderCode(code) return validTransfer(code) end
function A:SendCartToPeer(target)
  target=tostring(target or ''):match('^%s*(.-)%s*$')
  if not safeName(target) then return self:Message(A:Tr('Empfänger ungültig. Syntax: /banklord senden Charakter-Realm')) end
  local transfer,reason=self:BuildCartTransferCode()
  if not transfer then return self:Message(reason or A:Tr('Warenkorb leer.')) end
  if not validTransfer(transfer) then return self:Message(A:Tr('Warenkorbcode ungültig.')) end
  local rows=outbox(self)
  if not rows then return self:Message(A:Tr('Lokaler Speicher noch nicht geladen.')) end
  local active=0
  for _,row in ipairs(rows) do if row.status~='peer_ack' and row.status~='cancelled' then active=active+1 end end
  if active>=MAX_PENDING then return self:Message(A:Tr('Ausgang voll. Bitte offene Entwürfe prüfen.')) end
  self.db.peerSequence=((tonumber(self.db.peerSequence) or 0)%999999)+1
  local id=tostring(now())..'-'..string.format('%06d',self.db.peerSequence)
  local row={messageId=id,target=target,code=transfer,createdAt=now(),status='pending',attempts=0,lastAttempt=0}
  table.insert(rows,row)
  self:Message(A:Tr('Dein Warenkorb geht an %s. Du bekommst Bescheid, sobald er angekommen ist.'):format(target))
  self:RetryPendingPeers(true)
end
function A:ReceivePeerMessage(prefix,payload,channel,sender)
  if prefix~=PREFIX or channel~='WHISPER' or not safeName(sender) or type(payload)~='string' or #payload>255 then return end
  local kind,id,rest=payload:match('^(%u)|([%d%-]+)|(.+)$')
  if not id or not id:match('^%d+%-%d%d%d%d%d%d$') then return end
  if kind=='A' and rest=='OK' then
    for _,row in ipairs(outbox(self) or {}) do
      if row.messageId==id and peerNameEquals(row.target,sender) and row.status~='cancelled' then
        row.status='peer_ack';row.sending=false;row.receivedByPeerAt=now()
        self:Message(A:Tr('%s hat deinen Warenkorb erhalten und muss ihn auf der Website noch annehmen.'):format(sender))
      end
    end
    return
  end
  if kind~='D' then return end
  local seq,total,chunk=rest:match('^(%d+)|(%d+)|(.+)$')
  seq=tonumber(seq);total=tonumber(total)
  if not seq or not total or total<1 or total>MAX_PARTS or seq<1 or seq>total or #chunk>PART then return end
  local key=sender..':'..id
  self.peerParts=self.peerParts or {}
  local state=self.peerParts[key]
  if state and (state.total~=total or now()-state.started>180) then self.peerParts[key]=nil;state=nil end
  if not state then
    local count=0;for _ in pairs(self.peerParts) do count=count+1 end
    if count>=12 then -- make room: forget the oldest unfinished transfer only
      local oldest,at;for k,s in pairs(self.peerParts) do if not at or s.started<at then oldest,at=k,s.started end end
      self.peerParts[oldest]=nil
    end
    state={total=total,parts={},started=now(),received=0};self.peerParts[key]=state
  end
  if not state.parts[seq] then state.parts[seq]=chunk;state.received=state.received+1 end
  if state.received~=total then return end
  self.peerParts[key]=nil
  local code=table.concat(state.parts)
  if not validTransfer(code) then return end
  self.db.peerInbox=self.db.peerInbox or {}
  for _,existing in ipairs(self.db.peerInbox) do
    if existing.sender==sender and existing.messageId==id then self:CommSend(PREFIX,'A|'..id..'|OK','WHISPER',sender);return end
  end
  if #self.db.peerInbox>=MAX_PEER_ROWS then
    -- Crucial: DO NOT ACK, and never evict an unprocessed message.
    self:Message(A:Tr('Dein Eingang ist voll. Bitte /reload eingeben und die Warenkörbe auf der Website unter „Inventur“ prüfen.'))
    return
  end
  table.insert(self.db.peerInbox,{sender=sender,messageId=id,code=code,receivedAt=now(),status='unverified_draft'})
  self:CommSend(PREFIX,'A|'..id..'|OK','WHISPER',sender)
  self:Message(A:Tr('Warenkorb von %s erhalten. Nach /reload steht er auf der Website unter „Inventur“ » „Erweitert“.'):format(sender))
end
function A:ShowPeerInbox()
  local rows=self.db and self.db.peerInbox or {}
  self:Message(A:Tr('Erhaltene Warenkörbe: %d von %d'):format(#rows,MAX_PEER_ROWS))
  for n=math.max(1,#rows-9),#rows do
    local r=rows[n]
    if r then self:Message(A:Tr('%d · %s · %s · %d Zeichen'):format(n,tostring(r.sender),tostring(r.messageId),#tostring(r.code or ''))) end
  end
end
function A:ShowPeerOutbox()
  local rows=outbox(self) or {};local n=0
  for _,r in ipairs(rows) do
    if r.status~='cancelled' then
      n=n+1
      self:Message(A:Tr('%s · %s · %s · Versuche %s'):format(tostring(r.messageId),tostring(r.target),tostring(r.status),tostring(r.attempts)))
    end
  end
  if n==0 then self:Message(A:Tr('Keine gespeicherten Ingame-Sendeaufträge.')) end
  self:Message(A:Tr('Klappt die Übergabe nicht? Auf der Website kannst du direkt bestellen.'))
end

-- Sharing the bank stock inside the guild -----------------------------------
-- A bank manager's complete scan travels from addon to addon on the guild
-- channel, so members see the stock in game without website or Companion.
--   H|1|time|checksum|items|name   "I have this stock" (after login, after a scan)
--   G|time|checksum|player         "please send it", answered by that player only
--   P|time|checksum|part|parts|... one part, sent once for everybody who listens
-- Only the newest stock is spread, unchanged content is never sent again and
-- waiting times are random, so one player answers instead of fifty. Shared stock
-- is for display: it is stored apart from own scans and never sent to a website.
-- The manager chooses the tabs. Hidden tabs never leave this PC; which ones were
-- left out travels along, so another manager does not publish them by accident.
local STOCK='BLSTOCK2'
local PART_BYTES=200
local MAX_STOCK_PARTS=120
local STOCK_AGE=60*86400
local DIGITS='0123456789abcdefghijklmnopqrstuvwxyz'
local net={parts={},asked={},served={},failed={}}
A._stockNet=net
local function server() return (GetServerTime and GetServerTime()) or now() end
local function after(lo,hi,fn) if C_Timer and C_Timer.After then C_Timer.After(lo+math.random()*(hi-lo),fn) end end
local function b36(n)
  local out='';n=math.floor(n)
  repeat local d=n%36;out=DIGITS:sub(d+1,d+1)..out;n=(n-d)/36 until n<=0
  return out
end
local function checksum(s)
  local a,b=1,0
  for i=1,#s do a=(a+s:byte(i))%65521;b=(b+a)%65521 end
  return ('%04x%04x'):format(b,a)
end
local function guildKey()
  local g,r=A:CurrentGuild()
  return g and (g..'|'..tostring(r or ''):gsub('%s','')) or nil
end
local function me(sender) return A:PlainName(sender):lower()==A:PlainName(A:PlayerName()):lower() end

local function tabCounts(scan,set)
  local map={}
  for tab,t in pairs(type(scan.tabs)=='table' and scan.tabs or {}) do
    if set[tonumber(tab)] and type(t)=='table' then
      for _,item in ipairs(type(t.items)=='table' and t.items or {}) do
        if item.itemKey then map[item.itemKey]=(map[item.itemKey] or 0)+(item.count or 0) end
      end
    end
  end
  return map
end
-- "suffixes;id.count.suffix.viewOnly ...;hiddenTabs.chosenAt.allTabs" with id
-- steps, base 36, defaults left out. allTabs 0 = no longer shared.
function A:EncodeStock(scan,hidden,chosenAt,allTabs)
  local set={};for d in tostring(hidden or ''):gmatch('%d') do set[tonumber(d)]=true end
  local rules,secretView=self:GuildRules(),{}
  for _,t in ipairs(type(rules)=='table' and type(rules.viewOnlyTabs)=='table' and rules.viewOnlyTabs or {}) do if set[t] then secretView[t]=true end end
  local view,secret,secretViewCount=self:ViewOnlyCounts(scan),tabCounts(scan,set),tabCounts(scan,secretView)
  local rests,index,list={},{},{}
  for _,item in ipairs(allTabs==0 and {} or scan.items or {}) do
    local id,rest=tostring(item.itemKey or ''):match('^item:(%d+)([%d:%-]*)')
    id=tonumber(id)
    local count=(item.count or 0)-(secret[item.itemKey] or 0)
    if id and count>0 then
      if not index[rest] then rests[#rests+1]=rest;index[rest]=#rests end
      list[#list+1]={id,count,index[rest],math.max(0,math.min((view[item.itemKey] or 0)-(secretViewCount[item.itemKey] or 0),count))}
    end
  end
  table.sort(list,function(a,b) if a[1]~=b[1] then return a[1]<b[1] end return a[3]<b[3] end)
  local out,last={},0
  for _,e in ipairs(list) do
    local s=b36(e[1]-last);last=e[1]
    if e[4]>0 then s=s..'.'..b36(e[2])..'.'..b36(e[3])..'.'..b36(e[4])
    elseif e[3]>1 then s=s..'.'..b36(e[2])..'.'..b36(e[3])
    elseif e[2]>1 then s=s..'.'..b36(e[2]) end
    out[#out+1]=s
  end
  return table.concat(rests,',')..';'..table.concat(out,' ')..(';%s.%s.%d'):format(hidden or '',b36(chosenAt or 0),allTabs or 8),#list
end
function A:DecodeStock(data)
  local head,body,tail=tostring(data):match('^([%d:,%-]*);([%w%. ]*);?([%w%.]*)$')
  if not head then return nil end
  local info={hidden='',at=0}
  if tail~='' then
    local hidden,at,all=tail:match('^(%d*)%.(%w+)%.(%d+)$')
    if not hidden or not tonumber(at,36) then return nil end
    info={hidden=hidden,at=tonumber(at,36),all=tonumber(all)}
  end
  local rests={};for r in (head..','):gmatch('(.-),') do rests[#rests+1]=r end
  local items,view,id={},{},0
  for word in body:gmatch('%S+') do
    local f={};for x in (word..'.'):gmatch('(.-)%.') do f[#f+1]=tonumber(x,36) or false end
    local count,rest,hidden=f[2] or 1,rests[f[3] or 1],f[4] or 0
    if not f[1] or f[2]==false or not rest then return nil end
    id=id+f[1]
    if id<1 or id>4294967295 or count<1 or count>1000000 or #items>=3000 then return nil end
    local key='item:'..('%d'):format(id)..rest
    items[#items+1]={itemID=id,itemKey=key,count=count}
    if hidden>0 then view[key]=math.min(hidden,count) end
  end
  return items,view,info
end

-- Which scans of this character's guild are complete.
local function complete(scan) return scan.mode~='current' and (scan.skippedTabs or 0)==0 and (scan.quality==nil or scan.quality=='unverified') end
local function ownScan(onlyComplete)
  local list=A.db and A.db.fullScans or {}
  for i=#list,1,-1 do
    local s=list[i]
    if type(s)=='table' and s.mode~='current' and A.SameGuild(s) and (not onlyComplete or complete(s)) then return s end
  end
end
local decoded={}
local function sharedScan()
  local key=guildKey();local row=key and type(A.db and A.db.sharedStock)=='table' and A.db.sharedStock[key]
  if type(row)~='table' then return nil end
  if decoded.data~=row.data or decoded.ts~=row.ts then
    local items,view,info=A:DecodeStock(row.data)
    if not items then A.db.sharedStock[key]=nil;return nil end
    decoded={data=row.data,ts=row.ts,scan={shared=true,sharedBy=row.by,capturedAt=row.ts-server()+now(),items=items,viewOnly=view,hiddenTabs=info.hidden,quality='unverified'},info=info}
  end
  -- Withdrawn by the manager: nothing to show, but still passed on.
  return decoded.info.all~=0 and decoded.scan or nil,row,decoded.info
end
-- The stock everything in the addon shows: the newest complete one for the
-- current guild, own or shared. A partial own scan only counts without that.
function A:CurrentStock()
  local own,shared=ownScan(true),sharedScan()
  if own and shared then return (shared.capturedAt or 0)>(own.capturedAt or 0)+5 and shared or own end
  return own or shared or ownScan(false)
end

-- Names of shared items come from the client, a moment later if not cached yet.
local missing,nameFrame={},nil
function A:StockItemLink(item)
  if item.itemLink then return item.itemLink end
  local name,_,quality
  if type(GetItemInfo)=='function' then name,_,quality=GetItemInfo(item.itemID) end
  if name then
    local c=type(ITEM_QUALITY_COLORS)=='table' and ITEM_QUALITY_COLORS[quality or -1]
    item.itemLink=(c and c.hex or '|cffffffff')..'|H'..(item.itemKey or 'item:'..tostring(item.itemID))..'|h['..name..']|h|r'
    return item.itemLink
  end
  if not missing[item.itemID] then
    missing[item.itemID]=true
    if not nameFrame then
      nameFrame=CreateFrame('Frame');pcall(nameFrame.RegisterEvent,nameFrame,'GET_ITEM_INFO_RECEIVED')
      nameFrame:SetScript('OnEvent',function(_,_,id,success)
        -- One redraw per item at most: drawing asks for unknown items again, and the
        -- client answers those with this event too (an endless redraw until 0.21.2).
        if missing[id]~=true or success==false then return end
        missing[id]='done'
        if nameFrame.queued then return end
        nameFrame.queued=true
        after(.5,.5,function() nameFrame.queued=nil;if BanklordWindow and BanklordWindow:IsShown() then A:RefreshUI() end end)
      end)
    end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID,item.itemID) end
  end
end

-- Sharing is the manager's decision, asked once per guild and changeable any time.
-- Record: hidden tabs, number of tabs known when choosing, time, revision.
local function shareRecord()
  local key=guildKey();local s=A.db and A.db.settings
  if not key or type(s)~='table' or type(s.shareStock)~='table' then return nil end
  local rec=s.shareStock[key]
  if rec==false then return {off=true} end
  return type(rec)=='table' and rec or nil -- "true" is from 0.20.0, before tabs could be chosen: ask again
end
-- nil = not asked yet, false = no, table = yes.
function A:StockSharing()
  local rec=shareRecord()
  if rec and rec.off then return false end
  return rec
end
function A:OwnStockScan() return ownScan(true) end
local function tabTotal(scan)
  local n=tonumber(scan.totalTabs) or 0
  for tab in pairs(type(scan.tabs)=='table' and scan.tabs or {}) do n=math.max(n,tonumber(tab) or 0) end
  return n
end
-- Tabs that must not be shared: own choice, tabs bought later, and those another
-- manager left out after this choice was made.
function A:HiddenStockTabs(scan)
  local rec,set,at=shareRecord(),{},0
  local _,_,info=sharedScan()
  if rec then
    at=rec.at or 0
    for d in tostring(rec.hidden or ''):gmatch('%d') do set[tonumber(d)]=true end
    for tab=(rec.tabs or 0)+1,tabTotal(scan) do set[tab]=true end
  end
  if info and info.all~=0 and info.at>at then
    at=info.at
    for d in info.hidden:gmatch('%d') do set[tonumber(d)]=true end
  end
  local out='';for tab=1,9 do if set[tab] then out=out..tab end end
  return out,at
end
-- hidden = string of tab numbers; nil = do not share (any more).
function A:SaveStockSharing(hidden,total)
  local key=guildKey();if not key or not self.db then return end
  local s=self.db.settings;s.shareStock=type(s.shareStock)=='table' and s.shareStock or {}
  local old=type(s.shareStock[key])=='table' and s.shareStock[key] or {}
  local rec={at=server(),rev=(old.rev or 0)+1,last=old.last,hidden=hidden,tabs=total}
  if not hidden then rec.off=true;rec.offAt=old.last and old.last+1 or old.offAt end
  s.shareStock[key]=rec;net.ownKey=nil
  if hidden or rec.offAt then self:AnnounceStock(1,2) end
  if self.RefreshUI then self:RefreshUI() end
end
function A:StockProgress() return net.progress and server()-(net.partAt or 0)<30 and net.progress or nil end
-- What this client can offer: its own complete scan (if sharing is on) or the shared one.
local function best()
  local _,row=sharedScan()
  local rec,own=shareRecord(),ownScan(true)
  if rec and rec.off then own=rec.offAt and own or nil end
  if rec and own and own.capturedAt then
    local hidden,at=A:HiddenStockTabs(own)
    local key=tostring(own.capturedAt)..'|'..hidden..'|'..tostring(rec.rev)..'|'..at
    if net.ownKey~=key then
      local data,count=A:EncodeStock(own,hidden,at,rec.off and 0 or tabTotal(own))
      -- A changed choice counts as newer than the same scan sent before.
      local ts=rec.off and rec.offAt or own.capturedAt+server()-now()+math.min(rec.rev or 0,150)
      net.ownKey,net.own=key,{ts=ts,sum=checksum(data),count=count,data=data,own=true,by=tostring(own.character or A:PlayerName()):gsub('|',''):sub(1,60)}
      if not rec.off then rec.last=math.max(rec.last or 0,ts) end
    end
    if not row or net.own.ts>row.ts then return net.own end
  end
  return row
end
local function hello()
  net.helloQueued=nil
  local b=best()
  net.helloAt=server()
  A:CommGuild(STOCK,b and ('H|1|%d|%s|%d|%s'):format(b.ts,b.sum,b.count or 0,b.by or '?') or 'H|1|0|0|0|-',nil,{bulk=true,ttl=900})
end
function A:AnnounceStock(lo,hi)
  if net.helloQueued or not (IsInGuild and IsInGuild()) or self:IsTrialAccount() then return end
  local token={};net.helloQueued=token
  after(lo,hi,function() if net.helloQueued==token then hello() end end)
end
function A:StockScanned(scan)
  if not scan or not complete(scan) or not self:CurrentGuild() then return end
  local on=self:StockSharing()
  if on then
    -- At most one announcement every three minutes, the last state wins.
    local wait=math.max(3,180-(server()-(net.scanHello or 0)));net.scanHello=server()+wait-3
    self:AnnounceStock(wait,wait+2)
    if tabTotal(scan)>(on.tabs or 0) and on.told~=tabTotal(scan) then
      on.told=tabTotal(scan)
      self:Message(A:Tr('Es gibt ein neues Bankfach. Es wird noch nicht mit der Gilde geteilt. Auswählen kannst du es unter „Einstellungen“.'))
    end
  elseif on==nil and not net.askedChoice and self:MayRunBank() then
    net.askedChoice=true
    self:ChooseSharedTabs(scan)
  end
end
local function ask()
  net.askQueued=nil
  local o,b=net.offer,best()
  if not o or (b and b.ts>=o.ts) or (net.failed[o.sum] or 0)>=3 then return end
  if net.asked[o.sum] and server()-net.asked[o.sum]<45 then return end
  net.asked[o.sum]=server()
  A:CommGuild(STOCK,('G|%d|%s|%s'):format(o.ts,o.sum,o.from),nil,{bulk=true})
  -- Nothing complete after a while: ask again, or look for another source.
  local function check()
    local have=best();if net.offer~=o or (have and have.ts>=o.ts) then return end
    if server()-(net.partAt or 0)<30 then return after(20,25,check) end
    net.failed[o.sum]=(net.failed[o.sum] or 0)+1;net.asked[o.sum]=nil
    if net.failed[o.sum]==1 then ask() else net.offer=nil;A:AnnounceStock(1,5) end
  end
  after(60,70,check)
end
function A:StoreSharedStock(ts,sum,data,by)
  local key=guildKey();local items=key and self:DecodeStock(data)
  if not items then return false end
  local all=type(self.db.sharedStock)=='table' and self.db.sharedStock or {};self.db.sharedStock=all
  all[key]={ts=ts,sum=sum,data=data,count=#items,by=by}
  -- Keep the three most recent guilds.
  local keys={};for k in pairs(all) do keys[#keys+1]=k end
  table.sort(keys,function(a,b) return (all[a].ts or 0)>(all[b].ts or 0) end)
  for i=4,#keys do if keys[i]~=key then all[keys[i]]=nil end end
  if self.RefreshUI and BanklordWindow and BanklordWindow:IsShown() then self:RefreshUI() end
  return true
end
function A:ReceiveStockMessage(prefix,payload,channel,sender)
  if prefix~=STOCK or channel~='GUILD' or type(payload)~='string' or type(sender)~='string' or not self.db or me(sender) then return end
  local kind=payload:sub(1,2)
  if kind=='H|' then
    local ts,sum,count,by=payload:match('^H|1|(%d+)|(%x+)|(%d+)|([^|]*)$')
    ts,count=tonumber(ts),tonumber(count)
    if not ts or count>3000 or ts>server()+300 then return end
    local b=best()
    if ts>0 and ts>server()-STOCK_AGE and (not b or ts>b.ts) then
      if b and b.sum==sum then -- same content, only counted again
        return self:StoreSharedStock(ts,sum,b.data,by:sub(1,60))
      end
      net.helloQueued=nil
      if not net.offer or ts>=net.offer.ts then net.offer={ts=ts,sum=sum,from=sender,by=by:sub(1,60)} end
      if not net.askQueued then net.askQueued=true;after(1,6,ask) end
    elseif b and ts<b.ts then
      self:AnnounceStock(2,9)
    elseif b then net.helloQueued=nil end
  elseif kind=='G|' then
    local ts,sum,target=payload:match('^G|(%d+)|(%x+)|(.+)$')
    if not ts then return end
    net.asked[sum]=server()
    local b=best()
    if not me(target) or not b or b.sum~=sum or server()-(net.served[sum] or 0)<60 then return end
    net.served[sum]=server()
    local total=math.ceil(#b.data/PART_BYTES)
    if total>MAX_STOCK_PARTS then return end
    for i=1,total do
      self:CommGuild(STOCK,('P|%d|%s|%d|%d|%s'):format(b.ts,sum,i,total,b.data:sub((i-1)*PART_BYTES+1,i*PART_BYTES)),function(ok)
        if ok and i==total and b.own and net.toldSent~=b.ts then
          net.toldSent=b.ts
          A:Message(A:Tr('Bankbestand an die Gilde gesendet.'))
        end
      end,{bulk=true,ttl=900})
    end
  elseif kind=='P|' then
    local ts,sum,i,total,chunk=payload:match('^P|(%d+)|(%x+)|(%d+)|(%d+)|(.+)$')
    ts,i,total=tonumber(ts),tonumber(i),tonumber(total)
    if not ts or total<1 or total>MAX_STOCK_PARTS or i<1 or i>total or ts>server()+300 or ts<server()-STOCK_AGE then return end
    local b=best();if b and b.ts>=ts then return end
    net.partAt=server()
    local key=sender..sum..total
    local s=net.parts[key]
    if not s then
      local n=0;for k,v in pairs(net.parts) do if server()-v.at>300 then net.parts[k]=nil else n=n+1 end end
      if n>=3 then return end
      s={n=0,at=server()};net.parts[key]=s
    end
    s.at=server()
    if not s[i] then s[i]=chunk;s.n=s.n+1 end
    net.progress=s.n<total and math.floor(s.n*100/total) or nil
    if s.n<total then
      if s.n%4==1 and self.RefreshUI and BanklordWindow and BanklordWindow:IsShown() then self:RefreshUI() end
      return
    end
    net.parts[key]=nil
    local data=table.concat(s,'',1,total)
    if checksum(data)~=sum then return end
    self:StoreSharedStock(ts,sum,data,net.offer and net.offer.sum==sum and net.offer.by or self:PlainName(sender))
  end
end
function A:InitStock()
  local reg=(C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
  if reg then pcall(reg,STOCK) end
end
