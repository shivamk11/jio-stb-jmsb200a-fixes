#!/system/bin/sh
# customize.sh — Runs during Magisk module installation
# 1. Installs matching pre-patched system binaries for 24.1.39 / 25.1.9 if present,
#    or falls back cleanly to universal fixes on other firmwares without aborting.
# 2. Auto-fixes an installed MGM (MindTheGapps) Magisk module if present:
#    - Moves GoogleServicesFramework to /product/priv-app/ + merges privapp-permissions
#    - Extracts 32-bit lib/armeabi-v7a/*.so into lib/arm/ for GmsCore, Cast, Katniss, Play Store

BUILD_ID=$(getprop ro.build.display.id)
ui_print "- Detected firmware: $BUILD_ID"

FW=""
case "$BUILD_ID" in
  *24.1.39*) FW="24.1.39" ;;
  *25.1.9*)  FW="25.1.9" ;;
esac

if [ -n "$FW" ] && [ -d "$MODPATH/fw_patches/$FW" ]; then
  ui_print "- Installing patched binaries for $FW..."
  mkdir -p "$MODPATH/system/framework" \
           "$MODPATH/system/priv-app/PackageInstaller" \
           "$MODPATH/system/system_ext/priv-app/DroidTvSettings"

  cp -f "$MODPATH/fw_patches/$FW/services.jar" \
        "$MODPATH/system/framework/services.jar" || abort "! Failed to copy services.jar"
  cp -f "$MODPATH/fw_patches/$FW/PackageInstaller.apk" \
        "$MODPATH/system/priv-app/PackageInstaller/PackageInstaller.apk" || abort "! Failed to copy PackageInstaller.apk"
  cp -f "$MODPATH/fw_patches/$FW/DroidTvSettings.apk" \
        "$MODPATH/system/system_ext/priv-app/DroidTvSettings/DroidTvSettings.apk" || abort "! Failed to copy DroidTvSettings.apk"
else
  ui_print "- No pre-patched system binaries for $BUILD_ID; installing universal fixes only."
  ui_print "- (Optional) Patch your own services.jar/PackageInstaller/DroidTvSettings per docs/smali_patches.md."
  rm -rf "$MODPATH/system/priv-app/PackageInstaller" \
         "$MODPATH/system/system_ext/priv-app/DroidTvSettings"
fi

# Remove unused firmware binaries so zero extra files remain
rm -rf "$MODPATH/fw_patches"

