// Library/tensor.lp: tensor dengan autograd, lapisan deep learning, dan optimizer. Pakai dengan: pakai tensor
//
// Tensor adalah larik angka berdimensi 1 sampai 4 di memori mentah, jadi hitungannya secepat kode C.
// Yang dipegang program hanya tanda pengenal: alamat memorinya disimpan di daftar milik pustaka, sehingga
// tensor yang diubah, dipalsukan, atau sudah dibebaskan ditolak dengan galat, bukan merusak memori.
//
//   milik x = tensorDariLarik([[1, 2], [3, 4]])
//   milik w = tensorParam(tensorAcak([2, 3], 0.1))   // ikut dilatih
//   milik y = tensorRelu(tensorMatmul(x, w))
//   milik rugi = tensorRerata(y)
//   tensorMundur(rugi)                               // isi gradien semua parameter
//   cetak tensorLarik(tensorGrad(w))
//   tensorBersihkan()                                // bebaskan tensor antara dari langkah ini
//
// Tensor tidak diurus GC. Bebaskan sendiri dengan tensorBebas(), atau biarkan tensorBersihkan() membebaskan
// semua hasil antara sejak pembersihan terakhir (parameter dan tensor yang dibuat langsung tidak ikut).
pakai acak

// daftar tensor
//
// Satu baris daftar = 12 angka64: alamat, banyak elemen, ukuran elemen (8 mengambang64, 1 angka8, 0 kosong),
// banyak dimensi, 4 ukuran dimensi, generasi, nomor gradien, bendera, generasi gradien.
// Bendera: 1 butuh gradien, 2 parameter, 4 hasil antara (dibebaskan tensorBersihkan).

angka64 _tsTabel = 0
angka64 _tsKap = 0
angka64 _tsCari = 1
angka64 _tsHidup = 0
angka64 _tsBuf = 0
larik _tsPita = []
larik _tsAntara = []
angka _tsRekamAktif = 1

tak_aman fungsi _tsSiapkan() {
    jika _tsTabel != 0 maka kembali 0 akhir
    penunjuk<angka64> t = alokasi(1024 * 96)
    _tsTabel = alamat(t)
    _tsKap = 1024
    penunjuk<angka64> b = alokasi(256)
    _tsBuf = alamat(b)
    kembali 0
}

tak_aman fungsi _tsSlot() -> angka64 {
    _tsSiapkan()
    penunjuk<angka64> tb = _tsTabel
    angka64 i = _tsCari
    angka64 n = 0
    selama n < _tsKap {
        jika i >= _tsKap maka i = 1 akhir
        jika tb[i * 12 + 2] == 0 maka
            _tsCari = i + 1
            kembali i
        akhir
        i += 1
        n += 1
    }
    // penuh: gandakan daftarnya
    angka64 baru = _tsKap * 2
    jika baru > 16777216 maka lempar("tensor: terlalu banyak tensor hidup; bebaskan dengan tensorBebas() atau tensorBersihkan()") akhir
    penunjuk<angka64> t1 = alokasi(baru * 96)
    angka64 j = 0
    selama j < _tsKap * 12 {
        t1[j] = tb[j]
        j += 1
    }
    bebas(tb)
    _tsTabel = alamat(t1)
    i = _tsKap
    _tsKap = baru
    _tsCari = i + 1
    kembali i
}

fungsi _tsTeksBentuk(b) {
    teks s = ""
    untuk x dalam b {
        jika s != "" maka s = s + "x" akhir
        s = s + keTeks(x)
    }
    kembali s
}

// tensor baru berisi nol; jenis 8 = mengambang64, 1 = angka8
fungsi _tsBaru(bentuk, jenis, nama) {
    jika tipe(bentuk) == "angka" maka bentuk = [bentuk] akhir
    jika tipe(bentuk) != "larik" atau panjang(bentuk) < 1 atau panjang(bentuk) > 4 maka lempar(nama + ": bentuk harus larik 1 sampai 4 ukuran") akhir
    angka n = 1
    untuk d dalam bentuk {
        jika tipe(d) != "angka" atau d != lantai(d) atau d < 1 atau d > 1073741824 maka lempar(nama + ": ukuran dimensi harus bilangan bulat 1 sampai 2^30") akhir
        n = n * d
    }
    jika n * jenis > 17179869184 maka lempar(nama + ": tensor lebih dari 16 GB") akhir
    angka d0 = bentuk[0]
    angka d1 = 1
    angka d2 = 1
    angka d3 = 1
    jika panjang(bentuk) > 1 maka d1 = bentuk[1] akhir
    jika panjang(bentuk) > 2 maka d2 = bentuk[2] akhir
    jika panjang(bentuk) > 3 maka d3 = bentuk[3] akhir
    angka nd = panjang(bentuk)
    angka id = 0
    angka gen = 0
    mentah {
        angka64 nn = n
        angka64 uk = jenis
        penunjuk<angka8> p = alokasi(nn * uk + 8)
        angka64 s = _tsSlot()
        penunjuk<angka64> tb = _tsTabel
        angka64 e = s * 12
        tb[e] = alamat(p)
        tb[e + 1] = nn
        tb[e + 2] = uk
        angka64 a3 = nd
        angka64 a4 = d0
        angka64 a5 = d1
        angka64 a6 = d2
        angka64 a7 = d3
        tb[e + 3] = a3
        tb[e + 4] = a4
        tb[e + 5] = a5
        tb[e + 6] = a6
        tb[e + 7] = a7
        tb[e + 8] = tb[e + 8] + 1
        tb[e + 9] = 0
        tb[e + 10] = 0
        tb[e + 11] = 0
        _tsHidup = _tsHidup + 1
        angka64 g = tb[e + 8]
        id = s
        gen = g
    }
    teks jenisTeks = ""
    jika jenis == 1 maka jenisTeks = " angka8" akhir
    kembali [_tandaObjek(), "tensor", "[Tensor " + _tsTeksBentuk(bentuk) + jenisTeks + "]", id, gen]
}

// isi baris daftar yang sudah diperiksa: [alamat, n, jenis, ndim, bentuk, bendera, nomor]
fungsi _tsInfo(t, nama) {
    jika tipe(t) != "tensor" maka lempar(nama + ": butuh tensor") akhir
    milik id = t[3]
    milik gen = t[4]
    jika tipe(id) != "angka" atau tipe(gen) != "angka" atau id != lantai(id) atau id < 1 maka lempar(nama + ": tensor rusak") akhir
    angka a = 0
    angka n = 0
    angka jenis = 0
    angka nd = 0
    angka d0 = 0
    angka d1 = 0
    angka d2 = 0
    angka d3 = 0
    angka bendera = 0
    angka g2 = 0
    mentah {
        angka64 s = id
        jika s >= _tsKap maka lempar(nama + ": tensor rusak") akhir
        penunjuk<angka64> tb = _tsTabel
        angka64 e = s * 12
        angka64 gg = gen
        jika tb[e + 2] == 0 atau tb[e + 8] != gg maka lempar(nama + ": tensor sudah dibebaskan") akhir
        angka64 v0 = tb[e]
        angka64 v1 = tb[e + 1]
        angka64 v2 = tb[e + 2]
        angka64 v3 = tb[e + 3]
        angka64 v4 = tb[e + 4]
        angka64 v5 = tb[e + 5]
        angka64 v6 = tb[e + 6]
        angka64 v7 = tb[e + 7]
        angka64 v10 = tb[e + 10]
        a = v0
        n = v1
        jenis = v2
        nd = v3
        d0 = v4
        d1 = v5
        d2 = v6
        d3 = v7
        bendera = v10
    }
    larik bentuk = [d0]
    jika nd > 1 maka bentuk = _dorong(bentuk, d1) akhir
    jika nd > 2 maka bentuk = _dorong(bentuk, d2) akhir
    jika nd > 3 maka bentuk = _dorong(bentuk, d3) akhir
    kembali [a, n, jenis, nd, bentuk, bendera, id]
}

fungsi _tsF64(t, nama) {
    larik i = _tsInfo(t, nama)
    jika i[2] != 8 maka lempar(nama + ": butuh tensor mengambang64 (ubah dulu dengan tensorKeMengambang())") akhir
    kembali i
}

fungsi _tsBendera(t, tambahan) {
    angka id = t[3]
    mentah {
        angka64 s = id
        angka64 b = tambahan
        penunjuk<angka64> tb = _tsTabel
        tb[s * 12 + 10] = bitOR(tb[s * 12 + 10], b)
    }
}

fungsi tensorBebas(t) {
    // kembalikan memori tensor dan gradiennya; memakai tensor ini lagi menimbulkan galat
    larik i = _tsInfo(t, "tensorBebas()")
    angka id = i[6]
    mentah {
        angka64 s = id
        penunjuk<angka64> tb = _tsTabel
        angka64 e = s * 12
        angka64 g = tb[e + 9]
        jika g != 0 dan tb[g * 12 + 2] != 0 dan tb[g * 12 + 8] == tb[e + 11] maka
            penunjuk<angka8> pg = tb[g * 12]
            bebas(pg)
            tb[g * 12] = 0
            tb[g * 12 + 2] = 0
            tb[g * 12 + 8] = tb[g * 12 + 8] + 1
            _tsHidup = _tsHidup - 1
        akhir
        penunjuk<angka8> p = tb[e]
        bebas(p)
        tb[e] = 0
        tb[e + 2] = 0
        tb[e + 8] = tb[e + 8] + 1
        tb[e + 9] = 0
        tb[e + 10] = 0
        _tsHidup = _tsHidup - 1
        jika s < _tsCari maka _tsCari = s akhir
    }
}

fungsi tensorHidup() {
    // banyak tensor yang belum dibebaskan, untuk mencari kebocoran memori
    angka h = 0
    mentah {
        angka64 v = _tsHidup
        h = v
    }
    kembali h
}

// membuat dan membaca

fungsi tensorBuat(bentuk) {
    // tensor mengambang64 berisi nol, mis. tensorBuat([2, 3])
    kembali _tsBaru(bentuk, 8, "tensorBuat()")
}

fungsi tensorBuat8(bentuk) {
    // tensor angka8 (0..255) berisi nol, untuk gambar
    kembali _tsBaru(bentuk, 1, "tensorBuat8()")
}

fungsi tensorBentuk(t) {
    kembali _tsInfo(t, "tensorBentuk()")[4]
}

fungsi tensorUkuran(t) {
    // banyak elemen
    kembali _tsInfo(t, "tensorUkuran()")[1]
}

fungsi tensorJenis(t) {
    // "mengambang64" atau "angka8"
    jika _tsInfo(t, "tensorJenis()")[2] == 1 maka kembali "angka8" akhir
    kembali "mengambang64"
}

fungsi _tsDatar(x, h) {
    // larik bersarang menjadi daftar angka datar
    untuk v dalam x {
        jika tipe(v) == "larik" maka h = _tsDatar(v, h)
        selain
            jika tipe(v) != "angka" maka lempar("tensorDariLarik(): isinya harus angka") akhir
            h = _dorong(h, v)
        akhir
    }
    kembali h
}

fungsi _tsBentukLarik(x) {
    larik b = []
    milik k = x
    selama tipe(k) == "larik" {
        jika panjang(k) == 0 maka lempar("tensorDariLarik(): larik kosong") akhir
        b = _dorong(b, panjang(k))
        k = k[0]
    }
    kembali b
}

fungsi tensorIsi(t, nilai) {
    // isi tensor dari larik (datar atau bersarang) yang banyak isinya sama
    larik i = _tsInfo(t, "tensorIsi()")
    larik d = _tsDatar(nilai, [])
    jika panjang(d) != i[1] maka lempar("tensorIsi(): butuh " + i[1] + " nilai, dapat " + panjang(d)) akhir
    angka a = i[0]
    jika i[2] == 1 maka
        untuk v dalam d {
            jika v != lantai(v) atau v < 0 atau v > 255 maka lempar("tensorIsi(): tensor angka8 hanya menerima 0 sampai 255") akhir
        }
        mentah {
            angka64 aa = a
            penunjuk<angka8> p = aa
            angka64 k = 0
            untuk v8 dalam d {
                angka64 b8 = v8
                p[k] = b8
                k += 1
            }
        }
    selain
        mentah {
            angka64 af = a
            penunjuk<mengambang64> pf = af
            angka64 kf = 0
            untuk v dalam d {
                mengambang64 f = v
                pf[kf] = f
                kf += 1
            }
        }
    akhir
    kembali t
}

