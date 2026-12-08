# Lektur

Bahan ajar pendamping Bahasa Indonesia kelas XI untuk membaca teks argumentatif melalui Planning, Monitoring, dan Evaluating (PME).

## Menjalankan aplikasi

Gunakan Node dan pnpm sesuai `.mise.toml`.

```sh
pnpm install
pnpm exec tsc --noEmit
pnpm build
```

Server pengembangan Figma Make sudah dikelola oleh lingkungan. Jangan menjalankan server kedua di Make.

## Mengaktifkan penyimpanan Supabase

Frontend memakai `@supabase/supabase-js` dengan Project ID dan anon key publik dari `utils/supabase/info.tsx`. Tidak ada service-role key, Edge Function, atau secret aplikasi.

Jalankan migrasi berikut secara berurutan pada proyek Supabase yang terhubung melalui Dashboard → SQL Editor atau Supabase CLI yang sudah ditautkan:

1. `supabase/migrations/202612060001_lektur.sql`
2. `supabase/migrations/202612060002_answer_keys.sql`

Migrasi membuat:

- `public.lektur_students`: identitas ternormalisasi, sekolah, rombel, progres keseluruhan, dan refleksi akhir.
- `public.lektur_unit_progress`: Planning, Monitoring, jawaban Evaluating, snapshot umpan balik, esai, skor, Refleksi, dan waktu penyelesaian.
- Skema privat `lektur_private`: kunci jawaban, kode staf dalam bentuk hash SHA-256, dan token sesi yang juga disimpan dalam bentuk hash.
- RPC publik terbatas untuk masuk, memulihkan sesi, mengirim aktivitas, keluar, dan membaca dashboard sesuai cakupan.

RLS aktif pada seluruh tabel dan tidak ada kebijakan baca/tulis langsung untuk anon maupun authenticated. Browser hanya mendapat izin menjalankan RPC. RPC `security definer` memvalidasi token, cakupan sekolah, urutan aktivitas, bentuk jawaban, skor, dan penguncian. Anon key memang aman berada di frontend; service-role key tidak digunakan.

## Identitas dan batas keamanan

Siswa dikenali dari hasil normalisasi `sekolah + rombel + nama lengkap`: huruf kecil, spasi tepi dihapus, dan spasi ganda diringkas. Constraint unik database mencegah duplikasi. UUID siswa dibuat oleh PostgreSQL.

Sesuai persyaratan uji coba, siswa tidak memakai akun, NIS, PIN, atau kode rahasia. Konsekuensinya, orang lain yang mengetahui sekolah, rombel, dan nama lengkap dapat mengaku sebagai siswa tersebut. RLS mencegah pembacaan massal dan akses tabel langsung, tetapi **tidak dapat membuktikan identitas siswa tanpa faktor rahasia**. Gunakan hanya untuk uji coba berisiko rendah, batasi data pribadi, dan dapatkan persetujuan institusi/peserta.

Browser hanya menyimpan token sesi tujuh hari di `localStorage`, bukan jawaban atau progres. Login dengan identitas yang sama dari perangkat lain membuat token baru dan memuat progres dari Supabase.

## Akses staf

Kode staf disimpan sebagai hash, tidak sebagai teks biasa. Guru hanya memperoleh baris dari sekolahnya dan dapat memfilter rombel XI-1 sampai XI-6. Peneliti/validator memperoleh seluruh sekolah. Dashboard memuat ulang data setiap 15 detik selama terbuka.

Setelah serah terima, ganti kode dengan nilai acak baru. Contoh rotasi melalui SQL Editor:

```sql
update lektur_private.staff_access
set code_hash = extensions.digest('<KODE-BARU-YANG-KUAT>', 'sha256')
where label = 'Guru SMAN 23 Bandung';
```

## Arsip versi lokal lama

Implementasi baru tidak membaca atau menghapus `lektur.demo.students.v1`. Data lama hanya ada pada browser/origin versi sebelumnya dan tidak mempunyai identitas yang dapat diverifikasi. Ekspor dan rekonsiliasi secara manual sebelum cutover jika arsip tersebut perlu dipertahankan. Jangan mengunggah data siswa melalui Git atau chat.

## Struktur kode

- `src/content`: materi dan soal yang tidak diubah.
- `src/lib/scoring.ts`: referensi penilaian UI; skor permanen dihitung kembali oleh RPC.
- `src/lib/repository.ts`: adapter Supabase Client dan token sesi.
- `src/pages`: landing, siswa, PME, hasil, refleksi, dan dashboard staf.
- `supabase/migrations`: skema RLS/RPC dan seed kunci jawaban.

Untuk pengembangan GitHub, gunakan cabang fitur, jalankan TypeScript dan build, tinjau migrasi, lalu buka pull request. Jangan commit kredensial baru atau ekspor data siswa.
