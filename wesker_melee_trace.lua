-- Temporary, read-only REFramework diagnostic. Arm once per vanilla melee.
local capture
local status = "v4 - Idle"
local listed = false
local warp_type = "chainsaw.Ch6i5z0BehaviorTreeAction_MFSM_FatalWarp"
local signatures = {
    startNavCheck = true, updateNavCheck = true, updateNavFaileCheck = true,
    stopNavCheck = true, checkFatal = true, isInsideTargetArea = true,
    startCalcWarp = true, searchTarget = true, enableFatalTarget = true,
    execAdjust = true, execFatalWarp = true, requestWarpMoveAttack = true,
    onHitActionSign = true,
}

local function report(message)
    log.info("[WMT] " .. message)
end

local range_enum = "chainsaw.CharacterFatalRange.Type"
local range_names = {}
local function read_range_names()
    local t = sdk.find_type_definition(range_enum)
    if not t then return end
    for _, field in ipairs(t:get_fields()) do
        if field:is_static() then
            local value = field:get_data(nil)
            if type(value) == "number" then range_names[value] = field:get_name() end
        end
    end
end

-- Each hook invocation has its own storage, including nested range queries.
-- Decode only primitive values. Never retain game pointers or change arguments.
local function begin_query(args, source, index)
    local storage = thread.get_hook_storage()
    storage.source = source
    storage.kind = index == 4 and (sdk.to_int64(args[3]) & 0xffffffff) or "-"
    storage.range_type = sdk.to_int64(args[index]) & 0xffffffff
    storage.out_check = (sdk.to_int64(args[index + 1]) & 0xff) ~= 0
    storage.trace = capture
end

