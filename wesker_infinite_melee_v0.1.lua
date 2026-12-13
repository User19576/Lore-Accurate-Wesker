local hk = require("Hotkeys/Hotkeys")
local HOTKEYS = {["Input: (set to your melee is recommended)"] = "F"}
hk.setup_hotkeys(HOTKEYS)

local FATAL_NODES = {
    "ch0_902_FATAL_KICK",
    "ch0_902_FATAL_ROUND_KICK",
}

local setn = ValueType.new(sdk.find_type_definition("via.behaviortree.SetNodeInfo"))

local stun_kw = {"Kneel", "kneel", "Stagger", "stagger", "blowdown", "BlowDown"}

local function get_comp(go, tname)
    local t = sdk.find_type_definition(tname)
    if not t then return nil end
    return go:call("getComponent(System.Type)", t:get_runtime_type())
end

local function enemy_stunned(enemy)
    local ok_b, ebody = pcall(function() return enemy:get_BodyGameObject() end)
    if not ok_b or not ebody or not sdk.is_managed_object(ebody) then return false end
    local mf = get_comp(ebody, "via.motion.MotionFsm2")
    if not mf then return false end
    local ok_n, nn = pcall(function() return mf:call("getCurrentNodeName", 0) end)
    if not ok_n or not nn then return false end
    for _, kw in ipairs(stun_kw) do
        if nn:find("^" .. kw) then return true end
    end
    return false
end

local rand_state = 12345
local function lcg_pick(n)
    rand_state = (rand_state * 1664525 + 1013904223) % 2147483648
    return (rand_state % n) + 1
end

-- execFatalWarp hook: fires mid-animation in the right context.
-- At range: play warp start effect, snap position, play warp end effect.
-- requestWarpStartEffect/End called here so they run inside the animation's execution context.
pcall(function()
    local t = sdk.find_type_definition("chainsaw.Ch6i5z0BodyUpdater")
    local m = t and t:get_method("execFatalWarp")
    if not m then return end
    sdk.hook(m, function(args)
        pcall(function()
            local bu = sdk.to_managed_object(args[1])
            if not bu or not sdk.is_managed_object(bu) then return end
            local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
            if not mgr then return end
            local ctx = mgr:call("getPlayerContextRef")
            if not ctx then return end
            local target = ctx:call("get_AttackSignOwner")
            if not target or not sdk.is_managed_object(target) then return end
            local body = ctx:get_BodyGameObject()
            if not body then return end
            local tr   = body:call("get_Transform")
            local gpos = tr:call("get_Position")
            local epos = target:get_Position()
            local dx   = gpos.x - epos.x
            local dz   = gpos.z - epos.z
            local dist = math.sqrt(dx * dx + dz * dz)
            if dist > 2.5 then
                local nx, nz = dx / dist, dz / dist
                pcall(function() bu:call("requestWarpStartEffect") end)
                tr:call("set_Position", Vector3f.new(
                    epos.x + nx * 1.2, gpos.y, epos.z + nz * 1.2))
                tr:call("set_EulerAngle", Vector3f.new(0, math.atan(-dx, -dz), 0))
                pcall(function() bu:call("requestWarpEndEffect") end)
            end
        end)
    end, nil)
end)

local scan_tick      = 0
local stunned_target = nil
local stunned_dist   = math.huge
local triggered      = false
local is_attacking   = false
local status         = ""

re.on_application_entry("UpdateHID", function()
    triggered = false
    if not (stunned_target and sdk.is_managed_object(stunned_target)) then return end
    if is_attacking then return end
    -- Live distance check
    local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
    local ctx = mgr and mgr:call("getPlayerContextRef")
    if not ctx then return end
    local ok_ep, epos = pcall(function() return stunned_target:get_Position() end)
    if not ok_ep or not epos then return end
    local live_dist = (ctx:get_Position() - epos):length()
    if live_dist <= 3.0 then return end
    if hk.check_hotkey("Input: (set to your melee is recommended)", nil, true) then
        triggered = true
    end
end)

