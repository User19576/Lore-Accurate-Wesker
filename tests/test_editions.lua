-- Exercise the packaged script through REFramework's public callbacks.
local path, edition = arg[1], arg[2]
local standard = edition == "standard"
local settings, writes, fail_read, fail_write = nil, 0, false, false
local tick, draw, reset, before, after, end_physics
local stack, actions, screen, hooks
local player_id, is_wesker
local function typename(name)
    return {get_full_name=function() return name end}
end
local function field(name, value)
    return {get_name=function() return name end, get_data=function() return value end,
        is_static=function() return true end}
end
local method = {
    is_static=function() return false end,
    get_return_type=function() return typename("System.Single") end,
    get_param_types=function()
        return {typename("chainsaw.CharacterKindID"), typename("chainsaw.CharacterFatalRange.Type"),
            typename("System.Boolean")}
    end
}
local player = {
    get_address=function() return player_id end,
    call=function(self, name, t)
        if name == "getPlayerContextRef" then return player_id and self end
        if name == "get_BodyGameObject" then return self end
        if name == "getComponent(System.Type)" and t.name == "chainsaw.Ch6i5z0BodyUpdater" then
            return is_wesker and self or nil
        end
        error(name)
    end
}
local function identity(v) return v end
sdk = {
    get_managed_singleton=function() return player end,
    is_managed_object=function(o) return type(o) == "table" end,
    typeof=function(name) return {name=name} end,
    find_type_definition=function()
        return {get_fields=function()
            return {field("FatalKick", 4), field("FatalRoundKick", 5), field("FatalNotice", 17)}
        end, get_method=function(_, key) if key == "getRangeXZ" then return method end end}
    end,
    hook=function(m, pre, post)
        assert(m == method)
        hooks, before, after = hooks + 1, pre, post
    end,
    to_int64=identity, to_float=identity, float_to_ptr=identity
}
thread = {get_hook_storage=function() return stack[#stack] end}
re = {
    on_script_reset=function(fn) reset=fn end,
    on_draw_ui=function(fn) draw=fn end,
    on_application_entry=function(key, fn)
        if key == "UpdateBehavior" then tick=fn else end_physics=fn end
    end
}
log = {info=function() end}
json = {
    load_file=function()
        assert(standard, "Debug touched Standard config")
        if fail_read then error("invalid JSON") end
        return settings
    end,
    dump_file=function(_, data)
        writes=writes+1
        if fail_write then return false end
        settings={enabled=data.enabled, distance=data.distance}
        return true
    end
}
local function text(str) screen[#screen+1]=str end
local function input(label, value)
    text(label)
    if actions[label] ~= nil then return true, actions[label] end
    return false, value
end
imgui = {
    tree_node=function(name) text(name);return true end, tree_pop=function() end,
    text=text, text_colored=text, separator=function() end, checkbox=input,
    slider_int=function(name, value, low, high)
        assert(low==10 and high==100 and value>=low and value<=high)
        return input(name, value)
    end,
    button=function(name) text(name);return actions[name] end
}
local function ui(changes)
    actions, screen = changes or {}, {}
    draw()
    return table.concat(screen, "\n")
end
local function start()
    tick, draw, reset, before, after, end_physics = nil, nil, nil, nil, nil, nil
    stack, hooks, player_id, is_wesker = {}, 0, nil, false
    dofile(path)
    tick()
    player_id=21;tick()
    assert(hooks==0, "hooked non-Wesker")
    is_wesker=true;tick()
end
local function enter(id, out)
    stack[#stack+1]={}
    before({0,0,200000,id,out or 0})
end
local function leave(value)
    local result=after(value)
    stack[#stack]=nil
    return result
end
local function range(id, value, out)
    enter(id,out)
    return leave(value)
end
start()
if standard then assert(hooks==1, "Standard must activate without opening UI") end
local panel = ui()
assert(panel:find("Lore Accurate Wesker", 1, true) and panel:find("v1.0", 1, true),
    "release panel must identify Lore Accurate Wesker v1.0")
if standard then
    assert(not end_physics and not ui():find("200 ms") and ui():find("Active"))
else
    assert(hooks==0 and end_physics and ui():find("Debug"), "Debug must start off")
    ui({["Enable for Wesker"]=true});tick()
    assert(ui():find("200 ms") and not ui():find("Expand attack spheres"))
    ui({["Extend attack window (+200 ms)"]=true})
    assert(ui():find("Expand attack spheres"))
    ui({["Extend attack window (+200 ms)"]=false})
end
assert(range(4,10)==100 and range(17,13.2,1)==103.2)
ui({["Max melee distance"]=35})
assert(range(4,10)==35 and range(5,10.2,1)==35.2 and range(17,13)==38)
assert(range(4,0)==0 and range(5,-1)==-1 and range(17,55)==55 and range(88,5)==5)
enter(4);enter(17,1);assert(leave(13.2)==38.2 and leave(10)==35)
enter(4);player_id=32;tick();assert(leave(10)==10, "stale override on body change")
is_wesker=false;tick();assert(range(4,10)==10)
is_wesker=true;tick()
assert(range(4,10)==(standard and 35 or 10) and hooks==1)
if standard then
    player_id=nil;tick();assert(ui():find("Waiting for Wesker") and range(4,10)==10)
    player_id=55;tick();assert(range(4,10)==35)
    ui({["Enable for Wesker"]=false});assert(range(4,10)==10)
    assert(settings.enabled==false and settings.distance==35)
    reset();start();assert(hooks==0 and ui():find("Disabled"))
    ui({["Enable for Wesker"]=true});tick();assert(range(4,10)==35)
    ui({["Max melee distance"]=10});assert(range(4,10)==10 and range(17,13)==13)
    ui({["Reset to defaults"]=true});tick();assert(range(4,10)==100 and settings.distance==100)
    local saved=writes;ui();tick();ui();assert(writes==saved, "saved unchanged settings")
    settings={enabled="no",distance=0/0};start();assert(range(4,10)==100)
    settings={enabled=true,distance=999};start();assert(range(4,10)==100)
    fail_read=true;start();assert(range(4,10)==100)
    fail_write=true;ui({["Max melee distance"]=43});assert(range(4,10)==43 and ui():find("save"))
else
    assert(writes==0 and settings==nil)
end
reset();assert(range(4,10)==10)
print(edition .. ": activation, settings, range guards, nested queries, character changes and reset passed")
