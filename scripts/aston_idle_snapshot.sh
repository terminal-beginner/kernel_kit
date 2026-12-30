#!/system/bin/sh
# Read-only snapshots: run before screen-off and after screen-on, on the same boot.
# Usage: sh aston_idle_snapshot.sh > before.txt ; ... ; sh aston_idle_snapshot.sh > after.txt
# Counters are cumulative since boot; compare the two reports, not absolute totals.
export LC_ALL=C
printf 'boot_id='; cat /proc/sys/kernel/random/boot_id
printf 'epoch_seconds='; date +%s
printf 'uptime='; cat /proc/uptime
read_counter() {
    [ -r "$1" ] || return 0
    v=$(cat "$1" 2>/dev/null) || return 0
    [ -n "$v" ] && printf '%s=%s\n' "$1" "$v"
}
for f in /sys/class/power_supply/battery/charge_counter /sys/class/power_supply/battery/capacity /sys/class/power_supply/battery/temp /sys/power/suspend_stats/*; do
    read_counter "$f"
done
for p in /sys/devices/system/cpu/cpu[0-9]*/cpuidle/state*; do
    [ -d "$p" ] || continue
    for f in name time usage; do read_counter "$p/$f"; done
done
for p in /sys/bus/platform/devices/*ufs*/power; do
    [ -d "$p" ] || continue
    for f in control runtime_status runtime_active_time runtime_suspended_time; do read_counter "$p/$f"; done
done
if [ -r /sys/kernel/debug/wakeup_sources ]; then
    printf '\n===== wakeup_sources =====\n'
    cat /sys/kernel/debug/wakeup_sources
fi
