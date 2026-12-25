-- Lore Accurate Wesker | RE4 Remake Mercenaries | User19576
local version = "1.0"
local debug_build = false
local offsets = {FatalKick = 0.0, FatalRoundKick = 0.0, FatalNotice = 3.0}
local exit_margin = 0.2
local installed, session = false, nil
local distance = 100
local fault, config_warning

local function report(text)
    log.info("[WNE] " .. text)
end

local function valid(obj)
    return obj and sdk.is_managed_object(obj)
end

-- BEGIN DEBUG
debug_build = true
local last_attack

-- Only keep the shape references for the current physics pass. Re-read each
-- sphere on cleanup: the game may have moved it since registration.
local radius_edit
local function sphere_value(shape)
    assert(valid(shape), "sphere unavailable")
    local t = shape:get_type_definition()
    local kind = t and t:get_full_name()
    assert(kind == "via.physics.ContinuousSphereShape" or kind == "via.physics.SphereShape",
        "unexpected sphere type")
    return assert(shape:call("get_Sphere"), "sphere value unavailable"), kind
end

local function set_radius(shape, sphere, radius)
    sphere:set_field("r", radius)
    shape:call("set_Sphere", sphere)
    assert(math.abs(sphere_value(shape).r - radius) < 0.00001, "radius readback failed")
end

local function restore_sphere(shape, original, applied)
    local sphere = sphere_value(shape)
    local radius = sphere.r
    if math.abs(radius - applied) < 0.00001 then
        set_radius(shape, sphere, original)
    elseif radius ~= original then
        error("radius changed externally; left untouched")
    end
    return radius
end

local function try_restore(shape, original, applied)
    local ok, result = pcall(restore_sphere, shape, original, applied)
    if ok then return true, result end
    -- A setter can fail before or after writing. Re-check ownership once.
    return pcall(restore_sphere, shape, original, applied)
end

local function restore_radius(samples)
    local edits = radius_edit
    if not edits then return end
    radius_edit = nil
    -- Attempt every restoration even if a sibling was changed externally.
    for _, edit in ipairs(edits) do
        local ok, err = try_restore(edit.source, edit.radius, edit.applied)
        local read, world = try_restore(edit.world, edit.world_radius, edit.applied)
        if ok and read then
            edit.readback = world
        else
            edit.error = tostring(not ok and err or world)
            if session then session.reach = false end
        end
    end
    for _, edit in ipairs(edits) do
        if edit.error then
            report(("Reach off: cleanup failed: sphere=%d %s"):format(edit.index, edit.error))
        else
            report(("Reach %.0fms sphere=%d worldR=%.3f restored=%.3f %s"):format(
                edits.ms, edit.index, edit.readback, edit.radius,
                samples and samples[edit.index] or "gap=?"))
        end
    end
end

-- END DEBUG

local enabled = not debug_build
local config = "WeskerInfiniteMelee.json"

local function valid_distance(value)
    return type(value) == "number" and value >= 10 and value <= 100 and value % 1 == 0
end

if not debug_build then
    local ok, saved = pcall(function() return json.load_file(config) end)
    if ok and type(saved) == "table" then
        if type(saved.enabled) == "boolean" then enabled = saved.enabled end
        if valid_distance(saved.distance) then distance = math.floor(saved.distance) end
    elseif not ok then
        config_warning = "Could not load settings. Using defaults."
    end
end

local function save_settings()
    if debug_build then return end
    local ok, result = pcall(function()
        return json.dump_file(config, {enabled=enabled, distance=distance})
    end)
    config_warning = nil
    if not ok or result == false then config_warning = "Could not save settings." end
end

-- A body going away ends its session, not the user's saved preference.
local function stop_session()
    -- BEGIN DEBUG
    restore_radius()
    if session then report(("Stopped after %d overrides"):format(session.count)) end
    -- END DEBUG
    session = nil
end

local function disable(reason)
    stop_session()
    enabled, fault = false, reason
    if reason then report(reason) end
end

-- The character-kind argument to getRangeXZ is not a verified player ID.
-- Check the active player on UpdateBehavior, outside the range hook.
local function wesker_body()
    local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
    local ctx = valid(mgr) and mgr:call("getPlayerContextRef")
    local body = valid(ctx) and ctx:call("get_BodyGameObject")
    if not valid(body) then return nil end
    local t = sdk.typeof("chainsaw.Ch6i5z0BodyUpdater")
    local updater = valid(t) and body:call("getComponent(System.Type)", t)
    if valid(updater) then return body:get_address(), body, ctx, updater end
