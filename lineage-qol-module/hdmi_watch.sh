#!/system/bin/sh
# Lightweight watcher for:
#  1) HDMI HPD hotplug -> register/unregister HDMI Out (0x400) for Dolby Digital+ / Atmos
#  2) Sleep -> Wake transition -> let systemcontrol finish HDCP 2.2 first; ONLY restart
#     hdcp_tx22 cleanly if missing, duplicated, or wedged on mailbox errors. Never write
#     hdcp_mode while hdcp_tx22 is running, and use printf (no trailing newline).

MODDIR=/data/adb/modules/jmsb200a-lineage-qol
LAST_HPD=""
LAST_WAKE="Awake"

set_hdmi_audio() {
  state="$1"
  CLASSPATH="$MODDIR/hdmi_plug.jar" /system/bin/app_process / HdmiPlug "$state" >/dev/null 2>&1 || true
  if [ "$state" = "1" ]; then
    cmd media_session volume --stream 3 --set 15 >/dev/null 2>&1 || true
  fi
}

restart_hdcp_if_needed() {
  # Give systemcontrol time to re-init HDCP 2.2 itself after wake
  sleep 5
  PID_CNT=$(pgrep -x hdcp_tx22 2>/dev/null | wc -l | tr -d " ")
  BAD_LOG=$(logcat -d -t 80 2>/dev/null | grep -c "esm_host_lib_mailbox.c/157")
  MODE=$(cat /sys/class/amhdmitx/amhdmitx0/hdcp_mode 2>/dev/null | tr -d "\r\n ")
  if [ "$PID_CNT" = "1" ] && [ "$BAD_LOG" = "0" ] && [ "$MODE" = "22" ]; then
    return 0
  fi
  stop hdcp_tx22 >/dev/null 2>&1 || true
  killall -9 hdcp_tx22 >/dev/null 2>&1 || true
  i=0
  while [ "$i" -lt 10 ]; do
    pgrep -x hdcp_tx22 >/dev/null 2>&1 || break
    sleep 0.2
    i=$((i + 1))
  done
  printf '0' > /sys/class/amhdmitx/amhdmitx0/hdcp_mode 2>/dev/null || true
  echo -1 > /sys/class/amhdmitx/amhdmitx0/avmute 2>/dev/null || true
  echo 0 > /sys/class/amhdmitx/amhdmitx0/phy 2>/dev/null || true
  sleep 1
  echo 1 > /sys/class/amhdmitx/amhdmitx0/phy 2>/dev/null || true
  sleep 10
  printf '2' > /sys/class/amhdmitx/amhdmitx0/hdcp_mode 2>/dev/null || true
  sleep 0.5
  start hdcp_tx22 >/dev/null 2>&1 || true
}

while true; do
  CUR_HPD=$(cat /sys/class/amhdmitx/amhdmitx0/hpd_state 2>/dev/null | tr -d "\r\n ")
  if [ -n "$CUR_HPD" ] && [ "$CUR_HPD" != "$LAST_HPD" ]; then
    if [ "$CUR_HPD" = "1" ]; then
      set_hdmi_audio 1
    elif [ "$CUR_HPD" = "0" ] && [ -n "$LAST_HPD" ]; then
      set_hdmi_audio 0
    fi
    LAST_HPD="$CUR_HPD"
  fi

  CUR_WAKE=$(dumpsys power 2>/dev/null | sed -n "s/.*mWakefulness=\([A-Za-z]*\).*/\1/p" | head -n 1)
  if [ -n "$CUR_WAKE" ]; then
    if [ "$LAST_WAKE" != "Awake" ] && [ "$CUR_WAKE" = "Awake" ]; then
      restart_hdcp_if_needed
      [ "$CUR_HPD" = "1" ] && set_hdmi_audio 1
    fi
    LAST_WAKE="$CUR_WAKE"
  fi

  sleep 3
done
