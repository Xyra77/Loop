// Library/basisdata.lp: basis data dalam satu berkas, tanpa server. Pakai dengan: pakai basisdata
//
//   milik db = bdBuka("toko.db")
//   angka id = bdSimpan(db, "barang", [["nama", "Teh"], ["harga", 5000]])
//   cetak bdAmbil(db, "barang", id)
//   cetak bdCari(db, "barang", "nama", "Teh")
//   bdTutup(db)
//
// Catatan berupa kamus dan selalu punya "id". Tabel dibuat sendiri saat pertama dipakai.
// Setiap perubahan dicatat di ujung berkas dan dipaksa sampai ke disk sebelum fungsinya kembali.
// Kalau program atau listrik mati saat menulis, perubahan yang belum selesai dibuang saat dibuka lagi.
//
// Seluruh isi dimuat ke memori, dan satu berkas hanya bisa dibuka satu program pada satu waktu.
pakai struktur
pakai json

// berkas: baris "LOOPBD 1", lalu satu baris per perubahan: crc32 (8 digit heks), spasi, larik JSON operasi
//   ["+", tabel, id, catatan]  ["-", tabel, id]  ["i", tabel, kolom, unik]  ["x", tabel]  ["n", tabel, id berikut]
// db: [tanda, nama, teks, path, fd, tabel, ukuran berkas, operasi tertunda, urungan, sedang transaksi, awet, operasi di berkas]
// tabel: [catatan (peta id -> kamus), id berikut, indeks (peta kolom -> [peta kunci -> peta id, unik])]

angka64 _bdCrcTabel = 0

tak_aman fungsi _bdCrc(penunjuk<angka8> p, angka64 n) -> angka64 {
    penunjuk<angka32> t = _bdCrcTabel
    angka64 i = 0
    angka32 c = 0
    jika t == 0 maka
        t = alokasi(1024)
        selama i < 256 {
            c = i
            angka64 k = 0
            selama k < 8 {
                jika bitAND(c, 1) == 1 maka c = bitXOR(bitKanan(c, 1), 0xedb88320) selain c = bitKanan(c, 1) akhir
                k += 1
            }
            t[i] = c
            i += 1
        }
        _bdCrcTabel = alamat(t)
    akhir
    c = 0xffffffff
    i = 0
    selama i < n {
        c = bitXOR(t[bitAND(bitXOR(c, p[i]), 255)], bitKanan(c, 8))
        i += 1
    }
    kembali bitXOR(c, 0xffffffff)
}

fungsi _bdSidik(s) {
    // crc32 sebagai 8 digit heksadesimal
    mentah {
        angka64 c = _bdCrc(alamat(s), panjang(s))
        teks d = "0123456789abcdef"
        teks h = ""
        angka64 g = 28
        selama g >= 0 {
            h = h + karakter(d, bitAND(bitKanan(c, g), 15))
            g -= 4
        }
        kembali h
    }
}

fungsi _bdKolom(catatan, nama) {
    // kamusAmbil() bawaan mengembalikan "" bila tidak ada; di sini harus bisa dibedakan
    untuk e dalam catatan { jika e[0] == nama maka kembali e[1] akhir }
    kembali kosong
}

fungsi _bdCek(db, nama) {
    jika tipe(db) != "basisdata" maka lempar(nama + "() butuh hasil bdBuka()") akhir
    jika db[4] < 0 maka lempar(nama + "(): basis data sudah ditutup") akhir
}

fungsi _bdStat(tujuan, nomor) {
    // [perangkat, inode, ukuran]; nomor 5 = fstat(fd), 4 = stat(path)
    mentah {
        penunjuk<angka64> b = alokasi(160)
        larik h = [0, 0, 0]
        jika syscall(nomor, tujuan, b) == 0 maka h = [b[0], b[1], b[6]] akhir
        bebas(b)
        kembali h
    }
}

fungsi _bdBukaBerkas(path) {
    // buka dan kunci. Berkas bisa diganti program lain di antara membuka dan mengunci, jadi diperiksa ulang
    selama benar {
        angka fd = _syscall(2, path, 525378, 384)
        jika fd < 0 maka lempar("bdBuka(): tidak bisa membuka '" + path + "'") akhir
        jika _syscall(73, fd, 6) < 0 maka
            _syscall(3, fd)
            lempar("bdBuka(): '" + path + "' sedang dipakai program lain")
        akhir
        larik a = _bdStat(fd, 5)
        larik b = _bdStat(path, 4)
        jika a[0] == b[0] dan a[1] == b[1] maka kembali fd akhir
        _syscall(3, fd)
    }
}