# Auto-fix MGM / MindTheGapps module ONLY if any fix is actually needed
for MGM_DIR in \
  /data/adb/modules/MGM \
  /data/adb/modules_update/MGM \
  /data/adb/modules/MindTheGapps-11-ATV \
  /data/adb/modules_update/MindTheGapps-11-ATV; do
  [ -d "$MGM_DIR/system" ] || continue

  GSF_SRC="$MGM_DIR/system/system_ext/priv-app/GoogleServicesFramework/GoogleServicesFramework.apk"
  GSF_DST_DIR="$MGM_DIR/system/product/priv-app/GoogleServicesFramework"
  SE_XML="$MGM_DIR/system/system_ext/etc/permissions/privapp-permissions-google-se.xml"
  P_XML="$MGM_DIR/system/product/etc/permissions/privapp-permissions-google-p.xml"
  SETUP_DIR="$MGM_DIR/system/product/priv-app/SetupWraithPrebuilt"

  NEED_FIX=0
  [ -f "$GSF_SRC" ] && [ ! -f "$GSF_DST_DIR/GoogleServicesFramework.apk" ] && NEED_FIX=1
  [ -f "$SE_XML" ] && [ -f "$P_XML" ] && ! grep -q 'package="com.google.android.gsf"' "$P_XML" && NEED_FIX=1
  [ -d "$SETUP_DIR" ] && NEED_FIX=1
  for APP in PrebuiltGmsCorePano AndroidMediaShell Katniss Tubesky; do
    if [ -f "$MGM_DIR/system/product/priv-app/$APP/$APP.apk" ] && [ -z "$(ls -A "$MGM_DIR/system/product/priv-app/$APP/lib/arm" 2>/dev/null)" ]; then
      NEED_FIX=1
    fi
  done

  if [ "$NEED_FIX" = "0" ]; then
    ui_print "- GApps module at $MGM_DIR is already fixed; skipping GApps patches."
    continue
  fi

  ui_print "- Found unfixed GApps module at $MGM_DIR; applying needed JMSB200A fixes..."

  # Move GoogleServicesFramework from system_ext/priv-app to product/priv-app
  if [ -f "$GSF_SRC" ] && [ ! -f "$GSF_DST_DIR/GoogleServicesFramework.apk" ]; then
    mkdir -p "$GSF_DST_DIR"
    mv "$GSF_SRC" "$GSF_DST_DIR/GoogleServicesFramework.apk"
    rmdir "$MGM_DIR/system/system_ext/priv-app/GoogleServicesFramework" 2>/dev/null || true
    ui_print "  + Moved GoogleServicesFramework to /product/priv-app"
  fi

  # Merge GSF privapp-permissions into product XML
  if [ -f "$SE_XML" ] && [ -f "$P_XML" ] && ! grep -q 'package="com.google.android.gsf"' "$P_XML"; then
    GSF_BLOCK=$(sed -n '/<privapp-permissions package="com.google.android.gsf">/,/<\/privapp-permissions>/p' "$SE_XML")
    if [ -n "$GSF_BLOCK" ]; then
      awk -v block="$GSF_BLOCK" '/<\/permissions>/ { print block } { print }' "$P_XML" > "${P_XML}.tmp" && \
        mv "${P_XML}.tmp" "$P_XML"
      chmod 644 "$P_XML"
      ui_print "  + Merged GSF privapp-permissions into product XML"
    fi
  fi

  # Extract 32-bit armeabi-v7a .so libs into lib/arm/ for GmsCore, Cast, Katniss, Play Store
  if command -v unzip >/dev/null 2>&1; then
    for APP in PrebuiltGmsCorePano AndroidMediaShell Katniss Tubesky; do
      APP_DIR="$MGM_DIR/system/product/priv-app/$APP"
      APK="$APP_DIR/$APP.apk"
      if [ -f "$APK" ] && [ -z "$(ls -A "$APP_DIR/lib/arm" 2>/dev/null)" ]; then
        mkdir -p "$APP_DIR/lib/arm"
        unzip -oq -j "$APK" "lib/armeabi-v7a/*.so" -d "$APP_DIR/lib/arm/" 2>/dev/null || true
        chmod 755 "$APP_DIR/lib" "$APP_DIR/lib/arm" 2>/dev/null || true
        chmod 644 "$APP_DIR/lib/arm/"*.so 2>/dev/null || true
        ui_print "  + Extracted 32-bit lib/arm/*.so for $APP"
      fi
    done
  fi

  # Strip SetupWraithPrebuilt if present
  if [ -d "$SETUP_DIR" ]; then
    rm -rf "$SETUP_DIR" 2>/dev/null || true
    ui_print "  + Removed SetupWraithPrebuilt"
  fi
done

# Remove legacy split jio-fw-patches module if present (now unified in jio-fixes)
if [ -d /data/adb/modules/jio-fw-patches ]; then
  rm -rf /data/adb/modules/jio-fw-patches
  ui_print "- Removed legacy jio-fw-patches module (unified into jio-fixes)"
fi

# Ensure Zygisk is enabled and PIF flags are set when PlayIntegrityFix is installed
if [ -d /data/adb/modules/playintegrityfix ] || [ -d /data/adb/modules_update/playintegrityfix ]; then
  if command -v magisk >/dev/null 2>&1; then
    magisk --sqlite "INSERT OR REPLACE INTO settings (key, value) VALUES ('zygisk', 1);" 2>/dev/null || true
    ui_print "- Ensured Zygisk=1 for PlayIntegrityFix"
  fi
  if [ -f /data/adb/modules/playintegrityfix/custom.pif.prop ]; then
    sed -i 's/^spoofProvider=0/spoofProvider=1/; s/^spoofVendingFinger=0/spoofVendingFinger=1/' /data/adb/modules/playintegrityfix/custom.pif.prop 2>/dev/null || true
  fi
fi

# Clear package cache so Android re-scans patched system APKs
ui_print "- Clearing package_cache..."
rm -rf /data/system/package_cache/*

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/clear_ram_now.sh" 0 0 0755
set_perm "$MODPATH/system/system_ext/priv-app/FranklinSystemExtras/FranklinSystemExtras.apk" 0 0 0644 u:object_r:system_file:s0
set_perm "$MODPATH/system/system_ext/etc/permissions/privapp-permissions-franklin-extras.xml" 0 0 0644 u:object_r:system_file:s0
set_perm "$MODPATH/system/vendor/etc/media_codecs.xml" 0 0 0644 u:object_r:vendor_configs_file:s0

# Link clear_ram_now.sh where FranklinSystemExtras QuickSettings expects it
mkdir -p /data/adb/modules/jio_stb_optimize
ln -sf /data/adb/modules/jio-fixes/clear_ram_now.sh /data/adb/modules/jio_stb_optimize/clear_ram_now.sh

# Strip SetupWraithPrebuilt from MGM if present (prevents first-boot crash/black screen)
rm -rf /data/adb/modules/MGM/system/product/priv-app/SetupWraithPrebuilt 2>/dev/null || true