fungsi tensorDariLarik(x) {
    // [[1, 2], [3, 4]] menjadi tensor 2x2
    jika tipe(x) == "angka" maka x = [x] akhir
    larik b = _tsBentukLarik(x)
    jika panjang(b) > 4 maka lempar("tensorDariLarik(): paling banyak 4 dimensi") akhir
    milik t = tensorBuat(b)
    tensorIsi(t, x)
    kembali t
}

fungsi tensorPenuh(bentuk, nilai) {
    // semua elemen bernilai sama
    milik t = tensorBuat(bentuk)
    larik i = _tsInfo(t, "tensorPenuh()")
    angka a = i[0]
    angka n = i[1]
    mentah {
        angka64 aa = a
        angka64 nn = n
        mengambang64 v = nilai
        penunjuk<mengambang64> p = aa
        angka64 k = 0
        selama k < nn {
            p[k] = v
            k += 1
        }
    }
    kembali t
}

fungsi tensorAcak(bentuk, simpang) {
    // sebaran normal rata-rata 0; ikut acakBenih() dari pakai acak supaya bisa diulang
    milik t = tensorBuat(bentuk)
    larik i = _tsInfo(t, "tensorAcak()")
    larik v = []
    ulang i[1] { v = _dorong(v, acakNormal(0, simpang)) }
    kembali tensorIsi(t, v)
}

fungsi tensorAcakSeragam(bentuk, bawah, atas) {
    milik t = tensorBuat(bentuk)
    larik i = _tsInfo(t, "tensorAcakSeragam()")
    larik v = []
    ulang i[1] { v = _dorong(v, acakRentang(bawah, atas)) }
    kembali tensorIsi(t, v)
}

fungsi tensorDatar(t) {
    // semua elemen sebagai larik datar
    larik i = _tsInfo(t, "tensorDatar()")
    angka a = i[0]
    angka n = i[1]
    jika i[2] == 1 maka
        mentah {
            angka64 aa = a
            angka64 nn = n
            penunjuk<angka8> p = aa
            kembali bungkusLarik(p, nn)
        }
    akhir
    mentah {
        angka64 af = a
        angka64 nf = n
        penunjuk<mengambang64> pf = af
        kembali bungkusLarik(pf, nf)
    }
}

fungsi _tsLipat(d, bentuk, mulai, dim) {
    jika dim == panjang(bentuk) - 1 maka
        larik h = []
        angka k = 0
        selama k < bentuk[dim] {
            h = _dorong(h, d[mulai + k])
            k += 1
        }
        kembali h
    akhir
    angka langkah = 1
    angka j = dim + 1
    selama j < panjang(bentuk) {
        langkah = langkah * bentuk[j]
        j += 1
    }
    larik h2 = []
    angka k2 = 0
    selama k2 < bentuk[dim] {
        h2 = _dorong(h2, _tsLipat(d, bentuk, mulai + k2 * langkah, dim + 1))
        k2 += 1
    }
    kembali h2
}

fungsi tensorLarik(t) {
    // isi tensor sebagai larik bersarang sesuai bentuknya
    kembali _tsLipat(tensorDatar(t), tensorBentuk(t), 0, 0)
}

fungsi tensorAmbil(t, k) {
    // elemen ke-k (urutan datar)
    larik i = _tsInfo(t, "tensorAmbil()")
    jika tipe(k) != "angka" atau k != lantai(k) atau k < 0 atau k >= i[1] maka lempar("tensorAmbil(): indeks di luar tensor") akhir
    angka a = i[0]
    jika i[2] == 1 maka
        mentah {
            angka64 aa = a
            angka64 kk = k
            penunjuk<angka8> p = aa
            angka64 v8 = p[kk]
            angka h8 = v8
            kembali h8
        }
    akhir
    mentah {
        angka64 af = a
        angka64 kf = k
        penunjuk<mengambang64> pf = af
        mengambang64 v = pf[kf]
        angka h = v
        kembali h
    }
}

fungsi tensorTulis(t, k, nilai) {
    larik i = _tsInfo(t, "tensorTulis()")
    jika tipe(k) != "angka" atau k != lantai(k) atau k < 0 atau k >= i[1] maka lempar("tensorTulis(): indeks di luar tensor") akhir
    jika tipe(nilai) != "angka" maka lempar("tensorTulis(): nilai harus angka") akhir
    angka a = i[0]
    jika i[2] == 1 maka
        jika nilai != lantai(nilai) atau nilai < 0 atau nilai > 255 maka lempar("tensorTulis(): tensor angka8 hanya menerima 0 sampai 255") akhir
        mentah {
            angka64 aa = a
            angka64 kk = k
            angka64 v8 = nilai
            penunjuk<angka8> p = aa
            p[kk] = v8
        }
        kembali kosong
    akhir
    mentah {
        angka64 af = a
        angka64 kf = k
        mengambang64 vf = nilai
        penunjuk<mengambang64> pf = af
        pf[kf] = vf
    }
}

fungsi tensorSalin(t) {
    // tensor baru dengan isi sama (tanpa gradien)
    larik i = _tsInfo(t, "tensorSalin()")
    milik h = _tsBaru(i[4], i[2], "tensorSalin()")
    _tsSalinIsi(i, _tsInfo(h, "tensorSalin()"))
    kembali h
}

fungsi _tsSalinIsi(dari_, ke) {
    angka a = dari_[0]
    angka b = ke[0]
    angka n = dari_[1] * dari_[2]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 nn = n
        penunjuk<angka8> p = aa
        penunjuk<angka8> q = bb
        angka64 k = 0
        selama k < nn {
            q[k] = p[k]
            k += 1
        }
    }
}

fungsi tensorKeMengambang(t, skala) {
    // tensor angka8 menjadi mengambang64, tiap nilai dikali skala (mis. 1 / 255.0)
    larik i = _tsInfo(t, "tensorKeMengambang()")
    jika skala == kosong maka skala = 1 akhir
    milik h = tensorBuat(i[4])
    larik j = _tsInfo(h, "tensorKeMengambang()")
    angka a = i[0]
    angka b = j[0]
    angka n = i[1]
    angka uk = i[2]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 nn = n
        mengambang64 s = skala
        penunjuk<mengambang64> q = bb
        angka64 k = 0
        jika uk == 1 maka
            penunjuk<angka8> p = aa
            selama k < nn {
                q[k] = mengambang64(p[k]) * s
                k += 1
            }
        selain
            penunjuk<mengambang64> pf = aa
            selama k < nn {
                q[k] = pf[k] * s
                k += 1
            }
        akhir
    }
    kembali h
}

fungsi tensorKeAngka8(t, skala) {
    // mengambang64 menjadi angka8: dikali skala, dibulatkan, dan dijepit ke 0..255
    larik i = _tsF64(t, "tensorKeAngka8()")
    jika skala == kosong maka skala = 1 akhir
    milik h = tensorBuat8(i[4])
    angka a = i[0]
    angka b = _tsInfo(h, "tensorKeAngka8()")[0]
    angka n = i[1]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 nn = n
        mengambang64 s = skala
        penunjuk<mengambang64> p = aa
        penunjuk<angka8> q = bb
        angka64 k = 0
        selama k < nn {
            mengambang64 v = p[k] * s + 0.5
            angka64 r = 0
            jika v >= 255.0 maka r = 255
            selain jika v > 0.0 maka r = angka64(v) akhir
            akhir
            q[k] = r
            k += 1
        }
    }
    kembali h
}

// matematika dasar di mentah

tak_aman fungsi _tsExp(mengambang64 x) -> mengambang64 {
    jika x > 709.0 maka x = 709.0 akhir
    jika x < 0.0 - 708.0 maka kembali 0.0 akhir
    mengambang64 t = x * 1.4426950408889634
    angka64 k = 0
    jika t >= 0.0 maka
        k = angka64(t + 0.5)
    selain
        k = angka64(t - 0.5)
    akhir
    mengambang64 r = x - mengambang64(k) * 0.6931471805599453
    mengambang64 s = 1.0 + r * (1.0 + r * (0.5 + r * (0.16666666666666666 + r * (0.041666666666666664 + r * (0.008333333333333333 + r * (0.001388888888888889 + r * (0.0001984126984126984 + r * (0.0000248015873015873 + r * (0.0000027557319223985893 + r * (0.0000002755731922398589 + r * 0.00000002505210838544172))))))))))
    penunjuk<angka64> pb = _tsBuf
    penunjuk<mengambang64> pf = _tsBuf
    pb[0] = bitKiri(k + 1023, 52)
    kembali s * pf[0]
}

tak_aman fungsi _tsLog(mengambang64 x) -> mengambang64 {
    // ln x untuk x > 0: x = m * 2^e dengan m di [0.707, 1.414), lalu deret atanh
    jika x <= 0.0 maka kembali 0.0 - 1000.0 akhir
    penunjuk<angka64> pb = _tsBuf
    penunjuk<mengambang64> pf = _tsBuf
    pf[1] = x
    angka64 bit_ = pb[1]
    angka64 e = bitAND(bitKanan(bit_, 52), 2047) - 1023
    pb[1] = bitOR(bitAND(bit_, 4503599627370495), 4607182418800017408)
    mengambang64 m = pf[1]
    jika m > 1.4142135623730951 maka
        m = m * 0.5
        e += 1
    akhir
    mengambang64 z = (m - 1.0) / (m + 1.0)
    mengambang64 z2 = z * z
    mengambang64 s = z * (2.0 + z2 * (0.6666666666666666 + z2 * (0.4 + z2 * (0.2857142857142857 + z2 * (0.2222222222222222 + z2 * (0.18181818181818182 + z2 * (0.15384615384615385 + z2 * (0.13333333333333333 + z2 * (0.11764705882352941 + z2 * 0.10526315789473684)))))))))
    kembali s + mengambang64(e) * 0.6931471805599453
}

tak_aman fungsi _tsAkar(mengambang64 x) -> mengambang64 {
    asm {
        "movsd xmm0, #{x}"
        "sqrtsd xmm0, xmm0"
        "movsd #{x}, xmm0"
    }
    kembali x
}

tak_aman fungsi _tsTanh(mengambang64 x) -> mengambang64 {
    jika x > 20.0 maka kembali 1.0 akhir
    jika x < 0.0 - 20.0 maka kembali 0.0 - 1.0 akhir
    mengambang64 e = _tsExp(2.0 * x)
    kembali (e - 1.0) / (e + 1.0)
}

// autograd

fungsi tensorParam(t) {
    // tandai t sebagai parameter: gradiennya dihitung tensorMundur() dan ia tidak dibebaskan tensorBersihkan()
    _tsInfo(t, "tensorParam()")
    _tsBendera(t, 3)
    kembali t
}

fungsi tensorRekam(aktif) {
    // tensorRekam(salah) mematikan pencatatan autograd, mis. saat menebak; tensorRekam(benar) menyalakannya lagi
    jika aktif maka _tsRekamAktif = 1 selain _tsRekamAktif = 0 akhir
}

// hasil operasi: tensor baru yang dicatat sebagai hasil antara, dan butuh gradien bila salah satu masukannya butuh
fungsi _tsHasil(bentuk, masukan) {
    milik h = tensorBuat(bentuk)
    angka butuh = 0
    untuk m dalam masukan {
        jika bitAND(_tsInfo(m, "tensor")[5], 1) != 0 maka butuh = 1 akhir
    }
    jika butuh == 1 dan _tsRekamAktif == 1 maka _tsBendera(h, 5) selain _tsBendera(h, 4) akhir
    _tsAntara = _dorong(_tsAntara, h)
    kembali h
}

