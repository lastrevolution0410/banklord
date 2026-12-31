-- In-game orders. The cart is queued in BanklordDB.orderOutbox; the
-- companion uploads it with the player's personal token after /reload or logout
-- and writes the server answer to ServerState.lua (read at the next login).
-- Nothing here is authoritative: only the server creates or changes orders.
local A=Banklord
-- Retail keeps these in C_Item; never define Blizzard globals ourselves.
local function GetItemInfo(...) local f=_G.GetItemInfo or (C_Item and C_Item.GetItemInfo);if f then return f(...) end end
local MAX_OUTBOX=10

A.ORDER_STATUS={
  submitted='Eingereicht – wartet auf Prüfung',
  partial='Teilweise genehmigt',
  reserved='Genehmigt – liegt bereit',
  rejected='Abgelehnt',
  partially_fulfilled='Teilweise ausgegeben',
  fulfilled='Ausgegeben',
  cancelled='Storniert',
}
local STATUS_COLOR={submitted='ffd28c',partial='ffd28c',reserved='5fe88a',partially_fulfilled='5fe88a',
  fulfilled='bdb6a6',rejected='ff7a6a',cancelled='bdb6a6'}
A.STATUS_COLOR=STATUS_COLOR
-- Finished orders are hidden in "My orders" unless the player ticks "show all".
A.ORDER_CLOSED={fulfilled=true,rejected=true,cancelled=true,expired=true}
local ERRORS={
  UNKNOWN_ITEM='Gegenstand auf dem Server unbekannt – Inventur abwarten',
  FORBIDDEN='Keine Berechtigung in dieser Gilde',
  INVALID_LINES='Ungültige Positionen',
  QUANTITY_INVALID='Ungültige Menge',
  IDEMPOTENCY_KEY_REUSED='Kennung bereits verwendet',
  VIEW_ONLY_STOCK='Liegt nur in einem Fach, aus dem nicht bestellt werden kann',
  FOREIGN_OR_UNKNOWN_STOCK='Gegenstand auf dem Server unbekannt – Inventur abwarten',
  OUTBOX_ROW_INVALID='Bestellung unlesbar – bitte neu bestellen',
}
local function reason(e) return ERRORS[e] and A:Tr(ERRORS[e]) or tostring(e or A:Tr('Fehler')) end
local RECENT=3*86400
-- The website does not know the item yet: the order waits for the next bank scan.
local function waitsForScan(e,r) return type(r)=='table' and r.error=='UNKNOWN_ITEM' and time()-(tonumber(e.createdAt) or 0)<RECENT end

