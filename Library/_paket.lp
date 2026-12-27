// Library/_paket.lp: pengelola paket, dijalankan lewat `loopc paket ...`. Lihat docs/paket.md.
//
//   loopc paket tambah github.com/orang/loop-warna [versi]
//   loopc paket pasang
//   loopc paket perbarui [nama]
//   loopc paket hapus nama
//   loopc paket daftar
//
// Kode paket tidak pernah dijalankan saat dipasang: paket.lp milik paket dibaca sebagai data saja.
pakai http
pakai arsip
pakai berkas

// ------------------------------------------------ paket.lp dan kunci.lp: data Loop, dibaca tanpa dijalankan

fungsi _pkToken(s) {
    // teks, nama, dan tanda baca [ ] , =
    larik h = []
    angka i = 0
    angka n = panjang(s)
    selama i < n {
        teks c = karakter(s, i)
        jika c == "/" dan potong(s, i, 2) == "//" maka
            selama i < n dan karakter(s, i) != "\n" { i += 1 }
        selain
            jika c == "\"" maka
                angka j = i + 1
                teks isi_ = ""
                selama j < n dan karakter(s, j) != "\"" {
                    jika karakter(s, j) == "\\" maka j += 1 akhir
                    isi_ = isi_ + karakter(s, j)
                    j += 1
                }
                jika j >= n maka lempar("teks tidak ditutup") akhir
                h = tambah(h, ["teks", isi_])
                i = j + 1
            selain
                jika c == "[" atau c == "]" atau c == "," atau c == "=" maka
                    h = tambah(h, [c, c])
                    i += 1
                selain
                    jika c == " " atau c == "\n" atau c == "\t" atau c == "\r" maka
                        i += 1
                    selain
                        angka j2 = i
                        selama j2 < n dan cariTeks(" \n\t\r[],=\"", karakter(s, j2)) < 0 { j2 += 1 }
                        h = tambah(h, ["nama", potong(s, i, j2 - i)])
                        i = j2
                    akhir
                akhir
            akhir
        akhir
    }
    kembali h
}

fungsi _pkNilai(t, pos, dalam_) {
    // [nilai, posisi berikutnya]: teks atau larik
    jika pos[0] >= panjang(t) maka lempar("data terpotong") akhir
    // berkas dari paket orang lain: larik bersarang ribuan tingkat bisa menghabiskan tumpukan
    jika dalam_ > 20 maka lempar("larik terlalu dalam") akhir
    larik k = t[pos[0]]
    pos[0] = pos[0] + 1
    jika k[0] == "teks" maka kembali k[1] akhir
    jika k[0] != "[" maka lempar("yang diharapkan teks atau [, bukan '" + k[1] + "'") akhir
    larik h = []
    selama pos[0] < panjang(t) dan t[pos[0]][0] != "]" {
        h = tambah(h, _pkNilai(t, pos, dalam_ + 1))
        jika pos[0] < panjang(t) dan t[pos[0]][0] == "," maka pos[0] = pos[0] + 1 akhir
    }
    jika pos[0] >= panjang(t) maka lempar("[ tidak ditutup") akhir
    pos[0] = pos[0] + 1
    kembali h
}

fungsi _pkBaca(path) {
    // isi berkas data sebagai kamus nama -> nilai; kamus kosong bila berkasnya tidak ada
    larik h = []
    jika tidak berkasAda(path) maka kembali h akhir
    teks s = bacaFileTeks(path)
    coba {
        larik t = _pkToken(s)
        larik pos = [0]
        selama pos[0] < panjang(t) {
            larik k = t[pos[0]]
            jika k[0] != "nama" atau pos[0] + 1 >= panjang(t) atau t[pos[0] + 1][0] != "=" maka lempar("baris harus berbentuk nama = nilai") akhir
            pos[0] = pos[0] + 2
            h = kamusSet(h, k[1], _pkNilai(t, pos, 0))
        }
    } tangkap {
        lempar(path + ": " + e)
    }
    kembali h
}