fungsi _tsButuh(t) {
    kembali bitAND(_tsInfo(t, "tensor")[5], 1) != 0
}

fungsi _tsCatat(op) {
    // op = [nama, keluaran, masukan..., tambahan...]
    jika _tsRekamAktif == 1 dan _tsButuh(op[1]) maka _tsPita = _dorong(_tsPita, op) akhir
}

// alamat gradien t (dibuat nol bila belum ada)
fungsi _tsGradAlamat(t) {
    larik i = _tsInfo(t, "tensorGrad()")
    angka id = i[6]
    angka ada = 0
    mentah {
        angka64 s = id
        penunjuk<angka64> tb = _tsTabel
        angka64 g = tb[s * 12 + 9]
        jika g != 0 maka
            jika tb[g * 12 + 2] == 8 dan tb[g * 12 + 8] == tb[s * 12 + 11] maka
                angka64 al = tb[g * 12]
                ada = al
            akhir
        akhir
    }
    jika ada != 0 maka kembali ada akhir
    milik baru = tensorBuat(i[4])
    angka bid = baru[3]
    angka bgen = baru[4]
    mentah {
        angka64 s2 = id
        angka64 b = bid
        angka64 bg = bgen
        penunjuk<angka64> tb2 = _tsTabel
        tb2[s2 * 12 + 9] = b
        tb2[s2 * 12 + 11] = bg
    }
    kembali _tsInfo(baru, "tensorGrad()")[0]
}

fungsi tensorGrad(t) {
    // gradien t setelah tensorMundur(); tensor nol bila belum ada
    _tsGradAlamat(t)
    larik i = _tsInfo(t, "tensorGrad()")
    angka id = i[6]
    angka g = 0
    angka gg = 0
    mentah {
        angka64 s = id
        penunjuk<angka64> tb = _tsTabel
        angka64 v9 = tb[s * 12 + 9]
        angka64 v11 = tb[s * 12 + 11]
        g = v9
        gg = v11
    }
    kembali [_tandaObjek(), "tensor", "[Tensor " + _tsTeksBentuk(i[4]) + " gradien]", g, gg]
}

fungsi tensorNolkanGrad(daftar) {
    // isi gradien setiap tensor di daftar dengan nol
    untuk t dalam daftar { _tsNolkan(_tsGradAlamat(t), tensorUkuran(t)) }
}

fungsi _tsNolkan(a, n) {
    mentah {
        angka64 aa = a
        angka64 nn = n
        penunjuk<mengambang64> p = aa
        angka64 k = 0
        selama k < nn {
            p[k] = 0.0
            k += 1
        }
    }
}

fungsi tensorMundur(rugi) {
    // hitung gradien semua tensor yang dipakai untuk menghasilkan rugi (tensor berisi satu angka)
    larik i = _tsF64(rugi, "tensorMundur()")
    jika i[1] != 1 maka lempar("tensorMundur(): rugi harus tensor berisi satu angka") akhir
    jika tidak _tsButuh(rugi) maka lempar("tensorMundur(): rugi tidak bergantung pada parameter mana pun (lupa tensorParam()?)") akhir
    angka g = _tsGradAlamat(rugi)
    mentah {
        angka64 gg = g
        penunjuk<mengambang64> p = gg
        p[0] = p[0] + 1.0
    }
    angka k = panjang(_tsPita) - 1
    selama k >= 0 {
        _tsMundurSatu(_tsPita[k])
        k -= 1
    }
    _tsPita = []
}

fungsi tensorBersihkan() {
    // bebaskan semua hasil antara dan catatan autograd sejak pembersihan terakhir
    untuk t dalam _tsAntara {
        coba { tensorBebas(t) } tangkap { }
    }
    _tsAntara = []
    _tsPita = []
}

fungsi tensorSimpanHasil(t) {
    // jaga hasil antara t supaya tidak ikut dibebaskan tensorBersihkan()
    tensorSalin(t)
}

fungsi _tsSamaBentuk(a, b, nama) {
    larik x = _tsInfo(a, nama)[4]
    larik y = _tsInfo(b, nama)[4]
    jika x != y maka lempar(nama + ": bentuk " + _tsTeksBentuk(x) + " dan " + _tsTeksBentuk(y) + " tidak sama") akhir
}

// kernel

tak_aman fungsi _tsKMatmul(angka64 a, angka64 b, angka64 c, angka64 m, angka64 k, angka64 n) {
    // c[m,n] += a[m,k] * b[k,n]
    penunjuk<mengambang64> pa = a
    penunjuk<mengambang64> pb = b
    penunjuk<mengambang64> pc = c
    angka64 i = 0
    selama i < m {
        penunjuk<mengambang64> baris = pc + i * n
        angka64 s = 0
        selama s < k {
            mengambang64 v = pa[i * k + s]
            jika v != 0.0 maka
                penunjuk<mengambang64> bb = pb + s * n
                angka64 j = 0
                selama j < n {
                    baris[j] = baris[j] + v * bb[j]
                    j += 1
                }
            akhir
            s += 1
        }
        i += 1
    }
    kembali 0
}

tak_aman fungsi _tsKMatmulBT(angka64 dc, angka64 b, angka64 da, angka64 m, angka64 n, angka64 k) {
    // da[m,k] += dc[m,n] * b[k,n]^T
    penunjuk<mengambang64> pdc = dc
    penunjuk<mengambang64> pb = b
    penunjuk<mengambang64> pda = da
    angka64 i = 0
    selama i < m {
        angka64 s = 0
        selama s < k {
            mengambang64 jml = 0.0
            angka64 j = 0
            selama j < n {
                jml = jml + pdc[i * n + j] * pb[s * n + j]
                j += 1
            }
            pda[i * k + s] = pda[i * k + s] + jml
            s += 1
        }
        i += 1
    }
    kembali 0
}

tak_aman fungsi _tsKMatmulAT(angka64 a, angka64 dc, angka64 db, angka64 m, angka64 k, angka64 n) {
    // db[k,n] += a[m,k]^T * dc[m,n]
    penunjuk<mengambang64> pa = a
    penunjuk<mengambang64> pdc = dc
    penunjuk<mengambang64> pdb = db
    angka64 i = 0
    selama i < m {
        angka64 s = 0
        selama s < k {
            mengambang64 v = pa[i * k + s]
            jika v != 0.0 maka
                angka64 j = 0
                selama j < n {
                    pdb[s * n + j] = pdb[s * n + j] + v * pdc[i * n + j]
                    j += 1
                }
            akhir
            s += 1
        }
        i += 1
    }
    kembali 0
}

// op: 1 relu, 2 sigmoid, 3 tanh, 4 gelu, 5 exp, 6 log, 7 akar, 8 kuadrat, 9 negatif
tak_aman fungsi _tsKSatu(angka64 op, angka64 x, angka64 y, angka64 n) {
    penunjuk<mengambang64> px = x
    penunjuk<mengambang64> py = y
    angka64 i = 0
    selama i < n {
        mengambang64 v = px[i]
        mengambang64 r = v
        jika op == 1 maka
            jika v < 0.0 maka r = 0.0 akhir
        selain jika op == 2 maka
            r = 1.0 / (1.0 + _tsExp(0.0 - v))
        selain jika op == 3 maka
            r = _tsTanh(v)
        selain jika op == 4 maka
            r = 0.5 * v * (1.0 + _tsTanh(0.7978845608028654 * (v + 0.044715 * v * v * v)))
        selain jika op == 5 maka
            r = _tsExp(v)
        selain jika op == 6 maka
            r = _tsLog(v)
        selain jika op == 7 maka
            jika v > 0.0 maka r = _tsAkar(v) selain r = 0.0 akhir
        selain jika op == 8 maka
            r = v * v
        selain
            r = 0.0 - v
        akhir akhir akhir akhir akhir akhir akhir akhir
        py[i] = r
        i += 1
    }
    kembali 0
}

tak_aman fungsi _tsKSatuMundur(angka64 op, angka64 x, angka64 y, angka64 dy, angka64 dx, angka64 n) {
    penunjuk<mengambang64> px = x
    penunjuk<mengambang64> py = y
    penunjuk<mengambang64> pdy = dy
    penunjuk<mengambang64> pdx = dx
    angka64 i = 0
    selama i < n {
        mengambang64 v = px[i]
        mengambang64 o = py[i]
        mengambang64 g = pdy[i]
        mengambang64 d = 0.0
        jika op == 1 maka
            jika v > 0.0 maka d = g akhir
        selain jika op == 2 maka
            d = g * o * (1.0 - o)
        selain jika op == 3 maka
            d = g * (1.0 - o * o)
        selain jika op == 4 maka
            mengambang64 u = 0.7978845608028654 * (v + 0.044715 * v * v * v)
            mengambang64 th = _tsTanh(u)
            mengambang64 du = 0.7978845608028654 * (1.0 + 0.134145 * v * v)
            d = g * (0.5 * (1.0 + th) + 0.5 * v * (1.0 - th * th) * du)
        selain jika op == 5 maka
            d = g * o
        selain jika op == 6 maka
            jika v > 0.0 maka d = g / v akhir
        selain jika op == 7 maka
            jika o > 0.0 maka d = g * 0.5 / o akhir
        selain jika op == 8 maka
            d = g * 2.0 * v
        selain
            d = 0.0 - g
        akhir akhir akhir akhir akhir akhir akhir akhir
        pdx[i] = pdx[i] + d
        i += 1
    }
    kembali 0
}

// op: 1 tambah, 2 kurang, 3 kali, 4 bagi; b diulang tiap nb elemen (siaran baris atau skalar)
tak_aman fungsi _tsKDua(angka64 op, angka64 a, angka64 b, angka64 c, angka64 n, angka64 nb) {
    penunjuk<mengambang64> pa = a
    penunjuk<mengambang64> pb = b
    penunjuk<mengambang64> pc = c
    angka64 i = 0
    angka64 j = 0
    selama i < n {
        mengambang64 x = pa[i]
        mengambang64 y = pb[j]
        jika op == 1 maka
            pc[i] = x + y
        selain jika op == 2 maka
            pc[i] = x - y
        selain jika op == 3 maka
            pc[i] = x * y
        selain
            pc[i] = x / y
        akhir akhir akhir
        i += 1
        j += 1
        jika j == nb maka j = 0 akhir
    }
    kembali 0
}

tak_aman fungsi _tsKDuaMundur(angka64 op, angka64 a, angka64 b, angka64 dc, angka64 da, angka64 db) {
    // n dan nb dibaca dari _tsBuf[4] dan _tsBuf[5]; da atau db boleh 0 (tidak butuh)
    penunjuk<angka64> buf = _tsBuf
    angka64 n = buf[4]
    angka64 nb = buf[5]
    penunjuk<mengambang64> pa = a
    penunjuk<mengambang64> pb = b
    penunjuk<mengambang64> pdc = dc
    penunjuk<mengambang64> pda = da
    penunjuk<mengambang64> pdb = db
    angka64 i = 0
    angka64 j = 0
    selama i < n {
        mengambang64 g = pdc[i]
        mengambang64 x = pa[i]
        mengambang64 y = pb[j]
        jika op == 1 maka
            jika da != 0 maka pda[i] = pda[i] + g akhir
            jika db != 0 maka pdb[j] = pdb[j] + g akhir
        selain jika op == 2 maka
            jika da != 0 maka pda[i] = pda[i] + g akhir
            jika db != 0 maka pdb[j] = pdb[j] - g akhir
        selain jika op == 3 maka
            jika da != 0 maka pda[i] = pda[i] + g * y akhir
            jika db != 0 maka pdb[j] = pdb[j] + g * x akhir
        selain
            jika da != 0 maka pda[i] = pda[i] + g / y akhir
            jika db != 0 maka pdb[j] = pdb[j] - g * x / (y * y) akhir
        akhir akhir akhir
        i += 1
        j += 1
        jika j == nb maka j = 0 akhir
    }
    kembali 0
}

// operasi

