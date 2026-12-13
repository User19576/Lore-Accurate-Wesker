local dumped = false

local method_kw = {
    "fatal", "melee", "attack", "sign", "enable", "range",
    "reach", "dist", "shift", "grab", "interact", "prompt",
}

local function matches_kw(name)
    local low = name:lower()
    for _, kw in ipairs(method_kw) do
        if low:find(kw, 1, true) then return true end
    end
    return false
end

local function dump_type_methods(tname, label)
    local t = sdk.find_type_definition(tname)
    if not t then log.info("[RD] type not found: " .. tname) return end
    log.info("[RD] === METHODS: " .. label .. " (" .. tname .. ") ===")
    for _, m in ipairs(t:get_methods()) do
        local mname = m:get_name()
        if matches_kw(mname) then
            local ok, sig = pcall(function() return m:get_function_signature() end)
            log.info("[RD]   " .. mname .. (ok and sig and (" | sig: " .. sig) or ""))
        end
    end
end

local function dump_all_methods(tname, label)
    local t = sdk.find_type_definition(tname)
    if not t then log.info("[RD] type not found: " .. tname) return end
    log.info("[RD] === ALL METHODS: " .. label .. " ===")
    for _, m in ipairs(t:get_methods()) do
        local ok, sig = pcall(function() return m:get_function_signature() end)
        log.info("[RD]   " .. m:get_name() .. (ok and sig and (" | " .. sig) or ""))
    end
end

-- v2 hook diagnostic: log every call to isEnableFatal and whether Wesker detected
local v2_call_count = 0
local v2_wesker_count = 0
local v2_true_count = 0

local function get_comp(go, tname)
    local t = sdk.find_type_definition(tname)
    if not t then return nil end
    return go:call("getComponent(System.Type)", t:get_runtime_type())
end

pcall(function()
    local t = sdk.find_type_definition("chainsaw.EnemyHeadUpdater")
    if not t then log.info("[RD] EnemyHeadUpdater NOT FOUND") return end
    local m = t:get_method("isEnableFatal(chainsaw.CharacterContext)")
    if not m then log.info("[RD] isEnableFatal method NOT FOUND") return end
    log.info("[RD] isEnableFatal hook registered")
    sdk.hook(m,
        function(args)
            v2_call_count = v2_call_count + 1
            pcall(function()
                local ctx = sdk.to_managed_object(args[2])
                if not ctx then return end
                local body = ctx["<BodyGameObject>k__BackingField"]
                if not body or not sdk.is_managed_object(body) then return end
                if get_comp(body, "chainsaw.Ch6i5z0BodyUpdater") then
                    v2_wesker_count = v2_wesker_count + 1
                end
            end)
        end,
        function(retval)
            return retval
        end
    )
end)

