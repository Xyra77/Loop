// Library/struktur.lp: struktur data. Pakai dengan: pakai struktur
//
// Semua struktur di sini diubah di tempat: petaIsi(p, k, v) mengubah p itu sendiri.
// tipe() mengenalinya sebagai "peta", "himpunan", "tumpukan", "antrean", "antrean_prioritas".

// peta: kamus cepat
// Hash dengan urutan penyisipan terjaga. Isi, ambil, dan hapus rata-rata sekali langkah,
// sedangkan kamusSet()/kamusAmbil() bawaan mencari dari depan satu per satu.
// [tanda, nama, teks, tabel, kunci, nilai, hidup, jumlah]; tabel berisi nomor entri + 1

fungsi _petaBuat(nama) {
    kembali [_tandaObjek(), nama, "<" + nama + ">", [0, 0, 0, 0, 0, 0, 0, 0], [], [], [], 0]
}

fungsi petaBaru() {
    kembali _petaBuat("peta")
}

fungsi _petaKunci(k) {
    // larik sebagai kunci disamakan lewat bentuk teksnya
    jika tipe(k) == "larik" maka kembali "larik:" + k akhir
    kembali k
}

// posisi di tabel: berisi entri kunci k, atau slot kosong pertama.
// _petaCari ada di dalam compiler; ukuran tabel selalu pangkat dua
fungsi _petaPosisi(p, k) {
    larik tabel = p[3]
    larik kunci = p[4]
    larik hidup = p[6]
    kembali _petaCari(tabel, kunci, hidup, k)
}

fungsi _petaSusunUlang(p, ukuran) {
    // buang entri terhapus dan bangun tabel baru
    larik kunci = p[4]
    larik nilai = p[5]
    larik hidup = p[6]
    larik tabel = []
    ulang ukuran { tabel = tambah(tabel, 0) }
    larik k2 = []
    larik v2 = []
    larik h2 = []
    angka i = 0
    selama i < panjang(kunci) {
        jika hidup[i] == 1 maka
            k2 = tambah(k2, kunci[i])
            v2 = tambah(v2, nilai[i])
            h2 = tambah(h2, 1)
            angka s = _sidik(kunci[i]) % ukuran
            selama tabel[s] != 0 { s = (s + 1) % ukuran }
            tabel[s] = panjang(k2)
        akhir
        i += 1
    }
    p[3] = tabel
    p[4] = k2
    p[5] = v2
    p[6] = h2
}

fungsi petaIsi(p, kunci, nilai) {
    milik k = _petaKunci(kunci)
    angka s = _petaPosisi(p, k)
    jika p[3][s] != 0 maka
        p[5][p[3][s] - 1] = nilai
        kembali p
    akhir
    p[4] = _dorong(p[4], k)
    p[5] = _dorong(p[5], nilai)
    p[6] = _dorong(p[6], 1)
    p[3][s] = panjang(p[4])
    p[7] = p[7] + 1
    // tabel dijaga paling banyak dua pertiga penuh
    jika panjang(p[4]) * 3 > panjang(p[3]) * 2 maka
        angka ukuran = 8
        selama ukuran < p[7] * 3 { ukuran = ukuran * 2 }
        _petaSusunUlang(p, ukuran)
    akhir
    kembali p
}

fungsi petaAda(p, kunci) {
    kembali p[3][_petaPosisi(p, _petaKunci(kunci))] != 0
}

fungsi petaAmbil(p, kunci, bawaan) {
    // bawaan boleh dikosongkan; hasilnya kosong bila kunci tidak ada
    angka e = p[3][_petaPosisi(p, _petaKunci(kunci))]
    jika e == 0 maka kembali bawaan akhir
    kembali p[5][e - 1]
}

fungsi petaTambahAngka(p, kunci, delta) {
    // penghitung: mulai dari 0 bila kunci belum ada
    kembali petaIsi(p, kunci, petaAmbil(p, kunci, 0) + delta)
}

fungsi petaHapus(p, kunci) {
    angka e = p[3][_petaPosisi(p, _petaKunci(kunci))]
    jika e == 0 maka kembali salah akhir
    p[6][e - 1] = 0
    p[5][e - 1] = kosong
    p[7] = p[7] - 1
    kembali benar
}

