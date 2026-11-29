#!/system/bin/sh
# customize.sh — Runs during Magisk module installation
# Selects the right patched binaries for the installed firmware (24.1.39 or 25.1.9)
# and removes unused firmware files so no extra files remain on the device.

BUILD_ID=$(getprop ro.build.display.id)
ui_print "- Detected firmware: $BUILD_ID"

case "$BUILD_ID" in
  *24.1.39*) FW="24.1.39" ;;
  *25.1.9*)  FW="25.1.9" ;;
  *)
    rm -rf "$MODPATH/fw_patches"
    abort "! Unsupported firmware ($BUILD_ID). Only 24.1.39 and 25.1.9 are supported."
    ;;
esac

if [ -d "$MODPATH/fw_patches/$FW" ]; then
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
  ui_print "- No fw_patches/$FW bundled; using existing system binaries."
fi

# Remove unused firmware binaries so zero extra files remain
rm -rf "$MODPATH/fw_patches"

# Clear package cache so Android re-scans patched system APKs
ui_print "- Clearing package_cache..."
rm -rf /data/system/package_cache/*

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/post-fs-data.sh" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