fungsi _bdFolder(path) {
    // paksa nama berkas baru tercatat di foldernya
    angka i = panjang(path) - 1
    selama i >= 0 dan karakter(path, i) != "/" { i -= 1 }
    teks f = "."
    jika i == 0 maka f = "/" akhir
    jika i > 0 maka f = potong(path, 0, i) akhir
    angka fd = _syscall(2, f, 65536, 0)
    jika fd >= 0 maka
        _syscall(74, fd)
        _syscall(3, fd)
    akhir
}

fungsi _bdTulisSemua(fd, s) {
    // 0 bila beres, selain itu kode galat
    mentah {
        penunjuk<angka8> p = alamat(s)
        angka64 n = panjang(s)
        angka64 i = 0
        selama i < n {
            angka64 w = syscall(1, fd, p + i, n - i)
            jika w <= 0 dan w != 0 - 4 maka kembali w - 1 akhir
            jika w > 0 maka i += w akhir
        }
        kembali 0
    }
}

fungsi bdBuka(path, awet) {
    // awet = salah: tidak menunggu disk. Jauh lebih cepat, tapi perubahan beberapa detik terakhir
    // bisa hilang bila listrik mati (tidak bila hanya programnya yang mati)
    jika tipe(path) != "teks" maka lempar("bdBuka() butuh path") akhir
    jika awet == kosong maka awet = benar akhir
    angka fd = _bdBukaBerkas(path)
    milik db = [_tandaObjek(), "basisdata", "[Basisdata " + path + "]", path, fd, petaBaru(), 0, [], [], salah, awet, 0]
    coba {
        _bdMuat(db)
    } tangkap {
        _syscall(3, fd)
        db[4] = 0 - 1
        lempar(e)
    }
    // lebih dari separuh isinya sudah usang: rapikan sekalian
    jika db[6] > 1048576 maka
        angka hidup = 0
        untuk t dalam petaNilai(db[5]) { hidup += petaUkuran(t[0]) }
        jika db[11] > hidup * 2 + 1000 maka bdRapikan(db) akhir
    akhir
    kembali db
}

fungsi _bdMuat(db) {
    angka fd = db[4]
    angka ukuran = _bdStat(fd, 5)[2]
    teks kepala = "LOOPBD 1\n"
    angka sah = 0
    angka baris = 1
    angka rusak = 0
    milik galat = kosong
    mentah {
        angka64 n = ukuran
        penunjuk<angka8> p = alokasi(n + 1)
        angka64 i = 0
        angka64 r = 1
        selama i < n dan r > 0 {
            r = syscall(0, fd, p + i, n - i)
            jika r > 0 maka i += r akhir
        }
        n = i
        // kepala
        penunjuk<angka8> k = alamat(kepala)
        i = 0
        selama i < 9 dan i < n dan galat == kosong {
            jika p[i] != k[i] maka galat = "bukan basis data Loop" akhir
            i += 1
        }
        jika galat == kosong dan n >= 9 maka
            sah = 9
            angka64 awal = 9
            i = 9
            selama i < n dan galat == kosong {
                jika p[i] == 10 maka
                    baris += 1
                    teks s = ""
                    milik ops = kosong
                    jika i - awal > 9 maka
                        s = bungkusTeks(p + awal, i - awal)
                        jika potong(s, 8, 1) == " " maka
                            teks isi_ = potong(s, 9, panjang(s))
                            jika _bdSidik(isi_) == potong(s, 0, 8) maka ops = jsonUrai(isi_) akhir
                        akhir
                    akhir
                    jika ops == kosong maka
                        // boleh rusak hanya di ujung; kalau masih ada baris sah sesudahnya, ini bukan sisa tulis
                        jika rusak == 0 maka rusak = baris akhir
                    selain
                        jika rusak > 0 maka
                            galat = "isinya rusak di baris " + rusak + ". Pulihkan dari cadangan"
                        selain
                            untuk o dalam ops { _bdTerap(db, o) }
                            db[11] = db[11] + panjang(ops)
                            sah = i + 1
                        akhir
                    akhir
                    awal = i + 1
                akhir
                i += 1
            }
        akhir
        bebas(p)
    }
    jika galat != kosong maka lempar("bdBuka(): '" + db[3] + "' " + galat) akhir
    db[8] = []
    jika sah < ukuran atau sah == 0 maka _syscall(77, fd, sah) akhir
    jika sah == 0 maka
        jika _bdTulisSemua(fd, kepala) != 0 maka lempar("bdBuka(): tidak bisa menulis '" + db[3] + "'") akhir
        sah = 9
        _syscall(74, fd)
        _bdFolder(db[3])
    akhir
    db[6] = sah
}

