-- Local catalog and cart draft: entirely independent from Baganator.
-- NO server submission is implied; an in-game order is NOT confirmed until the server ACKs it.
local A=Banklord

local function latest(self) return self.db and self:CurrentStock() or nil end
local function cleanName(link)
  if type(link)=='table' then link=A:StockItemLink(link) end
  return (type(link)=='string' and link:match('|h%[([^%]]+)%]|h')) or A:Tr('Unbekannter Gegenstand')
end
function A:SearchLocalItems(query)
  local scan=latest(self)
  if not scan then self:Message(A:Tr('Noch keine Inventur. /banklord scan bei der Gildenbank ausführen.'));return {} end
  local found={};query=tostring(query or ''):lower()
  for _,item in ipairs(scan.items or {}) do
    local name=cleanName(item)
    if name:lower():find(query,1,true) or tostring(item.itemID)==query or query=='' then
      found[#found+1]={id=item.itemID,name=name,count=item.count,key=item.itemKey,itemLink=item.itemLink}
    end
  end
  table.sort(found,function(a,b) return a.name < b.name end)
  self:Message(A:Tr('Gildenbank: %d Treffer, Stand %s'):format(#found,(date and date(A:Tr('%d.%m.%Y %H:%M'),scan.capturedAt) or tostring(scan.capturedAt))))
  for n=1,math.min(15,#found) do
    local item=found[n];self:Message(A:Tr('%s · %s · zuletzt %s Stück'):format(tostring(item.id),item.name,tostring(item.count)))
  end
  if #found>15 then self:Message(A:Tr('Nur die ersten 15 Treffer. Suche bitte eingrenzen.')) end
  return found
end
-- Guild rules from the website for the current guild (view-only tabs, limits).
function A:GuildRules()
  local st=Banklord_ServerState
  for _,r in ipairs(type(st)=='table' and type(st.rules)=='table' and st.rules or {}) do
    if type(r)=='table' and (not A.SameGuild or A.SameGuild(r)) then return r end
  end
end
-- Pieces per item key that lie in view-only tabs of the latest scan.
local viewCache={}
function A:ViewOnlyCounts(scan)
  scan=scan or latest(self)
  if scan and scan.viewOnly then return scan.viewOnly end
  local rules=self:GuildRules()
  local tabs={}
  for _,t in ipairs(type(rules)=='table' and type(rules.viewOnlyTabs)=='table' and rules.viewOnlyTabs or {}) do tabs[t]=true end
  if not scan or not next(tabs) then return {} end
  local sig=tostring(scan.capturedAt)..'|'..table.concat(rules.viewOnlyTabs,',')
  if viewCache.sig==sig then return viewCache.map end
  local map={}
  for tab,t in pairs(type(scan.tabs)=='table' and scan.tabs or {}) do
    if tabs[tonumber(tab)] and type(t)=='table' then
      for _,item in ipairs(type(t.items)=='table' and t.items or {}) do
        if item.itemKey then map[item.itemKey]=(map[item.itemKey] or 0)+(item.count or 0) end
      end
    end
  end
  viewCache.sig,viewCache.map=sig,map
  return map
end
function A:OrderableCount(key,count)
  return math.max(0,(count or 0)-(self:ViewOnlyCounts()[key] or 0))
end

function A:AddCartDraftByKey(key,quantity)
  if type(key)~='string' or not key:match('^item:[%d:%-]+$') or
     type(quantity)~='number' or quantity<1 or quantity>1000000 or quantity%1~=0 then
    return self:Message(A:Tr('Ungültiger Gegenstand oder Menge.'))
  end
  local scan=latest(self)
  if not scan then return self:Message(A:Tr('Zuerst einen gültigen Scan laden.')) end
  local match
  for _,entry in ipairs(scan.items or {}) do if entry.itemKey==key then match=entry;break end end
  if not match then return self:Message(A:Tr('Gegenstand nicht im lokalen Snapshot.')) end
  self.db.localCartDraft=self.db.localCartDraft or {}
  local current=self.db.localCartDraft[key] or {quantity=0}
  local free=self:OrderableCount(key,match.count)
  if free<(match.count or 0) then
    if free<=0 then return self:Message(A:Tr('Nur ansehen: Dieser Gegenstand liegt in einem gesperrten Tab der Gildenbank.')) end
    if current.quantity+quantity>free then return self:Message(A:Tr('Nur %d Stück bestellbar – der Rest liegt in einem Nur-ansehen-Tab.'):format(free)) end
  end
  if current.quantity+quantity>1000000 then return self:Message(A:Tr('Entwurfsmenge zu hoch.')) end
  self.db.localCartDraft[key]={quantity=current.quantity+quantity,id=match.itemID,key=key,name=cleanName(match)}
  self:Message(A:Tr('In den Warenkorb gelegt: %d x %s. Zum Abschicken den Warenkorb öffnen.'):format(quantity,cleanName(match)))
end
function A:AddCartDraft(id,quantity)
  if type(id)~='number' or id<1 or type(quantity)~='number' or quantity<1 or quantity>1000000 or quantity%1~=0 then
    return self:Message(A:Tr('Syntax: /banklord merken <Item-ID> <Menge>'))
  end
  local scan=latest(self)
  if not scan then return self:Message(A:Tr('Zuerst einen gültigen Scan laden.')) end
  local match
  for _,entry in ipairs(scan.items or {}) do
    if entry.itemID==id then
      if match and match.itemKey~=entry.itemKey then
        return self:Message(A:Tr('Mehrere Itemvarianten vorhanden. Bitte über die Katalog-Oberfläche auswählen.'))
      end
      match=entry
    end
  end
  if not match then return self:Message(A:Tr('Item-ID im lokalen Snapshot nicht gefunden.')) end
  return self:AddCartDraftByKey(match.itemKey,quantity)
end
function A:CartDraftStatus()
  local cart=self.db and self.db.localCartDraft or {};local count=0
  for _,row in pairs(cart) do count=count+1;self:Message(A:Tr('%s · %s Stück (lokaler Entwurf)'):format(tostring(row.name),tostring(row.quantity))) end
  if count==0 then self:Message(A:Tr('Lokaler Warenkorb ist leer.')) end
  self:Message(A:Tr('Noch nicht bestellt. Mit /banklord bestellen schickst du den Warenkorb ab.'))
end
function A:ClearCartDraft()
  if not self.db then return end
  self.db.localCartDraft={};self:Message(A:Tr('Lokaler Warenkorb geleert (keine Serverbestellung betroffen).'))
end

-- Compact, textual transfer for the web cart. Never contains credentials or server claims.
function A:BuildCartTransferCode()
  local parts={}
  for key,row in pairs(self.db and self.db.localCartDraft or {}) do
    if type(key)~='string' or not key:match('^item:[%d:%-]+$') then return nil,A:Tr('Item-Variante nicht übertragbar.') end
    if type(row)~='table' or type(row.id)~='number' or type(row.quantity)~='number' or
       row.quantity<1 or row.quantity>1000000 or row.quantity%1~=0 or row.id<1 or row.id%1~=0 or
       not key:match('^item:'..tostring(row.id)..':') then return nil,A:Tr('Ungültiger Warenkorbeintrag.') end
    parts[#parts+1]=tostring(row.id)..','..tostring(row.quantity)..','..key
  end
  if #parts==0 then return nil,A:Tr('Der Warenkorb ist leer.') end
  if #parts>50 then return nil,A:Tr('Maximal 50 Positionen übertragbar.') end
  table.sort(parts)
  local transfer='BL1|'..table.concat(parts,'|')
  if #transfer>4000 then return nil,A:Tr('Übertragungscode zu lang.') end
  return transfer
end

-- Guild bank count in item tooltips ("Gildenbank: 20"), from the latest scan.
local countCache={}
local function bankCount(itemId)
  local scan=latest(A)
  if not scan or not itemId then return nil end
  if countCache.scan~=scan then
    countCache.scan,countCache.map=scan,{}
    for _,item in ipairs(scan.items or {}) do
      if item.itemID then countCache.map[item.itemID]=(countCache.map[item.itemID] or 0)+(item.count or 0) end
    end
  end
  return countCache.map[itemId]
end
A._bankCount=bankCount
function A:AddTooltipStock(tooltip,itemId)
  if not (self.db and tooltip and tooltip.AddLine) then return end
  if type(self.db.settings)=='table' and self.db.settings.tooltipStock==false then return end
  itemId=tonumber(itemId)
  local n=bankCount(itemId)
  if n and n>0 then tooltip:AddLine(A:Tr('Gildenbank: %d'):format(n),.97,.74,.27) end
  for i,w in ipairs(self.WantedFor and self:WantedFor(itemId) or {}) do
    if i>3 then break end
    local free=(tonumber(w.quantity) or 0)-(tonumber(w.claimed) or 0)
    local who=w.bank and A:Tr('Gildenbank') or tostring(w.requester or '?')
    if free>0 then tooltip:AddLine(A:Tr('Gesucht: %d für %s'):format(free,who),.37,.91,.54)
    elseif (tonumber(w.myClaim) or 0)>(tonumber(w.myDelivered) or 0) then tooltip:AddLine(A:Tr('Du farmst: %d für %s'):format(w.myClaim-w.myDelivered,who),.37,.91,.54) end
  end
end
function A:InitTooltip()
  if self.tooltipHooked then return end
  self.tooltipHooked=true
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,function(tt,data)
      if tt~=GameTooltip and tt~=ItemRefTooltip then return end
      local id=data and data.id
      -- Newer clients hide some values from addons during fights.
      if type(issecretvalue)=='function' and issecretvalue(id) then return end
      A:AddTooltipStock(tt,id)
    end)
    return
  end
  for _,tt in ipairs({GameTooltip,ItemRefTooltip}) do
    if tt and tt.HookScript then
      pcall(tt.HookScript,tt,'OnTooltipSetItem',function(self)
        local _,link=self:GetItem()
        A:AddTooltipStock(self,link and link:match('item:(%d+)'))
      end)
    end
  end
end
function A:ToggleTooltipStock()
  if not self.db then return end
  self.db.settings=type(self.db.settings)=='table' and self.db.settings or {}
  self.db.settings.tooltipStock=self.db.settings.tooltipStock==false
  self:Message(self.db.settings.tooltipStock and A:Tr('Gildenbank-Bestand in Tooltips: an.') or A:Tr('Gildenbank-Bestand in Tooltips: aus.'))
end
