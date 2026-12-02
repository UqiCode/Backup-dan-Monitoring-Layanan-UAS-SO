#!/bin/bash
# ==========================================================
# restore.sh - Memulihkan data dari arsip backup
#
# Pemakaian : ./restore.sh <file_backup.tar.gz> [folder_tujuan]
#
# Exit status:
#   0 = restore berhasil dan terverifikasi
#   1 = gagal (file tidak ada, checksum hilang/tidak cocok, ekstrak gagal)
# ==========================================================

BACKUP_FILE="$1"
RESTORE_DIR="${2:-./restored}"
LOG_FILE="${LOG_FILE:-/tmp/sysguard/restore.log}"

log() {
    local line
    line="$(date '+%Y-%m-%d %H:%M:%S') [$1] $2"
    echo "$line"
    echo "$line" >> "$LOG_FILE" 2>/dev/null
}

validate_input() {
    if [ -z "$BACKUP_FILE" ]; then
        log "ERROR" "Argumen file backup wajib diisi. Pemakaian: restore.sh <file.tar.gz> [tujuan]"
        return 1
    fi
    if [ ! -f "$BACKUP_FILE" ]; then
        log "ERROR" "File backup '$BACKUP_FILE' tidak ditemukan"
        return 1
    fi
    return 0
}

verify_checksum() {
    local sum_file="$BACKUP_FILE.sha256"

    if [ ! -f "$sum_file" ]; then
        log "ERROR" "File checksum '$sum_file' tidak ditemukan. Restore DITOLAK demi keamanan data"
        return 1
    fi

    local current_sum stored_sum
    current_sum=$(sha256sum "$BACKUP_FILE" | awk '{print $1}')
    stored_sum=$(cat "$sum_file")

    if [ "$current_sum" != "$stored_sum" ]; then
        log "ERROR" "Checksum mismatch! Backup mungkin rusak atau diubah. Restore DIBATALKAN"
        return 1
    fi

    log "INFO" "Checksum verified"
    return 0
}

extract_backup() {
    mkdir -p "$RESTORE_DIR"
    if ! tar -xzf "$BACKUP_FILE" -C "$RESTORE_DIR" 2>/tmp/sysguard_tar_err; then
        log "ERROR" "Ekstraksi gagal: $(cat /tmp/sysguard_tar_err 2>/dev/null)"
        return 1
    fi
    return 0
}

verify_restored_content() {
    if [ -z "$(ls -A "$RESTORE_DIR" 2>/dev/null)" ]; then
        log "ERROR" "Folder hasil restore '$RESTORE_DIR' kosong, padahal ekstraksi dilaporkan sukses"
        return 1
    fi
    log "INFO" "Isi hasil restore terverifikasi ada di '$RESTORE_DIR'"
    return 0
}

main() {
    mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null

    validate_input   || exit 1
    verify_checksum  || exit 1
    extract_backup   || exit 1
    verify_restored_content || exit 1

    log "INFO" "Restore completed to $RESTORE_DIR (checksum dan isi terverifikasi)"
    exit 0
}

main
