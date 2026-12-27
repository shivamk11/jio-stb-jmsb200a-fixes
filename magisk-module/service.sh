#!/system/bin/sh
# service.sh — runs after boot_completed, applies and persists all core Android TV fixes

while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 1; done
echo 0 > /cache/.jio_fixes_boot_count 2>/dev/null || true
echo 0 > /data/adb/.jio_fixes_boot_count 2>/dev/null || true
sleep 3

# 1. Provisioning flags & Developer Options (Home key, SetupWraith & Settings fix)
settings put secure user_setup_complete 1
settings put global device_provisioned 1
settings put secure tv_user_setup_complete 1
settings put global development_settings_enabled 1

# 2. Voice services (Mic/Voice key fix)
settings put secure voice_interaction_service \
  com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService
settings put secure assistant \
  com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService
settings put secure voice_recognition_service \
  com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService

pm grant com.google.android.katniss android.permission.RECORD_AUDIO 2>/dev/null || true

# 3. HDMI-CEC (default on only if unset, so user toggle sticks across reboots), Captive Portal & Backdrop Screensaver
for key in hdmi_control_enabled hdmi_control_auto_device_off_enabled hdmi_cec_volume_control_enabled; do
  CUR=$(settings get global "$key" 2>/dev/null | tr -d '\r')
  case "$CUR" in
    ""|null) settings put global "$key" 1 ;;
  esac
done
settings put global captive_portal_mode 0
settings put global captive_portal_detection_enabled 0
settings put secure screensaver_components com.google.android.backdrop/com.google.android.backdrop.Backdrop
settings put secure screensaver_enabled 1

# 4. Inactivity timer disable via settings
settings put global jio_inactivity_config \
  '{"inactivity_status_modified_time":1420050614948,"inactivity_status":false,"inactivity_window_timeout":0}'
settings put global jio_inactivity_dismiss 1

# 5. Enable MicBridge accessibility service if installed
if pm list packages dev.dedsec.micbridge 2>/dev/null | grep -q "^package:dev.dedsec.micbridge$"; then
  CUR=$(settings get secure enabled_accessibility_services 2>/dev/null | tr -d '\r')
  case "$CUR" in
    *dev.dedsec.micbridge*) ;;
    ""|null) settings put secure enabled_accessibility_services "dev.dedsec.micbridge/.MicA11yService" ;;
    *) settings put secure enabled_accessibility_services "$CUR:dev.dedsec.micbridge/.MicA11yService" ;;
  esac
  settings put secure accessibility_enabled 1
fi

# 6. Package state enforcement (only toggle if needed)
DISABLED=$(pm list packages -d 2>/dev/null)

for pkg in \
  com.android.app.jio.voiceassist \
  com.jiostb.inactivitytimer \
  com.google.android.tungsten.setupwraith \
  com.droidlogic.mictoggle \
  com.android.providers.calendar \
  com.google.android.syncadapters.calendar \
  com.google.android.feedback \
  com.google.android.onetimeinitializer \
  com.android.wallpaperbackup \
  com.android.dreams.basic
do
  if ! echo "$DISABLED" | grep -q "^package:${pkg}$"; then
    pm disable-user --user 0 "$pkg" 2>/dev/null || true
    am force-stop "$pkg" 2>/dev/null || true
  fi
done

# Only disable Jio keyboard when another IME (e.g. Gboard) is already installed
if pm list packages com.google.android.inputmethod.latin 2>/dev/null | grep -q "^package:com.google.android.inputmethod.latin$"; then
  if ! echo "$DISABLED" | grep -q "^package:com.jio.keyboard.swarachakra$"; then
    pm disable-user --user 0 com.jio.keyboard.swarachakra 2>/dev/null || true
  fi
fi

for pkg in \
  com.jio.doubletaphome.overlay \
  com.jio.overlay.common \
  com.jio.remote.btserver \
  com.jio.sdk \
  com.jio.stb.bluetooth.profile.overlay \
  com.jio.stb.rcuupdate \
  com.jio.stb.settings.provider.overlay \
  com.jio.tvsettings.overlay \
  com.rjil.jiostbsetting \
  com.jio.stb.jioservice \
  com.iwedia.bluetoothconnectionservice \
  com.omni.simplesetup \
  com.jio.universalsetup
do
  if echo "$DISABLED" | grep -q "^package:${pkg}$"; then
    pm enable "$pkg" 2>/dev/null || true
  fi
done

