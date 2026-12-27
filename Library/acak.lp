// Library/acak.lp: bilangan acak yang bisa diulang. Pakai dengan: pakai acak
//
// Urutannya sama persis tiap kali untuk benih yang sama, cocok untuk simulasi dan tes.
// JANGAN dipakai untuk kata sandi, token, atau kunci: hasilnya bisa ditebak.
// (Fungsi bawaan acak() untuk enkripsi tidak terpengaruh modul ini.)

// pembangkit gabungan L'Ecuyer (1988), periode sekitar 2,3 x 10^18
angka _acakS1 = 0
angka _acakS2 = 0

fungsi acakBenih(benih) {
    benih = absolut(lantai(benih))
    _acakS1 = benih % 2147483562 + 1
    _acakS2 = (lantai(benih / 2147483562) + benih * 7919 % 2147483398) % 2147483398 + 1
    // benih berdekatan menghasilkan langkah awal yang mirip; lewati beberapa
    ulang 8 { _acakMaju() }
}

fungsi _acakMaju() {
    _acakS1 = _acakS1 * 40014 % 2147483563
    _acakS2 = _acakS2 * 40692 % 2147483399
    angka z = _acakS1 - _acakS2
    jika z < 1 maka z += 2147483562 akhir
    kembali z
}

fungsi _acakLangkah() {
    // tanpa acakBenih(), benih diambil dari sistem
    jika _acakS1 == 0 atau _acakS1 == kosong maka acakBenih(acakAngka(1, 2147483647) * 1048576 + acakAngka(0, 1048576)) akhir
    kembali _acakMaju()
}

fungsi acakPecahan() {
    // 0 <= x < 1
    kembali (_acakLangkah() - 1) / 2147483562
}

fungsi acakBulat(bawah, atas) {
    // termasuk kedua ujung
    jika atas < bawah maka lempar("acakBulat(): atas lebih kecil dari bawah") akhir
    angka lebar = atas - bawah + 1
    jika lebar > 2147483562 maka
        kembali bawah + ((_acakLangkah() - 1) * 2147483562 + _acakLangkah() - 1) % lebar
    akhir
    // buang sisa di ujung supaya semua nilai punya peluang yang sama
    angka batas = 2147483562 - 2147483562 % lebar
    angka z = _acakLangkah() - 1
    selama z >= batas { z = _acakLangkah() - 1 }
    kembali bawah + z % lebar
}

fungsi acakRentang(bawah, atas) {
    // pecahan di antara bawah dan atas
    kembali bawah + (atas - bawah) * acakPecahan()
}

fungsi acakNormal(rata, simpangan) {
    // sebaran normal, metode Box-Muller
    angka u = 1 - acakPecahan()
    kembali rata + simpangan * akarKuadrat(0 - 2 * log(u)) * kosinus(6.283185307179586 * acakPecahan())
}

fungsi acakPeluang(p) {
    // benar dengan peluang p (0 sampai 1)
    kembali acakPecahan() < p
}

fungsi acakPilih(arr) {
    jika panjang(arr) == 0 maka lempar("acakPilih(): larik kosong") akhir
    kembali arr[acakBulat(0, panjang(arr) - 1)]
}

fungsi acakKocok(arr) {
    // larik baru dengan urutan teracak (Fisher-Yates)
    larik a = salin(arr)
    angka i = panjang(a) - 1
    selama i > 0 {
        angka j = acakBulat(0, i)
        milik t = a[i]
        a[i] = a[j]
        a[j] = t
        i -= 1
    }
    kembali a
}

fungsi acakSampel(arr, k) {
    // k anggota berbeda
    jika k > panjang(arr) maka lempar("acakSampel(): minta " + k + " dari " + panjang(arr) + " anggota") akhir
    kembali potongArray(acakKocok(arr), 0, k)
}
