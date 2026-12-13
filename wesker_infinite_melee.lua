local hk = require("Hotkeys/Hotkeys")

local HOTKEYS = {["Input: (set to your melee is recommended)"] = "F"}
hk.setup_hotkeys(HOTKEYS)

local ATTACK_NODES = {
    "Attack0",
    "Attack1",
    "Attack2",
    "Attack3",
    "Attack4",
    "Attack5",
    "ch0000_ShiftH_510_Attack3",
    "ch0000_ShiftH_565_Attack13",
    "ch0000_ShiftH_500_Attack",
    "ch0000_ShiftH_700_Attack",
}

local setn = ValueType.new(sdk.find_type_definition("via.behaviortree.SetNodeInfo"))

local field_red_eye = nil
pcall(function()
    local t = sdk.find_type_definition("chainsaw.Ch6i5z0BodyUpdater")
    if not t then return end
    for _, f in ipairs(t:get_fields()) do
        if f:get_name() == "_StateRedEye" then
            field_red_eye = f
            break
        end
    end
end)

local scan_tick      = 0
local stat_status    = "idle"
local rand_state     = 12345
local function lcg_pick(n)
    rand_state = (rand_state * 1664525 + 1013904223) % 2147483648
    return (rand_state % n) + 1
end
local stunned_target  = nil
local stunned_dist    = 0
local triggered       = false
local is_attacking    = false
local near_item       = false
local face_frames     = 0
local face_angle      = 0
local cooldown_frames = 0
local move_frames     = 0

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

pcall(function()
    local t_ch6 = sdk.find_type_definition("chainsaw.Ch6i5z0BodyUpdater")
    local m = t_ch6 and t_ch6:get_method("execFatalWarp")
    if not m then return end
    sdk.hook(m, function(args) end, nil)
end)

pcall(function()
    local drop_t = sdk.find_type_definition("chainsaw.DropItem")
    local pickup_m = drop_t and drop_t:get_method("onAcceptPickup")
    if pickup_m then
        sdk.hook(pickup_m, function() near_item = true end, nil)
    end
end)

