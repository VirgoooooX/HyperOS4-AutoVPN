#!/system/bin/sh
MODID="auto_flclash_wifi"
OLD_CONF="/data/adb/modules/$MODID/config.conf"

if [ -f "$OLD_CONF" ]; then
  ui_print "- 检测到已有配置，保留原 config.conf"
  cp -f "$OLD_CONF" "$MODPATH/config.conf"
fi

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
set_perm "$MODPATH/update.sh" 0 0 0755
ui_print "- 安装完成，重启手机后自动生效"
ui_print "- 可在 SukiSU 模块页点击 WebUI 修改 WiFi 名称、缓冲时间与在线检查更新"