fungsi petaUkuran(p) {
    kembali p[7]
}

fungsi _petaKumpul(p, apa) {
    larik hasil = []
    angka i = 0
    selama i < panjang(p[4]) {
        jika p[6][i] == 1 maka
            jika apa == 0 maka hasil = tambah(hasil, p[4][i]) akhir
            jika apa == 1 maka hasil = tambah(hasil, p[5][i]) akhir
            jika apa == 2 maka hasil = tambah(hasil, [p[4][i], p[5][i]]) akhir
        akhir
        i += 1
    }
    kembali hasil
}

fungsi petaKunci(p) {
    kembali _petaKumpul(p, 0)
}

fungsi petaNilai(p) {
    kembali _petaKumpul(p, 1)
}

fungsi petaPasangan(p) {
    // larik [kunci, nilai], bentuk yang sama dengan kamus bawaan
    kembali _petaKumpul(p, 2)
}

fungsi petaDari(kamus) {
    milik p = petaBaru()
    untuk e dalam kamus { petaIsi(p, e[0], e[1]) }
    kembali p
}

// himpunan
fungsi himpunanBaru(isi) {
    // isi: larik awal, boleh dikosongkan
    milik h = _petaBuat("himpunan")
    untuk x dalam isi { petaIsi(h, x, 1) }
    kembali h
}

fungsi himpunanTambah(h, x) {
    kembali petaIsi(h, x, 1)
}

fungsi himpunanAda(h, x) {
    kembali petaAda(h, x)
}

fungsi himpunanHapus(h, x) {
    kembali petaHapus(h, x)
}

fungsi himpunanUkuran(h) {
    kembali petaUkuran(h)
}

fungsi himpunanLarik(h) {
    kembali petaKunci(h)
}

fungsi himpunanGabung(a, b) {
    milik h = himpunanBaru(petaKunci(a))
    untuk x dalam petaKunci(b) { petaIsi(h, x, 1) }
    kembali h
}

fungsi himpunanIris(a, b) {
    milik h = himpunanBaru([])
    untuk x dalam petaKunci(a) {
        jika petaAda(b, x) maka petaIsi(h, x, 1) akhir
    }
    kembali h
}

fungsi himpunanKurang(a, b) {
    milik h = himpunanBaru([])
    untuk x dalam petaKunci(a) {
        jika tidak petaAda(b, x) maka petaIsi(h, x, 1) akhir
    }
    kembali h
}

// tumpukan (masuk terakhir, keluar pertama)
// [tanda, nama, teks, isi, jumlah]
fungsi tumpukanBaru() {
    kembali [_tandaObjek(), "tumpukan", "<tumpukan>", [], 0]
}

fungsi tumpukanDorong(t, x) {
    jika t[4] < panjang(t[3]) maka
        t[3][t[4]] = x
    selain
        t[3] = _dorong(t[3], x)
    akhir
    t[4] = t[4] + 1
    kembali t
}

fungsi tumpukanAmbil(t) {
    jika t[4] == 0 maka lempar("tumpukanAmbil(): tumpukan kosong") akhir
    t[4] = t[4] - 1
    milik x = t[3][t[4]]
    t[3][t[4]] = kosong
    kembali x
}

fungsi tumpukanIntip(t) {
    jika t[4] == 0 maka lempar("tumpukanIntip(): tumpukan kosong") akhir
    kembali t[3][t[4] - 1]
}

fungsi tumpukanUkuran(t) {
    kembali t[4]
}

// antrean (masuk pertama, keluar pertama)
// cincin: [tanda, nama, teks, isi, kepala, jumlah]
fungsi antreanBaru() {
    kembali [_tandaObjek(), "antrean", "<antrean>", [kosong, kosong, kosong, kosong], 0, 0]
}

fungsi antreanMasuk(q, x) {
    angka kap = panjang(q[3])
    jika q[5] == kap maka
        larik baru = []
        angka i = 0
        selama i < kap {
            baru = tambah(baru, q[3][(q[4] + i) % kap])
            i += 1
        }
        ulang kap { baru = tambah(baru, kosong) }
        q[3] = baru
        q[4] = 0
        kap = kap * 2
    akhir
    q[3][(q[4] + q[5]) % kap] = x
    q[5] = q[5] + 1
    kembali q
}

