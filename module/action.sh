#!/system/bin/sh
MODDIR=${0%/*}
PIDFILE="/dev/.auto_flclash_wifi.pid"
sh "$MODDIR/service.sh"
sleep 1

CUR_SSID=$(cmd wifi status 2>/dev/null | grep "Wifi is connected to" | head -n 1 | cut -d'"' -f2)
PID=$(cat "$PIDFILE" 2>/dev/null)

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
echo "--- 最近日志 ---"
tail -n 6 "$MODDIR/status.log" 2>/dev/null || echo "暂无日志"