fungsi tensorMatmul(a, b) {
    // perkalian matriks: a [m, k] x b [k, n] = [m, n]
    larik ia = _tsF64(a, "tensorMatmul()")
    larik ib = _tsF64(b, "tensorMatmul()")
    jika ia[3] != 2 atau ib[3] != 2 maka lempar("tensorMatmul(): butuh dua tensor 2 dimensi") akhir
    angka m = ia[4][0]
    angka k = ia[4][1]
    angka n = ib[4][1]
    jika ib[4][0] != k maka lempar("tensorMatmul(): kolom kiri (" + k + ") harus sama dengan baris kanan (" + ib[4][0] + ")") akhir
    milik c = _tsHasil([m, n], [a, b])
    angka pa = ia[0]
    angka pb = ib[0]
    angka pc = _tsInfo(c, "tensorMatmul()")[0]
    mentah {
        angka64 xa = pa
        angka64 xb = pb
        angka64 xc = pc
        angka64 mm = m
        angka64 kk = k
        angka64 nn = n
        _tsKMatmul(xa, xb, xc, mm, kk, nn)
    }
    _tsCatat(["matmul", c, a, b])
    kembali c
}

fungsi _tsSatu(t, op, nama) {
    larik i = _tsF64(t, nama)
    milik h = _tsHasil(i[4], [t])
    angka x = i[0]
    angka y = _tsInfo(h, nama)[0]
    angka n = i[1]
    mentah {
        angka64 o = op
        angka64 xa = x
        angka64 ya = y
        angka64 nn = n
        _tsKSatu(o, xa, ya, nn)
    }
    _tsCatat(["satu", h, t, op])
    kembali h
}

fungsi tensorRelu(t) { kembali _tsSatu(t, 1, "tensorRelu()") }
fungsi tensorSigmoid(t) { kembali _tsSatu(t, 2, "tensorSigmoid()") }
fungsi tensorTanh(t) { kembali _tsSatu(t, 3, "tensorTanh()") }
fungsi tensorGelu(t) { kembali _tsSatu(t, 4, "tensorGelu()") }
fungsi tensorExp(t) { kembali _tsSatu(t, 5, "tensorExp()") }
fungsi tensorLog(t) { kembali _tsSatu(t, 6, "tensorLog()") }
fungsi tensorAkar(t) { kembali _tsSatu(t, 7, "tensorAkar()") }
fungsi tensorKuadrat(t) { kembali _tsSatu(t, 8, "tensorKuadrat()") }
fungsi tensorNegatif(t) { kembali _tsSatu(t, 9, "tensorNegatif()") }

fungsi _tsDua(a, b, op, nama) {
    // b boleh berbentuk sama dengan a, satu baris yang diulang (bias), atau skalar
    jika tipe(b) == "angka" maka b = _tsSkalar(b) akhir
    larik ia = _tsF64(a, nama)
    larik ib = _tsF64(b, nama)
    angka nb = ib[1]
    jika ia[1] % nb != 0 maka lempar(nama + ": bentuk " + _tsTeksBentuk(ia[4]) + " dan " + _tsTeksBentuk(ib[4]) + " tidak cocok") akhir
    jika nb != ia[1] dan nb != 1 maka
        // siaran hanya untuk dimensi terakhir
        angka akhir_ = ia[4][panjang(ia[4]) - 1]
        jika nb != akhir_ maka lempar(nama + ": tensor kanan harus sebentuk, sebaris dengan dimensi terakhir kiri, atau skalar") akhir
    akhir
    milik c = _tsHasil(ia[4], [a, b])
    angka xa = ia[0]
    angka xb = ib[0]
    angka xc = _tsInfo(c, nama)[0]
    angka n = ia[1]
    mentah {
        angka64 o = op
        angka64 aa = xa
        angka64 bb = xb
        angka64 cc = xc
        angka64 nn = n
        angka64 nbb = nb
        _tsKDua(o, aa, bb, cc, nn, nbb)
    }
    _tsCatat(["dua", c, a, b, op])
    kembali c
}

fungsi _tsSkalar(v) {
    milik t = _tsHasil([1], [])
    tensorTulis(t, 0, v)
    kembali t
}

fungsi tensorTambah(a, b) { kembali _tsDua(a, b, 1, "tensorTambah()") }
fungsi tensorKurang(a, b) { kembali _tsDua(a, b, 2, "tensorKurang()") }
fungsi tensorKali(a, b) { kembali _tsDua(a, b, 3, "tensorKali()") }
fungsi tensorBagi(a, b) { kembali _tsDua(a, b, 4, "tensorBagi()") }

fungsi tensorJumlah(t) {
    // jumlah semua elemen, sebagai tensor berisi satu angka
    larik i = _tsF64(t, "tensorJumlah()")
    milik h = _tsHasil([1], [t])
    angka x = i[0]
    angka y = _tsInfo(h, "tensorJumlah()")[0]
    angka n = i[1]
    mentah {
        angka64 xa = x
        angka64 ya = y
        angka64 nn = n
        penunjuk<mengambang64> p = xa
        penunjuk<mengambang64> q = ya
        mengambang64 s = 0.0
        angka64 k = 0
        selama k < nn {
            s = s + p[k]
            k += 1
        }
        q[0] = s
    }
    _tsCatat(["jumlah", h, t, 1])
    kembali h
}

fungsi tensorRerata(t) {
    // rata-rata semua elemen, sebagai tensor berisi satu angka
    larik i = _tsF64(t, "tensorRerata()")
    milik h = tensorJumlah(t)
    angka y = _tsInfo(h, "tensorRerata()")[0]
    angka n = i[1]
    mentah {
        angka64 ya = y
        mengambang64 nn = n
        penunjuk<mengambang64> q = ya
        q[0] = q[0] / nn
    }
    // catatan jumlah tadi diganti skala 1/n
    jika panjang(_tsPita) > 0 dan _tsPita[panjang(_tsPita) - 1][1] == h maka _tsPita[panjang(_tsPita) - 1][3] = 1 / n akhir
    kembali h
}

fungsi tensorNilai(t) {
    // isi tensor berisi satu angka sebagai angka Loop
    jika tensorUkuran(t) != 1 maka lempar("tensorNilai(): tensor harus berisi satu angka") akhir
    kembali tensorAmbil(t, 0)
}

fungsi tensorTranspos(t) {
    // [m, n] menjadi [n, m]
    larik i = _tsF64(t, "tensorTranspos()")
    jika i[3] != 2 maka lempar("tensorTranspos(): butuh tensor 2 dimensi") akhir
    angka m = i[4][0]
    angka n = i[4][1]
    milik h = _tsHasil([n, m], [t])
    angka x = i[0]
    angka y = _tsInfo(h, "tensorTranspos()")[0]
    mentah {
        angka64 xa = x
        angka64 ya = y
        angka64 mm = m
        angka64 nn = n
        penunjuk<mengambang64> p = xa
        penunjuk<mengambang64> q = ya
        angka64 r = 0
        selama r < mm {
            angka64 c = 0
            selama c < nn {
                q[c * mm + r] = p[r * nn + c]
                c += 1
            }
            r += 1
        }
    }
    _tsCatat(["transpos", h, t])
    kembali h
}

fungsi tensorUbahBentuk(t, bentuk) {
    // isi sama, bentuk lain dengan banyak elemen sama, mis. [2, 3, 4] menjadi [2, 12]
    larik i = _tsF64(t, "tensorUbahBentuk()")
    milik h = _tsHasil(bentuk, [t])
    larik j = _tsInfo(h, "tensorUbahBentuk()")
    jika j[1] != i[1] maka
        tensorBebas(h)
        lempar("tensorUbahBentuk(): banyak elemen " + _tsTeksBentuk(i[4]) + " dan " + _tsTeksBentuk(bentuk) + " berbeda")
    akhir
    _tsSalinIsi(i, j)
    _tsCatat(["bentuk", h, t])
    kembali h
}

// rugi

fungsi tensorEntropiSilang(logit, sasaran) {
    // softmax + entropi silang, dirata-rata per baris. logit [m, n], sasaran larik m indeks kelas yang benar
    larik i = _tsF64(logit, "tensorEntropiSilang()")
    jika i[3] != 2 maka lempar("tensorEntropiSilang(): logit harus 2 dimensi [contoh, kelas]") akhir
    angka m = i[4][0]
    angka n = i[4][1]
    jika tipe(sasaran) != "larik" atau panjang(sasaran) != m maka lempar("tensorEntropiSilang(): butuh satu sasaran per baris (" + m + ")") akhir
    untuk s dalam sasaran {
        jika tipe(s) != "angka" atau s != lantai(s) atau s < 0 atau s >= n maka lempar("tensorEntropiSilang(): sasaran harus indeks kelas 0 sampai " + (n - 1)) akhir
    }
    milik h = _tsHasil([1], [logit])
    milik peluang = _tsHasil([m, n], [])
    milik ts = _tsHasil([m], [])
    tensorIsi(ts, sasaran)
    angka pz = i[0]
    angka pp = _tsInfo(peluang, "tensorEntropiSilang()")[0]
    angka ph = _tsInfo(h, "tensorEntropiSilang()")[0]
    angka pt = _tsInfo(ts, "tensorEntropiSilang()")[0]
    mentah {
        angka64 az = pz
        angka64 ap = pp
        angka64 ah = ph
        angka64 at = pt
        angka64 mm = m
        angka64 nn = n
        penunjuk<mengambang64> z = az
        penunjuk<mengambang64> p = ap
        penunjuk<mengambang64> q = ah
        penunjuk<mengambang64> sas = at
        mengambang64 rugi = 0.0
        angka64 r = 0
        selama r < mm {
            mengambang64 puncak = z[r * nn]
            angka64 c = 1
            selama c < nn {
                jika z[r * nn + c] > puncak maka puncak = z[r * nn + c] akhir
                c += 1
            }
            mengambang64 jml = 0.0
            c = 0
            selama c < nn {
                mengambang64 e = _tsExp(z[r * nn + c] - puncak)
                p[r * nn + c] = e
                jml = jml + e
                c += 1
            }
            angka64 benar_ = angka64(sas[r])
            rugi = rugi + _tsLog(jml) - (z[r * nn + benar_] - puncak)
            c = 0
            selama c < nn {
                p[r * nn + c] = p[r * nn + c] / jml
                c += 1
            }
            r += 1
        }
        q[0] = rugi / mengambang64(mm)
    }
    _tsCatat(["entropi", h, logit, peluang, ts])
    kembali h
}

fungsi tensorGalatKuadrat(tebakan, sasaran) {
    // rata-rata (tebakan - sasaran)^2
    _tsSamaBentuk(tebakan, sasaran, "tensorGalatKuadrat()")
    kembali tensorRerata(tensorKuadrat(tensorKurang(tebakan, sasaran)))
}

fungsi tensorSoftmax(t, kausal) {
    // softmax per baris; kausal benar menutup kolom j > baris i (untuk attention)
    larik i = _tsF64(t, "tensorSoftmax()")
    jika i[3] != 2 maka lempar("tensorSoftmax(): butuh tensor 2 dimensi") akhir
    angka m = i[4][0]
    angka n = i[4][1]
    angka tutup = 0
    jika kausal == benar maka tutup = 1 akhir
    milik h = _tsHasil([m, n], [t])
    angka px = i[0]
    angka py = _tsInfo(h, "tensorSoftmax()")[0]
    mentah {
        angka64 ax = px
        angka64 ay = py
        angka64 mm = m
        angka64 nn = n
        angka64 kz = tutup
        penunjuk<mengambang64> x = ax
        penunjuk<mengambang64> y = ay
        angka64 r = 0
        selama r < mm {
            angka64 batas = nn
            jika kz == 1 dan r + 1 < nn maka batas = r + 1 akhir
            mengambang64 puncak = x[r * nn]
            angka64 c = 1
            selama c < batas {
                jika x[r * nn + c] > puncak maka puncak = x[r * nn + c] akhir
                c += 1
            }
            mengambang64 jml = 0.0
            c = 0
            selama c < batas {
                mengambang64 e = _tsExp(x[r * nn + c] - puncak)
                y[r * nn + c] = e
                jml = jml + e
                c += 1
            }
            c = 0
            selama c < batas {
                y[r * nn + c] = y[r * nn + c] / jml
                c += 1
            }
            r += 1
        }
    }
    _tsCatat(["softmax", h, t])
    kembali h
}