fungsi _pkAmbil(d, nama, bawaan) {
    untuk e dalam d { jika e[0] == nama maka kembali e[1] akhir }
    kembali bawaan
}

fungsi _pkTeks(x) {
    jika tipe(x) == "teks" maka kembali "\"" + gantiSemua(gantiSemua(x, "\\", "\\\\"), "\"", "\\\"") + "\"" akhir
    larik b = []
    untuk e dalam x { b = tambah(b, _pkTeks(e)) }
    kembali "[" + gabung(b, ", ") + "]"
}

fungsi _pkTulisDaftar(nama, daftar) {
    jika panjang(daftar) == 0 maka kembali nama + " = []\n" akhir
    larik b = []
    untuk e dalam daftar { b = tambah(b, "    " + _pkTeks(e)) }
    kembali nama + " = [\n" + gabung(b, ",\n") + "\n]\n"
}

fungsi _pkTulisProyek(proyek, butuh) {
    teks s = "// Paket yang dipakai proyek ini. Ubah lewat loopc paket tambah, perbarui, dan hapus.\n"
    s = s + "nama = " + _pkTeks(_pkAmbil(proyek, "nama", "proyek")) + "\n"
    s = s + "versi = " + _pkTeks(_pkAmbil(proyek, "versi", "0.1.0")) + "\n"
    s = s + _pkTulisDaftar("butuh", butuh)
    s = s + "// izin tiap paket: \"perintah\", \"berkas\", \"jaringan\", \"lingkungan\", misalnya [\"warna\", \"berkas\"]\n"
    s = s + _pkTulisDaftar("izin", _pkAmbil(proyek, "izin", []))
    s = s + "// paket yang boleh memakai mentah, asm, atau eksternal (berarti boleh semuanya)\n"
    s = s + _pkTulisDaftar("izinkan_rendah", _pkAmbil(proyek, "izinkan_rendah", []))
    berkasTulis("paket.lp", s)
}

fungsi _pkTulisKunci(kunci) {
    teks s = "// Dibuat oleh loopc paket. Ikut disimpan di git, jangan diubah dengan tangan.\n"
    s = s + "// nama, versi, asal, dan SHA-256 isi tiap paket, termasuk paket yang dibutuhkan paket lain.\n"
    berkasTulis("kunci.lp", s + _pkTulisDaftar("kunci", kunci))
}

// ------------------------------------------------ sumber

fungsi _pkNamaDari(sumber) {
    // github.com/orang/loop-warna -> warna
    larik b = pisah(sumber, "/")
    teks n = b[panjang(b) - 1]
    jika mulaiDengan(n, "loop-") maka n = potong(n, 5, panjang(n)) akhir
    jika akhiriDengan(n, ".git") maka n = potong(n, 0, panjang(n) - 4) akhir
    kembali n
}

teks _PK_PUSTAKA = ""        // folder Library, dikirim loopc sebagai argumen pertama

fungsi _pkCekSumber(sumber) {
    jika tidak regexCocok(sumber, "^[a-z0-9.-]+\\.[a-z]+/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$") maka
        lempar("asal paket harus berbentuk host/pemilik/nama, misalnya github.com/orang/loop-warna ('" + sumber + "')")
    akhir
    jika tidak regexCocok(_pkNamaDari(sumber), "^[a-zA-Z_][a-zA-Z0-9_]*$") maka
        lempar("nama paket dari '" + sumber + "' tidak bisa dipakai di `pakai`")
    akhir
    jika berkasAda(_PK_PUSTAKA + _pkNamaDari(sumber) + ".lp") maka
        lempar("nama paket '" + _pkNamaDari(sumber) + "' sama dengan pustaka bawaan, jadi `pakai " + _pkNamaDari(sumber) + "` selalu memuat pustaka bawaan. Paket ini tidak bisa dipakai")
    akhir
}

fungsi _pkUrl(sumber) {
    // LOOP_PAKET_SUMBER mengganti https://, hanya untuk pengujian
    teks dasar = _sistemEnvGet("LOOP_PAKET_SUMBER")
    jika dasar == "" maka kembali "https://" + sumber akhir
    kembali dasar + "/" + sumber
}

