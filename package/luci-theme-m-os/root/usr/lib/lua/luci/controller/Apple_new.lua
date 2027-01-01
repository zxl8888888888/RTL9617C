module("luci.controller.Apple_new", package.seeall)

function index()
    local media = require("luci.model.uci").cursor():get("luci", "main", "mediaurlbase")
    local home = media == "/luci-static/m-os" or media == "/luci-static/vantage"
    -- Landing page control (r27-v1.3): the dispatcher sends the bare root to
    -- the child with the lowest order. luci-app-vantage registers its own
    -- dashboard at admin/dashboard with order 1 (static menu.d, and menu.d
    -- JSON entries enter the tree BEFORE Lua controllers, so the dashboard
    -- also wins an order-1 tie). Use order 0 under the m-os theme so the
    -- Apple dashboard lands directly, and order 2 under Vantage so the
    -- Vantage dashboard becomes the homepage. The theme header guards cover
    -- stale tree caches in between.
    local order = media == "/luci-static/vantage" and 2 or 0
    local page = entry({"admin", "Apple"}, view("m-os/home-mos"), home and _("首页") or nil, order)
    page.dependent = false
    -- Keep the former /admin/myos address working (including the Vantage
    -- conditional style/script load in the Vantage header). Primary route is /admin/Apple.
    entry({"admin", "myos"}, alias("admin", "Apple"), nil, 99)
    entry({"admin", "Apple", "data"}, call("snapshot")).leaf = true
    entry({"admin", "Apple", "fast"}, call("fast_snapshot")).leaf = true
    entry({"admin", "Apple", "link_quality"}, call("link_quality")).leaf = true
    entry({"admin", "Apple", "ping_target"}, post("save_ping_target")).leaf = true
    entry({"admin", "Apple", "acceleration"}, call("acceleration")).leaf = true
    entry({"admin", "Apple", "notices"}, call("notices")).leaf = true
    entry({"admin", "Apple", "theme_update"}, call("theme_update")).leaf = true
    entry({"admin", "Apple", "theme_install"}, post("theme_install")).leaf = true
    entry({"admin", "Apple", "theme_install_status"}, call("theme_install_status")).leaf = true
    entry({"admin", "Apple", "weather"}, call("weather")).leaf = true
    entry({"admin", "Apple", "weather_search"}, call("weather_search")).leaf = true
    entry({"admin", "Apple", "weather_city"}, post("save_weather_city")).leaf = true
    -- Legacy /admin/myos API aliases: browsers may still run the cached
    -- pre-rename view JS (LuCI view JS is served without a version query),
    -- which fetches admin/myos/<endpoint>. Without these aliases the alias
    -- view above answers with the dashboard HTML and JSON parsing fails
    -- ("Unexpected token '<'"). Keep both spellings until enough time has
    -- passed for cached copies to be replaced.
    entry({"admin", "myos", "data"}, call("snapshot")).leaf = true
    entry({"admin", "myos", "fast"}, call("fast_snapshot")).leaf = true
    entry({"admin", "myos", "link_quality"}, call("link_quality")).leaf = true
    entry({"admin", "myos", "ping_target"}, post("save_ping_target")).leaf = true
    entry({"admin", "myos", "acceleration"}, call("acceleration")).leaf = true
    entry({"admin", "myos", "notices"}, call("notices")).leaf = true
    entry({"admin", "myos", "theme_update"}, call("theme_update")).leaf = true
    entry({"admin", "myos", "theme_install"}, post("theme_install")).leaf = true
    entry({"admin", "myos", "theme_install_status"}, call("theme_install_status")).leaf = true
    entry({"admin", "myos", "weather"}, call("weather")).leaf = true
    entry({"admin", "myos", "weather_search"}, call("weather_search")).leaf = true
    entry({"admin", "myos", "weather_city"}, post("save_weather_city")).leaf = true
end

local function device_profile(board)
    local identity = ((board.model or "") .. " " .. (board.board_name or "")):lower():gsub("[^%w]", "")
    if identity:find("n5000") then return "n5000"
    elseif identity:find("ultra") then return "c2000ultra"
    elseif identity:find("c2000max") then return "c2000max"
    elseif identity:find("hcmt7987snsd") then return "c2000ultra"
    elseif identity:find("hcmt7987") then return "c2000max"
    elseif identity:find("nbcpe") or identity:find("nb68") then return "nbcpe688"
    elseif identity:find("c8688") or identity:find("hcmt7981688") then return "c8688"
    elseif identity:find("c5800") or (board.board_name or ""):lower()=="hcmt7981-emmc" then return "c5800688" end
    return "generic"
end

-- RTL9617C Wi-Fi package set covers 8 models; only PT1500-H01/H10 have no Wi-Fi.
local function board_has_wifi(board)
    local identity = ((board.model or "") .. " " .. (board.board_name or "")):lower():gsub("[^%w]", "")
    return not (identity:find("pt1500h01", 1, true) or identity:find("pt1500h10", 1, true))
end