// mundur

fungsi _tsMundurSatu(op) {
    teks jenis = op[0]
    milik keluar_ = op[1]
    angka dk = _tsGradAlamat(keluar_)
    jika jenis == "matmul" maka kembali _tsM_matmul(op, dk, keluar_) akhir
    jika jenis == "satu" maka kembali _tsM_satu(op, dk, keluar_) akhir
    jika jenis == "dua" maka kembali _tsM_dua(op, dk, keluar_) akhir
    jika jenis == "jumlah" maka kembali _tsM_jumlah(op, dk, keluar_) akhir
    jika jenis == "transpos" maka kembali _tsM_transpos(op, dk, keluar_) akhir
    jika jenis == "bentuk" maka kembali _tsM_bentuk(op, dk, keluar_) akhir
    jika jenis == "entropi" maka kembali _tsM_entropi(op, dk, keluar_) akhir
    jika jenis == "softmax" maka kembali _tsM_softmax(op, dk, keluar_) akhir
    kembali _tsMundurLapisan(op, dk)
}

fungsi _tsM_matmul(op, dk, keluar_) {
    milik a = op[2]
    milik b = op[3]
    larik ia = _tsInfo(a, "mundur")
    larik ib = _tsInfo(b, "mundur")
    angka m = ia[4][0]
    angka k = ia[4][1]
    angka n = ib[4][1]
    angka xa = ia[0]
    angka xb = ib[0]
    jika _tsButuh(a) maka
        angka da = _tsGradAlamat(a)
        mentah {
            angka64 v1 = dk
            angka64 v2 = xb
            angka64 v3 = da
            angka64 mm = m
            angka64 nn = n
            angka64 kk = k
            _tsKMatmulBT(v1, v2, v3, mm, nn, kk)
        }
    akhir
    jika _tsButuh(b) maka
        angka db = _tsGradAlamat(b)
        mentah {
            angka64 w1 = xa
            angka64 w2 = dk
            angka64 w3 = db
            angka64 m2 = m
            angka64 k2 = k
            angka64 n2 = n
            _tsKMatmulAT(w1, w2, w3, m2, k2, n2)
        }
    akhir
    kembali 0
}

fungsi _tsM_satu(op, dk, keluar_) {
    milik t = op[2]
    jika tidak _tsButuh(t) maka kembali 0 akhir
    larik it = _tsInfo(t, "mundur")
    angka dx = _tsGradAlamat(t)
    angka x = it[0]
    angka y = _tsInfo(keluar_, "mundur")[0]
    angka n = it[1]
    angka kode = op[3]
    mentah {
        angka64 o = kode
        angka64 v1 = x
        angka64 v2 = y
        angka64 v3 = dk
        angka64 v4 = dx
        angka64 nn = n
        _tsKSatuMundur(o, v1, v2, v3, v4, nn)
    }
    kembali 0
}

fungsi _tsM_dua(op, dk, keluar_) {
    milik a = op[2]
    milik b = op[3]
    larik ia = _tsInfo(a, "mundur")
    larik ib = _tsInfo(b, "mundur")
    angka da = 0
    angka db = 0
    jika _tsButuh(a) maka da = _tsGradAlamat(a) akhir
    jika _tsButuh(b) maka db = _tsGradAlamat(b) akhir
    angka n = ia[1]
    angka nb = ib[1]
    angka xa = ia[0]
    angka xb = ib[0]
    angka kode = op[4]
    mentah {
        penunjuk<angka64> buf = _tsBuf
        angka64 nn = n
        angka64 nbb = nb
        buf[4] = nn
        buf[5] = nbb
        angka64 o = kode
        angka64 v1 = xa
        angka64 v2 = xb
        angka64 v3 = dk
        angka64 v4 = da
        angka64 v5 = db
        _tsKDuaMundur(o, v1, v2, v3, v4, v5)
    }
    kembali 0
}

fungsi _tsM_jumlah(op, dk, keluar_) {
    milik t = op[2]
    jika tidak _tsButuh(t) maka kembali 0 akhir
    angka dx = _tsGradAlamat(t)
    angka n = tensorUkuran(t)
    angka skala = op[3]
    mentah {
        angka64 g = dk
        angka64 d = dx
        angka64 nn = n
        mengambang64 sk = skala
        penunjuk<mengambang64> pg = g
        penunjuk<mengambang64> pd = d
        mengambang64 v = pg[0] * sk
        angka64 k = 0
        selama k < nn {
            pd[k] = pd[k] + v
            k += 1
        }
    }
    kembali 0
}

fungsi _tsM_transpos(op, dk, keluar_) {
    milik t = op[2]
    jika tidak _tsButuh(t) maka kembali 0 akhir
    larik it = _tsInfo(t, "mundur")
    angka dx = _tsGradAlamat(t)
    angka m = it[4][0]
    angka n = it[4][1]
    mentah {
        angka64 g = dk
        angka64 d = dx
        angka64 mm = m
        angka64 nn = n
        penunjuk<mengambang64> pg = g
        penunjuk<mengambang64> pd = d
        angka64 r = 0
        selama r < mm {
            angka64 c = 0
            selama c < nn {
                pd[r * nn + c] = pd[r * nn + c] + pg[c * mm + r]
                c += 1
            }
            r += 1
        }
    }
    kembali 0
}

fungsi _tsM_bentuk(op, dk, keluar_) {
    milik t = op[2]
    jika tidak _tsButuh(t) maka kembali 0 akhir
    angka dx = _tsGradAlamat(t)
    angka n = tensorUkuran(t)
    _tsTambahKe(dk, dx, n)
    kembali 0
}

fungsi _tsM_entropi(op, dk, keluar_) {
    milik logit = op[2]
    jika tidak _tsButuh(logit) maka kembali 0 akhir
    larik il = _tsInfo(logit, "mundur")
    angka dz = _tsGradAlamat(logit)
    angka pp = _tsInfo(op[3], "mundur")[0]
    angka pt = _tsInfo(op[4], "mundur")[0]
    angka m = il[4][0]
    angka n = il[4][1]
    mentah {
        angka64 g = dk
        angka64 d = dz
        angka64 ap = pp
        angka64 at = pt
        angka64 mm = m
        angka64 nn = n
        penunjuk<mengambang64> pg = g
        penunjuk<mengambang64> pd = d
        penunjuk<mengambang64> p = ap
        penunjuk<mengambang64> sas = at
        mengambang64 skala = pg[0] / mengambang64(mm)
        angka64 r = 0
        selama r < mm {
            angka64 benar_ = angka64(sas[r])
            angka64 c = 0
            selama c < nn {
                mengambang64 v = p[r * nn + c]
                jika c == benar_ maka v = v - 1.0 akhir
                pd[r * nn + c] = pd[r * nn + c] + v * skala
                c += 1
            }
            r += 1
        }
    }
    kembali 0
}

fungsi _tsM_softmax(op, dk, keluar_) {
    milik t = op[2]
    jika tidak _tsButuh(t) maka kembali 0 akhir
    larik it = _tsInfo(t, "mundur")
    angka dx = _tsGradAlamat(t)
    angka y = _tsInfo(keluar_, "mundur")[0]
    angka m = it[4][0]
    angka n = it[4][1]
    mentah {
        angka64 g = dk
        angka64 d = dx
        angka64 ay = y
        angka64 mm = m
        angka64 nn = n
        penunjuk<mengambang64> pg = g
        penunjuk<mengambang64> pd = d
        penunjuk<mengambang64> py = ay
        angka64 r = 0
        selama r < mm {
            mengambang64 titik = 0.0
            angka64 c = 0
            selama c < nn {
                titik = titik + pg[r * nn + c] * py[r * nn + c]
                c += 1
            }
            c = 0
            selama c < nn {
                pd[r * nn + c] = pd[r * nn + c] + py[r * nn + c] * (pg[r * nn + c] - titik)
                c += 1
            }
            r += 1
        }
    }
    kembali 0
}

fungsi _tsTambahKe(dari_, ke, n) {
    mentah {
        angka64 a = dari_
        angka64 b = ke
        angka64 nn = n
        penunjuk<mengambang64> p = a
        penunjuk<mengambang64> q = b
        angka64 k = 0
        selama k < nn {
            q[k] = q[k] + p[k]
            k += 1
        }
    }
}


// lapisan deep learning
//
// Gambar dan peta fitur berbentuk [contoh, kanal, tinggi, lebar] (NCHW).

// ukuran lapisan konvolusi dan pool diletakkan di _tsBuf[8..20]:
// 8 N, 9 C, 10 H, 11 W, 12 F, 13 KH, 14 KW, 15 langkah, 16 pad, 17 OH, 18 OW
fungsi _tsTaruhUkuran(d) {
    mentah {
        penunjuk<angka64> buf = _tsBuf
        angka64 k = 0
        untuk v dalam d {
            angka64 x = v
            buf[8 + k] = x
            k += 1
        }
    }
}

tak_aman fungsi _tsKKonv(angka64 x, angka64 w, angka64 b, angka64 y) {
    penunjuk<angka64> u = _tsBuf
    angka64 nN = u[8]
    angka64 nC = u[9]
    angka64 nH = u[10]
    angka64 nW = u[11]
    angka64 nF = u[12]
    angka64 kH = u[13]
    angka64 kW = u[14]
    angka64 st = u[15]
    angka64 pd = u[16]
    angka64 oH = u[17]
    angka64 oW = u[18]
    penunjuk<mengambang64> px = x
    penunjuk<mengambang64> pw = w
    penunjuk<mengambang64> pb = b
    penunjuk<mengambang64> py = y
    angka64 n = 0
    selama n < nN {
        angka64 f = 0
        selama f < nF {
            mengambang64 bias = 0.0
            jika b != 0 maka bias = pb[f] akhir
            angka64 oh = 0
            selama oh < oH {
                angka64 ow = 0
                selama ow < oW {
                    mengambang64 jml = bias
                    angka64 c = 0
                    selama c < nC {
                        angka64 i = 0
                        selama i < kH {
                            angka64 ih = oh * st - pd + i
                            jika ih >= 0 dan ih < nH maka
                                angka64 j = 0
                                selama j < kW {
                                    angka64 iw = ow * st - pd + j
                                    jika iw >= 0 dan iw < nW maka
                                        jml = jml + px[((n * nC + c) * nH + ih) * nW + iw] * pw[((f * nC + c) * kH + i) * kW + j]
                                    akhir
                                    j += 1
                                }
                            akhir
                            i += 1
                        }
                        c += 1
                    }
                    py[((n * nF + f) * oH + oh) * oW + ow] = jml
                    ow += 1
                }
                oh += 1
            }
            f += 1
        }
        n += 1
    }
    kembali 0
}

tak_aman fungsi _tsKKonvMundur(angka64 x, angka64 w, angka64 dy, angka64 dx, angka64 dw, angka64 db) {
    penunjuk<angka64> u = _tsBuf
    angka64 nN = u[8]
    angka64 nC = u[9]
    angka64 nH = u[10]
    angka64 nW = u[11]
    angka64 nF = u[12]
    angka64 kH = u[13]
    angka64 kW = u[14]
    angka64 st = u[15]
    angka64 pd = u[16]
    angka64 oH = u[17]
    angka64 oW = u[18]
    penunjuk<mengambang64> px = x
    penunjuk<mengambang64> pw = w
    penunjuk<mengambang64> pdy = dy
    penunjuk<mengambang64> pdx = dx
    penunjuk<mengambang64> pdw = dw
    penunjuk<mengambang64> pdb = db
    angka64 n = 0
    selama n < nN {
        angka64 f = 0
        selama f < nF {
            angka64 oh = 0
            selama oh < oH {
                angka64 ow = 0
                selama ow < oW {
                    mengambang64 g = pdy[((n * nF + f) * oH + oh) * oW + ow]
                    jika db != 0 maka pdb[f] = pdb[f] + g akhir
                    angka64 c = 0
                    selama c < nC {
                        angka64 i = 0
                        selama i < kH {
                            angka64 ih = oh * st - pd + i
                            jika ih >= 0 dan ih < nH maka
                                angka64 j = 0
                                selama j < kW {
                                    angka64 iw = ow * st - pd + j
                                    jika iw >= 0 dan iw < nW maka
                                        angka64 xi = ((n * nC + c) * nH + ih) * nW + iw
                                        angka64 wi = ((f * nC + c) * kH + i) * kW + j
                                        jika dw != 0 maka pdw[wi] = pdw[wi] + g * px[xi] akhir
                                        jika dx != 0 maka pdx[xi] = pdx[xi] + g * pw[wi] akhir
                                    akhir
                                    j += 1
                                }
                            akhir
                            i += 1
                        }
                        c += 1
                    }
                    ow += 1
                }
                oh += 1
            }
            f += 1
        }
        n += 1
    }
    kembali 0
}