end

local function install()
    assert(thread and thread.get_hook_storage and sdk.float_to_ptr, "missing hook API")
    local enum_name = "chainsaw.CharacterFatalRange.Type"
    local enum = assert(sdk.find_type_definition(enum_name), "missing range enum")
    local names, found = {}, 0
    for _, field in ipairs(enum:get_fields()) do
        local name = field:get_name()
        if offsets[name] and field:is_static() then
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
        local limit = distance + offsets[s.name] + (s.out_check and exit_margin or 0)
        -- Preserve disabled checks, invalid results and already longer ranges.
        if not (original > 0 and original < limit) then return retval end
        local result = assert(sdk.float_to_ptr(limit), "range conversion failed")
        -- BEGIN DEBUG
        local seen = s.out_check and session.exits or session.entries
        if not seen[s.name] then
            report(("%s id=%d outCheck=%s native=%g returned=%g"):format(
                s.name, s.kind, tostring(s.out_check), original, sdk.to_float(result)))
            seen[s.name] = true
        end
        session.count = session.count + 1
        -- END DEBUG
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

-- BEGIN DEBUG
-- Temporary BUG-002 trial. Observe the player's own attack requests, not
-- every collider on the motion track. Never hold a managed object across ticks.
local trial_clock, application
local trial_nodes = {
    ["Fatal.FatalAttack.ch0_902_FATAL_KICK.ch0000_ShiftH_500_Attack"] = 500,
    ["Fatal.FatalAttack.ch0_902_FATAL_KICK.ch0000_ShiftH_700_Attack"] = 700,
}

