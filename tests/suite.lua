-- strict simulated Factorio API: reading an unknown key raises, like LuaObjects do
local T={pass=0,fail={}}
local function check(n,c,x) if c then T.pass=T.pass+1 else T.fail[#T.fail+1]=n.." "..tostring(x or "") end end
local function strict(t) return setmetatable(t,{__index=function(_,k) error("unknown key "..tostring(k),2) end}) end
log=function(s) assert(type(s)=="string") end
defines={events=setmetatable({},{__index=function(_,k) return k end})}
helpers=strict{is_valid_sprite_path=function(p) return not p:find("missing") end,multilingual_to_lower=function(s) return s:lower() end}
local exports=0
local function rec(ty,l,prev,o) o=o or {}
 local r={valid=true,is_preview=prev or false,type=ty,label=l or false,blueprint_description=o.desc or "",preview_icons=o.icons or false,contents=o.contents or {}}
 r.get_blueprint_entity_count=function() assert(not prev,"preview read"); return o.n or 1 end
 r.get_blueprint_entities=function() assert(not prev); return {} end
 r.export_record=function() assert(not prev,"preview export"); exports=exports+1; return o.export or l or "x" end
 return strict(r) end
local BP=function(l,p,o) return rec("blueprint",l,p,o) end
local BK=function(l,c,p,o) o=o or {}; o.contents=c; return rec("blueprint-book",l,p,o) end
local ELEM_KEYS={type=1,name=1,direction=1,caption=1,style=1,tags=1,sprite=1,tooltip=1,ignored_by_interaction=1,text=1}
local adds=0
local function utf8ok(s) local i=1 while i<=#s do local b=s:byte(i); local n=b<128 and 0 or (b>=194 and b<224) and 1 or (b>=224 and b<240) and 2 or (b>=240 and b<245) and 3 or nil
  if not n then return false end for j=1,n do local c=s:byte(i+j); if not c or c<128 or c>191 then return false end end i=i+n+1 end return true end
local function el(spec,parent)
 local e={valid=true,style={},kids={},parent=parent}
 for k,v in pairs(spec) do assert(ELEM_KEYS[k],"bad add key "..k); if k~="style" then e[k]=v end end
 if type(e.caption)=="string" then assert(utf8ok(e.caption),"INVALID UTF8 caption") end
 e.add=function(s) adds=adds+1; if s.name then assert(not e[s.name],"duplicate name "..s.name) end
   local c=el(s,e); e.kids[#e.kids+1]=c; if s.name then e[s.name]=c end return c end
 e.clear=function() for _,c in ipairs(e.kids) do c.valid=false; if c.name then e[c.name]=nil end end e.kids={} end
 e.destroy=function() e.valid=false; if parent and e.name then parent[e.name]=nil end end
 e.focus=function() e.focused=true end
 return e end
local players
local function player(i,lib) local p={valid=true,index=i,name="p"..i,blueprints=lib,gui={screen=el{},top=el{}},msgs={},pasted={}}
 p.print=function(m) p.msgs[#p.msgs+1]=type(m)=="table" and m[1] or m end
 p.set_shortcut_toggled=function(_,v) p.toggled=v end
 p.clear_cursor=function() end p.add_to_clipboard=function(s) p.pasted[#p.pasted+1]=s.data end p.activate_paste=function() end
 return p end
local ev
local function world(libs,shared,keep)
 for k in pairs(package.loaded) do if k:find("^scripts") then package.loaded[k]=nil end end
 storage=keep or {}; players={}; for i,l in ipairs(libs) do players[i]=player(i,l) end
 local live=0
 game=strict{tick=100,players=players,blueprints=shared or {},get_player=function(i) return players[i] end,
  create_inventory=function() live=live+1; local s={valid=true,valid_for_read=false}
   s.import_stack=function(d) if d=="CORRUPT" then error("bad") end s.data=d; s.valid_for_read=true; s.label=d; s.preview_icons=false return 0 end
   return {valid=true,[1]=s,destroy=function() live=live-1 end} end}
 T.live=function() return live end
 ev=require("scripts.events"); if keep then ev.on_configuration_changed() else ev.on_init() end
end
local function ticks(n) for _=1,n do ev.on_tick() end end
local E=function(i,x) x=x or {}; x.player_index=i or 1; return x end
local function frame(i) return players[i or 1].gui.screen.rbf_frame end
local function open(i) ev.on_toggle_hotkey(E(i)) end
local function typ(s,i) local q=frame(i).rbf_toolbar.rbf_query; q.text=s; ev.on_gui_text_changed(E(i,{element=q})) end
local function rows(i) local r={} for _,k in ipairs(frame(i).rbf_results.kids) do if k.tags then r[#r+1]=k end end return r end
local function click(e,i) ev.on_gui_click(E(i,{element=e})) end
local function named(n,i) local function f(e) for _,k in ipairs(e.kids) do if k.name==n then return k end local r=f(k) if r then return r end end end return f(frame(i)) end
local function matches(i) return tonumber(frame(i).rbf_status.caption[3]) end
local function idx(i) return storage.players[i or 1].index end
local function case(n,f) local ok,e=xpcall(f,debug.traceback) if not ok then T.fail[#T.fail+1]=n.." CRASH "..e else T.pass=T.pass+1 end end

case("control.lua wires",function() world{{}}; local reg={}; script={on_init=function(f) assert(f) end,on_configuration_changed=function(f) assert(f) end,on_event=function(k,f) assert(k and f,k) reg[k]=f end}
 package.loaded.control=nil; require("control"); check("hotkey",reg["rbf-toggle"]) end)
case("empty library",function() world{{}}; open(); ticks(3); typ("abc"); check("none",#rows()==0); check("entries0",idx().entry_count==0) end)
case("nil library",function() world{nil}; players[1]=player(1,nil); open(); ticks(3) end)
case("deep nesting",function() local b=BP("deepest",true) for d=1,30 do b=BK("L"..d,{[d]=b},d%2==0) end world{{[7]=b}}; open(); ticks(40); check("31",idx().entry_count==31,idx().entry_count); typ("deepest"); check("found",matches()==1) end)
case("unnamed & hebrew",function() world{{BP(nil,false,{desc=("שלום עולם "):rep(20)}),BP("תחנת רכבת",true),BP("",true),BP("多语言 蓝图",false)}}; open(); ticks(5)
 check("all4",idx().entry_count==4); typ("רכבת"); check("he",matches()==1); typ("שלום"); check("fallback",matches()==1,matches()); check("rows",#rows()==1); typ("蓝图"); check("zh",matches()==1); typ("unnamed"); check("unnamed",matches()==1,matches()) end)
case("pattern chars",function() world{{BP("100% [red] (a+b).*^$",false)}}; open(); ticks(3); for _,q in ipairs{"100%","[red]","(a+","+b).*","^$"} do typ(q); check("q "..q,matches()==1,matches()) end end)
case("short query",function() world{{BP("ab")}}; open(); ticks(3); typ("a"); check("0",#rows()==0); typ("   "); typ("ab"); check("1",#rows()==1); typ("  AB  "); check("trim",#rows()==1) end)
case("paging",function() local l={} for i=1,1234 do l[i*3]=BP(("item %04d"):format(i),i%2==0) end world{l}; open(); ticks(20); check("n",idx().entry_count==1234); typ("item"); check("50",#rows()==50); local n=0 while named("rbf_show_more") do n=n+1; click(named("rbf_show_more")); assert(n<100) end check("all",#rows()==1234,#rows()); typ("item 00"); check("reset",#rows()==50); typ("item 12"); check("35+",#rows()==matches() or named("rbf_show_more")) end)
case("page boundary",function() for _,n in ipairs{49,50,51} do local l={} for i=1,n do l[i]=BP("xx"..i) end world{l}; open(); ticks(3); typ("xx"); check("b"..n,(named("rbf_show_more")~=nil)==(n>50)) end end)
case("browse",function() world{{BK("Outer",{[2]=BK("Inner",{[5]=BP("leaf",true)},true),[9]=BP("sib")},true)}}; open(); ticks(5); typ("outer"); local r; for _,x in ipairs(rows()) do if x.tags.path_key=="1" then r=x end end click(r); check("2kids",#rows()==2); check("back",named("rbf_back").visible); click(rows()[1]); check("inner",#rows()==1); click(named("rbf_back")); check("up",#rows()==2); click(named("rbf_back")); check("search",storage.players[1].ui.mode=="search") end)
case("paste",function() world({{BP("mine")}},{BP("shared")}); open(); ticks(3); typ("shared"); click(rows()[1]); check("shared",players[1].pasted[1]=="shared"); check("closed",not frame()); open(); ticks(3); typ("mine"); ev.on_gui_confirmed(E(1,{element=frame().rbf_toolbar.rbf_query})); check("enter",players[1].pasted[2]=="mine"); check("noleak",T.live()==0,T.live()) end)
case("same slot both libs",function() world({{BP("same")}},{BP("same")}); open(); ticks(3); typ("same"); check("2",matches()==2); check("keys",rows()[1].tags.path_key~=rows()[2].tags.path_key) end)
case("preview click",function() world{{BP("pv",true)}}; open(); ticks(3); typ("pv"); click(rows()[1]); local rec=players[1].blueprints[1]; check("opened",players[1].opened==rec); ticks(5); check("waits",#players[1].pasted==0)
 players[1].blueprints[1]=BP("pv",false); ticks(1); check("autopaste",#players[1].pasted==1); check("closed",players[1].opened==nil); ticks(5); check("once",#players[1].pasted==1); check("noleak",T.live()==0) end)
case("pending cancel",function() world{{BP("pv",true)}}; open(); ticks(3); typ("pv"); click(rows()[1]); ev.on_gui_closed(E(1,{})); players[1].blueprints[1]=BP("pv",false); ticks(3); check("cancelled",#players[1].pasted==0) end)
case("pending timeout",function() world{{BP("pv",true)}}; open(); ticks(3); typ("pv"); click(rows()[1]); game.tick=game.tick+601; ticks(2); check("msg",players[1].msgs[1]=="rbf.preview-unavailable" and #players[1].msgs==1) end)
case("pending deleted",function() world{{BP("pv",true)}}; open(); ticks(3); typ("pv"); click(rows()[1]); players[1].blueprints={}; ticks(2); check("msg",#players[1].msgs==1) end)
case("fallback keeps r and n",function() world{{BP(nil,false,{desc="turn on\nrunner"})}}; open(); ticks(3); check("name",idx().entries[1].name=="turn on runner",idx().entries[1].name) end)
case("shared label",function() world({{BP("aa")}},{BP("aa")}); open(); ticks(3); typ("aa"); local n=0 for _,x in ipairs(rows()) do if x.caption:find("[Shared]",1,true) then n=n+1 end end check("one",n==1) end)
case("preview click old engine",function() world{{BP("pv",true)}}; open(); ticks(3); typ("pv"); local r=rows()[1]; local p=players[1]; local o=p.opened; p.opened=nil; setmetatable(p,{__newindex=function(t,k,v) if k=="opened" then error("no") end rawset(t,k,v) end}); click(r); check("msg",p.msgs[#p.msgs]=="rbf.preview-unavailable") end)
case("becomes loaded",function() world{{BP("z",true)}}; open(); ticks(3); typ("zz"); typ("z"); players[1].blueprints[1]=BP("zed",false); open(); open(); ticks(3); typ("zed"); check("refreshed",matches()==1); click(rows()[1]); check("paste",#players[1].pasted==1) end)
case("deleted before click",function() world{{BP("gone")}}; open(); ticks(3); typ("gone"); players[1].blueprints={}; click(rows()[1]); check("msg",players[1].msgs[1]=="rbf.select-failed") end)
case("corrupt export",function() world{{BP("bad",false,{export="CORRUPT"})}}; open(); ticks(3); typ("bad"); click(rows()[1]); check("msg",players[1].msgs[1]=="rbf.select-failed"); check("noleak",T.live()==0) end)
case("utf8 truncation",function() for pad=0,6 do for _,ch in ipairs{"ש","蓝","😀"} do world{{BP(nil,false,{desc=("x"):rep(pad).."ab"..ch:rep(60)})}}; open(); ticks(3); typ("ab"); check("t",#rows()==1) end end end)
case("click missing record rebuilds",function() world{{BP("gone"),BP("stay")}}; open(); ticks(3); typ("gone"); players[1].blueprints[1]=nil; click(rows()[1]); ticks(3); check("rebuilt",idx().entry_count==1) end)
case("invalid & planners",function() world{{strict{valid=false},strict{valid=true,type="upgrade-planner",is_preview=false},BP("okay")}}; open(); ticks(3); check("1",idx().entry_count==1) end)
case("icons",function() world{{BP("i1",true,{icons={{signal={name="pipe"}}}}),BP("i2",false,{icons={{signal={type="virtual",name="A"}}}}),BP("i3",false,{icons={{signal={type="item",name="missing"}}}})}}; open(); ticks(5); check("a",idx().entry_map["1"].icon_sprite=="item/pipe"); check("b",idx().entry_map["2"].icon_sprite=="virtual-signal/A"); check("c",idx().entry_map["3"].icon_sprite==false) end)
case("layout",function() world{{BP("lay",false,{desc="line1\nline2"})}}; open(); ticks(3); typ("lay"); local b=named("rbf_layout_toggle"); click(b); local f=false for _,k in ipairs(frame().rbf_results.kids) do if k.type=="label" and k.caption=="line1\nline2" then f=true end end check("detailed",f); check("toggle icon",named("rbf_layout_toggle").sprite=="utility/collapse",named("rbf_layout_toggle").sprite); click(named("rbf_layout_toggle")); check("compact",not rows()[1].caption:find("line2")) end)
case("refresh button",function() world{{BP("a1")}}; open(); ticks(3); players[1].blueprints[2]=BP("a2"); click(named("rbf_refresh")); ticks(3); typ("a2"); check("new",matches()==1) end)
case("change while rebuilding",function() local l={} for i=1,900 do l[i]=BP("w"..i) end world{l}; open(); ticks(2); ev.on_blueprint_related_change(E()); ticks(30); typ("w1"); check("recovers while open",idx().entry_count==900,idx().entry_count) end)
case("change while open",function() world{{BP("one")}}; open(); ticks(3); players[1].blueprints[2]=BP("two"); ev.on_blueprint_related_change(E()); ticks(5); typ("two"); check("auto updated",matches()==1,matches()) end)
case("esc",function() world{{BP("q")}}; open(); ev.on_gui_closed(E(1,{element=frame()})); check("closed",not frame() and not storage.players[1].ui.open); check("tog",players[1].toggled==false); ticks(3); open(); check("again",frame()) end)
case("shortcut",function() world{{}}; ev.on_lua_shortcut(E(1,{prototype_name="other"})); check("no",not frame()); ev.on_lua_shortcut(E(1,{prototype_name="rbf-shortcut"})); check("yes",frame()) end)
case("multiplayer",function() world{{BP("alice")},{BP("bobby")}}; open(1); open(2); ticks(4); typ("alice",1); typ("alice",2); check("p1",matches(1)==1); check("isolated",matches(2)==0); players[3]=player(3,{BP("carol")}); ev.on_player_created(E(3)); open(3); ticks(3); typ("carol",3); check("p3",matches(3)==1); players[2]=nil; ticks(3) end)
case("upgrade from 0.1.3 state",function() local old={path={1},path_key="1",record_type="blueprint",name="old",icon_sprite=false,label_resolved=true}
 local keep={players={{index={entries={old},entry_map={["1"]=old},entry_count=1,dirty=false,last_rebuild_tick=5,rebuilding=false,rebuild_revision=3},ui={open=false,query="ol",mode="search",layout="compact"}}}}
 world({{BP("fresh")}},{},keep); open(); ticks(3); typ("fresh"); check("new",matches()==1); typ("old"); check("oldgone",matches()==0) end)
case("upgrade with window open",function() local keep={players={{index={},ui={open=true,query="",mode="search"}}}}; world({{BP("k1")}},{},keep); ticks(5); check("closed",not storage.players[1].ui.open); open(); ticks(3); typ("k1"); check("works",matches()==1) end)
case("ancient state",function() world({{BP("k1")}},{},{players={{fast_index={state="ready",entries={}},ui_state={open=false}}}}); open(); ticks(3); typ("k1"); check("ok",matches()==1) end)
case("fallback warmup (label unreadable)",function() local r=BP("warm"); r.label=nil; r.preview_icons=nil; rawset(r,"export_record",function() return "decoded" end); world{{r}}; open(); ticks(3); typ("unnamed"); ticks(5); typ("decoded"); check("decoded",matches()==1,matches()); check("noleak",T.live()==0) end)
case("fuzz",function() math.randomseed(42); for round=1,60 do local cnt=0
  local function gen(d) local t={} for s=1,math.random(0,8) do if math.random()<0.8 then local pv=math.random()<0.5; if d<4 and math.random()<0.35 then t[s*math.random(1,3)]=BK("bk"..math.random(99),gen(d+1),pv) else t[s*math.random(1,3)]=BP("bp"..math.random(99),pv) end end end return t end
  local function count(t) local n=0 for _,r in pairs(t) do n=n+1; if r.type=="blueprint-book" then n=n+count(r.contents) end end return n end
  local a,b=gen(0),gen(0); cnt=count(a)+count(b); world({a},b); open(); ticks(60)
  check("fuzz count "..round,idx().entry_count==cnt,idx().entry_count.."/"..cnt)
  for _=1,40 do local x=math.random(9)
   if not frame() then open() ticks(2) elseif x<=3 then typ(({"b","bp","bk1","","bp5"})[math.random(5)]) elseif x<=6 then local r=rows(); if #r>0 then click(r[math.random(#r)]) end elseif x==7 then local n=({"rbf_back","rbf_refresh","rbf_layout_toggle","rbf_close"})[math.random(4)]; click(named(n)) elseif x==8 then ticks(3) else ev.on_blueprint_related_change(E()) end end
  check("leak",T.live()==0) end end)
case("performance",function() local l={} for b=1,100 do local c={} for i=1,50 do c[i]=BP("perf "..b.."-"..i,true) end l[b]=BK("book"..b,c,true) end
 world{l}; local worst=0; local function t(f) local s=os.clock(); f(); return (os.clock()-s)*1000 end
 open(); for _=1,60 do worst=math.max(worst,t(function() ticks(1) end)) end
 typ("perf"); local idle=t(function() ticks(100) end)/100; local ty=t(function() typ("perf 9") end)
 T.perf=("5100 records: worst rebuild tick %.1f ms, idle open tick %.2f ms, keystroke %.1f ms"):format(worst,idle,ty); check("idle tick cheap",idle<0.5,idle) end)
return T
