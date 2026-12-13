-- Temporary REFramework experiment: native FatalWarp range, no forced movement.
local range = 100.0
local fields = {"LengthMax", "LengthMaxInScreen"}
local branches = {"ch0_902_FATAL_KICK", "ch0_902_FATAL_ROUND_KICK"}
local warp_type = "chainsaw.Ch6i5z0BehaviorTreeAction_MFSM_FatalWarp"
local enabled, owner, cooldown = false, nil, 0
local originals = {}
local status = "Off"

local function report(text)
    if text ~= status then log.info("[WNR] " .. text) end
    status = text
end

local function valid(obj)
    return obj and sdk.is_managed_object(obj)
end

local function is_warp(action)
    local t = valid(action) and action:get_type_definition()
    return t and t:get_full_name() == warp_type
end

local function write(action, key, value)
    assert(valid(action), "action unavailable")
    action:set_field(key, value)
    assert(action:get_field(key) == value, key .. " readback failed")
end

local function current_tree()
    local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
    local ctx = valid(mgr) and mgr:call("getPlayerContextRef")
    local body = valid(ctx) and ctx:call("get_BodyGameObject")
    if not valid(body) then return nil, "player unavailable" end
    local function component(name)
        local t = sdk.typeof(name)
        if valid(t) then return body:call("getComponent(System.Type)", t) end
    end
    if not valid(component("chainsaw.Ch6i5z0BodyUpdater")) then
        return nil, "select Wesker first"
    end
    local fsm = component("via.motion.MotionFsm2")
    local layer = valid(fsm) and fsm:call("getLayer", 0)
    if not valid(layer) then return nil, "no motion layer" end
    local current = layer:get_address()
    if owner and owner ~= current then return nil, "motion layer changed" end
    local tree = layer:get_tree_object()
    if not tree then return nil, "no motion tree" end
    return tree, current
end

local function visit_nodes(tree, visit)
    for _, name in ipairs(branches) do
        local branch = tree:get_node_by_name(name)
        local prefix = "Fatal.FatalAttack." .. name
        if branch and branch:get_full_name() == prefix then
            for _, node in ipairs(branch:get_children()) do
                local path = node:get_full_name()
                if path:find(prefix .. ".ch0000_ShiftH_", 1, true) == 1 then visit(node, path) end
            end
        end
    end
end

-- A template can become a separate live action between scans. Match its exact
-- node and slot before restoring the inherited values, even on immediate reset.
local templates = {}
local function remember_copy(action, path, slot)
    local base = templates[path .. ":" .. slot]
    if not base or not is_warp(action) then return end
    local address = action:get_address()
    if not originals[address] then
        originals[address] = {action = action, LengthMax = base.LengthMax,
            LengthMaxInScreen = base.LengthMaxInScreen}
    end
end

local function remember_copies()
    local tree = current_tree()
    if not tree then return end
    visit_nodes(tree, function(node, path)
        local actions = node:get_actions()
        for i = 1, #actions do remember_copy(actions[i], path, i) end
    end)
end

-- Only undo values still owned by this experiment. Isolate each restore so a
-- disappearing action cannot prevent cleanup of the remaining actions.
local function disable(reason)
    if owner and next(templates) then
        local ok = pcall(remember_copies)
        if not ok then reason = reason .. " - live copy check failed" end
    end
    templates = {}
    enabled, owner, cooldown = false, nil, 0
    local failed = false
    for address, saved in pairs(originals) do
        local restored = true
        for _, key in ipairs(fields) do
            local ok = pcall(function()
                local action = saved.action
                if is_warp(action) and action:get_field(key) == range and saved[key] ~= range then
                    write(action, key, saved[key])
                end
            end)
            if not ok then restored, failed = false, true end
        end
        if restored then originals[address] = nil end
    end
    report(reason .. (failed and " - restore incomplete; retry cleanup" or ""))
end

local function apply(action, path, source, slot)
    local address = action:get_address()
    if originals[address] then return end
    local saved = {action = action}
    for _, key in ipairs(fields) do
        local value = action:get_field(key)
        assert(type(value) == "number" and value > 0 and value <= range, "unexpected " .. key)
        saved[key] = value
    end
    if saved.LengthMax == range and saved.LengthMaxInScreen == range then
        if source == "live" then remember_copy(action, path, slot) end
        return
    end
    -- Save both originals before the first write, including for partial failures.
    originals[address] = saved
    if source == "template" then templates[path .. ":" .. slot] = saved end
    for _, key in ipairs(fields) do
        if saved[key] ~= range then write(action, key, range) end
    end
    log.info(("[WNR] %s (%s) %g/%g set to %g/%g, verified"):format(
        path, source, saved.LengthMax, saved.LengthMaxInScreen, range, range))
end

local function inspect(actions, path, source)
    local count = 0
    for i = 1, #actions do
        local action = actions[i]
        if is_warp(action) then
            apply(action, path, source, i)
            count = count + 1
        end
    end
    return count
end

-- Run before a prompt is needed. Some nodes only have a template until first use.
local function scan()
    local tree, current = current_tree()
    if not tree then return disable("Off: " .. tostring(current)) end
    owner = current

    local live, pending = 0, 0
    visit_nodes(tree, function(node, path)
        local found = inspect(node:get_actions(), path, "live")
        live = live + found
        if found == 0 then
            pending = pending + inspect(node:get_unloaded_actions(), path, "template")
        end
    end)
    if live + pending == 0 then return disable("Off: no matching FatalWarp actions") end
    report(("%g m: %d live, %d templates"):format(range, live, pending))
end

re.on_application_entry("UpdateBehavior", function()
    if not enabled then
        if owner then disable("Off") end
        return
    end
    if cooldown > 0 then cooldown = cooldown - 1 return end
    cooldown = 29
    local ok, err = pcall(scan)
    if not ok then disable("Off: " .. tostring(err):sub(1, 120)) end
end)

re.on_script_reset(function() disable("Reset") end)

re.on_draw_ui(function()
    if not imgui.tree_node("Wesker Native Range Test") then return end
    imgui.text("v0.2 - experimental")
    if not enabled and not owner and next(originals) then
        if imgui.button("Retry cleanup") then disable("Off") end
    else
        local changed, value = imgui.checkbox(("Enable %g m range"):format(range), enabled)
        if changed then enabled, cooldown = value, 0 end
    end
    imgui.text(status)
    imgui.tree_pop()
end)
