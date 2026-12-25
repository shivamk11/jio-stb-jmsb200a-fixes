#!/system/bin/sh
ui_print "- Installing JMSB200A LineageOS 18.1 TV QoL v1.0"

# Capture the box's real /vendor/bin/hdcp_tx22 ELF binary (avoiding recursion on re-flash)
mkdir -p "$MODPATH/real"
SRC_HDCP="/vendor/bin/hdcp_tx22"
if [ -f "$SRC_HDCP" ] && ! head -c 2 "$SRC_HDCP" 2>/dev/null | grep -q '^#!'; then
  cp -f "$SRC_HDCP" "$MODPATH/real/hdcp_tx22"
elif [ -f "/data/adb/modules/jmsb200a-lineage-qol/real/hdcp_tx22" ]; then
  cp -f "/data/adb/modules/jmsb200a-lineage-qol/real/hdcp_tx22" "$MODPATH/real/hdcp_tx22"
else
  abort "! Could not locate stock /vendor/bin/hdcp_tx22 binary"
fi

# Standard permissions
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/hdmi_watch.sh" 0 0 0755
set_perm "$MODPATH/real/hdcp_tx22" 0 2000 0755 u:object_r:hdcp_tx22_exec:s0
set_perm "$MODPATH/system/vendor/bin/hdcp_tx22" 0 2000 0755 u:object_r:hdcp_tx22_exec:s0
set_perm "$MODPATH/system/system_ext/priv-app/DroidTvSettings/DroidTvSettings.apk" 0 0 0644 u:object_r:system_file:s0
set_perm "$MODPATH/system/system_ext/etc/permissions/com.android.tv.settings.amlogic.xml" 0 0 0644 u:object_r:system_file:s0
set_perm "$MODPATH/system/framework/services.jar" 0 0 0644 u:object_r:system_file:s0
set_perm "$MODPATH/system/vendor/etc/media_codecs.xml" 0 0 0644 u:object_r:vendor_configs_file:s0
set_perm "$MODPATH/system/system_ext/etc/selinux/system_ext_seapp_contexts" 0 0 0644 u:object_r:seapp_contexts_file:s0
set_perm "$MODPATH/system/system_ext/etc/selinux/system_ext_mac_permissions.xml" 0 0 0644 u:object_r:mac_perms_file:s0
set_perm "$MODPATH/system/product/overlay/TvRemoteOverlay" 0 0 0755 u:object_r:vendor_overlay_file:s0
set_perm "$MODPATH/system/product/overlay/TvRemoteOverlay/TvRemoteOverlay.apk" 0 0 0644 u:object_r:vendor_overlay_file:s0

# Clear package cache so DroidTvSettings / TwoPanelSettingsOverlay / TvRemoteOverlay changes apply cleanly on first boot
rm -rf /data/system/package_cache/* 2>/dev/null || true
ui_print "- Done. Reboot to activate."
