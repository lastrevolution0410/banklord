-- Banklord: Blizzard-inspired classic bank interface for MoP Classic 5.5.4.
-- Uses Blizzard's insecure UI frames; no protected actions or foreign addon dependencies.
-- Local snapshot and cart drafts are NEVER presented as live or server-confirmed.
local A = Banklord
-- Retail keeps these in C_Item; never define Blizzard globals ourselves.
local function GetItemInfo(...) local f=_G.GetItemInfo or (C_Item and C_Item.GetItemInfo);if f then return f(...) end end
local function GetItemIcon(...) local f=_G.GetItemIcon or (C_Item and C_Item.GetItemIconByID);if f then return f(...) end end
local WINDOW_W, WINDOW_H = 1030, 670
-- Blizzard game fonts and original frame textures; no external assets or addon hooks.
local COLORS = {
  gold={1,.84,.46}, bright={.98,.97,.92}, muted={.87,.84,.78},
  green={.37,.91,.54}, warn={1,.67,.26}, ink={.07,.065,.055},
}
local function rgb(t) return t[1],t[2],t[3] end
local function backdrop(parent,x,y,w,h,r,g,b,a)
  local t=parent:CreateTexture(nil,'BACKGROUND')
  t:SetTexture('Interface\\Buttons\\WHITE8X8')
  t:SetVertexColor(r or .052,g or .047,b or .039,a or .88)
  t:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
  t:SetSize(w,h)
  return t
end
-- Every panel has a native Blizzard dialog border and a dark stone/wood tint.
-- If a private server lacks BackdropTemplate, the opaque inset still works.
-- A panel is BACKGROUND ARTWORK on the owning frame, never another child Frame.
-- Previous child Frames painted *over* the parent's font strings and made entire
-- bank / cart / synchronization views look disabled. Keep the original WoW layers.
local function panelSurface(parent,x,y,w,h,bright)
  local fill=parent:CreateTexture(nil,'BACKGROUND',nil,1)
  fill:SetTexture('Interface\\DialogFrame\\UI-DialogBox-Background')
  fill:SetVertexColor(bright and .83 or .73,bright and .78 or .70,bright and .69 or .60,1)
  fill:SetPoint('TOPLEFT',parent,'TOPLEFT',x+3,y-3)
  fill:SetSize(w-6,h-6)
  local function rule(dx,dy,rw,rh,r,g,b,a)
    local t=parent:CreateTexture(nil,'BORDER')
    t:SetTexture('Interface\\Buttons\\WHITE8X8')
    t:SetVertexColor(r,g,b,a)
    t:SetPoint('TOPLEFT',parent,'TOPLEFT',x+dx,y+dy)
    t:SetSize(rw,rh)
    return t
  end
  -- Etched gold-grey inset edges, consistent with the pre-Cataclysm auction UI.
  rule(0,0,w,2,.46,.37,.24,.90)
  rule(0,-h+2,w,2,.44,.38,.29,.90)
  rule(0,0,2,h,.38,.34,.27,.87)
  rule(w-2,0,2,h,.47,.40,.29,.87)
  rule(3,-3,w-6,1,.08,.07,.05,.88)
  rule(3,-h+4,w-6,1,.07,.06,.05,.88)
  return fill
end
-- Static labels keep their German source text so the language can be switched
-- after SavedVariables load (ADDON_LOADED) or via /banklord lang.
local localized={}
local function track(font,source,fitWidth)
  if type(source)=='string' and source~='' then
    localized[#localized+1]={font=font,source=source,fit=fitWidth}
  end
end
local function text(parent,size,x,y,w,message,color)
  local f=parent:CreateFontString(nil,'OVERLAY',size or 'GameFontNormal')
  f:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
  f:SetWidth(w)
  f:SetJustifyH('LEFT')
  if type(f.SetJustifyV)=='function' then f:SetJustifyV('TOP') end
  f:SetText(A:Tr(message or ''))
  track(f,message)
  if color then f:SetTextColor(rgb(color)) end
  return f
end
-- Font metrics and UTF-8 safe shortening prevent long names escaping their column.
local function prefixChars(s,n)
  local i=1;local chars=0
  while i<=#s and chars<n do
    local b=s:byte(i)
    local step=b>=240 and 4 or (b>=224 and 3 or (b>=192 and 2 or 1))
    if i+step-1>#s then break end
    i=i+step;chars=chars+1
  end
  return s:sub(1,i-1)
end
local function characterCount(s)
  local n=0
  for i=1,#s do
    local b=s:byte(i)
    if b<128 or b>=192 then n=n+1 end
  end
  return n
end
local function fitText(font,original,maxWidth,maxChars)
  local s=tostring(original or '')
  local count=characterCount(s)
  local limit=maxChars or count
  if count>limit then s=prefixChars(s,math.max(0,limit-3))..'...' end
  font:SetText(s)
  if type(font.GetStringWidth)=='function' and maxWidth and maxWidth>8 then
    local ok,actual=pcall(font.GetStringWidth,font)
    if ok and actual and actual>maxWidth then
      local low,high=0,characterCount(s)
      while low<high do
        local mid=math.floor((low+high+1)/2)
        local candidate=prefixChars(s,mid)..'...'
        font:SetText(candidate)
        local good,width=pcall(font.GetStringWidth,font)
        if good and width and width<=maxWidth then low=mid else high=mid-1 end
      end
      font:SetText(prefixChars(s,low)..'...')
    end
  end
end
local function push(parent,caption,x,y,w,h,handler)
  local b=CreateFrame('Button',nil,parent,'UIPanelButtonTemplate')
  b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
  b:SetSize(w,h)
  -- Template supplies native Blizzard pressed/disabled/highlight artwork.
  if type(b.SetText)=='function' then b:SetText('') end
  b.bg=backdrop(b,4,-4,w-8,h-8,.35,.27,.12,0)
  b.caption=b:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
  -- Center within the *button*, not inside a TOPLEFT text rectangle whose
  -- font baseline moves when the UI scale/font metrics change.
  b.caption:SetPoint('CENTER',b,'CENTER',0,0)
  b.caption:SetSize(w-18,h)
  b.caption:SetJustifyH('CENTER')
  b.caption:SetJustifyV('MIDDLE')
  fitText(b.caption,A:Tr(caption),w-19)
  track(b.caption,caption,w-19)
  -- Suppress Blizzard's HIGHLIGHT overlay which obscures custom label fonts.
  local oldHighlight=type(b.GetHighlightTexture)=='function' and b:GetHighlightTexture() or nil
  if oldHighlight and type(oldHighlight.SetAlpha)=='function' then oldHighlight:SetAlpha(0) end
  local hover=b:CreateTexture(nil,'ARTWORK')
  hover:SetTexture('Interface\\Buttons\\WHITE8X8')
  hover:SetVertexColor(1,.75,.32,.18)
  hover:SetPoint('TOPLEFT',b,'TOPLEFT',5,-4)
  hover:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-5,4)
  hover:Hide()
  b:SetScript('OnEnter',function(self)
    if not self.IsEnabled or self:IsEnabled() then
      hover:Show();self.caption:SetTextColor(1,.98,.78)
    end
  end)
  b:SetScript('OnLeave',function(self)
    hover:Hide()
    -- Active tabs immediately recover their selected foreground state.
    if self.blSelected~=nil then
      self.caption:SetTextColor(self.blSelected and 1 or .94,
        self.blSelected and .84 or .87,self.blSelected and .46 or .77)
    else self.caption:SetTextColor(.94,.87,.77) end
  end)
  b:SetScript('OnClick',handler)
  return b
end
local function entry(parent,x,y,w,maxLetters)
  local e=CreateFrame('EditBox',nil,parent,'InputBoxTemplate')
  e:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
  e:SetSize(w,24)
  e:SetAutoFocus(false)
  e:SetMaxLetters(maxLetters or 100)
  e:SetText('')
  e:SetScript('OnEscapePressed',function(self)self:ClearFocus()end)
  return e
end
local function colorButton(b,chosen)
  b.bg:SetVertexColor(.40,.29,.10,chosen and .64 or 0)
  b.caption:SetTextColor(chosen and 1 or .94,chosen and .84 or .87,chosen and .46 or .77)
end
-- A single-line label owns a column inside its row. Horizontal edges are
-- measured from the hitbox, while the vertical origin follows its CENTER.
-- No text label is anchored to the scrolling frame or the overall window.
local function rowLabel(parent,face,left,right,height,align,color)
  local f=parent:CreateFontString(nil,'OVERLAY',face)
  f:SetPoint('LEFT',parent,'LEFT',left,0)
  f:SetPoint('RIGHT',parent,'RIGHT',-right,0)
  f:SetHeight(height)
  f:SetJustifyH(align or 'LEFT')
  if type(f.SetJustifyV)=='function' then f:SetJustifyV('MIDDLE') end
  if type(f.SetWordWrap)=='function' then f:SetWordWrap(false) end
  if type(f.SetMaxLines)=='function' then f:SetMaxLines(1) end
  if color then f:SetTextColor(rgb(color)) end
  return f
