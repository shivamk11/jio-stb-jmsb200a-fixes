#!/system/bin/sh
# Shared root RAM cleaner for CleanYourTV RAM pill & remote KEY_0 long-press

MODE="${1:-auto}"
_fp_line=$(dumpsys window 2>/dev/null | grep -m1 'mCurrentFocus')
_fp_p=${_fp_line%/*}
_fg="${_fp_p##* }"

_total_kb=$(awk '/MemTotal:/{print $2}' /proc/meminfo 2>/dev/null)
_before_kb=$(awk '/MemAvailable:/{print $2}' /proc/meminfo 2>/dev/null)

# Kill all cached/background Dalvik processes first
am kill-all >/dev/null 2>&1

# Collect 3rd-party packages + known heavy updatable system apps (settings, Play Store, YouTube/Music)
_pkgs=$(pm list packages -3 2>/dev/null | sed 's/^package://')
_extra="com.android.tv.settings com.android.vending com.google.android.videos com.google.android.music"

for _p in $_pkgs $_extra; do
    [ -z "$_p" ] && continue
    [ "$_p" = "$_fg" ] && continue
    case "$_p" in
        com.gathin.tvhome|\
        com.jio.franklin.extras|\
        com.adguard.dnstoggle|\
        com.google.android.apps.mediashell|\
        lt.tvcast.displayreceiver|\
        com.google.android.inputmethod.latin|\
        com.android.inputmethod.latin|\
        com.helper.jioblemic|\
        com.helper.jiokeys|\
        com.topjohnwu.magisk)
            continue
            ;;
    esac
    am force-stop "$_p" >/dev/null 2>&1
done

sync
echo 3 > /proc/sys/vm/drop_caches 2>/dev/null
sleep 0.3

_avail_kb=$(awk '/MemAvailable:/{print $2}' /proc/meminfo 2>/dev/null)
_total_mb=$(( ${_total_kb:-0} / 1024 ))
_before_mb=$(( ${_before_kb:-0} / 1024 ))
_avail_mb=$(( ${_avail_kb:-0} / 1024 ))
_used_mb=$(( _total_mb - _avail_mb ))
[ "$_used_mb" -lt 0 ] && _used_mb=0
_freed_mb=$(( _avail_mb - _before_mb ))
[ "$_freed_mb" -lt 0 ] && _freed_mb=0

am broadcast -n com.gathin.tvhome/.RamClearedReceiver -a com.gathin.tvhome.ACTION_RAM_CLEARED \
    --ei freed_mb "$_freed_mb" --ei avail_mb "$_avail_mb" \
    --ei used_mb "$_used_mb" --ei total_mb "$_total_mb" >/dev/null 2>&1

if [ "$MODE" != "quiet" ] && [ "$_fg" != "com.gathin.tvhome" ]; then
    cmd notification post -S bigtext -t "Background Tasks Cleared" "tv_bg_clear" \
        "Freed ${_freed_mb} MB. Available RAM: ${_avail_mb} MB" >/dev/null 2>&1
fi
