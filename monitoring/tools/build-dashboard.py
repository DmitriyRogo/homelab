# Builds monitoring/config/grafana/dashboards/homelab.json. Edit this, then run:
#   python3 monitoring/tools/build-dashboard.py monitoring/config/grafana/dashboards/homelab.json
import json, sys
DS={"type":"prometheus","uid":"prometheus"}
_id=[0]
def nid(): _id[0]+=1; return _id[0]
GREEN,RED,ORANGE,BLUE,GRAY="semi-dark-green","semi-dark-red","semi-dark-orange","#5794F2","text"

def q(expr,legend="",instant=True,fmt=None):
    t={"datasource":DS,"expr":expr,"legendFormat":legend,"instant":instant,"range":not instant}
    if fmt: t["format"]=fmt
    return t
def T(*ts):
    for i,t in enumerate(ts): t["refId"]=chr(65+i)
    return list(ts)
def gp(x,y,w,h): return {"x":x,"y":y,"w":w,"h":h}
def th(*steps):
    s=[{"color":steps[0],"value":None}]
    for i in range(1,len(steps),2): s.append({"color":steps[i+1],"value":steps[i]})
    return {"mode":"absolute","steps":s}
def vmap(d): return [{"type":"value","options":{k:{"text":v[0],"color":v[1],"index":i} for i,(k,v) in enumerate(d.items())}}]
UP=vmap({"1":("Up",GREEN),"0":("Down",RED)})
OK=vmap({"1":("OK",GREEN),"0":("Failed",RED)})
RUN=vmap({"1":("Running",GREEN),"0":("Stopped",RED)})
SHORT='label_replace({m}, "name", "$1", "instance", "https?://([^./]+)\\\\..*")'
PIHOLE='label_replace(label_replace({m}, "name", "Primary  ·  .53", "instance", "192.168.30.53.*"), "name", "Backup  ·  .54", "instance", "192.168.30.54.*")'
GUEST='{m} * on(id) group_left(name) pve_guest_info'

def row(title,y): return {"type":"row","title":title,"id":nid(),"collapsed":False,"gridPos":gp(0,y,24,1),"panels":[]}
def stat(title,pos,targets,mappings=None,unit=None,thresh=None,desc="",textMode="value_and_name",colorMode="background_solid",
         title_size=None,value_size=None,graph=False,decimals=None,min_w=None):
    d={"mappings":mappings or [],"thresholds":thresh or th(GREEN),"color":{"mode":"thresholds"}}
    if unit: d["unit"]=unit
    if decimals is not None: d["decimals"]=decimals
    o={"reduceOptions":{"calcs":["lastNotNull"],"fields":"","values":False},"colorMode":colorMode,"graphMode":"area" if graph else "none",
       "textMode":textMode,"orientation":"auto","justifyMode":"center","wideLayout":True,"showPercentChange":False,"text":{}}
    if title_size: o["text"]["titleSize"]=title_size
    if value_size: o["text"]["valueSize"]=value_size
    if min_w: o["minVizWidth"]=min_w; o["minVizHeight"]=0
    return {"type":"stat","title":title,"description":desc,"id":nid(),"datasource":DS,"gridPos":pos,"targets":targets,
            "fieldConfig":{"defaults":d,"overrides":[]},"options":o}
def summary(title,pos,expr,ok_text,unit_suffix,desc=""):
    # 0 = healthy (shows ok_text in green); anything else shows "<n> <suffix>" in red
    return stat(title,pos,T(q(f"({expr}) or vector(0)")),
                mappings=[{"type":"value","options":{"0":{"text":ok_text,"color":GREEN}}}],
                unit=f"suffix: {unit_suffix}",thresh=th(RED),desc=desc,textMode="value",value_size=22,decimals=0)
def timeseries(title,pos,targets,unit,maxv=None,desc="",legend="list"):
    d={"unit":unit,"color":{"mode":"palette-classic"},"custom":{"lineWidth":2,"fillOpacity":12,"gradientMode":"opacity",
       "showPoints":"never","lineInterpolation":"smooth","spanNulls":True,"axisBorderShow":False,"axisSoftMin":0}}
    if maxv is not None: d["max"]=maxv; d["min"]=0
    return {"type":"timeseries","title":title,"description":desc,"id":nid(),"datasource":DS,"gridPos":pos,"targets":targets,
            "fieldConfig":{"defaults":d,"overrides":[]},
            "options":{"legend":{"displayMode":legend,"placement":"bottom","showLegend":True},"tooltip":{"mode":"multi","sort":"desc"}}}
