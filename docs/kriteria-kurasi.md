# Kriteria Kurasi

Dokumen kerja untuk tim redaksi (F8). Kurasi dilakukan manusia; tidak ada penandaan otomatis (otomatisasi Pilihan menunggu F11). Ringkasan publik tersedia sebagai halaman DRAFT `/kriteria-kurasi` (dibuat saat `opini:curation:enable`).

## Tiga label
| Label | Arti | Aturan |
| :--- | :--- | :--- |
| **Pilihan** | Layak direkomendasikan | `Article#featured` bawaan Forem. Tab "Pilihan" di beranda tetap. |
| **Artikel Utama** | Yang terbaik dari Pilihan | Hanya dari tulisan Pilihan. Maksimal 5 aktif; bila penuh, yang tertua turun otomatis (tetap Pilihan). Mencabut Pilihan mencabut Utama. |
| **Diangkat Kembali** | Tulisan lawas yang kembali relevan | Terbit minimal 30 hari lalu. Maksimal 4 tampil di beranda (terbaru diangkat dulu). Tidak mengubah tanggal terbit dan tidak menimpa urutan Pilihan. |

## Kriteria
**Pilihan**: aktual dan faktual; utuh (bukan draf kasar); sumber jelas (data, kutipan, dan gambar); bahasa santun dan tidak melanggar Pedoman Komunitas.

**Artikel Utama**: yang terbaik dari tulisan Pilihan; argumen kuat; orisinal (bukan rangkuman biasa); relevan bagi pembaca luas saat ini.

**Diangkat Kembali**: tulisan lawas yang kembali relevan dengan isu terkini; masih akurat (periksa data yang mungkin kedaluwarsa); tambahkan konteks bila perlu lewat penulis.

## Siapa yang boleh
Admin, super admin, dan super moderator (slot bersifat situs). Moderator kanal tidak mengubah Utama/Diangkat.

## Cara
Panel "Kurasi" di panel moderasi artikel; daftar aktif dan tombol cabut di `/mod/kurasi`. Siapa dan kapan tercatat di tabel `opini_article_curations` (`*_by_id`) dan log Rails (`[opini:curation]`).
