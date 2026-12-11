#!/system/bin/sh
# Bootloop protector: auto-disable Magisk modules after 3 failed boots
CNT_FILE=/cache/.jio_fixes_boot_count
[ -d /cache ] || CNT_FILE=/data/adb/.jio_fixes_boot_count
CNT=$(cat "$CNT_FILE" 2>/dev/null || echo 0)
case "$CNT" in ''|*[!0-9]*) CNT=0 ;; esac
CNT=$((CNT + 1))
echo "$CNT" > "$CNT_FILE"
if [ "$CNT" -ge 3 ]; then
  for m in /data/adb/modules/*; do
    [ -d "$m" ] || continue
    touch "$m/disable"
  done
  echo 0 > "$CNT_FILE"
  reboot
fi

# Disable Jio's proprietary boot video and restart bootanim so bootanimation.zip plays
setprop persist.vendor.media.bootvideo 0
setprop persist.sys.bootvideo 0
setprop ctl.restart bootanim