fungsi _bdTabel(db, nama) {
    milik t = petaAmbil(db[5], nama)
    jika t == kosong maka
        t = [petaBaru(), 1, petaBaru()]
        petaIsi(db[5], nama, t)
    akhir
    kembali t
}

fungsi _bdSalin(x) {
    // salinan sampai ke dalam, supaya mengubah hasil pencarian tidak mengubah isi basis data
    jika tipe(x) != "larik" maka kembali x akhir
    larik h = []
    untuk e dalam x { h = tambah(h, _bdSalin(e)) }
    kembali h
}

fungsi _bdIndeksHapus(t, id, catatan) {
    untuk ix dalam petaPasangan(t[2]) {
        jika kamusAda(catatan, ix[0]) maka
            teks k = jsonTeks(_bdKolom(catatan, ix[0]))
            milik ids = petaAmbil(ix[1][0], k)
            jika ids != kosong maka
                petaHapus(ids, id)
                jika petaUkuran(ids) == 0 maka petaHapus(ix[1][0], k) akhir
            akhir
        akhir
    }
}

fungsi _bdIndeksIsi(ix, kolom, id, catatan) {
    jika kamusAda(catatan, kolom) maka
        teks k = jsonTeks(_bdKolom(catatan, kolom))
        milik ids = petaAmbil(ix[0], k)
        jika ids == kosong maka
            ids = petaBaru()
            petaIsi(ix[0], k, ids)
        akhir
        petaIsi(ids, id, benar)
    akhir
}

fungsi _bdTaruh(t, id, catatan) {
    // isi atau hapus (catatan kosong) satu catatan beserta indeksnya
    milik lama = petaAmbil(t[0], id)
    jika lama != kosong maka _bdIndeksHapus(t, id, lama) akhir
    jika catatan == kosong maka
        petaHapus(t[0], id)
    selain
        petaIsi(t[0], id, catatan)
        untuk ix dalam petaPasangan(t[2]) { _bdIndeksIsi(ix[1], ix[0], id, catatan) }
        jika id >= t[1] maka t[1] = id + 1 akhir
    akhir
}

fungsi _bdTerap(db, o) {
    // jalankan satu operasi di memori dan catat cara mengurungkannya
    teks jenis = o[0]
    jika jenis == "x" maka
        db[8] = _dorong(db[8], ["x", o[1], petaAmbil(db[5], o[1])])
        petaHapus(db[5], o[1])
        kembali 0
    akhir
    milik ada_ = petaAda(db[5], o[1])
    milik t = _bdTabel(db, o[1])
    jika tidak ada_ maka db[8] = _dorong(db[8], ["x", o[1], kosong]) akhir
    jika jenis == "+" atau jenis == "-" maka
        milik baru = kosong
        jika jenis == "+" maka baru = o[3] akhir
        db[8] = _dorong(db[8], ["c", o[1], o[2], petaAmbil(t[0], o[2]), t[1]])
        _bdTaruh(t, o[2], baru)
    akhir
    jika jenis == "n" maka
        db[8] = _dorong(db[8], ["n", o[1], t[1]])
        t[1] = o[2]
    akhir
    jika jenis == "i" maka
        db[8] = _dorong(db[8], ["i", o[1], o[2], petaAmbil(t[2], o[2])])
        larik ix = [petaBaru(), o[3]]
        untuk c dalam petaPasangan(t[0]) { _bdIndeksIsi(ix, o[2], c[0], c[1]) }
        petaIsi(t[2], o[2], ix)
    akhir
}

fungsi _bdUrungkan(db) {
    angka i = panjang(db[8]) - 1
    selama i >= 0 {
        larik u = db[8][i]
        jika u[0] == "x" maka
            jika u[2] == kosong maka petaHapus(db[5], u[1]) selain petaIsi(db[5], u[1], u[2]) akhir
        selain
            milik t = petaAmbil(db[5], u[1])
            jika u[0] == "c" maka
                _bdTaruh(t, u[2], u[3])
                t[1] = u[4]
            akhir
            jika u[0] == "n" maka t[1] = u[2] akhir
            jika u[0] == "i" maka
                jika u[3] == kosong maka petaHapus(t[2], u[2]) selain petaIsi(t[2], u[2], u[3]) akhir
            akhir
        akhir
        i -= 1
    }
    db[7] = []
    db[8] = []
}

