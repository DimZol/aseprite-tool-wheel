local path=app.fs.userConfigPath:gsub("\\","/")
if not path:match("/aseprite%-tool%-wheel/build/%d+/profile/?$") then return end
local checkState=app.params.state
local other=checkState and Sprite(16,16)
local s=Sprite(256,256,ColorMode.RGB)
if checkState then
  s:newLayer()
  s:newEmptyFrame()
  app.frame=2
  app.layer=s.layers[2]
  s.selection:select(Rectangle(3,5,12,16))
  app.command.Timeline{open=true}
  app.range.frames={1,2}
end
app.editor.zoom=2
app.tool="pencil"
app.bgColor=Color{r=12,g=34,b=56,a=255}
local coverage=app.params.coverage
local marker=app.pixelColor.rgba(220,20,80,255)
if coverage then
  app.fgColor=Color{r=220,g=20,b=80,a=255}
  -- Separate an isolated transparent square from the main transparent area.
  local image=s.cels[1].image
  for i=0,30 do
    image:drawPixel(i,30,marker)
    image:drawPixel(30,i,marker)
  end
  app.preferences.tool(app.params.check).contiguous=(coverage=="global")
end
local tick=0
local frameCount=#app.range.frames
local layer,frame,editor,history=app.layer,app.frame.frameNumber,app.editor,s.undoHistory
local timer
timer=Timer{interval=.2,ontick=function()
  tick=tick+1
  if tick>=30 then
    timer:stop()
    local count=0
    for it in s.cels[1].image:pixels() do
      if it()==app.pixelColor.rgba(12,34,56,255) then count=count+1 end
    end
    local state="ok"
    if app.sprite~=s then state="sprite"
    elseif #app.sprites~=(checkState and 2 or 1) then state="documents"..#app.sprites
    elseif app.editor.zoom~=2 then state="zoom"..app.editor.zoom end
    if checkState then
      if app.layer~=layer or app.frame.frameNumber~=frame or app.editor~=editor then state="site" end
      if s.selection.bounds~=Rectangle(3,5,12,16) then state="mask" end
      if #app.range.frames~=2 or frameCount~=2 then state="frames"..frameCount.."-"..#app.range.frames end
      if history.undoSteps~=s.undoHistory.undoSteps or history.redoSteps~=s.undoHistory.redoSteps then state="undo" end
    end
    local id=app.tool.id
    if app.params.check then
      local p=app.preferences
      local props=p.tool(id)
      if id=="paint_bucket" or id=="magic_wand" then id=id.."-"..tostring(props.contiguous)
      elseif id=="pencil" then id=id.."-"..props.freehand_algorithm.."-"..app.brush.size
      elseif id=="move" then id=id.."-"..tostring(p.editor.auto_select_layer)
      elseif id=="rectangular_marquee" then id=id.."-"..p.selection.mode
      elseif id=="eyedropper" then id=id.."-"..p.eyedropper.sample.."-"..p.eyedropper.channel
      elseif id=="eraser" then id=id.."-"..app.brush.size end
    end
    if coverage then
      local function hit(x,y)
        if app.params.check=="magic_wand" then return s.selection:contains(Point(x,y)) end
        return s.cels[1].image:getPixel(x,y)==marker
      end
      if not hit(128,128) then state="miss" end
      if hit(12,12)~=(coverage=="global") then state="wrong-coverage" end
    end
    app.preferences.theme.font=state.."-"..id.."-"..tostring(s.isModified).."-"..count
    if s.isValid then s:close() end
    if other and other.isValid then other:close() end
    app.command.Exit()
  end
end}
timer:start()