fungsi _pkVersiAngka(v) {
    // "v2.10.1" -> [2, 10, 1]; kosong bila bukan versi
    jika mulaiDengan(v, "v") maka v = potong(v, 1, panjang(v)) akhir
    jika tidak regexCocok(v, "^[0-9]+\\.[0-9]+\\.[0-9]+$") maka kembali kosong akhir
    larik h = []
    untuk b dalam pisah(v, ".") { h = tambah(h, keAngka(b)) }
    kembali h
}

fungsi _pkVersiLebih(a, b) {
    angka i = 0
    selama i < 3 {
        jika a[i] != b[i] maka kembali a[i] > b[i] akhir
        i += 1
    }
    kembali salah
}

fungsi _pkTag(sumber) {
    // [[versi, nama tag], ...] dari daftar ref git (protokol HTTP git, tanpa API)
    larik j = httpMinta("GET", _pkUrl(sumber) + ".git/info/refs?service=git-upload-pack", [["waktu", 60]])
    angka st = kamusAmbil(j, "status")
    jika st == 404 maka lempar("'" + sumber + "' tidak ditemukan") akhir
    jika st != 200 maka lempar("gagal membaca daftar versi '" + sumber + "' (status " + st + ")") akhir
    larik h = []
    untuk baris dalam pisah(kamusAmbil(j, "isi"), "\n") {
        angka p = cariTeks(baris, "refs/tags/")
        jika p > 0 dan cariTeks(baris, "^{}") < 0 maka
            teks tag = potong(baris, p + 10, panjang(baris))
            angka nol = cariTeks(tag, " ")
            jika nol >= 0 maka tag = potong(tag, 0, nol) akhir
            milik v = _pkVersiAngka(tag)
            jika v != kosong maka h = tambah(h, [gabung(v, "."), tag]) akhir
        akhir
    }
    kembali h
}

fungsi _pkVersiTerbaru(sumber) {
    larik tag = _pkTag(sumber)
    jika panjang(tag) == 0 maka lempar("'" + sumber + "' belum punya rilis bertanda versi, misalnya v1.0.0") akhir
    larik terbaik = tag[0]
    untuk t dalam tag {
        jika _pkVersiLebih(_pkVersiAngka(t[0]), _pkVersiAngka(terbaik[0])) maka terbaik = t akhir
    }
    kembali terbaik[0]
}

fungsi _pkTagUntuk(sumber, versi) {
    untuk t dalam _pkTag(sumber) {
        jika t[0] == versi maka kembali t[1] akhir
    }
    lempar("'" + sumber + "' tidak punya versi " + versi)
}

// ------------------------------------------------ unduh, sidik, pasang

fungsi _pkSidik(folder, berkas_) {
    // SHA-256 dari semua berkas, diurutkan namanya: nama, panjang, lalu isinya
    larik urut = _pkUrutTeks(berkas_)
    larik data = []
    untuk nm dalam urut {
        teks isi_ = bacaFileTeks(folder + "/" + nm)
        data = _gabungB(data, _bytesDariTeks(nm + "\n" + panjang(isi_) + "\n" + isi_))
    }
    kembali bytesKeHex(_sha256(data))
}

fungsi _pkUrutTeks(a) {
    larik h = []
    untuk x dalam a {
        angka i = 0
        selama i < panjang(h) dan _bandingTeks(h[i], x) < 0 { i += 1 }
        larik baru = potongArray(h, 0, i)
        baru = tambah(baru, x)
        untuk y dalam potongArray(h, i, panjang(h) - i) { baru = tambah(baru, y) }
        h = baru
    }
    kembali h
}

fungsi _bandingTeks(a, b) {
    angka i = 0
    selama i < panjang(a) dan i < panjang(b) {
        angka x = kodeKarakter(karakter(a, i))
        angka y = kodeKarakter(karakter(b, i))
        jika x != y maka kembali x - y akhir
        i += 1
    }
    kembali panjang(a) - panjang(b)
}