local function randomTag()
  local chars='abcdefghijklmnopqrstuvwxyz0123456789'
  local out={}
  for i=1,6 do local n=math.random(1,#chars);out[i]=chars:sub(n,n) end
  return table.concat(out)
end
local function clean(s,max)
  s=tostring(s or ''):gsub('[%c|]','')
  return s:sub(1,max)
end

function A:SubmitCartOrder()
  if not self.db then return end
  local code,err=self:BuildCartTransferCode()
  if not code then return self:Message(err or A:Tr('Bestellung nicht möglich.')) end
  -- No connection to a website: the order goes to a bank manager in game.
  if not self:OrdersViaWebsite() then return self:SubmitGameOrder(code) end
  self.db.orderOutbox=self.db.orderOutbox or {}
  if #self.db.orderOutbox>=MAX_OUTBOX then
    return self:Message(A:Tr('Zu viele Bestellungen warten auf Übertragung. Bitte /reload ausführen und den Companion laufen lassen.'))
  end
  local realm=self:RealmName()
  local name=self:PlayerName() or ''
  local guild,guildRealm
  if self.CurrentGuild then guild,guildRealm=self:CurrentGuild() end
  table.insert(self.db.orderOutbox,{
    clientKey=('ig-%d-%s'):format(time(),randomTag()),
    code=code,character=clean(name..(realm~='' and '-'..realm:gsub('%s','') or ''),80),note='',createdAt=time(),
    guild=guild,guildRealm=guildRealm,urgent=self.orderUrgent and true or nil})
  -- "Urgent" applies to this one order only.
  self.orderUrgent=false
  if BanklordUrgentCheckbox then BanklordUrgentCheckbox:SetChecked(false) end
  if self.BroadcastNewOrder then self:BroadcastNewOrder(name,code) end
  local limit,used=self:WeeklyLimit()
  if limit then
    local pieces=0
    for part in code:sub(5):gmatch('[^|]+') do pieces=pieces+(tonumber(part:match('^%d+,(%d+)')) or 0) end
    if used+pieces>limit then
      self:Message(A:Tr('Hinweis: Damit liegst du über deinem Wochenlimit (%d Stück). Ein Offizier muss die Bestellung freigeben.'):format(limit))
    end
  end
  self.db.localCartDraft={}
  self:Message(A:Tr('Bestellung vorgemerkt. Der Companion überträgt sie nach /reload oder Logout; der Status erscheint danach hier.'))
  if self.RefreshUI then self:RefreshUI() end
  if self.OfferReload then self:OfferReload(A:Tr('Bestellung vorgemerkt. Jetzt an die Bankverwaltung schicken?')) end
end

-- Called once after SavedVariables are loaded: drop queued orders the server has answered.
function A:ReconcileOrderOutbox()
  local st=Banklord_ServerState
  if not self.db or type(st)~='table' then return end
  local known={}
  for _,o in ipairs(type(st.orders)=='table' and st.orders or {}) do
    if type(o)=='table' and type(o.clientKey)=='string' then known[o.clientKey]=o end
  end
  local results=type(st.outbox)=='table' and st.outbox or {}
  self.db.orderFailures=self.db.orderFailures or {}
  local outbox=self.db.orderOutbox or {}
  for _,e in ipairs(outbox) do if type(e)=='table' then e.savedAt=e.savedAt or time();e.loads=(tonumber(e.loads) or 0)+1 end end -- first load after ordering
  for i=#outbox,1,-1 do
    local e=outbox[i]
    local key=type(e)=='table' and e.clientKey
    local r=key and results[key]
    local num=key and (known[key] and known[key].id or type(r)=='table' and r.orderId)
    local wait=type(e)=='table' and key and not num and waitsForScan(e,r)
    if wait and not e.waitScan then
      e.waitScan=true
      self:LaterMessage(A:Tr('Deine Bestellung wartet: Die Website kennt den Gegenstand noch nicht. Bitte einmal die Gildenbank öffnen, den Scan abwarten und /reload eingeben. Sie wird dann von selbst nachgereicht.'))
    end
    if not wait and type(e)=='table' and e.via and (num or type(r)=='table' and r.error) then self:AcceptedOrderAnswered(e,num,r and r.error) end
    if not key then table.remove(outbox,i)
    elseif wait then -- sent again with every upload
    elseif known[key] or (type(r)=='table' and r.orderId) then table.remove(outbox,i)
    elseif type(r)=='table' and type(r.error)=='string' and e.via then table.remove(outbox,i)
    elseif type(r)=='table' and type(r.error)=='string' then
      table.insert(self.db.orderFailures,1,{clientKey=key,error=r.error,createdAt=e.createdAt,code=e.code})
      self:LaterMessage(A:Tr('Deine Bestellung wurde nicht angenommen: %s'):format(reason(r.error)))
      while #self.db.orderFailures>5 do table.remove(self.db.orderFailures) end
      table.remove(outbox,i)
    end
  end
  self.db.orderOutbox=outbox
  -- An order never leaves the list silently: say how it ended and keep it
  -- visible for three days after it was first seen closed.
  local seen=type(self.db.orderSeen)=='table' and self.db.orderSeen or {}
  local now={}
  local origin=self.db.orderOrigin or {}
  for _,o in ipairs(type(st.orders)=='table' and st.orders or {}) do
    if type(o)=='table' and o.id and not origin[o.id] then
      local before=seen[o.id]
      if not A.ORDER_CLOSED[o.status] then now[o.id]='open'
      elseif type(before)=='number' then now[o.id]=before
      elseif before=='open' or time()-(tonumber(o.createdAt) or 0)<RECENT then
        now[o.id]=time()
        if before=='open' then self:LaterMessage(A:Tr('Bestellung #%d: %s'):format(o.id,A:Tr(A.ORDER_STATUS[o.status] or tostring(o.status)))) end
      end
    end
  end
  self.db.orderSeen=now
end
-- Orders of this guild placed on this PC (any character) that the website has
-- not answered yet; stuck = nobody collected them for two minutes or more.
function A:OrdersOnTheWay()
  local n,stuck,scan=0,0,0
  for _,e in ipairs(self.db and self.db.orderOutbox or {}) do
    if type(e)=='table' and not e.via and A.SameGuild(e) then
      n=n+1;if e.waitScan then scan=scan+1 elseif self:OrderStuck(e) then stuck=stuck+1 end
    end
  end
  return n,stuck,scan
end
function A:DropWaitingOrder(key)
  for i,e in ipairs(self.db and self.db.orderOutbox or {}) do if e.clientKey==key then table.remove(self.db.orderOutbox,i);return true end end
end
function A:OrderStuck(e) return type(e.savedAt)=='number' and (self.loadedAt or 0)-e.savedAt>=120 end
-- The chat is not ready while the addon is still loading.
function A:LaterMessage(text)
  if C_Timer and C_Timer.After then C_Timer.After(10,function() A:Message(text) end) else self:Message(text) end
end

function A:DismissOrderFailures()
  if self.db then self.db.orderFailures={} end
end

-- Rows for the "Meine Bestellungen" box: pending, failed, then server orders.
function A:GetOrderOverview()
  local rows,closed={},{}
  self:AddGameOrderRows(rows,closed)
  local origin=self.db and self.db.orderOrigin or {}
  for _,e in ipairs(self.db and self.db.orderOutbox or {}) do if not e.via then
    -- Saved before this load: the Companion has (or is just) uploading it.
    local sent=(tonumber(e.createdAt) or 0)<(self.loadedAt or 0)
    rows[#rows+1]={title=A:Tr('Neu · %s'):format(e.createdAt and date(A:Tr('%d.%m. %H:%M'),e.createdAt) or ''),
      waiting=e.waitScan and e.clientKey or nil,
      status=e.waitScan and '|cffffaa44'..A:Tr('Wartet auf die nächste Inventur')..'|r' or self:OrderStuck(e) and '|cffff7a6a'..A:Tr('Noch nicht abgeholt – läuft der Companion am PC?')..'|r' or sent and '|cff66ccff'..A:Tr('Unterwegs zur Website – Stand kommt beim nächsten Laden')..'|r'
        or '|cffffaa44'..A:Tr('Wartet auf Übertragung (/reload)')..'|r',code=e.code}
  end end
  for _,f in ipairs(self.db and self.db.orderFailures or {}) do
    rows[#rows+1]={title=A:Tr('Nicht angenommen'),status='|cffff7a6a'..reason(f.error)..'|r',failure=true,code=f.code}
  end
  local st=Banklord_ServerState
  local generated=type(st)=='table' and tonumber(st.generatedAt) or 0
  local shipped=self.db and self.db.orderShipped or {}
  local cancelling=self.db and self.db.orderCancelPending or {}
  local showAll=self.db and self.db.showAllOrders;local hidden=0
  local seen=self.db and type(self.db.orderSeen)=='table' and self.db.orderSeen or {}
  for _,o in ipairs(type(st)=='table' and type(st.orders)=='table' and st.orders or {}) do
    if type(o)=='table' and origin[o.id] then -- taken over for a guild mate: not an own order
    elseif type(o)=='table' and (not A.SameGuild or A.SameGuild(o)) and A.ORDER_CLOSED[o.status] and not showAll and not (type(seen[o.id])=='number' and time()-seen[o.id]<RECENT) then
      hidden=hidden+1
    elseif type(o)=='table' and (not A.SameGuild or A.SameGuild(o)) then
      local color=STATUS_COLOR[o.status] or 'ffffff'
      local text=A.ORDER_STATUS[o.status] and A:Tr(A.ORDER_STATUS[o.status]) or tostring(o.status)
      local ship=shipped[o.id]
      if cancelling[o.id] and A.IsCancellable and o.status~='cancelled' and o.status~='fulfilled' then
        color,text='ffaa44',A:Tr('Storno vorgemerkt (/reload)')
      elseif type(ship)=='table' and (ship.at or 0)>generated and o.status~='fulfilled' then
        color,text='5fe88a',ship.part and A:Tr('Teil unterwegs – Briefkasten prüfen') or A:Tr('Unterwegs – Briefkasten prüfen')
      end
      local into=A.ORDER_CLOSED[o.status] and closed or rows
      into[#into+1]={title='#'..tostring(o.id)..' · '..(o.createdAt and date(A:Tr('%d.%m. %H:%M'),o.createdAt) or ''),
        status='|cff'..color..text..'|r',order=o}
    end
  end
  for _,row in ipairs(closed) do rows[#rows+1]=row end -- open orders first
  local stamp=type(st)=='table' and tonumber(st.generatedAt)
  return rows,stamp and date(A:Tr('%d.%m.%Y %H:%M'),stamp) or nil,hidden
end

function A:ShowOrderTooltip(owner,row)
  if not row or type(GameTooltip)~='table' then return end
  GameTooltip:SetOwner(owner,'ANCHOR_LEFT')
  GameTooltip:AddLine(row.title,1,.84,.46)
  GameTooltip:AddLine(row.status,1,1,1,true)
  if row.order then
    for _,l in ipairs(type(row.order.lines)=='table' and row.order.lines or {}) do
      local detail=A:Tr('%d bestellt'):format(l.requested or 0)
      if (l.approved or 0)>0 then detail=detail..A:Tr(' · %d genehmigt'):format(l.approved) end
      if (l.fulfilled or 0)>0 then detail=detail..A:Tr(' · %d ausgegeben'):format(l.fulfilled) end
      GameTooltip:AddDoubleLine(l.name or A:Tr('Item %s'):format(tostring(l.itemId)),detail,.98,.97,.92,.87,.84,.78)
    end
    if A.IsCancellable and A:IsCancellable(row.order) then
      GameTooltip:AddLine(A:Tr('Rechtsklick: Bestellung stornieren.'),.87,.84,.78,true)
    end
  elseif row.code then
    for part in tostring(row.code):sub(5):gmatch('[^|]+') do
      local id,qty=part:match('^(%d+),(%d+),')
      local name=id and type(GetItemInfo)=='function' and GetItemInfo(tonumber(id)) or A:Tr('Item %s'):format(tostring(id))
      GameTooltip:AddDoubleLine(name,A:Tr('%s Stück'):format(qty or '?'),.98,.97,.92,.87,.84,.78)
    end
    if row.failure then GameTooltip:AddLine(A:Tr('Rechtsklick in der Liste entfernt die Meldungen.'),.87,.84,.78,true) end
    if row.waiting then GameTooltip:AddLine(A:Tr('Rechtsklick: Bestellung zurückziehen.'),.87,.84,.78,true) end
    if row.game then GameTooltip:AddLine(A:Tr(row.open and 'Rechtsklick: Bestellung zurückziehen.' or 'Rechtsklick: aus der Liste entfernen.'),.87,.84,.78,true) end
  elseif row.failure then
    GameTooltip:AddLine(A:Tr('Rechtsklick in der Liste entfernt die Meldungen.'),.87,.84,.78,true)
  end
  GameTooltip:Show()
end

-- Weekly piece limit of this player's role (guild rule), or nil when unlimited.
-- used also counts orders still waiting for upload.
function A:WeeklyLimit()
  local r=self.GuildRules and self:GuildRules()
  local limit=r and tonumber(r.weeklyLimit) or 0
  if limit<=0 then return nil end
  local used=tonumber(r.weeklyUsed) or 0
  for _,e in ipairs(self.db and self.db.orderOutbox or {}) do if not e.via then
    for part in tostring(e.code or ''):sub(5):gmatch('[^|]+') do used=used+(tonumber(part:match('^%d+,(%d+)')) or 0) end
  end end
  return limit,used
end

-- Wanted board ("Gesuche") ----------------------------------------------------
-- The website keeps the list; actions wait in BanklordDB.wantedOutbox until the
-- Companion has uploaded them. Waiting actions are already shown in the list.
local WANTED_ERRORS={
  INVALID_WANTED_ITEM='Gegenstand nicht erkannt',INVALID_QUANTITY='Ungültige Menge',WANTED_LIMIT='Zu viele offene Gesuche (höchstens 20)',
  WANTED_TAKEN='Dafür farmt schon jemand die ganze Menge',WANTED_CLOSED='Das Gesuch ist schon erledigt',WANTED_OWN='Das ist dein eigenes Gesuch',
  WANTED_NOT_CLAIMED='Du hast das Gesuch nicht übernommen',WANTED_NOT_FOUND='Das Gesuch gibt es nicht mehr',FORBIDDEN='Keine Berechtigung in dieser Gilde',
}
local function wantedBox() A.db.wantedOutbox=A.db.wantedOutbox or {};return A.db.wantedOutbox end
local function serverWanted()
  local st=Banklord_ServerState
  return type(st)=='table' and type(st.wanted)=='table' and st.wanted or nil
end
-- False until a Companion that knows the board has written its first state.
function A:WantedReady() return serverWanted()~=nil end

function A:QueueWanted(row)
  if not self.db then return end
  local box=wantedBox()
  if #box>=40 then self:Message(A:Tr('Zu viele Änderungen warten auf Übertragung. Bitte /reload ausführen.'));return end
  local guild,realm
  if self.CurrentGuild then guild,realm=self:CurrentGuild() end
  if not guild then self:Message(A:Tr('Du bist in keiner Gilde.'));return end
  -- A second decision about the same share replaces the waiting one.
  if row.action=='claim' then
    for i=#box,1,-1 do if box[i].id==row.id and box[i].action=='claim' and (box[i].createdAt or 0)>=(self.loadedAt or 0) then table.remove(box,i) end end
  end
  row.key=('wa-%d-%s'):format(time(),randomTag());row.guild,row.guildRealm,row.createdAt=guild,realm,time()
  box[#box+1]=row
  if self.RefreshUI then self:RefreshUI() end
  return true
end

function A:CreateWanted(name,quantity,note,itemId,bank)
  name=clean(name,120):gsub('^%s+',''):gsub('%s+$','')
  -- Never end in the middle of an umlaut.
  name=name:gsub('[\192-\255][\128-\191]*$',function(s) local b=s:byte();local need=b>=240 and 4 or b>=224 and 3 or 2;return #s==need and s or '' end)
  note=clean(note,200):gsub('[\192-\255][\128-\191]*$',function(s) local b=s:byte();local need=b>=240 and 4 or b>=224 and 3 or 2;return #s==need and s or '' end)
  quantity=tonumber(quantity)
  if #name<2 then self:Message(A:Tr('Bitte einen Gegenstand eintragen.'));return end
  if not quantity or quantity<1 or quantity>100000 or quantity%1~=0 then self:Message(A:Tr('Bitte eine Menge zwischen 1 und 100000 eintragen.'));return end
  if not self:QueueWanted({action='create',name=name,quantity=quantity,note=note,itemId=itemId,bank=bank and true or nil}) then return end
  self:Message(A:Tr('Gesuch vorgemerkt: %d× %s. Nach /reload sieht es die Gilde.'):format(quantity,name))
  if self.OfferReload then self:OfferReload(A:Tr('Gesuch vorgemerkt. Jetzt an die Gilde schicken?')) end
  return true
end
function A:ClaimWanted(w,quantity)
  quantity=tonumber(quantity)
  local free=w.quantity-w.claimed
  if not quantity or quantity<1 or quantity%1~=0 then self:Message(A:Tr('Bitte eine gültige Menge eintragen.'));return end
  if free<1 then self:Message(A:Tr('Dafür farmt schon jemand die ganze Menge'));return end
  quantity=math.min(quantity,free)
  if self:QueueWanted({action='claim',id=w.id,quantity=w.myClaim+quantity}) then
    self:Message(A:Tr('Du farmst jetzt %d× %s. Nach /reload sieht es die Gilde.'):format(quantity,w.name));return true
  end
end
function A:DropWanted(w) return self:QueueWanted({action='claim',id=w.id,quantity=0}) end
function A:DeliverWanted(w)
  if self:QueueWanted({action='deliver',id=w.id}) then self:Message(A:Tr('Danke! Die Abgabe wird nach /reload übertragen.'));return true end
end
function A:CloseWanted(w) return self:QueueWanted({action='close',id=w.id}) end

-- Server list plus everything still waiting for upload.
function A:WantedList()
  local rows,byId={},{}
  for _,w in ipairs(serverWanted() or {}) do
    if type(w)=='table' and tonumber(w.id) and (not A.SameGuild or A.SameGuild(w)) then
      local c={};for k,v in pairs(w) do c[k]=v end
      for _,k in ipairs({'quantity','claimed','delivered','myClaim','myDelivered','inBank','itemId'}) do c[k]=tonumber(c[k]) or 0 end
      c.name=tostring(c.name or '?');rows[#rows+1]=c;byId[c.id]=c
    end
  end
  local waiting={}
  for _,e in ipairs(self.db and self.db.wantedOutbox or {}) do
    if type(e)=='table' and (not A.SameGuild or A.SameGuild(e)) then
      local w=byId[e.id]
      if e.action=='create' then
        waiting[#waiting+1]={name=tostring(e.name),itemId=tonumber(e.itemId) or 0,quantity=tonumber(e.quantity) or 0,note=e.note or '',own=true,bank=e.bank,status='open',
          claimed=0,delivered=0,myClaim=0,myDelivered=0,inBank=0,requester='',farmers='',pending=true}
      elseif w and e.action=='claim' then
        local n=math.max(tonumber(e.quantity) or 0,w.myDelivered);w.claimed=w.claimed-w.myClaim+n;w.myClaim=n;w.pending=true
      elseif w and e.action=='deliver' then
        w.delivered=w.delivered-w.myDelivered+w.myClaim;w.myDelivered=w.myClaim;w.pending=true
        if w.delivered>=w.quantity then w.status='done' end
      elseif w and e.action=='close' then w.status='closed';w.pending=true end
    end
  end
  local out={}
  for _,w in ipairs(waiting) do out[#out+1]=w end
  for _,w in ipairs(rows) do if w.status=='open' or w.own and w.status=='done' then out[#out+1]=w end end
  -- What I farm and what I asked for comes first.
  local function rank(w) return w.pending and w.id==nil and 0 or w.myClaim>w.myDelivered and 1 or w.own and 2 or w.claimed<w.quantity and 3 or 4 end
  for i,w in ipairs(out) do w.order=i end
  table.sort(out,function(a,b) local x,y=rank(a),rank(b);if x~=y then return x<y end;return a.order<b.order end)
  return out
end

-- After login: drop answered actions, say what went wrong, tell the requester who farms.
function A:ReconcileWanted()
  if not self.db then return end
  local st=type(Banklord_ServerState)=='table' and Banklord_ServerState or {}
  local results=type(st.wantedResults)=='table' and st.wantedResults or {}
  local keep={}
  for _,row in ipairs(wantedBox()) do
    local r=type(row)=='table' and results[row.key]
    if type(row)~='table' or not row.key then -- drop broken rows
    elseif type(r)~='table' then
      -- The answer file may already be newer than one missed answer: keep at most 14 days.
      if time()-(tonumber(row.createdAt) or 0)<14*86400 then keep[#keep+1]=row end
    elseif r.error and r.error~='unknown' then
      self:Message(A:Tr('Gesuch konnte nicht gebucht werden: %s'):format(WANTED_ERRORS[r.error] and A:Tr(WANTED_ERRORS[r.error]) or tostring(r.error)))
    end
  end
  self.db.wantedOutbox=keep
  local seen=type(self.db.wantedSeen)=='table' and self.db.wantedSeen or {}
  local now,news={},{}
  for _,w in ipairs(serverWanted() or {}) do
    if type(w)=='table' and w.own and w.id then
      local mark=(w.status=='done' and 'done:' or 'open:')..tostring(w.claimed)..':'..tostring(w.delivered)
      now[w.id]=mark
      if seen[w.id]~=mark and (tonumber(w.claimed) or 0)>0 then
        news[#news+1]=w.status=='done' and A:Tr('Dein Gesuch ist erfüllt: %s'):format(tostring(w.name))
          or A:Tr('Für dein Gesuch %s farmt: %s'):format(tostring(w.name),tostring(w.farmers or ''))
      end
    end
  end
  self.db.wantedSeen=now
  if #news>0 and C_Timer then C_Timer.After(10,function() for i=1,math.min(4,#news) do A:Message(news[i]) end end) end
end

-- "Wanted" line in item tooltips, so farmers notice it while looting.
-- Matched by item id, else by name (requests typed on the website).
local wantedCache={}
function A:WantedFor(itemId)
  local list=serverWanted()
  if not itemId or not list then return end
  if wantedCache.list~=list then wantedCache.list,wantedCache.ids,wantedCache.names=list,{},{}
    for _,w in ipairs(list) do
      if type(w)=='table' and w.status=='open' and (not A.SameGuild or A.SameGuild(w)) then
        local id=tonumber(w.itemId) or 0
        local map,key=wantedCache.names,tostring(w.name):lower()
        if id>0 then map,key=wantedCache.ids,id end
        map[key]=map[key] or {};table.insert(map[key],w)
      end
    end
  end
  local hit=wantedCache.ids[itemId]
  if not hit and next(wantedCache.names) and type(GetItemInfo)=='function' then
    local name=GetItemInfo(itemId)
    hit=type(name)=='string' and wantedCache.names[name:lower()] or nil
  end
  return hit
end

-- Orders without website ------------------------------------------------------
-- The order goes from addon to addon to a bank manager who is online, who
-- accepts or declines it with one click. In a guild with website the accepted
-- order is created there, otherwise it is handled completely in game. Nobody has
-- to be online at the same time: everything waits and is repeated until the
-- other side has confirmed it.
--   W|1 (guild) "which manager is there?"     M|1 (whisper) "I am"
--   P|message|part|parts|text (whisper)       K|message (whisper) "received"
-- Texts: O|order|urgent|code   X|order (withdrawn)   R|order|state|number
do
  local PREFIX='BLORDER1'
  local PART,MAX_PARTS=190,30
  local KEEP=14*86400
  local MAX_OWN,MAX_REQUESTS,MAX_PER_PLAYER=10,30,5
  local parts,shown,lastReply,searchAt,box={},{},{},0,nil
  local function now() return (GetServerTime and GetServerTime()) or time() end
  local function store(name) A.db[name]=type(A.db[name])=='table' and A.db[name] or {};return A.db[name] end
  local function newId() return ('%d%05d'):format(now(),math.random(0,99999)) end
  local function short(n) return A:PlainName(n) end
  local function meKey() return tostring(A:PlayerName() or '?')..'-'..tostring(A:RealmName() or ''):gsub('%s','') end
  local function inCombat() return InCombatLockdown and InCombatLockdown() and true or false end
  local function refresh() if A.RefreshUI then A:RefreshUI() end end

  function A:OrdersViaWebsite()
    local g,r=self:CurrentGuild()
    if not g or self:ConnectionFor(g,r) then return true end
    local st=Banklord_ServerState
    return type(st)=='table' and st.generatedAt~=nil and type(st.connections)~='table' -- older Companion
  end
  local function find(oid) for _,o in ipairs(store('gameOrders')) do if o.id==oid then return o end end end

  -- Reliable delivery ---------------------------------------------------------
  local function due(m) return m.last==0 or now()-m.last>=math.min(1800,30*2^math.min(6,m.tries)) end
  local function transmit(m)
    m.last,m.tries=now(),m.tries+1
    local total=math.ceil(#m.body/PART)
    for i=1,total do A:CommSend(PREFIX,('P|%s|%d|%d|%s'):format(m.mid,i,total,m.body:sub((i-1)*PART+1,i*PART)),'WHISPER',m.to,nil,{ttl=60}) end
  end
  local function drop(test) local list=store('gameMail');for i=#list,1,-1 do if test(list[i]) then table.remove(list,i) end end end
  local function post(to,oid,body)
    local kind=body:sub(1,1)
    -- Only the latest answer about an order matters.
    drop(function(m) return m.oid==oid and m.body:sub(1,1)==kind end)
    local m={mid=newId(),to=to,oid=oid,body=body,at=now(),tries=0,last=0}
    table.insert(store('gameMail'),m)
    if A:GuildMemberOnline(to)~=false then transmit(m) end
  end
  -- Back to the queue: another manager gets it, the first one is told.
  local function reassign(o)
    local old=o.to
    drop(function(m) return m.oid==o.id end)
    o.to,o.by,o.status=nil,nil,'waiting'
    if old then post(old,o.id,'X|'..o.id) end
  end
  local function search()
    if now()-searchAt<20 then return end
    searchAt=now()
    A:CommGuild(PREFIX,'W|1',nil,{ttl=20})
  end

  -- Member --------------------------------------------------------------------
  function A:SubmitGameOrder(code)
    if self:IsBankManager() then return self:Message(A:Tr('Du verwaltest die Bank selbst. Nimm dir die Gegenstände direkt aus der Gildenbank.')) end
    if self:IsTrialAccount() then return self:Message(A:Tr('Mit einem Testkonto lässt WoW keine Addon-Nachrichten zu. Bitte frag eure Bankverwaltung im Gildenchat.')) end
    if not self:ValidOrderCode(code) then return self:Message(A:Tr('Bestellung nicht möglich.')) end
    local list,open=store('gameOrders'),0
    for _,o in ipairs(list) do if o.open then open=open+1 end end
    if open>=MAX_OWN then return self:Message(A:Tr('Du hast schon %d offene Bestellungen. Bitte warte, bis eine erledigt ist.'):format(open)) end
    local g,r=self:CurrentGuild()
    table.insert(list,1,{id=newId(),code=code,at=time(),urgent=self.orderUrgent and true or nil,guild=g,guildRealm=r,character=meKey(),status='waiting',open=true})
    self.orderUrgent=false
    if BanklordUrgentCheckbox then BanklordUrgentCheckbox:SetChecked(false) end
    self.db.localCartDraft={}
    self:Message(A:Tr('Bestellung gespeichert. Sie geht von selbst an die nächste Bankverwaltung, die online ist.'))
    searchAt=0;search();refresh()
  end
  local STATUS={
    waiting={'Wartet, bis eine Bankverwaltung online ist','ffaa44'},sending={'Wird an %s übertragen','66ccff'},
    asked={'Bei %s, wartet auf Antwort','ffd28c'},accepted={'Angenommen von %s','5fe88a'},partly={'Teil unterwegs – Briefkasten prüfen','5fe88a'},
    shipped={'Unterwegs – Briefkasten prüfen','5fe88a'},declined={'Abgelehnt von %s','ff7a6a'},failed={'Nicht möglich, bitte neu bestellen','ff7a6a'},withdrawn={'Zurückgezogen','bdb6a6'}}
  function A:AddGameOrderRows(rows,closed)
    if not self.db then return end
    for _,o in ipairs(store('gameOrders')) do
      if A.SameGuild(o) and (o.open or self.db.showAllOrders or time()-(o.changed or o.at)<3*86400) then
        local s=STATUS[o.status] or STATUS.waiting
        local label=A:Tr(s[1]);if label:find('%s',1,true) then label=label:format(o.by or '?') end
        local into=o.open and rows or closed
        into[#into+1]={title=(o.num and '#'..o.num or A:Tr('Bestellung'))..' · '..date(A:Tr('%d.%m. %H:%M'),o.at),status='|cff'..s[2]..label..'|r',code=o.code,game=o.id,open=o.open}
      end
    end
  end
  function A:CancelGameOrder(oid)
    local o=find(oid);if not o then return end
    if not o.open then
      for i,x in ipairs(store('gameOrders')) do if x==o then table.remove(store('gameOrders'),i);break end end
      return refresh()
    end
    self:Confirm(A:Tr('Bestellung zurückziehen?\n\nBereits verschickte Gegenstände bleiben bei dir.'),function()
      if not o.open then return end
      drop(function(m) return m.oid==oid end)
      o.status,o.open,o.changed='withdrawn',false,time()
      if o.to then post(o.to,oid,'X|'..oid) end
      refresh()
    end)
  end
  function A:MarkGameOrder(num,status,by)
    for _,o in ipairs(self.db and store('gameOrders') or {}) do
      if o.num==num and A.SameGuild(o) then o.status,o.by,o.changed,o.open=status,by,time(),status=='partly' end
    end
  end
  local ANSWER={A='accepted',N='declined',S='shipped',T='partly',F='failed'}
  local TELL={accepted='%s hat deine Bestellung angenommen. Du bekommst alles per Post.',declined='%s hat deine Bestellung abgelehnt.',
    shipped='Deine Bestellung ist unterwegs (von %s). Schau in deinen Briefkasten.',partly='Ein Teil deiner Bestellung ist unterwegs (von %s). Schau in deinen Briefkasten – der Rest folgt.',
    failed='Die Bestellung bei %s war nicht möglich. Bitte lege die Gegenstände noch einmal in den Warenkorb.'}
  local function answered(sender,oid,code,num)
    local o=find(oid);if not o then return end
    if o.status=='withdrawn' then if code=='A' then post(sender,oid,'X|'..oid) end return end
    if code=='B' then if o.to==sender then reassign(o);search() end return end
    local status=ANSWER[code];if not status then return end
    if num>0 then o.num=num end
    if status=='accepted' and (o.status=='accepted' or o.status=='shipped' or o.status=='partly') then return end
    o.status,o.by,o.to,o.changed=status,short(sender),sender,time()
    o.open=status=='accepted' or status=='partly'
    A:Alert(A:Tr(TELL[status]):format(o.by))
  end

  -- Bank manager --------------------------------------------------------------
  -- Accepted here, but the website has not answered yet: no number, not in the list.
  function A:AcceptedOnTheWay()
    local n=0
    for _,e in ipairs(self.db and self.db.orderOutbox or {}) do if e.via and A.SameGuild(e) then n=n+1 end end
    return n
  end
  function A:OrderRequests()
    local out={}
    for _,q in ipairs(self.db and store('orderRequests') or {}) do if A.SameGuild(q) then out[#out+1]=q end end
    return out
  end
  local function removeRequest(oid)
    for i,q in ipairs(store('orderRequests')) do if q.id==oid then table.remove(store('orderRequests'),i);return q end end
  end
  local function eachLine(code)
    return tostring(code):sub(5):gmatch('(%d+),(%d+),(item:[%d:%-]+)')
  end
  local function lineName(id,key)
    local scan=A:CurrentStock()
    for _,item in ipairs(scan and scan.items or {}) do
      if item.itemKey==key then
        local link=item.itemLink or (A.StockItemLink and A:StockItemLink(item))
        local name=type(link)=='string' and link:match('|h%[([^%]]+)%]')
        if name then return name,item.count end
        return (GetItemInfo(tonumber(id))) or A:Tr('Item %s'):format(id),item.count
      end
    end
    return (GetItemInfo(tonumber(id))) or A:Tr('Item %s'):format(id),0
  end
  -- Tells the member about an order that came from the game; false for others.
  function A:ReplyToOrder(number,code)
    local from=self.db and store('orderOrigin')[number]
    if not from then return false end
    post(from.to,from.oid,('R|%s|%s|%d'):format(from.oid,code,number))
    return true
  end
  -- The website has answered for an order accepted here.
  function A:AcceptedOrderAnswered(e,number,err)
    local from=store('viaOrders')[e.clientKey];if not from then return end
    store('viaOrders')[e.clientKey]=nil
    if number then
      store('orderOrigin')[number]={oid=from.oid,to=from.to,at=now()}
      post(from.to,from.oid,('R|%s|A|%d'):format(from.oid,number))
    else
      post(from.to,from.oid,('R|%s|F|0'):format(from.oid))
      self:LaterMessage(A:Tr('Die Bestellung von %s konnte nicht angelegt werden: %s'):format(short(from.to),reason(err)))
    end
  end
  function A:AcceptOrderRequest(oid)
    local q
    for _,x in ipairs(self:OrderRequests()) do if x.id==oid then q=x end end
    if not q then return end
    local g,r=self:CurrentGuild()
    if self:ConnectionFor(g,r) then
      self.db.orderOutbox=self.db.orderOutbox or {}
      if #self.db.orderOutbox>=MAX_OUTBOX then return self:Message(A:Tr('Zu viele Bestellungen warten auf Übertragung. Bitte /reload ausführen und den Companion laufen lassen.')) end
      local key=('ig-%d-%s'):format(time(),randomTag())
      table.insert(self.db.orderOutbox,{clientKey=key,code=q.code,character=clean(q.character,80),note='',createdAt=time(),guild=g,guildRealm=r,urgent=q.urgent,via=true})
      store('viaOrders')[key]={oid=oid,to=q.from,at=now()}
      post(q.from,oid,('R|%s|A|0'):format(oid))
      removeRequest(oid)
      if #self:OrderRequests()==0 then self:OfferReload(A:Tr('Bestellung angenommen. Jetzt an die Website übertragen, damit du sie ausgeben kannst?')) end
    else
      local id;repeat id=math.random(100000,999999) until not self:LocalOrder(id) and not store('manageSent')[id]
      local lines={}
      for item,qty,key in eachLine(q.code) do lines[#lines+1]={itemId=tonumber(item),qty=tonumber(qty),name=(lineName(item,key))} end
      table.insert(store('localOrders'),{id=id,recipient=q.character,requester=q.character,lines=lines,urgent=q.urgent,createdAt=q.at,guild=g,guildRealm=r})
      store('orderOrigin')[id]={oid=oid,to=q.from,at=now()}
      store('manageSeen')[id]=true
      self:ReplyToOrder(id,'A')
      removeRequest(oid)
      self:Message(A:Tr('Bestellung #%d von %s angenommen. Öffne die Gildenbank, um sie zu entnehmen.'):format(id,short(q.from)))
    end
    if self.UpdateMinimapBadge then self:UpdateMinimapBadge() end
    refresh()
  end
  function A:DeclineOrderRequest(oid)
    local q=removeRequest(oid);if not q then return end
    post(q.from,oid,('R|%s|N|0'):format(oid))
    if self.UpdateMinimapBadge then self:UpdateMinimapBadge() end
    refresh()
  end
  function A:ShowOrderRequest()
    local list=self:OrderRequests();local q=list[1]
    if not q then if box then box:Hide() end return end
    if not box then
      box=self:BuildDialog('BanklordOrderRequest')
      local function button(caption,point,x,fn)
        local b=CreateFrame('Button',nil,box,'UIPanelButtonTemplate');b:SetSize(112,24);b:SetPoint(point,x,18);b:SetText(A:Tr(caption))
        b:SetScript('OnClick',function() local oid=box.oid;box:Hide();if fn then fn(oid);if #A:OrderRequests()>0 then A:ShowOrderRequest() end end end)
      end
      box.no:Hide()
      button('Annehmen','BOTTOMLEFT',22,function(oid) A:AcceptOrderRequest(oid) end)
      button('Ablehnen','BOTTOM',0,function(oid) A:DeclineOrderRequest(oid) end)
      button('Später','BOTTOMRIGHT',-22)
      if type(UISpecialFrames)=='table' then table.insert(UISpecialFrames,'BanklordOrderRequest') end
    end
    box.oid=q.id
    local out,n={},0
    for item,qty,key in eachLine(q.code) do
      n=n+1
      if n<=8 then local name,have=lineName(item,key);out[n]=A:Tr('%s× %s (in der Bank: %d)'):format(qty,name,have) end
    end
    if n>8 then out[9]=A:Tr('… und %d weitere'):format(n-8) end
    box:SetSize(400,130+#out*15)
    box.text:SetText((q.urgent and '|cffff6060'..A:Tr('Dringend')..'|r\n' or '')..A:Tr('%s möchte bestellen:'):format(short(q.from))..'\n\n'..table.concat(out,'\n')..(#list>1 and '\n\n'..A:Tr('Noch %d weitere Anfragen'):format(#list-1) or ''))
    if #list>1 then box:SetSize(400,160+#out*15) end
    box:Show()
  end
  local function announceRequests()
    local fresh
    for _,q in ipairs(A:OrderRequests()) do if not shown[q.id] then fresh=true end end
    if not fresh or inCombat() then return end
    for _,q in ipairs(A:OrderRequests()) do shown[q.id]=true end
    A:ShowOrderRequest()
  end
  local function requested(sender,oid,urgent,code)
    if not A:IsBankManager() then return post(sender,oid,('R|%s|B|0'):format(oid)) end
    for _,from in pairs(store('orderOrigin')) do if from.oid==oid then return end end
    for _,from in pairs(store('viaOrders')) do if from.oid==oid then return end end
    local list,mine=store('orderRequests'),0
    for _,q in ipairs(list) do if q.id==oid then return end;if q.from==sender then mine=mine+1 end end
    if #list>=MAX_REQUESTS or mine>=MAX_PER_PLAYER or not A:ValidOrderCode(code) then return post(sender,oid,('R|%s|F|0'):format(oid)) end
    local g,r=A:CurrentGuild()
    list[#list+1]={id=oid,from=sender,character=A:RosterMember(sender) or sender,code=code,urgent=urgent or nil,at=time(),guild=g,guildRealm=r}
    A:Alert(A:Tr('Neue Bestellanfrage von %s.'):format(short(sender)))
    if A.UpdateMinimapBadge then A:UpdateMinimapBadge(true) end
    announceRequests()
  end
  local function withdrawn(sender,oid)
    local q=removeRequest(oid)
    if q then if box and box.oid==oid then box:Hide() end return A:Message(A:Tr('%s hat eine Bestellung zurückgezogen.'):format(short(sender))) end
    for key,from in pairs(store('viaOrders')) do
      if from.oid==oid then
        for i,e in ipairs(A.db.orderOutbox or {}) do
          -- Not saved yet: nothing has reached the website.
          if e.clientKey==key and (e.createdAt or 0)>=(A.loadedAt or 0) then
            table.remove(A.db.orderOutbox,i);store('viaOrders')[key]=nil
            return A:Message(A:Tr('%s hat eine Bestellung zurückgezogen.'):format(short(sender)))
          end
        end
      end
    end
    for number,from in pairs(store('orderOrigin')) do
      if from.oid==oid then
        local o=A:LocalOrder(number)
        if o and not o.closed and not store('manageTaken')[number] and not store('manageProgress')[number] then
          o.closed=time();return A:Message(A:Tr('%s hat Bestellung #%d zurückgezogen.'):format(short(sender),number))
        end
        if not store('manageSent')[number] then A:Message(A:Tr('%s möchte Bestellung #%d nicht mehr. Bitte lehne sie unter „Aufträge“ ab.'):format(short(sender),number)) end
      end
    end
  end

  -- Messages --------------------------------------------------------------------
  function A:ReceiveOrderMessage(prefix,payload,channel,sender)
    if prefix~=PREFIX or type(payload)~='string' or type(sender)~='string' or #payload>255 or not self.db then return end
    if channel=='GUILD' then
      if payload~='W|1' or not self:IsBankManager() or short(sender):lower()==short(self:PlayerName()):lower() then return end
      if lastReply[sender] and now()-lastReply[sender]<15 then return end
      lastReply[sender]=now()
      if C_Timer then C_Timer.After(math.random()*2,function() A:CommSend(PREFIX,'M|1','WHISPER',sender,nil,{ttl=20}) end) end
      return
    end
    if channel~='WHISPER' then return end
    -- The sender name is set by the game server; only members of this guild count.
    -- Without roster nothing is confirmed and the other side simply tries again.
    if not self:RosterMember(sender) then return end
    if payload=='M|1' then
      for _,o in ipairs(store('gameOrders')) do
        if o.open and o.status=='waiting' and o.character==meKey() and A.SameGuild(o) then
          o.status,o.to,o.by='sending',sender,short(sender)
          post(sender,o.id,('O|%s|%d|%s'):format(o.id,o.urgent and 1 or 0,o.code))
        end
      end
      return refresh()
    end
    local acked=payload:match('^K|(%d+)$')
    if acked then
      for i,m in ipairs(store('gameMail')) do
        if m.mid==acked and m.to==sender then
          table.remove(store('gameMail'),i)
          local o=m.body:sub(1,1)=='O' and find(m.oid)
          if o and o.status=='sending' then o.status='asked';refresh() end
          return
        end
      end
      return
    end
    local mid,i,total,chunk=payload:match('^P|(%d+)|(%d+)|(%d+)|(.+)$')
    i,total=tonumber(i),tonumber(total)
    if not mid or #mid>20 or total<1 or total>MAX_PARTS or i<1 or i>total or #chunk>PART then return end
    local got=store('gameGot')
    if not got[mid] then
      local key=sender..mid
      if not parts[key] then
        local n=0;for k,s in pairs(parts) do if now()-s.at>300 then parts[k]=nil else n=n+1 end end
        if n>=20 then return end
        parts[key]={at=now(),n=0}
      end
      local s=parts[key]
      if not s[i] then s[i]=chunk;s.n=s.n+1 end
      if s.n<total then return end
      parts[key]=nil;got[mid]=now()
      local body=table.concat(s,'',1,total)
      local oid,urgent,code=body:match('^O|(%d+)|([01])|(.+)$')
      if oid then requested(sender,oid,urgent=='1',code)
      elseif body:match('^X|%d+$') then withdrawn(sender,body:sub(3))
      else
        local about,answer,number=body:match('^R|(%d+)|(%u)|(%d+)$')
        if about then answered(sender,about,answer,tonumber(number)) end
      end
      refresh()
    end
    self:CommSend(PREFIX,'K|'..mid,'WHISPER',sender)
  end

  function A:OrderTick()
    if not self.db or not (IsInGuild and IsInGuild()) then return end
    local waiting=false
    for _,o in ipairs(store('gameOrders')) do
      if o.open and o.character==meKey() and A.SameGuild(o) then
        if o.status=='sending' then
          for _,m in ipairs(store('gameMail')) do
            if m.oid==o.id and m.body:sub(1,1)=='O' and (m.tries>=4 or self:GuildMemberOnline(m.to)==false) then reassign(o);break end
          end
        end
        if o.status=='waiting' then waiting=true end
      end
    end
    drop(function(m) return now()-m.at>KEEP end)
    for _,m in ipairs(store('gameMail')) do if due(m) and self:GuildMemberOnline(m.to)~=false then transmit(m) end end
    if waiting then search() end
    announceRequests()
  end
  function A:InitGameOrders()
    local reg=(C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
    if reg then pcall(reg,PREFIX) end
    for k,at in pairs(store('gameGot')) do if now()-at>2*KEEP then store('gameGot')[k]=nil end end
    for _,name in ipairs({'orderOrigin','viaOrders'}) do for k,v in pairs(store(name)) do if now()-(v.at or 0)>60*86400 then store(name)[k]=nil end end end
    local function prune(list,old) for i=#list,1,-1 do if old(list[i]) then table.remove(list,i) end end end
    prune(store('localOrders'),function(o) return o.closed and time()-o.closed>7*86400 end)
    prune(store('gameOrders'),function(o) return time()-(o.changed or o.at)>(o.open and 60 or 14)*86400 end)
    prune(store('orderRequests'),function(q) return time()-q.at>30*86400 end)
    if self.orderTimer or not (C_Timer and C_Timer.After) then return end
    self.orderTimer=true
    local function again() A:OrderTick();C_Timer.After(60,again) end
    C_Timer.After(20,again)
  end
end
