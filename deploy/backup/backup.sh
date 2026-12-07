#!/bin/sh
# Backup Postgres harian ke Cloudflare R2. Perintah:
#   backup.sh loop          jadwal harian (jam BACKUP_HOUR_UTC:BACKUP_MINUTE_UTC, bawaan 19:00 UTC = 02:00 WIB)
#   backup.sh run           satu kali: pg_dump -> validasi -> unggah -> verifikasi -> retensi
#   backup.sh prune         hanya terapkan retensi (hapus backup lebih tua dari BACKUP_RETENTION_DAYS)
#   backup.sh list          daftar backup di R2 (nama, ukuran, waktu)
#   backup.sh restore-test [kunci]   pulihkan dump (terbaru bila kosong) ke DB SEMENTARA, hitung baris, hapus DB itu
# Rahasia hanya dari env (tidak dicetak). Env: PGHOST PGUSER PGPASSWORD PGDATABASE,
# AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_ENDPOINT AWS_BUCKET_NAME, opsional BACKUP_BUCKET
# BACKUP_PREFIX (bawaan backups/postgres) BACKUP_RETENTION_DAYS (bawaan 14).
set -eu

export AWS_DEFAULT_REGION="${AWS_DEFAULT_REGION:-auto}"
# R2 menolak checksum tambahan yang dikirim AWS CLI v2 terbaru.
export AWS_REQUEST_CHECKSUM_CALCULATION=when_required
export AWS_RESPONSE_CHECKSUM_VALIDATION=when_required

BUCKET="${BACKUP_BUCKET:-${AWS_BUCKET_NAME:-}}"
PREFIX="${BACKUP_PREFIX:-backups/postgres}"
RETENTION_DAYS="${BACKUP_RETENTION_DAYS:-14}"
PGDATABASE="${PGDATABASE:-forem_production}"
export PGDATABASE

log() { echo "[backup $(date -u +%Y-%m-%dT%H:%M:%SZ)] $*"; }

s3() { aws --endpoint-url "$AWS_ENDPOINT" "$@"; }

check_env() {
  for v in AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_ENDPOINT PGPASSWORD; do
    eval "val=\${$v:-}"
    if [ -z "$val" ]; then log "env $v kosong; backup dilewati"; return 1; fi
  done
  [ -n "$BUCKET" ] || { log "bucket kosong; backup dilewati"; return 1; }
}

do_run() {
  check_env || return 1
  ts=$(date -u +%Y%m%dT%H%M%SZ)
  file="/tmp/${PGDATABASE}-${ts}.dump"
  key="${PREFIX}/${PGDATABASE}-${ts}.dump"
  trap 'rm -f "$file"' EXIT
  log "pg_dump mulai"
  pg_dump -Fc -Z 6 -f "$file" "$PGDATABASE"
  pg_restore --list "$file" >/dev/null
  size=$(wc -c < "$file")
  [ "$size" -gt 0 ] || { log "dump kosong"; return 1; }
  log "dump ok: ${size} byte; unggah ke s3://${BUCKET}/${key}"
  s3 s3 cp "$file" "s3://${BUCKET}/${key}" --only-show-errors
  remote=$(s3 s3api head-object --bucket "$BUCKET" --key "$key" --query ContentLength --output text)
  [ "$remote" = "$size" ] || { log "ukuran di R2 ($remote) != lokal ($size)"; return 1; }
  log "terunggah dan terverifikasi (${remote} byte)"
  prune
}

prune() {
  cutoff=$(date -u -d "@$(( $(date +%s) - RETENTION_DAYS * 86400 ))" +%Y-%m-%dT%H:%M:%S)
  s3 s3api list-objects-v2 --bucket "$BUCKET" --prefix "${PREFIX}/" \
    --query 'Contents[].[Key,LastModified]' --output text 2>/dev/null | while read -r k lm; do
    [ -n "$k" ] && [ "$k" != "None" ] || continue
    lm19=$(echo "$lm" | cut -c1-19)
    first=$(printf '%s\n%s\n' "$lm19" "$cutoff" | sort | head -n 1)
    if [ "$lm19" != "$cutoff" ] && [ "$first" = "$lm19" ]; then
      log "retensi ${RETENTION_DAYS} hari: hapus $k"
      s3 s3api delete-object --bucket "$BUCKET" --key "$k" >/dev/null
    fi
  done
}

do_list() {
  check_env || return 1
  s3 s3api list-objects-v2 --bucket "$BUCKET" --prefix "${PREFIX}/" \
    --query 'Contents[].[Key,Size,LastModified]' --output text
}

do_restore_test() {
  check_env || return 1
  key="${1:-}"
  if [ -z "$key" ]; then
    key=$(s3 s3api list-objects-v2 --bucket "$BUCKET" --prefix "${PREFIX}/" \
      --query 'sort_by(Contents,&LastModified)[-1].Key' --output text)
  fi
  [ -n "$key" ] && [ "$key" != "None" ] || { log "tidak ada backup"; return 1; }
  tmpdb="restore_test_$(date -u +%Y%m%d%H%M%S)"
  file="/tmp/restore-test.dump"
  trap 'rm -f "$file"; psql -d postgres -qc "DROP DATABASE IF EXISTS ${tmpdb}" >/dev/null 2>&1 || true' EXIT
  log "unduh $key"
  s3 s3 cp "s3://${BUCKET}/${key}" "$file" --only-show-errors
  log "ukuran dump: $(wc -c < "$file") byte; restore ke DB sementara ${tmpdb} (DB utama tidak disentuh)"
  psql -d postgres -qc "CREATE DATABASE ${tmpdb}"
  pg_restore --no-owner -d "$tmpdb" "$file"
  for t in users articles comments tags pages; do
    printf '%s: ' "$t"; psql -d "$tmpdb" -Atc "SELECT count(*) FROM ${t}"
  done
  log "restore-test sukses; DB sementara dihapus"
}

do_loop() {
  hh="${BACKUP_HOUR_UTC:-19}"; mm="${BACKUP_MINUTE_UTC:-0}"
  log "jadwal harian ${hh}:$(printf %02d "$mm") UTC, retensi ${RETENTION_DAYS} hari, tujuan s3://${BUCKET:-?}/${PREFIX}/"
  while true; do
    now=$(date -u +%s)
    today=$(date -u +%Y-%m-%d)
    next=$(date -u -d "${today} $(printf %02d "$hh"):$(printf %02d "$mm"):00" +%s)
    [ "$next" -gt "$now" ] || next=$(( next + 86400 ))
    log "tidur $(( next - now )) detik sampai backup berikutnya"
    sleep $(( next - now ))
    do_run || log "BACKUP GAGAL (coba lagi besok; jalankan 'run' manual bila perlu)"
  done
}

case "${1:-}" in
  loop) do_loop ;;
  run) do_run ;;
  prune) check_env && prune ;;
  list) do_list ;;
  restore-test) shift; do_restore_test "$@" ;;
  *) echo "pemakaian: backup.sh loop|run|prune|list|restore-test [kunci]"; exit 2 ;;
esac