fungsi _pkUnduh(nama, sumber, versi, sementara) {
    // unduh satu versi ke folder sementara -> [folder, daftar berkas .lp, sidik]
    teks tag = _pkTagUntuk(sumber, versi)
    teks url = _pkUrl(sumber) + "/archive/refs/tags/" + tag + ".tar.gz"
    jika tidak mulaiDengan(sumber, "github.com/") maka url = _pkUrl(sumber) + "/archive/" + tag + ".tar.gz" akhir
    teks arsip_ = sementara + "/" + nama + ".tar.gz"
    httpUnduh(url, arsip_)
    teks buka = sementara + "/" + nama + "-buka"
    // arsip dari internet: 256 MB setelah dibuka sudah jauh di atas ukuran paket wajar
    arsipBatas(268435456)
    larik semua = tarGzBuka(arsip_, buka)
    berkasHapus(arsip_)
    // GitHub membungkus isinya dalam satu folder nama-versi
    teks akar = ""
    jika panjang(semua) > 0 dan cariTeks(semua[0], "/") > 0 maka akar = potong(semua[0], 0, cariTeks(semua[0], "/") + 1) akhir
    larik lp = []
    untuk f dalam semua {
        jika akar == "" atau mulaiDengan(f, akar) maka
            teks rel = potong(f, panjang(akar), panjang(f))
            jika akhiriDengan(rel, ".lp") maka lp = tambah(lp, rel) akhir
        akhir
    }
    jika cari(lp, nama + ".lp") < 0 maka lempar("paket '" + sumber + "' versi " + versi + " tidak punya " + nama + ".lp di akarnya") akhir
    teks folder = buka
    jika akar != "" maka folder = buka + "/" + potong(akar, 0, panjang(akar) - 1) akhir
    kembali [folder, lp, _pkSidik(folder, lp)]
}

fungsi _pkSalinPaket(asal, berkas_, nama) {
    // pasang ke paket/nama: hanya berkas .lp
    teks tujuan = "paket/" + nama
    jika berkasAda(tujuan) maka eksekusi("rm -rf " + _pkKutip(tujuan)) akhir
    folderBuat("paket")
    folderBuat(tujuan)
    untuk f dalam berkas_ {
        larik b = pisah(f, "/")
        teks jalan = tujuan
        angka i = 0
        selama i < panjang(b) - 1 {
            jalan = jalan + "/" + b[i]
            jika tidak berkasAda(jalan) maka folderBuat(jalan) akhir
            i += 1
        }
        berkasTulis(tujuan + "/" + f, bacaFileTeks(asal + "/" + f))
    }
}

fungsi _pkKutip(s) {
    kembali "'" + gantiSemua(s, "'", "'\\''") + "'"
}

