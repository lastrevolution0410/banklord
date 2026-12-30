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
}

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
  -- Nobody would ever pick the order up here: hand the cart to a bank manager instead.
  if self:CurrentGuild() and not self:HasCompanion() then return self:HandOverCart() end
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
  for i=#outbox,1,-1 do
    local e=outbox[i]
    local key=type(e)=='table' and e.clientKey
    local r=key and results[key]
    if not key then table.remove(outbox,i)
    elseif known[key] or (type(r)=='table' and r.orderId) then table.remove(outbox,i)
    elseif type(r)=='table' and type(r.error)=='string' then
      table.insert(self.db.orderFailures,1,{clientKey=key,error=r.error,createdAt=e.createdAt})
      while #self.db.orderFailures>5 do table.remove(self.db.orderFailures) end
      table.remove(outbox,i)
    end
  end
  self.db.orderOutbox=outbox
end

function A:DismissOrderFailures()
  if self.db then self.db.orderFailures={} end
end

-- Rows for the "Meine Bestellungen" box: pending, failed, then server orders.
function A:GetOrderOverview()
  local rows={}
  for _,e in ipairs(self.db and self.db.orderOutbox or {}) do
    -- Saved before this load: the Companion has (or is just) uploading it.
    local sent=(tonumber(e.createdAt) or 0)<(self.loadedAt or 0)
    rows[#rows+1]={title=A:Tr('Neu · %s'):format(e.createdAt and date(A:Tr('%d.%m. %H:%M'),e.createdAt) or ''),
      status=sent and '|cff66ccff'..A:Tr('Unterwegs zur Website – Stand kommt beim nächsten Laden')..'|r'
        or '|cffffaa44'..A:Tr('Wartet auf Übertragung (/reload)')..'|r',code=e.code}
  end
  for _,f in ipairs(self.db and self.db.orderFailures or {}) do
    rows[#rows+1]={title=A:Tr('Nicht angenommen'),status='|cffff7a6a'..(ERRORS[f.error] and A:Tr(ERRORS[f.error]) or f.error or A:Tr('Fehler'))..'|r',failure=true}
  end
  local st=Banklord_ServerState
  local generated=type(st)=='table' and tonumber(st.generatedAt) or 0
  local shipped=self.db and self.db.orderShipped or {}
  local cancelling=self.db and self.db.orderCancelPending or {}
  local showAll=self.db and self.db.showAllOrders;local hidden=0
  for _,o in ipairs(type(st)=='table' and type(st.orders)=='table' and st.orders or {}) do
    if type(o)=='table' and (not A.SameGuild or A.SameGuild(o)) and A.ORDER_CLOSED[o.status] and not showAll then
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
      rows[#rows+1]={title='#'..tostring(o.id)..' · '..(o.createdAt and date(A:Tr('%d.%m. %H:%M'),o.createdAt) or ''),
        status='|cff'..color..text..'|r',order=o}
    end
  end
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
  for _,e in ipairs(self.db and self.db.orderOutbox or {}) do
    for part in tostring(e.code or ''):sub(5):gmatch('[^|]+') do used=used+(tonumber(part:match('^%d+,(%d+)')) or 0) end
  end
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