fungsi _bdTulis(db) {
    // tulis semua operasi tertunda sebagai satu baris: tercatat semua atau tidak sama sekali
    jika panjang(db[7]) == 0 maka
        db[8] = []
        kembali 0
    akhir
    teks isi_ = jsonTeks(db[7])
    teks b = _bdSidik(isi_) + " " + isi_ + "\n"
    angka g = _bdTulisSemua(db[4], b)
    jika g == 0 dan db[10] == benar maka g = _syscall(75, db[4]) akhir
    jika g != 0 maka
        _syscall(77, db[4], db[6])
        _bdUrungkan(db)
        lempar("basis data: gagal menulis ke disk, perubahan dibatalkan")
    akhir
    db[6] = db[6] + panjang(b)
    db[11] = db[11] + panjang(db[7])
    db[7] = []
    db[8] = []
}

fungsi _bdKerja(db, o) {
    db[7] = _dorong(db[7], o)
    _bdTerap(db, o)
    jika db[9] == salah maka _bdTulis(db) akhir
}

fungsi _bdNama(x, nama) {
    jika tipe(x) != "teks" maka lempar(nama + "(): nama tabel dan kolom harus teks") akhir
    jika x == "" maka lempar(nama + "(): nama tidak boleh kosong") akhir
}

fungsi _bdCatatan(x, nama) {
    // bentuk baku lewat JSON: peta jadi kamus, dan yang tidak bisa disimpan ketahuan di sini
    jika tipe(x) == "peta" maka x = petaPasangan(x) akhir
    milik h = kosong
    jika tipe(x) == "larik" maka h = jsonUrai(jsonTeks(x)) akhir
    milik sah = tipe(x) == "larik"
    jika sah maka
        untuk e dalam h {
            jika tipe(e) != "larik" maka
                sah = salah
            selain
                jika panjang(e) != 2 maka
                    sah = salah
                selain
                    jika tipe(e[0]) != "teks" maka sah = salah akhir
                akhir
            akhir
        }
    akhir
    jika tidak sah maka lempar(nama + "(): catatan harus kamus, mis. [[\"nama\", \"Teh\"]]") akhir
    kembali h
}

fungsi _bdCekUnik(t, id, catatan, nama) {
    untuk ix dalam petaPasangan(t[2]) {
        jika ix[1][1] == benar dan kamusAda(catatan, ix[0]) maka
            milik v = _bdKolom(catatan, ix[0])
            milik ids = petaAmbil(ix[1][0], jsonTeks(v))
            jika v != kosong dan ids != kosong maka
                untuk k dalam petaKunci(ids) {
                    jika k != id maka lempar(nama + "(): " + ix[0] + " '" + v + "' sudah dipakai") akhir
                }
            akhir
        akhir
    }
}

fungsi _bdIdSah(id) {
    jika tipe(id) != "angka" maka kembali salah akhir
    kembali id >= 1 dan id == lantai(id) dan id < 4503599627370496
}

fungsi bdSimpan(db, tabel, catatan) {
    // simpan catatan baru dan kembalikan id-nya. Kalau catatannya sudah berisi "id", yang lama diganti
    _bdCek(db, "bdSimpan")
    _bdNama(tabel, "bdSimpan")
    larik c = _bdCatatan(catatan, "bdSimpan")
    larik t = petaAmbil(db[5], tabel, [petaBaru(), 1, petaBaru()])
    milik id = _bdKolom(c, "id")
    jika id == kosong maka id = t[1] akhir
    jika tidak _bdIdSah(id) maka lempar("bdSimpan(): id harus bilangan bulat mulai 1") akhir
    larik baru = [["id", id]]
    untuk e dalam c { jika e[0] != "id" maka baru = tambah(baru, e) akhir }
    _bdCekUnik(t, id, baru, "bdSimpan")
    _bdKerja(db, ["+", tabel, id, baru])
    kembali id
}

