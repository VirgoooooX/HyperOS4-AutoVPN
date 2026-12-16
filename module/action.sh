#!/system/bin/sh
MODDIR=${0%/*}
CONF="$MODDIR/config.conf"
PIDFILE="/dev/.auto_flclash_wifi.pid"
sh "$MODDIR/service.sh"
sleep 1

CUR_SSID=$(cmd wifi status 2>/dev/null | grep "Wifi is connected to" | head -n 1 | cut -d'"' -f2)
PID=$(cat "$PIDFILE" 2>/dev/null)
AWAY_DELAY="15"
HOME_DELAY="3"
if [ -f "$CONF" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      AWAY_DELAY=*)
        val=${line#AWAY_DELAY=}; val=${val#\"}; val=${val%\"}
        case "$val" in ''|*[!0-9]*) ;; *) AWAY_DELAY="$val" ;; esac
        ;;
      HOME_DELAY=*)
        val=${line#HOME_DELAY=}; val=${val#\"}; val=${val%\"}
        case "$val" in ''|*[!0-9]*) ;; *) HOME_DELAY="$val" ;; esac
        ;;
    esac
  done < "$CONF"
fi

echo "当前 WiFi: ${CUR_SSID:-未连接}"
if [ -n "$PID" ] && [ -r "/proc/$PID/cmdline" ] && tr '\0' ' ' < "/proc/$PID/cmdline" 2>/dev/null | grep -q "auto_flclash_wifi"; then
  echo "后台监听: 运行中 (PID: $PID)"
else
  echo "后台监听: 未运行"
fi
if ls /sys/class/net 2>/dev/null | grep -q '^tun[0-9]'; then
  echo "FlClash VPN: 已开启"
else
  echo "FlClash VPN: 已关闭"
fi
echo "缓冲延迟: 离开 ${AWAY_DELAY}s / 回家 ${HOME_DELAY}s"
echo "--- 最近日志 ---"
tail -n 6 "$MODDIR/status.log" 2>/dev/null || echo "暂无日志"