local function physical_ports(profile, devices)
    local known = {c5800688={"lan1","lan2","lan3","port5"},c8688={"port1","port2","port3","port5"},
        nbcpe688={"port3","port2","port1","port5"},c2000max={"eth1"},
        n5000={"eth0","eth1"},c2000ultra={"eth0","eth1"}}
    if known[profile] then return known[profile] end
    local names, fs = {}, require "nixio.fs"
    for name,d in pairs(devices) do
        if d.devtype=="dsa" or (d.devtype=="ethernet" and fs.access("/sys/class/net/"..name.."/phydev")) then
            names[#names+1]=name
        end
    end
    table.sort(names)
    return names
end

-- Presentation aliases only: do not rename netdevs or rewrite UCI network state.
local function port_label(profile, name)
    if profile == "nbcpe688" and name:match("^port[123]$") then
        return "lan" .. (4 - tonumber(name:sub(-1)))
    end
    if profile == "c8688" and name:match("^port[123]$") then
        return "lan" .. name:sub(-1)
    end
    if profile == "nbcpe688" and name == "port5" then return "2.5G PoE / ODU" end
    if profile == "c8688" and name == "port5" then return "WAN" end
    return name
end

function notices()
    local fs, bus = require "nixio.fs", require("ubus").connect()
    local result = {notices={}, ports={}, boot=fs.readfile("/proc/sys/kernel/random/boot_id")}
    local function call(object, method)
        if not bus then return nil end
        local ok,data=pcall(bus.call,bus,object,method,{})
        return ok and type(data)=="table" and data or nil
    end
    local perf=require "luci.model.Apple_liquid"
    local native=perf.cached("notices")
    if not native.ts or os.time()-native.ts<0 or os.time()-native.ts>=25 then
        native=call("luci.mwrt-notice","list") or {};native.ts=os.time();perf.save("notices",native)
    end
    -- Keep existing USB, bridge and system notices; physical links below use
    -- the same per-model mapping as the dashboard instead of C5800-only names.
    for _,n in ipairs(native and native.notices or {}) do
        if n.icon~="eth" and n.icon~="eth-off" then result.notices[#result.notices+1]=n end
    end
    local meta=perf.cached("portmeta")
    local names,profile={},meta.profile
    if profile and meta.boot==(result.boot or ""):gsub("%s+$","") then
        for _,p in ipairs(meta.ports or {}) do names[#names+1]=p.name end
    else
        local board,devices=call("system","board"),call("network.device","status")
        if board and devices then profile=device_profile(board);names=physical_ports(profile,devices)
        else result.error="网口状态暂不可用" end
    end
    for _,name in ipairs(names) do
        local base="/sys/class/net/"..name
        local carrier=tonumber(fs.readfile(base.."/carrier") or "")
        if carrier==0 or carrier==1 then result.ports[#result.ports+1]={name=name,label=port_label(profile,name),carrier=carrier,
            count=tonumber(fs.readfile(base.."/carrier_up_count") or ""),speed=tonumber(fs.readfile(base.."/speed") or "")} end
    end
    if bus then bus:close() end
    luci.http.prepare_content("application/json")
    luci.http.header("Cache-Control","no-store")
    luci.http.write_json(result)
end

local function output(value)
    luci.http.prepare_content("application/json")
    luci.http.header("Cache-Control","no-store")
    luci.http.write_json(value)
end

local weather_codes = {
    [0]="晴",[1]="晴间多云",[2]="多云",[3]="阴",[45]="雾",[48]="雾凇",
    [51]="毛毛雨",[53]="毛毛雨",[55]="毛毛雨",[56]="冻毛毛雨",[57]="冻毛毛雨",
    [61]="小雨",[63]="中雨",[65]="大雨",[66]="冻雨",[67]="冻雨",
    [71]="小雪",[73]="中雪",[75]="大雪",[77]="雪粒",
    [80]="阵雨",[81]="强阵雨",[82]="暴雨",[85]="阵雪",[86]="强阵雪",
    [95]="雷阵雨",[96]="雷暴伴冰雹",[99]="强雷暴伴冰雹"
}

local function weather_fetch_json(url)
    local sys, util, json = require "luci.sys", require "luci.util", require "luci.jsonc"
    local body = sys.exec("curl -fsSL --max-time 8 -A 'Mos-Weather' " ..
        util.shellquote(url) .. " 2>/dev/null") or ""
    if body == "" then return nil end
    local data = json.parse(body)
    if type(data) ~= "table" then return nil end
    return data
end

local function weather_read_cache()
    -- luci.model.Apple_liquid.cached() uses a root-owned 0700 directory,
    -- lstat-checks the file is a root-owned regular file, and reads it as JSON.
    local data = require("luci.model.Apple_liquid").cached("weather")
    if type(data) == "table" and type(data.updated) == "number" then return data end
    return nil
end

local function weather_settings()
    local cursor = require("luci.model.uci").cursor()
    local city = cursor:get("luci", "main", "weather_city") or ""
    local region = cursor:get("luci", "main", "weather_region") or ""
    local district = cursor:get("luci", "main", "weather_district") or ""
    local country = cursor:get("luci", "main", "weather_country") or ""
    local adcode = cursor:get("luci", "main", "weather_adcode") or ""
    local latitude = tonumber(cursor:get("luci", "main", "weather_lat"))
    local longitude = tonumber(cursor:get("luci", "main", "weather_lon"))
    -- v4.9 requires a complete province/city/district selection. Older
    -- city-level values (including legacy IP-located ones) are ignored and
    -- must be selected again manually from the district list.
    if city == "" or region == "" or district == "" or
       not latitude or not longitude or
       latitude < -90 or latitude > 90 or longitude < -180 or longitude > 180 then
        return nil
    end
    return {city=city, region=region, district=district, country=country,
            adcode=adcode, latitude=latitude, longitude=longitude}
end

local weather_admin_file = "/etc/Apple-weather/china_admin_divisions.json"
local weather_admin_suffixes = {
    "特别行政区", "自治区", "自治州", "自治县", "自治旗",
    "地区", "省", "市", "区", "县", "盟", "旗"
}

local function admin_strip_end(value)
    value = (value or ""):match("^%s*(.-)%s*$") or ""
    for _, suffix in ipairs(weather_admin_suffixes) do
        local length = #suffix
        if #value > length and value:sub(-length) == suffix then
            return value:sub(1, -length - 1)
        end
    end
    return value
end

local function admin_strip_any(value)
    value = (value or ""):gsub("%s+", "")
    for _, suffix in ipairs(weather_admin_suffixes) do
        value = value:gsub(suffix, "")
    end
    return value
end

local function admin_label(province, city, district)
    local seen, parts = {}, {}
    for _, value in ipairs({province, city, district}) do
        value = (value or ""):match("^%s*(.-)%s*$") or ""
        if value ~= "" and not seen[value] then
            seen[value] = true
            parts[#parts + 1] = value
        end
    end
    return table.concat(parts, " · ")
end

local function admin_match_score(q_end, q_all, province_key, city_key, district_key, haystack, haystack_all)
    local best
    if q_end ~= "" then
        if district_key == q_end then best = 1
        elseif city_key == q_end then best = 2
        elseif province_key == q_end then best = 3
        elseif haystack:find(q_end, 1, true) then best = 4
        end
    end
    if q_all and q_all ~= "" then
        local score
        if district_key == q_all then score = 1
        elseif city_key == q_all then score = 2
        elseif province_key == q_all then score = 3
        elseif haystack:find(q_all, 1, true) then score = 4
        elseif haystack_all:find(q_all, 1, true) then score = 5
        end
        if score and (not best or score < best) then best = score end
    end
    return best
end

local function weather_admin_data()
    local fs, json = require "nixio.fs", require "luci.jsonc"
    if not fs.access(weather_admin_file) then return nil end
    local body = fs.readfile(weather_admin_file)
    if not body then return nil end
    local data = json.parse(body)
    if type(data) ~= "table" then return nil end
    return data
end

function weather_search()
    local raw = (luci.http.formvalue("q") or ""):match("^%s*(.-)%s*$") or ""
    if raw == "" or #raw > 128 then
        return output({results={}, total=0})
    end
    local query = raw:gsub("%s+", "")
    local q_end = admin_strip_end(query)
    local q_all = admin_strip_any(query)
    if q_all == q_end or #q_all < 6 then q_all = nil end
    local data = weather_admin_data()
    if not data then
        return output({results={}, total=0, error="本地行政区数据缺失"})
    end
    local results = {}
    for _, item in ipairs(data) do
        if type(item) == "table" and item.level == "district" and item.name then
            local province = tostring(item.provinceName or "")
            local city = tostring(item.cityName or "")
            local district = tostring(item.name)
            local latitude, longitude = tonumber(item.lat), tonumber(item.lng)
            if province ~= "" and city ~= "" and district ~= "" and
               latitude and longitude and latitude >= -90 and latitude <= 90 and
               longitude >= -180 and longitude <= 180 then
                local province_key = admin_strip_end(province)
                local city_key = admin_strip_end(city)
                local district_key = admin_strip_end(district)
                local haystack = province_key .. city_key .. district_key
                local haystack_all = q_all and admin_strip_any(province .. city .. district) or ""
                local score = admin_match_score(q_end, q_all, province_key, city_key,
                    district_key, haystack, haystack_all)
                if score then
                    results[#results + 1] = {
                        score = score,
                        adcode = tostring(item.adcode or ""),
                        name = district,
                        province = province,
                        city = city,
                        district = district,
                        country = "中国",
                        label = admin_label(province, city, district),
                        latitude = latitude,
                        longitude = longitude
                    }
                end
            end
        end
    end
    table.sort(results, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        if a.adcode ~= b.adcode then return a.adcode < b.adcode end
        return a.label < b.label
    end)
    local total = #results
    local limit = 40
    if total > limit then
        for index = total, limit + 1, -1 do results[index] = nil end
    end
    output({results=results, total=total, limit=limit})
end

function save_weather_city()
    local province = (luci.http.formvalue("province") or ""):match("^%s*(.-)%s*$") or ""
    local city = (luci.http.formvalue("city") or ""):match("^%s*(.-)%s*$") or ""
    local district = (luci.http.formvalue("district") or ""):match("^%s*(.-)%s*$") or ""
    local country = (luci.http.formvalue("country") or ""):match("^%s*(.-)%s*$") or ""
    local adcode = (luci.http.formvalue("adcode") or ""):match("^%s*(.-)%s*$") or ""
    local latitude = tonumber(luci.http.formvalue("latitude"))
    local longitude = tonumber(luci.http.formvalue("longitude"))
    if province == "" or city == "" or district == "" or
       #province > 80 or #city > 80 or #district > 80 or #country > 80 or
       #adcode > 12 or (adcode ~= "" and not adcode:match("^%d+$")) or
       not latitude or not longitude or latitude < -90 or latitude > 90 or
       longitude < -180 or longitude > 180 then
        luci.http.status(400, "Invalid weather city")
        return output({error="请选择完整的省/市/区县"})
    end
    local cursor = require("luci.model.uci").cursor()
    cursor:set("luci", "main", "weather_city", city)
    cursor:set("luci", "main", "weather_region", province)
    cursor:set("luci", "main", "weather_district", district)
    cursor:set("luci", "main", "weather_country", country)
    cursor:set("luci", "main", "weather_adcode", adcode)
    cursor:set("luci", "main", "weather_lat", string.format("%.6f", latitude))
    cursor:set("luci", "main", "weather_lon", string.format("%.6f", longitude))
    if not cursor:commit("luci") then
        luci.http.status(500, "Weather city save failed")
        return output({error="保存城市失败"})
    end
    require("luci.model.Apple_liquid").save("weather", {})
    output({ok=true, city=city, region=province, province=province, district=district,
            country=country, adcode=adcode, latitude=latitude, longitude=longitude})
end

function weather()
    local perf = require "luci.model.Apple_liquid"
    local refresh = luci.http.formvalue("refresh") == "1"
    local geo = weather_settings()
    if not geo then
        perf.save("weather", {})
        return output({needs_city=true, error="请选择天气城市（精确到区县）"})
    end
    local old = weather_read_cache()
    local now = os.time()
    local same = old and type(old.latitude) == "number" and type(old.longitude) == "number" and
        math.abs(old.latitude - geo.latitude) < 0.0001 and math.abs(old.longitude - geo.longitude) < 0.0001
    if not refresh and same and now - old.updated < 1800 then
        return output(old)
    end
    local url = string.format("https://api.open-meteo.com/v1/forecast?latitude=%.6f&longitude=%.6f" ..
        "&current=temperature_2m,relative_humidity_2m,weather_code" ..
        "&daily=temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=1",
        geo.latitude, geo.longitude)
    local data = weather_fetch_json(url)
    if not data or not data.current then
        if same then
            old.error = "天气更新失败，稍后重试"
            old.stale = true
            return output(old)
        end
        return output({error="无法获取天气，5 分钟后重试"})
    end
    local cur, daily = data.current or {}, data.daily or {}
    local highs, lows = daily.temperature_2m_max or {}, daily.temperature_2m_min or {}
    local result = {
        city = geo.city,
        region = geo.region,
        province = geo.region,
        district = geo.district,
        adcode = geo.adcode,
        country = geo.country,
        latitude = geo.latitude,
        longitude = geo.longitude,
        temperature = tonumber(cur.temperature_2m),
        humidity = tonumber(cur.relative_humidity_2m),
        weather = weather_codes[tonumber(cur.weather_code)] or "未知",
        weather_code = tonumber(cur.weather_code),
        high = tonumber(highs[1]),
        low = tonumber(lows[1]),
        updated = now,
        source = "Open-Meteo"
    }
    perf.save("weather", result)
    output(result)
end

-- External theme update service still publishes under /myos/; keep that
-- endpoint unchanged so the online theme update check keeps working.
local theme_server = "https://mayebano.shop:8443/myos/"
local theme_name = "luci-theme-m-os"
local theme_job_dir = "/tmp/Apple-theme-update."

local function installed_theme()
    local sys = require "luci.sys"
    local installed = sys.exec("opkg status luci-theme-m-os 2>/dev/null") or ""
    if installed:match("\nStatus: [^\n]* installed\n") then
        return installed:match("\nVersion: (%S+)")
    end
end

local function theme_curl()
    local ca = "/usr/share/m-os/update-ca.pem"
    if not require("nixio.fs").access(ca) then ca = "/usr/share/Apple-update/ca.pem" end
    return "curl -sS --proto =https --tlsv1.2 --cacert " .. ca .. " --connect-timeout 5"
end

local function theme_update_info()
    local sys, json, util = require "luci.sys", require "luci.jsonc", require "luci.util"
    local current = installed_theme()
    if not current then return {error="无法读取已安装的主题版本"} end

    local response = sys.exec(theme_curl() .. " --max-time 12 --max-filesize 65536 -w '\\n%{http_code}' " ..
        theme_server .. "theme/latest.json 2>/dev/null && printf '\\nOK'") or ""
    local body, status = response:match("^(.*)\n(%d%d%d)\nOK$")
    if status == "404" then
        return {error="服务器尚未发布主题更新索引"}
    elseif status ~= "200" then
        return {error="无法读取服务器主题更新索引"}
    end

    local manifest = json.parse(body)
    local latest = type(manifest) == "table" and manifest.version
    if type(latest) ~= "string" or not latest:match("^%d[%w%.%+%~%:%-]*$") or manifest.package ~= theme_name then
        return {error="服务器主题更新索引无效"}
    end

    local url = theme_server .. "files/" .. theme_name .. "_" .. latest .. "_all.ipk"
    if manifest.url ~= url then return {error="服务器主题 IPK 地址无效"} end
    local newer = sys.call("opkg compare-versions " .. util.shellquote(latest) ..
        " '>>' " .. util.shellquote(current) .. " >/dev/null 2>&1") == 0
    return {current=current, latest=latest, available=newer, url=url, size=tonumber(manifest.size)}
end

function theme_update()
    output(theme_update_info())
end

function theme_install()
    local info = theme_update_info()
    if info.error or not info.available then
        return output({error=info.error or "当前主题无需更新"})
    end

    local sys, util = require "luci.sys", require "luci.util"
    local dir = (sys.exec("mktemp -d " .. theme_job_dir .. "XXXXXX") or ""):match("^(%S+)")
    local job = dir and dir:match("^/tmp/Apple%-theme%-update%.(%w+)$")
    if not job then return output({error="无法创建主题安装任务"}) end

    local quote = util.shellquote
    local ipk = quote(dir .. "/theme.ipk")
    local perf = require "luci.model.Apple_liquid"
    local lock = perf.path("theme-install-lock")
    if not lock then return output({error="无法创建安全的主题安装锁"}) end
    local flock = require("nixio.fs").access("/usr/bin/util-linux-flock") and "/usr/bin/util-linux-flock" or "flock"
    local command = theme_curl() .. " --fail --max-time 1800 --output " .. ipk .. " " .. quote(info.url) ..
        " && { touch " .. quote(dir .. "/installing") .. "; opkg install " .. ipk .. "; }"
    sys.call("(if " .. flock .. " -n 9; then " .. command .. "; result=$?; " ..
        "else printf '%s\\n' '已有主题安装任务'; result=1; fi; rm -f " .. ipk ..
        "; printf '%s\\n' \"$result\" > " .. quote(dir .. "/exit") ..
        ") 9>" .. quote(lock) .. " </dev/null >" .. quote(dir .. "/log") ..
        " 2>&1 & printf '%s\\n' \"$!\" > " .. quote(dir .. "/pid"))
    output({job=job, latest=info.latest, size=info.size})
end

function theme_install_status()
    local job = luci.http.formvalue("job") or ""
    local fs = require "nixio.fs"
    local dir = theme_job_dir .. job
    if not job:match("^%w%w%w%w%w%w$") or not fs.access(dir) then
        return output({done=true, error="主题安装任务不存在"})
    end

    local code = tonumber(fs.readfile(dir .. "/exit") or "")
    if not code then
        local pid = (fs.readfile(dir .. "/pid") or ""):match("^(%d+)")
        if not pid or not fs.access("/proc/" .. pid .. "/stat") then
            return output({done=true, error="主题安装任务已中断"})
        end
        return output({done=false, installing=fs.access(dir .. "/installing") or false,
            downloaded=fs.stat(dir .. "/theme.ipk", "size") or 0})
    end
    if code ~= 0 then
        local log = (fs.readfile(dir .. "/log") or ""):gsub("%s+$", "")
        return output({done=true, error="主题安装失败" .. (log ~= "" and ("：" .. log:sub(-480)) or "")})
    end
    output({done=true, version=installed_theme()})
end

local function merge_fast(full,fast)
    full.ts=fast.ts;full.sample=fast.sample;full.cpu=fast.cpu;full.boot=fast.boot
    full.system=full.system or {}
    for k,v in pairs(fast.system or {}) do full.system[k]=v end
    full.connections=fast.connections;full.connection_limit=fast.connection_limit;full.temperatures=fast.temperatures
    for _,key in ipairs({"ports","uplinks"}) do
        local byname={};for _,p in ipairs(fast[key] or {}) do byname[p.name]=p end
        for _,p in ipairs(full[key] or {}) do
            local sample=byname[p.name] or {}
            for k,v in pairs(sample) do p[k]=v end
            p.rx=sample.rx;p.tx=sample.tx
        end
    end
    return full
end
function fast_data(traffic_since, quality_since)
    local perf=require "luci.model.Apple_liquid"
    return require("luci.model.Apple_history").attach(perf.fast(perf.cached("portmeta")), traffic_since, quality_since)
end

function fast_snapshot()
    output(fast_data(luci.http.formvalue("traffic_since"), luci.http.formvalue("quality_since")))
end

local function link_sample_time()
    local seconds, micros = require("nixio").gettimeofday()
    return seconds + micros / 1000000
end

function save_ping_target()
    local perf = require "luci.model.Apple_liquid"
    local target = perf.parse_ping_target(luci.http.formvalue("target"))
    if target == nil then
        luci.http.status(400, "Invalid Ping target")
        return output({error="请输入域名、IPv4 或 IPv6 地址"})
    end
    local cursor = require("luci.model.uci").cursor()
    local settings = perf.ping_settings()
    if target ~= settings.custom then
        if not cursor:set("Apple_ping", "main", "target", target) or not cursor:commit("Apple_ping") then
            luci.http.status(500, "Ping target save failed")
            return output({error="保存 Ping 目标失败"})
        end
        settings = perf.ping_settings()
    end
    output(settings)
end

local function link_families(links, target_family)
    local exec = require("luci.sys").exec
    local families = {}
    for _, family in ipairs(target_family and {target_family} or {"-4", "-6"}) do
        local needed = false
        for _, link in ipairs(links) do
            if not families[link.name] then needed = true; break end
        end
        if not needed then break end
        local routes = exec("exec /sbin/ip " .. family .. " -o route show table all default 2>/dev/null") or ""
        for line in routes:gmatch("[^\n]+") do
            if line:match("^default ") then
                for device in line:gmatch("%sdev%s+(%S+)") do
                    if not families[device] then families[device] = family end
                end
            end
        end
    end
    return families
end

local function start_link_probe(nixio, device, family, target)
    local reader, writer = nixio.pipe()
    if not reader then return end
    local pid = nixio.fork()
    if pid == 0 then
        reader:close()
        if nixio.dup(writer, nixio.stdout) and nixio.dup(writer, nixio.stderr) then
            writer:close()
            nixio.setenv("LC_ALL", "C")
            nixio.exec("/usr/bin/timeout", "2", "/bin/ping", family, "-n", "-I", device,
                "-s", "16", "-c", "1", "-W", "1", "-w", "1", target)
        end
        os.exit(127)
    end
    writer:close()
    if pid then return reader, pid end
    reader:close()
end

local function parse_link_probe(body, target)
    local sent, received = body:match("(%d+) packets transmitted,%s*(%d+)[^\n]-received")
    sent, received = tonumber(sent), tonumber(received)
    local sample = {ts=link_sample_time(), target=target, sent=sent, received=received}
    if not sent or sent==0 then
        sample.error = "probe_failed"
        return sample
    end
    sample.loss = 100 * (sent - received) / sent

    sample.latency = tonumber(body:match("seq=%d+[^\n]-time=([%d.]+)"))
    return sample
end

local function valid_link_device(name)
    return type(name) == "string" and #name <= 15 and name:match("^[%w_.:-]+$")
end

local function collect_link_quality(perf, devices, target, target_family)
    local nixio = require "nixio"
    local samples, pending = {}, {}
    local function recent_sample(key)
        local cached = perf.cached(key)
        local age = cached.ts and link_sample_time() - cached.ts
        if cached.target == target and age and age >= 0 and age < 0.65 then return cached end
    end
    -- Single-device and batch requests take the same locks in the same order.
    table.sort(devices)
    for _, name in ipairs(devices) do
        local key = "link-quality-" .. name:gsub("[^%w]", function(c) return string.format("_%02x", c:byte()) end)
        local sample = recent_sample(key)
        if not sample then
            local path = perf.path(key .. "-lock")
            local lock = path and nixio.open(path, "w", "rw-------")
            if lock and not lock:lock("lock") then
                lock:close()
                sample = {ts=link_sample_time(), target=target, error="probe_failed"}
            else
                sample = recent_sample(key)
                if sample then
                    if lock then lock:close() end
                else
                    pending[#pending + 1] = {name=name, key=key, lock=lock}
                end
            end
        end
        samples[name] = sample
    end
    if #pending == 0 then return samples end

    local families = link_families(pending, target_family)
    for _, link in ipairs(pending) do
        local family = families[link.name]
        if family then link.reader, link.pid = start_link_probe(nixio, link.name, family, target) end
    end
    for _, link in ipairs(pending) do
        local sample
        if link.reader then
            local body = link.reader:readall(4096) or ""
            link.reader:close()
            nixio.waitpid(link.pid)
            sample = parse_link_probe(body, target)
        else
            sample = {ts=link_sample_time(), target=target,
                error=families[link.name] and "probe_failed" or "no_route"}
        end
        perf.save(link.key, sample)
        if link.lock then link.lock:close() end
        samples[link.name] = sample
    end
    return samples
end

function link_quality_data(device, meta)
    local perf = require "luci.model.Apple_liquid"
    local devices = {}
    for _, uplink in ipairs((meta or perf.cached("portmeta")).uplinks or {}) do
        if (not device or uplink.name == device) and valid_link_device(uplink.name) then
            devices[#devices + 1] = uplink.name
        end
    end
    local settings, family = perf.ping_settings()
    local samples = collect_link_quality(perf, devices, settings.target, family)
    if device then return samples[device] end
    return {samples=samples,ping=settings}
end

function link_quality()
    if luci.http.formvalue("batch") == "1" then return output(link_quality_data()) end
    local device = luci.http.formvalue("device")
    if not valid_link_device(device) then
        luci.http.status(400, "Invalid interface")
        return output({error="invalid_interface"})
    end
    local sample = link_quality_data(device)
    if not sample then
        luci.http.status(404, "Uplink unavailable")
        return output({error="no_uplink"})
    end
    output(sample)
end

local function read_acceleration()
    local p=require "luci.model.Apple_liquid"
    local old=p.cached("acceleration")
    if old.ts and os.time()-old.ts>=0 and os.time()-old.ts<30 then return old end
    local bus=require("ubus").connect()
    local result={ts=os.time(),ppe={}}
    local function read(method)
        if not bus then return {} end
        local ok,data=pcall(bus.call,bus,"luci.turboacc",method,{})
        return ok and type(data)=="table" and data or {}
    end
    local fp,fc,ppe=read("getFastPathStat"),read("getFullConeStat"),read("getMTKPPEStat")
    result.type=fp.type;result.fullcone=fc.type
    -- C8 ships the vendor HNAT status files and legacy TurboACC, without this RPC.
    local hook=p.read("/sys/kernel/debug/hnat/hook_toggle"):match("^%s*(.-)%s*$")
    if not result.type and hook~="" then
        result.type=hook=="enabled" and "MediaTek PPE / WHNAT" or "MediaTek PPE / WHNAT（未启用）"
    end
    if not ppe.PPE_NUM then
        for key,value in p.read("/sys/kernel/debug/hnat/hnat_stats"):gmatch("([%w_]+)=(%d+)") do ppe[key]=tonumber(value) end
    end
    for i=0,(tonumber(ppe.PPE_NUM) or 0)-1 do result.ppe[#result.ppe+1]={id=i,used=tonumber(ppe["BIND_PPE"..i]),total=tonumber(ppe["ALL_PPE"..i])} end
    if bus then bus:close() end
    p.save("acceleration",result);return result
end
function acceleration()
    output(read_acceleration())
end
function snapshot()
    local perf=require "luci.model.Apple_liquid"
    local history=require "luci.model.Apple_history"
    local traffic_since=luci.http.formvalue("traffic_since")
    local quality_since=luci.http.formvalue("quality_since")
    local previous=perf.cached("snapshot")
    local fast=perf.fast(previous)
    local explicit=luci.http.formvalue and luci.http.formvalue("fresh")=="1"
    local ttl=explicit and 2 or 25
    if previous.meta_ts and os.time()-previous.meta_ts>=0 and os.time()-previous.meta_ts<ttl and not fast.needs_full then
        local carrier = {}
        for _, port in ipairs(previous.ports or {}) do carrier[port.name] = port.carrier end
        local port_changed = false
        for _, port in ipairs(fast.ports or {}) do
            if carrier[port.name] ~= port.carrier then
                port_changed = true
                break
            end
        end
        if not port_changed then return output(history.attach(merge_fast(previous,fast),traffic_since,quality_since)) end
    end
    local fs, json, util = require "nixio.fs", require "luci.jsonc", require "luci.util"
    local uci = require("luci.model.uci").cursor()
    local bus = require("ubus").connect()
    local errors = {}
    local function rd(path)
        local s = perf.read(path)
        return s and s:gsub("%s+$", "") or ""
    end
    local function read_cpu_temp()
        local best, fallback
        for i=0,15 do
            local base = string.format("/sys/class/thermal/thermal_zone%d", i)
            local value = tonumber(rd(base .. "/temp"))
            if value and value > 0 then
                if not fallback or value > fallback then fallback = value end
                local kind = rd(base .. "/type"):lower()
                if kind:match("cpu") or kind:match("soc") or kind:match("airoha")
                    or kind:match("core") or kind:match("package") or kind:match("tsens") then
                    if not best or value > best then best = value end
                end
            end
        end
        return best or fallback
    end
    local function call(object, method, args)
        if not bus then errors[object] = "无法连接 ubus"; return {} end
        local ok, data = pcall(bus.call, bus, object, method, args or {})
        if not ok or type(data) ~= "table" then errors[object .. "." .. method] = "未获取"; return {} end
        return data
    end
    local function cached(path)
        local data = json.parse(rd(path))
        return type(data) == "table" and data or {}
    end
    local function append(list, value) list[#list + 1] = value end
    local stable=previous.stable_ts and os.time()-previous.stable_ts>=0 and os.time()-previous.stable_ts<300 and not fast.needs_full
    local board = stable and previous.board or call("system", "board")
    local profile = device_profile(board)
    local has_wifi = board_has_wifi(board)
    local info = fast.system
    local interfaces = call("network.interface", "dump").interface or {}
    local devices = call("network.device", "status")
    local result = {board=board, profile=profile, has_wifi=has_wifi, system=info,
        theme_version=rd("/usr/lib/opkg/info/luci-theme-m-os.control"):match("\nVersion: (%S+)"),
        ts=os.time(), sample=tonumber(rd("/proc/uptime"):match("^[%d.]+")), errors=errors,
        interfaces={}, ports={}, uplinks={}, wireless={}, clients={}, temperatures={},
        mounts=stable and previous.mounts or (call("luci", "getMountPoints").result or {}),
        stable_ts=stable and previous.stable_ts or os.time(),meta_ts=os.time(),boot=fast.boot,
        hardware=profile=="n5000" and {kind="双网口路由器",usb="USB 3.2"} or nil}
    local cpu = {}
    for n in (rd("/proc/stat"):match("^cpu%s+([^\n]+)") or ""):gmatch("%d+") do append(cpu, tonumber(n)) end
    local total = 0
    for i=1,math.min(#cpu,8) do total=total+cpu[i] end
    if #cpu>=4 then result.cpu={total=total,idle=cpu[4]+(cpu[5] or 0)} end
    result.connections=tonumber(rd("/proc/sys/net/netfilter/nf_conntrack_count"))
    result.connection_limit=tonumber(rd("/proc/sys/net/netfilter/nf_conntrack_max"))
    result.mac=devices["br-lan"] and devices["br-lan"].macaddr
    local bydev = {}
    local interface_devices=perf.interface_devices(interfaces,uci)
    local uplinks=perf.default_uplinks(interfaces,interface_devices)
    for _, net in ipairs(interfaces) do
        if net.interface ~= "loopback" then
            local ipv6=util.clone(net["ipv6-address"] or {},true)
            local prefixes=util.clone(net["ipv6-prefix"] or {},true)
            for _,prefix in ipairs(net["ipv6-prefix-assignment"] or {}) do
                append(prefixes,{address=prefix.address,mask=prefix.mask})
                if type(prefix["local-address"])=="table" then
                    append(ipv6,util.clone(prefix["local-address"],true))
                end
            end
            local device=interface_devices[net.interface]
            if device and device:sub(1,1)=="@" then device=interface_devices[device:sub(2)] end
            local item = {name=net.interface, device=device, up=net.up,
                proto=net.proto, uptime=net.uptime, ipv4=net["ipv4-address"] or {},
                ipv6=ipv6, prefixes=prefixes,
                dns=net["dns-server"] or {}, routes=net.route or {}, pending=net.pending}
            append(result.interfaces,item)
            if item.device then
                bydev[item.device]=bydev[item.device] or {}
                append(bydev[item.device],item)
            end
        end
    end
    local function devinfo(name, role)
        local d=devices[name] or {}
        local base="/sys/class/net/"..name
        local carrier=d.carrier
        if carrier==nil then
            local c=tonumber(rd(base.."/carrier"))
            if c~=nil then carrier=c==1 end
        end
        local link_speed=d.speed
        if not link_speed then
            local n=tonumber(rd(base.."/speed"))
            if n and n>0 then link_speed=tostring(n)..(rd(base.."/duplex")=="half" and "H" or "F") end
        end
        return {name=name,label=port_label(profile,name),role=role,carrier=carrier,up=d.up,speed=link_speed,
            -- jsonc treats shared tables as cycles; keep interface copies independent.
            mac=d.macaddr,mtu=d.mtu,networks=util.clone(bydev[name] or {},true),
            rx=tonumber(rd(base.."/statistics/rx_bytes")),tx=tonumber(rd(base.."/statistics/tx_bytes"))}
    end
    for name in pairs(uplinks) do append(result.uplinks,devinfo(name)) end
    table.sort(result.uplinks,function(a,b) return a.name<b.name end)
    local portnames = physical_ports(profile,devices)
    local lanmembers={}
    for _,name in ipairs((devices["br-lan"] or {})["bridge-members"] or {}) do lanmembers[name]=true end
    for _,name in ipairs(portnames) do
        if fs.access("/sys/class/net/"..name) then
            local role=lanmembers[name] and "LAN" or "外网"
            if profile=="c2000ultra" and not lanmembers[name] then role="WAN" end
            if name=="port5" and profile=="c5800688" then role=uci:get("network","cpe1","device")==name and "副 5G / PoE" or role
            elseif profile=="nbcpe688" then
                role=name=="port5" and "2.5G PoE / ODU" or role
            elseif name=="port5" and profile=="c8688" then role=lanmembers[name] and "LAN" or "WAN" end
            append(result.ports,devinfo(name,role))
        end
    end
    local names,clients={},{}
    result.client_sources={dhcp=fs.access("/tmp/dhcp.leases") and true or false,
        arp=fs.access("/proc/net/arp") and true or false}
    result.leases={}
    for line in rd("/tmp/dhcp.leases"):gmatch("[^\n]+") do
        local expires,mac,ip,name=line:match("^(%d+)%s+(%S+)%s+(%S+)%s+(%S+)")
        expires=tonumber(expires)
        if mac and expires and (expires==0 or expires>result.ts) then
            local key=mac:lower()
            local lease={name=name~="*" and name or nil,ip=ip,mac=key,expires=expires}
            names[key]=lease
            append(result.leases,lease)
            clients[key]={mac=key,ip=ip,name=lease.name,kind="DHCP",state="租约记录",lease_expires=expires}
        end
    end
    local lan_port_by_number, lan_port_by_mac = {}, {}
    for _, port in ipairs(result.ports) do
        if port.role == "LAN" and port.carrier == true then
            local number = tonumber(rd("/sys/class/net/" .. port.name .. "/brport/port_no"))
            if number then
                port.client_ipv4 = {}
                lan_port_by_number[number] = port
            end
        end
    end
    if next(lan_port_by_number) and fs.access("/usr/sbin/brctl") then
        local forwarding = require("luci.sys").exec("/usr/sbin/brctl showmacs br-lan 2>/dev/null") or ""
        for row in forwarding:gmatch("[^\n]+") do
            local number, mac = row:match("^%s*(%d+)%s+([%x:]+)%s+no%s")
            local port = lan_port_by_number[tonumber(number)]
            if port then lan_port_by_mac[mac:lower()] = port end
        end
    end
    -- Do not treat ARP cache entries or DHCP leases as proof of present reachability.
    local lanbridges={["br-lan"]=true}
    for dev,d in pairs(devices) do
        if d.type=="bridge" or d.devtype=="bridge" then lanbridges[dev]=not uplinks[dev] end
    end
    for line in rd("/proc/net/arp"):gmatch("[^\n]+") do
        local ip,flags,mac,dev=line:match("^(%S+)%s+%S+%s+(%S+)%s+(%S+)%s+%S+%s+(%S+)")
        if lanbridges[dev] and flags=="0x2" and mac~="00:00:00:00:00:00" then
            local key=mac:lower()
            local n=names[key] or {}
            clients[key]={mac=key,ip=ip,name=n.name,kind="LAN",state="邻居记录",device=dev,lease_expires=n.expires}
            local port = dev == "br-lan" and lan_port_by_mac[key]
            if port then append(port.client_ipv4, ip) end
        end
    end
    for _, port in pairs(lan_port_by_number) do table.sort(port.client_ipv4) end
    if has_wifi then
        local radios=call("network.wireless","status")
        for radio,r in pairs(radios) do
            for _,i in ipairs(r.interfaces or {}) do
                if i.ifname then
                    local w=call("iwinfo","info",{device=i.ifname})
                    local stations=call("iwinfo","assoclist",{device=i.ifname}).results or {}
                    local c=i.config or {}
                    append(result.wireless,{radio=radio,name=i.ifname,up=r.up and not c.disabled,
                        ssid=w.ssid or c.ssid,channel=w.channel,frequency=w.frequency,
                        htmode=w.htmode or (r.config or {}).htmode,encryption=w.encryption,
                        clients=#stations,mode=w.mode})
                    for _,s in ipairs(stations) do
                        if s.mac then
                            local key=s.mac:lower()
                            local n=names[key] or {}
                            clients[key]={mac=key,name=n.name,ip=n.ip,kind=i.ifname,state="无线已关联",
                                signal=s.signal,rx=s.rx and s.rx.rate,tx=s.tx and s.tx.rate,
                                ssid=w.ssid or c.ssid,device=i.ifname,lease_expires=n.expires}
                        end
                    end

                end
            end
        end
        table.sort(result.wireless,function(a,b) return a.name<b.name end)
    end
    if profile=="n5000" then
        for mac,hint in pairs(call("luci-rpc","getHostHints")) do
            local client=clients[mac:lower()]
            if client then
                client.name=client.name or hint.name
                client.ip=client.ip or (hint.ipaddrs or {})[1]
            end
        end
    end
    for _,c in pairs(clients) do append(result.clients,c) end
    table.sort(result.clients,function(a,b) return a.mac<b.mac end)
    local cpu_temp=read_cpu_temp()
    if cpu_temp then table.insert(result.temperatures,1,{name="CPU",value=cpu_temp/1000}) end
    result.acceleration=read_acceleration()
    if bus then bus:close() end
    -- Both sample routes use one counter source and a matching monotonic timestamp.
    result=merge_fast(result,perf.fast(result))
    perf.save("snapshot",result)
    local meta={profile=profile,boot=result.boot,ports={},uplinks={}}
    for _,k in ipairs({"ports","uplinks"}) do for _,p in ipairs(result[k]) do meta[k][#meta[k]+1]={name=p.name,label=p.label} end end
    perf.save("portmeta",meta)
    output(history.attach(result,traffic_since,quality_since))
end
