#!/system/bin/sh
MODDIR=${0%/*}
CONF="$MODDIR/config.conf"
LOG="$MODDIR/status.log"
PIDFILE="/dev/.auto_flclash_wifi.pid"
TIMER_PIDFILE="/dev/.auto_flclash_wifi.timer.pid"
STATEFILE="/dev/.auto_flclash_wifi.state"
PENDINGFILE="/dev/.auto_flclash_wifi.pending"
GENFILE="/dev/.auto_flclash_wifi.gen"
FLCLASH_COMPONENT="com.follow.clash/.QuickActionActivity"
LOGCAT_FILTER='WIFI\] EVENT_NETWORK_INFO_CHANGED.*(CONNECTED|DISCONNECTED)$|Sending (CONNECTED|DISCONNECTED) broadcast for type 1 '

log_msg() {
  TS=$(date "+%m-%d %H:%M:%S")
  printf '[%s] %s\n' "$TS" "$1" >> "$LOG"
  if [ "$(wc -l < "$LOG" 2>/dev/null || echo 0)" -gt 60 ]; then
    tail -n 40 "$LOG" > "$LOG.tmp" && mv -f "$LOG.tmp" "$LOG"
  fi
}

sanitize_delay() {
  v="$1"
  case "$v" in
    ''|*[!0-9]*) printf '%s' "$2"; return ;;
  esac
  while [ "${#v}" -gt 1 ] && [ "${v#0}" != "$v" ]; do
    v="${v#0}"
  done
  if [ "$v" -gt 600 ]; then
    printf '600'
  else
    printf '%s' "$v"
  fi
}

read_config() {
  HOME_SSIDS=""
  ENABLED="1"
  AWAY_DELAY="15"
  HOME_DELAY="3"
  [ -f "$CONF" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      ''|'#'*) continue ;;
      HOME_SSIDS=*)
        val=${line#HOME_SSIDS=}
        val=${val#\"}; val=${val%\"}
        HOME_SSIDS="$val"
        ;;
      ENABLED=*)
        val=${line#ENABLED=}
        val=${val#\"}; val=${val%\"}
        [ "$val" = "0" ] && ENABLED="0" || ENABLED="1"
        ;;
      AWAY_DELAY=*)
        val=${line#AWAY_DELAY=}
        val=${val#\"}; val=${val%\"}
        AWAY_DELAY=$(sanitize_delay "$val" "15")
        ;;
      HOME_DELAY=*)
        val=${line#HOME_DELAY=}
        val=${val#\"}; val=${val%\"}
        HOME_DELAY=$(sanitize_delay "$val" "3")
        ;;
    esac
  done < "$CONF"
}

get_ssid() {
  cmd wifi status 2>/dev/null | grep "Wifi is connected to" | head -n 1 | cut -d'"' -f2
}

is_home_ssid() {
  CUR="$1"
  [ -z "$CUR" ] && return 1
  OLD_IFS="$IFS"
  IFS=','
  set -f
  for ITEM in $HOME_SSIDS; do
    set +f
    CLEAN=$(printf '%s' "$ITEM" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
    if [ -n "$CLEAN" ] && [ "$CUR" = "$CLEAN" ]; then
      IFS="$OLD_IFS"
      return 0
    fi
    set -f
  done
  set +f
  IFS="$OLD_IFS"
  return 1
}

is_vpn_on() {
  ls /sys/class/net 2>/dev/null | grep -q '^tun[0-9]'
}

get_last_state() {
  [ -f "$STATEFILE" ] && cat "$STATEFILE" 2>/dev/null || printf ''
}

set_last_state() {
  printf '%s\n' "$1" > "$STATEFILE"
}

is_current_gen() {
  [ "$(cat "$GENFILE" 2>/dev/null)" = "$1" ]
}

kill_pidfile() {
  PF="$1"
  [ -f "$PF" ] || return 0
  TARGET_PID=$(cat "$PF" 2>/dev/null)
  rm -f "$PF"
  case "$TARGET_PID" in
    ''|*[!0-9]*) return 0 ;;
  esac
  if [ -r "/proc/$TARGET_PID/cmdline" ]; then
    TARGET_CMD=$(tr '\0' ' ' < "/proc/$TARGET_PID/cmdline" 2>/dev/null)
    case "$TARGET_CMD" in
      *auto_flclash_wifi*)
        pkill -P "$TARGET_PID" 2>/dev/null
        kill "$TARGET_PID" 2>/dev/null
        ;;
    esac
  fi
}

apply_sync() {
  read_config
  [ "$ENABLED" = "0" ] && return 0

  LAST_STATE=$(get_last_state)
  if [ -z "$(printf '%s' "$HOME_SSIDS" | tr -d ' ,')" ]; then
    if [ "$LAST_STATE" != "unconfigured" ]; then
      log_msg "未配置家里 WiFi (HOME_SSIDS 为空)，暂不自动切换"
      set_last_state "unconfigured"
    fi
    return 0
  fi

  CUR_SSID=$(get_ssid)
  if is_home_ssid "$CUR_SSID"; then
    CUR_STATE="home"
  else
    CUR_STATE="away"
  fi

  if [ "$CUR_STATE" != "$LAST_STATE" ]; then
    if [ "$CUR_STATE" = "home" ]; then
      if is_vpn_on; then
        am start -n "$FLCLASH_COMPONENT" -a com.follow.clash.action.STOP >/dev/null 2>&1
        log_msg "已连接家里 WiFi ($CUR_SSID) -> 静默关闭 FlClash"
      else
        log_msg "已连接家里 WiFi ($CUR_SSID) -> VPN 已处于关闭状态"
      fi
    else
      if ! is_vpn_on; then
        am start -n "$FLCLASH_COMPONENT" -a com.follow.clash.action.START >/dev/null 2>&1
        log_msg "离开家里 WiFi (当前: ${CUR_SSID:-无}) -> 静默开启 FlClash"
      else
        log_msg "离开家里 WiFi (当前: ${CUR_SSID:-无}) -> VPN 已处于开启状态"
      fi
    fi
    set_last_state "$CUR_STATE"
  fi
}

schedule_sync() {
  MY_GEN="$1"
  sleep 1
  is_current_gen "$MY_GEN" || return 0

  read_config
  if [ "$ENABLED" = "0" ]; then
    rm -f "$PENDINGFILE"
    return 0
  fi

  if [ -z "$(printf '%s' "$HOME_SSIDS" | tr -d ' ,')" ]; then
    rm -f "$PENDINGFILE"
    apply_sync
    return 0
  fi

  LAST_STATE=$(get_last_state)
  CUR_SSID=$(get_ssid)
  if is_home_ssid "$CUR_SSID"; then
    TARGET_STATE="home"
    DELAY="$HOME_DELAY"
  else
    TARGET_STATE="away"
    DELAY="$AWAY_DELAY"
  fi

  if [ "$TARGET_STATE" = "$LAST_STATE" ]; then
    if [ -f "$PENDINGFILE" ]; then
      rm -f "$PENDINGFILE"
      log_msg "WiFi 状态已恢复 (当前: ${CUR_SSID:-无}) -> 取消切换"
    fi
    return 0
  fi

  if [ "$DELAY" -gt 0 ]; then
    PREV_PENDING=$(cat "$PENDINGFILE" 2>/dev/null)
    printf '%s\n' "$TARGET_STATE" > "$PENDINGFILE"
    if [ "$PREV_PENDING" != "$TARGET_STATE" ]; then
      if [ "$TARGET_STATE" = "away" ]; then
        log_msg "检测到离开家里 WiFi (当前: ${CUR_SSID:-无})，${DELAY}s 后复核"
      else
        log_msg "检测到连接家里 WiFi ($CUR_SSID)，${DELAY}s 后复核"
      fi
    fi
    sleep "$DELAY"
    is_current_gen "$MY_GEN" || return 0
    rm -f "$PENDINGFILE"
    read_config
    [ "$ENABLED" = "0" ] && return 0
    RECHECK_SSID=$(get_ssid)
    if is_home_ssid "$RECHECK_SSID"; then
      RECHECK_STATE="home"
    else
      RECHECK_STATE="away"
    fi
    if [ "$RECHECK_STATE" = "$(get_last_state)" ]; then
      log_msg "复核时 WiFi 状态已恢复 (当前: ${RECHECK_SSID:-无}) -> 取消切换"
      return 0
    fi
  else
    rm -f "$PENDINGFILE"
  fi

  apply_sync
}

# 清理旧监听与待执行定时进程（校验 cmdline，防止 PID 复用误杀）
kill_pidfile "$TIMER_PIDFILE"
kill_pidfile "$PIDFILE"
pkill -f "ConnectivityService:D.*EVENT_NETWORK_INFO_CHANGED" 2>/dev/null
rm -f "$STATEFILE" "$PENDINGFILE" "$GENFILE"

{
  if [ "$(getprop sys.boot_completed)" != "1" ]; then
    until [ "$(getprop sys.boot_completed)" = "1" ]; do
      sleep 2
    done
    sleep 5
  fi

  read_config
  MOD_VER=$(grep '^version=' "$MODDIR/module.prop" 2>/dev/null | head -n 1 | cut -d'=' -f2)
  log_msg "监听服务启动 (${MOD_VER:-v1.3.0} logcat 事件模式，离开缓冲 ${AWAY_DELAY}s / 回家缓冲 ${HOME_DELAY}s)"
  printf '0\n' > "$GENFILE"
  apply_sync

  while true; do
    logcat -b main -T 1 -s ConnectivityService:D -e "$LOGCAT_FILTER" 2>/dev/null | while read -r line; do
      case "$line" in
        *ConnectivityService*)
          kill_pidfile "$TIMER_PIDFILE"
          EVENT_GEN=$(cat "$GENFILE" 2>/dev/null)
          case "$EVENT_GEN" in
            ''|*[!0-9]*) EVENT_GEN=0 ;;
          esac
          EVENT_GEN=$((EVENT_GEN + 1))
          printf '%s\n' "$EVENT_GEN" > "$GENFILE"
          schedule_sync "$EVENT_GEN" >/dev/null 2>&1 &
          echo $! > "$TIMER_PIDFILE"
          ;;
      esac
    done
    sleep 3
  done
} >/dev/null 2>&1 &
echo $! > "$PIDFILE"