fungsi bdUbah(db, tabel, id, perubahan) {
    // ganti sebagian isi catatan; salah bila id-nya tidak ada
    _bdCek(db, "bdUbah")
    larik p = _bdCatatan(perubahan, "bdUbah")
    jika kamusAda(p, "id") maka lempar("bdUbah(): id tidak bisa diubah") akhir
    milik t = petaAmbil(db[5], tabel)
    jika t == kosong maka kembali salah akhir
    milik lama = petaAmbil(t[0], id)
    jika lama == kosong maka kembali salah akhir
    larik baru = _bdSalin(lama)
    untuk e dalam p { baru = kamusSet(baru, e[0], e[1]) }
    _bdCekUnik(t, id, baru, "bdUbah")
    _bdKerja(db, ["+", tabel, id, baru])
    kembali benar
}

fungsi bdHapus(db, tabel, id) {
    // salah bila id-nya tidak ada
    _bdCek(db, "bdHapus")
    milik t = petaAmbil(db[5], tabel)
    jika t == kosong maka kembali salah akhir
    jika tidak petaAda(t[0], id) maka kembali salah akhir
    _bdKerja(db, ["-", tabel, id])
    kembali benar
}

fungsi bdAmbil(db, tabel, id) {
    // kosong bila tidak ada
    _bdCek(db, "bdAmbil")
    milik t = petaAmbil(db[5], tabel)
    jika t == kosong maka kembali kosong akhir
    kembali _bdSalin(petaAmbil(t[0], id))
}

fungsi bdSemua(db, tabel) {
    // urut menurut id
    _bdCek(db, "bdSemua")
    milik t = petaAmbil(db[5], tabel)
    jika t == kosong maka kembali [] akhir
    larik h = []
    untuk id dalam urut(petaKunci(t[0])) { h = tambah(h, _bdSalin(petaAmbil(t[0], id))) }
    kembali h
}

fungsi bdJumlah(db, tabel) {
    _bdCek(db, "bdJumlah")
    milik t = petaAmbil(db[5], tabel)
    jika t == kosong maka kembali 0 akhir
    kembali petaUkuran(t[0])
}

fungsi bdTabel(db) {
    // nama semua tabel
    _bdCek(db, "bdTabel")
    kembali petaKunci(db[5])
}

fungsi bdCari(db, tabel, kolom, nilai) {
    // catatan yang kolomnya persis sama dengan nilai. Langsung ketemu bila kolomnya punya indeks
    _bdCek(db, "bdCari")
    milik t = petaAmbil(db[5], tabel)
    larik h = []
    jika t == kosong maka kembali h akhir
    teks k = jsonTeks(nilai)
    milik ix = petaAmbil(t[2], kolom)
    jika ix != kosong maka
        milik ids = petaAmbil(ix[0], k)
        jika ids == kosong maka kembali h akhir
        untuk id dalam urut(petaKunci(ids)) { h = tambah(h, _bdSalin(petaAmbil(t[0], id))) }
        kembali h
    akhir
    larik nomor = []
    untuk c dalam petaPasangan(t[0]) {
        jika kamusAda(c[1], kolom) maka
            milik v = _bdKolom(c[1], kolom)
            jika tipe(v) == tipe(nilai) atau tipe(v) == "larik" maka
                jika jsonTeks(v) == k maka nomor = tambah(nomor, c[0]) akhir
            akhir
        akhir
    }
    untuk id2 dalam urut(nomor) { h = tambah(h, _bdSalin(petaAmbil(t[0], id2))) }
    kembali h
}

fungsi bdSaring(db, tabel, fungsi_) {
    // catatan yang membuat fungsi_(catatan) menghasilkan benar
    larik h = []
    untuk c dalam bdSemua(db, tabel) { jika fungsi_(c) == benar maka h = tambah(h, c) akhir }
    kembali h
}

fungsi bdIndeks(db, tabel, kolom, unik) {
    // percepat bdCari() pada kolom itu. unik = benar: nilai kembar ditolak. Cukup dibuat sekali
    _bdCek(db, "bdIndeks")
    _bdNama(tabel, "bdIndeks")
    _bdNama(kolom, "bdIndeks")
    unik = unik == benar
    milik t = petaAmbil(db[5], tabel)
    jika t != kosong maka
        milik lama = petaAmbil(t[2], kolom)
        jika lama != kosong maka
            jika lama[1] == unik maka kembali salah akhir
        akhir
        jika unik maka
            milik lihat = petaBaru()
            untuk c dalam petaNilai(t[0]) {
                jika _bdKolom(c, kolom) != kosong maka
                    teks k = jsonTeks(_bdKolom(c, kolom))
                    jika petaAda(lihat, k) maka lempar("bdIndeks(): " + kolom + " " + k + " dipakai lebih dari satu catatan") akhir
                    petaIsi(lihat, k, benar)
                akhir
            }
        akhir
    akhir
    _bdKerja(db, ["i", tabel, kolom, unik])
    kembali benar
}