fungsi tensorKonv2d(x, w, b, langkah, pad) {
    // konvolusi 2D: x [N, C, H, W], w [F, C, KH, KW], b [F] atau kosong; hasil [N, F, OH, OW]
    jika langkah == kosong maka langkah = 1 akhir
    jika pad == kosong maka pad = 0 akhir
    jika langkah != lantai(langkah) atau langkah < 1 atau pad != lantai(pad) atau pad < 0 maka lempar("tensorKonv2d(): langkah >= 1 dan pad >= 0, bilangan bulat") akhir
    larik ix = _tsF64(x, "tensorKonv2d()")
    larik iw = _tsF64(w, "tensorKonv2d()")
    jika ix[3] != 4 atau iw[3] != 4 maka lempar("tensorKonv2d(): x harus [N, C, H, W] dan w [F, C, KH, KW]") akhir
    larik dx = ix[4]
    larik dw = iw[4]
    jika dw[1] != dx[1] maka lempar("tensorKonv2d(): kanal w (" + dw[1] + ") harus sama dengan kanal x (" + dx[1] + ")") akhir
    angka oh = lantai((dx[2] + 2 * pad - dw[2]) / langkah) + 1
    angka ow = lantai((dx[3] + 2 * pad - dw[3]) / langkah) + 1
    jika oh < 1 atau ow < 1 maka lempar("tensorKonv2d(): kernel lebih besar dari gambar") akhir
    angka pb = 0
    larik masuk = [x, w]
    jika b != kosong maka
        larik ib = _tsF64(b, "tensorKonv2d()")
        jika ib[1] != dw[0] maka lempar("tensorKonv2d(): bias harus berisi " + dw[0] + " angka") akhir
        pb = ib[0]
        masuk = _dorong(masuk, b)
    akhir
    milik y = _tsHasil([dx[0], dw[0], oh, ow], masuk)
    _tsTaruhUkuran([dx[0], dx[1], dx[2], dx[3], dw[0], dw[2], dw[3], langkah, pad, oh, ow])
    angka ax = ix[0]
    angka aw = iw[0]
    angka ay = _tsInfo(y, "tensorKonv2d()")[0]
    mentah {
        angka64 v1 = ax
        angka64 v2 = aw
        angka64 v3 = pb
        angka64 v4 = ay
        _tsKKonv(v1, v2, v3, v4)
    }
    _tsCatat(["konv", y, x, w, b, [dx[0], dx[1], dx[2], dx[3], dw[0], dw[2], dw[3], langkah, pad, oh, ow]])
    kembali y
}

fungsi _tsM_konv(op, dk, keluar_) {
    milik x = op[2]
    milik w = op[3]
    milik b = op[4]
    angka dx = 0
    angka dw = 0
    angka db = 0
    jika _tsButuh(x) maka dx = _tsGradAlamat(x) akhir
    jika _tsButuh(w) maka dw = _tsGradAlamat(w) akhir
    jika b != kosong maka
        jika _tsButuh(b) maka db = _tsGradAlamat(b) akhir
    akhir
    _tsTaruhUkuran(op[5])
    angka ax = _tsInfo(x, "mundur")[0]
    angka aw = _tsInfo(w, "mundur")[0]
    mentah {
        angka64 v1 = ax
        angka64 v2 = aw
        angka64 v3 = dk
        angka64 v4 = dx
        angka64 v5 = dw
        angka64 v6 = db
        _tsKKonvMundur(v1, v2, v3, v4, v5, v6)
    }
    kembali 0
}

fungsi tensorMaxPool(x, k) {
    // ambil nilai terbesar tiap kotak k x k (langkah k): [N, C, H, W] menjadi [N, C, H/k, W/k]
    jika k == kosong maka k = 2 akhir
    larik ix = _tsF64(x, "tensorMaxPool()")
    jika ix[3] != 4 maka lempar("tensorMaxPool(): butuh tensor [N, C, H, W]") akhir
    larik d = ix[4]
    angka oh = lantai(d[2] / k)
    angka ow = lantai(d[3] / k)
    jika k < 1 atau k != lantai(k) atau oh < 1 atau ow < 1 maka lempar("tensorMaxPool(): ukuran kotak tidak cocok dengan gambar") akhir
    milik y = _tsHasil([d[0], d[1], oh, ow], [x])
    milik posisi = _tsHasil([d[0], d[1], oh, ow], [])
    angka ax = ix[0]
    angka ay = _tsInfo(y, "tensorMaxPool()")[0]
    angka ap = _tsInfo(posisi, "tensorMaxPool()")[0]
    angka nc = d[0] * d[1]
    angka h = d[2]
    angka w = d[3]
    mentah {
        angka64 px_ = ax
        angka64 py_ = ay
        angka64 pp_ = ap
        angka64 nnc = nc
        angka64 hh = h
        angka64 ww = w
        angka64 kk = k
        angka64 ohh = oh
        angka64 oww = ow
        penunjuk<mengambang64> px = px_
        penunjuk<mengambang64> py = py_
        penunjuk<mengambang64> pp = pp_
        angka64 q = 0
        selama q < nnc {
            angka64 i = 0
            selama i < ohh {
                angka64 j = 0
                selama j < oww {
                    angka64 terbaik = q * hh * ww + (i * kk) * ww + j * kk
                    angka64 a = 0
                    selama a < kk {
                        angka64 c = 0
                        selama c < kk {
                            angka64 idx = q * hh * ww + (i * kk + a) * ww + j * kk + c
                            jika px[idx] > px[terbaik] maka terbaik = idx akhir
                            c += 1
                        }
                        a += 1
                    }
                    angka64 o = (q * ohh + i) * oww + j
                    py[o] = px[terbaik]
                    pp[o] = mengambang64(terbaik)
                    j += 1
                }
                i += 1
            }
            q += 1
        }
    }
    _tsCatat(["maxpool", y, x, posisi])
    kembali y
}

fungsi _tsM_maxpool(op, dk, keluar_) {
    milik x = op[2]
    jika tidak _tsButuh(x) maka kembali 0 akhir
    angka dx = _tsGradAlamat(x)
    angka ap = _tsInfo(op[3], "mundur")[0]
    angka n = tensorUkuran(keluar_)
    mentah {
        angka64 g_ = dk
        angka64 d_ = dx
        angka64 p_ = ap
        angka64 nn = n
        penunjuk<mengambang64> g = g_
        penunjuk<mengambang64> d = d_
        penunjuk<mengambang64> p = p_
        angka64 o = 0
        selama o < nn {
            angka64 i = angka64(p[o])
            d[i] = d[i] + g[o]
            o += 1
        }
    }
    kembali 0
}

fungsi tensorRataGlobal(x) {
    // rata-rata tiap kanal: [N, C, H, W] menjadi [N, C]
    larik ix = _tsF64(x, "tensorRataGlobal()")
    jika ix[3] != 4 maka lempar("tensorRataGlobal(): butuh tensor [N, C, H, W]") akhir
    larik d = ix[4]
    milik y = _tsHasil([d[0], d[1]], [x])
    angka ax = ix[0]
    angka ay = _tsInfo(y, "tensorRataGlobal()")[0]
    angka nc = d[0] * d[1]
    angka hw = d[2] * d[3]
    mentah {
        angka64 x_ = ax
        angka64 y_ = ay
        angka64 nnc = nc
        angka64 nhw = hw
        penunjuk<mengambang64> px = x_
        penunjuk<mengambang64> py = y_
        angka64 q = 0
        selama q < nnc {
            mengambang64 s = 0.0
            angka64 i = 0
            selama i < nhw {
                s = s + px[q * nhw + i]
                i += 1
            }
            py[q] = s / mengambang64(nhw)
            q += 1
        }
    }
    _tsCatat(["rataglobal", y, x])
    kembali y
}

fungsi _tsM_rataglobal(op, dk, keluar_) {
    milik x = op[2]
    jika tidak _tsButuh(x) maka kembali 0 akhir
    larik d = tensorBentuk(x)
    angka dx = _tsGradAlamat(x)
    angka nc = d[0] * d[1]
    angka hw = d[2] * d[3]
    mentah {
        angka64 g_ = dk
        angka64 d_ = dx
        angka64 nnc = nc
        angka64 nhw = hw
        penunjuk<mengambang64> g = g_
        penunjuk<mengambang64> pd = d_
        angka64 q = 0
        selama q < nnc {
            mengambang64 v = g[q] / mengambang64(nhw)
            angka64 i = 0
            selama i < nhw {
                pd[q * nhw + i] = pd[q * nhw + i] + v
                i += 1
            }
            q += 1
        }
    }
    kembali 0
}

fungsi tensorLayerNorm(x, gamma, beta) {
    // normalisasi tiap baris [m, n] ke rata 0 dan simpangan 1, lalu dikali gamma [n] dan ditambah beta [n]
    larik ix = _tsF64(x, "tensorLayerNorm()")
    jika ix[3] != 2 maka lempar("tensorLayerNorm(): butuh tensor 2 dimensi") akhir
    angka m = ix[4][0]
    angka n = ix[4][1]
    larik ig = _tsF64(gamma, "tensorLayerNorm()")
    larik ib = _tsF64(beta, "tensorLayerNorm()")
    jika ig[1] != n atau ib[1] != n maka lempar("tensorLayerNorm(): gamma dan beta harus berisi " + n + " angka") akhir
    milik y = _tsHasil([m, n], [x, gamma, beta])
    milik stat = _tsHasil([m, 2], [])
    angka ax = ix[0]
    angka ag = ig[0]
    angka ab = ib[0]
    angka ay = _tsInfo(y, "tensorLayerNorm()")[0]
    angka as_ = _tsInfo(stat, "tensorLayerNorm()")[0]
    mentah {
        angka64 x_ = ax
        angka64 g_ = ag
        angka64 b_ = ab
        angka64 y_ = ay
        angka64 s_ = as_
        angka64 mm = m
        angka64 nn = n
        penunjuk<mengambang64> px = x_
        penunjuk<mengambang64> pg = g_
        penunjuk<mengambang64> pb = b_
        penunjuk<mengambang64> py = y_
        penunjuk<mengambang64> ps = s_
        angka64 r = 0
        selama r < mm {
            mengambang64 rata = 0.0
            angka64 c = 0
            selama c < nn {
                rata = rata + px[r * nn + c]
                c += 1
            }
            rata = rata / mengambang64(nn)
            mengambang64 vr = 0.0
            c = 0
            selama c < nn {
                mengambang64 dv = px[r * nn + c] - rata
                vr = vr + dv * dv
                c += 1
            }
            mengambang64 rs = 1.0 / _tsAkar(vr / mengambang64(nn) + 0.00001)
            ps[r * 2] = rata
            ps[r * 2 + 1] = rs
            c = 0
            selama c < nn {
                py[r * nn + c] = (px[r * nn + c] - rata) * rs * pg[c] + pb[c]
                c += 1
            }
            r += 1
        }
    }
    _tsCatat(["layernorm", y, x, gamma, beta, stat])
    kembali y
}

