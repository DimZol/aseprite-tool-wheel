local ru=require("wheel_ru")
local M = {
  defaults = {"rectangular_marquee","pencil","eraser","move","paint_bucket"},
  max = 12,
  tools = {
    {"rectangular_marquee","Rectangular Marquee"}, {"elliptical_marquee","Elliptical Marquee"},
    {"lasso","Lasso"}, {"polygonal_lasso","Polygonal Lasso"}, {"magic_wand","Magic Wand"},
    {"pencil","Pencil"}, {"spray","Spray"}, {"eraser","Eraser"},
    {"eyedropper","Eyedropper"}, {"zoom","Zoom"}, {"hand","Hand"},
    {"move","Move"}, {"slice","Slice"}, {"paint_bucket","Paint Bucket"},
    {"gradient","Gradient"}, {"line","Line"}, {"curve","Curve"},
    {"rectangle","Rectangle"}, {"filled_rectangle","Filled Rectangle"},
    {"ellipse","Ellipse"}, {"filled_ellipse","Filled Ellipse"},
    {"contour","Contour"}, {"polygon","Polygon"}, {"blur","Blur"},
    {"jumble","Jumble"}, {"text","Text"}
  },
  names = {}
}
for _,t in ipairs(M.tools) do M.names[t[1]]=t[2] end

function M.text(english)
  local language=(app.preferences.general.language or "en"):lower()
  if language=="ru" or language:match("^ru[-_]") then return ru[english] or english end
  return english
end

function M.index(items,id)
  for i,v in ipairs(items) do if v==id then return i end end
end

function M.read(value)
  local items={}
  if type(value)=="string" then
    for id in value:gmatch("[^,]+") do
      if M.names[id] and not M.index(items,id) then items[#items+1]=id end
      if #items==M.max then break end
    end
  end
  if #items==0 then return {table.unpack(M.defaults)} end
  return items
end

-- Slot 1 is at twelve o'clock. Screen Y increases downwards.
M.tau=2*math.pi
function M.slot(x,y,n,limit)
  local d=x*x+y*y
  if d<16*16 or (limit and d>(limit+4)^2) then return nil end
  return math.floor(math.atan(x,-y)*n/M.tau+0.5)%n+1
end
return M
