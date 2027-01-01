local M=require("model")
local A=require("wheel_actions")
local Options=require("wheel_options")
local tr=M.text
local W={}
local function rgb(r,g,b) return Color{r=r,g=g,b=b} end
local bg,base,hover,active,accent,white=rgb(29,31,37),rgb(54,58,68),rgb(64,103,179),
  rgb(48,71,109),rgb(140,195,255),rgb(239,243,250)

local function fill(gc,color,x,y,w,h)
  gc.color=color
  gc:fillRect(Rectangle(x,y,w,h))
end

local function label(gc,text,x,y)
  local size=gc:measureText(text)
  gc.color=white
  gc:fillText(text,x-size.width//2,y-size.height//2)
end

local function polar(x,y,r,a)
  return x+r*math.sin(a),y-r*math.cos(a)
end

local function sector(gc,cx,cy,inner,outer,angle,step,color)
  local count=math.ceil(outer*step/3)
  local function at(r,i)
    local span=step-1.6/r
    return polar(cx,cy,r,angle+span*(i/count-0.5))
  end
  gc.color=color
  gc:beginPath()
  gc:moveTo(at(outer,0))
  for i=1,count do gc:lineTo(at(outer,i)) end
  for i=count,0,-1 do gc:lineTo(at(inner,i)) end
  gc:closePath()
  gc:fill()
end

local function icon(gc,id,x,y)
  gc:drawThemeImage("tool_"..id,Point(math.floor(x+0.5)-8,math.floor(y+0.5)-8))
end

local function ring(gc,items,cx,cy,r,hot,selected)
  local step=M.tau/#items
  gc.antialias=true
  for i,id in ipairs(items) do
    local a=(i-1)*step
    sector(gc,cx,cy,17,r,a,step,i==hot and hover or id==selected and active or base)
    if id==selected or i==hot then
      sector(gc,cx,cy,r-3,r,a,step,i==hot and white or accent)
    end
    icon(gc,id,polar(cx,cy,(r+17)*0.5,a))
  end
end

-- Angles are measured clockwise from twelve o'clock, as on the inner ring.
local function fanStep(count)
  return math.min(.68,math.pi/count)
end

local function actionAt(dx,dy,angle,count)
  local delta=(math.atan(dx,-dy)-angle+math.pi)%M.tau-math.pi
  local index=math.floor(delta/fanStep(count)+count/2)+1
  if index>=1 and index<=count then return index end
end

local function drawFan(gc,row,id,cx,cy,r,angle,selected)
  local step=fanStep(#row)
  for i,item in ipairs(row) do
    local a=angle+(i-(#row+1)/2)*step
    local set=A.active(id,item)
    sector(gc,cx,cy,r+3,r+37,a,step,bg)
    sector(gc,cx,cy,r+5,r+35,a,step,i==selected and hover or set and active or base)
    if set or i==selected then
      sector(gc,cx,cy,r+32,r+35,a,step,i==selected and white or accent)
    end
    local x,y=polar(cx,cy,r+19,a)
    x,y=math.floor(x+.5),math.floor(y+.5)
    local mark=item.def.mark
    if item.n then
      label(gc,tostring(item.n)..(item.def.unit=="%" and "%" or ""),x,y)
    elseif mark=="yes" or mark=="no" then
      local color=mark=="yes" and rgb(144,236,180) or rgb(255,172,165)
      for k=-4,4 do
        fill(gc,color,x+k-1,y+(mark=="yes" and (k< -1 and k+4 or 2-k) or k)-1,2,2)
        if mark=="no" then fill(gc,color,x+k-1,y-k-1,2,2) end
      end
    elseif mark=="outline" or mark=="solid" then
      icon(gc,(mark=="solid" and "filled_" or "")..id:gsub("^filled_",""),x,y)
    elseif mark:find("_") then
      gc:drawThemeImage(mark,Point(x-4,y-4))
    else label(gc,tr(mark),x,y) end
  end
end

-- The shortcut consumes the original mouse-down before a Lua canvas can
-- capture it. Cover the editor with a copy of its own window for this gesture.
-- Screenshot creates a temporary sprite. Never close a pre-existing document.
local function backdrop()
  local original,open=app.sprite,app.sprites
  local w,h=app.window.width,app.window.height
  app.command.Screenshot{save=false,srgb=false}
  local shot=app.sprite
  if not shot or shot==original or shot.filename~="screenshot.png"
    or #app.sprites~=#open+1 then return end
  for _,s in ipairs(open) do if s==shot then return end end
  local ok,image=pcall(function() return shot.cels[1].image:clone() end)
  shot:close()
  if app.sprite~=original then app.sprite=original end
  if ok and image.width==w and image.height==h then return image end
end

-- Lua cannot rebuild a rectangular cel selection after a document switch.
-- In that case render a bounded preview directly from the current sprite.
local function preview()
  local e=app.editor
  local mouse,p,z=e.mousePos,e.spritePos,e.zoom
  local w,h=app.window.width,app.window.height
  local x,y=math.floor(mouse.x-z*p.x),math.floor(mouse.y-z*p.y)
  local sx,sy=math.max(0,math.floor(-x/z)),math.max(0,math.floor(-y/z))
  local sw=math.min(app.sprite.width,math.ceil((w-x)/z))-sx
  local sh=math.min(app.sprite.height,math.ceil((h-y)/z))-sy
  if sw<=0 or sh<=0 or sw*sh>8000000 then return end
  local image=Image(sw,sh,ColorMode.RGB)
  image:drawSprite(app.sprite,app.frame.frameNumber,Point(-sx,-sy))
  return image,x+sx*z,y+sy*z,sw*z,sh*z
end

-- The range getters return userdata. The setters require plain Lua tables.
local function list(values)
  local t={}
  for i=1,#values do t[i]=values[i] end
  return t
end

function W.pick(items,prefs)
  local mouse=app.editor.mousePos
  local current=app.tool.id
  local range=app.range
  local screen
  if range.type~=RangeType.CELS then screen=backdrop() end
  local px,py,pw,ph=0,0,app.window.width,app.window.height
  local isPreview=not screen
  if isPreview then screen,px,py,pw,ph=preview() end
  local scale=app.uiScale
  local r=math.max(51,4*#items+13)
  local rows,hasRows={},false
  for i,id in ipairs(items) do
    rows[i]=A.read(id,prefs)
    if #rows[i]>0 then hasRows=true end
  end
  local margin=hasRows and r+39 or math.max(66,r+5)
  local width,height=2*margin,2*margin+20
  local cw=math.ceil(app.window.width/scale)
  local ch=math.ceil(app.window.height/scale)
  local function clamp(p,n,limit) return math.max(0,math.min(p,limit-n)) end
  local left=clamp(mouse.x//scale-width//2,width,cw)
  local top=clamp(mouse.y//scale-margin,height,ch)
  local cx,cy=left+margin,top+margin
  local hot,chosen,settings,action
  local pending,fan,button,angle
  local dx,dy,outside
  local startX,startY
  local dragging=false
  local dlg=Dialog{notitlebar=true,resizeable=false}
  local function expand()
    fan=rows[hot]
    angle=(hot-1)*M.tau/#items
    -- The pointer may already be stationary beyond both rings at timeout.
    button=outside and actionAt(dx,dy,angle,#fan) or nil
    pending=nil
  end
  local delay=math.max(0,math.min(1000,tonumber(prefs.delay) or A.delay))
  local timer
  timer=Timer{interval=math.max(.01,delay/1000),ontick=function()
    timer:stop()
    if not pending then return end
    hot=pending
    pending,fan=nil,nil
    if #rows[hot]>0 then expand() end
    dlg:repaint()
  end}
  local function stopWaiting()
    if pending then timer:stop(); pending=nil end
  end
  local function track(ev,releasing)
    -- The popup can be shifted inwards at an edge, placing the original
    -- press over an icon. Measure motion from that press, not the hub.
    -- A queued release can still use the parent window's coordinates.
    -- Ignore small shifts caused by the border of the new dialog.
    if (ev.x-startX)^2+(ev.y-startY)^2>=6^2 then dragging=true end
    if not dragging then return end
    dx,dy=ev.x-cx,ev.y-cy
    outside=dx*dx+dy*dy>(r+3)^2
    local i=M.slot(dx,dy,#items)
    local oldHot,oldFan,oldButton=hot,fan,button
    if pending and pending~=i then stopWaiting() end
    local target=fan and actionAt(dx,dy,angle,#fan)
    if outside and target then
      -- A wide fan can cover adjacent tools. Keep its parent while aiming.
      stopWaiting()
      button=target
    elseif fan and i and i~=hot and not releasing and target then
      -- A straight path to the end of a wide fan can cross a neighbouring
      -- tool. Give the pointer time to reach the outer ring before switching.
      button=nil
      if not pending then
        pending=i
        timer.interval=math.max(.12,delay/1000)
        timer:start()
      end
    else
      button=nil
      if i~=hot then stopWaiting(); hot=i; fan=nil end
      -- Dwell follows the direction, even when a move skips the inner ring.
      if hot and not fan and not pending and #rows[hot]>0 then
        if delay==0 then expand()
        else pending=hot; timer.interval=delay/1000; timer:start() end
      end
    end
    if oldHot~=hot or oldFan~=fan or oldButton~=button then dlg:repaint() end
  end
  local function choose(i)
    stopWaiting()
    chosen=items[i]
    if i and button then action=fan[button] end
    dlg:close()
  end
  dlg:canvas{
    id="wheel",width=cw,height=ch,
    onpaint=function(ev)
      local gc=ev.context
      if isPreview then fill(gc,base,0,0,cw,ch) end
      if screen then
        gc:drawImage(screen,0,0,screen.width,screen.height,math.floor(px/scale),
          math.floor(py/scale),math.ceil(pw/scale),math.ceil(ph/scale))
      end
      local text=button and A.caption(fan[button]) or tr(hot and M.names[items[hot]] or "Settings")
      if fan and not button then
        local first=fan[1].def
        if first.mark=="yes" and #fan==2 and fan[2].def.label==first.label then
          text=tr(first.label)
        elseif first.min then text=tr(first.label) end
      end
      local half=gc:measureText(text).width//2+7
      local tx=math.max(half,math.min(cx,cw-half))
      local below=fan and math.abs(angle-math.pi)<.95+fanStep(#fan)*#fan/2
      local ty=cy+r+(below and 48 or 13)
      gc.antialias=true
      gc.color=bg
      gc:beginPath()
      gc:oval(Rectangle(cx-r-2,cy-r-2,2*r+4,2*r+4))
      gc:roundedRect(Rectangle(tx-half,ty-7,2*half,15),4,4)
      gc:fill()
      ring(gc,items,cx,cy,r,hot,current)
      icon(gc,"configuration",cx,cy)
      if fan then drawFan(gc,fan,items[hot],cx,cy,r,angle,button) end
      label(gc,text,tx,ty)
    end,
    onmousemove=track,
    onmousedown=function(ev)
      if ev.button==MouseButton.LEFT and (ev.x-cx)^2+(ev.y-cy)^2<16^2 then
        settings=true
      end
      track(ev,true)
      local inside=M.slot(ev.x-cx,ev.y-cy,#items,r)
      choose(ev.button==MouseButton.LEFT and (button and hot or inside) or nil)
    end,
    onmouseup=function(ev)
      if ev.button~=MouseButton.RIGHT then return end
      -- Use the release coordinates even if the last move was coalesced.
      track(ev,true)
      if dragging then choose(hot) end
    end,
    onkeydown=function(ev)
      if ev.code=="Escape" then ev.stopPropagation(); choose(nil)
      elseif ev.code=="Enter" then ev.stopPropagation(); choose(hot) end
    end
  }
  -- Reading dlg.bounds here would allocate the canvas before its paint
  -- callback is live. sizeHint gives the same dimensions without a remap.
  local size=dlg.sizeHint
  local b=Rectangle(0,0,size.width,size.height)
  local padX,padY=(b.width-cw*scale)//2,(b.height-ch*scale)//2
  b.x,b.y=-padX,-padY
  startX,startY=mouse.x/scale,mouse.y/scale
  dlg:show{bounds=b,wait=true}
  stopWaiting()
  if not isPreview and app.sprite==range.sprite then
    if range.type==RangeType.LAYERS then app.range.layers=list(range.layers) end
    if range.type==RangeType.FRAMES then app.range.frames=list(range.frames) end
    if #range.colors>0 then app.range.colors=range.colors end
    if #range.tiles>0 then app.range.tiles=range.tiles end
    if #range.slices>0 then app.range.slices=range.slices end
  end
  return chosen,settings,action
end

function W.configure(prefs)
  local items=M.read(prefs.order)
  local draft={}
  for _,tool in ipairs(M.tools) do draft[tool[1]]=A.read(tool[1],prefs) end
  local selected,over=1,nil
  local dlg=Dialog{title=tr("Tool Wheel"),resizeable=false}
  local function rowTitle()
    local id=items[selected]
    return tr("Second ring").."  /  "..tr(M.names[id]).."  ("..#draft[id]..")..."
  end
  local function update()
    dlg:modify{id="row",text=rowTitle()}
    dlg:modify{id="earlier",enabled=selected>1}
    dlg:modify{id="later",enabled=selected<#items}
    dlg:repaint()
  end
  local function move(delta)
    local k=selected+delta
    if not items[k] then return end
    items[selected],items[k]=items[k],items[selected]
    selected=k
    update()
  end
  local function gridHit(ev)
    local x,y=(ev.x-9)//24,(ev.y-7)//24
    if x>=0 and x<7 and y>=0 and y<4 then
      local entry=M.tools[1+y*7+x]
      return entry and entry[1]
    end
  end
  dlg:label{text=tr("Edit tools on the left. Select a slot on the right to customize it.")}
  dlg:newrow()
  dlg:canvas{id="layout",width=330,height=145,
    onpaint=function(ev)
      local gc=ev.context
      fill(gc,bg,0,0,gc.width,gc.height)
      for i,t in ipairs(M.tools) do
        local x,y=9+(i-1)%7*24,7+(i-1)//7*24
        local enabled=M.index(items,t[1])
        fill(gc,t[1]==over and hover or enabled and active or base,x,y,22,22)
        if enabled then fill(gc,accent,x+5,y+20,12,2) end
        icon(gc,t[1],x+11,y+11)
      end
      label(gc,tr(over and M.names[over] or "Tools"),92,115)
      label(gc,#items.." / "..M.max,92,132)
      fill(gc,base,185,6,1,132)
      ring(gc,items,258,64,59,selected)
      label(gc,tr(M.names[items[selected]]),258,133)
    end,
    onmousemove=function(ev)
      local id=gridHit(ev)
      if over~=id then over=id; dlg:repaint() end
    end,
    onmousedown=function(ev)
      if ev.button~=MouseButton.LEFT then return end
      local id=gridHit(ev)
      if id then
        local i=M.index(items,id)
        if i and #items>1 then
          table.remove(items,i)
          selected=math.min(i,#items)
        elseif not i and #items<M.max then
          items[#items+1]=id
          selected=#items
        end
      else
        selected=M.slot(ev.x-258,ev.y-64,#items,59) or selected
      end
      update()
    end}
  dlg:newrow()
  dlg:label{text=tr("Slot order")}
  dlg:button{id="earlier",text=tr("< Earlier"),enabled=false,onclick=function() move(-1) end}
  dlg:button{id="later",text=tr("Later >"),enabled=#items>1,onclick=function() move(1) end}
  dlg:newrow()
  dlg:button{id="row",text=rowTitle(),onclick=function()
    local id=items[selected]
    local row=Options.edit(id,draft[id])
    if row then draft[id]=row; update() end
  end}
  dlg:newrow()
  dlg:label{text=tr("Delay (ms)")}
  dlg:samerow()
  dlg:slider{id="delay",min=0,max=1000,value=prefs.delay or A.delay}
  dlg:newrow()
  dlg:button{text=tr("Restore Defaults"),onclick=function()
    items=M.read()
    for _,tool in ipairs(M.tools) do draft[tool[1]]=A.defaults(tool[1]) end
    dlg:modify{id="delay",value=A.delay}
    selected=1
    update()
  end}
  dlg:button{id="ok",text=tr("Save"),focus=true}
  dlg:button{text=tr("Cancel")}
  dlg:show{autoscrollbars=true}
  if dlg.data.ok then
    prefs.order=table.concat(items,",")
    prefs.delay=dlg.data.delay
    for id,row in pairs(draft) do prefs["row_"..id]=A.encode(row) end
  end
end

return W
