local A=require("wheel_actions")
local M=require("model")
local tr=M.text
local Options={}

function Options.edit(id,row)
  local title=tr("Second ring").." / "..tr(M.names[id])
  local dlg=Dialog{title=title,resizeable=false}
  local empty=tr("Empty")
  local labels,byLabel={empty},{}
  local numeric=false
  for _,d in ipairs(A.choices(id)) do
    local name=A.title(d)
    if d.min then
      numeric=true
      if d.unit=="%" then name=name.." (%)" end
    end
    labels[#labels+1]=name
    byLabel[name]=d
  end
  local function valueAt(i,d,n)
    if not numeric then return end
    local key="n"..i
    if d and d.min then
      dlg:modify{id=key,enabled=true,text=tostring(n or d.initial)}
    else dlg:modify{id=key,enabled=false,text=""} end
  end
  local function populate(items)
    for i=1,A.limit do
      local item=items[i]
      local d=item and item.def
      for _,name in ipairs(labels) do
        if byLabel[name]==d then dlg:modify{id="a"..i,option=name}; break end
      end
      valueAt(i,d,item and item.n)
    end
  end
  dlg:label{text=tr("Choose actions in clockwise order. Empty slots are skipped.")}
  if id=="text" then dlg:newrow(); dlg:label{text=tr("Text presets open Insert Text.")} end
  if numeric then dlg:newrow(); dlg:label{text=tr("Enter a value next to each numeric preset.")} end
  for i=1,A.limit do
    dlg:newrow()
    dlg:combobox{id="a"..i,label=tostring(i),options=labels,option=empty,
      onchange=function() valueAt(i,byLabel[dlg.data["a"..i]]) end}
    if numeric then
      dlg:samerow()
      dlg:entry{id="n"..i,text="00000",enabled=false}
    end
  end
  dlg:newrow()
  dlg:button{text=tr("Clear"),onclick=function() populate({}) end}
  dlg:button{text=tr("Restore Defaults"),onclick=function() populate(A.defaults(id)) end}
  local result
  dlg:button{text=tr("Save"),focus=true,onclick=function()
    local items,seen={},{}
    local data=dlg.data
    for i=1,A.limit do
      local d=byLabel[data["a"..i]]
      if d then
        local n=d.min and math.tointeger(tonumber(data["n"..i]) or -1)
        if d.min and (not n or n<d.min or n>d.max) then
          app.alert{title=title,text=A.title(d).."  ("..d.min.." - "..d.max..")"}
          return
        end
        local item={def=d,n=n}
        local key=A.encode({item})
        if seen[key] then app.alert{title=title,text=tr("Duplicate action.")}; return end
        seen[key]=true
        items[#items+1]=item
      end
    end
    result=items
    dlg:close()
  end}
  dlg:button{text=tr("Cancel")}
  populate(row)
  dlg:show{autoscrollbars=true}
  return result
end
return Options