# 7. Performance & memory tuning (2 GB RAM / zRAM / Cached Apps Freezer)
echo 0 > /proc/sys/vm/page-cluster
echo 60 > /proc/sys/vm/swappiness
echo 50 > /proc/sys/vm/vfs_cache_pressure
device_config put activity_manager max_cached_processes 12 2>/dev/null || true
device_config put activity_manager_native_boot use_freezer true 2>/dev/null || true
settings put global window_animation_scale 0.5
settings put global transition_animation_scale 0.5
settings put global animator_duration_scale 0.5
settings put global adb_allowed_connection_time 0
settings put global ota_disable_automatic_update 1
settings put secure jio_software_update_download 0
rm -rf /cache/ota_package_ab/* /data/ota_package/* 2>/dev/null || true
settings put global network_avoid_bad_wifi 0
settings put global wifi_scan_throttle_enabled 0
settings put global google_cast_status 1
settings put global send_action_app_error 0
settings put global stay_on_while_plugged_in 0
settings put secure sleep_timeout -1

# 7b. Low-latency Wi-Fi / Cast / Miracast tuning (Realtek rtl88x2es) & UDP/IGMP buffers
[ -w /proc/net/rtl88x2es/wlan0/en_fwps ] && echo 0 > /proc/net/rtl88x2es/wlan0/en_fwps 2>/dev/null || true
[ -w /proc/net/rtl88x2es/wlan0/tpt_mode ] && echo 0 > /proc/net/rtl88x2es/wlan0/tpt_mode 2>/dev/null || true
[ -w /proc/net/rtl88x2es/wlan0/scan_deny ] && echo 0 > /proc/net/rtl88x2es/wlan0/scan_deny 2>/dev/null || true
sysctl -w net.core.rmem_max=4194304 >/dev/null 2>&1 || true
sysctl -w net.core.rmem_default=1048576 >/dev/null 2>&1 || true
sysctl -w net.core.wmem_max=2097152 >/dev/null 2>&1 || true
sysctl -w net.core.netdev_max_backlog=2500 >/dev/null 2>&1 || true
sysctl -w net.ipv4.igmp_max_memberships=64 >/dev/null 2>&1 || true
sysctl -w net.core.optmem_max=65536 >/dev/null 2>&1 || true

# Keep Cast, Downloads & Play Store alive during Backdrop screensaver without disabling Doze globally
for _wl in com.google.android.apps.mediashell com.android.providers.downloads com.android.vending; do
  if pm path "$_wl" >/dev/null 2>&1; then
    dumpsys deviceidle whitelist +"$_wl" >/dev/null 2>&1 || true
  fi
done

# 7c. Stop unused DVB/DTVKit daemon (burns ~2% idle CPU continuously on JMSB200A;
#     vendor init triggers it on dev.bootcomplete=1, so loop briefly in background)
(
  _i=0
  while [ "$_i" -lt 6 ]; do
    [ "$(getprop init.svc.lnt_dtvkit)" = "running" ] && stop lnt_dtvkit >/dev/null 2>&1 || true
    sleep 2
    _i=$((_i + 1))
  done
) &

# 7d. Ensure FranklinSystemExtras Optimize RAM hook exists
if [ -x /data/adb/modules/jio-fixes/clear_ram_now.sh ] && [ ! -e /data/adb/modules/jio_stb_optimize/clear_ram_now.sh ]; then
  mkdir -p /data/adb/modules/jio_stb_optimize
  ln -sf /data/adb/modules/jio-fixes/clear_ram_now.sh /data/adb/modules/jio_stb_optimize/clear_ram_now.sh
fi

# 8. Universal Remote EDID properties (populate sys.edid.omni.* from live HDMI EDID if unset)
if [ -r /sys/class/amhdmitx/amhdmitx0/edid ] && [ -z "$(getprop sys.edid.omni.manuname)" ]; then
  EDID_RAW=$(cat /sys/class/amhdmitx/amhdmitx0/edid 2>/dev/null | tr -d '\r')
  EDID_MANU=$(echo "$EDID_RAW" | sed -n 's/^Rx Manufacturer Name:[[:space:]]*//p' | head -n 1)
  EDID_MON=$(echo "$EDID_RAW" | sed -n 's/^Rx Monitor Name:[[:space:]]*//p' | head -n 1)
  [ -z "$EDID_MON" ] && EDID_MON=$(echo "$EDID_RAW" | sed -n 's/^Rx Product Name:[[:space:]]*//p' | head -n 1)
  EDID_PORT=$(echo "$EDID_RAW" | sed -n 's/^Source Physical Address\[a\.b\.c\.d\]:[[:space:]]*\([0-9]*\).*/\1/p' | head -n 1)
  [ -z "$EDID_PORT" ] && EDID_PORT="1"
  if [ -n "$EDID_MANU" ]; then
    setprop sys.edid.omni.manuname "$EDID_MANU" 2>/dev/null || /vendor/xbin/resetprop sys.edid.omni.manuname "$EDID_MANU" 2>/dev/null || true
    [ -n "$EDID_MON" ] && { setprop sys.edid.omni.monitorname "$EDID_MON" 2>/dev/null || /vendor/xbin/resetprop sys.edid.omni.monitorname "$EDID_MON" 2>/dev/null || true; }
    setprop sys.edid.omni.portnumber "$EDID_PORT" 2>/dev/null || /vendor/xbin/resetprop sys.edid.omni.portnumber "$EDID_PORT" 2>/dev/null || true
  fi
