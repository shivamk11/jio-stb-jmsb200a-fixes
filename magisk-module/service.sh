#!/system/bin/sh
# service.sh — runs after boot_completed, applies and persists all core Android TV fixes

while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 1; done
sleep 3

# 1. Provisioning flags (Home key fix)
settings put secure user_setup_complete 1
settings put global device_provisioned 1
settings put secure tv_user_setup_complete 1

# 2. Voice services (Mic/Voice key fix)
settings put secure voice_interaction_service \
  com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService
settings put secure assistant \
  com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService
settings put secure voice_recognition_service \
  com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService

# 3. Inactivity timer disable via settings
settings put global jio_inactivity_config \
  '{"inactivity_status_modified_time":1420050614948,"inactivity_status":false,"inactivity_window_timeout":0}'
settings put global jio_inactivity_dismiss 1

# 4. Package state enforcement (only toggle if needed)
DISABLED=$(pm list packages -d 2>/dev/null)

for pkg in com.android.app.jio.voiceassist com.jiostb.inactivitytimer; do
  if ! echo "$DISABLED" | grep -q "^package:${pkg}$"; then
    pm disable-user --user 0 "$pkg" 2>/dev/null || true
    am force-stop "$pkg" 2>/dev/null || true
  fi
done

for pkg in \
  com.jio.doubletaphome.overlay \
  com.jio.overlay.common \
  com.jio.remote.btserver \
  com.jio.sdk \
  com.jio.stb.bluetooth.profile.overlay \
  com.jio.stb.rcuupdate \
  com.jio.stb.settings.provider.overlay \
  com.jio.tvsettings.overlay \
  com.rjil.jiostbsetting
do
  if echo "$DISABLED" | grep -q "^package:${pkg}$"; then
    pm enable "$pkg" 2>/dev/null || true
  fi
done
