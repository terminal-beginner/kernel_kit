#!/system/bin/sh
# Read-only post-boot diagnostics for OnePlus 12R / aston. Run as root.
# No settings, module, partition, or reboot changes are performed.
export LC_ALL=C
section() { printf '\n===== %s =====\n' "$1"; }
value() {
    [ -r "$1" ] || return 0
    printf '%s: ' "$1"
    cat "$1" 2>/dev/null || printf 'unavailable\n'
}
section "KERNEL AND RCU"
uname -r
for x in /sys/kernel/rcu_normal /sys/kernel/rcu_expedited; do value "$x"; done
if [ -r /proc/config.gz ]; then
    zcat /proc/config.gz 2>/dev/null | grep -E '^(CONFIG_(MODVERSIONS|MODULE_FORCE_LOAD|LIST_LRU_DYNAMIC_MEMCG|ARM64_RECLAIM_TLB_BATCH|ZRAM_WRITEBACK|MEMCG_KMEM)=|# CONFIG_(LIST_LRU_DYNAMIC_MEMCG|ARM64_RECLAIM_TLB_BATCH) is not set)'
fi
section "MEMORY AND PRESSURE"
grep -E '^(MemTotal|MemAvailable|SwapTotal|SwapFree|Slab|SReclaimable|SUnreclaim):' /proc/meminfo
for x in /proc/pressure/cpu /proc/pressure/memory /proc/pressure/io /sys/block/zram*/mm_stat /sys/block/zram*/bd_stat /sys/block/zram*/backing_dev; do value "$x"; done
section "CPU GOVERNORS AND IDLE"
for p in /sys/devices/system/cpu/cpufreq/policy*; do
    [ -d "$p" ] || continue
    for x in scaling_governor scaling_min_freq scaling_max_freq; do value "$p/$x"; done
done
for p in /sys/devices/system/cpu/cpu0/cpuidle/state*; do
    [ -d "$p" ] || continue
    for x in name usage time; do value "$p/$x"; done
done
section "UFS RUNTIME PM"
for p in /sys/bus/platform/devices/*ufs* /sys/bus/platform/devices/*ufshc*; do
    [ -d "$p/power" ] || continue
    for x in control runtime_status autosuspend_delay_ms runtime_active_time runtime_suspended_time; do value "$p/power/$x"; done
done
section "TOUCH DRIVER"
for p in /sys/class/input/event*; do
    [ -r "$p/device/name" ] || continue
    n=$(cat "$p/device/name" 2>/dev/null)
    case "$n" in
        *touch*|*Touch*|*goodix*|*Goodix*|*synaptics*|*Synaptics*)
            printf 'input: %s\n' "$n"
            readlink -f "$p/device/device/driver" 2>/dev/null
            readlink -f "$p/device/device/driver/module" 2>/dev/null
            ;;
    esac
done
grep -Ei '^(synaptics|goodix|qts|oplus_bsp_tp)' /proc/modules 2>/dev/null
section "MODULE VERSION DISTRIBUTION"
if command -v modinfo >/dev/null 2>&1; then
    for p in /system_dlkm/lib/modules /vendor_dlkm/lib/modules /vendor/lib/modules /lib/modules; do
        [ -d "$p" ] || continue
        printf '%s\n' "$p"
        find "$p" -type f -name '*.ko' 2>/dev/null | while IFS= read -r f; do
            modinfo -F vermagic "$f" 2>/dev/null | awk 'NF {print $1}'
        done | sort | uniq -c
    done
else
    printf 'modinfo unavailable\n'
fi
section "KERNEL WARNINGS AND NULL POINTER TRACES"
if dmesg >/dev/null 2>&1; then
    # Include surrounding context, not just uninformative Call trace markers.
    dmesg | grep -iE -B 4 -A 16 'unable to handle kernel|NULL pointer dereference|Oops:|BUG:|WARNING:|unknown symbol|disagrees about version|version magic|RCU.*stall|ufs.*(error|timeout|fatal)' | tail -n 350
else
    printf 'dmesg unavailable (root or kernel log restrictions)\n'
fi
section "END (read-only)"