local function trigger_attack(ctx, target)
    local ok, result = pcall(function()
        local body = ctx:get_BodyGameObject()
        if not body then return false end
        local mfsm2 = get_comp(body, "via.motion.MotionFsm2")
        if not mfsm2 then return false end
        local layer = mfsm2:get_Layer():add_ref():get_Item(0)
        if not layer then return false end
        local name = mfsm2:call("getCurrentNodeName", 0)
        if not (name:find("^Run%.") or name:find("^Walk%.") or name:find("^Idle%.") or
                name:find("^Hold") or name:find("^Move%.") or
                name:find("Aim") or name:find("Gun")) then
            status = "bad state: " .. name:sub(1, 30)
            return false
        end
        pcall(function() ctx:call("set_AttackSignOwner", target) end)
        local tree  = layer:get_tree_object()
        local start = lcg_pick(#FATAL_NODES)
        for i = 0, #FATAL_NODES - 1 do
            local node_name = FATAL_NODES[((start - 1 + i) % #FATAL_NODES) + 1]
            local node = tree:get_node_by_name(node_name)
            if node then
                local mot = sdk.create_instance("via.motion.SetMotionTransitionInfo"):add_ref()
                mot:set_StartTime(0)
                mfsm2:getLayer(0):call(
                    "setCurrentNode(System.UInt64, via.behaviortree.SetNodeInfo, via.motion.SetMotionTransitionInfo)",
                    node:get_id(), setn, mot)
                status = "fired: " .. node_name
                return true
            end
        end
        status = "no node found"
        return false
    end)
    if not ok then status = "err: " .. tostring(result):sub(1, 50) end
    return ok and result
end

re.on_application_entry("UpdateBehavior", function()
    local ok, err = pcall(function()
        local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
        if not mgr then return end
        local ctx = mgr:call("getPlayerContextRef")
        if not ctx then stunned_target = nil return end

        local body = ctx:get_BodyGameObject()
        if not body or not get_comp(body, "chainsaw.Ch6i5z0BodyUpdater") then
            stunned_target = nil return
        end

        local mfsm2 = get_comp(body, "via.motion.MotionFsm2")
        local cur   = mfsm2 and mfsm2:call("getCurrentNodeName", 0) or ""
        is_attacking = (cur:find("ShiftH") or cur:find("Fatal") or cur:find("BulletRush")) ~= nil

        if triggered and stunned_target and sdk.is_managed_object(stunned_target) then
            trigger_attack(ctx, stunned_target)
            triggered = false
        end

        scan_tick = scan_tick + 1
        if scan_tick % 4 ~= 0 then return end

        local ppos = ctx:get_Position()
        local found, fdist = nil, math.huge
        local ok_em, em = pcall(function() return mgr:get_EnemyManager() end)
        if not ok_em or not em then return end

        local sources = {}
        local ok_cl, cam_list = pcall(function() return em:get_CameraInsideEnemyContextRefs() end)
        if ok_cl and cam_list then
            for i = 0, #cam_list - 1 do
                local ok_e, e = pcall(function() return cam_list[i] end)
                if ok_e and e and sdk.is_managed_object(e) then table.insert(sources, e) end
            end
        end
        if #sources == 0 then
            local ok_fl, fl = pcall(function() return mgr:call("get_EnemyContextList") end)
            if ok_fl and fl then
                local ok_c, cnt = pcall(function() return fl:call("get_Count") end)
                if ok_c and cnt then
                    for i = 0, cnt - 1 do
                        local ok_e, e = pcall(function() return fl:call("get_Item", i) end)
                        if ok_e and e and sdk.is_managed_object(e) then table.insert(sources, e) end
                    end
                end
            end
        end

        for _, enemy in ipairs(sources) do
            local alive = false
            local ok_hp, hp = pcall(function() return enemy:get_HitPoint() end)
            if ok_hp and hp then
                local ok_lv, lv = pcall(function() return hp:get_IsLive() end)
                alive = ok_lv and lv
            end
            if not alive then goto skip end
            if not enemy_stunned(enemy) then goto skip end
            local ok_ep, epos = pcall(function() return enemy:get_Position() end)
            if not ok_ep or not epos then goto skip end
            local d = (ppos - epos):length()
            if d < fdist then fdist = d; found = enemy end
            ::skip::
        end

        if found then
            stunned_target = found
            stunned_dist   = fdist
        elseif not (stunned_target and sdk.is_managed_object(stunned_target)
               and enemy_stunned(stunned_target)) then
            stunned_target = nil
            stunned_dist   = math.huge
        else
            local ok_dp, dpos = pcall(function() return stunned_target:get_Position() end)
            if ok_dp and dpos then stunned_dist = (ppos - dpos):length() end
        end
    end)
    if not ok then status = "err: " .. tostring(err):sub(1, 60) end
end)

re.on_draw_ui(function()
    if imgui.tree_node("Wesker Infinite Melee") then
        imgui.text("v2.15 - warp fx in hook ctx")
        imgui.text(status)
        imgui.separator()
        hk.hotkey_setter("Input: (set to your melee is recommended)")
        imgui.tree_pop()
    end
end)
