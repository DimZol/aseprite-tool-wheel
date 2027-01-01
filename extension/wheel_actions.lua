-- Store stable action IDs, never translated labels or executable commands.
local M=require("model")
local tr=M.text
local A={limit=6,delay=180}
local defs={}
local function option(id,label,mark,path,value)
  defs[id]={id=id,label=label,mark=mark,path=path,value=value}
end
local function switch(id,label,path,on,off)
  option(id.."_on",label,"yes",path,on)
  option(id.."_off",label,"no",path,off)
end
local function number(id,label,path,min,max,initial,unit)
  option(id,label,nil,path)
  local d=defs[id]
  d.min,d.max,d.initial,d.unit=min,max,initial,unit or ""
end

switch("contiguous","Contiguous","tool.contiguous",true,false)
switch("perfect","Pixel-perfect","tool.freehand_algorithm",1,0)
switch("auto","Auto Select Layer","editor.auto_select_layer",true,false)
switch("keys","Prefer slice keyframes (obsolete behavior)","slices.use_keys",true,false)
option("replace","Replace selection","selection_replace","selection.mode",0)
option("add","Add to selection","selection_add","selection.mode",1)
option("subtract","Subtract from selection","selection_subtract","selection.mode",2)
option("intersect","Intersect selection","selection_intersect","selection.mode",3)
option("all","All Layers","ALL","eyedropper.sample",0)
option("current","Current Layer","CUR","eyedropper.sample",1)
option("reference","First Reference Layer","REF","eyedropper.sample",2)
option("color_alpha","Color + Alpha","C+A","eyedropper.channel",0)
option("color","Color","C","eyedropper.channel",1)
option("alpha","Alpha","A","eyedropper.channel",2)
option("active_layer","Refer active layer","CUR","tool.floodfill.refer_to",0)
option("visible_layers","Refer visible layers","ALL","tool.floodfill.refer_to",1)
option("center","Center","pivot_center")
option("fit","Fit Screen","FIT")
option("properties","Slice Properties","icon_slice")
option("stroke","Stroke","outline")
option("fill","Fill","solid")
switch("antialias","Antialias",nil,true,false)
number("font","Font Size",nil,1,512,12," pt")
number("zoom","Zoom",nil,1,6400,100,"%")
number("size","Brush Size (in pixels)","tool.brush.size",1,64,1," px")
number("radius","Corner Radius (in pixels)","tool.corner_radius",0,32,2," px")
number("width","Spray Width","tool.spray.width",1,32,16)
number("speed","Spray Speed","tool.spray.speed",1,100,32)
number("opacity","Opacity (paint intensity)","tool.opacity",0,100,100,"%")
number("tolerance","Tolerance","tool.tolerance",0,255,0)

-- Numeric presets are always opt-in. Non-numeric entries precede them.
local choices={}
local function assign(tools,keys)
  for tool in tools:gmatch("%S+") do
    choices[tool]={}
    for key in keys:gmatch("%S+") do
      table.insert(choices[tool],assert(defs[key]))
    end
  end
end
local modes="replace add subtract intersect"
assign("rectangular_marquee",modes.." radius")
assign("elliptical_marquee lasso polygonal_lasso",modes)
assign("magic_wand paint_bucket","contiguous_on contiguous_off tolerance")
assign("pencil","perfect_on perfect_off size")
assign("move","auto_on auto_off")
assign("eraser line curve contour polygon","size")
assign("blur jumble","opacity size")
assign("spray","width speed size")
assign("eyedropper","all current reference color color_alpha alpha")
assign("zoom","fit zoom")
assign("hand","center fit")
assign("slice","properties keys_on keys_off")
assign("rectangle filled_rectangle","stroke fill size radius")
assign("ellipse filled_ellipse","stroke fill size")
-- Gradient type and dithering are private widgets in Aseprite 1.3.18.7.
assign("gradient","contiguous_on contiguous_off active_layer visible_layers tolerance")
assign("text","antialias_on antialias_off font")