fungsi bdHapusTabel(db, tabel) {
    _bdCek(db, "bdHapusTabel")
    jika tidak petaAda(db[5], tabel) maka kembali salah akhir
    _bdKerja(db, ["x", tabel])
    kembali benar
}

// transaksi: beberapa perubahan yang tercatat semua atau tidak sama sekali

fungsi bdMulai(db) {
    _bdCek(db, "bdMulai")
    jika db[9] maka lempar("bdMulai(): transaksi sebelumnya belum selesai") akhir
    db[9] = benar
}

fungsi bdSelesai(db) {
    _bdCek(db, "bdSelesai")
    jika tidak db[9] maka lempar("bdSelesai(): tidak ada transaksi") akhir
    db[9] = salah
    _bdTulis(db)
}

fungsi bdBatal(db) {
    _bdCek(db, "bdBatal")
    jika tidak db[9] maka lempar("bdBatal(): tidak ada transaksi") akhir
    db[9] = salah
    _bdUrungkan(db)
}

fungsi bdTransaksi(db, fungsi_) {
    // jalankan fungsi_(db); kalau melempar galat, semua perubahannya dibatalkan
    bdMulai(db)
    milik hasil = kosong
    coba {
        hasil = fungsi_(db)
    } tangkap {
        jika db[9] maka bdBatal(db) akhir
        lempar(e)
    }
    bdSelesai(db)
    kembali hasil
}

fungsi _bdBaris(ops) {
    teks s = jsonTeks(ops)
    kembali _bdSidik(s) + " " + s + "\n"
}

fungsi bdRapikan(db) {
    // tulis ulang berkas tanpa catatan usang. Berkas lama baru diganti setelah yang baru lengkap di disk
    _bdCek(db, "bdRapikan")
    jika db[9] maka lempar("bdRapikan(): selesaikan transaksi dulu") akhir
    teks sementara = db[3] + ".baru"
    _syscall(87, sementara)
    angka fd = _syscall(2, sementara, 525506, 384)
    jika fd < 0 maka lempar("bdRapikan(): tidak bisa membuat '" + sementara + "'") akhir
    angka g = _syscall(73, fd, 6)
    angka jumlah_ = 0
    angka ukuran = 9
    jika g == 0 maka g = _bdTulisSemua(fd, "LOOPBD 1\n") akhir
    untuk t dalam petaPasangan(db[5]) {
        larik ops = [["n", t[0], t[1][1]]]
        untuk ix dalam petaPasangan(t[1][2]) { ops = tambah(ops, ["i", t[0], ix[0], ix[1][1]]) }
        untuk c dalam petaPasangan(t[1][0]) {
            ops = tambah(ops, ["+", t[0], c[0], c[1]])
            jika panjang(ops) >= 500 maka
                teks b = _bdBaris(ops)
                jika g == 0 maka g = _bdTulisSemua(fd, b) akhir
                ukuran += panjang(b)
                jumlah_ += panjang(ops)
                ops = []
            akhir
        }
        jika panjang(ops) > 0 maka
            teks b2 = _bdBaris(ops)
            jika g == 0 maka g = _bdTulisSemua(fd, b2) akhir
            ukuran += panjang(b2)
            jumlah_ += panjang(ops)
        akhir
    }
    jika g == 0 maka g = _syscall(74, fd) akhir
    jika g == 0 maka g = _syscall(82, sementara, db[3]) akhir
    jika g != 0 maka
        _syscall(3, fd)
        _syscall(87, sementara)
        lempar("bdRapikan(): gagal menulis, berkas lama tidak diubah")
    akhir
    _bdFolder(db[3])
    _syscall(3, db[4])
    db[4] = fd
    db[6] = ukuran
    db[11] = jumlah_
    kembali benar
}

fungsi bdTutup(db) {
    // transaksi yang belum selesai dibatalkan
    jika tipe(db) != "basisdata" maka lempar("bdTutup() butuh hasil bdBuka()") akhir
    jika db[4] < 0 maka kembali salah akhir
    jika db[9] maka bdBatal(db) akhir
    jika db[10] == salah maka _syscall(75, db[4]) akhir
    _syscall(3, db[4])
    db[4] = 0 - 1
    kembali benar
}