local function end_query(retval)
    local s = thread.get_hook_storage()
    local c = capture
    if s.trace ~= c then return end
    local key = ("%s.getRangeXZ id=%s type=%s outCheck=%s range=%.6g phase=%s"):format(
        s.source, s.kind, range_names[s.range_type] or s.range_type, tostring(s.out_check),
        sdk.to_float(retval), c.start and "attack" or "before")
    local row = c.queries[key]
    if not row then
        if #c.order >= 64 then c.dropped = c.dropped + 1 return end
        row = {first = c.tick, count = 0}
        c.queries[key] = row
        c.order[#c.order + 1] = key
    end
    row.count = row.count + 1
    row.last = c.tick
end

local function observe_range(source, has_id)
    assert(thread and thread.get_hook_storage, "hook storage unavailable")
    local t = sdk.find_type_definition("chainsaw." .. source)
    local method = t and t:get_method("getRangeXZ")
    assert(method and not method:is_static(), "instance method unavailable")
    local p = method:get_param_types()
    local n = has_id and 3 or 2
    assert(#p == n and method:get_return_type():get_full_name() == "System.Single"
        and (not has_id or p[1]:get_full_name() == "chainsaw.CharacterKindID")
        and p[n - 1]:get_full_name() == range_enum and p[n]:get_full_name() == "System.Boolean",
        "unexpected signature")
    -- Managed instance hooks: thread context, receiver, then method parameters.
    sdk.hook(method, function(args)
        if capture and not pcall(begin_query, args, source, n + 1) then
            capture.errors = capture.errors + 1
        end
    end, function(retval)
        if capture and not pcall(end_query, retval) then
            capture.errors = capture.errors + 1
        end
        return retval
    end)
end

local function signature(method)
    local params, names = {}, method:get_param_names()
    for i, t in ipairs(method:get_param_types()) do
        params[i] = t:get_full_name() .. (names[i] and " " .. names[i] or "")
    end
    return (method:is_static() and "static " or "") .. method:get_return_type():get_full_name()
        .. " " .. method:get_name() .. "(" .. table.concat(params, ", ") .. ")"
end

-- Names only. Never invoke discovered methods or read their backing fields.
local function list_members(name)
    local t = sdk.find_type_definition("chainsaw." .. name)
    if not t then return "type unavailable" end
    local names = {}
    for _, field in ipairs(t:get_fields()) do
        local ft = field:get_type()
        names[#names + 1] = field:get_name() .. ":" .. (ft and ft:get_name() or "?")
    end
    for _, method in ipairs(t:get_methods()) do
        local key = method:get_name()
        if signatures[key] or (name:find("FatalRange") and not key:find("^[gs]et_")) then
            local ok, text = pcall(signature, method)
            report(name .. ": " .. (ok and text or (key .. " signature unavailable: " .. tostring(text):sub(1, 100))))
        end
        names[#names + 1] = key .. "()"
    end
    return table.concat(names, ", "):sub(1, 1500)
end

local function arm(label)
    if not listed then
        local decoded = pcall(read_range_names)
        if not decoded then report("Range enum incomplete; using numeric fallback") end
        for _, name in ipairs({"FatalRangeUserdata", "CharacterFatalRange"}) do
            local ok, err = pcall(observe_range, name, name == "FatalRangeUserdata")
            report(name .. ".getRangeXZ: " .. (ok and "observer registered" or tostring(err):sub(1, 120)))
        end
        for _, name in ipairs({
            "Ch6i5z0TargetSelector",
            "Ch6CommonTargetSelector",
            "PlayerTargetSelector",
            "PlayerTargetSelector.TargetType",
            "Ch6i5z0HeadActionSign",
            "PlayerHeadActionSign",
            "CharacterFatalRange",
            "CharacterFatalRange.Data",
            "CharacterFatalRange.Type",
            "FatalRangeUserdata",
            "FatalRangeUserdata.CharacterFatalRangeData",
            "FatalRangeUserdata.IconSetting.Data",
            "PlayerCommonParamUserData.FatalKickApproachData",
            "Ch6i5z0BehaviorTreeAction_MFSM_FatalWarp",
            "Ch6i5z0BodyUpdater",
        }) do
            local ok, names = pcall(list_members, name)
            if not ok or name ~= "Ch6i5z0BodyUpdater" or names == "type unavailable" then
                report(name .. ": " .. (ok and names or "metadata unavailable"))
            end
        end
        listed = true
    end
    capture = {label = label, tick = 0, history = {}, queries = {}, order = {}, dropped = 0, errors = 0}
    status = label .. ": waiting for vanilla melee"
    report(status)
end

local function stop(reason)
    local c = capture
    capture = nil
    for _, key in ipairs(c.order) do
        local row = c.queries[key]
        report(("%s count=%d ticks=%d..%d"):format(key, row.count, row.first, row.last))
    end
    report(("Range queries: %d groups, %d dropped, %d decode errors"):format(#c.order, c.dropped, c.errors))
    status = c.label .. ": " .. reason .. (" (%d range groups)"):format(#c.order)
    report(status)
end

local function valid(obj)
    return obj and sdk.is_managed_object(obj)
end

-- Discover scalar fields once. Keep names only; reacquire objects on each sample.
local function watch_fields(obj)
    local names = {}
    local t = valid(obj) and obj:get_type_definition()
    for _ = 1, 5 do
        if not t or not t:get_full_name():find("^chainsaw%.") then break end
        for _, field in ipairs(t:get_fields()) do
            local key = field:get_name()
            local k = key:lower()
            if not field:is_static() and (k:find("fatal") or k:find("attacksign")
                or k:find("navcheck") or k:find("targetarea") or k:find("range")) then
                local ft = field:get_type()
                if ft and ft:is_primitive() then
                    names[#names + 1] = key
                    if #names == 16 then return names end
                end
            end
        end
        t = t:get_parent_type()
    end
    return names
end

local function prompt_state(c, ctx, body)
    local values = {}
    local ok, sign = pcall(function() return ctx:call("get_IsInAttackSign") end)
    values[1] = "sign=" .. (ok and tostring(sign) or "?")
    local head_ok, head = pcall(function() return ctx:call("get_HeadGameObject") end)
    local function component(go)
        local t = sdk.typeof("chainsaw.Ch6i5z0TargetSelector")
        if valid(go) and valid(t) then return go:call("getComponent(System.Type)", t) end
    end
    local selector = head_ok and component(head)
    if not valid(selector) then selector = component(body) end
    values[2] = "selector=" .. (valid(selector) and "found" or "unavailable")
    local function append(obj, label)
        if not valid(obj) then return end
        c[label] = c[label] or watch_fields(obj)
        for _, key in ipairs(c[label]) do
            local read, value = pcall(function() return obj:get_field(key) end)
            values[#values + 1] = label .. "." .. key .. "=" .. (read and tostring(value) or "?")
        end
    end
    append(ctx, "player")
    append(selector, "selector")
    local state = table.concat(values, " ")
    if state ~= c.previous then
        report("pre-melee tick=" .. c.tick .. " " .. state)
        c.previous = state
        c.changes = (c.changes or 0) + 1
    end
end

local function range_value(field, action)
    if not field then return "missing" end
    local t = field:get_type()
    if not t or not t:is_primitive() then return "not scalar" end
    if field:is_static() then return "static " .. tostring(field:get_data(nil)) end
    if not valid(action) then return "instance unavailable" end
    return tostring(field:get_data(action))
end

-- Only inspect loaded actions on the current Fatal path, never inactive nodes.
local function find_warp(fsm, path)
    local layer = valid(fsm) and fsm:call("getLayer", 0)
    local tree = valid(layer) and layer:get_tree_object()
    if not tree then return nil, "tree unavailable" end
    for _ = 1, 4 do
        local node = tree:get_node_by_name(path:match("[^.]+$"))
        if node and node:get_full_name() == path then
            for _, action in ipairs(node:get_actions()) do
                local t = valid(action) and action:get_type_definition()
                if t and t:get_full_name() == warp_type then return action, path end
            end
        end
        path = path:match("^(.*)%.[^.]+$")
        if not path then break end
    end
    return nil, "no matching loaded action"
end

local function inspect_ranges(fsm, path)
    local ok, action, source = pcall(find_warp, fsm, path)
    if not ok then
        source = "lookup failed: " .. tostring(action):sub(1, 120)
        action = nil
    end
    report("FatalWarp source: " .. source)
    local t = sdk.find_type_definition(warp_type)
    if not t then return report("FatalWarp type unavailable") end
    for _, key in ipairs({
        "LengthMax", "LengthMaxInScreen", "HighRange", "_InsideCameraMarginRange",
        "_DisableNavLengthRate", "_Speed", "_EnableWarpAttack", "_EnableContinuousWarp",
    }) do
        local field = t:get_field(key)
        local read, value = pcall(range_value, field, action)
        report(key .. "=" .. (read and value or "read failed"))
    end
end

-- Called inside pcall. Keep only strings and numbers between updates.
local function position(ctx)
    if not valid(ctx) then return "-" end
    local p = ctx:call("get_Position")
    if not p then return "-" end
    return string.format("%.3f,%.3f,%.3f", p.x, p.y, p.z)
end

local function sample(c)
    local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
    local ctx = valid(mgr) and mgr:call("getPlayerContextRef")
    local body = valid(ctx) and ctx:call("get_BodyGameObject")
    if not valid(body) then return stop("player unavailable") end
    local function component(name)
        local t = sdk.typeof(name)
        if valid(t) then return body:call("getComponent(System.Type)", t) end
    end
    if not valid(component("chainsaw.Ch6i5z0BodyUpdater")) then
        return stop("Wesker unavailable")
    end
    local fsm = component("via.motion.MotionFsm2")
    local node = valid(fsm) and fsm:call("getCurrentNodeName", 0)
    if not node then return stop("motion unavailable") end

    local melee = node:find("Fatal", 1, true) or node:find("ShiftH", 1, true)
    if not c.start and not melee and c.tick % 6 == 1 and (c.changes or 0) < 60 then
        local read, err = pcall(prompt_state, c, ctx, body)
        if not read then
            report("pre-melee inspection unavailable: " .. tostring(err):sub(1, 120))
            c.changes = 60
        end
    end
    local ok, target = pcall(function() return position(ctx:call("get_AttackSignOwner")) end)
    local line = string.format("tick=%d player=%s target=%s node=%s",
        c.tick, position(ctx), ok and target or "?", node)
    if not c.start then
        if not melee then
            -- Rolling lead-in catches movement before the first Fatal node.
            if #c.history == 30 then table.remove(c.history, 1) end
            c.history[#c.history + 1] = line
            return
        end
        c.start = c.tick
        status = c.label .. ": recording"
        report(status)
        local inspected, err = pcall(inspect_ranges, fsm, node)
        if not inspected then report("range check failed: " .. tostring(err):sub(1, 120)) end
        for _, previous in ipairs(c.history) do report(previous) end
    end
    report(line)
    if melee then c.last = c.tick end
    if c.tick - c.last >= 8 then return stop("captured") end
    if c.tick - c.start >= 119 then stop("captured (120 tick limit)") end
end

re.on_application_entry("UpdateBehavior", function()
    if not capture then return end
    capture.tick = capture.tick + 1
    if not capture.start and capture.tick > 1800 then return stop("timed out") end
    local ok, err = pcall(sample, capture)
    if not ok and capture then stop("read failed: " .. tostring(err):sub(1, 120)) end
end)

re.on_draw_ui(function()
    if not imgui.tree_node("Wesker Melee Trace") then return end
    imgui.text(status)
    if capture then
        if imgui.button("Cancel trace") then stop("cancelled") end
    elseif imgui.button("Arm clear path") then
        arm("clear")
    elseif imgui.button("Arm obstacle") then
        arm("obstacle")
    end
    imgui.tree_pop()
end)