function A.choices(id) return choices[id] end
function A.defaults(id)
  local row={}
  for _,d in ipairs(choices[id]) do
    if not d.min then row[#row+1]={def=d} end
  end
  return row
end

function A.encode(row)
  local parts={}
  for i,item in ipairs(row) do
    parts[i]=item.def.id..(item.n and "="..item.n or "")
  end
  return table.concat(parts,",")
end

function A.read(id,prefs)
  local raw=prefs["row_"..id]
  if type(raw)~="string" then return A.defaults(id) end
  local row,used={},{}
  for token in raw:gmatch("[^,]+") do
    local key,n=token:match("^([a-z_]+)=(%d+)$")
    local d=defs[key or token]
    n=tonumber(n)
    if d and M.index(choices[id],d) and not used[token] and
        (not d.min and not n or n and d.min and n>=d.min and n<=d.max) then
      row[#row+1]={def=d,n=n}
      used[token]=true
      if #row==A.limit then break end
    end
  end
  return row
end

function A.title(d)
  local name=tr(d.label)
  if d.mark=="yes" then name=name.."  "..tr("On")
  elseif d.mark=="no" then name=name.."  "..tr("Off") end
  return name
end

function A.caption(item)
  local d=item.def
  return A.title(d)..(item.n and "  "..item.n..d.unit or "")
end

local function preference(id,path)
  local group,section,key=path:match("^(%w+)%.([%w_]*)%.([%w_]+)$")
  if not group then group,key=path:match("^(%w+)%.([%w_]+)$") end
  local p=group=="tool" and app.preferences.tool(id) or app.preferences[group]
  if section then p=p[section] end
  return p,key
end

local function shape(id,filled)
  return (filled and "filled_" or "")..id:gsub("^filled_","")
end

function A.active(id,item)
  local d=item.def
  if d.path then
    local p,k=preference(id,d.path)
    if d.id=="opacity" then return math.floor(p[k]*100/255+0.5)==item.n end
    if item.n then return p[k]==item.n end
    return p[k]==d.value
  elseif d.id=="fill" or d.id=="stroke" then
    return app.tool.id==shape(id,d.id=="fill")
  elseif d.id=="zoom" then
    return math.abs(app.editor.zoom*100-item.n)<0.01
  end
  return false
end

-- The toolbar caches its own font. Insert Text reads the font preference
-- when it opens, so scope the override to that dialog and restore on cancel.
local function insertText(item)
  local p=app.preferences.text_tool
  local saved=p.font_info
  local info=saved~="" and saved or "file=Aseprite,size=7,weight=400"
  if item.n then
    info=info:gsub(",size=[^,]+","")..",size="..item.n
  else
    info=info:gsub(",antialias","")..(item.def.value and ",antialias" or "")
  end
  p.font_info=info
  local ok,err=pcall(function() app.command.PasteText() end)
  p.font_info=saved
  if not ok then error(err) end
end

function A.apply(id,item)
  if not item then app.tool=id; return end
  local d=item.def
  if d.path then
    local p,k=preference(id,d.path)
    local value=d.value
    if item.n then value=item.n end
    if d.id=="opacity" then value=math.floor(item.n*255/100+0.5) end
    -- These controls only reread preferences when the active tool changes.
    if app.tool.id==id and (id=="move" or id=="eyedropper" or id=="spray"
        or d.id=="tolerance") and p[k]~=value then app.tool="hand" end
    p[k]=value
    app.tool=id
  elseif d.id=="stroke" or d.id=="fill" then
    app.tool=shape(id,d.id=="fill")
  else
    app.tool=id
    if d.id=="center" then app.command.ScrollCenter()
    elseif d.id=="fit" then app.command.FitScreen()
    elseif d.id=="zoom" then app.editor.zoom=item.n/100
    elseif d.id=="properties" then
      if #app.range.slices>0 then app.command.SliceProperties()
      else app.tip(tr("Select a slice first.")) end
    elseif id=="text" then insertText(item) end
  end
end

return A