fungsi _tsM_layernorm(op, dk, keluar_) {
    milik x = op[2]
    milik gamma = op[3]
    milik beta = op[4]
    larik ix = _tsInfo(x, "mundur")
    angka m = ix[4][0]
    angka n = ix[4][1]
    angka dx = 0
    angka dg = 0
    angka db = 0
    jika _tsButuh(x) maka dx = _tsGradAlamat(x) akhir
    jika _tsButuh(gamma) maka dg = _tsGradAlamat(gamma) akhir
    jika _tsButuh(beta) maka db = _tsGradAlamat(beta) akhir
    angka ax = ix[0]
    angka ag = _tsInfo(gamma, "mundur")[0]
    angka as_ = _tsInfo(op[5], "mundur")[0]
    mentah {
        penunjuk<angka64> u = _tsBuf
        angka64 v1 = dx
        angka64 v2 = dg
        angka64 v3 = db
        u[8] = v1
        u[9] = v2
        u[10] = v3
        angka64 v4 = m
        angka64 v5 = n
        u[11] = v4
        u[12] = v5
        angka64 w1 = ax
        angka64 w2 = ag
        angka64 w3 = as_
        angka64 w4 = dk
        _tsKLayerNormMundur(w1, w2, w3, w4)
    }
    kembali 0
}

tak_aman fungsi _tsKLayerNormMundur(angka64 x, angka64 g, angka64 st, angka64 dy) {
    penunjuk<angka64> u = _tsBuf
    angka64 dx = u[8]
    angka64 dg = u[9]
    angka64 db = u[10]
    angka64 m = u[11]
    angka64 n = u[12]
    penunjuk<mengambang64> px = x
    penunjuk<mengambang64> pg = g
    penunjuk<mengambang64> ps = st
    penunjuk<mengambang64> pdy = dy
    penunjuk<mengambang64> pdx = dx
    penunjuk<mengambang64> pdg = dg
    penunjuk<mengambang64> pdb = db
    angka64 r = 0
    selama r < m {
        mengambang64 rata = ps[r * 2]
        mengambang64 rs = ps[r * 2 + 1]
        mengambang64 s1 = 0.0
        mengambang64 s2 = 0.0
        angka64 c = 0
        selama c < n {
            mengambang64 xh = (px[r * n + c] - rata) * rs
            mengambang64 gy = pdy[r * n + c]
            jika dg != 0 maka pdg[c] = pdg[c] + gy * xh akhir
            jika db != 0 maka pdb[c] = pdb[c] + gy akhir
            mengambang64 dxh = gy * pg[c]
            s1 = s1 + dxh
            s2 = s2 + dxh * xh
            c += 1
        }
        jika dx != 0 maka
            mengambang64 fn = mengambang64(n)
            c = 0
            selama c < n {
                mengambang64 xh2 = (px[r * n + c] - rata) * rs
                mengambang64 dxh2 = pdy[r * n + c] * pg[c]
                pdx[r * n + c] = pdx[r * n + c] + rs * (dxh2 - s1 / fn - xh2 * s2 / fn)
                c += 1
            }
        akhir
        r += 1
    }
    kembali 0
}

fungsi tensorEmbedding(tabel, indeks) {
    // ambil baris tabel [V, D] sesuai larik indeks: hasil [panjang indeks, D]
    larik it = _tsF64(tabel, "tensorEmbedding()")
    jika it[3] != 2 maka lempar("tensorEmbedding(): tabel harus [V, D]") akhir
    angka v = it[4][0]
    angka d = it[4][1]
    jika tipe(indeks) != "larik" atau panjang(indeks) < 1 maka lempar("tensorEmbedding(): indeks harus larik bilangan bulat") akhir
    untuk i dalam indeks {
        jika tipe(i) != "angka" atau i != lantai(i) atau i < 0 atau i >= v maka lempar("tensorEmbedding(): indeks harus 0 sampai " + (v - 1)) akhir
    }
    angka n = panjang(indeks)
    milik y = _tsHasil([n, d], [tabel])
    milik ti = _tsHasil([n], [])
    tensorIsi(ti, indeks)
    angka at = it[0]
    angka ay = _tsInfo(y, "tensorEmbedding()")[0]
    angka ai = _tsInfo(ti, "tensorEmbedding()")[0]
    mentah {
        angka64 t_ = at
        angka64 y_ = ay
        angka64 i_ = ai
        angka64 nn = n
        angka64 dd = d
        penunjuk<mengambang64> pt = t_
        penunjuk<mengambang64> py = y_
        penunjuk<mengambang64> pi = i_
        angka64 r = 0
        selama r < nn {
            angka64 baris = angka64(pi[r])
            angka64 c = 0
            selama c < dd {
                py[r * dd + c] = pt[baris * dd + c]
                c += 1
            }
            r += 1
        }
    }
    _tsCatat(["embedding", y, tabel, ti])
    kembali y
}

fungsi _tsM_embedding(op, dk, keluar_) {
    milik tabel = op[2]
    jika tidak _tsButuh(tabel) maka kembali 0 akhir
    angka dt = _tsGradAlamat(tabel)
    angka ai = _tsInfo(op[3], "mundur")[0]
    larik b = tensorBentuk(keluar_)
    angka n = b[0]
    angka d = b[1]
    mentah {
        angka64 g_ = dk
        angka64 t_ = dt
        angka64 i_ = ai
        angka64 nn = n
        angka64 dd = d
        penunjuk<mengambang64> pg = g_
        penunjuk<mengambang64> pt = t_
        penunjuk<mengambang64> pi = i_
        angka64 r = 0
        selama r < nn {
            angka64 baris = angka64(pi[r])
            angka64 c = 0
            selama c < dd {
                pt[baris * dd + c] = pt[baris * dd + c] + pg[r * dd + c]
                c += 1
            }
            r += 1
        }
    }
    kembali 0
}

fungsi tensorDropout(x, peluang) {
    // saat latihan, nolkan tiap elemen dengan peluang itu dan kalikan sisanya 1/(1-peluang)
    jika peluang < 0 atau peluang >= 1 maka lempar("tensorDropout(): peluang harus 0 sampai di bawah 1") akhir
    larik ix = _tsF64(x, "tensorDropout()")
    milik topeng = _tsHasil(ix[4], [])
    larik m = []
    angka skala = 1 / (1 - peluang)
    ulang ix[1] {
        jika acakRentang(0, 1) < peluang maka m = _dorong(m, 0) selain m = _dorong(m, skala) akhir
    }
    tensorIsi(topeng, m)
    kembali tensorKali(x, topeng)
}

fungsi tensorIrisBaris(x, mulai, banyak) {
    // bagian mulai sampai mulai + banyak - 1 di dimensi pertama, mis. satu batch contoh dari [N, ...]
    larik ix = _tsF64(x, "tensorIrisBaris()")
    larik d = ix[4]
    angka m = d[0]
    angka n = ix[1] / m
    jika tipe(mulai) != "angka" atau tipe(banyak) != "angka" atau mulai != lantai(mulai) atau banyak != lantai(banyak) atau mulai < 0 atau banyak < 1 atau mulai + banyak > m maka lempar("tensorIrisBaris(): baris " + mulai + " sampai " + (mulai + banyak - 1) + " di luar tensor " + m + " baris") akhir
    larik bentuk = [banyak]
    angka k = 1
    selama k < panjang(d) {
        bentuk = _dorong(bentuk, d[k])
        k += 1
    }
    milik y = _tsHasil(bentuk, [x])
    angka ax = ix[0] + mulai * n * 8
    _tsSalinF64(ax, _tsInfo(y, "tensorIrisBaris()")[0], banyak * n)
    _tsCatat(["iris", y, x, mulai])
    kembali y
}

fungsi _tsSalinF64(dari_, ke, n) {
    mentah {
        angka64 a = dari_
        angka64 b = ke
        angka64 nn = n
        penunjuk<mengambang64> p = a
        penunjuk<mengambang64> q = b
        angka64 k = 0
        selama k < nn {
            q[k] = p[k]
            k += 1
        }
    }
}

fungsi _tsM_iris(op, dk, keluar_) {
    milik x = op[2]
    jika tidak _tsButuh(x) maka kembali 0 akhir
    angka n = tensorUkuran(x) / tensorBentuk(x)[0]
    angka dx = _tsGradAlamat(x) + op[3] * n * 8
    _tsTambahKe(dk, dx, tensorUkuran(keluar_))
    kembali 0
}

fungsi tensorGabungBaris(daftar) {
    // susun tensor [m_i, n] berurutan menjadi satu tensor [jumlah m_i, n]
    jika tipe(daftar) != "larik" atau panjang(daftar) < 1 maka lempar("tensorGabungBaris(): butuh larik tensor") akhir
    angka n = -1
    angka m = 0
    untuk t dalam daftar {
        larik i = _tsF64(t, "tensorGabungBaris()")
        jika i[3] != 2 maka lempar("tensorGabungBaris(): semua tensor harus 2 dimensi") akhir
        jika n == -1 maka n = i[4][1] akhir
        jika i[4][1] != n maka lempar("tensorGabungBaris(): banyak kolom harus sama") akhir
        m += i[4][0]
    }
    milik y = _tsHasil([m, n], daftar)
    angka ay = _tsInfo(y, "tensorGabungBaris()")[0]
    angka geser = 0
    untuk t2 dalam daftar {
        larik j = _tsInfo(t2, "tensorGabungBaris()")
        _tsSalinF64(j[0], ay + geser * 8, j[1])
        geser += j[1]
    }
    _tsCatat(["gabung", y, daftar])
    kembali y
}

fungsi _tsM_gabung(op, dk, keluar_) {
    angka geser = 0
    untuk t dalam op[2] {
        angka n = tensorUkuran(t)
        jika _tsButuh(t) maka _tsTambahKe(dk + geser * 8, _tsGradAlamat(t), n) akhir
        geser += n
    }
    kembali 0
}

fungsi _tsMundurLapisan(op, dk) {
    teks jenis = op[0]
    jika jenis == "konv" maka kembali _tsM_konv(op, dk, op[1]) akhir
    jika jenis == "maxpool" maka kembali _tsM_maxpool(op, dk, op[1]) akhir
    jika jenis == "rataglobal" maka kembali _tsM_rataglobal(op, dk, op[1]) akhir
    jika jenis == "layernorm" maka kembali _tsM_layernorm(op, dk, op[1]) akhir
    jika jenis == "embedding" maka kembali _tsM_embedding(op, dk, op[1]) akhir
    jika jenis == "iris" maka kembali _tsM_iris(op, dk, op[1]) akhir
    jika jenis == "gabung" maka kembali _tsM_gabung(op, dk, op[1]) akhir
    lempar("tensorMundur(): operasi " + jenis + " belum punya turunan")
}

// optimizer
//
//   milik opt = optimAdam([w1, b1, w2, b2], 0.001)
//   ... hitung rugi, tensorMundur(rugi)
//   optimLangkah(opt)      // perbarui parameter lalu nolkan gradiennya
//   tensorBersihkan()

fungsi optimSGD(params, laju, momentum) {
    // turunan gradien biasa; momentum 0 sampai di bawah 1 (0.9 lazim)
    jika momentum == kosong maka momentum = 0 akhir
    jika laju <= 0 atau momentum < 0 atau momentum >= 1 maka lempar("optimSGD(): laju > 0 dan momentum 0 sampai di bawah 1") akhir
    larik kec = []
    untuk p dalam params {
        _tsF64(p, "optimSGD()")
        kec = _dorong(kec, tensorBuat(tensorBentuk(p)))
    }
    kembali ["sgd", params, laju, momentum, kec]
}

fungsi optimAdam(params, laju, b1, b2) {
    // Adam; bawaan b1 0.9 dan b2 0.999. laju 0.001 titik awal yang aman
    jika b1 == kosong maka b1 = 0.9 akhir
    jika b2 == kosong maka b2 = 0.999 akhir
    jika laju <= 0 maka lempar("optimAdam(): laju harus > 0") akhir
    larik m = []
    larik v = []
    untuk p dalam params {
        _tsF64(p, "optimAdam()")
        m = _dorong(m, tensorBuat(tensorBentuk(p)))
        v = _dorong(v, tensorBuat(tensorBentuk(p)))
    }
    kembali ["adam", params, laju, b1, b2, m, v, 0]
}