re.on_application_entry("UpdateHID", function()
    triggered = false
    near_item = false
    if not (stunned_target and sdk.is_managed_object(stunned_target)) then return end
    if is_attacking then return end
    if cooldown_frames > 0 then return end
    if stunned_dist <= 2.5 then return end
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
        if not (name:find("^Run%.") or name:find("^Walk%.") or
                name:find("^Idle%.") or name:find("^Hold") or
                name:find("^Move%.")) then
            stat_status = "bad state: " .. name:sub(1, 30)
            return false
        end

        local is_mayhem = false
        pcall(function()
            local bu = ctx._BodyUpdater
            if bu and sdk.is_managed_object(bu) and field_red_eye then
                local ok2, v = pcall(function() return field_red_eye:get_data(bu) end)
                is_mayhem = ok2 and (v == true or v == 1)
            end
        end)
        if is_mayhem then
            stat_status = "Mayhem active"
            return false
        end

        pcall(function() ctx:call("set_AttackSignOwner", target) end)

        face_frames = 30
        pcall(function()
            local tr = body:call("get_Transform")
            local gpos = tr:call("get_Position")
            local epos = target:get_Position()
            face_angle = math.atan(epos.x - gpos.x, epos.z - gpos.z)
        end)

        local tree = layer:get_tree_object()
        local start = lcg_pick(#ATTACK_NODES)
        for i = 0, #ATTACK_NODES - 1 do
            local node_name = ATTACK_NODES[((start - 1 + i) % #ATTACK_NODES) + 1]
            local node = tree:get_node_by_name(node_name)
            if node then
                local mot = sdk.create_instance("via.motion.SetMotionTransitionInfo"):add_ref()
                mot:set_StartTime(0)
                mfsm2:getLayer(0):call(
                    "setCurrentNode(System.UInt64, via.behaviortree.SetNodeInfo, via.motion.SetMotionTransitionInfo)",
                    node:get_id(), setn, mot)
                stat_status = "fired: " .. node_name
                return true
            end
        end
        stat_status = "no node found"
        return false
    end)
    if not ok then
        stat_status = "atk err: " .. tostring(result):sub(1, 50)
        return false
    end
    if ok and result then
        cooldown_frames = 60
        move_frames     = 50
    end
    return ok and result
end

re.on_application_entry("UpdateBehavior", function()
    local ok, err = pcall(function()
        if cooldown_frames > 0 then cooldown_frames = cooldown_frames - 1 end
        if move_frames     > 0 then move_frames     = move_frames     - 1 end

        local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
        if not mgr then stat_status = "no mgr" return end
        local ctx = mgr:call("getPlayerContextRef")
        if not ctx then
            stunned_target = nil
            face_frames = 0
            stat_status = "no ctx"
            return
        end

        local body = ctx:get_BodyGameObject()
        if not body or not get_comp(body, "chainsaw.Ch6i5z0BodyUpdater") then
            stunned_target = nil
            face_frames = 0
            triggered = false
            cooldown_frames = 0
            stat_status = "not Wesker"
            return
        end

        local mfsm2  = body and get_comp(body, "via.motion.MotionFsm2")
        local curname = mfsm2 and mfsm2:call("getCurrentNodeName", 0) or ""
        is_attacking = (curname:find("ShiftH") or curname:find("Fatal")) ~= nil

        if move_frames > 0 and stunned_target and sdk.is_managed_object(stunned_target) then
            pcall(function()
                if not enemy_stunned(stunned_target) then return end
                ctx:call("set_AttackSignOwner", stunned_target)
                local b = ctx:get_BodyGameObject()
                if not b then return end
                local tr = b:call("get_Transform")
                local gpos = tr:call("get_Position")
                local epos = stunned_target:get_Position()
                local dx, dz = epos.x - gpos.x, epos.z - gpos.z
                local dist = math.sqrt(dx * dx + dz * dz)
                if dist > 1.5 then
                    local move = (dist - 1.5) * 0.20
                    local nx, nz = dx / dist, dz / dist
                    tr:call("set_Position",
                        Vector3f.new(gpos.x + nx * move, gpos.y, gpos.z + nz * move))
                end
            end)
        end

        if triggered and not near_item and stunned_target and sdk.is_managed_object(stunned_target) then
            trigger_attack(ctx, stunned_target)
            triggered = false
        end

        scan_tick = scan_tick + 1
        if scan_tick % 4 ~= 0 then return end

        local ppos = ctx:get_Position()
        local found, fdist = nil, math.huge
        local ok_em, em = pcall(function() return mgr:get_EnemyManager() end)
        if ok_em and em then
            local sources = {}
            local ok_cl, cam_list = pcall(function()
                return em:get_CameraInsideEnemyContextRefs()
            end)
            if ok_cl and cam_list then
                for i = 0, #cam_list - 1 do
                    local ok_e, e = pcall(function() return cam_list[i] end)
                    if ok_e and e and sdk.is_managed_object(e) then
                        table.insert(sources, e)
                    end
                end
            end
            if #sources == 0 then
                local ok_fl, fl = pcall(function() return mgr:call("get_EnemyContextList") end)
                if ok_fl and fl then
                    local ok_c, cnt = pcall(function() return fl:call("get_Count") end)
                    if ok_c and cnt then
                        for i = 0, cnt - 1 do
                            local ok_e, e = pcall(function() return fl:call("get_Item", i) end)
                            if ok_e and e and sdk.is_managed_object(e) then
                                table.insert(sources, e)
                            end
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
        end

        if found then
            stunned_target = found
            stunned_dist   = fdist
            stat_status    = string.format("stunned @ %.1fm", stunned_dist)
        elseif stunned_target and sdk.is_managed_object(stunned_target) then
            local alive2 = false
            local ok_hp2, hp2 = pcall(function() return stunned_target:get_HitPoint() end)
            if ok_hp2 and hp2 then
                local ok_lv2, lv2 = pcall(function() return hp2:get_IsLive() end)
                alive2 = ok_lv2 and lv2
            end
            if not alive2 then
                stunned_target = nil
                stat_status = "target died"
            elseif not enemy_stunned(stunned_target) then
                stunned_target = nil
                stat_status = "enemy recovered"
            else
                local ok_dp, dpos = pcall(function() return stunned_target:get_Position() end)
                if ok_dp and dpos then stunned_dist = (ppos - dpos):length() end
                stat_status = string.format("holding @ %.1fm", stunned_dist)
            end
        else
            stunned_target = nil
            stat_status    = ""
        end
    end)
    if not ok then stat_status = "err: " .. tostring(err):sub(1, 60) end
end)

re.on_application_entry("PrepareRendering", function()
    if face_frames <= 0 then return end
    face_frames = face_frames - 1
    pcall(function()
        local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
        if not mgr then return end
        local ctx = mgr:call("getPlayerContextRef")
        if not ctx then return end
        local body = ctx:get_BodyGameObject()
        if not body or not sdk.is_managed_object(body) then return end
        local bu = ctx._BodyUpdater
        local ma = bu and bu["<MoveAngle>k__BackingField"]
        if ma then
            ma._Target = face_angle
            pcall(function() ma["_Current"] = face_angle end)
        end
        local tr = body:call("get_Transform")
        local euler = tr:call("get_EulerAngle")
        tr:call("set_EulerAngle", Vector3f.new(euler.x, face_angle, euler.z))
    end)
end)

re.on_frame(function()
    if not (stunned_target and sdk.is_managed_object(stunned_target)) then return end
    local cam = sdk.get_primary_camera()
    if not cam then return end
    local ok_p, epos = pcall(function() return stunned_target:get_Position() end)
    if not ok_p or not epos then return end
    local ok_s, sp = pcall(function()
        return cam:call("worldToScreen", epos + Vector3f.new(0, 1.8, 0))
    end)
    if not ok_s or not sp or sp.z <= 0 then return end
    draw.text("[F] MELEE", sp.x - 30, sp.y, 0xFF00FFFF)
end)

re.on_draw_ui(function()
    if imgui.tree_node("Wesker Infinite Melee") then
        imgui.text("v1.0")
        imgui.separator()
        hk.hotkey_setter("Input: (set to your melee is recommended)")
        imgui.tree_pop()
    end
end)