fungsi _pkSelesaikan(butuh, kunci_lama) {
    // unduh semua paket yang dibutuhkan, termasuk kebutuhan paket itu sendiri -> kunci baru.
    // kunci_lama: sidik yang wajib cocok untuk versi yang sudah tercatat
    teks sementara = ".paket-sementara-" + _sistemPID()
    folderBuat(sementara)
    larik kunci = []
    larik siap = []
    milik galat = kosong
    coba {
        larik antre = []
        untuk b dalam butuh { antre = tambah(antre, [b[0], b[1], b[2], "paket.lp"]) }
        angka i = 0
        selama i < panjang(antre) {
            larik a = antre[i]
            i += 1
            angka ada_ = -1
            angka k = 0
            selama k < panjang(kunci) {
                jika kunci[k][0] == a[0] maka ada_ = k akhir
                k += 1
            }
            jika ada_ >= 0 maka
                jika kunci[ada_][1] != a[2] atau kunci[ada_][2] != a[1] maka
                    lempar("paket '" + a[0] + "' diminta dua kali dengan versi berbeda: " + kunci[ada_][2] + " " + kunci[ada_][1] + ", dan " + a[1] + " " + a[2] + " (oleh " + a[3] + "). Samakan versinya di paket.lp")
                akhir
                lewati
            akhir
            // nama dan versi datang dari paket.lp milik paket lain atau kunci.lp, jadi tidak dipercaya:
            // nama dipakai untuk folder, dan nama seperti "../x" dulu bisa menulis di luar proyek
            jika tipe(a[0]) != "teks" atau tipe(a[1]) != "teks" atau tipe(a[2]) != "teks" maka lempar("data paket rusak (oleh " + a[3] + ")") akhir
            _pkCekSumber(a[1])
            jika a[0] != _pkNamaDari(a[1]) maka
                lempar("nama paket '" + a[0] + "' tidak sesuai asalnya " + a[1] + " (seharusnya '" + _pkNamaDari(a[1]) + "', oleh " + a[3] + ")")
            akhir
            jika _pkVersiAngka(a[2]) == kosong atau mulaiDengan(a[2], "v") maka lempar("versi '" + a[2] + "' untuk paket " + a[0] + " tidak sah (oleh " + a[3] + ")") akhir
            cetak "  unduh " + a[0] + " " + a[2] + " dari " + a[1]
            larik u = _pkUnduh(a[0], a[1], a[2], sementara)
            untuk lama dalam kunci_lama {
                jika lama[0] == a[0] dan lama[1] == a[2] dan lama[2] == a[1] dan lama[3] != u[2] maka
                    lempar("isi paket '" + a[0] + "' " + a[2] + " berbeda dari yang tercatat di kunci.lp. Bisa jadi rilisnya diganti diam-diam, jadi tidak dipasang")
                akhir
            }
            kunci = tambah(kunci, [a[0], a[2], a[1], u[2]])
            siap = tambah(siap, [a[0], u[0], u[1]])
            // kebutuhan paket ini, dibaca sebagai data
            untuk b2 dalam _pkAmbil(_pkBaca(u[0] + "/paket.lp"), "butuh", []) {
                jika tipe(b2) != "larik" atau panjang(b2) != 3 maka lempar("paket.lp milik '" + a[0] + "' rusak") akhir
                antre = tambah(antre, [b2[0], b2[1], b2[2], a[0]])
            }
        }
        // semua berhasil diunduh: baru sekarang folder paket/ diubah
        untuk s dalam siap { _pkSalinPaket(s[1], s[2], s[0]) }
    } tangkap {
        galat = e
    }
    eksekusi("rm -rf " + _pkKutip(sementara))
    jika galat != kosong maka lempar(galat) akhir
    kembali kunci
}

fungsi _pkBersihkan(kunci) {
    // hapus folder paket yang tidak lagi tercatat
    jika tidak berkasAda("paket") maka kembali 0 akhir
    untuk f dalam folderIsi("paket") {
        angka dipakai = 0
        untuk k dalam kunci { jika k[0] == f maka dipakai = 1 akhir }
        jika dipakai == 0 maka
            eksekusi("rm -rf " + _pkKutip("paket/" + f))
            cetak "  hapus " + f
        akhir
    }
}

fungsi _pkProyek() {
    milik p = _pkBaca("paket.lp")
    jika panjang(p) == 0 maka
        larik bag = pisah(_pkFolderKini(), "/")
        p = [["nama", bag[panjang(bag) - 1]], ["versi", "0.1.0"]]
    akhir
    kembali p
}

fungsi _pkFolderKini() {
    mentah {
        penunjuk<angka8> b = alokasi(4097)
        angka64 n = syscall(79, b, 4096)
        teks h = "proyek"
        jika n > 0 maka h = bungkusTeks(b, n) akhir
        bebas(b)
        kembali h
    }
}

fungsi _pkPasangUlang(proyek, butuh) {
    larik kunci = _pkSelesaikan(butuh, _pkAmbil(_pkBaca("kunci.lp"), "kunci", []))
    _pkTulisProyek(proyek, butuh)
    _pkTulisKunci(kunci)
    _pkBersihkan(kunci)
    kembali kunci
}

