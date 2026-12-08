begin;
insert into lektur_private.answer_keys(unit_index,question_index,kind,option_count,correct_answer,explanation) values
(0,0,'single',4,'["1"]'::jsonb,'Kalimat terakhir paragraf pembuka menyatakan perlunya mengendalikan self-reward, bukan menghapus kebiasaan itu.'),
(0,1,'single',4,'["2"]'::jsonb,'Batang makanan atau pengalaman kuliner paling panjang dan berlabel 42%.'),
(0,2,'single',4,'["0"]'::jsonb,'Pada alasan kedua, penulis menjelaskan bahwa keinginan segera merasa puas dapat mengalahkan pengetahuan tentang menabung, terutama saat lelah atau jenuh.'),
(0,3,'single',4,'["3"]'::jsonb,'Kategori makanan dan barang merupakan pembelian. Grafik tidak mengukur keborosan atau saluran transaksi.'),
(0,4,'check',4,'["0","2","3"]'::jsonb,'Ketiga alternatif disebut langsung di paragraf penutup. Membeli barang melalui aplikasi justru muncul dalam pembahasan kemudahan transaksi.'),
(0,5,'match',3,'["1","2","0"]'::jsonb,'Pernyataan pertama adalah posisi penulis, kedua menerangkan kemudahan pembelian, dan ketiga memberi bukti berupa data.'),
(1,0,'single',4,'["2"]'::jsonb,'Klaim tersebut dinyatakan langsung pada akhir paragraf kedua. Kekuatan klaim perlu dibaca bersama batas kesimpulan pada penutup.'),
(1,1,'single',4,'["0"]'::jsonb,'Infografik memberi label “peserta” pada 46.912. Jumlah penelitian dan usia rata-rata ditampilkan terpisah.'),
(1,2,'single',4,'["3"]'::jsonb,'Paragraf temuan memakai “berkaitan”; paragraf akhir menegaskan sebagian besar penelitian belum menunjukkan sebab-akibat.'),
(1,3,'single',4,'["1"]'::jsonb,'Penulis menerima bahwa istilahnya bukan diagnosis dan buktinya terbatas, lalu mempertahankan saran yang murah dan mudah dicoba.'),
(1,4,'check',4,'["0","2","3"]'::jsonb,'Ketiga langkah disebut di paragraf sebelum sanggahan; penulis justru menyatakan tidak perlu menunggu diagnosis.'),
(1,5,'match',3,'["2","0","1"]'::jsonb,'Tinjauan memberikan bukti penelitian, imbalan instan membantu menjelaskan suatu mekanisme yang diusulkan, dan pernyataan diagnosis membatasi makna istilah.'),
(2,0,'single',4,'["1"]'::jsonb,'Perbedaannya adalah urutan: passion sebagai titik awal pada jalur pertama dan kemungkinan hasil dari latihan pada jalur kedua.'),
(2,1,'single',4,'["2"]'::jsonb,'Contoh barista mengilustrasikan career capital. Contoh itu bukan pengukuran jumlah pekerja atau jaminan pendapatan.'),
(2,2,'single',4,'["0"]'::jsonb,'Penulis mengakui bahwa kegiatan yang disukai mengingatkan kita pada rasa bergairah, tetapi mengatakan pekerjaan yang belum dicintai dapat menjadi tempat passion tumbuh.'),
(2,3,'single',4,'["3"]'::jsonb,'Pengalaman makin lihai bermain menjelaskan kemungkinan minat tumbuh dari kemajuan. Analogi tersebut tidak membuktikan bahwa hasilnya universal.'),
(2,4,'check',4,'["0","1","3"]'::jsonb,'Tiga kondisi disebut pada alasan kedua. Menyukai pekerjaan dari awal muncul dalam pandangan berlawanan, bukan sebagai syarat yang diajukan penulis.'),
(2,5,'match',3,'["2","1","0"]'::jsonb,'Gagasan pertama adalah tesis, kedua mengungkap keberatan, dan ketiga menjawab keberatan tanpa menjanjikan hasil yang pasti.');
commit;