def bars(title,pos,targets,unit="percentunit",maxv=1,thresh=None,desc=""):
    d={"unit":unit,"min":0,"thresholds":thresh or th(GREEN,0.75,ORANGE,0.9,RED),"color":{"mode":"thresholds"}}
    if maxv is not None: d["max"]=maxv
    return {"type":"bargauge","title":title,"description":desc,"id":nid(),"datasource":DS,"gridPos":pos,"targets":targets,
            "fieldConfig":{"defaults":d,"overrides":[]},
            "options":{"reduceOptions":{"calcs":["lastNotNull"],"fields":"","values":False},"orientation":"horizontal",
                       "displayMode":"basic","showUnfilled":True,"valueMode":"color","namePlacement":"top","sizing":"manual",
                       "minVizHeight":6,"maxVizHeight":8,"text":{"titleSize":12,"valueSize":12}}}

def gtable(title,pos,key,keyname,cols,unit="percentunit",maxv=1,thresh=None,desc=""):
    # cols: list of (expr, column title). One row per value of label `key`, one gauge column per expr.
    targets=T(*[q(e,fmt="table") for e,_ in cols])
    rename={key:keyname}; include=[key]
    for i,(_,name) in enumerate(cols):
        v="Value" if len(cols)==1 else f"Value #{chr(65+i)}"
        rename[v]=name; include.append(v)
    g={"type":"gauge","mode":"basic","valueDisplayMode":"color"}
    d={"unit":unit,"min":0,"thresholds":thresh or th(GREEN,0.75,ORANGE,0.9,RED),"color":{"mode":"thresholds"},
       "custom":{"align":"left","cellOptions":g}}
    if maxv is not None: d["max"]=maxv
    return {"type":"table","title":title,"description":desc,"id":nid(),"datasource":DS,"gridPos":pos,"targets":targets,
            "transformations":[{"id":"merge","options":{}},
                {"id":"filterFieldsByName","options":{"include":{"names":include}}},
                {"id":"organize","options":{"renameByName":rename,"indexByName":{k:i for i,k in enumerate(include)}}}],
            "fieldConfig":{"defaults":d,"overrides":[{"matcher":{"id":"byName","options":keyname},
                "properties":[{"id":"custom.cellOptions","value":{"type":"auto"}},{"id":"custom.width","value":110}]}]},
            "options":{"showHeader":True,"cellHeight":"sm","footer":{"show":False},"sortBy":[{"displayName":keyname,"desc":False}]}}

def timeline(title,pos,targets,mappings,desc="",thresh=None):
    return {"type":"state-timeline","title":title,"description":desc,"id":nid(),"datasource":DS,"gridPos":pos,"targets":targets,
            "fieldConfig":{"defaults":{"mappings":mappings,"color":{"mode":"thresholds"},"thresholds":thresh or th(RED,1,GREEN),
                                       "custom":{"fillOpacity":80,"lineWidth":0}},"overrides":[]},
            "options":{"showValue":"never","rowHeight":0.75,"mergeValues":True,"alignValue":"left",
                       "legend":{"showLegend":False},"tooltip":{"mode":"single"}}}