fungsi optimLaju(opt, laju) {
    // ganti laju belajar, mis. untuk menurunkannya di putaran akhir
    jika laju <= 0 maka lempar("optimLaju(): laju harus > 0") akhir
    opt[2] = laju
}

fungsi optimLangkah(opt) {
    // perbarui semua parameter dari gradiennya, lalu nolkan gradien itu
    jika tipe(opt) != "larik" atau panjang(opt) < 5 maka lempar("optimLangkah(): butuh hasil optimSGD() atau optimAdam()") akhir
    larik params = opt[1]
    jika opt[0] == "adam" maka opt[7] = opt[7] + 1 akhir
    angka k = 0
    selama k < panjang(params) {
        milik p = params[k]
        larik ip = _tsF64(p, "optimLangkah()")
        angka ap = ip[0]
        angka n = ip[1]
        angka ag = _tsGradAlamat(p)
        jika opt[0] == "sgd" maka
            angka av = _tsInfo(opt[4][k], "optimLangkah()")[0]
            mentah {
                angka64 v1 = ap
                angka64 v2 = ag
                angka64 v3 = av
                angka64 nn = n
                mengambang64 lj = opt[2]
                mengambang64 mo = opt[3]
                penunjuk<mengambang64> pp = v1
                penunjuk<mengambang64> pg = v2
                penunjuk<mengambang64> pv = v3
                angka64 i = 0
                selama i < nn {
                    pv[i] = mo * pv[i] + pg[i]
                    pp[i] = pp[i] - lj * pv[i]
                    pg[i] = 0.0
                    i += 1
                }
            }
        selain
            angka am = _tsInfo(opt[5][k], "optimLangkah()")[0]
            angka av2 = _tsInfo(opt[6][k], "optimLangkah()")[0]
            angka langkah = opt[7]
            angka k1 = 1 - pangkat(opt[3], langkah)
            angka k2 = 1 - pangkat(opt[4], langkah)
            mentah {
                angka64 w1 = ap
                angka64 w2 = ag
                angka64 w3 = am
                angka64 w4 = av2
                angka64 n2 = n
                mengambang64 lj2 = opt[2]
                mengambang64 bb1 = opt[3]
                mengambang64 bb2 = opt[4]
                mengambang64 kk1 = k1
                mengambang64 kk2 = k2
                penunjuk<mengambang64> qp = w1
                penunjuk<mengambang64> qg = w2
                penunjuk<mengambang64> qm = w3
                penunjuk<mengambang64> qv = w4
                angka64 j = 0
                selama j < n2 {
                    mengambang64 g = qg[j]
                    qm[j] = bb1 * qm[j] + (1.0 - bb1) * g
                    qv[j] = bb2 * qv[j] + (1.0 - bb2) * g * g
                    mengambang64 mh = qm[j] / kk1
                    mengambang64 vh = qv[j] / kk2
                    qp[j] = qp[j] - lj2 * mh / (_tsAkar(vh) + 0.00000001)
                    qg[j] = 0.0
                    j += 1
                }
            }
        akhir
        k += 1
    }
}

fungsi optimBebas(opt) {
    // bebaskan memori keadaan optimizer (parameternya tidak)
    jika opt[0] == "sgd" maka
        untuk t dalam opt[4] { tensorBebas(t) }
    selain
        untuk t1 dalam opt[5] { tensorBebas(t1) }
        untuk t2 dalam opt[6] { tensorBebas(t2) }
    akhir
}

// simpan dan muat
//
// Berkas: "LOOPTS01", banyak tensor (8 byte), lalu tiap tensor: panjang nama (8), nama, jenis (8),
// banyak dimensi (8), 4 ukuran (8 byte masing-masing), dan isinya apa adanya (little endian).

fungsi tensorSimpan(daftar, jalur) {
    // daftar: [["nama", tensor], ...]; menulis berkas biner yang dibaca tensorMuat()
    jika tipe(daftar) != "larik" maka lempar("tensorSimpan(): butuh larik [nama, tensor]") akhir
    larik info = []
    untuk pasangan dalam daftar {
        jika tipe(pasangan) != "larik" atau panjang(pasangan) != 2 atau tipe(pasangan[0]) != "teks" maka lempar("tensorSimpan(): tiap isi harus [\"nama\", tensor]") akhir
        info = _dorong(info, _tsInfo(pasangan[1], "tensorSimpan()"))
    }
    angka total = 16
    angka k = 0
    selama k < panjang(daftar) {
        total += 8 + panjang(daftar[k][0]) + 48 + info[k][1] * info[k][2]
        k += 1
    }
    mentah {
        angka64 tt = total
        penunjuk<angka8> buf = alokasi(tt + 8)
        penunjuk<angka64> b64 = alamat(buf)
        teks ajaib = "LOOPTS01"
        penunjuk<angka8> pa = alamat(ajaib)
        angka64 i = 0
        selama i < 8 {
            buf[i] = pa[i]
            i += 1
        }
        angka64 banyak = panjang(daftar)
        b64[1] = banyak
        angka64 pos = 16
        angka64 q = 0
        selama q < banyak {
            angka qq = q
            teks nm = daftar[qq][0]
            angka64 pn = panjang(nm)
            penunjuk<angka8> pnm = alamat(nm)
            penunjuk<angka64> h1 = alamat(buf) + pos
            h1[0] = pn
            pos = pos + 8
            i = 0
            selama i < pn {
                buf[pos + i] = pnm[i]
                i += 1
            }
            pos = pos + pn
            larik inf = info[qq]
            angka64 jen = inf[2]
            angka64 nd = inf[3]
            angka64 al = inf[0]
            angka64 nel = inf[1]
            penunjuk<angka64> h2 = alamat(buf) + pos
            h2[0] = jen
            h2[1] = nd
            angka64 d = 0
            selama d < 4 {
                angka dd = d
                angka64 uk = 1
                jika dd < panjang(inf[4]) maka uk = inf[4][dd] akhir
                h2[2 + d] = uk
                d += 1
            }
            pos = pos + 48
            penunjuk<angka8> src = al
            angka64 nb = nel * jen
            i = 0
            selama i < nb {
                buf[pos + i] = src[i]
                i += 1
            }
            pos = pos + nb
            q += 1
        }
        angka64 fd = syscall(2, jalur, 577, 420)
        jika fd < 0 maka
            bebas(buf)
            lempar("tensorSimpan(): tidak bisa menulis " + jalur)
        akhir
        angka64 tulis = 0
        selama tulis < tt {
            angka64 r = syscall(1, fd, alamat(buf) + tulis, tt - tulis)
            jika r <= 0 maka
                syscall(3, fd)
                bebas(buf)
                lempar("tensorSimpan(): gagal menulis " + jalur)
            akhir
            tulis = tulis + r
        }
        syscall(3, fd)
        bebas(buf)
    }
}

fungsi tensorMuat(jalur) {
    // kebalikan tensorSimpan(): [["nama", tensor], ...]; berkas yang rusak ditolak dengan galat
    larik isi = []
    angka ukuran = 0
    angka alamatBuf = 0
    mentah {
        angka64 fd = syscall(2, jalur, 0, 0)
        jika fd < 0 maka lempar("tensorMuat(): tidak bisa membuka " + jalur) akhir
        angka64 akhirB = syscall(8, fd, 0, 2)
        syscall(8, fd, 0, 0)
        jika akhirB < 16 atau akhirB > 17179869184 maka
            syscall(3, fd)
            lempar("tensorMuat(): " + jalur + " bukan berkas tensor")
        akhir
        penunjuk<angka8> buf = alokasi(akhirB + 8)
        angka64 dapat = 0
        selama dapat < akhirB {
            angka64 r = syscall(0, fd, alamat(buf) + dapat, akhirB - dapat)
            jika r <= 0 maka
                syscall(3, fd)
                bebas(buf)
                lempar("tensorMuat(): gagal membaca " + jalur)
            akhir
            dapat = dapat + r
        }
        syscall(3, fd)
        angka64 ab = alamat(buf)
        ukuran = akhirB
        alamatBuf = ab
    }
    coba {
        isi = _tsUrai(alamatBuf, ukuran, jalur)
    } tangkap {
        _tsBebasAlamat(alamatBuf)
        lempar(e)
    }
    _tsBebasAlamat(alamatBuf)
    kembali isi
}

fungsi _tsBebasAlamat(a) {
    mentah {
        angka64 aa = a
        penunjuk<angka8> p = aa
        bebas(p)
    }
}

fungsi _tsBaca64(a) {
    mentah {
        angka64 aa = a
        penunjuk<angka64> p = aa
        angka64 v = p[0]
        angka h = v
        kembali h
    }
}

fungsi _tsUrai(a, ukuran, jalur) {
    teks galat = "tensorMuat(): " + jalur + " rusak atau bukan berkas tensor"
    teks ajaib = ""
    mentah {
        angka64 aa = a
        penunjuk<angka8> p = aa
        ajaib = bungkusTeks(p, 8)
    }
    jika ajaib != "LOOPTS01" maka lempar(galat) akhir
    angka banyak = _tsBaca64(a + 8)
    jika banyak < 0 atau banyak > 1000000 maka lempar(galat) akhir
    angka pos = 16
    larik h = []
    ulang banyak {
        jika pos + 8 > ukuran maka lempar(galat) akhir
        angka pn = _tsBaca64(a + pos)
        jika pn < 0 atau pn > 4096 atau pos + 8 + pn + 48 > ukuran maka lempar(galat) akhir
        teks nama = ""
        angka an = a + pos + 8
        mentah {
            angka64 x = an
            angka64 xn = pn
            penunjuk<angka8> q = x
            nama = bungkusTeks(q, xn)
        }
        pos += 8 + pn
        angka jen = _tsBaca64(a + pos)
        angka nd = _tsBaca64(a + pos + 8)
        jika (jen != 8 dan jen != 1) atau nd < 1 atau nd > 4 maka lempar(galat) akhir
        larik bentuk = []
        angka d = 0
        selama d < nd {
            angka uk = _tsBaca64(a + pos + 16 + d * 8)
            jika uk < 1 atau uk > 1073741824 maka lempar(galat) akhir
            bentuk = _dorong(bentuk, uk)
            d += 1
        }
        pos += 48
        angka n = 1
        untuk u dalam bentuk { n = n * u }
        jika pos + n * jen > ukuran maka lempar(galat) akhir
        milik t = _tsBaru(bentuk, jen, "tensorMuat()")
        larik it = _tsInfo(t, "tensorMuat()")
        _tsSalinIsi([a + pos, n, jen], it)
        pos += n * jen
        h = _dorong(h, [nama, t])
    }
    kembali h
}

fungsi tensorDariTeks(s) {
    // byte isi teks sebagai tensor angka8 satu dimensi
    s = "" + s
    jika panjang(s) == 0 maka lempar("tensorDariTeks(): teks kosong") akhir
    milik t = tensorBuat8([panjang(s)])
    angka a = _tsInfo(t, "tensorDariTeks()")[0]
    mentah {
        angka64 aa = a
        angka64 n = panjang(s)
        penunjuk<angka8> p = alamat(s)
        penunjuk<angka8> q = aa
        angka64 i = 0
        selama i < n {
            q[i] = p[i]
            i += 1
        }
    }
    kembali t
}

fungsi tensorKeTeks(t) {
    // kebalikan tensorDariTeks()
    larik i = _tsInfo(t, "tensorKeTeks()")
    jika i[2] != 1 maka lempar("tensorKeTeks(): butuh tensor angka8") akhir
    angka a = i[0]
    angka n = i[1]
    mentah {
        angka64 aa = a
        angka64 nn = n
        penunjuk<angka8> p = aa
        kembali bungkusTeks(p, nn)
    }
}
