-- Appended only to the copy in the disposable test profile.
local timer
if not app.fs.userConfigPath:gsub("\\","/"):match("/aseprite%-tool%-wheel/build/%d+/profile/?$") then return end
timer=Timer{interval=.6,ontick=function()
  timer:stop()
  local where="setup"
  local ok,result=pcall(function()
    local count=0
    assert(A.encode(A.defaults("pencil"))=="perfect_on,perfect_off")
    for _,id in ipairs({"paint_bucket","magic_wand"}) do
      assert(A.encode(A.defaults(id))=="contiguous_on,contiguous_off")
    end
    assert(A.encode(A.read("pencil",{row_pencil="size=0,size=65,fit,size=7,size=7"}))=="size=7")
    assert(#A.read("eraser",{row_eraser="size=1,size=2,size=3,size=4,size=5,size=6,size=7"})==6)
    for _,tool in ipairs(M.tools) do
      local id=tool[1]
      where=id
      for _,item in ipairs(A.read(id,{})) do assert(not item.n) end
      assert(#A.read(id,{["row_"..id]=""})==0)
      for _,d in ipairs(A.choices(id)) do
        where=id.."."..d.id
        local item={def=d,n=d.min and (d.id=="opacity" and 42 or 7)}
        local key=A.encode({item})
        assert(A.encode(A.read(id,{["row_"..id]=key}))==key)
        if id~="text" and d.id~="properties" then
          A.apply(id,item)
          if d.path or d.id=="fill" or d.id=="stroke" then assert(A.active(id,item)) end
          if d.id=="size" then assert(app.brush.size==item.n) end
          count=count+1
        end
      end
    end
    assert(not app.sprite.isModified)
    return "PASS "..count
  end)
  app.preferences.theme.font=ok and result or (where.." "..tostring(result))
  app.sprite:close()
  app.command.Exit()
end}
timer:start()