P=[]; y=0
# ---- Summary ----
P.append(summary("Web services",gp(0,y,4,4),'count(probe_success{job="services"} == 0)',"All up","down","Sites under *.dmitriyr.com that don't answer through the proxy."))
P.append(summary("DNS",gp(4,y,4,4),'count(probe_success{job="dns"} == 0)',"Both Pi-holes up","down"))
P.append(summary("Proxmox guests",gp(8,y,4,4),'count((pve_up{id=~"qemu/.*|lxc/.*"} == 0) * on(id) group_left() (pve_onboot_status == 1))',"All running","stopped","VMs and containers set to start on boot that are not running."))
P.append(summary("Last updates",gp(12,y,4,4),'count(homelab_update_last_run_success == 0)',"All OK","failed"))
P.append(summary("Update schedule",gp(16,y,4,4),'count(time() - homelab_update_last_run_timestamp_seconds > 8*86400)',"On schedule","overdue","Hosts whose last update run is more than 8 days old."))
P.append(summary("Claude agents",gp(20,y,4,4),'(count(up{job="agents"} == 0) or vector(0)) + (count(claude_agent_process_up{job="agents"} == 0) or vector(0))',"All ready","down","Agent VMs that are unreachable, or where Claude Code's Remote Control is not running."))
y+=4
# ---- Services ----
P.append(row("Web services",y)); y+=1
P.append(stat("Status",gp(0,y,24,4),T(q(SHORT.format(m='probe_success{job="services"}'),"{{name}}")),UP,
              desc="HTTPS check of each *.dmitriyr.com site through Nginx Proxy Manager. A login page counts as up.",
              title_size=15,value_size=13,min_w=110))
y+=4
P.append(timeline("History",gp(0,y,16,10),T(q(SHORT.format(m='probe_success{job="services"}'),"{{name}}",instant=False)),UP))
P.append(gtable("Response time",gp(16,y,8,10),"name","Site",[(SHORT.format(m='probe_duration_seconds{job="services"}'),"Seconds")],
              unit="s",maxv=None,thresh=th(GREEN,0.5,ORANGE,2,RED)))
y+=10
# ---- DNS ----
P.append(row("DNS (Pi-holes)",y)); y+=1
P.append(stat("Answering",gp(0,y,5,7),T(q(PIHOLE.format(m='probe_success{job="dns"}'),"{{name}}")),UP,title_size=15,value_size=15,min_w=110,
              desc="Both Pi-holes are asked for example.com every 30 seconds."))
P.append(timeseries("Answer time",gp(5,y,9,7),T(q(PIHOLE.format(m='probe_duration_seconds{job="dns"}'),"{{name}}",instant=False)),"s"))
P.append(gtable("Pi-hole hosts",gp(14,y,10,7),"host","Host",[
    ('1 - avg by (host) (rate(node_cpu_seconds_total{mode="idle",host=~"pihole.*"}[5m]))',"CPU"),
    ('1 - node_memory_MemAvailable_bytes{host=~"pihole.*"} / node_memory_MemTotal_bytes{host=~"pihole.*"}',"Memory"),
    ('1 - node_filesystem_avail_bytes{host=~"pihole.*",mountpoint="/"} / node_filesystem_size_bytes{host=~"pihole.*",mountpoint="/"}',"Disk")]))
y+=7
# ---- Claude agents ----
P.append(row("Claude agents",y)); y+=1
AGENT_STATE='(up{job="agents"} + on(host) group_left() max by (host) (claude_agent_process_up{job="agents"})) or up{job="agents"}'
STATE=vmap({"2":("Claude ready",GREEN),"1":("Claude stopped",ORANGE),"0":("VM offline",RED)})
P.append(stat("Status",gp(0,y,24,4),T(q(AGENT_STATE,"{{host}}")),STATE,title_size=15,value_size=14,min_w=140,
              desc="Claude ready = the VM answers and Claude Code's Remote Control is running. Claude stopped = the VM is up but the service isn't (not signed in yet, or crashing). VM offline = no answer from the VM."))