// ------------------------------------------------ perintah

fungsi _pkPerintah(arg) {
    teks cara = "loopc paket tambah github.com/orang/loop-nama [versi] | pasang | perbarui [nama] | hapus nama | daftar"
    jika panjang(arg) < 2 maka
        cetak cara
        kembali 1
    akhir
    teks ca = _sistemEnvGet("LOOP_PAKET_CA")
    jika ca != "" maka tlsPercaya(ca) akhir
    teks apa = arg[1]
    milik proyek = _pkProyek()
    larik butuh = _pkAmbil(proyek, "butuh", [])
    jika apa == "tambah" dan panjang(arg) >= 3 maka
        teks sumber = arg[2]
        jika mulaiDengan(sumber, "https://") maka sumber = potong(sumber, 8, panjang(sumber)) akhir
        _pkCekSumber(sumber)
        teks nama = _pkNamaDari(sumber)
        teks versi = ""
        jika panjang(arg) >= 4 maka versi = arg[3] selain versi = _pkVersiTerbaru(sumber) akhir
        jika _pkVersiAngka(versi) == kosong maka lempar("versi harus berbentuk 1.2.3") akhir
        jika mulaiDengan(versi, "v") maka versi = potong(versi, 1, panjang(versi)) akhir
        larik baru = []
        untuk b dalam butuh { jika b[0] != nama maka baru = tambah(baru, b) akhir }
        baru = tambah(baru, [nama, sumber, versi])
        _pkPasangUlang(proyek, baru)
        cetak "Selesai. Pakai dengan: pakai " + nama
        kembali 0
    akhir
    jika apa == "pasang" maka
        milik kunci = _pkAmbil(_pkBaca("kunci.lp"), "kunci", kosong)
        jika kunci == kosong maka
            _pkPasangUlang(proyek, butuh)
        selain
            // pasang tepat seperti kunci.lp
            larik semua = []
            untuk k dalam kunci { semua = tambah(semua, [k[0], k[2], k[1]]) }
            larik hasil = _pkSelesaikan(semua, kunci)
            _pkBersihkan(hasil)
        akhir
        cetak "Selesai."
        kembali 0
    akhir
    jika apa == "perbarui" maka
        larik baru = []
        untuk b dalam butuh {
            jika panjang(arg) < 3 atau b[0] == arg[2] maka
                teks v = _pkVersiTerbaru(b[1])
                jika v != b[2] maka cetak "  " + b[0] + ": " + b[2] + " -> " + v akhir
                baru = tambah(baru, [b[0], b[1], v])
            selain
                baru = tambah(baru, b)
            akhir
        }
        _pkPasangUlang(proyek, baru)
        cetak "Selesai."
        kembali 0
    akhir
    jika apa == "hapus" dan panjang(arg) >= 3 maka
        larik baru = []
        untuk b dalam butuh { jika b[0] != arg[2] maka baru = tambah(baru, b) akhir }
        jika panjang(baru) == panjang(butuh) maka lempar("'" + arg[2] + "' tidak ada di paket.lp") akhir
        _pkPasangUlang(proyek, baru)
        cetak "Selesai."
        kembali 0
    akhir
    jika apa == "daftar" maka
        untuk k dalam _pkAmbil(_pkBaca("kunci.lp"), "kunci", []) { cetak k[0] + " " + k[1] + "  " + k[2] }
        kembali 0
    akhir
    cetak cara
    kembali 1
}

larik _pk_arg = _sistemArgumen()
jika panjang(_pk_arg) > 1 maka
    _PK_PUSTAKA = _pk_arg[1]
    larik _pk_sisa = [_pk_arg[0]]
    untuk _pk_x dalam potongArray(_pk_arg, 2, panjang(_pk_arg) - 2) { _pk_sisa = tambah(_pk_sisa, _pk_x) }
    _pk_arg = _pk_sisa
akhir
coba {
    _sistemKeluar(_pkPerintah(_pk_arg))
} tangkap {
    tulisStderr("paket: " + e)
    _sistemKeluar(1)
}
