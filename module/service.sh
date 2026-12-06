#!/system/bin/sh
MODDIR=${0%/*}
CONF="$MODDIR/config.conf"
LOG="$MODDIR/status.log"
PIDFILE="/dev/.auto_flclash_wifi.pid"
FLCLASH_COMPONENT="com.follow.clash/.QuickActionActivity"
LOGCAT_FILTER='WIFI\] EVENT_NETWORK_INFO_CHANGED.*(CONNECTED|DISCONNECTED)$|Sending (CONNECTED|DISCONNECTED) broadcast for type 1 '

log_msg() {
  TS=$(date "+%m-%d %H:%M:%S")
  printf '[%s] %s\n' "$TS" "$1" >> "$LOG"
  if [ "$(wc -l < "$LOG" 2>/dev/null || echo 0)" -gt 60 ]; then
    tail -n 40 "$LOG" > "$LOG.tmp" && mv -f "$LOG.tmp" "$LOG"
  fi
}

read_config() {
  HOME_SSIDS=""
  ENABLED="1"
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

sync_vpn() {
  read_config
  [ "$ENABLED" = "0" ] && return 0

  if [ -z "$(printf '%s' "$HOME_SSIDS" | tr -d ' ,')" ]; then
    if [ "$LAST_STATE" != "unconfigured" ]; then
      log_msg "未配置家里 WiFi (HOME_SSIDS 为空)，暂不自动切换"
      LAST_STATE="unconfigured"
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
    LAST_STATE="$CUR_STATE"
  fi
}

# 清理旧监听进程（校验 cmdline，防止 PID 复用误杀）
if [ -f "$PIDFILE" ]; then
  OLD_PID=$(cat "$PIDFILE" 2>/dev/null)
  case "$OLD_PID" in
    ''|*[!0-9]*) OLD_PID="" ;;
  esac
  if [ -n "$OLD_PID" ] && [ -r "/proc/$OLD_PID/cmdline" ]; then
    OLD_CMD=$(tr '\0' ' ' < "/proc/$OLD_PID/cmdline" 2>/dev/null)
    case "$OLD_CMD" in
      *auto_flclash_wifi*)
        pkill -P "$OLD_PID" 2>/dev/null
        kill "$OLD_PID" 2>/dev/null
        ;;
    esac
  fi
fi
pkill -f "ConnectivityService:D.*EVENT_NETWORK_INFO_CHANGED" 2>/dev/null

{
  if [ "$(getprop sys.boot_completed)" != "1" ]; then
    until [ "$(getprop sys.boot_completed)" = "1" ]; do
      sleep 2
    done
    sleep 5
  fi

  log_msg "监听服务启动 (v1.1.0 logcat 事件模式)"
  LAST_STATE=""
  LAST_RUN=0
  sync_vpn

  while true; do
    logcat -b main -T 1 -s ConnectivityService:D -e "$LOGCAT_FILTER" 2>/dev/null | while read -r line; do
      case "$line" in
        *ConnectivityService*)
          NOW=$(date +%s)
          [ $((NOW - LAST_RUN)) -lt 1 ] && continue
          sleep 1
          sync_vpn
          LAST_RUN=$(date +%s)
          ;;
      esac
    done
    sleep 3
  done
} >/dev/null 2>&1 &
echo $! > "$PIDFILE"
