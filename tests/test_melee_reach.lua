-- Offline REFramework boundary: the installed game's geometry and callbacks
-- must be substituted, but all samples and renewals come from the mod.
local tick,ui,reset,toggle,trial,now,x,node,finish
local boost,registered,fail_register,at_register=false,false,false,nil
local hooks,stack,logs={}, {}, {}
local function typename(n) return {get_full_name=function()return n end} end
local function method(name,ret,...)
    local params={}
    for _,v in ipairs({...}) do params[#params+1]=typename(v) end
    return {name=name,is_static=function()return false end,get_param_types=function()return params end,
        get_return_type=function()return typename(ret) end}
end
local methods={
    getRangeXZ=method('range','System.Single','chainsaw.CharacterKindID','chainsaw.CharacterFatalRange.Type','System.Boolean'),
    ['registerRequestSet(System.UInt32, System.UInt32)']=method('request','System.Void','System.UInt32','System.UInt32'),
    onHitAttack=method('hit','System.Void','chainsaw.HitController.DamageInfo'),
    onHitAttackCheck=method('check','System.Boolean','chainsaw.HitController.DamageInfo'),
    get_UpTimeSecond={call=function()return now end},
}
local function obj(id,name,call)
    return {get_address=function()return id end,get_type_definition=function()return typename(name)end,call=call}
end
local function v(x,y,z)return {x=x,y=y,z=z} end
local next_shape=100
local function sphere(x,y,z,r,enabled,continuous)
    next_shape=next_shape+1
    local c=obj(next_shape,continuous and 'via.physics.ContinuousSphereShape' or 'via.physics.SphereShape')
    function c:call(k)
        if k=='get_Enabled' then return enabled~=false end
    if k=='get_TransformedShape' then return self end
        if k=='get_Shape' then return self.source or self end
        if k=='get_Center' then return v(x,y,z) end
        if k=='get_Radius' then return r end
        if k=='get_Sphere' then return {pos=v(x,y,z),r=r} end
        error(k)
    end
    return c
end
local function capsule(a,b,r,continuous)
    next_shape=next_shape+1
    return obj(next_shape,continuous and 'via.physics.ContinuousCapsuleShape' or 'via.physics.CapsuleShape',function(self,k)
        if k=='get_Enabled' then return true end
        if k=='get_TransformedShape' then return self end
        if k=='get_Capsule' then return {p0=a,p1=b,r=r} end
        error(k)
    end)
end
local atk,def,blocked,scans,renewals={}, {},false,0,0
local set_count,reads=2,0
local generic,extra,direct,extra_broken=false,nil,nil,false
local damage=obj(13,'chainsaw.collision.EnemyDamageUserData')
local attack=obj(14,'chainsaw.collision.AttackUserData',function(_,k)
    if k=='get_IsGrapple' or k=='get_IsAttackSign' then return false end
    error(k)
end)
local wrapper=obj(15,'via.physics.RequestSetColliderUserData',function(_,k)
    if k=='get_ParentUserData' then return damage end
    error(k)
end)
local sensor=obj(16,'chainsaw.collision.TouchUserData')
local function tagged(id,data,x)
    local c=sphere(x,0,0,0.25)
    c.get_address=function()return id end
    local old=c.call
    function c:call(k)
        if k=='get_UserData' then return data end
        return old(self,k)
    end
    return c
end
local ordinary=obj(41,'via.physics.Colliders',function(self,k,i)
    if extra_broken then error('unloaded colliders') end
    if k=='get_NumColliders' then return #extra end
    if k=='getCollider(System.UInt32)' then return extra[i+1] end
    error(k)
end)
local rcol=obj(20,'via.physics.RequestSetCollider',function(_,k,i,j)
    if blocked then error('unloaded') end
    if k=='get_NumRequestSets' then scans=scans+1;return set_count end
    if k=='getRequestSetUserDataFromIndex(System.UInt32)' then
        if generic then return i==1 and generic or attack end
        return i==0 and attack or damage
    end
    if k=='getNumCollidablesFromIndex(System.UInt32)' then return i==1 and #def or 1 end
    if k=='getCollidableFromIndex(System.UInt32, System.UInt32)' then
        reads=reads+1
        if i==0 then return sphere(0,0,0,99) end
        return def[j+1]
    end
    error(k)
end)
local function enemy(id)
    return obj(id,'enemy',function(self,k,t)
        if k=='get_BodyGameObject' or k=='get_HitPoint' then return self end
        if k=='get_Position' then return v(2,0,0) end
        if k=='get_CurrentHitPoint' then return 312 end
        if k=='getComponent(System.Type)' and t.name=='via.physics.RequestSetCollider' then return rcol end
        if k=='getComponent(System.Type)' and t.name=='chainsaw.HitController' then return self end
        if k=='get_Colliders' then return extra and not direct and ordinary or nil end
        if k=='getComponent(System.Type)' and t.name=='via.physics.Colliders' then return direct and ordinary or nil end
        error(k)
    end)
end
local selected=enemy(31)
local player,wrong
player=obj(21,'player',function(self,k,t,id,i)
    if k=='getPlayerContextRef' or k=='get_BodyGameObject' or k=='get_HitController' or
        k=='get_RequestSetCollider' or k=='get__Ch6i5Z0HeadUpdater' then return self end
    if k=='getComponent(System.Type)' then if not wrong then return self end;return nil end
    if k=='get_Position' then return v(x,0,0) end
    if k=='get_FatalTargetEnemyContext' then return selected end
    if k=='get_EnemyContextList' then return nil end
    if k=='getCurrentNodeName' then return node end
    if k=='get_AttackEnable' then return true end
    if k:match('^getRequestSetUserData') and id==7 then return attack end
    if k:match('^getNumCollidables') then return #atk end
    if k:match('^getCollidable') then return atk[i+1] end
    if k:match('^isRegistered') then return registered end
    if k:match('^registerRequestSet') then
        if at_register then at_register() end
        if fail_register then error('registration failed') end
        assert(t==0 and id==7);renewals=renewals+1;hooks.request[1]({21,0,7});return
    end
    error(k)
end)
function player:get_field(k) assert(k=='_WarpMoveAttackCollisionID');return 100 end
local function field(n,i)
    return {get_name=function()return n end,get_data=function()return i end,is_static=function()return true end}
end
sdk={get_managed_singleton=function()return player end,typeof=function(n)return {name=n}end,
    is_managed_object=function(o)return type(o)=='table'end,get_native_singleton=function()return {}end,
    to_managed_object=function(x)return x end,to_int64=function(x)return x end,to_float=function(x)return x end,float_to_ptr=function(x)return x end,
    find_type_definition=function()return {
        get_fields=function()return {field('FatalKick',4),field('FatalRoundKick',5),field('FatalNotice',17)} end,
        get_method=function(_,k)return methods[k] end}end,
    hook=function(m,a,b) assert(not hooks[m.name]);hooks[m.name]={a,b} end}
thread={get_hook_storage=function()return stack[#stack]end}
log={info=function(l)logs[#logs+1]=l end}
re={on_draw_ui=function(cb)ui=cb end,on_script_reset=function(cb)reset=cb end,
    on_application_entry=function(name,cb)
        if name=='EndPhysics' then finish=cb else assert(name=='UpdateBehavior');tick=cb end
    end}
local summary
imgui={tree_node=function()return true end,tree_pop=function()end,
    text=function(s) if s:find('Target hits:') then summary=s end end,
    separator=function()end,text_colored=function()end,
    slider_int=function(_,current)return false,current end,
    checkbox=function(label,current)
        local val=toggle
        if label:find('200') then val=trial end
        if label:find('Expand attack spheres') then val=boost end
        return val~=current,val
    end}
local function range(id,out,n)
    stack[#stack+1]={};hooks.range[1]({0,0,200000,id,out})
    local r=hooks.range[2](n);stack[#stack]=nil;return r
end
local move='Fatal.FatalAttack.ch0_902_FATAL_KICK.ch0000_ShiftH_500_Attack'
local function step(ms,pos,action)now,x,node=ms/1000,pos,action or move;tick() end
dofile(arg[1] or 'src/lore_accurate_wesker_v1.0.lua')
toggle,trial=true,false;ui();step(0,0,'Idle');assert(not hooks.request)
assert(range(4,0,10)==100 and range(17,1,13.2)==103.2 and range(5,1,10.2)==100.2)
assert(range(9,0,4)==4 and range(4,0,0)==0 and range(4,0,110)==110)
trial=true;ui();step(5,0,'Idle')
local function request()hooks.request[1]({21,0,7})end
local function readgap(ms,want)
    local start=#logs;step(ms,35)
    local text=table.concat(logs,' ',start+1)
    assert(text:find('gap='..want,1,true),'expected gap='..want..': '..text)
    return text
end
atk={sphere(0,0,0,1,true,true)}
def={sphere(0,0,0,3,false),sphere(0,1.5,0,0.25)}
step(10,0);request();step(20,25)
assert(renewals==0)
readgap(35,'0.250')
assert(renewals==1)
atk={capsule(v(-2,0,0),v(2,0,0),0.2,true)}
def={capsule(v(0,-2,0.1),v(0,2,0.1),0.3)}
local crossing=readgap(50,'-0.400')
assert(crossing:find('pair=1/1:0',1,true) and crossing:find('-2.0,0.0,0.0/2.0,0.0,0.0',1,true),'lost pair or capsule endpoint')
def={capsule(v(-1,1,0),v(3,1,0),0.3)}
readgap(65,'0.500')
def={capsule(v(2.5,0,0),v(3,0,0),0.3)}
readgap(80,'0.000')
def={sphere(0,0,1,0.2)}
readgap(95,'0.600')
atk={sphere(0,0,0,1,false)}
readgap(110,'?')
atk={sphere(0,0,0,1)}
def={sphere(0,0,0,1,false)}
readgap(125,'?')
def={obj(78,'bad'),sphere(0,0,1,0.2)}
assert(readgap(140,'-0.200'):find('partial',1,true))
blocked=true;readgap(155,'?');blocked=false
selected=enemy(32);readgap(170,'?')
assert(renewals==10,'diagnostics interrupted renewals')
step(211,35);assert(renewals==10,'deadline moved')
step(220,0,'Idle');step(225,0);request();step(230,4);step(250,6)
assert(renewals==10,'short renewal')
step(270,0,'Idle');step(275,0);request();step(280,30)
trial=false;ui();step(290,35);assert(renewals==10)
trial=true;ui();step(300,0,'Idle');step(310,0)
local far=sphere(10,0,0,1)
atk={far,far,far,far,far,sphere(0,0,0,0.3)}
def={sphere(0,0,0,1,false),capsule(v(0,2,0),v(0,2,0),0.2)}
request();step(320,20)
assert(readgap(330,'1.500'):find('pair=6/1:1',1,true),'sixth attack lost')
reads=0;set_count=90
for j=3,80 do def[j]=sphere(-10,0,0,1) end
assert(readgap(340,'1.500'):find('partial',1,true) and reads==64,'scan limit')
set_count=2;def={sphere(0/0,0,0,1),sphere(0,0,2,0.2)}
assert(readgap(350,'1.500'):find('partial',1,true),'invalid geometry reported as complete')
step(355,0,'Idle')
set_count=29;generic=obj(44,'via.physics.RequestSetColliderUserData',function()return nil end)
def={tagged(55,sensor,0)}
extra={tagged(50,sensor,0),tagged(51,damage,0.8)}
atk={sphere(0,0,0,0.5)}
step(356,0);request();step(357,22)
local probe=readgap(358,'0.050')
assert(probe:find('pair=1/C1',1,true),'missing ordinary collider')
direct=true;extra[2]=tagged(51,wrapper,0.5)
readgap(359,'-0.250')
local info=obj(59,'chainsaw.HitController.DamageInfo',function(_,k)
    if k=='get_AttackUserData' then return attack end
    if k=='get_DamageGameObject' then return selected end
    if k=='get_DamageCollidable' then return extra[2] end
    if k=='get_DamageUserData' then return damage end
    error(k)
end)
stack[1]={};hooks.hit[1]({0,21,info});assert(hooks.hit[2](42)==42);stack[1]=nil
step(360,0,'Idle')
assert(logs[#logs]:find('targetHits=1',1,true) and logs[#logs]:find('contact=C1',1,true),'failed to correlate target hit')
ui();assert(summary and summary:find('Target hits: 1',1,true),'last attack summary missing target hit')
step(361,0);request();step(362,24)
extra=nil;def={tagged(56,damage,1)}
readgap(363,'0.250')
generic=wrapper;def={sphere(1,0,0,0.1)}
readgap(364,'0.400')
extra={tagged(51,damage,0.5)};extra_broken=true
assert(readgap(365,'0.400'):find('partial',1,true),'broken second source')
generic=sensor;extra_broken=false;extra={tagged(50,sensor,0)}
readgap(366,'?')
local before=scans
step(367,0,'Idle')
ui();assert(summary:find('Target hits: 0',1,true),'zero target hits should be visible')
local other=move:gsub('500','700')
step(368,0,other);request();step(370,25,other);step(380,26,other)
assert(scans==before+1,'700 needs one native calibration sample')
step(390,0,'Idle')

-- A value-type sphere is copied on read; only the real script's setter
-- can change the radius observed by registration and the physics callback.
local function writable(id,r)
    local s=obj(id,'via.physics.ContinuousSphereShape')
    s.x,s.r,s.writes=3,r,0
    function s:call(k,value)
        if k=='get_Enabled' then return true end
        if k=='get_Shape' then return self.source or self end
        if k=='get_TransformedShape' then return self end
        if k=='get_Sphere' then
            return {pos=v(self.x,1,2),r=self.r,set_field=function(a,f,b)a[f]=b end}
        end
        if k=='set_Sphere' then
            if self.busy then self.busy=false;error('temporary setter error') end
            self.r,self.x,self.writes=value.r,value.pos.x,self.writes+1
            if self.fail then self.fail=false;error('write failed after mutation') end
            return
        end
        error(k)
    end
    return s
end
for i=1,6 do atk[i]=writable(500+i,1);atk[i].source=writable(600+i,1) end
local fourth,src4=atk[4],atk[4].source
local fifth,src=atk[5],atk[5].source
local sixth,src6=atk[6],atk[6].source
local observed4,observed,observed6
at_register=function() observed4,observed,observed6=src4.r,src.r,src6.r end
local function restored()
    return src4.r==1 and src.r==1 and src6.r==1 and fourth.r==1 and fifth.r==1 and sixth.r==1
end
local function begin(t,action,dist,baseline)
    step(t,0,'Idle');step(t+1,0,action);request();step(t+10,dist or 32,action)
    assert(src.r==(baseline or 1) and fifth.r==1 and src6.r==1 and sixth.r==1,'native request changed')
    assert(src4.r==1 and fourth.r==1,'sphere 4 changed during native request')
    observed4,observed,observed6=nil,nil,nil;step(t+20,dist or 35,action)
end
begin(400);assert(observed==1 and src.writes==0,'default enabled')
boost=true;ui()
begin(450,other);assert(observed==1 and src.writes==0,'700 modified')
begin(500,move,10.2);assert(not observed and src.writes==0,'short move modified')
registered=true;begin(550);registered=false
assert(not observed and src.writes==0,'already registered')
assert(src6.writes==0 and sixth.writes==0,'sphere 6 changed outside long 500 renewal')
assert(src4.writes==0 and fourth.writes==0,'sphere 4 changed outside long 500 renewal')
generic,extra,set_count=false,nil,2
def={sphere(9.5,1,2,0.25),sphere(15,1,2,0.25)}
begin(600)
assert(observed==1.15 and src.r==1.15,'expected 1.15 m at renewal')
assert(observed4==1.15 and observed6==1.30,('expected spheres 4 and 6 at 1.15 and 1.30 m, got %.2f and %.2f'):format(observed4,observed6))
-- Simulate pose propagation. Restoration must preserve new centers.
fourth.x,fourth.r,src4.x=8.181,src4.r,6
fifth.x,fifth.r,src.x=8,src.r,4
-- 1.519 m center spacing reproduces the v0.11 gap of 0.119 m with a 0.25 m target.
sixth.x,sixth.r,src6.x=13.481,src6.r,5
local start,prior=#logs,scans
finish()
assert(restored() and src4.x==6 and fourth.x==8.181,'sphere 4 restoration')
assert(src.r==1 and fifth.r==1 and src.x==4 and fifth.x==8,'end physics restoration')
assert(src6.r==1 and sixth.r==1 and src6.x==5 and sixth.x==13.481,'sphere 6 restoration')
local live=table.concat(logs,'\n',start+1)
assert(scans==prior+1,'expected one shared live enemy scan')
assert(live:find('sphere=4 worldR=1.150 restored=1.000 gap=-0.081 enemy=1:0',1,true),live)
assert(live:find('sphere=5 worldR=1.150 restored=1.000 gap=0.100 enemy=1:0',1,true),live)
assert(live:find('sphere=6 worldR=1.300 restored=1.000 gap=-0.031 enemy=1:1',1,true),live)
step(640,35);assert(src.r==1.15);step(660,35);assert(src.r==1.15,'stacked radius')
local count=renewals
step(802,35);assert(restored() and renewals==count,'expiry leak')
begin(850);assert(src.r==1.15);step(880,0,'Idle');assert(restored(),'cancel leak')
begin(900);boost=false;ui();assert(restored(),'toggle leak')
boost=true;ui();begin(950);src.r=1.25;finish();assert(src.r==1.25 and src6.r==1,'external edit or sibling leak')
src.r=1
boost=true;ui();begin(1000);trial=false;ui();assert(restored(),'window toggle leak')
trial=true;ui();boost=true;ui()
begin(1050);assert(src.r==1.15);wrong=true;step(1080,35)
assert(restored() and range(4,0,10)==10,'player loss leak')
local function arm(t)
    wrong=false;toggle=true;ui();step(t,0,'Idle');trial=true;ui();boost=true;ui()
end
arm(1090);begin(1100);assert(src.r==1.15);reset();assert(restored(),'reset leak')
arm(1140);fail_register=true;begin(1150);fail_register=false
assert(observed4==1.15 and observed==1.15 and observed6==1.30 and restored(),'registration error leak')
arm(1190);src.fail=true;begin(1200)
assert(restored() and observed4==1 and observed==1,'failed write leaked or stopped renewal')
arm(1240);src.r=0.8;begin(1250,move,35,0.8);assert(src.r==0.8 and observed==0.8,'unexpected radius changed')
src.r=1
arm(1290);atk[4].source=src;begin(1300);assert(observed==1,'shared shape modified')
atk[4].source=src4
arm(1340);begin(1350);assert(src.r==1.15);src.busy=true;finish()
assert(src.r==1 and src6.r==1,'transient restore error leaked radius')
arm(1390);src6.fail=true;begin(1400)
assert(observed4==1 and observed==1 and observed6==1 and restored(),'partial edit leak')
arm(1440);sixth.source=src;local writes=src.writes;begin(1450)
assert(observed==1 and src.writes==writes,'shared sources not caught before write')
sixth.source=src6
arm(1490);begin(1500);selected=enemy(80);start=#logs;finish()
local unknown=table.concat(logs,'\n',start+1)
assert(unknown:find('gap=?',1,true) and not unknown:find('enemy=1:',1,true),'substituted a new target')
assert(src.r==1 and src6.r==1,'lost target interrupted cleanup')
arm(1540);begin(1550);blocked=true;start=#logs;finish();blocked=false
assert(table.concat(logs,'\n',start+1):find('gap=?',1,true) and src.r==1 and src6.r==1,'scan failure interrupted cleanup')
arm(1590);begin(1600);src6.r=1.15;fourth.r=1.15;fifth.r=1.15;sixth.r=1.30;finish()
assert(src6.r==1.15 and src4.r==1 and fourth.r==1 and src.r==1 and fifth.r==1 and sixth.r==1,'wrong ownership check')
src6.r=1
arm(1640);begin(1650)
for i=1,21 do
    if i>1 then step(1670+5*(i-1),35) end
    assert(src4.r==1.15 and src.r==1.15 and src6.r==1.30,'radius trial stopped early')
    fourth.r,fifth.r,sixth.r=src4.r,src.r,src6.r
    prior=scans;finish()
    assert(scans-prior==(i<=20 and 1 or 0),'EndPhysics scan limit')
    assert(restored(),'scan limit stopped cleanup')
end
arm(1790);src4.fail=true;begin(1800)
assert(observed4==1 and observed==1 and observed6==1 and restored(),'sphere 4 failed write leak')
for i=1,3 do
    assert(atk[i].writes==0 and atk[i].source.writes==0,'wrong index')
end
reset()
print('Passed: spheres 4/5/6 at 1.15/1.15/1.30 m, three live gaps, target identity, physics cleanup, timing, cancellation, errors and conflicting writes')
print('Passed: 3D gaps, enabled/damage filters, partial reads, target change, renewal bounds, short move, toggle, player loss, range, body and request colliders, parents, sensors, contact ID, 700 calibration')