fi

# 9. Work around JioUniversalSetup (25.1.9+) IrDbManager self-delete bug on first run
if [ -d /data/user/0/com.jio.universalsetup ] && [ ! -f /data/user/0/com.jio.universalsetup/shared_prefs/irlearn.xml ]; then
  mkdir -p /data/user/0/com.jio.universalsetup/shared_prefs
  cat <<'EOF' > /data/user/0/com.jio.universalsetup/shared_prefs/irlearn.xml
<?xml version='1.0' encoding='utf-8' standalone='yes' ?>
<map>
    <boolean name="dbdelete111" value="true" />
</map>
EOF
  chown -R system:system /data/user/0/com.jio.universalsetup
  chmod 0700 /data/user/0/com.jio.universalsetup
  chmod 0771 /data/user/0/com.jio.universalsetup/shared_prefs
  chmod 0660 /data/user/0/com.jio.universalsetup/shared_prefs/irlearn.xml
  chcon -R u:object_r:system_app_data_file:s0 /data/user/0/com.jio.universalsetup 2>/dev/null || true
fi

# 10. PlayIntegrityFix: enforce spoofProvider=1 & spoofVendingFinger=1, and auto-refresh Canary prop on expiry or >21d (boot + every 24h)
PIF_DIR="/data/adb/modules/playintegrityfix"
refresh_pif_if_stale() {
  [ -d "$PIF_DIR" ] && [ ! -f "$PIF_DIR/disable" ] || return 0
  if [ -f "$PIF_DIR/custom.pif.prop" ]; then
    sed -i 's/^spoofProvider=0/spoofProvider=1/; s/^spoofVendingFinger=0/spoofVendingFinger=1/' "$PIF_DIR/custom.pif.prop" 2>/dev/null || true
  fi
  [ -f "$PIF_DIR/autopif4.sh" ] || return 0
  NEED_REFRESH=0
  if [ ! -f "$PIF_DIR/custom.pif.prop" ]; then
    NEED_REFRESH=1
  else
    EXPIRY=$(sed -n 's/^# *Estimated Expiry: *\([0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\).*/\1/p' "$PIF_DIR/custom.pif.prop" | head -n 1)
    TODAY=$(date +%Y-%m-%d 2>/dev/null)
    if [ -n "$EXPIRY" ] && [ -n "$TODAY" ]; then
      [ "$TODAY" \> "$EXPIRY" ] || [ "$TODAY" = "$EXPIRY" ] && NEED_REFRESH=1
    elif [ -n "$(find "$PIF_DIR/custom.pif.prop" -mtime +21 2>/dev/null)" ]; then
      NEED_REFRESH=1
    fi
  fi
  if [ "$NEED_REFRESH" = "1" ]; then
    TRIES=0
    while [ "$TRIES" -lt 12 ]; do
      ping -c 1 -W 2 8.8.8.8 >/dev/null 2>&1 && break
      sleep 5
      TRIES=$((TRIES + 1))
    done
    sh "$PIF_DIR/autopif4.sh" >/dev/null 2>&1 && \
      sed -i 's/^spoofProvider=0/spoofProvider=1/; s/^spoofVendingFinger=0/spoofVendingFinger=1/' "$PIF_DIR/custom.pif.prop" 2>/dev/null && \
      sh "$PIF_DIR/killpi.sh" >/dev/null 2>&1 || true
  fi
}

if [ -d "$PIF_DIR" ] && [ ! -f "$PIF_DIR/disable" ]; then
  (
    while true; do
      refresh_pif_if_stale
      sleep 86400
    done
  ) &
fi
