local M=require("model")
local W=require("wheel")
local A=require("wheel_actions")
local listener

function init(plugin)
  if not app.isUIAvailable then return end
  local function configure() W.configure(plugin.preferences) end
  local function open()
    if not app.sprite or not app.editor then return end
    local id,settings,action=W.pick(M.read(plugin.preferences.order),plugin.preferences)
    if settings then configure()
    elseif id then A.apply(id,action) end
  end
  plugin:newCommand{id="RadialToolWheel",title=M.text("Tool Wheel"),
    group="edit_insert",onclick=open,onenabled=function() return app.editor~=nil end}
  plugin:newCommand{id="RadialToolWheelSettings",title=M.text("Tool Wheel Settings..."),
    group="edit_insert",onclick=configure}

  -- The shortcut loader runs before Lua plugins register their commands.
  -- Route only our explicitly tagged RunScript request. No file is executed.
  listener=app.events:on("beforecommand",function(ev)
    if ev.name=="RunScript" and ev.params.radialToolWheel=="open" then
      -- A nested command resets the host's cancellation flag. Cancel the
      -- tagged RunScript after the picker returns, including on errors.
      local ok,err=pcall(open)
      ev.stopPropagation()
      if not ok then error(err) end
    end
  end)
end

function exit(plugin)
  if listener then app.events:off(listener); listener=nil end
end
