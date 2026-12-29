# OPERATIONAL RUNBOOK — ORDER PROCESSING ENGINE

Semua perintah dijalankan dari folder utama repositori.

## 1. Peta Arsitektur & Inventaris Port

| Layanan | Image / Sumber | Port Internal | Port Eksternal |
|---|---|---|---|
| frontend | order-frontend:<tag> (nginx:alpine) | 80 | 8080 |
| api | order-api:<tag> | 3000 | 3000 |
| worker | order-api:<tag> | - | - |
| postgres | postgres:16-alpine | 5432 | - (internal) |
| redis | redis:7-alpine | 6379 | - (internal) |
| prometheus | prom/prometheus | 9090 | 9090 (localhost) |
| grafana | grafana/grafana | 3000 | 3001 (localhost) |
| alertmanager | prom/alertmanager | 9093 | 9093 (localhost) |
| cadvisor | ghcr.io/google/cadvisor | 8080 | - (internal) |
| node-exporter | prom/node-exporter | 9100 | - (internal) |

Alur: Push/PR → CI & Vitest → DevSecOps Gate → Docker Build → GHCR → CD & Migrasi → Metrics & Alert.

## 2. Prosedur Deployment Standar (Rilis SemVer)

1. Buka Pull Request ke `main`, pastikan CI dan DevSecOps Gate berstatus hijau.
2. Squash and Merge, lalu buat tag: `git tag -a vX.Y.Z -m "chore(release): vX.Y.Z"` dan `git push origin vX.Y.Z`.
3. Pantau workflow **CD Release** dan log migrasi SQL.
4. Pastikan `curl -i http://localhost:3000/healthz/ready` mengembalikan HTTP 200.

## 3. Prosedur Disaster Recovery & Rollback (< 3 Menit)

> DILARANG memakai `docker compose down -v`. Flag `-v` menghapus volume PostgreSQL.

1. Cek versi stabil terakhir: `cat .last_good_release` (contoh: `1.0.0`). Jika file belum ada, gunakan `1.0.0`.
2. Jalankan:
   ```bash
   time IMAGE_TAG=1.0.0 docker compose -f deployments/docker-compose.yml up -d --no-build --no-deps --wait api worker frontend
   ```
   Untuk image dari GHCR, tambahkan `IMAGE_PREFIX=ghcr.io/xrimm/` di depan perintah.
3. Verifikasi: `curl -i http://localhost:3000/healthz/ready` harus HTTP 200.
4. Cek data masih ada: `curl http://localhost:3000/api/v1/orders`.

Catatan: rollback tidak membatalkan migrasi database, jadi migrasi baru harus tetap kompatibel dengan versi lama.

## 4. Panduan Triage Alert (Incident Response)

### HighCpuUtilization (> 80% selama 30 detik)
1. Buka Grafana (http://localhost:3001), bandingkan panel CPU dengan RPS.
2. Cek log: `docker compose -f deployments/docker-compose.yml logs --tail 100 api` (cari `Chaos: Starting CPU stress`).
3. RPS naik wajar: pertimbangkan menambah kapasitas. Muncul setelah rilis baru: rollback (bagian 3).

### HighMemoryHeap (> 850 MB selama 1 menit)
1. Lihat tren panel Memory Heap. Naik terus tanpa turun menandakan leak.
2. Restart: `docker compose -f deployments/docker-compose.yml restart api`.
3. Muncul setelah rilis baru: rollback (bagian 3).

### ApiServiceDown
1. `docker compose -f deployments/docker-compose.yml ps`
2. `docker compose -f deployments/docker-compose.yml logs --tail 100 api postgres redis`
3. `curl -i http://localhost:3000/healthz/ready` untuk melihat dependensi yang DOWN.
4. Jalankan ulang: `docker compose -f deployments/docker-compose.yml up -d api`. Jika tetap gagal, rollback.

## 5. Pencatatan Insiden & Post-Mortem (Blameless)

| Item | Nilai |
|---|---|
| Tanggal pengujian | [isi] |
| Versi yang diuji | 1.1.0 |
| Waktu mulai load test | [jj:mm:dd] |
| Waktu alert FIRING masuk Discord | [jj:mm:dd] |
| MTTD (selisih dua waktu di atas) | [isi] |
| MTTR (waktu `time` rollback sampai HTTP 200) | [isi] |
| Akar penyebab | Simulasi Flash Sale: request `cpu-stress` berturut-turut membuat event loop Node.js (single-thread) penuh. |
| Dampak | [isi: latensi/error yang teramati] |
| Tindakan pencegahan | Pindahkan pekerjaan berat ke worker, batasi endpoint diagnostik di produksi, tambah replika API di belakang load balancer. |