y+=4
def bymax(e): return f'max by (host) ({e})'
VMNAME='label_replace(pve_up{{id=~"qemu/.*"}} * on(id) group_left(name) pve_guest_info{{name=~"claude-.*"}}, "host", "$1", "name", "(.*)")'
det={"type":"table","title":"Details","id":nid(),"datasource":DS,"gridPos":gp(0,y,24,6),
     "targets":T(q(bymax(VMNAME.format()),fmt="table"),q(bymax('up{job="agents"}'),fmt="table"),
                 q(bymax('claude_agent_process_up{job="agents"}'),fmt="table"),q(bymax('claude_agent_signed_in{job="agents"}'),fmt="table"),
                 q('max by (host, version) (claude_agent_info{job="agents"})',fmt="table"),
                 q(bymax('increase(claude_agent_restarts_total{job="agents"}[24h])'),fmt="table"),
                 q(bymax('time() - claude_agent_started_timestamp_seconds{job="agents"}'),fmt="table"),
                 q(bymax('1 - avg by (host) (rate(node_cpu_seconds_total{job="agents",mode="idle"}[5m]))'),fmt="table"),
                 q(bymax('1 - node_memory_MemAvailable_bytes{job="agents"} / node_memory_MemTotal_bytes{job="agents"}'),fmt="table")),
     "transformations":[{"id":"merge","options":{}},
        {"id":"organize","options":{"excludeByName":{"Time":True,"Value #E":True},
          "indexByName":{"host":0,"Value #A":1,"Value #B":2,"Value #C":3,"Value #D":4,"version":5,"Value #F":6,"Value #G":7,"Value #H":8,"Value #I":9},
          "renameByName":{"host":"Agent","Value #A":"VM (Proxmox)","Value #B":"Reachable","Value #C":"Claude Code","Value #D":"Signed in",
                          "version":"Version","Value #F":"Restarts (24h)","Value #G":"Claude up for","Value #H":"CPU","Value #I":"Memory"}}}],
     "fieldConfig":{"defaults":{"custom":{"align":"left","cellOptions":{"type":"auto"}}},"overrides":[
        {"matcher":{"id":"byName","options":"VM (Proxmox)"},"properties":[{"id":"mappings","value":RUN},{"id":"custom.cellOptions","value":{"type":"color-text"}}]},
        {"matcher":{"id":"byName","options":"Reachable"},"properties":[{"id":"mappings","value":vmap({"1":("Yes",GREEN),"0":("No",RED)})},{"id":"custom.cellOptions","value":{"type":"color-text"}}]},
        {"matcher":{"id":"byName","options":"Claude Code"},"properties":[{"id":"mappings","value":RUN},{"id":"custom.cellOptions","value":{"type":"color-text"}}]},
        {"matcher":{"id":"byName","options":"Signed in"},"properties":[{"id":"mappings","value":vmap({"1":("Yes",GREEN),"0":("No",ORANGE)})},{"id":"custom.cellOptions","value":{"type":"color-text"}}]},
        {"matcher":{"id":"byName","options":"Restarts (24h)"},"properties":[{"id":"decimals","value":0},{"id":"thresholds","value":th(GRAY,3,ORANGE,10,RED)},{"id":"custom.cellOptions","value":{"type":"color-text"}}]},
        {"matcher":{"id":"byName","options":"Claude up for"},"properties":[{"id":"unit","value":"dtdurations"},{"id":"decimals","value":0}]},
        {"matcher":{"id":"byRegexp","options":"CPU|Memory"},"properties":[{"id":"unit","value":"percentunit"},{"id":"min","value":0},{"id":"max","value":1},
            {"id":"thresholds","value":th(GREEN,0.75,ORANGE,0.9,RED)},{"id":"custom.cellOptions","value":{"type":"gauge","mode":"basic","valueDisplayMode":"color"}}]}]},
     "options":{"showHeader":True,"cellHeight":"md","footer":{"show":False},"sortBy":[{"displayName":"Agent","desc":False}]}}
P.append(det)
y+=6
P.append(timeline("History",gp(0,y,24,5),T(q(f"max by (host) ({AGENT_STATE})","{{host}}",instant=False)),STATE,thresh=th(RED,1,ORANGE,2,GREEN)))
y+=5
# ---- Updates ----
P.append(row("Updates (Ansible / Semaphore)",y)); y+=1
tbl={"type":"table","title":"Last run per host","id":nid(),"datasource":DS,"gridPos":gp(0,y,16,7),
     "targets":T(q('homelab_update_last_run_success',fmt="table"),q('time() - homelab_update_last_run_timestamp_seconds',fmt="table")),
     "transformations":[{"id":"merge","options":{}},
        {"id":"organize","options":{"excludeByName":{"Time":True,"__name__":True,"job":True,"instance":True},
          "indexByName":{"host":0,"task":1,"Value #A":2,"Value #B":3},
          "renameByName":{"host":"Host","task":"Job","Value #A":"Result","Value #B":"Last run"}}}],
     "fieldConfig":{"defaults":{"custom":{"align":"left","cellOptions":{"type":"auto"}}},"overrides":[
        {"matcher":{"id":"byName","options":"Result"},"properties":[{"id":"mappings","value":OK},
            {"id":"custom.cellOptions","value":{"type":"color-background","mode":"basic"}},{"id":"custom.width","value":120}]},
        {"matcher":{"id":"byName","options":"Last run"},"properties":[{"id":"unit","value":"dtdurations"},{"id":"decimals","value":0},
            {"id":"thresholds","value":th(GRAY,8*86400,ORANGE,15*86400,RED)},{"id":"custom.cellOptions","value":{"type":"color-text"}}]}]},
     "options":{"showHeader":True,"cellHeight":"md","footer":{"show":False},"sortBy":[{"displayName":"Host","desc":False}]}}