end
local function categoryButton(parent,w,h,handler)
  local b=CreateFrame('Button',nil,parent)
  b:SetSize(w,h)
  b.bg=b:CreateTexture(nil,'BACKGROUND')
  b.bg:SetTexture('Interface\\AuctionFrame\\UI-AuctionFrame-FilterBg')
  b.bg:SetTexCoord(0,.53125,0,.625)
  b.bg:SetAllPoints(b)
  -- Auction highlight is on ARTWORK; text is OVERLAY and never hidden.
  b.hover=b:CreateTexture(nil,'ARTWORK')
  b.hover:SetTexture('Interface\\Buttons\\WHITE8X8')
  b.hover:SetVertexColor(.75,.67,.51,.10)
  b.hover:SetAllPoints(b)
  b.hover:Hide()
  b.selectedEdges={}
  b.selectedGlows={}
  local function selectedGlow(x,y,ww,hh)
    local t=b:CreateTexture(nil,'ARTWORK')
    t:SetTexture('Interface\\Buttons\\WHITE8X8')
    t:SetBlendMode('ADD')
    t:SetVertexColor(1,.70,.23,.30)
    t:SetPoint('TOPLEFT',b,'TOPLEFT',x,y)
    t:SetSize(ww,hh)
    t:Hide()
    b.selectedGlows[#b.selectedGlows+1]=t
  end
  selectedGlow(0,0,w,5);selectedGlow(0,-h+5,w,5)
  selectedGlow(0,0,5,h);selectedGlow(w-5,0,5,h)
  local function selectedEdge(x,y,ww,hh)
    local t=b:CreateTexture(nil,'ARTWORK')
    t:SetTexture('Interface\\Buttons\\WHITE8X8')
    t:SetVertexColor(.95,.73,.32,1)
    t:SetPoint('TOPLEFT',b,'TOPLEFT',x,y)
    t:SetSize(ww,hh)
    t:Hide()
    b.selectedEdges[#b.selectedEdges+1]=t
  end
  selectedEdge(0,0,w,2);selectedEdge(0,-h+2,w,2)
  selectedEdge(0,0,2,h);selectedEdge(w-2,0,2,h)
  b:SetScript('OnEnter',function(self) self.hover:Show() end)
  b:SetScript('OnLeave',function(self) self.hover:Hide() end)
  -- The count and the category text are centered in their respective columns.
  -- Both columns follow this exact 26-unit row, including on scroll/resize.
  b.caption=rowLabel(b,'GameFontHighlightSmall',9,49,h,'LEFT',COLORS.bright)
  b.count=rowLabel(b,'GameFontNormalSmall',w-46,10,h,'RIGHT',COLORS.muted)
  b:SetScript('OnClick',handler)
  return b
end
local function latestScan()
  return A.db and A:CurrentStock() or nil
end
local function itemName(item)
  if not item.itemLink and A.StockItemLink then A:StockItemLink(item) end
  local found=type(item.itemLink)=='string' and item.itemLink:match('|h%[([^%]]+)%]|h')
  if found then return found end
  if type(GetItemInfo)=='function' then
    local ok,name=pcall(GetItemInfo,item.itemID)
    if ok and name then return name end
  end
  return A:Tr('Gegenstand #%s'):format(tostring(item.itemID))
end
local function itemProperties(id)
  if type(GetItemInfo)~='function' then return nil,nil,nil,nil end
  local ok,_,_,quality,level,_,class,subclass=pcall(GetItemInfo,id)
  if ok then return quality,level,class,subclass end
  return nil,nil,nil,nil
end
local function itemIcon(id,scanTexture)
  -- The bank-slot artwork is the accurate visual for scanned variants.
  if type(scanTexture)=='number' and scanTexture>=1 then return scanTexture end
  if type(scanTexture)=='string' and scanTexture:match('^[%w_\\/%.%-]+$') then return scanTexture end
  local icon
  if type(GetItemIcon)=='function' then
    local ok,value=pcall(GetItemIcon,id)
    if ok then icon=value end
  end
  return icon or 'Interface\\Icons\\INV_Misc_QuestionMark'
end
local function itemColor(quality)
  local c=type(ITEM_QUALITY_COLORS)=='table' and ITEM_QUALITY_COLORS[quality or -1]
  if c and c.r then return c.r,c.g,c.b end
  return .94,.94,.94
end
local function snapshotTime(scan)
  if not scan then return A:Tr('Keine Inventur') end
  local stamp=tonumber(scan.capturedAt)
  if stamp and stamp>0 and type(date)=='function' then
    return date(A:Tr('%d.%m.%Y %H:%M'),stamp)
  end
  return A:Tr('Zeitpunkt unbekannt')
end
local function cartInfo()
  local rows,n,total={},0,0
  local cart=A.db and A.db.localCartDraft or {}
  for key,item in pairs(cart) do
    if type(item)=='table' then
      n=n+1
      total=total+(tonumber(item.quantity) or 0)
      rows[#rows+1]={key=key,info=item}
    end
  end
  table.sort(rows,function(a,b)
    local an=(a.info.name or ''):lower();local bn=(b.info.name or ''):lower()
    if an==bn then return tostring(a.key)<tostring(b.key) end
    return an<bn
  end)
  return rows,n,total
end

local window=CreateFrame('Frame','BanklordWindow',UIParent)
window:SetSize(WINDOW_W,WINDOW_H)
window:SetPoint('CENTER',UIParent,'CENTER',0,0)
window:SetMovable(true)
if type(window.SetClampedToScreen)=='function' then window:SetClampedToScreen(true) end
window:EnableMouse(true)
window:RegisterForDrag('LeftButton')
window:SetScript('OnDragStart',function(self)self:StartMoving()end)
window:SetScript('OnDragStop',function(self)self:StopMovingOrSizing()end)
window:Hide()
if type(UISpecialFrames)=='table' then table.insert(UISpecialFrames,'BanklordWindow')end
local function fitWindowToViewport(self)
  if UIParent and UIParent.GetWidth and UIParent.GetHeight then
    local w,h=UIParent:GetWidth(),UIParent:GetHeight()
    if w and h and w>0 and h>0 then
      -- Only the root frame is scaled: every text column inherits one common
      -- scale and remains centered relative to its own parent control.
      self:SetScale(math.min(1,math.max(.1,math.min((w-30)/WINDOW_W,(h-30)/WINDOW_H))))
    end
  end
end
window:SetScript('OnShow',fitWindowToViewport)
-- Recalculate when the player changes UI scale without reopening the addon.
window:RegisterEvent('UI_SCALE_CHANGED')
window:SetScript('OnEvent',function(self,event)
  if event=='UI_SCALE_CHANGED' then fitWindowToViewport(self) end
end)
-- Custom full-width frame, not BasicFrameTemplateWithInset: the native top
-- header's narrow center piece was stretched/offset on this 1030-wide frame.
-- All edges and title anchors are relative to one frame at one UI scale.
window:SetFrameStrata('HIGH')
local frameFill=window:CreateTexture(nil,'BACKGROUND')
frameFill:SetAllPoints(window)
frameFill:SetTexture('Interface\\DialogFrame\\UI-DialogBox-Background')
frameFill:SetVertexColor(.73,.70,.65,1)
local function frameLine(anchor,x,y,w,h,r,g,b,a)
  local line=window:CreateTexture(nil,'BORDER')
  line:SetTexture('Interface\\Buttons\\WHITE8X8')
  line:SetVertexColor(r,g,b,a or 1)
  line:SetPoint('TOPLEFT',window,'TOPLEFT',x,y)
  line:SetSize(w,h)
  return line
end
frameLine('top',0,0,WINDOW_W,3,.46,.37,.23,1)
frameLine('bottom',0,-WINDOW_H+3,WINDOW_W,3,.46,.37,.23,1)
frameLine('left',0,0,3,WINDOW_H,.46,.37,.23,1)
frameLine('right',WINDOW_W-3,0,3,WINDOW_H,.46,.37,.23,1)
frameLine('top-inner',3,-3,WINDOW_W-6,1,.09,.08,.06,.98)
frameLine('header-divider',5,-37,WINDOW_W-10,1,.42,.34,.22,.9)
frameLine('tabs-divider',5,-105,WINDOW_W-10,1,.42,.34,.22,.85)
-- Small WoW-like gold corner accents use native rectangular textures.
frameLine('corner-left',5,-5,23,2,.70,.54,.31,1)
frameLine('corner-left-down',5,-5,2,18,.70,.54,.31,1)
frameLine('corner-right',WINDOW_W-28,-5,23,2,.70,.54,.31,1)
frameLine('corner-right-down',WINDOW_W-7,-5,2,18,.70,.54,.31,1)
local close=CreateFrame('Button',nil,window,'UIPanelCloseButton')
close:SetSize(29,29)
close:SetPoint('TOPRIGHT',window,'TOPRIGHT',-5,-5)
close:SetScript('OnClick',function()window:Hide()end)
local titleLabel=window:CreateFontString(nil,'OVERLAY','GameFontNormalLarge')
-- Use the original client-installed WoW display typeface. Never ship font files.
if type(titleLabel.SetFont)=='function' then
  local ok,applied=pcall(titleLabel.SetFont,titleLabel,'Fonts\\MORPHEUS.TTF',20,'OUTLINE')
  if (not ok or applied==false) and type(titleLabel.SetFontObject)=='function' then
    titleLabel:SetFontObject('GameFontNormalLarge')
  end
end
titleLabel:SetPoint('TOP',window,'TOP',0,-10)
titleLabel:SetSize(WINDOW_W-170,27)
titleLabel:SetJustifyH('CENTER')
titleLabel:SetJustifyV('MIDDLE')
if type(titleLabel.SetWordWrap)=='function' then titleLabel:SetWordWrap(false) end
if type(titleLabel.SetMaxLines)=='function' then titleLabel:SetMaxLines(1) end

local function refreshGuildTitle()
  local guildName=nil
  if type(GetGuildInfo)=='function' then
    local ok,name=pcall(GetGuildInfo,'player')
    if ok and type(name)=='string' and name~='' then guildName=name end
  end
  fitText(titleLabel,A:Tr('Gildenbank - %s - Banklord'):format(guildName or A:Tr('Gilde')),WINDOW_W-170,92)
end
refreshGuildTitle()
local subtitle=text(window,'GameFontHighlightSmall',23,-45,780,'Inventur wird geladen ...',COLORS.muted)
-- No duplicate status at the top-right: footer contains source and timestamp.
-- Removed stale topState reference: deleting the widget without this line crashed UI.lua on load.
local panels,tabs={},{}
local active='items'
-- Purely visual preference, persisted locally in SavedVariables.
local opaqueFill=window:CreateTexture(nil,'BACKGROUND',nil,-8)
opaqueFill:SetTexture('Interface\\Buttons\\WHITE8X8')
opaqueFill:SetAllPoints(window)
opaqueFill:SetVertexColor(.048,.042,.035,1)
local function updateWindowBackdrop()
  local settings=A.db and A.db.settings
  opaqueFill:SetAlpha(settings and settings.solidBackground==true and .98 or 0)
end

-- Members see four tabs; bank managers also get "Aufträge" (laid out in RefreshUI).
local tabDefs={{'items','Gegenstände'},{'cart','Warenkorb'},{'wanted','Gesuche'},{'bank','Aufträge'},{'feedback','Hilfe & Feedback'},{'advanced','Einstellungen'}}
local TAB_W=155
for i,t in ipairs(tabDefs) do
  local key,caption=t[1],t[2]
  local b=push(window,caption,18+(i-1)*(TAB_W+12),-72,TAB_W,29,function()
    active=key;A:RefreshUI()
  end)
  tabs[key]=b
  local panel=CreateFrame('Frame',nil,window)
  panel:SetPoint('TOPLEFT',window,'TOPLEFT',13,-110)
  panel:SetSize(1004,472)
  panels[key]=panel
end
backdrop(window,20,-599,987,1,.59,.47,.23,1)
local footerLeft=text(window,'GameFontNormalSmall',22,-612,745,'',COLORS.muted)
local footerCart=push(window,'Warenkorb öffnen',803,-606,199,30,function()
  active='cart';A:RefreshUI()
end)

-- Browse pane: category tree + sortable, icon-based results + persistent details.
local catalog=panels.items
panelSurface(catalog,0,0,194,469)
panelSurface(catalog,202,0,534,469)
panelSurface(catalog,744,0,260,469,true)
text(catalog,'GameFontNormalLarge',17,-14,164,'Kategorien',COLORS.gold)
text(catalog,'GameFontNormalLarge',220,-14,480,'Gildenbank durchsuchen',COLORS.gold)
text(catalog,'GameFontNormalLarge',763,-14,225,'Gegenstand',COLORS.gold)

-- Custom unobstructed scroll track. The stock UIPanelScrollFrameTemplate
-- anchors arrow buttons outside the scroll region, across our panel border;
-- it also puts its thumb in a narrow strip with a mismatched width.
local categoryScroll=CreateFrame('ScrollFrame',nil,catalog)
categoryScroll:SetPoint('TOPLEFT',catalog,'TOPLEFT',12,-47)
categoryScroll:SetSize(155,407)
local categoryContent=CreateFrame('Frame',nil,categoryScroll)
categoryContent:SetSize(155,407)
categoryScroll:SetScrollChild(categoryContent)
local categorySlider=CreateFrame('Slider',nil,catalog)
categorySlider:SetOrientation('VERTICAL')
categorySlider:SetPoint('TOPLEFT',catalog,'TOPLEFT',174,-49)
categorySlider:SetSize(13,402)
categorySlider:SetMinMaxValues(0,0)
categorySlider:SetValue(0)
-- Compact WoW-style scrollbar instead of a solid gold rectangular strip.
local sliderTrack=categorySlider:CreateTexture(nil,'BACKGROUND')
sliderTrack:SetTexture('Interface\\Buttons\\WHITE8X8')
sliderTrack:SetVertexColor(.23,.19,.13,.85)
sliderTrack:SetPoint('TOP',categorySlider,'TOP',0,-2)
sliderTrack:SetPoint('BOTTOM',categorySlider,'BOTTOM',0,2)
sliderTrack:SetWidth(5)
-- Native slider remains the scroll input. Draw a visible thumb ourselves:
-- several 5.5.4 clients fail to paint the custom SetThumbTexture(Texture).
categorySlider:SetThumbTexture('Interface\\Buttons\\WHITE8X8')
local stockThumb=categorySlider:GetThumbTexture()
if stockThumb then stockThumb:SetAlpha(0) end
local sliderThumb=categorySlider:CreateTexture(nil,'OVERLAY')
sliderThumb:SetTexture('Interface\\AuctionFrame\\UI-AuctionFrame-FilterBg')
sliderThumb:SetTexCoord(0,.53125,0,.625)
sliderThumb:SetVertexColor(.69,.68,.67,.95)
sliderThumb:SetSize(13,28)
local thumbFrame=CreateFrame('Frame',nil,categorySlider)
thumbFrame:SetSize(13,28)
thumbFrame:SetFrameLevel(categorySlider:GetFrameLevel()+1)
sliderThumb:SetParent(thumbFrame)
sliderThumb:ClearAllPoints()
sliderThumb:SetAllPoints(thumbFrame)
local function thumbBorder(x,y,w,h)
  local edge=thumbFrame:CreateTexture(nil,'OVERLAY')
  edge:SetTexture('Interface\\Buttons\\WHITE8X8')
  edge:SetVertexColor(.49,.45,.39,.9)
  edge:SetPoint('TOPLEFT',thumbFrame,'TOPLEFT',x,y)
  edge:SetSize(w,h)
end
thumbBorder(0,0,13,1);thumbBorder(0,-27,13,1)
thumbBorder(0,0,1,28);thumbBorder(12,0,1,28)
local function updateCategoryThumb(value)
  local _,maximum=categorySlider:GetMinMaxValues()
  local track=categorySlider:GetHeight()-thumbFrame:GetHeight()
  local offset=maximum>0 and math.max(0,math.min(1,value/maximum))*track or 0
  thumbFrame:ClearAllPoints()
  thumbFrame:SetPoint('TOP',categorySlider,'TOP',0,-offset)
end
categorySlider:SetScript('OnValueChanged',function(_,v)
  categoryScroll:SetVerticalScroll(v)
  updateCategoryThumb(v)
end)
updateCategoryThumb(0)
categorySlider:SetScript('OnMouseWheel',function(self,delta)
  self:SetValue(math.max(0,math.min(select(2,self:GetMinMaxValues()),self:GetValue()-delta*56)))
end)
categoryScroll:EnableMouseWheel(true)
categoryScroll:SetScript('OnMouseWheel',function(_,delta)
  categorySlider:SetValue(math.max(0,math.min(select(2,categorySlider:GetMinMaxValues()),categorySlider:GetValue()-delta*56)))
end)

local categoryButtons={}
local activeCategory='all'
local expandedCategories={}
local categories={}
local categoryCounts={}
local function buildCategories(items)
  local count,byClass={},{}
  for _,item in ipairs(items) do
    local class=item.class or A:Tr('Weitere Gegenstände')
    local sub=item.subclass
    count[class]=(count[class] or 0)+1
    if sub and sub~='' and sub~=class then
      local key=class..'\031'..sub
      byClass[key]=(byClass[key] or 0)+1
    end
  end
  local keys={}
  for class in pairs(count) do keys[#keys+1]=class end
  table.sort(keys)
  local result={{key='all',caption=A:Tr('Alle Gegenstände'),count=#items,depth=0}}
  for _,class in ipairs(keys) do
    result[#result+1]={key=class,caption=class,count=count[class],depth=0}
    local subs={}
    for key,qty in pairs(byClass) do
      local prefix=class..'\031'
      if key:sub(1,#prefix)==prefix then
        subs[#subs+1]={key=key,caption=key:sub(#prefix+1),count=qty,depth=1}
      end
    end
    table.sort(subs,function(a,b)return a.caption<b.caption end)
    if expandedCategories[class] then
      for _,sub in ipairs(subs) do result[#result+1]=sub end
    end
  end
  return result
end
local searchLabel=text(catalog,'GameFontNormalSmall',220,-46,55,'Suche:',COLORS.muted)
local search=entry(catalog,280,-40,256,90)
local reset=push(catalog,'X',547,-40,32,24,function()search:SetText('');activeCategory='all';A:RefreshUI()end)
local sortMode='name'
local sortButton=push(catalog,'Name',589,-40,130,24,function()
  sortMode=({name='stock',stock='quality',quality='level'})[sortMode] or 'name';A:RefreshUI()
end)
text(catalog,'GameFontHighlightSmall',225,-82,340,'Gegenstand',COLORS.gold)
text(catalog,'GameFontHighlightSmall',640,-82,74,'Bestand',COLORS.gold)
backdrop(catalog,214,-99,516,1,.55,.47,.29,.9)
local results,filtered,catalogItems,selectedKey={},{},{},nil
local itemOffset=0
local ROWS=9
local rowHeight=36
for i=1,ROWS do
  local n=i
  local r=CreateFrame('Button',nil,catalog)
  r:SetSize(513,rowHeight-1)
  r:SetPoint('TOPLEFT',catalog,'TOPLEFT',214,-103-(i-1)*rowHeight)
  r.bg=backdrop(r,0,0,513,rowHeight-1,(i%2==0 and .08 or .10),.08,.075,.93)
  r.hover=r:CreateTexture(nil,'ARTWORK')
  r.hover:SetTexture('Interface\\QuestFrame\\UI-QuestTitleHighlight')
  r.hover:SetBlendMode('ADD')
  r.hover:SetAllPoints(r)
  r.hover:SetAlpha(.31)
  r.hover:Hide()
  r.icon=r:CreateTexture(nil,'ARTWORK')
  r.icon:SetSize(30,30)
  r.icon:SetPoint('LEFT',r,'LEFT',5,0)
  r.name=rowLabel(r,'GameFontHighlight',42,96,31,'LEFT',COLORS.bright)
  r.stock=rowLabel(r,'GameFontHighlightSmall',430,9,31,'RIGHT',COLORS.green)
  r:SetScript('OnClick',function()
    local item=filtered[itemOffset+n]
    if not item then return end
    if IsShiftKeyDown and IsShiftKeyDown() and item.link and type(ChatEdit_InsertLink)=='function' then
      ChatEdit_InsertLink(item.link)
      return
    end
    selectedKey=item.key
    A:RefreshUI()
  end)
  r:SetScript('OnEnter',function(self)
    self.hover:Show()
    local item=filtered[itemOffset+n]
    if item and GameTooltip then
      GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
      if GameTooltip.SetHyperlink then GameTooltip:SetHyperlink(item.link or ('item:'..tostring(item.id)))end
      GameTooltip:Show()
    end
  end)
  r:SetScript('OnLeave',function(self)
    self.hover:Hide()
    if GameTooltip then GameTooltip:Hide() end
  end)
  results[i]=r
end
catalog:EnableMouseWheel(true)
catalog:SetScript('OnMouseWheel',function(_,delta)
  if active~='items' then return end
  itemOffset=math.max(0,math.min(math.max(0,#filtered-ROWS),itemOffset-(delta>0 and 3 or -3)))
  A:RefreshUI()
end)
local pager=text(catalog,'GameFontNormalSmall',221,-436,301,'',COLORS.muted)
local prev=push(catalog,'Zurück',537,-430,89,26,function()
  itemOffset=math.max(0,itemOffset-ROWS);A:RefreshUI()
end)
local nextButton=push(catalog,'Weiter',630,-430,95,26,function()
  itemOffset=math.min(math.max(0,#filtered-ROWS),itemOffset+ROWS);A:RefreshUI()
end)

local lastDetailKey=nil
local detailIcon=catalog:CreateTexture(nil,'ARTWORK')
detailIcon:SetPoint('TOPLEFT',catalog,'TOPLEFT',762,-49)
detailIcon:SetSize(49,49)
local detailTooltipButton=CreateFrame('Button',nil,catalog)
detailTooltipButton:SetPoint('TOPLEFT',catalog,'TOPLEFT',762,-49)
detailTooltipButton:SetSize(230,52)
detailTooltipButton:SetFrameLevel(catalog:GetFrameLevel()+3)
detailTooltipButton:SetScript('OnEnter',function(self)
  local item=self.currentItem
  if item and GameTooltip then
    GameTooltip:SetOwner(self,'ANCHOR_CURSOR_RIGHT')
    GameTooltip:SetHyperlink(item.link or ('item:'..tostring(item.id)))
    GameTooltip:Show()
  end
end)
detailTooltipButton:SetScript('OnLeave',function()
  if GameTooltip then GameTooltip:Hide() end
end)
local detailName=text(catalog,'GameFontHighlight',819,-54,172,'Gegenstand auswählen',COLORS.bright)
detailName:SetHeight(44)
if type(detailName.SetMaxLines)=='function' then detailName:SetMaxLines(2) end
if type(detailName.SetWordWrap)=='function' then detailName:SetWordWrap(true) end
local detailType=text(catalog,'GameFontNormalSmall',762,-124,226,'',COLORS.muted)
detailType:SetHeight(42)
local detailLevel=text(catalog,'GameFontNormalSmall',762,-172,223,'',COLORS.muted)
local detailStock=text(catalog,'GameFontNormal',762,-203,225,'',COLORS.green)
text(catalog,'GameFontNormalSmall',762,-238,222,'Menge vormerken',COLORS.gold)
local qty=entry(catalog,806,-262,82,7)
qty:SetNumeric(true);qty:SetText('1')
push(catalog,'-',765,-262,33,26,function()
  qty:SetText(tostring(math.max(1,(tonumber(qty:GetText()) or 1)-1)))
end)
push(catalog,'+',899,-262,33,26,function()
  qty:SetText(tostring(math.min(1000000,(tonumber(qty:GetText()) or 1)+1)))
end)
local addButton=push(catalog,'Zum Warenkorb',761,-307,225,33,function()
  local chosen
  for _,item in ipairs(catalogItems) do if item.key==selectedKey then chosen=item;break end end
  if not chosen then A:Message(A:Tr('Zuerst einen Gegenstand auswählen.'));return end
  local number=tonumber(qty:GetText())
  if not number or number<1 or number>1000000 or number%1~=0 then
    A:Message(A:Tr('Bitte eine gültige Menge zwischen 1 und 1000000 angeben.'));return
  end
  A:AddCartDraftByKey(chosen.key,number)
  A:RefreshUI()
end)
local CART_HINT='Im Reiter Warenkorb mit „Bestellung absenden“\nverbindlich beim Server anfragen.'
local qtyHint=text(catalog,'GameFontNormalSmall',763,-355,226,CART_HINT,COLORS.warn)
-- More than the bank holds is allowed (the rest stays open), but say so plainly.
local function updateQtyHint()
  local chosen
  for _,item in ipairs(catalogItems) do if item.key==selectedKey then chosen=item;break end end
  local number=tonumber(qty:GetText())
  if chosen and number and tonumber(chosen.count) and number>tonumber(chosen.count) then
    qtyHint:SetText(A:Tr('Nur %d in der Bank. Du bekommst erst diese,\nder Rest bleibt offen, bis nachgefüllt wird.'):format(tonumber(chosen.count)))
  else qtyHint:SetText(A:Tr(CART_HINT)) end
end
A.UpdateQtyHint=updateQtyHint
qty:SetScript('OnTextChanged',updateQtyHint)
local detailSnapshot=text(catalog,'GameFontNormalSmall',763,-418,230,'',COLORS.muted)

-- Cart: position list, individual removal, existing transfer and peer functions.
local cart=panels.cart
panelSurface(cart,0,0,1004,469)
text(cart,'GameFontNormalLarge',16,-12,560,'Mein Warenkorb',COLORS.gold)
local cartSummary=text(cart,'GameFontNormalSmall',600,-15,385,'',COLORS.muted)
text(cart,'GameFontNormalSmall',18,-51,533,'Gegenstand',COLORS.muted)
text(cart,'GameFontNormalSmall',478,-51,100,'Menge',COLORS.muted)
text(cart,'GameFontNormalSmall',740,-52,240,'Status',COLORS.muted)
backdrop(cart,14,-71,974,1,.42,.38,.27,1)
local cartButtons={}
local cartOffset=0
for i=1,8 do
  local n=i
  local r=CreateFrame('Frame',nil,cart)
  r:SetSize(691,34)
  r:SetPoint('TOPLEFT',cart,'TOPLEFT',16,-80-(i-1)*37)
  r.bg=backdrop(r,0,0,690,34,i%2==0 and .11 or .15,.11,.09,.88)
  r.icon=r:CreateTexture(nil,'ARTWORK')
  r.icon:SetPoint('LEFT',r,'LEFT',5,0)
  r.icon:SetSize(27,27)
  r.name=rowLabel(r,'GameFontHighlight',39,249,30,'LEFT',COLORS.bright)
  r.count=rowLabel(r,'GameFontHighlight',471,148,30,'RIGHT',COLORS.bright)
  r.del=push(r,'Entfernen',552,-3,127,28,function()
    local items=cartInfo()
    local target=items[cartOffset+n]
    if target then
      A.db.localCartDraft[target.key]=nil
      A:RefreshUI()
    end
  end)
  cartButtons[i]=r
end
cart:EnableMouseWheel(true)
cart:SetScript('OnMouseWheel',function(_,delta)
  if active~='cart' then return end
  local items=cartInfo()
  cartOffset=math.max(0,math.min(math.max(0,#items-8),cartOffset-(delta>0 and 4 or -4)))
  A:RefreshUI()
end)
local cartPage=text(cart,'GameFontNormalSmall',20,-395,230,'',COLORS.muted)
push(cart,'<',258,-390,35,25,function()cartOffset=math.max(0,cartOffset-8);A:RefreshUI()end)
push(cart,'>',301,-390,35,25,function()
  local items=cartInfo();cartOffset=math.min(math.max(0,#items-8),cartOffset+8);A:RefreshUI()
end)
push(cart,'Zurück zum Katalog',355,-390,202,26,function()active='items';A:RefreshUI()end)
push(cart,'Warenkorb leeren',560,-390,157,26,function()
  A:ClearCartDraft();A:RefreshUI()
end)
panelSurface(cart,726,-78,262,344)
text(cart,'GameFontNormal',740,-91,238,'Meine Bestellungen',COLORS.gold)
local orderRows={}
for i=1,6 do
  local r=CreateFrame('Button',nil,cart)
  r:SetPoint('TOPLEFT',cart,'TOPLEFT',736,-114-(i-1)*31)
  r:SetSize(244,29)
  r:RegisterForClicks('RightButtonUp')
  local hl=r:CreateTexture(nil,'HIGHLIGHT');hl:SetAllPoints();hl:SetColorTexture(.97,.74,.27,.08)
  r.title=text(r,'GameFontNormalSmall',4,-2,236,'',COLORS.gold)
  r.status=text(r,'GameFontHighlightSmall',4,-15,236,'',COLORS.bright)
  r:SetScript('OnEnter',function(self)A:ShowOrderTooltip(self,self.row)end)
  r:SetScript('OnLeave',function()if GameTooltip then GameTooltip:Hide()end end)
  r:SetScript('OnClick',function(self)
    if self.row and self.row.failure then A:DismissOrderFailures();A:RefreshUI()
    elseif self.row and self.row.waiting then A:DropWaitingOrder(self.row.waiting);A:RefreshUI()
    elseif self.row and self.row.game then A:CancelGameOrder(self.row.game)
    elseif self.row and self.row.order and A:IsCancellable(self.row.order) then A:CancelOwnOrder(self.row.order.id) end
  end)
  orderRows[i]=r
end
for _,r in ipairs(orderRows) do
  r:EnableMouseWheel(true)
  r:SetScript('OnMouseWheel',function(_,delta) orderRows.offset=math.max(0,(orderRows.offset or 0)-delta);A:RefreshUI() end)
end
local orderEmpty=text(cart,'GameFontHighlightSmall',741,-120,229,
  'Noch keine Bestellungen.\n\nWarenkorb füllen und unten auf „Bestellung absenden“ klicken. Der Companion überträgt sie nach /reload oder Logout.',COLORS.muted)
local orderStamp=text(cart,'GameFontDisableSmall',741,-366,229,'',COLORS.muted)
-- Visible hint (not only in the tooltip) that own open orders can be cancelled.
orderStamp.hint=text(cart,'GameFontHighlightSmall',741,-302,229,'',COLORS.gold)
-- Finished orders (delivered, rejected, cancelled) stay hidden unless ticked.
orderStamp.all=CreateFrame('CheckButton','BanklordShowAllOrders',cart,'UICheckButtonTemplate')
orderStamp.all:SetPoint('TOPLEFT',cart,'TOPLEFT',736,-316);orderStamp.all:SetSize(22,22)
orderStamp.allText=cart:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
orderStamp.allText:SetPoint('LEFT',orderStamp.all,'RIGHT',4,0)
orderStamp.all:SetScript('OnClick',function(self) if A.db then A.db.showAllOrders=self:GetChecked() and true or nil end;A:RefreshUI() end)
local submitButton=push(cart,'Bestellung absenden',740,-385,234,30,function()A:SubmitCartOrder()end)
-- Urgent orders are marked for the bank managers (in game, on the website and in Discord).
local urgentOption=CreateFrame('CheckButton','BanklordUrgentCheckbox',cart,'UICheckButtonTemplate')
urgentOption:SetPoint('TOPLEFT',cart,'TOPLEFT',736,-339);urgentOption:SetSize(22,22)
local urgentText=cart:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
urgentText:SetPoint('LEFT',urgentOption,'RIGHT',4,0);urgentText:SetText(A:Tr('Dringend (z. B. für den Raid)'))
track(urgentText,'Dringend (z. B. für den Raid)')
urgentOption:SetScript('OnClick',function(self) A.orderUrgent=self:GetChecked() and true or false end)
local transfer=entry(cart,20,-438,488,4000)
transfer:SetScript('OnEditFocusGained',function(self)self:HighlightText()end)
push(cart,'Code erzeugen',519,-437,155,27,function()
  local code,err=A:BuildCartTransferCode()
  if not code then A:Message(err or A:Tr('Übertragung nicht möglich.'));return end
  transfer:SetText(code);transfer:SetFocus();transfer:HighlightText()
  A:Message(A:Tr('Übertragungscode markiert: mit Strg+C kopieren. Keine Serverbestellung!'))
end)
local peerTarget=entry(cart,743,-438,140,95)
push(cart,'An Spieler',895,-437,96,27,function()
  A:SendCartToPeer(peerTarget:GetText())
end)

-- Additional UI settings. No influence on banking operations or permissions.
local advanced=panels.advanced
panelSurface(advanced,0,0,1004,469)
text(advanced,'GameFontNormalLarge',22,-19,600,'Einstellungen',COLORS.gold)
text(advanced,'GameFontNormal',26,-50,600,'Darstellung',COLORS.gold)
text(advanced,'GameFontHighlightSmall',26,-72,924,
  'Wähle, wie der Hintergrund des Addon-Fensters dargestellt werden soll.',COLORS.muted)
local backgroundOption=CreateFrame('CheckButton','BanklordBackgroundCheckbox',advanced,'UICheckButtonTemplate')
backgroundOption:SetPoint('TOPLEFT',advanced,'TOPLEFT',28,-114)
backgroundOption:SetSize(28,28)
local backgroundText=advanced:CreateFontString(nil,'OVERLAY','GameFontHighlight')
backgroundText:SetPoint('LEFT',backgroundOption,'RIGHT',11,0)
backgroundText:SetText(A:Tr('Ausgefüllter, blickdichter Hintergrund'))
track(backgroundText,'Ausgefüllter, blickdichter Hintergrund')
local checkHighlight=backgroundOption:CreateTexture(nil,'OVERLAY')
checkHighlight:SetTexture('Interface\\Buttons\\WHITE8X8')
checkHighlight:SetPoint('TOPLEFT',backgroundOption,'TOPLEFT',1,-1)
checkHighlight:SetSize(26,26)
checkHighlight:SetVertexColor(.97,.74,.27,.14)
checkHighlight:Hide()
backgroundOption:SetScript('OnEnter',function() checkHighlight:Show();backgroundText:SetTextColor(1,.91,.64) end)
backgroundOption:SetScript('OnLeave',function() checkHighlight:Hide();backgroundText:SetTextColor(1,1,1) end)
backgroundOption:SetScript('OnClick',function(self)
  if not A.db then return end
  A.db.settings=A.db.settings or {}
  A.db.settings.solidBackground=self:GetChecked()==true
  updateWindowBackdrop()
  A:RefreshUI()
end)
-- Second option in the same row: guild bank count in item tooltips.
local tooltipOption=CreateFrame('CheckButton','BanklordTooltipCheckbox',advanced,'UICheckButtonTemplate')
tooltipOption:SetPoint('TOPLEFT',advanced,'TOPLEFT',520,-114)
tooltipOption:SetSize(28,28)
local tooltipText=advanced:CreateFontString(nil,'OVERLAY','GameFontHighlight')
tooltipText:SetPoint('LEFT',tooltipOption,'RIGHT',11,0)
tooltipText:SetText(A:Tr('Gildenbank-Bestand in Tooltips'))
track(tooltipText,'Gildenbank-Bestand in Tooltips')
tooltipOption:SetScript('OnShow',function(self) self:SetChecked(not (A.db and A.db.settings and A.db.settings.tooltipStock==false)) end)
tooltipOption:SetScript('OnClick',function(self)
  if not A.db then return end
  A.db.settings=A.db.settings or {}
  A.db.settings.tooltipStock=self:GetChecked()==true
end)
text(advanced,'GameFontHighlightSmall',29,-152,920,
  'Hintergrund – aus: durchsichtig, an: dunkle Fläche (besser lesbar).   Tooltips – zeigt „Gildenbank: 20“ beim Überfahren eines Gegenstands.',COLORS.muted)
push(advanced,'Geteilte Fächer wählen',28,-170,210,28,function() A:ChooseSharedTabs() end)
advanced.shareState=text(advanced,'GameFontHighlightSmall',254,-178,690,'',COLORS.bright)
text(advanced,'GameFontNormal',26,-208,900,'Sprache und Minikarte',COLORS.gold)
text(advanced,'GameFontHighlightSmall',26,-230,924,
  'Sprache: /banklord lang de, /banklord lang en oder /banklord lang auto.   Minikarten-Knopf ein/aus: /banklord minimap',COLORS.muted)
text(advanced,'GameFontNormal',26,-270,900,'Warenkorb an einen bestimmten Spieler schicken',COLORS.gold)
text(advanced,'GameFontHighlightSmall',26,-292,924,
  'Brauchst du normalerweise nicht: Bestellungen finden ihre Bankverwaltung von selbst. Hier siehst du, was du mit „An Spieler“ verschickt oder bekommen hast.',COLORS.muted)
local peerStatus=text(advanced,'GameFontHighlightSmall',27,-336,700,'',COLORS.bright)
push(advanced,'Eingänge anzeigen',28,-366,192,30,function()A:ShowPeerInbox()end)
push(advanced,'Ausgänge anzeigen',234,-366,192,30,function()A:ShowPeerOutbox()end)
push(advanced,'Zustellung erneut versuchen',440,-366,256,30,function()A:RetryPendingPeers(true)end)

-- Orders (bank managers only): one row per order with status and the one
-- button that makes sense right now. Same rules as the small bank/mail panel.
local bank=panels.bank
local ob={offset=0,rows={}} -- orders board (one upvalue: Lua 5.1 allows 60 per function)
panelSurface(bank,0,0,1004,469)
text(bank,'GameFontNormalLarge',22,-16,330,'Aufträge',COLORS.gold)
ob.state=text(bank,'GameFontHighlightSmall',360,-21,620,'',COLORS.muted)
ob.state:SetJustifyH('RIGHT')
text(bank,'GameFontHighlightSmall',22,-46,960,
  'So geht es:   1. Gildenbank öffnen » „Alle entnehmen“     2. Briefkasten öffnen » „Alle versenden“     3. Briefkasten schließen » „Jetzt übertragen“',COLORS.muted)
ob.size=9
ob.ask=push(bank,'Anfragen',150,-11,170,26,function() A:ShowOrderRequest() end)
local cols={{'Nr.',26,46},{'Empfänger',78,140},{'Gegenstände',226,260},{'Status',496,236}}
for _,c in ipairs(cols) do text(bank,'GameFontNormalSmall',c[2],-74,c[3],c[1],COLORS.gold) end
backdrop(bank,22,-90,958,1,.59,.47,.23,.8)
ob.tone={ok=COLORS.green,warn=COLORS.warn,busy={.62,.6,.56},info=COLORS.bright}
for i=1,ob.size do
  local r=CreateFrame('Frame',nil,bank)
  r:SetPoint('TOPLEFT',bank,'TOPLEFT',22,-94-(i-1)*34)
  r:SetSize(958,32)
  r.bg=backdrop(r,0,0,958,32,i%2==0 and .092 or .12,i%2==0 and .087 or .108,i%2==0 and .08 or .095,.85)
  r.id=rowLabel(r,'GameFontHighlightSmall',8,906,32,'LEFT',COLORS.gold)
  r.who=rowLabel(r,'GameFontHighlightSmall',56,758,32,'LEFT',COLORS.bright)
  r.items=rowLabel(r,'GameFontHighlightSmall',204,490,32,'LEFT',COLORS.bright)
  r.status=rowLabel(r,'GameFontHighlightSmall',474,228,32,'LEFT',COLORS.bright)
  r.go=push(r,'Entnehmen',736,-3,108,26,function(self)
    local row=self:GetParent()
    if not row.order then return end
    A.manageMode=(row.action=='mail' or row.action=='mailpart') and 'mail' or 'bank'
    A:ManageOne(row.order,row.action)
    A:RefreshUI()
  end)
  r.no=push(r,'Ablehnen',850,-3,104,26,function(self) A:RejectOrder(self:GetParent().order) end)
  ob.rows[i]=r
end
ob.empty=text(bank,'GameFontHighlight',26,-110,940,'',COLORS.muted)
ob.all=push(bank,'Alle entnehmen',22,-414,150,30,function()
  if A.mailOpen then A.manageMode='mail' elseif A:IsGuildBankOpen() then A.manageMode='bank' else return end
  A:ManageAll();A:RefreshUI()
end)
ob.scan=push(bank,'Bank neu scannen',178,-414,150,30,function()
  if A.scanRun then A:AbortScan('Manuell abgebrochen') else A:StartScan('all') end
  A:RefreshUI()
end)
push(bank,'Einkaufsliste',334,-414,112,30,function() A:ShowShoppingList() end)
push(bank,'Protokoll',452,-414,100,30,function() A:ShowBankLog() end)
ob.tidy=push(bank,'Fach aufräumen',558,-414,136,30,function() A:StartTidy();A:RefreshUI() end)
ob.pager=text(bank,'GameFontNormalSmall',702,-422,126,'',COLORS.muted)
push(bank,'Zurück',834,-414,72,30,function() ob.offset=math.max(0,ob.offset-ob.size);A:RefreshUI() end)
push(bank,'Weiter',910,-414,72,30,function() ob.offset=ob.offset+ob.size;A:RefreshUI() end)
-- Wanted board: ask for items, take over a share, hand it in.
do
  local wp=panels.wanted
  local W={offset=0,size=7,rows={}}
  panelSurface(wp,0,0,1004,469)
  text(wp,'GameFontNormalLarge',22,-14,300,'Gesuche',COLORS.gold)
  text(wp,'GameFontHighlightSmall',150,-19,830,'Du brauchst etwas, das nicht in der Bank liegt? Trag es ein – wer Zeit hat, farmt es für dich.',COLORS.muted)
  text(wp,'GameFontNormalSmall',24,-45,300,'Ich suche (Name oder Umschalt-Klick auf einen Gegenstand)',COLORS.gold)
  text(wp,'GameFontNormalSmall',384,-45,70,'Menge',COLORS.gold)
  text(wp,'GameFontNormalSmall',464,-45,200,'Notiz (optional)',COLORS.gold)
  local name=entry(wp,28,-61,336,120)
  local amount=entry(wp,388,-61,56,6);amount:SetText('1')
  local note=entry(wp,468,-61,320,200)
  local function take(link)
    local id=type(link)=='string' and tonumber(link:match('item:(%d+)'))
    if not id then return end
    name:SetText(link:match('|h%[([^%]]+)%]') or (GetItemInfo and GetItemInfo(id)) or tostring(id));W.itemId,W.itemName=id,name:GetText()
  end
  W.take=take
  local function linked(link) if wp:IsVisible() and name.HasFocus and name:HasFocus() then take(link) end end
  if type(hooksecurefunc)=='function' then
    if type(ChatFrameUtil)=='table' and ChatFrameUtil.InsertLink then pcall(hooksecurefunc,ChatFrameUtil,'InsertLink',linked)
    elseif ChatEdit_InsertLink then pcall(hooksecurefunc,'ChatEdit_InsertLink',linked) end
  end
  local function dropped() if GetCursorInfo then local kind,_,link=GetCursorInfo();if kind=='item' then take(link);if ClearCursor then ClearCursor() end end end end
  name:SetScript('OnReceiveDrag',dropped);name:SetScript('OnMouseDown',dropped)
  local function submit()
    local label=name:GetText() or ''
    local id=W.itemName==label and W.itemId or nil
    if not id and GetItemInfo and #label>1 then local _,link=GetItemInfo(label);id=type(link)=='string' and tonumber(link:match('item:(%d+)')) or nil end
    if A:CreateWanted(label,amount:GetText(),note:GetText(),id) then
      name:SetText('');amount:SetText('1');note:SetText('');W.itemId,W.itemName=nil,nil
      for _,e in ipairs({name,amount,note}) do e:ClearFocus() end
      A:RefreshUI()
    end
  end
  for _,e in ipairs({name,amount,note}) do e:SetScript('OnEnterPressed',submit) end
  push(wp,'Eintragen',806,-58,174,30,submit)
  backdrop(wp,22,-97,958,1,.59,.47,.23,.8)
  for i=1,W.size do
    local r=CreateFrame('Frame',nil,wp)
    r:SetPoint('TOPLEFT',wp,'TOPLEFT',22,-102-(i-1)*43);r:SetSize(958,41)
    r.bg=backdrop(r,0,0,958,41,i%2==0 and .092 or .12,i%2==0 and .087 or .108,i%2==0 and .08 or .095,.85)
    r.icon=r:CreateTexture(nil,'ARTWORK');r.icon:SetPoint('LEFT',r,'LEFT',6,0);r.icon:SetSize(29,29)
    r.title=text(r,'GameFontHighlight',44,-5,330,'',COLORS.bright)
    r.sub=text(r,'GameFontHighlightSmall',44,-23,330,'',COLORS.muted)
    r.state=text(r,'GameFontHighlightSmall',384,-6,270,'',COLORS.bright)
    r.who=text(r,'GameFontHighlightSmall',384,-23,270,'',COLORS.muted)
    r.amount=entry(r,668,-9,50,6)
    r.main=push(r,'Ich farme das',726,-6,118,28,function()
      local w=r.w;if not w then return end
      if w.myClaim>w.myDelivered then A:DeliverWanted(w) else A:ClaimWanted(w,r.amount:GetText()) end
    end)
    r.other=push(r,'Erledigt',848,-6,104,28,function()
      local w=r.w;if not w then return end
      if w.myClaim>w.myDelivered then A:DropWanted(w)
      else A:Confirm(A:Tr('Gesuch schließen?\n\n%d× %s'):format(w.quantity,w.name),function() A:CloseWanted(w) end) end
    end)
    r:EnableMouse(true)
    r:SetScript('OnEnter',function(self)
      local w=self.w;if not w or not GameTooltip then return end
      GameTooltip:SetOwner(self,'ANCHOR_CURSOR')
      GameTooltip:AddLine(('%d× %s'):format(w.quantity,w.name),1,.84,.46)
      if (w.note or '')~='' then GameTooltip:AddLine(w.note,1,1,1,true) end
      if (w.farmers or '')~='' then GameTooltip:AddLine(A:Tr('Es farmen: %s'):format(w.farmers),.87,.84,.78,true) end
      if w.inBank>0 then GameTooltip:AddLine(A:Tr('%d liegen in der Gildenbank und können bestellt werden.'):format(w.inBank),.37,.91,.54,true) end
      if w.myClaim>w.myDelivered then
        GameTooltip:AddLine((w.recipient or '')~='' and A:Tr('Per Post an %s schicken oder in die Gildenbank legen, dann „Abgegeben“.'):format((w.recipient:gsub('%-Forever$','')))
          or A:Tr('In die Gildenbank legen, dann „Abgegeben“.'),.97,.74,.27,true)
      end
      GameTooltip:Show()
    end)
    r:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
    W.rows[i]=r
  end
  W.empty=text(wp,'GameFontHighlight',30,-120,930,'',COLORS.muted)
  W.hint=text(wp,'GameFontHighlightSmall',24,-424,640,'Neue Gesuche und Zusagen überträgt der Companion nach /reload.',COLORS.muted)
  W.pager=text(wp,'GameFontNormalSmall',672,-424,120,'',COLORS.muted)
  local function page(d) W.offset=W.offset+d*W.size;A:RefreshUI() end
  push(wp,'Zurück',796,-414,90,30,function() page(-1) end)
  push(wp,'Weiter',890,-414,90,30,function() page(1) end)
  wp:EnableMouseWheel(true);wp:SetScript('OnMouseWheel',function(_,d) page(d>0 and -1 or 1) end)
  A._wantedPanel=W
  A._refreshWantedPanel=function()
    local list=A:WantedList()
    W.offset=math.max(0,math.min(W.offset,math.max(0,#list-1)));W.offset=W.offset-W.offset%W.size
    for i,r in ipairs(W.rows) do
      local w=list[W.offset+i];r.w=w
      if not w then r:Hide()
      else
        local free=w.quantity-w.claimed
        local mine=w.myClaim>w.myDelivered
        r.icon:SetTexture(w.itemId>0 and itemIcon(w.itemId) or 'Interface\\Icons\\INV_Misc_QuestionMark')
        fitText(r.title,('%d× %s'):format(w.quantity,w.name),328,60)
        fitText(r.sub,(w.bank and A:Tr('Für die Gildenbank') or w.own and A:Tr('Dein Gesuch') or A:Tr('Für %s'):format(tostring(w.requester or '?')))..((w.note or '')~='' and ' · '..w.note or ''),328,70)
        local state,color=A:Tr('Noch %d zu farmen'):format(math.max(0,free)),COLORS.warn
        if w.status=='done' then state,color=A:Tr('Erfüllt'),COLORS.green
        elseif mine then state,color=A:Tr('Du farmst %d'):format(w.myClaim-w.myDelivered),COLORS.green
        elseif free<=0 then state,color=A:Tr('Vergeben'),COLORS.muted end
        if w.pending then state=state..' · '..A:Tr('wartet auf /reload') end
        fitText(r.state,state,268,60);r.state:SetTextColor(rgb(color))
        fitText(r.who,A:Tr('%d von %d abgegeben'):format(w.delivered,w.quantity)..((w.farmers or '')~='' and ' · '..w.farmers or ''),268,70)
        local open=w.status=='open' and w.id~=nil
        local canFarm=open and not mine and free>0 and (not w.own or w.bank)
        local id=tostring(w.id)..':'..free
        if r.shownFor~=id then r.shownFor=id;r.amount:SetText(tostring(math.max(1,free))) end
        if canFarm then r.amount:Show() else r.amount:Hide() end
        if canFarm or open and mine then fitText(r.main.caption,mine and A:Tr('Abgegeben') or A:Tr('Ich farme das'),99);r.main:Show() else r.main:Hide() end
        if open and (mine or w.canClose) then fitText(r.other.caption,mine and A:Tr('Doch nicht') or w.own and A:Tr('Erledigt') or A:Tr('Schließen'),85);r.other:Show() else r.other:Hide() end
        r:Show()
      end
    end
    W.empty:SetText(#list>0 and '' or A:WantedReady() and A:Tr('Gerade sucht niemand etwas. Trag oben ein, was du brauchst.')
      or A:Tr('Noch keine Gesuche geladen. Dafür muss der Companion laufen und mit eurer Website verbunden sein; danach einmal /reload.'))
    W.pager:SetText(#list>W.size and A:Tr('Seite %d/%d'):format(W.offset/W.size+1,math.ceil(#list/W.size)) or '')
  end
end
function A:RefreshOrdersTab() if window:IsShown() and active=='bank' then self:RefreshUI() end end

-- Help & feedback: three clear choices, one short form, the own reports beside it.
local fb=panels.feedback
panelSurface(fb,0,0,1004,469)
text(fb,'GameFontNormalLarge',22,-16,470,'Hilfe & Feedback',COLORS.gold)
text(fb,'GameFontHighlightSmall',22,-42,470,'Deine Meldung geht an das Banklord-Projekt. Keine Konto- oder Charakterdaten.',COLORS.muted)
local fbKind,fbArea,fbHelp='bug',1,1
local fbKindButtons={}
for i,k in ipairs(A.FeedbackKinds) do
  fbKindButtons[k.key]=push(fb,k.caption,22+(i-1)*158,-64,150,30,function() fbKind=k.key;A:RefreshUI() end)
end
local fbKindHint=text(fb,'GameFontHighlightSmall',24,-100,470,'',COLORS.muted)
local fbAreaButton=push(fb,'',22,-124,230,26,function() fbArea=fbArea%#A.FeedbackAreas+1;A:RefreshUI() end)
local fbHelpButton=push(fb,'',262,-124,230,26,function() fbHelp=fbHelp%#A.FeedbackHelp+1;A:RefreshUI() end)
local fbTitleLabel=text(fb,'GameFontNormalSmall',24,-160,470,'Kurzer Titel',COLORS.gold)
local fbTitle=entry(fb,28,-176,462,120)
local fbTextLabel=text(fb,'GameFontNormalSmall',24,-210,470,'',COLORS.gold)
backdrop(fb,22,-228,470,166,.03,.028,.024,.92)
local fbScroll=CreateFrame('ScrollFrame','BanklordFeedbackScroll',fb,'UIPanelScrollFrameTemplate')
fbScroll:SetPoint('TOPLEFT',fb,'TOPLEFT',28,-233)
fbScroll:SetSize(436,156)
local fbText=CreateFrame('EditBox','BanklordFeedbackText',fbScroll)
if fbText.SetMultiLine then fbText:SetMultiLine(true) end
if fbText.SetFontObject then fbText:SetFontObject(ChatFontNormal or GameFontHighlight) end
fbText:SetWidth(430);fbText:SetHeight(156)
fbText:SetAutoFocus(false)
fbText:SetMaxLetters(2000)
fbText:SetScript('OnEscapePressed',function(self) self:ClearFocus() end)
if fbScroll.SetScrollChild then fbScroll:SetScrollChild(fbText) end
local fbFocus=CreateFrame('Button',nil,fb)
fbFocus:SetPoint('TOPLEFT',fb,'TOPLEFT',22,-228);fbFocus:SetSize(470,166)
if fbFocus.SetFrameLevel then fbFocus:SetFrameLevel(math.max(1,(fbScroll:GetFrameLevel() or 2)-1)) end
fbFocus:SetScript('OnClick',function() fbText:SetFocus() end)
text(fb,'GameFontHighlightSmall',24,-400,470,'Wird beim nächsten /reload über den Companion gesendet. Bitte niemals Passwörter eintragen.',COLORS.muted)
push(fb,'Absenden',22,-430,170,30,function()
  local f={area=A.FeedbackAreas[fbArea].key,help=A.FeedbackHelp[fbHelp].key,text=fbText:GetText()}
  if fbKind=='language' then f.language=fbTitle:GetText() else f.title=fbTitle:GetText() end
  local ok,why=A:QueueFeedback(fbKind,f)
  if not ok then A:Message(why);return end
  fbTitle:SetText('');fbText:SetText('');fbTitle:ClearFocus();fbText:ClearFocus()
  A:Message(A:Tr('Danke! Deine Meldung wird beim nächsten /reload gesendet.'))
  A:RefreshUI()
end)
push(fb,'Leeren',202,-430,120,30,function() fbTitle:SetText('');fbText:SetText('') end)
-- Right side: own reports with status and answer.
backdrop(fb,512,-14,1,440,.42,.34,.22,.7)
text(fb,'GameFontNormal',530,-18,450,'Meine Meldungen',COLORS.gold)
text(fb,'GameFontHighlightSmall',530,-38,450,'Status und Antworten erscheinen nach dem nächsten /reload.',COLORS.muted)
local fbRows={}
for i=1,8 do
  local r={}
  r.title=text(fb,'GameFontHighlight',530,-62-(i-1)*48,330,'',COLORS.bright)
  r.status=text(fb,'GameFontNormalSmall',870,-62-(i-1)*48,115,'',COLORS.green)
  r.reply=text(fb,'GameFontHighlightSmall',540,-80-(i-1)*48,440,'',COLORS.muted)
  fbRows[i]=r
end
local fbEmpty=text(fb,'GameFontHighlightSmall',530,-64,450,'Du hast noch nichts gemeldet.',COLORS.muted)
local fbHints={bug='Was ist passiert? Wie kann man es nachstellen?',idea='Was soll besser werden, und wie stellst du es dir vor?',language='Anmerkungen (optional)'}
local fbIcons={bug='|TInterface\\Icons\\INV_Misc_Bug_02:14|t ',idea='|TInterface\\Icons\\INV_Misc_Note_01:14|t ',language='|TInterface\\Icons\\INV_Misc_Book_09:14|t '}
local function refreshFeedback()
  for _,k in ipairs(A.FeedbackKinds) do
    local b=fbKindButtons[k.key];b.blSelected=k.key==fbKind;colorButton(b,b.blSelected)
    if k.key==fbKind then fbKindHint:SetText(A:Tr(k.hint)) end
  end
  fitText(fbAreaButton.caption,A:Tr('Betrifft: %s'):format(A:Tr(A.FeedbackAreas[fbArea].caption)),210)
  fitText(fbHelpButton.caption,A:Tr('Hilfe beim Übersetzen: %s'):format(A:Tr(A.FeedbackHelp[fbHelp].caption)),210)
  if fbKind=='language' then fbHelpButton:Show() else fbHelpButton:Hide() end
  fbTitleLabel:SetText(A:Tr(fbKind=='language' and 'Welche Sprache?' or 'Kurzer Titel'))
  fbTextLabel:SetText(A:Tr(fbHints[fbKind]))
  local rows=A:FeedbackOverview()
  for i,r in ipairs(fbRows) do
    local row=rows[i]
    if row then
      fitText(r.title,(fbIcons[row.kind] or '')..(row.number and ('#'..row.number..' ') or '')..tostring(row.title or ''),330,60)
      r.status:SetText(A:Tr(A.FeedbackStatus[row.status] or tostring(row.status)))
      fitText(r.reply,row.reply~='' and A:Tr('Antwort: %s'):format(row.reply) or '',440,90)
      r.title:Show();r.status:Show();r.reply:Show()
    else r.title:Hide();r.status:Hide();r.reply:Hide() end
  end
  if #rows==0 then fbEmpty:Show() else fbEmpty:Hide() end
end
A._refreshFeedbackPanel=refreshFeedback

search:SetScript('OnTextChanged',function(self,userInput)
  if userInput then itemOffset=0;A:RefreshUI()end
end)
search:SetScript('OnEnterPressed',function(self)self:ClearFocus()end)

local function buildItemIndex(scan)
  local items={}
  for _,raw in ipairs(scan and scan.items or {}) do
    local quality,level,class,subclass=itemProperties(raw.itemID)
    local shown=itemName(raw)
    items[#items+1]={
      id=raw.itemID,key=raw.itemKey,link=raw.itemLink,name=shown,
      count=tonumber(raw.count) or 0,quality=quality,level=level,
      class=class or A:Tr('Weitere Gegenstände'),subclass=subclass,
      iconTexture=raw.iconTexture,
    }
  end
  return items
end
local function repaintCategories()
  categories=buildCategories(catalogItems)
  local selectedFound=false
  for _,row in ipairs(categories) do if row.key==activeCategory then selectedFound=true end end
  if not selectedFound then activeCategory='all' end
  for i,item in ipairs(categories) do
    local b=categoryButtons[i]
    if not b then
      b=categoryButton(categoryContent,154,26,function(self)
        local candidate=categories[self.index]
        if candidate then
          if candidate.depth==0 and candidate.key~='all' then
            expandedCategories[candidate.key]=not expandedCategories[candidate.key]
          end
          activeCategory=candidate.key
          itemOffset=0
          A:RefreshUI()
        end
      end)
      categoryButtons[i]=b
    end
    b.index=i
    b:ClearAllPoints()
    b:SetPoint('TOPLEFT',categoryContent,'TOPLEFT',0,-(i-1)*28)
    local prefix=item.depth==1 and '   ' or (item.key=='all' and '' or (expandedCategories[item.key] and '- ' or '+ '))
    fitText(b.caption,prefix..item.caption,94,36)
    b.count:SetText(tostring(item.count))
    -- Exact same stone for every category; active = gold frame, not yellow fill.
    b.bg:SetVertexColor(.82,.80,.78,.97)
    for _,edge in ipairs(b.selectedEdges) do
      if item.key==activeCategory then edge:Show() else edge:Hide() end
    end
    for _,glow in ipairs(b.selectedGlows) do
      if item.key==activeCategory then glow:Show() else glow:Hide() end
    end
    b.caption:SetTextColor(.95,.91,.84)
    b.count:SetTextColor(item.key==activeCategory and 1 or .84,
      item.key==activeCategory and .84 or .78,item.key==activeCategory and .46 or .68)
    b:Show()
  end
  for i=#categories+1,#categoryButtons do categoryButtons[i]:Hide()end
  local contentHeight=math.max(407,#categories*28)
  categoryContent:SetHeight(contentHeight)
  local maximum=math.max(0,contentHeight-categoryScroll:GetHeight())
  categorySlider:SetMinMaxValues(0,maximum)
  categorySlider:SetValue(math.max(0,math.min(maximum,categorySlider:GetValue())))
  -- Stone thumb keeps a constant 34-unit shape, matching the Auction filter tile.
  updateCategoryThumb(categorySlider:GetValue())
  if maximum==0 then categorySlider:Hide() else categorySlider:Show() end
end

function A:RefreshUI()
  if not self.db then return end
  updateWindowBackdrop()
  backgroundOption:SetChecked(self.db.settings and self.db.settings.solidBackground==true or false)
  local scan=latestScan()
  refreshGuildTitle()
  local loading=self:StockProgress()
  local left=scan and scan.shared and #(scan.hiddenTabs or '') or 0
  fitText(subtitle,loading and A:Tr('Neuer Bankbestand wird empfangen: %d %%'):format(loading) or
    scan and scan.shared and A:Tr('Bankbestand vom %s, geteilt von %s'):format(snapshotTime(scan),tostring(scan.sharedBy or '?'))..(left>0 and A:Tr(' (%d Fächer nicht geteilt)'):format(left) or '') or scan and
    A:Tr('Letzte Inventur: %s   |   %s/%s Fächer'):format(snapshotTime(scan),tostring(scan.scannedTabs or '?'),tostring(scan.totalTabs or '?')) or
    A:Tr('Noch kein Bankbestand. Er kommt von selbst, sobald jemand aus der Gilde ihn teilt, oder wenn du die Gildenbank öffnest.'),775,104)
  local cartRows,positions,units=cartInfo()
  fitText(footerCart.caption,A:Tr('Warenkorb: %d Pos. / %d Stk.'):format(positions,units),footerCart:GetWidth()-22,40)
  footerLeft:SetText(A:Tr('Bestand vom letzten Scan · Neues wird beim /reload übertragen · Addon %s'):format(tostring(A.version)))
  -- Tabs: "Aufträge" only for bank managers, officers and admins.
  local manager=self:IsBankManager()
  if active=='bank' and not manager then active='items' end
  local shown={}
  for _,t in ipairs(tabDefs) do if t[1]~='bank' or manager then shown[#shown+1]=t[1] end end
  local gap=(987-#shown*TAB_W)/math.max(1,#shown-1)
  for i,key in ipairs(shown) do tabs[key]:ClearAllPoints();tabs[key]:SetPoint('TOPLEFT',window,'TOPLEFT',18+(i-1)*(TAB_W+gap),-72);tabs[key]:Show() end
  if not manager then tabs.bank:Hide() end
  if manager then
    local open=#self:OpenManageOrders()+#self:OrderRequests()
    fitText(tabs.bank.caption,open>0 and A:Tr('Aufträge (%d)'):format(open) or A:Tr('Aufträge'),TAB_W-19)
  end
  for key,panel in pairs(panels) do if key==active then panel:Show()else panel:Hide()end end
  for key,b in pairs(tabs) do
    b.blSelected=key==active
    colorButton(b,b.blSelected)
  end

  if active=='items' then
    catalogItems=buildItemIndex(scan)
    repaintCategories()
    filtered={}
    local q=(search:GetText() or ''):lower()
    for _,item in ipairs(catalogItems) do
      local inClass=activeCategory=='all' or activeCategory==item.class or
        activeCategory==item.class..'\031'..(item.subclass or '')
      if inClass and (q=='' or item.name:lower():find(q,1,true) or
        tostring(item.id):find(q,1,true) or item.class:lower():find(q,1,true)) then
        filtered[#filtered+1]=item
      end
    end
    table.sort(filtered,function(a,b)
      if sortMode=='stock' and a.count~=b.count then return a.count>b.count end
      if sortMode~='name' and sortMode~='stock' then
        local x,y=tonumber(a[sortMode]) or 0,tonumber(b[sortMode]) or 0
        if x~=y then return x>y end
      end
      local an=a.name:lower();local bn=b.name:lower()
      if an==bn then return tostring(a.key)<tostring(b.key)end
      return an<bn
    end)
    itemOffset=math.max(0,math.min(itemOffset,math.max(0,#filtered-ROWS)))
    sortButton.caption:SetText(A:Tr(({stock='Bestand',quality='Seltenheit',level='Stufe'})[sortMode] or 'Name'))
    pager:SetText(#filtered==0 and A:Tr('Keine Treffer') or
      A:Tr('Treffer %d–%d von %d'):format(itemOffset+1,math.min(#filtered,itemOffset+ROWS),#filtered))
    for i,r in ipairs(results) do
      local item=filtered[itemOffset+i]
      if item then
        r.icon:SetTexture(itemIcon(item.id,item.iconTexture))
        fitText(r.name,item.name,365,65)
        r.name:SetTextColor(itemColor(item.quality))
        r.stock:SetText(self:OrderableCount(item.key,item.count)>0 and A:Tr('%s Stk.'):format(tostring(item.count)) or A:Tr('Nur ansehen'))
        r.bg:SetVertexColor(item.key==selectedKey and .30 or (i%2==0 and .092 or .12),
          item.key==selectedKey and .23 or .093,item.key==selectedKey and .11 or .088,.91)
        r:Show()
      else r:Hide()end
    end
    local chosen
    for _,item in ipairs(filtered) do if item.key==selectedKey then chosen=item;break end end
    if not chosen and filtered[1] then selectedKey=filtered[1].key;chosen=filtered[1]end
    if chosen then
      if lastDetailKey~=chosen.key then qty:SetText('1');lastDetailKey=chosen.key end
      detailIcon:SetTexture(itemIcon(chosen.id,chosen.iconTexture))
      detailTooltipButton.currentItem=chosen
      fitText(detailName,chosen.name,nil,31)
      detailName:SetTextColor(itemColor(chosen.quality))
      detailType:SetText(A:Tr('Kategorie: %s'):format(prefixChars(chosen.class,25))..'\n'..prefixChars(chosen.subclass or '',26))
      detailLevel:SetText(A:Tr('Stufe %s  -  Item-ID %s'):format(tostring(chosen.level or '?'),tostring(chosen.id)))
      local free=self:OrderableCount(chosen.key,chosen.count)
      if free<(chosen.count or 0) then
        detailStock:SetText(A:Tr('Inventur: %s Stück (%s nur ansehen)'):format(tostring(chosen.count),tostring(chosen.count-free)))
      else detailStock:SetText(A:Tr('Inventur: %s Stück'):format(tostring(chosen.count))) end
      if A.UpdateQtyHint then A.UpdateQtyHint() end
      if free>0 then addButton:Enable() else addButton:Disable() end
    else
      lastDetailKey=nil
      detailIcon:SetTexture('Interface\\Icons\\INV_Misc_QuestionMark')
      detailTooltipButton.currentItem=nil
      detailName:SetText(A:Tr('Kein Gegenstand ausgewählt'))
      detailType:SetText('');detailLevel:SetText('');detailStock:SetText('')
      addButton:Disable()
    end
    detailSnapshot:SetText(A:Tr('Snapshot: %s\nMengen können inzwischen abweichen.'):format(snapshotTime(scan)))
  elseif active=='cart' then
    cartOffset=math.max(0,math.min(cartOffset,math.max(0,#cartRows-8)))
    local limit,used=self:WeeklyLimit()
    cartSummary:SetText(A:Tr('%d Positionen  ·  %d Stück  ·  lokal'):format(positions,units)..(limit and A:Tr('  ·  Wochenlimit %d/%d'):format(used,limit) or ''))
    for i,r in ipairs(cartButtons) do
      local row=cartRows[cartOffset+i]
      if row then
        r.icon:SetTexture(itemIcon(row.info.id))
        fitText(r.name,row.info.name or tostring(row.key),395,65)
        r.count:SetText('× '..tostring(row.info.quantity or 0))
        r:Show()
      else r:Hide()end
    end
    cartPage:SetText(positions==0 and A:Tr('Warenkorb ist leer.') or
      A:Tr('Positionen %d–%d von %d'):format(cartOffset+1,math.min(#cartRows,cartOffset+8),#cartRows))
    local orders,stamp,hidden=A:GetOrderOverview()
    local all=#orders
    orderRows.offset=math.max(0,math.min(orderRows.offset or 0,all-#orderRows))
    for _=1,orderRows.offset do table.remove(orders,1) end
    for i,r in ipairs(orderRows) do
      local row=orders[i]
      if i==#orderRows and #orders>#orderRows then
        row={title=A:Tr('… und %d weitere'):format(#orders-#orderRows+1),status=A:Tr('Mausrad: weitere Bestellungen'),more=true}
      end
      r.row=row
      if row then r.title:SetText(row.title);r.status:SetText(row.status);r:Show() else r:Hide() end
    end
    if #orders==0 then
      orderEmpty:SetText((hidden or 0)>0 and A:Tr('Keine offenen Bestellungen.') or not A:OrdersViaWebsite() and A:Tr('Noch keine Bestellungen.\n\nWarenkorb füllen und unten auf „Bestellung absenden“ klicken. Sie geht im Spiel direkt an eure Bankverwaltung.') or A:Tr('Noch keine Bestellungen.\n\nWarenkorb füllen und unten auf „Bestellung absenden“ klicken. Der Companion überträgt sie nach /reload oder Logout.'))
      orderEmpty:Show()
    else orderEmpty:Hide() end
    orderStamp.all:SetChecked(A.db and A.db.showAllOrders and true or false)
    orderStamp.allText:SetText(A.db and A.db.showAllOrders and A:Tr('Erledigte zeigen') or A:Tr('Erledigte zeigen (%d ausgeblendet)'):format(hidden or 0))
    local canCancel=false
    for i=1,#orderRows do local o=orders[i] and orders[i].order; if orders[i] and orders[i].game and orders[i].open then canCancel=true end; if o and A:IsCancellable(o) then canCancel=true end end
    orderStamp.hint:SetText(canCancel and A:Tr('Rechtsklick auf eine Bestellung: stornieren') or '')
    orderStamp:SetText(not A:OrdersViaWebsite() and A:Tr('Bestellungen laufen direkt im Spiel') or stamp and A:Tr('Serverstand: %s'):format(stamp) or A:Tr('Serverstand: noch keiner (Companion?)'))
    if positions==0 then submitButton:Disable() else submitButton:Enable() end
  elseif active=='bank' then
    local bankOpen=self:IsGuildBankOpen()
    local place=self.mailOpen and A:Tr('Briefkasten geöffnet') or bankOpen and A:Tr('Gildenbank geöffnet') or A:Tr('Gildenbank geschlossen')
    ob.state:SetText(place..'   ·   '..(scan and A:Tr('Bestand vom %s'):format(snapshotTime(scan)) or A:Tr('Noch kein Scan'))..(self:AcceptedOnTheWay()>0 and '   ·   '..A:Tr('Angenommen, noch auf dem Weg zur Website: %d (/reload)'):format(self:AcceptedOnTheWay()) or ''))
    local asks=#self:OrderRequests()
    if asks>0 then fitText(ob.ask.caption,A:Tr('Neue Anfragen: %d'):format(asks),150);ob.ask:Show() else ob.ask:Hide() end
    local orders=self:OpenManageOrders()
    ob.offset=math.max(0,math.min(ob.offset,math.max(0,#orders-1)))
    ob.offset=ob.offset-(ob.offset%ob.size)
    local stock=self:BankStockNow()
    for i,r in ipairs(ob.rows) do
      local o=orders[ob.offset+i]
      r.order=o
      if o then
        local who=(o.recipient~='' and o.recipient) or o.requester or '?'
        local status,tone,action,possible=self:OrderRowState(o,stock)
        r.id:SetText((o.urgent and '|cffff6060!|r' or '')..'#'..tostring(o.id))
        fitText(r.who,who,140,30)
        fitText(r.items,self:OrderSummary(o),262,52)
        fitText(r.status,status,250,50)
        r.status:SetTextColor(rgb(ob.tone[tone] or COLORS.bright))
        r.action=action
        if action then
          fitText(r.go.caption,self:ActionCaption(action),93)
          r.go:SetEnabled(possible==true);r.go:Show()
        else r.go:Hide() end
        r.no:SetEnabled(not self:OrderBlocked(o.id));r.no:Show()
        r:Show()
      else r:Hide() end
    end
    local live=self:LiveNewOrders()
    local way,stuck,scans=self:OrdersOnTheWay()
    ob.empty:SetText(#orders==0 and (way>0 and (scans>0
      and A:Tr('%d Bestellung(en) warten auf eine neue Inventur.\n\nBitte einmal die Gildenbank öffnen, den Scan abwarten und /reload eingeben.'):format(scans)
      or stuck>0
      and A:Tr('%d Bestellung(en) von diesem PC wurden noch nicht abgeholt.\n\nBitte prüfe, ob der Companion läuft. Danach /reload eingeben.'):format(way)
      or A:Tr('%d Bestellung(en) von diesem PC sind gerade unterwegs zur Website.\n\nWarte etwa eine halbe Minute und gib dann /reload ein.'):format(way)) or A:Tr('Keine offenen Bestellungen.')..
      (live>0 and '\n\n'..A:Tr('%d neue Bestellung(en) im Spiel – sichtbar nach /reload.'):format(live) or '')) or '')
    fitText(ob.all.caption,self.mailOpen and A:Tr('Alle versenden') or A:Tr('Alle entnehmen'),131)
    ob.all:SetEnabled(#orders>0 and (self.mailOpen or bankOpen) and true or false)
    fitText(ob.scan.caption,self.scanRun and A:Tr('Scan abbrechen') or A:Tr('Bank neu scannen'),131)
    fitText(ob.tidy.caption,self.tidy and A:Tr('Anhalten (%d/%d)'):format(self.tidy.done,self.tidy.total) or A:Tr('Fach aufräumen'),117)
    ob.tidy:SetEnabled(bankOpen and not self.scanRun and not self.withdraw and true or false)
    ob.scan:SetEnabled(bankOpen and true or false)
    local pages=math.max(1,math.ceil(#orders/ob.size))
    ob.pager:SetText(#orders>0 and (#orders==1 and A:Tr('1 Auftrag · Seite %d/%d'):format(ob.offset/ob.size+1,pages) or A:Tr('%d Aufträge · Seite %d/%d'):format(#orders,ob.offset/ob.size+1,pages)) or '')
  elseif active=='wanted' then
    A._refreshWantedPanel()
  elseif active=='feedback' then
    refreshFeedback()
  elseif active=='advanced' then
    local rec=self:StockSharing()
    local own=rec and self:OwnStockScan()
    advanced.shareState:SetText(rec==nil and A:Tr('Bankbestand im Spiel teilen: noch nicht ausgewählt') or not rec and A:Tr('Bankbestand im Spiel teilen: aus')
      or A:Tr('Bankbestand im Spiel teilen: an, %d Fächer ausgenommen'):format(#(own and (self:HiddenStockTabs(own)) or rec.hidden or '')))
    peerStatus:SetText(A:Tr('Eingänge: %d   ·   Ausgänge: %d'):format(
      #(self.db.peerInbox or {}),#(self.db.peerOutbox or {})))
  end
end
-- Re-applies every static label in the active language (see A:Tr).
function A:ApplyUILocale()
  for _,entry in ipairs(localized) do
    if entry.fit then fitText(entry.font,A:Tr(entry.source),entry.fit)
    else entry.font:SetText(A:Tr(entry.source)) end
  end
  refreshGuildTitle()
  if window:IsShown() then self:RefreshUI() end
end
function A:ToggleUI()
  if window:IsShown() then window:Hide()
  else self:RefreshUI();window:Show();if self.UpdateMinimapBadge then self:UpdateMinimapBadge(false) end end
end
-- "?" next to the close button: short help for the tab that is open right now.
function A:ShowTabHelp()
  local steps
  if active=='items' then steps={A:Tr('1. Gegenstand suchen und anklicken.'),A:Tr('2. Menge eintragen und in den Warenkorb legen.'),A:Tr('3. Zum Reiter „Warenkorb“ wechseln und bestellen.'),A:Tr('Tipp: Nicht in der Bank? Unter „Gesuche“ kannst du die Gilde fragen.')}
  elseif active=='cart' then steps={A:Tr('1. Mengen prüfen.'),A:Tr('2. Bestellen.'),A:OrdersViaWebsite() and A:Tr('3. „Jetzt übertragen“ klicken. Erst dann kommt die Bestellung an.') or A:Tr('3. Fertig. Die Bestellung geht von selbst an eure Bankverwaltung, auch wenn gerade niemand online ist.'),A:Tr('Danach prüft die Bankverwaltung deine Bestellung und schickt dir alles per Post.')}
  elseif active=='wanted' then steps={A:Tr('Du suchst etwas: Gegenstand und Menge eintragen, dann „Gesuch eintragen“.'),A:Tr('Du willst helfen: „Ich farme das“ klicken, farmen, in die Gildenbank legen, „Abgegeben“ klicken.'),A:Tr('Zum Schluss „Jetzt übertragen“ klicken, damit die Gilde es sieht.')}
  elseif active=='bank' then steps={A:Tr('1. Gildenbank öffnen und „Alle entnehmen“ klicken.'),A:Tr('2. Briefkasten öffnen und „Alle versenden“ klicken.'),A:Tr('3. Briefkasten schließen und „Jetzt übertragen“ klicken.'),A:Tr('„Fach aufräumen“ legt Stapel zusammen und sortiert das offene Bankfach. Es wird nichts entnommen.')}
  elseif active=='feedback' then steps={A:Tr('Fehler, Idee oder Sprachwunsch auswählen, kurz beschreiben und absenden.'),A:Tr('Die Meldung geht beim nächsten /reload raus. Die Antwort steht auf der Website unter „Hilfe & Feedback“.')}
  elseif active=='advanced' then steps={A:Tr('Hier stellst du Aussehen, Sprache und Zusatzfunktionen ein. Du musst nichts ändern, um zu bestellen.')}
  end
  local caption=active
  for _,def in ipairs(tabDefs) do if def[1]==active then caption=A:Tr(def[2]) end end
  local body=A:Tr('So geht es:')..'\n\n'..table.concat(steps or {},'\n\n')..'\n\n'..A:Tr('Klappt etwas nicht?')..'\n\n'..
    A:Tr('Nichts Neues zu sehen? /reload eingeben. Hilft das nicht, prüfe am PC, ob der Companion läuft.')..'\n\n'..A:Tr('Anleitungen mit Bildern findest du auf der Website unter „Hilfe & Feedback“.')
  self:ShowTextWindow(A:Tr('Banklord-Hilfe: %s'):format(caption),'',body,false)
end
do
  local help=push(window,'?',WINDOW_W-68,-6,30,27,function() A:ShowTabHelp() end)
  help:SetScript('OnEnter',function(self) if GameTooltip then GameTooltip:SetOwner(self,'ANCHOR_BOTTOM');GameTooltip:SetText(A:Tr('Hilfe zu diesem Reiter'));GameTooltip:Show() end end)
  help:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
end
function A:ShowTab(key) active=key;self:RefreshUI();window:Show() end
function A:OpenCartUI()
  active='cart';self:RefreshUI();window:Show()
end
function A:OpenFeedbackUI()
  active='feedback';self:RefreshUI();window:Show()
end
