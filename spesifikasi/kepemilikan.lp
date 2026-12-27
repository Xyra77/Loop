// Rancangan memori tanpa GC: aturan kepemilikan. Belum bisa dijalankan.
// Tujuan: program yang lolos pemeriksaan tidak butuh GC sama sekali, jadi tidak ada jeda dan memorinya
// kembali tepat saat tidak dipakai. Program lama tetap jalan dengan GC sampai dipindahkan.
//
// Prinsip: setiap nilai di heap punya satu pemilik. Saat pemiliknya selesai, nilainya dibebaskan.

// 1. PINDAH DAN PINJAM
// Memberikan larik ke variabel lain memindahkan kepemilikannya. Variabel lama tidak boleh dipakai lagi.

milik a = [1, 2, 3]
milik b = a                  // a pindah ke b
cetak a                      // DITOLAK: a sudah pindah ke b di baris sebelumnya

// Parameter fungsi meminjam, tidak memiliki. Fungsi boleh membaca, tapi tidak boleh menyimpannya
// di tempat yang hidup lebih lama dari pemanggilannya.

fungsi jumlah(daftar) {
    angka s = 0
    untuk x dalam daftar { s += x }
    kembali s
}
cetak jumlah(b)              // b tetap milik pemanggil

// 2. SALIN DENGAN SENGAJA
milik c = salin(b)           // c punya larik sendiri

// 3. DITANDAI PER BERKAS
// Baris pertama `kepemilikan` membuat seluruh berkas diperiksa dengan aturan ini dan dikompilasi tanpa GC.
// Berkas tanpa tanda tetap memakai GC, jadi keduanya bisa dicampur selama pindah tahap.

// CATATAN IMPLEMENTASI
// Percobaan tahap pertama (Desember 2026) membuat loopc sekitar 10% lebih lambat karena pembebasan
//   dilakukan satu per satu. Rencananya: pembebasan dikumpulkan per blok, dan larik sementara di
//   fungsi yang tidak lolos keluar memakai tumpukan (escape analysis sudah ada di compiler).
// Kamus dan objek yang saling menunjuk butuh aturan tambahan; tahap pertama hanya larik dan teks.
// GC di benchmark sekarang hanya 0 sampai 1,2% dari waktu, jadi alasan utamanya jeda dan memori, bukan kecepatan.