P.append(tbl)
P.append(stat("Semaphore runs, last 30 days",gp(16,y,8,7),T(
    q('sum(increase(semaphore_tasks_total{status="success"}[30d])) or vector(0)','Succeeded'),
    q('sum(increase(semaphore_tasks_total{status="error"}[30d])) or vector(0)','Failed'),
    q('max(semaphore_tasks_running) or vector(0)','Running now')),
    thresh=th(BLUE),colorMode="value",title_size=13,value_size=28,decimals=0,
    desc="Counted from when Prometheus was first deployed."))
y+=7
# ---- Proxmox ----
P.append(row("Proxmox",y)); y+=1
P.append(stat("VMs and containers",gp(0,y,12,5),T(q(GUEST.format(m='pve_up{id=~"qemu/.*|lxc/.*"}'),"{{name}}")),RUN,title_size=14,value_size=13,min_w=120))
P.append(stat("Proxmox load",gp(12,y,4,5),T(q('pve_cpu_usage_ratio{id=~"node/.*"}','CPU'),q('pve_memory_usage_bytes{id=~"node/.*"} / pve_memory_size_bytes{id=~"node/.*"}','Memory')),
              unit="percentunit",thresh=th(GREEN,0.75,ORANGE,0.9,RED),colorMode="value",title_size=12,value_size=22,decimals=0))
P.append(gtable("Storage used",gp(16,y,8,5),"storage","Storage",[('pve_disk_usage_bytes{id=~"storage/.*"} / pve_disk_size_bytes{id=~"storage/.*"} * on(id) group_left(storage) pve_storage_info',"Used")]))
y+=5
P.append(timeseries("Guest CPU",gp(0,y,12,8),T(q(GUEST.format(m='pve_cpu_usage_ratio{id=~"qemu/.*|lxc/.*"}'),"{{name}}",instant=False)),"percentunit"))
P.append(timeseries("Guest memory",gp(12,y,12,8),T(q(GUEST.format(m='pve_memory_usage_bytes{id=~"qemu/.*|lxc/.*"}'),"{{name}}",instant=False)),"bytes"))
y+=8
# ---- Hosts ----
P.append(row("Hosts",y)); y+=1
P.append(timeseries("CPU",gp(0,y,8,8),T(q('1 - avg by (host) (rate(node_cpu_seconds_total{mode="idle"}[5m]))','{{host}}',instant=False)),"percentunit",1))
P.append(timeseries("Memory used",gp(8,y,8,8),T(q('1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes','{{host}}',instant=False)),"percentunit",1))
P.append(gtable("Disk used",gp(16,y,8,5),"host","Host",[('1 - node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"}',"Root disk")]))
P.append(stat("Uptime",gp(16,y+5,8,3),T(q('time() - node_boot_time_seconds','{{host}}'),q('pve_uptime_seconds{id=~"node/.*"}','proxmox')),
              unit="dtdurations",thresh=th(GRAY),colorMode="none",title_size=12,value_size=14,decimals=0))

dash={"title":"Homelab","uid":"homelab","tags":["homelab"],"timezone":"browser","schemaVersion":39,"version":2,"editable":False,
      "graphTooltip":1,"refresh":"1m","time":{"from":"now-24h","to":"now"},"panels":P,"annotations":{"list":[]},"templating":{"list":[]},
      "fiscalYearStartMonth":0,"liveNow":False,"weekStart":""}
json.dump(dash,open(sys.argv[1],'w'),indent=2)
print(len(P),"panels")
