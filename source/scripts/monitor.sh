#!/bin/bash
# ==========================================================
# monitor.sh - Memeriksa status layanan dan kapasitas disk
#
# Pemakaian : ./monitor.sh [nama_layanan] [path_disk]
# Contoh    : ./monitor.sh nginx
#             ./monitor.sh nginx /app/backups
#             DISK_THRESHOLD=1 ./monitor.sh nginx   (simulasi disk penuh)
#
# Exit status:
#   0 = OK        (layanan jalan, disk aman)
#   1 = WARNING   (salah satu bermasalah)
#   2 = CRITICAL  (layanan mati DAN disk melewati batas)
#   3 = input salah (argumen / threshold tidak valid)
# ==========================================================

SERVICE_NAME="${1:-nginx}"
DISK_PATH="${2:-/}"
DISK_THRESHOLD="${DISK_THRESHOLD:-90}"
LOG_FILE="${LOG_FILE:-/tmp/sysguard/monitor.log}"

log() {
    local line
    line="$(date '+%Y-%m-%d %H:%M:%S') [$1] $2"
    echo "$line"
    echo "$line" >> "$LOG_FILE" 2>/dev/null
}

validate_input() {
    if ! [[ "$SERVICE_NAME" =~ ^[a-zA-Z0-9._-]+$ ]]; then
        log "ERROR" "Nama layanan tidak valid: '$SERVICE_NAME'"
        return 1
    fi
    if ! [[ "$DISK_THRESHOLD" =~ ^[0-9]+$ ]] || [ "$DISK_THRESHOLD" -lt 1 ] || [ "$DISK_THRESHOLD" -gt 100 ]; then
        log "ERROR" "DISK_THRESHOLD harus angka 1-100, bukan '$DISK_THRESHOLD'"
        return 1
    fi
    if [ ! -e "$DISK_PATH" ]; then
        log "ERROR" "Path '$DISK_PATH' tidak ditemukan"
        return 1
    fi
    return 0
}

check_service() {
    if systemctl is-active --quiet "$SERVICE_NAME" 2>/dev/null \
       || pgrep -x "$SERVICE_NAME" > /dev/null; then
        log "INFO" "Service '$SERVICE_NAME' is running"
        return 0
    fi
    log "ERROR" "Service '$SERVICE_NAME' is NOT running"
    return 1
}

check_disk() {
    local usage
    usage=$(df -P "$DISK_PATH" 2>/dev/null | awk 'NR==2 {print $5}' | tr -d '%')

    if ! [[ "$usage" =~ ^[0-9]+$ ]]; then
        log "ERROR" "Gagal membaca penggunaan disk untuk '$DISK_PATH'"
        return 1
    fi

    if [ "$usage" -ge "$DISK_THRESHOLD" ]; then
        log "ERROR" "Disk usage ${usage}% on $DISK_PATH exceeds threshold ${DISK_THRESHOLD}%"
        return 1
    fi
    log "INFO" "Disk usage ${usage}% on $DISK_PATH is within safe limit (threshold ${DISK_THRESHOLD}%)"
    return 0
}

main() {
    mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null

    validate_input || exit 3

    check_service; local service_status=$?
    check_disk;    local disk_status=$?

    if [ $service_status -eq 0 ] && [ $disk_status -eq 0 ]; then
        log "INFO" "System health OK";           exit 0
    elif [ $service_status -ne 0 ] && [ $disk_status -ne 0 ]; then
        log "ERROR" "System health CRITICAL";    exit 2
    else
        log "WARNING" "System health WARNING";   exit 1
    fi
}

main