local function observe_request(args, dash)
    -- The native collider call has no managed thread argument. Match the
    -- collider itself before reading IDs; the HitController wrapper is bypassed.
    dash.calls = dash.calls + 1
    if sdk.to_int64(args[1]) ~= dash.collider then return end
    local group = sdk.to_int64(args[2]) & 0xffffffff
    local id = sdk.to_int64(args[3]) & 0xffffffff
    dash.seen = dash.seen + 1
    if id == dash.warp then
        dash.warp_seen = dash.warp_seen + 1
        return
    end
    if #dash.pending >= 16 then error("too many collision requests") end
    dash.pending[#dash.pending + 1] = {group = group, id = id}
end

-- A hit check may run before UpdateBehavior has decoded that tick's request.
-- Save only scalar observations and match the attack data at dash end.
local function contact_sample(info, event)
    local c = info:call("get_DamageCollidable")
    if not valid(c) then return end
    event.contact = c:get_address()
    local data = c:call("get_UserData")
    local t = valid(data) and data:get_type_definition()
    event.contact_kind = t and t:get_full_name()
end

local function watch_hits(name, checking)
    local t = sdk.find_type_definition("chainsaw.Ch6i5z0HeadUpdater")
    local method = t and t:get_method(name)
    local params = method and method:get_param_types()
    assert(params and not method:is_static() and #params == 1
        and params[1]:get_full_name():match("DamageInfo$")
        and method:get_return_type():get_full_name() == (checking and "System.Boolean" or "System.Void"),
        "unexpected hit callback")

    local function before(args, d)
        if sdk.to_int64(args[2]) ~= d.head then return end
        local info = sdk.to_managed_object(args[3])
        local data = valid(info) and info:call("get_AttackUserData")
        if not valid(data) then d.incomplete = true; return end
        local recipient = info:call("get_DamageGameObject")
        local s = thread.get_hook_storage()
        s.event = {address = data:get_address(), check = checking, time = d.tick - d.start,
            body = valid(recipient) and recipient:get_address()}
        if not checking and s.event.body and s.event.body == d.target_body then
            pcall(contact_sample, info, s.event)
        end
        s.dash = d
    end
    local function after(retval, d)
        local s = thread.get_hook_storage()
        if s.dash ~= d then return end
        if #d.events >= 64 then d.incomplete = true; return end
        if checking then s.event.accepted = (sdk.to_int64(retval) & 0xff) ~= 0 end
        d.events[#d.events + 1] = s.event
    end
    sdk.hook(method, function(args)
        local d = session and session.dash
        if d and not pcall(before, args, d) then d.incomplete = true end
    end, function(retval)
        local d = session and session.dash
        if d and not pcall(after, retval, d) then d.incomplete = true end
        return retval
    end)
end

local function hit_summary(d)
    if not d.head or not d.request then return "callbacks=?" end
    local checks, accepted, hits, matched, first = 0, 0, 0, 0, nil
    local target_checks, target_accepted, unknown = 0, 0, 0
    local contact = "?"
    for _, e in ipairs(d.events) do
        if e.address == d.request.address then
            if e.check then
                checks = checks + 1
                if e.accepted then accepted = accepted + 1 end
                if not e.body or not d.target_body then
                    unknown = unknown + 1
                elseif e.body == d.target_body then
                    target_checks = target_checks + 1
                    if e.accepted then target_accepted = target_accepted + 1 end
                end
            else
                hits = hits + 1
                if e.body and e.body == d.target_body then
                    matched = matched + 1
                    if not first then
                        first = e.time
                        contact = (d.damage_labels[e.contact] or "?") .. ":" .. (e.contact_kind or "?")
                    end
                end
            end
        end
    end
    return ("checks=%d accepted=%d hits=%d targetHits=%s firstTarget=%s other=%d targetChecks=%d targetAccepted=%d unknownChecks=%d contact=%s%s")
        :format(checks, accepted, hits, d.target_body and tostring(matched) or "?",
            first and ("~%.0fms"):format(first * 1000) or "?", #d.events - checks - hits,
            target_checks, target_accepted, unknown, contact, d.incomplete and " incomplete" or ""),
        d.target_body and not d.incomplete and matched or nil
end

local callbacks_ready
local function install_trial()
    local app = sdk.find_type_definition("via.Application")
    application = assert(sdk.get_native_singleton("via.Application"), "clock unavailable")
    local clock = assert(app and app:get_method("get_UpTimeSecond"), "clock unavailable")
    local t = sdk.find_type_definition("via.physics.RequestSetCollider")
    local method = t and t:get_method("registerRequestSet(System.UInt32, System.UInt32)")
    local params = method and method:get_param_types()
    assert(params and not method:is_static() and #params == 2
        and params[1]:get_full_name() == "System.UInt32"
        and params[2]:get_full_name() == "System.UInt32"
        and method:get_return_type():get_full_name() == "System.Void", "request API unavailable")
    sdk.hook(method, function(args)
        local dash = session and session.dash
        if not dash or dash.replaying or dash.error then return end
        local ok, err = pcall(observe_request, args, dash)
        if not ok then dash.error = tostring(err) end
    end, function(retval) return retval end)
    trial_clock = clock
    local check_ok, check_err = pcall(watch_hits, "onHitAttackCheck", true)
    local hit_ok, hit_err = pcall(watch_hits, "onHitAttack", false)
    callbacks_ready = check_ok and hit_ok
    if not callbacks_ready then report("Trial callbacks incomplete: " .. tostring(check_err or hit_err)) end
end

local function attack_data(collider, request)
    local data = collider:call("getRequestSetUserData(System.UInt32, System.UInt32)",
        request.group, request.id)
    local t = valid(data) and data:get_type_definition()
    if t and t:get_full_name() == "chainsaw.collision.AttackUserData"
        and data:call("get_IsAttackSign") == false and data:call("get_IsGrapple") == false then
        return data:get_address()
    end
end

local function xyz(p)
    if not p then return "?" end
    return ("%.1f,%.1f,%.1f"):format(p.x, p.y, p.z)
end

-- Lock the first fatal target for this dash. Re-find it from live contexts
-- if selection clears; never dereference a saved address or substitute a bystander.
local function fatal_target(d, updater)
    local head = updater:call("get__Ch6i5Z0HeadUpdater")
    if not valid(head) then return end
    local address = head:get_address()
    if d.head and d.head ~= address then return end
    d.head = address
    local enemy = head:call("get_FatalTargetEnemyContext")
    if valid(enemy) then
        d.target = d.target or enemy:get_address()
        if enemy:get_address() == d.target then return enemy end
    end
    if not d.target then return end
    local mgr = sdk.get_managed_singleton("chainsaw.CharacterManager")
    local list = valid(mgr) and mgr:call("get_EnemyContextList")
    if not valid(list) then return end
    for i = 0, list:call("get_Count") - 1 do
        local candidate = list:call("get_Item", i)
        if valid(candidate) and candidate:get_address() == d.target then return candidate end
    end
end

local function target_sample(d, updater)
    local enemy = fatal_target(d, updater)
    if not valid(enemy) then return "?" end
    local body = enemy:call("get_BodyGameObject")
    if valid(body) then
        if d.target_body and d.target_body ~= body:get_address() then return "?" end
        d.target_body = body:get_address()
    end
    local pos = enemy:call("get_Position")
    local health = enemy:call("get_HitPoint")
    local hp = valid(health) and health:call("get_CurrentHitPoint")
    return ("%s hp=%s"):format(xyz(pos), tostring(hp or "?")), body
end

-- A sphere is a capsule with a zero-length axis. Copy coordinates while
-- the transformed value is live; keep geometry local to this update.
local function finite_point(p)
    return p and math.abs(p.x) < math.huge and math.abs(p.y) < math.huge and math.abs(p.z) < math.huge
end

local function geometry(c, label)
    if not valid(c) then return nil end
    local enabled = c:call("get_Enabled")
    if enabled == false then return false end
    if enabled ~= true then return nil end
    local shape = c:call("get_TransformedShape")
    local t = valid(shape) and shape:get_type_definition()
    local kind = t and t:get_full_name()
    local a, b, radius
    if kind == "via.physics.SphereShape" then
        a, radius = shape:call("get_Center"), shape:call("get_Radius")
    elseif kind == "via.physics.ContinuousSphereShape" then
        local sphere = shape:call("get_Sphere")
        if sphere then a, radius = sphere.pos, sphere.r end
    elseif kind == "via.physics.CapsuleShape" or kind == "via.physics.ContinuousCapsuleShape" then
        local capsule = shape:call("get_Capsule")
        if not capsule or not capsule.p1 then return nil end
        a, b, radius = capsule.p0, capsule.p1, capsule.r
    end
    if not finite_point(a) or (b and not finite_point(b)) then return nil end
    if not radius or not (radius > 0 and radius < math.huge) then return nil end
    local tip = b or a
    local dx, dy, dz = tip.x - a.x, tip.y - a.y, tip.z - a.z
    return {x=a.x, y=a.y, z=a.z, dx=dx, dy=dy, dz=dz, length2=dx*dx + dy*dy + dz*dz,
        radius=radius, label=label, kind=kind}
end

local function clamp01(x)
    return math.max(0, math.min(1, x))
end

-- Closest points on two finite 3D segments. Clamp the second parameter
-- and re-project onto the first if the closest point is an endpoint.
local function surface_gap(a, b)
    local x, y, z = a.x - b.x, a.y - b.y, a.z - b.z
    local aa, bb = a.length2, b.length2
    local ab = a.dx*b.dx + a.dy*b.dy + a.dz*b.dz
    local ax = a.dx*x + a.dy*y + a.dz*z
    local bx = b.dx*x + b.dy*y + b.dz*z
    local s, t = 0, 0
    if aa < 1e-12 then
        if bb >= 1e-12 then t = clamp01(bx / bb) end
    elseif bb < 1e-12 then
        s = clamp01(-ax / aa)
    else
        local det = aa*bb - ab*ab
        if det > 1e-12 * aa*bb then s = clamp01((ab*bx - bb*ax) / det) end
        t = clamp01((ab*s + bx) / bb)
        s = clamp01((ab*t - ax) / aa)
    end
    x, y, z = x + s*a.dx - t*b.dx, y + s*a.dy - t*b.dy, z + s*a.dz - t*b.dz
    return math.sqrt(x*x + y*y + z*z) - (a.radius + b.radius)
end

local function collect_shape(shapes, label, c)
    local read, g = pcall(geometry, c, label)
    if not read or g == nil then
        shapes.partial = true
        return nil
    end
    if g then shapes[#shapes + 1] = g end
    return g
end

local function shape_samples(collider, r, detailed)
    local n = collider:call("getNumCollidables(System.UInt32, System.UInt32)", r.group, r.id)
    if not n or n == 0 then return "none" end
    local parts, shapes = {}, {partial = n > 6}
    for i = 1, math.min(n, detailed and 6 or 1) do
        local ok, c = pcall(collider.call, collider, "getCollidable(System.UInt32, System.UInt32, System.UInt32)",
            r.group, r.id, i - 1)
        local g = collect_shape(shapes, i, ok and c or nil)
        local sample = g == false and "disabled" or "?"
        if g then
            local coords = xyz(g)
            if g.kind:find("Capsule", 1, true) then
                coords = coords .. "/" .. xyz({x=g.x + g.dx, y=g.y + g.dy, z=g.z + g.dz})
            end
            sample = ("enabled=true %s %s r=%.2f"):format(g.kind, coords, g.radius)
        end
        parts[i] = ("%d/%d %s"):format(i, n, sample)
    end
    return table.concat(parts, " | "), shapes
end

local function component(body, name)
    local t = sdk.typeof(name)
    if valid(t) then return body:call("getComponent(System.Type)", t) end
end

-- Only damage metadata qualifies. A generic wrapper can hold the actual
-- metadata on its parent or leave it to the individual collidable.
local function damage_kind(data, kinds)
    for _ = 1, 2 do
        local def = valid(data) and data:get_type_definition()
        local kind = def and def:get_full_name()
        if not kind then return nil end
        if kinds then kinds[kind] = true end
        if kind == "chainsaw.collision.EnemyDamageUserData" or kind == "chainsaw.collision.DamageUserData" then
            return true
        end
        if kind ~= "via.physics.RequestSetColliderUserData" and kind ~= "via.physics.ColliderSetUserData" then
            return false
        end
        data = data:call("get_ParentUserData")
    end
end

local function read_damage(scan, label, known, source, method, ...)
    local c = source:call(method, ...)
    if not valid(c) then scan.partial = true; return end
    if not known then
        local identified = damage_kind(c:call("get_UserData"), scan.kinds)
        if identified == nil then scan.partial = true end
        if not identified then return end
    end
    local address = c:get_address()
    if scan.seen[address] then return end
    scan.seen[address] = true
    scan.labels[address] = label
    collect_shape(scan, label, c)
end

local function scan_shapes(scan, source, count, prefix, known, set)
    if count > scan.left then scan.partial = true end
    for j = 0, math.min(count, scan.left) - 1 do
        scan.left = scan.left - 1
        local ok
        if set then
            ok = pcall(read_damage, scan, prefix .. j, known, source,
                "getCollidableFromIndex(System.UInt32, System.UInt32)", set, j)
        else
            ok = pcall(read_damage, scan, prefix .. j, false, source, "getCollider(System.UInt32)", j)
        end
        if not ok then scan.partial = true end
    end
end

local function scan_body(scan, body)
    local hit = component(body, "chainsaw.HitController")
    local colliders = valid(hit) and hit:call("get_Colliders")
    if not valid(colliders) then colliders = component(body, "via.physics.Colliders") end
    if not valid(colliders) then return end
    scan.body_count = colliders:call("get_NumColliders")
    scan_shapes(scan, colliders, scan.body_count, "C")
end

local function scan_requests(scan, body)
    local collider = component(body, "via.physics.RequestSetCollider")
    if not valid(collider) then return end
    local n = collider:call("get_NumRequestSets")
    scan.total = n
    if n > 64 then scan.partial = true end
    for i = 0, math.min(n, 64) - 1 do
        local data = collider:call("getRequestSetUserDataFromIndex(System.UInt32)", i)
        local known = damage_kind(data, scan.kinds)
        if known ~= false then
            if known then scan.sets = scan.sets + 1 end
            local count = collider:call("getNumCollidablesFromIndex(System.UInt32)", i)
            scan_shapes(scan, collider, count, i .. ":", known, i)
        end
    end
end

local function damage_shapes(d, body)
    local damage = {left=64, sets=0, seen={}, labels=d.damage_labels, kinds=not d.logged_kinds and {} or nil}
    local body_ok = pcall(scan_body, damage, body)
    local requests_ok = pcall(scan_requests, damage, body)
    if not body_ok or not requests_ok then damage.partial = true end
    if damage.kinds then
        local names = {}
        for kind in pairs(damage.kinds) do names[#names + 1] = kind end
        table.sort(names)
        report("Trial collider types: " .. table.concat(names, ", "):sub(1, 512))
        d.logged_kinds = true
    end
    return damage
end

local function nearest_damage(attack, damage)
    local best, label = math.huge, "?"
    for _, b in ipairs(damage) do
        local gap = surface_gap(attack, b)
        if gap < best then best, label = gap, b.label end
    end
    return best, label
end

local function reach_sample(d, body, attacks)
    if not valid(body) then return "gap=? no-body" end
    if not attacks or #attacks == 0 then return "gap=? no-attack" end
    local damage = damage_shapes(d, body)
    local best, pair = math.huge, "?"
    for _, a in ipairs(attacks) do
        local gap, label = nearest_damage(a, damage)
        if gap < best then best, pair = gap, a.label .. "/" .. label end
    end
    return ("gap=%s pair=%s active=%d:%d bodyColliders=%s damageSets=%d/%s%s"):format(
        best < math.huge and ("%.3f"):format(best) or "?", pair, #attacks, #damage,
        tostring(damage.body_count or "?"), damage.sets, tostring(damage.total or "?"),
        (attacks.partial or damage.partial) and " partial" or "")
end

-- Sample before any renewal this tick. Diagnostic failures must not stop the trial.
local function sample_trial(d, updater, pos, hit, collider, native, now)
    local phase = native and "native" or (now < d.request.until_time and "tail" or "expired")
    -- The 500 strike can retract between the normal 65 ms samples.
    local detailed = phase == "tail" and d.distance2 > 10.2^2 and trial_nodes[d.node] == 500
    if detailed then
        if d.arrival_samples >= 20 then return end
        d.arrival_samples = d.arrival_samples + 1
    else
        if d.samples >= 7 or (d.phase == phase and (phase == "expired" or now < d.next_sample)) then return end
        d.samples = d.samples + 1
    end
    d.phase, d.next_sample = phase, now + 0.065
    local target_ok, target, body = pcall(target_sample, d, updater)
    local measure = detailed or (native and d.samples == 1)
    local shape_ok, shape, attacks = pcall(shape_samples, collider, d.request, measure)
    local reach = ""
    if measure then
        local measured, text = pcall(reach_sample, d, body, attacks)
        reach = " " .. (measured and text or "gap=? read-error")
    end
    local ok, attack = pcall(function() return hit:call("get_AttackEnable") end)
    report(("Trial sample %.0fms %s %d:%d player=%s target=%s attack=%s%s shape=%s")
        :format((now - d.start) * 1000, phase, d.request.group, d.request.id,
            xyz(pos), target_ok and target or "?", ok and tostring(attack) or "?", reach, shape_ok and shape or "?"))
    if phase == "expired" and d.arrival_samples > 0 then report("Trial expiry: " .. hit_summary(d)) end
end

-- Read all three transformed spheres against the same target pose before cleanup.
local function physics_samples(edits)
    local d = session and session.dash
    if not d or d ~= edits.dash or not d.target_body or d.renewals > 20 then return end
    local player, _, _, updater = wesker_body()
    if player ~= session.body then return end
    local target, body = target_sample(d, updater)
    if not valid(body) then return end
    local damage = damage_shapes(d, body)
    local samples = {}
    for _, edit in ipairs(edits) do
        local ok, attack = pcall(geometry, edit.collidable, edit.index)
        local gap, label = math.huge, "?"
        if ok and attack then gap, label = nearest_damage(attack, damage) end
        samples[edit.index] = ("gap=%s enemy=%s damage=%d%s target=%s"):format(
            gap < math.huge and ("%.3f"):format(gap) or "?", label, #damage,
            damage.partial and " partial" or "", target)
    end
    return samples
end

-- Validate the whole 0:7 layout before any write. The local radii
-- propagate through the game's own pose updates during registration.
local function extend_spheres(collider, r, d)
    local count = collider:call("getNumCollidables(System.UInt32, System.UInt32)", r.group, r.id)
    assert(r.group == 0 and r.id == 7 and count == 6, "unexpected attack layout")
    local method = "getCollidable(System.UInt32, System.UInt32, System.UInt32)"
    local edits = {ms=(d.tick - d.start) * 1000, dash=d}
    local seen = {}
    for i = 1, 6 do
        local c = collider:call(method, r.group, r.id, i - 1)
        assert(valid(c), "missing attack collidable")
        local source, world = c:call("get_Shape"), c:call("get_TransformedShape")
        assert(valid(source) and valid(world), "missing attack shape")
        local a, b = source:get_address(), world:get_address()
        if i >= 4 then
            assert(a ~= b and not seen[a] and not seen[b], "shared attack shape")
            local sphere = sphere_value(source)
            local transformed, kind = sphere_value(world)
            assert(kind == "via.physics.ContinuousSphereShape" and sphere.r == 1
                and math.abs(transformed.r - 1) < 0.00001, "unexpected sphere " .. i .. " geometry")
            edits[#edits + 1] = {index=i, collidable=c, source=source, world=world,
                radius=sphere.r, world_radius=transformed.r, applied=i == 6 and 1.30 or 1.15}
        end
        seen[a], seen[b] = true, true
    end
    radius_edit = edits
    for _, edit in ipairs(edits) do
        set_radius(edit.source, sphere_value(edit.source), edit.applied)
    end
end

local function update_trial(s, body, ctx, updater)
    if not trial_clock then install_trial() end
    local t = sdk.typeof("via.motion.MotionFsm2")
    local fsm = valid(t) and body:call("getComponent(System.Type)", t)
    assert(valid(fsm), "motion unavailable")
    local node = fsm:call("getCurrentNodeName", 0)
    local d = s.dash
    if d and d.node ~= node then
        local summary, target_hits = hit_summary(d)
        last_attack = ("%d | %.1f m | Renewals: %d | Target hits: %s"):format(
            trial_nodes[d.node], math.sqrt(d.distance2), d.renewals, tostring(target_hits or "?"))
        report(("Trial end: %.1f m displacement, %d calls, %d player requests (%d warp, %d attack), %d renewals; %s")
            :format(math.sqrt(d.distance2), d.calls, d.seen, d.warp_seen, d.observed, d.renewals, summary))
        s.dash, d = nil, nil
    end
    if not trial_nodes[node] then return end
    local hit = updater:call("get_HitController")
    local collider = valid(hit) and hit:call("get_RequestSetCollider")
    assert(valid(collider), "attack collider unavailable")
    local pos = assert(ctx:call("get_Position"), "position unavailable")
    local now = trial_clock:call(application)
    if not d then
        local warp = assert(updater:get_field("_WarpMoveAttackCollisionID"), "warp ID unavailable")
        s.dash = {node = node, hit = hit:get_address(), collider = collider:get_address(),
            warp = warp & 0xffffffff, x = pos.x, z = pos.z, distance2 = 0,
            pending = {}, calls = 0, seen = 0, warp_seen = 0, observed = 0, renewals = 0,
            tick = now, start = now, samples = 0, arrival_samples = 0, events = {},
            damage_labels = {}, incomplete = not callbacks_ready}
        local ok, target = pcall(target_sample, s.dash, updater)
        report(("Trial started: %s warp=%d target=%s"):format(node, s.dash.warp, ok and target or "?"))
        return
    end
    assert(not d.error, d.error)
    assert(hit:get_address() == d.hit and collider:get_address() == d.collider, "collider changed")
    assert(now >= d.tick, "invalid clock")
    d.distance2 = (pos.x - d.x)^2 + (pos.z - d.z)^2
    local native = false
    for _, request in ipairs(d.pending) do
        local address = attack_data(collider, request)
        if address then
            d.observed = d.observed + 1
            if d.request and (d.request.address ~= address or d.request.id ~= request.id
                or d.request.group ~= request.group) then
                error("multiple attack sets; trial stopped")
            end
            -- Bound from the preceding tick, never from our own renewal.
            request.address, request.until_time = address, d.tick + 0.200
            d.request, native = request, true
        end
    end
    d.pending, d.tick = {}, now
    local r = d.request
    if not r then return end
    pcall(sample_trial, d, updater, pos, hit, collider, native, now)
    if native or now >= r.until_time or not (d.distance2 > 10.2^2) then return end
    if attack_data(collider, r) ~= r.address then error("attack data changed") end
    local check = "isRegisteredRequestSet(System.UInt32, System.UInt32)"
    if collider:call(check, r.group, r.id) ~= false then return end
    if s.reach and trial_nodes[node] == 500 then
        local ok, err = pcall(extend_spheres, collider, r, d)
        if not ok then
            restore_radius()
            s.reach = false
            report("Reach off: " .. tostring(err))
        end
    end
    d.replaying = true
    hit:call("registerRequestSet(System.UInt32, System.UInt32)", r.group, r.id)
    d.replaying = false
    d.renewals = d.renewals + 1
    if d.renewals == 1 then
        local registered = collider:call(check, r.group, r.id)
        report(("Trial +200 ms: requested %d:%d at %.1f m displacement, registered=%s")
            :format(r.group, r.id, math.sqrt(d.distance2), tostring(registered)))
    end
end

re.on_application_entry("EndPhysics", function()
    if not radius_edit then return end
    local ok, samples = pcall(physics_samples, radius_edit)
    restore_radius(ok and samples or nil)
end)
-- END DEBUG

re.on_application_entry("UpdateBehavior", function()
    -- BEGIN DEBUG
    restore_radius() -- Fallback if the previous frame skipped EndPhysics.
    -- END DEBUG
    if not enabled then return end
    local ok, body, object, ctx, updater = pcall(wesker_body)
    if not ok or not body or (session and session.body ~= body) then
        if session then
            stop_session()
            if debug_build then enabled = false end
        end
        return
    end
    if session then
        -- BEGIN DEBUG
        if session.trial then
            local ready, err = pcall(update_trial, session, object, ctx, updater)
            if not ready then
                restore_radius()
                session.trial, session.dash, session.reach = false, nil, false
                report("Trial off: " .. tostring(err))
            end
        end
        -- END DEBUG
        return
    end
    if not installed then
        local ready, err = pcall(install)
        if not ready then return disable("Off: " .. tostring(err)) end
    end
    session = {body = body}
    -- BEGIN DEBUG
    session.count, session.entries, session.exits = 0, {}, {}
    report(("Active: kicks %d m, notice %d m"):format(distance, distance + 3))
    -- END DEBUG
end)

re.on_script_reset(function() disable() end)

re.on_draw_ui(function()
    local title = debug_build and "Lore Accurate Wesker - Debug" or "Lore Accurate Wesker"
    if not imgui.tree_node(title) then return end
    local status = session and "Active" or (enabled and "Waiting for Wesker" or "Disabled")
    imgui.text_colored(("v%s  |  %s"):format(version, status), session and 0xFFAAFFAA or 0xFFCCCCCC)
    if fault then imgui.text(fault) end
    imgui.separator()
    local changed, value = imgui.checkbox("Enable for Wesker", enabled)
    if changed then
        if value then enabled, fault = true, nil else disable() end
    end
    local moved, metres = imgui.slider_int("Max melee distance", distance, 10, 100, "%d m")
    if moved and valid_distance(metres) then distance = metres end
    if not debug_build then
        imgui.text("Long-distance melee can miss.")
        if imgui.button("Reset to defaults") then
            enabled, distance, fault, changed = true, 100, nil, true
        end
        if changed or moved then save_settings() end
        if config_warning then imgui.text(config_warning) end
    end
    -- BEGIN DEBUG
    imgui.text("Range overrides: " .. (session and session.count or 0))
    if session then
        imgui.separator()
        imgui.text_colored("Experimental | resets on player change", 0xFF80CCFF)
        local toggle, trial = imgui.checkbox("Extend attack window (+200 ms)", session.trial or false)
        if toggle then
            restore_radius()
            session.trial, session.dash, session.reach = trial, nil, false
            report(trial and "Trial armed: +200 ms" or "Trial off")
        end
        if session.trial then
            local change, reach = imgui.checkbox("Expand attack spheres (500 only)", session.reach or false)
            imgui.text("Spheres 4 and 5: +15 cm | Sphere 6: +30 cm")
            if change then
                restore_radius()
                session.reach = reach
                report(reach and "Reach armed: spheres 4/5 +15 cm, 6 +30 cm" or "Reach off")
            end
        end
    end
    imgui.separator()
    imgui.text("Last traced attack  |  [WNE] log")
    imgui.text(last_attack or "Enable the attack window to trace a melee.")
    -- END DEBUG
    imgui.tree_pop()
end)