fungsi antreanKeluar(q) {
    jika q[5] == 0 maka lempar("antreanKeluar(): antrean kosong") akhir
    milik x = q[3][q[4]]
    q[3][q[4]] = kosong
    q[4] = (q[4] + 1) % panjang(q[3])
    q[5] = q[5] - 1
    kembali x
}

fungsi antreanUkuran(q) {
    kembali q[5]
}

// antrean prioritas (angka terkecil keluar dulu)
// heap biner: [tanda, nama, teks, prioritas, nilai, jumlah]
fungsi prioritasBaru() {
    kembali [_tandaObjek(), "antrean_prioritas", "<antrean_prioritas>", [], [], 0]
}

fungsi _prioritasTukar(q, a, b) {
    angka t = q[3][a]
    q[3][a] = q[3][b]
    q[3][b] = t
    milik v = q[4][a]
    q[4][a] = q[4][b]
    q[4][b] = v
}

fungsi prioritasMasuk(q, prioritas, nilai) {
    angka i = q[5]
    jika i < panjang(q[3]) maka
        q[3][i] = prioritas
        q[4][i] = nilai
    selain
        q[3] = _dorong(q[3], prioritas)
        q[4] = _dorong(q[4], nilai)
    akhir
    q[5] = i + 1
    selama i > 0 {
        angka induk = lantai((i - 1) / 2)
        jika q[3][induk] <= q[3][i] maka hentikan akhir
        _prioritasTukar(q, i, induk)
        i = induk
    }
    kembali q
}

fungsi prioritasKeluar(q) {
    // hasil: [prioritas, nilai]
    jika q[5] == 0 maka lempar("prioritasKeluar(): antrean kosong") akhir
    larik hasil = [q[3][0], q[4][0]]
    angka n = q[5] - 1
    q[5] = n
    q[3][0] = q[3][n]
    q[4][0] = q[4][n]
    q[4][n] = kosong
    angka i = 0
    selama benar {
        angka kecil = i
        angka kiri = 2 * i + 1
        jika kiri < n maka
            jika q[3][kiri] < q[3][kecil] maka kecil = kiri akhir
        akhir
        jika kiri + 1 < n maka
            jika q[3][kiri + 1] < q[3][kecil] maka kecil = kiri + 1 akhir
        akhir
        jika kecil == i maka hentikan akhir
        _prioritasTukar(q, i, kecil)
        i = kecil
    }
    kembali hasil
}

fungsi prioritasUkuran(q) {
    kembali q[5]
}

// mengurutkan apa saja
fungsi bandingTeks(a, b) {
    // -1 bila a lebih dulu, 0 bila sama, 1 bila b lebih dulu (urutan byte, jadi "Z" sebelum "a")
    jika tipe(a) != "teks" atau tipe(b) != "teks" maka lempar("bandingTeks() butuh (teks, teks)") akhir
    kembali _banding(a, b)
}

fungsi urutPakai(arr, banding) {
    // banding(a, b) mengembalikan angka: negatif = a dulu, positif = b dulu. Stabil.
    larik a = salin(arr)
    larik b = salin(arr)
    angka n = panjang(a)
    angka lebar = 1
    selama lebar < n {
        angka kiri = 0
        selama kiri < n {
            angka tengah = kiri + lebar
            jika tengah > n maka tengah = n akhir
            angka ujung = kiri + 2 * lebar
            jika ujung > n maka ujung = n akhir
            angka i = kiri
            angka j = tengah
            angka k = kiri
            selama k < ujung {
                angka kanan = 0
                jika i >= tengah maka
                    kanan = 1
                selain
                    jika j < ujung maka
                        jika banding(a[i], a[j]) > 0 maka kanan = 1 akhir
                    akhir
                akhir
                jika kanan == 1 maka
                    b[k] = a[j]
                    j += 1
                selain
                    b[k] = a[i]
                    i += 1
                akhir
                k += 1
            }
            kiri = ujung
        }
        larik t = a
        a = b
        b = t
        lebar = lebar * 2
    }
    kembali a
}

fungsi urutTeks(arr) {
    kembali urutPakai(arr, bandingTeks)
}