re.on_application_entry("UpdateBehavior", function()
    if dumped then return end

    local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
    if not mgr then return end
    local ctx = mgr:call("getPlayerContextRef")
    if not ctx then return end
    local body = ctx:get_BodyGameObject()
    if not body then return end

    local t_bu = sdk.find_type_definition("chainsaw.Ch6i5z0BodyUpdater")
    if not t_bu then return end
    local bu = body:call("getComponent(System.Type)", t_bu:get_runtime_type())
    if not bu then return end

    dumped = true

    log.info("[RD] ========== START ==========")

    -- Dump ALL methods on Ch6i5z0BodyUpdater parent chain with param types
    pcall(function()
        local t = sdk.find_type_definition("chainsaw.Ch6i5z0BodyUpdater")
        while t do
            local tname = t:get_full_name()
            if tname == "System.Object" or tname == "via.Component" then break end
            for _, m in ipairs(t:get_methods()) do
                local ok_n, mname = pcall(function() return m:get_name() end)
                if ok_n and (
                    mname:lower():find("warp") or mname:lower():find("run") or
                    mname:lower():find("attack") or mname:lower():find("fatal") or
                    mname:lower():find("move") or mname:lower():find("navigate") or
                    mname:lower():find("nav") or mname:lower():find("sign")
                ) then
                    local params = {}
                    pcall(function()
                        for _, p in ipairs(m:get_parameters()) do
                            local pt = p:get_type():get_full_name()
                            local pn = p:get_name()
                            table.insert(params, pt .. " " .. pn)
                        end
                    end)
                    local ret = ""
                    pcall(function() ret = " -> " .. m:get_return_type():get_full_name() end)
                    log.info("[RD] BU." .. tname .. "." .. mname .. "(" .. table.concat(params, ", ") .. ")" .. ret)
                end
            end
            t = t:get_parent_type()
        end
    end)

    -- Dump methods on runtime ctx type
    pcall(function()
        local rt = ctx:get_type_definition()
        if rt then dump_type_methods(rt:get_full_name(), "PlayerCtx") end
    end)

    -- Try walking parent chain of ctx type
    pcall(function()
        local rt = ctx:get_type_definition()
        local parent = rt and rt:get_parent_type()
        while parent do
            local pname = parent:get_full_name()
            if pname == "System.Object" then break end
            dump_type_methods(pname, "parent:" .. pname)
            parent = parent:get_parent_type()
        end
    end)

    -- Test <BodyGameObject>k__BackingField access on ctx
    pcall(function()
        local bg = ctx["<BodyGameObject>k__BackingField"]
        log.info("[RD] ctx <BodyGameObject>k__BackingField = " .. tostring(bg))
    end)

    -- Walk parent chain of Ch6i5z0BodyUpdater, dump all float fields + values
    pcall(function()
        local t_bu = sdk.find_type_definition("chainsaw.Ch6i5z0BodyUpdater")
        if not t_bu then log.info("[RD] Ch6i5z0BodyUpdater not found for field dump") return end
        local t = t_bu
        while t do
            local tname = t:get_full_name()
            if tname == "System.Object" then break end
            local fields = t:get_fields()
            local printed_header = false
            for _, f in ipairs(fields) do
                local ok_n, fname = pcall(function() return f:get_name() end)
                local ok_t, ftype = pcall(function() return f:get_type():get_full_name() end)
                if ok_n and ok_t and (
                    ftype == "System.Single" or ftype == "System.Double" or
                    ftype:find("float") or ftype:find("Float")
                ) then
                    if not printed_header then
                        log.info("[RD] === FLOAT FIELDS: " .. tname .. " ===")
                        printed_header = true
                    end
                    local val_str = ""
                    pcall(function()
                        local val = f:get_data(bu)
                        if val ~= nil then val_str = " = " .. tostring(val) end
                    end)
                    log.info("[RD]   " .. fname .. " : " .. ftype .. val_str)
                end
            end
            t = t:get_parent_type()
        end
        log.info("[RD] === END FLOAT FIELDS ===")
    end)

    -- Dump ALL fields (not just floats) on EnemyHeadUpdater parent chain
    -- isEnableFatal range check lives here
    pcall(function()
        local t_eh = sdk.find_type_definition("chainsaw.EnemyHeadUpdater")
        if not t_eh then log.info("[RD] EnemyHeadUpdater NOT FOUND") return end
        -- Get a live instance from any nearby enemy
        local mgr2 = sdk.get_managed_singleton("chainsaw.CharacterManager")
        local em = mgr2 and mgr2:get_EnemyManager()
        local eh_inst = nil
        if em then
            local ok_cl, cam_list = pcall(function() return em:get_CameraInsideEnemyContextRefs() end)
            if ok_cl and cam_list then
                for i = 0, #cam_list - 1 do
                    local ok_e, e = pcall(function() return cam_list[i] end)
                    if ok_e and e and sdk.is_managed_object(e) then
                        local ok_b, eb = pcall(function() return e:get_BodyGameObject() end)
                        if ok_b and eb and sdk.is_managed_object(eb) then
                            local inst = get_comp(eb, "chainsaw.EnemyHeadUpdater")
                            if inst then eh_inst = inst break end
                        end
                    end
                end
            end
        end
        local t = t_eh
        while t do
            local tname = t:get_full_name()
            if tname == "System.Object" or tname == "via.Component" then break end
            local printed_header = false
            for _, f in ipairs(t:get_fields()) do
                local ok_n, fname = pcall(function() return f:get_name() end)
                local ok_t, ftype = pcall(function() return f:get_type():get_full_name() end)
                if ok_n and ok_t then
                    if not printed_header then
                        log.info("[RD] === EHU FIELDS: " .. tname .. " ===")
                        printed_header = true
                    end
                    local val_str = ""
                    if eh_inst then
                        pcall(function()
                            local v = f:get_data(eh_inst)
                            if v ~= nil then val_str = " = " .. tostring(v) end
                        end)
                    end
                    log.info("[RD]   " .. fname .. " : " .. ftype .. val_str)
                end
            end
            t = t:get_parent_type()
        end
        log.info("[RD] === END EHU FIELDS ===")
    end)

    -- Dump all components on body GO
    pcall(function()
        log.info("[RD] === BODY GO COMPONENTS ===")
        local comps = body:call("get_Components")
        if comps then
            for i = 0, comps:call("get_Count") - 1 do
                local c = comps:call("get_Item", i)
                if c and sdk.is_managed_object(c) then
                    local ok_t, tn = pcall(function() return c:get_type_definition():get_full_name() end)
                    if ok_t then log.info("[RD]   comp: " .. tn) end
                end
            end
        end
        log.info("[RD] === END BODY GO COMPONENTS ===")
    end)

    -- Dump AutoWalkCharacter methods
    pcall(function()
        local t = sdk.find_type_definition("chainsaw.AutoWalkCharacter")
        if not t then log.info("[RD] AutoWalkCharacter NOT FOUND") return end
        log.info("[RD] === AutoWalkCharacter METHODS ===")
        for _, m in ipairs(t:get_methods()) do
            local ok_n, mn = pcall(function() return m:get_name() end)
            if ok_n then
                local params = {}
                pcall(function()
                    for _, p in ipairs(m:get_parameters()) do
                        table.insert(params, p:get_type():get_full_name() .. " " .. p:get_name())
                    end
                end)
                local ret = ""
                pcall(function() ret = "->" .. m:get_return_type():get_full_name() end)
                log.info("[RD]   " .. mn .. "(" .. table.concat(params, ", ") .. ")" .. ret)
            end
        end
    end)

    log.info("[RD] ========== DONE ==========")
end)

