#!/system/bin/sh
# Bootloop guard: auto-disable Magisk modules after 3 failed boots
CNT_FILE=/cache/.jio_los_boot_count
[ -d /cache ] || CNT_FILE=/data/adb/.jio_los_boot_count
CNT=$(cat "$CNT_FILE" 2>/dev/null || echo 0)
case "$CNT" in
  ''|*[!0-9]*) CNT=0 ;;
esac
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

# Match stock certified JMSB200A (25.1.9) identity & user/release-keys build props
# (Leaves ro.debuggable and ro.adb.secure untouched so adb root keeps working.)
RP=/data/adb/magisk/magisk
if [ -x "$RP" ]; then
  rp() { "$RP" resetprop -n "$1" "$2" >/dev/null 2>&1 || true; }
else
  rp() { resetprop -n "$1" "$2" >/dev/null 2>&1 || true; }
fi

for p in ro.product.model ro.product.system.model ro.product.system_ext.model ro.product.product.model; do
  rp "$p" "JMSB200A"
done
for p in ro.product.device ro.product.system.device ro.product.system_ext.device ro.product.product.device; do
  rp "$p" "MSTB"
done
for p in ro.product.name ro.product.system.name ro.product.system_ext.name ro.product.product.name; do
  rp "$p" "4KOTTSTB"
done
for p in ro.product.manufacturer ro.product.system.manufacturer ro.product.system_ext.manufacturer ro.product.product.manufacturer; do
  rp "$p" "Jio"
done

rp ro.build.fingerprint "Jio/4KOTTSTB/MSTB:11/25.1.9/1:user/release-keys"
rp ro.build.id "25.1.9"
rp ro.build.tags "release-keys"
rp ro.build.type "user"
rp ro.build.flavor "ohm-user"
rp ro.build.product "STB"
rp ro.build.version.incremental "1"
rp ro.build.description "ohm-user 11 25.1.9 1 release-keys"
rp ro.build.display.id "JioSTB-JMSB200A-25.1.9"
rp ro.com.google.clientidbase "android-droid-tv"
rp ro.boot.verifiedbootstate "green"
rp ro.boot.vbmeta.device_state "locked"

for p in ro.system.build ro.system_ext.build ro.product.build; do
  rp "${p}.fingerprint" "Droidlogic/ohm/ohm:11/25.1.9/1:user/release-keys"
  rp "${p}.id" "25.1.9"
  rp "${p}.tags" "release-keys"
  rp "${p}.type" "user"
  rp "${p}.version.incremental" "1"
done

# Ensure mediashell_app SELinux domain exists before zygote starts so Widevine L1
# allows com.google.android.apps.mediashell to call signRSA (fixes Google Cast).
MP=/data/adb/magisk/magiskpolicy
[ -x "$MP" ] || MP=magiskpolicy
"$MP" --live \
  "type mediashell_app domain" \
  "typeattribute mediashell_app appdomain" \
  "typeattribute mediashell_app netdomain" \
  "typeattribute mediashell_app bluetoothdomain" \
  "typeattribute mediashell_app coredomain" \
  "permissive mediashell_app" >/dev/null 2>&1 || true
