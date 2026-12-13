-- Experimental: extend native horizontal melee checks while playing Wesker.
local ranges = {FatalKick = 100.0, FatalRoundKick = 100.0, FatalNotice = 103.0}
local exit_margin = 0.2
local enabled, installed = false, false
local session
local status = "Off"

local function report(text)
    log.info("[WNE] " .. text)
end

local function disable(reason)
    if session then report(("Stopped after %d overrides"):format(session.count)) end
    session, enabled, status = nil, false, reason
    report(reason)
end

local function valid(obj)
    return obj and sdk.is_managed_object(obj)
end

-- The character-kind argument to getRangeXZ is not a verified player ID.
-- Check the active player on UpdateBehavior, outside the range hook.
local function wesker_body()
    local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
    local ctx = valid(mgr) and mgr:call("getPlayerContextRef")
    local body = valid(ctx) and ctx:call("get_BodyGameObject")
    if not valid(body) then return nil end
    local t = sdk.typeof("chainsaw.Ch6i5z0BodyUpdater")
    if valid(t) and valid(body:call("getComponent(System.Type)", t)) then
        return body:get_address()
    end
end

local function install()
    assert(thread and thread.get_hook_storage and sdk.float_to_ptr, "missing hook API")
    local enum_name = "chainsaw.CharacterFatalRange.Type"
    local enum = assert(sdk.find_type_definition(enum_name), "missing range enum")
    local names, found = {}, 0
    for _, field in ipairs(enum:get_fields()) do
        local name = field:get_name()
        if ranges[name] and field:is_static() then
            local value = field:get_data(nil)
            assert(type(value) == "number" and not names[value], "invalid range enum")
            names[value] = name
            found = found + 1
        end
    end
    assert(found == 3, "incomplete range enum")
    local t = sdk.find_type_definition("chainsaw.FatalRangeUserdata")
    local method = t and t:get_method("getRangeXZ")
    assert(method and not method:is_static(), "getRangeXZ unavailable")
    local params = method:get_param_types()
    assert(#params == 3 and method:get_return_type():get_full_name() == "System.Single"
        and params[1]:get_full_name() == "chainsaw.CharacterKindID"
        and params[2]:get_full_name() == enum_name
        and params[3]:get_full_name() == "System.Boolean", "unexpected getRangeXZ signature")

    -- Match arguments to the same call, even when queries are nested.
    local function before(args)
        local name = names[sdk.to_int64(args[4]) & 0xffffffff]
        if not name then return end
        local s = thread.get_hook_storage()
        s.name = name
        s.out_check = (sdk.to_int64(args[5]) & 0xff) ~= 0
        s.kind = sdk.to_int64(args[3]) & 0xffffffff
        s.session = session
    end

    local function after(retval)
        local s = thread.get_hook_storage()
        if s.session ~= session then return retval end
        local original = sdk.to_float(retval)
        local distance = ranges[s.name] + (s.out_check and exit_margin or 0)
        -- Preserve disabled checks, invalid results and already longer ranges.
        if not (original > 0 and original < distance) then return retval end
        local result = assert(sdk.float_to_ptr(distance), "range conversion failed")
        local seen = s.out_check and session.exits or session.entries
        if not seen[s.name] then
            report(("%s id=%d outCheck=%s native=%g returned=%g"):format(
                s.name, s.kind, tostring(s.out_check), original, sdk.to_float(result)))
            seen[s.name] = true
        end
        session.count = session.count + 1
        return result
    end

    sdk.hook(method, function(args)
        if not session then return end
        local ok, err = pcall(before, args)
        if not ok then disable("Off: " .. tostring(err)) end
    end, function(retval)
        if not session then return retval end
        local ok, result = pcall(after, retval)
        if not ok then
            disable("Off: " .. tostring(result))
            return retval
        end
        return result
    end)
    installed = true
end

re.on_application_entry("UpdateBehavior", function()
    if not enabled then return end
    local ok, body = pcall(wesker_body)
    if not ok or not body then return disable("Off: Wesker unavailable") end
    if session and session.body ~= body then return disable("Off: player changed") end
    if session then return end
    if not installed then
        local ready, err = pcall(install)
        if not ready then return disable("Off: " .. tostring(err)) end
    end
    session = {body = body, count = 0, entries = {}, exits = {}}
    status = "Active: kicks 100 m, notice 103 m"
    report(status)
end)

re.on_script_reset(function() disable("Reset") end)

re.on_draw_ui(function()
    if not imgui.tree_node("Wesker Native Eligibility Test") then return end
    imgui.text("v0.1 - experimental")
    local changed, value = imgui.checkbox("Enable 100 m melee", enabled)
    if changed then
        if value then enabled = true else disable("Off") end
    end
    imgui.text(status)
    if session then imgui.text("Range overrides: " .. session.count) end
    imgui.tree_pop()
end)