-- Hook requestWarpMoveAttack to log FSM state when game calls it natively
pcall(function()
    local t = sdk.find_type_definition("chainsaw.Ch6i5z0BodyUpdater")
    if not t then return end
    local m = t:get_method("requestWarpMoveAttack")
    if not m then log.info("[RD] requestWarpMoveAttack NOT FOUND") return end
    log.info("[RD] requestWarpMoveAttack hook registered")
-- Also hook execFatalWarp to log when it fires and the distance at that moment
pcall(function()
    local t = sdk.find_type_definition("chainsaw.Ch6i5z0BodyUpdater")
    local m = t and t:get_method("execFatalWarp")
    if not m then log.info("[RD] execFatalWarp NOT HOOKABLE") return end
    log.info("[RD] execFatalWarp hook registered")
    sdk.hook(m, function(args)
        pcall(function()
            local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
            if not mgr then return end
            local ctx = mgr:call("getPlayerContextRef")
            if not ctx then return end
            local target = ctx:call("get_AttackSignOwner")
            local dist_str = "no target"
            if target and sdk.is_managed_object(target) then
                local body = ctx:get_BodyGameObject()
                if body then
                    local tr = body:call("get_Transform")
                    local gpos = tr:call("get_Position")
                    local epos = target:get_Position()
                    local dx = gpos.x - epos.x
                    local dz = gpos.z - epos.z
                    dist_str = string.format("%.2fm", math.sqrt(dx*dx + dz*dz))
                end
            end
            log.info("[RD] execFatalWarp FIRED | dist=" .. dist_str)
        end)
    end, nil)
end)
    sdk.hook(m, function(args)
        pcall(function()
            local bu = sdk.to_managed_object(args[1])
            if not bu then return end
            local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
            if not mgr then return end
            local ctx = mgr:call("getPlayerContextRef")
            if not ctx then return end
            local body = ctx:get_BodyGameObject()
            if not body then return end
            local mfsm2_t = sdk.find_type_definition("via.motion.MotionFsm2")
            local mfsm2 = mfsm2_t and body:call("getComponent(System.Type)", mfsm2_t:get_runtime_type())
            local node = mfsm2 and mfsm2:call("getCurrentNodeName", 0) or "?"
            local wrc = pcall(function() return bu["_WarpRunCnt"] end) and bu["_WarpRunCnt"] or "?"
            local wra = pcall(function() return bu["_WarpRunAnimPlay"] end) and bu["_WarpRunAnimPlay"] or "?"
            log.info("[RD] requestWarpMoveAttack CALLED | node=" .. tostring(node) .. " | _WarpRunCnt=" .. tostring(wrc) .. " | _WarpRunAnimPlay=" .. tostring(wra))
        end)
    end, nil)
end)

-- Hook requestWarpStartEffect and requestWarpEndEffect
pcall(function()
    local t = sdk.find_type_definition("chainsaw.Ch6i5z0BodyUpdater")
    if not t then return end
    for _, mname in ipairs({"requestWarpStartEffect", "requestWarpEndEffect"}) do
        local m = t:get_method(mname)
        if m then
            local captured = mname
            sdk.hook(m, function(args)
                log.info("[RD] " .. captured .. " CALLED")
            end, nil)
        end
    end
end)

local live_node = "..."

re.on_application_entry("UpdateBehavior", function()
    pcall(function()
        local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
        if not mgr then return end
        local ctx = mgr:call("getPlayerContextRef")
        if not ctx then return end
        local body = ctx:get_BodyGameObject()
        if not body then return end
        local mfsm2 = get_comp(body, "via.motion.MotionFsm2")
        if not mfsm2 then return end
        local n = mfsm2:call("getCurrentNodeName", 0)
        if n then live_node = n end
    end)
end)

re.on_draw_ui(function()
    if imgui.tree_node("State Logger") then
        imgui.text("FSM node: " .. live_node)
        if imgui.button("Reset dump") then
            dumped = false
            v2_call_count = 0
            v2_wesker_count = 0
            v2_true_count = 0
        end
        imgui.tree_pop()
    end
end)
