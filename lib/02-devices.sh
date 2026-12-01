# ── devices ───────────────────────────────────────────────────────────
wlan_ip_of() {
    adb -s "$1" shell ip route 2>/dev/null | awk '/wlan/ {for(i=1;i<=NF;i++) if($i=="src"){print $(i+1);exit}}'
}
list_usb()  { adb devices | awk 'NR>1 && $2=="device" && $1 !~ /:/ {print $1}'; }
list_wifi() { adb devices | awk 'NR>1 && $2=="device" && $1 ~  /:/  {print $1}'; }

promote_usb() {
    local s=$1 ip
    ip=$(wlan_ip_of "$s")
    if [[ -z "$ip" ]]; then 
        warn "$s: no wlan ip (Wi-Fi off?)" >&2
        return 1
    fi
    log "promote $s → $ip:5555" >&2
    adb -s "$s" tcpip 5555 &>/dev/null || true
    sleep 0.7
    adb connect "$ip:5555" &>/dev/null || { warn "connect $ip failed" >&2; return 1; }
    echo "$ip:5555"
}

gateway_probe() {
    local gw
    gw=$(ip route 2>/dev/null | awk '/default/ {print $3; exit}')
    [[ -z "$gw" ]] && return 1
    log "no devices; probing gateway $gw:5555" >&2
    adb connect "$gw:5555" &>/dev/null || return 1
    sleep 1
    if adb devices | awk 'NR>1 {print $1 " " $2}' | grep -q "^$gw:5555 device$"; then
        echo "$gw:5555"
    else
        warn "Gateway $gw is not an ADB device (or unauthorized)" >&2
        adb disconnect "$gw:5555" &>/dev/null || true
        return 1
    fi
}

collect_targets() {
    local usb=() wifi=() tgt=()
    mapfile -t usb  < <(list_usb)
    mapfile -t wifi < <(list_wifi)
    local s w t existing_ip dup

    # 1. Обрабатываем USB (промоушен или фоллбек на USB)
    for s in "${usb[@]}"; do
        if w=$(promote_usb "$s" 2>/dev/null); then
            tgt+=("$w")
        else
            # ФИКС: Если Wi-Fi выключен, юзаем USB!
            warn "Could not promote $s to Wi-Fi, falling back to USB mode" >&2
            tgt+=("$s")
        fi
    done

    # 2. Добавляем те, что уже по Wi-Fi, избегая дублей
    for w in "${wifi[@]}"; do
        existing_ip="${w%:*}"; [[ -z "$existing_ip" ]] && continue
        dup=0
        for t in "${tgt[@]}"; do [[ "${t%:*}" == "$existing_ip" ]] && { dup=1; break; }; done
        (( dup == 0 )) && tgt+=("$w")
    done

    # 3. Если вообще пусто — смотрим шлюз (хотспот)
    if [[ ${#tgt[@]} -eq 0 ]]; then
        w=$(gateway_probe) && tgt+=("$w")
    fi

    # Убираем дубликаты
    declare -A seen=(); local out=() d
    for d in "${tgt[@]}"; do [[ -n "${seen[$d]:-}" ]] && continue; seen[$d]=1; out+=("$d"); done
    
    (( ${#out[@]} == 0 )) && return 1
    printf '%s\n' "${out[@]}"
}

# ── status ────────────────────────────────────────────────────────────
do_status() {
    local -a targets=()
    while IFS= read -r line; do [[ -n "$line" ]] && targets+=("$line"); done < <(collect_targets 2>/dev/null) || true
    
    if [[ ${#targets[@]} -eq 0 ]]; then
        printf "\n%s[!] no devices found%s\n" "$YEL" "$R"
        return 0
    fi

    printf "%s%-22s %-18s %-10s %-10s %-8s%s\n" "$B" "SERIAL" "MODEL" "BATTERY" "TEMP" "PING" "$R"
    printf "%s────────────────────── ────────────────── ────────── ────────── ────────%s\n" "$DIM" "$R"

    local dev
    for dev in "${targets[@]}"; do
        local model bat temp ping_time ip
        model=$(adb -s "$dev" shell getprop ro.product.model 2>/dev/null | tr -d '\r' || echo "unknown")
        
        bat=$(adb -s "$dev" shell dumpsys battery 2>/dev/null | awk '/level/ {print $2}' | tr -d '\r')
        [[ -z "$bat" ]] && bat="??"
        
        temp=$(adb -s "$dev" shell dumpsys battery 2>/dev/null | awk '/temperature/ {print $2/10}' | tr -d '\r')
        [[ -z "$temp" ]] && temp="??"
        [[ "$temp" != "??" ]] && temp="${temp}°C"
        
        if [[ "$dev" == *":"* ]]; then
            ip="${dev%:*}"
            ping_time=$(ping -c 1 -W 1 "$ip" 2>/dev/null | grep -oP 'time=\K[0-9.]+' || echo "offline")
            [[ -n "$ping_time" && "$ping_time" != "offline" ]] && ping_time="${ping_time}ms"
        else
            ping_time="usb"
        fi
        
        printf "%-22s %-18s %-10s %-10s %-8s\n" "$dev" "${model:0:17}" "$bat%" "$temp" "$ping_time"
    done
    echo
}
