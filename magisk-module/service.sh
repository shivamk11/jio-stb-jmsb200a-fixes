#!/system/bin/sh
# service.sh — runs after boot_completed, re-applies voice settings
# This ensures voice_recognition_service stays pointed at Katniss
# even if a Jio OTA or system restore resets it.

while [ "$(getprop sys.boot_completed)" != "1" ]; do sleep 1; done
sleep 3

# Voice interaction service (the assistant UI session manager)
settings put secure voice_interaction_service \
  com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService

# Assistant shortcut (same target)
settings put secure assistant \
  com.google.android.katniss/.search.serviceapi.KatnissVoiceInteractionService

# Voice recognition service (the STT engine — DIFFERENT class path from above!)
# This is the most commonly missed setting — without it, mic key still fails.
settings put secure voice_recognition_service \
  com.google.android.katniss/com.google.android.apps.tvsearch.voice.recognition.KatnissRecognitionService
