// Library/peladen.lp: server HTTP. Pakai dengan: pakai peladen
//
//   fungsi salam(m) { kembali "<h1>Halo</h1>" }
//   milik p = peladenBaru()
//   peladenRute(p, "GET", "/", salam)
//   peladenJalan(p, 8080)
//
// Fungsi rute menerima permintaan m (dibaca dengan mintaParam, mintaKueri, mintaForm, mintaJson, ...)
// dan mengembalikan teks HTML atau hasil balasTeks, balasJson, balasAlih, balasBerkas, dan kawan-kawan.
// Galat di dalam rute dibalas dengan status 500 dan tidak mematikan server.
//
// Banyak koneksi dilayani bersamaan: membaca permintaan dan mengirim balasan dikerjakan proses anak,
// jadi klien yang lambat tidak menahan klien lain. Fungsi rute tetap dijalankan satu per satu di proses
// utama, jadi variabel global dan basis data di dalam rute aman dipakai tanpa kunci.
pakai _http
pakai json

// peladen: [tanda, nama, teks, rute, folder, pilihan, jalan]
fungsi peladenBaru(pilihan) {
    // pilihan (kamus): maks = ukuran isi terbesar (1 MB), waktu = batas detik per permintaan (15),
    // catat = cetak tiap permintaan (benar), sertifikat dan kunci = berkas PEM untuk HTTPS
    larik pil = [1048576, 15, benar, kosong, kosong, kosong]
    untuk e dalam _pasangan(pilihan) {
        angka i = cari(["maks", "waktu", "catat", "sertifikat", "kunci"], e[0])
        jika i < 0 maka lempar("peladenBaru(): pilihan '" + e[0] + "' tidak dikenal") akhir
        pil[i] = e[1]
    }
    jika (pil[3] == kosong) != (pil[4] == kosong) maka lempar("peladenBaru(): HTTPS butuh pilihan sertifikat dan kunci sekaligus") akhir
    // diperiksa sekarang, supaya kesalahan berkas ketahuan sebelum server jalan
    jika pil[3] != kosong maka pil[5] = _tlsServerSiapkan(pil[3], pil[4]) akhir
    kembali [_tandaObjek(), "peladen", "[Peladen]", [], [], pil, 0]
}

fungsi _peladenCek(p, nama) {
    jika tipe(p) != "peladen" maka lempar(nama + "() butuh hasil peladenBaru()") akhir
}

fungsi peladenRute(p, metode, pola, fungsi_) {
    // pola: "/barang/:id" cocok dengan "/barang/7". Rute yang didaftarkan duluan menang
    _peladenCek(p, "peladenRute")
    jika tidak mulaiDengan(pola, "/") maka lempar("peladenRute(): pola harus diawali /") akhir
    p[3] = tambah(p[3], [_ubahHuruf(metode, 97, 122, 0 - 32), pisah(potong(pola, 1, panjang(pola)), "/"), fungsi_])
    kembali p
}

fungsi peladenFolder(p, awalan, folder) {
    // sajikan isi folder di bawah awalan, mis. peladenFolder(p, "/aset", "publik")
    _peladenCek(p, "peladenFolder")
    jika tidak mulaiDengan(awalan, "/") maka lempar("peladenFolder(): awalan harus diawali /") akhir
    selama akhiriDengan(awalan, "/") { awalan = potong(awalan, 0, panjang(awalan) - 1) }
    teks asli = _jalurAsli(folder)
    jika asli == "" maka lempar("peladenFolder(): folder '" + folder + "' tidak ada") akhir
    p[4] = tambah(p[4], [awalan, asli])
    kembali p
}

fungsi _fdJalur(fd) {
    // path sebenarnya dari berkas yang sudah dibuka, semua symlink sudah diikuti
    mentah {
        penunjuk<angka8> b = alokasi(4097)
        angka64 n = syscall(89, "/proc/self/fd/" + fd, b, 4096)
        teks h = ""
        jika n > 0 maka h = bungkusTeks(b, n) akhir
        bebas(b)
        kembali h
    }
}

fungsi _jalurAsli(path) {
    // 2097152 = O_PATH, 65536 = O_DIRECTORY
    angka fd = _syscall(2, path, 2097152 + 65536, 0)
    jika fd < 0 maka kembali "" akhir
    teks h = _fdJalur(fd)
    _syscall(3, fd)
    kembali h
}

// permintaan: [tanda, nama, teks, metode, jalur, param, kueri mentah, kepala, wadah isi, ip, bagian jalur]

fungsi mintaMetode(m) {
    kembali m[3]
}

fungsi mintaJalur(m) {
    kembali m[4]
}

fungsi mintaParam(m, nama) {
    // bagian jalur bertanda titik dua di pola rute
    kembali _ambilPasangan(m[5], nama)
}

fungsi _ambilPasangan(daftar, nama, bawaan) {
    untuk e dalam daftar { jika e[0] == nama maka kembali e[1] akhir }
    kembali bawaan
}

fungsi mintaKueri(m, nama, bawaan) {
    // tanpa nama: semua isian sebagai kamus
    jika nama == kosong maka kembali _kueriUrai(m[6]) akhir
    kembali _ambilPasangan(_kueriUrai(m[6]), nama, bawaan)
}

fungsi mintaHeader(m, nama) {
    kembali _httpCari(m[7], nama)
}

fungsi mintaIP(m) {
    kembali m[9]
}

// isi permintaan disimpan sebagai data Loop biasa, ["teks", isi] atau ["byte", larik], bukan alamat
// memori: fungsi rute bisa mengubah apa saja di objek permintaan tanpa bisa menyentuh memori lain

fungsi _mintaIsiData(m, nama) {
    jika tipe(m) != "permintaan" maka lempar(nama + "() butuh permintaan dari peladen") akhir
    milik i = m[8]
    jika tipe(i) != "larik" maka lempar(nama + "(): permintaan rusak") akhir
    jika panjang(i) != 2 maka lempar(nama + "(): permintaan rusak") akhir
    kembali i
}

fungsi mintaIsi(m) {
    milik i = _mintaIsiData(m, "mintaIsi")
    jika i[0] != "teks" maka lempar("isi permintaan berupa data biner, pakai mintaByte()") akhir
    kembali i[1]
}

fungsi mintaByte(m) {
    milik i = _mintaIsiData(m, "mintaByte")
    jika i[0] == "byte" maka kembali i[1] akhir
    kembali _bytesDariTeks(i[1])
}

fungsi mintaForm(m, nama, bawaan) {
    // isi <form method="post">; tanpa nama: semua isian sebagai kamus
    milik jenis = mintaHeader(m, "content-type")
    larik isian = []
    jika jenis != kosong maka
        jika mulaiDengan(_ubahHuruf(jenis, 65, 90, 32), "application/x-www-form-urlencoded") maka isian = _kueriUrai(mintaIsi(m)) akhir
    akhir
    jika nama == kosong maka kembali isian akhir
    kembali _ambilPasangan(isian, nama, bawaan)
}

fungsi mintaJson(m) {
    kembali jsonUrai(mintaIsi(m))
}

fungsi mintaKue(m, nama) {
    // nilai cookie, atau kosong
    untuk e dalam m[7] {
        jika e[0] == "cookie" maka
            untuk b dalam pisah(e[1], ";") {
                teks t = trim(b)
                angka p = cariTeks(t, "=")
                jika p > 0 maka
                    jika potong(t, 0, p) == nama maka kembali urlUrai(potong(t, p + 1, panjang(t))) akhir
                akhir
            }
        akhir
    }
    kembali kosong
}

// balasan: [tanda, nama, teks, status, kepala, isi, path berkas atau kosong]

fungsi _balas(status, jenis, isi_) {
    jika status == kosong maka status = 200 akhir
    jika tipe(status) != "angka" maka lempar("status balasan harus angka") akhir
    jika status < 200 atau status > 599 maka lempar("status balasan harus 200 sampai 599") akhir
    kembali [_tandaObjek(), "balasan", "[Balasan " + status + "]", status, [["Content-Type", jenis]], "" + isi_, kosong]
}

fungsi balasHtml(isi_, status) {
    kembali _balas(status, "text/html; charset=utf-8", isi_)
}

fungsi balasTeks(isi_, status) {
    kembali _balas(status, "text/plain; charset=utf-8", isi_)
}

fungsi balasJson(nilai, status) {
    kembali _balas(status, "application/json", jsonTeks(nilai))
}

fungsi balasAlih(url, status) {
    // arahkan peramban ke alamat lain (303: selalu dibuka dengan GET)
    jika status == kosong maka status = 303 akhir
    kembali balasHeader(_balas(status, "text/plain; charset=utf-8", ""), "Location", url)
}

fungsi balasBerkas(path, unduhSebagai) {
    // kirim berkas; unduhSebagai membuat peramban menyimpannya dengan nama itu
    milik b = _balas(200, _jenisBerkas(path), "")
    b[6] = path
    jika unduhSebagai != kosong maka balasHeader(b, "Content-Disposition", "attachment; filename*=UTF-8''" + urlKode(unduhSebagai)) akhir
    kembali b
}

fungsi balasHeader(b, nama, nilai) {
    nilai = "" + nilai
    jika tidak _httpToken(nama) atau tidak _httpNilaiSah(nilai) maka lempar("balasHeader(): kepala '" + nama + "' tidak sah") akhir
    teks kecil_ = _ubahHuruf(nama, 65, 90, 32)
    jika kecil_ == "content-length" atau kecil_ == "transfer-encoding" atau kecil_ == "connection" maka
        lempar("balasHeader(): kepala '" + nama + "' diatur otomatis")
    akhir
    larik h = []
    untuk e dalam b[4] { jika _ubahHuruf(e[0], 65, 90, 32) != kecil_ atau kecil_ == "set-cookie" maka h = tambah(h, e) akhir }
    b[4] = tambah(h, [nama, nilai])
    kembali b
}

fungsi balasKue(b, nama, nilai, umur, aman) {
    // umur dalam detik (kosong = sampai peramban ditutup, 0 = hapus). aman = benar: hanya lewat HTTPS.
    // Tidak bisa dibaca JavaScript dan tidak ikut dikirim dari situs lain saat POST
    jika tidak _httpToken(nama) maka lempar("balasKue(): nama tidak sah") akhir
    teks s = nama + "=" + urlKode(nilai) + "; Path=/; HttpOnly; SameSite=Lax"
    jika umur != kosong maka s = s + "; Max-Age=" + lantai(umur) akhir
    jika aman == benar maka s = s + "; Secure" akhir
    kembali balasHeader(b, "Set-Cookie", s)
}

fungsi _jenisBerkas(path) {
    larik jenis = [
        ["html", "text/html; charset=utf-8"], ["htm", "text/html; charset=utf-8"], ["css", "text/css; charset=utf-8"],
        ["js", "text/javascript; charset=utf-8"], ["mjs", "text/javascript; charset=utf-8"], ["json", "application/json"],
        ["txt", "text/plain; charset=utf-8"], ["md", "text/plain; charset=utf-8"], ["csv", "text/csv; charset=utf-8"],
        ["xml", "application/xml"], ["svg", "image/svg+xml"], ["png", "image/png"], ["jpg", "image/jpeg"],
        ["jpeg", "image/jpeg"], ["gif", "image/gif"], ["webp", "image/webp"], ["ico", "image/x-icon"],
        ["pdf", "application/pdf"], ["zip", "application/zip"], ["woff2", "font/woff2"], ["woff", "font/woff"],
        ["mp3", "audio/mpeg"], ["mp4", "video/mp4"], ["webm", "video/webm"], ["wasm", "application/wasm"]
    ]
    angka i = panjang(path) - 1
    selama i > 0 dan karakter(path, i) != "." dan karakter(path, i) != "/" { i -= 1 }
    teks ekor = _ubahHuruf(potong(path, i + 1, panjang(path)), 65, 90, 32)
    untuk e dalam jenis { jika e[0] == ekor maka kembali e[1] akhir }
    kembali "application/octet-stream"
}

fungsi _alasan(status) {
    larik nama = [[200, "OK"], [201, "Created"], [204, "No Content"], [301, "Moved Permanently"], [302, "Found"], [303, "See Other"],
        [304, "Not Modified"], [400, "Bad Request"], [401, "Unauthorized"], [403, "Forbidden"], [404, "Not Found"],
        [405, "Method Not Allowed"], [408, "Request Timeout"], [409, "Conflict"], [413, "Content Too Large"], [422, "Unprocessable Content"],
        [429, "Too Many Requests"], [431, "Request Header Fields Too Large"], [500, "Internal Server Error"], [503, "Service Unavailable"],
        [505, "HTTP Version Not Supported"]]
    untuk e dalam nama { jika e[0] == status maka kembali e[1] akhir }
    kembali "Status"
}

// menerima permintaan

// status yang dikirim bila penguraian berhenti di tengah
angka _peladenStatus = 400

fungsi _mintaBaca(c, pil, ip) {
    _peladenStatus = 400
    milik b = _sokBaris(c, 8192)
    jika b == "" maka b = _sokBaris(c, 8192) akhir
    jika b == kosong maka kembali kosong akhir
    larik f = pisah(b, " ")
    jika panjang(f) != 3 maka lempar("baris permintaan tidak sah") akhir
    jika tidak regexCocok(f[0], "^[A-Z]{1,20}$") maka lempar("metode tidak sah") akhir
    jika f[2] != "HTTP/1.1" dan f[2] != "HTTP/1.0" maka
        _peladenStatus = 505
        lempar("versi HTTP tidak didukung")
    akhir
    teks tujuan = f[1]
    jika tidak mulaiDengan(tujuan, "/") atau tidak regexCocok(tujuan, "^[!-~]+$") maka lempar("alamat tidak sah") akhir
    larik kepala = _httpKepala(c)
    angka host = 0
    untuk e dalam kepala { jika e[0] == "host" maka host += 1 akhir }
    jika host > 1 atau (host == 0 dan f[2] == "HTTP/1.1") maka lempar("kepala Host harus tepat satu") akhir
    teks kueri = ""
    angka q = cariTeks(tujuan, "?")
    jika q >= 0 maka
        kueri = potong(tujuan, q + 1, panjang(tujuan))
        tujuan = potong(tujuan, 0, q)
    akhir
    larik bagian = []
    untuk s dalam pisah(potong(tujuan, 1, panjang(tujuan)), "/") { bagian = tambah(bagian, urlUrai(s)) }
    _kueriUrai(kueri)
    // isi
    larik w = _wadahBaru(pil[0], 0 - 1)
    coba {
        milik te = _httpCari(kepala, "transfer-encoding")
        // dua kepala Transfer-Encoding bisa dibaca beda oleh proksi di depan server (request smuggling)
        angka jte = 0
        untuk kt dalam kepala { jika kt[0] == "transfer-encoding" maka jte += 1 akhir }
        jika jte > 1 maka lempar("Transfer-Encoding ganda") akhir
        angka n = _httpPanjang(kepala)
        jika te != kosong dan n >= 0 maka lempar("Content-Length dan Transfer-Encoding sekaligus") akhir
        jika te != kosong maka
            jika _ubahHuruf(te, 65, 90, 32) != "chunked" maka lempar("Transfer-Encoding tidak didukung") akhir
        akhir
        jika n > pil[0] maka
            _peladenStatus = 413
            lempar("isi terlalu besar")
        akhir
        jika n > 0 atau te != kosong maka
            milik lanjut = _httpCari(kepala, "expect")
            jika lanjut != kosong maka
                jika _ubahHuruf(lanjut, 65, 90, 32) == "100-continue" maka _sokKirim(c, "HTTP/1.1 100 Continue\r\n\r\n") akhir
            akhir
            jika te != kosong maka _sokChunk(c, w) selain _sokBadan(c, n, w) akhir
        akhir
    } tangkap {
        _wadahBebas(w)
        jika cariTeks(e, "melebihi batas") >= 0 maka _peladenStatus = 413 akhir
        lempar(e)
    }
    kembali [_tandaObjek(), "permintaan", "[" + f[0] + " " + tujuan + "]", f[0], tujuan, [], kueri, kepala, w, ip, bagian]
}

fungsi _polaCocok(pola, bagian) {
    // kamus parameter, atau kosong bila tidak cocok
    jika panjang(pola) != panjang(bagian) maka kembali kosong akhir
    larik param = []
    angka i = 0
    selama i < panjang(pola) {
        jika mulaiDengan(pola[i], ":") maka
            jika bagian[i] == "" maka kembali kosong akhir
            param = tambah(param, [potong(pola[i], 1, panjang(pola[i])), bagian[i]])
        selain
            jika pola[i] != bagian[i] maka kembali kosong akhir
        akhir
        i += 1
    }
    kembali param
}

fungsi _peladenPilih(p, m) {
    teks metode = m[3]
    jika metode == "HEAD" maka metode = "GET" akhir
    larik boleh = []
    untuk r dalam p[3] {
        milik param = _polaCocok(r[1], m[10])
        jika param != kosong maka
            jika r[0] == metode maka
                m[5] = param
                milik f = r[2]
                milik h = f(m)
                jika h == kosong maka kembali _balas(204, "text/plain; charset=utf-8", "") akhir
                jika tipe(h) == "balasan" maka kembali h akhir
                jika tipe(h) == "teks" maka kembali balasHtml(h) akhir
                lempar("rute harus mengembalikan teks atau balas...(), bukan " + tipe(h))
            akhir
            jika tidak ada(boleh, r[0]) maka boleh = tambah(boleh, r[0]) akhir
        akhir
    }
    jika panjang(boleh) == 0 maka
        jika metode == "GET" maka
            untuk d dalam p[4] {
                milik b = _folderCari(d, m)
                jika b != kosong maka kembali b akhir
            }
        akhir
        kembali balasTeks("Tidak ditemukan\n", 404)
    akhir
    jika ada(boleh, "GET") maka boleh = tambah(boleh, "HEAD") akhir
    jika metode == "OPTIONS" maka kembali balasHeader(_balas(204, "text/plain; charset=utf-8", ""), "Allow", gabungTeks(boleh, ", ")) akhir
    kembali balasHeader(balasTeks("Metode tidak diizinkan\n", 405), "Allow", gabungTeks(boleh, ", "))
}

fungsi _folderCari(d, m) {
    jika m[4] != d[0] dan tidak mulaiDengan(m[4], d[0] + "/") maka kembali kosong akhir
    larik awalan = pisah(d[0], "/")
    teks jalur = d[1]
    angka i = panjang(awalan) - 1
    selama i < panjang(m[10]) {
        teks s = m[10][i]
        // tersembunyi, naik folder, atau garis miring yang dikodekan
        jika mulaiDengan(s, ".") atau cariTeks(s, "/") >= 0 maka kembali kosong akhir
        jika s != "" maka jalur = jalur + "/" + s akhir
        i += 1
    }
    jika _jalurAsli(jalur) != "" maka
        jika tidak akhiriDengan(m[4], "/") maka
            // tanpa garis miring, tautan relatif di halamannya akan salah alamat
            larik aman = []
            untuk s2 dalam m[10] { jika s2 != "" maka aman = tambah(aman, urlKode(s2)) akhir }
            kembali balasAlih("/" + gabungTeks(aman, "/") + "/", 301)
        akhir
        jalur = jalur + "/index.html"
    akhir
    angka fd = _berkasBuka(jalur)
    jika fd < 0 maka kembali kosong akhir
    teks asli = _fdJalur(fd)
    _syscall(3, fd)
    // symlink yang menunjuk ke luar folder tidak dilayani
    jika tidak mulaiDengan(asli, d[1] + "/") maka kembali kosong akhir
    kembali balasBerkas(asli)
}

fungsi _berkasBuka(path) {
    // hanya berkas biasa; O_NONBLOCK supaya pipa tidak membuat server menunggu selamanya
    angka fd = _syscall(2, path, 526336, 0)
    jika fd < 0 maka kembali 0 - 1 akhir
    jika _fdStat(fd)[0] != 8 maka
        _syscall(3, fd)
        kembali 0 - 1
    akhir
    kembali fd
}

fungsi _fdStat(fd) {
    // [jenis berkas, ukuran]
    mentah {
        penunjuk<angka64> b = alokasi(160)
        syscall(5, fd, b)
        penunjuk<angka32> mode = alamat(b + 3)
        larik h = [bitKanan(mode[0], 12), b[6]]
        bebas(b)
        kembali h
    }
}

fungsi _balasKirim(c, m, b) {
    angka fd = 0 - 1
    angka ukuran = panjang(b[5])
    jika b[6] != kosong maka
        fd = _berkasBuka(b[6])
        jika fd < 0 maka
            cetak "peladen: berkas '" + b[6] + "' tidak bisa dibuka"
            b = balasTeks("Tidak ditemukan\n", 404)
            ukuran = panjang(b[5])
        selain
            ukuran = _fdStat(fd)[1]
        akhir
    akhir
    teks kepala = "HTTP/1.1 " + b[3] + " " + _alasan(b[3]) + "\r\nConnection: close\r\nX-Content-Type-Options: nosniff\r\n"
    angka tanpaIsi = 0
    jika b[3] == 204 atau b[3] == 304 maka tanpaIsi = 1 selain kepala = kepala + "Content-Length: " + ukuran + "\r\n" akhir
    jika m != kosong maka
        jika m[3] == "HEAD" maka tanpaIsi = 1 akhir
    akhir
    untuk e dalam b[4] { kepala = kepala + e[0] + ": " + e[1] + "\r\n" }
    milik galat = kosong
    coba {
        jika tanpaIsi == 1 atau fd >= 0 maka _sokKirim(c, kepala + "\r\n") selain _sokKirim(c, kepala + "\r\n" + b[5]) akhir
        jika fd >= 0 dan tanpaIsi == 0 maka _sokKirimBerkas(c, fd, ukuran) akhir
    } tangkap {
        galat = e
    }
    jika fd >= 0 maka _syscall(3, fd) akhir
    jika galat != kosong maka lempar(galat) akhir
    kembali b[3]
}

fungsi _sokKirimBerkas(c, fd, ukuran) {
    angka sisa = ukuran
    teks sebab = ""
    mentah {
        penunjuk<angka8> p = alokasi(65536)
        selama sisa > 0 dan sebab == "" {
            angka64 minta = min([sisa, 65536])
            angka64 n = syscall(0, fd, p, minta)
            jika n <= 0 maka
                sebab = "berkas berubah saat dikirim"
            selain
                angka64 g = 0
                jika c[1] == kosong maka
                    g = _soketTulis(c[0], p, n)
                selain
                    coba { _tlsKirimByte(c[1], bungkusLarik(p, n)) } tangkap { g = 1 }
                akhir
                jika g != 0 maka sebab = "klien memutus koneksi" akhir
                angka terkirim = n
                sisa -= terkirim
            akhir
        }
        bebas(p)
    }
    jika sebab != "" maka lempar(sebab) akhir
}

fungsi _peladenTutup(c) {
    // tutup sisi kirim dulu, lalu habiskan sisa kiriman klien sebentar. Kalau langsung ditutup,
    // kernel bisa membuang balasan yang belum sempat dibaca klien
    jika c[1] != kosong maka _tlsTutup(c[1]) akhir
    _syscall(48, c[0], 1)
    c[5] = waktumilisdetik() + 500
    coba {
        angka total = 0
        angka n = 1
        selama n > 0 dan total < 1048576 {
            n = _sokIsi(c)
            total += n
        }
    } tangkap {
        c[7] = 1
    }
    _sokBebas(c)
    _syscall(3, c[0])
}

fungsi _peladenJalankan(p, m, s) {
    // [balasan, catatan galat]. s < 0: jalankan rute di sini, selain itu minta proses utama lewat soket s
    jika s < 0 maka
        coba {
            kembali [_peladenPilih(p, m), ""]
        } tangkap {
            // pesan aslinya hanya untuk catatan server
            kembali [balasTeks("Terjadi galat di server\n", 500), e]
        }
    akhir
    larik salinan = []
    untuk x dalam m { salinan = tambah(salinan, x) }
    salinan[8] = kosong
    milik w = m[8]
    milik b = _kemasBaru()
    _kemasNilai(b, [salinan, w[1]])
    angka jadi = _bingkaiKirim(s, b, w[0], w[1])
    _kemasBuang(b)
    jika jadi == 1 maka
        milik d = _bingkaiTerima(s)
        jika d != kosong maka
            milik h = _bongkarNilai(d)
            _kemasBuang(d)
            kembali h
        akhir
    akhir
    kembali [balasTeks("Terjadi galat di server\n", 500), "proses utama peladen berhenti"]
}

fungsi _bingkaiKirim(fd, b, tambahan, n) {
    // panjang 8 byte, kemasan b, lalu n byte mentah dari alamat tambahan. 1 bila terkirim
    mentah {
        angka64 f = fd
        angka64 a = b[0]
        angka64 m = b[1]
        angka64 t = tambahan
        angka64 k = n
        penunjuk<angka64> pj = alokasi(8)
        pj[0] = m + k
        angka64 r = _soketTulis(f, alamat(pj), 8)
        bebas(pj)
        jika r == 0 maka r = _soketTulis(f, a, m) akhir
        jika r == 0 dan k > 0 maka r = _soketTulis(f, t, k) akhir
        jika r != 0 maka kembali 0 akhir
    }
    kembali 1
}

fungsi _bingkaiTerima(fd) {
    // satu bingkai sebagai kemasan siap dibongkar [alamat, posisi, ujung], atau kosong bila soket tertutup
    mentah {
        angka64 f = fd
        penunjuk<angka64> pj = alokasi(8)
        angka64 r = _bacaPenuh(f, alamat(pj), 8)
        angka64 n = pj[0]
        bebas(pj)
        jika r != 0 atau n < 0 atau n > 4294967296 maka kembali kosong akhir
        penunjuk<angka8> isi_ = alokasi(n + 1)
        r = _bacaPenuh(f, alamat(isi_), n)
        jika r != 0 maka
            bebas(isi_)
            kembali kosong
        akhir
        angka ha = alamat(isi_)
        angka hn = n
        kembali [ha, 0, hn]
    }
}

tak_aman fungsi _bacaPenuh(angka64 fd, angka64 p, angka64 n) -> angka64 {
    // 0 bila tepat n byte terbaca
    angka64 i = 0
    selama i < n {
        angka64 r = syscall(0, fd, p + i, n - i)
        jika r == 0 maka kembali 0 - 1 akhir
        jika r < 0 dan r != 0 - 4 maka kembali r akhir
        jika r > 0 maka i += r akhir
    }
    kembali 0
}

fungsi _peladenUrusAnak(p, s) {
    // proses anak mengirim satu permintaan: jalankan rutenya di sini, kirim balasannya. salah bila anak sudah selesai
    milik d = _bingkaiTerima(s)
    jika d == kosong maka kembali salah akhir
    milik isi_ = _bongkarNilai(d)
    milik m = isi_[0]
    // isi permintaan menempel tepat di ujung bingkai; selain itu bingkainya rusak
    jika tipe(isi_[1]) != "angka" atau d[1] + isi_[1] != d[2] maka
        _kemasBuang(d)
        kembali salah
    akhir
    larik w = _wadahBaru(p[5][0], 0 - 1)
    mentah {
        angka64 a = d[0]
        angka64 i = d[1]
        angka64 n = isi_[1]
        angka64 asal = a + i
        angka asal_ = asal
        angka n_ = n
        _wadahIsi(w, asal_, n_)
    }
    _kemasBuang(d)
    jika _wadahAdaNol(w) maka m[8] = ["byte", _wadahByte(w)] selain m[8] = ["teks", _wadahTeks(w)] akhir
    _wadahBebas(w)
    larik h = _peladenJalankan(p, m, 0 - 1)
    milik b = _kemasBaru()
    coba {
        _kemasNilai(b, h)
    } tangkap {
        _kemasBuang(b)
        b = _kemasBaru()
        _kemasNilai(b, [balasTeks("Terjadi galat di server\n", 500), e])
    }
    _bingkaiKirim(s, b, 0, 0)
    _kemasBuang(b)
    kembali benar
}

fungsi _peladenLayani(p, fd, ip, s) {
    angka mulai = waktumilisdetik()
    _soketBatas(fd, p[5][1])
    milik tls = kosong
    jika p[5][5] != kosong maka
        coba {
            tls = _tlsJabatServer(fd, p[5][5])
        } tangkap {
            jika p[5][2] == benar maka cetak ip + " (jabat tangan TLS gagal) " + (waktumilisdetik() - mulai) + " ms | " + e akhir
            _syscall(3, fd)
            kembali 0
        }
    akhir
    larik c = _sokBaru(fd, tls, ip, p[5][1])
    milik m = kosong
    angka status = 0
    teks catatan = ""
    coba {
        coba {
            m = _mintaBaca(c, p[5], ip)
        } tangkap {
            catatan = e
            status = _peladenStatus
            jika mulaiDengan(e, "waktu habis") maka status = 408 akhir
            jika cariTeks(e, "terlalu panjang") >= 0 maka status = 431 akhir
            jika mulaiDengan(e, "koneksi terputus") maka status = 0 akhir
            // tenggat baca mungkin sudah lewat; mengirim balasan dapat jatah waktu sendiri
            c[5] = waktumilisdetik() + lantai(p[5][1] * 1000)
            jika status > 0 maka _balasKirim(c, kosong, balasTeks(_alasan(status) + "\n", status)) akhir
        }
        jika m != kosong maka
            larik hj = _peladenJalankan(p, m, s)
            milik b = hj[0]
            jika hj[1] != "" maka catatan = hj[1] akhir
            c[5] = waktumilisdetik() + lantai(p[5][1] * 1000)
            status = _balasKirim(c, m, b)
        akhir
    } tangkap {
        catatan = e
    }
    _peladenTutup(c)
    jika p[5][2] == benar dan (m != kosong atau status > 0) maka
        teks apa = "(tidak sah)"
        jika m != kosong maka apa = m[3] + " " + m[4] akhir
        jika catatan != "" maka catatan = " | " + gantiTeks(catatan, "\n", " ") akhir
        cetak ip + " " + apa + " " + status + " " + (waktumilisdetik() - mulai) + " ms" + catatan
    akhir
    jika m != kosong maka _wadahBebas(m[8]) akhir
}

fungsi _ipTeks(alamat) {
    jika alamat[0] == 10 maka kembali _ipv6Teks(alamat[1]) akhir
    angka n = alamat[1]
    kembali "" + bitAND(n, 255) + "." + bitAND(bitKanan(n, 8), 255) + "." + bitAND(bitKanan(n, 16), 255) + "." + bitAND(bitKanan(n, 24), 255)
}

fungsi _peladenBuka(alamat_, port) {
    angka ip = _ipv4Literal(alamat_)
    larik ip6 = _ipv6Literal(alamat_)
    jika ip < 0 dan panjang(ip6) != 16 maka lempar("peladenJalan(): alamat harus IPv4 atau IPv6, mis. 127.0.0.1, 0.0.0.0, ::1, atau ::") akhir
    jika tipe(port) != "angka" maka lempar("peladenJalan(): port harus angka") akhir
    jika port < 0 atau port > 65535 maka lempar("peladenJalan(): port harus 0 sampai 65535") akhir
    // 524289 = SOCK_STREAM | SOCK_CLOEXEC
    angka keluarga = 2
    jika ip < 0 maka keluarga = 10 akhir
    angka fd = _syscall(41, keluarga, 524289, 0)
    jika fd < 0 maka lempar("peladenJalan(): gagal membuat soket") akhir
    angka hasil = 0
    mentah {
        penunjuk<angka32> satu = alokasi(8)
        satu[0] = 1
        syscall(54, fd, 1, 2, satu, 4)
        larik sa = [2, ip]
        jika ip < 0 maka sa = [10, ip6] akhir
        larik s_ = _sockaddr(sa, port)
        angka64 panjang_sa = s_[1]
        hasil = syscall(49, fd, s_[0], panjang_sa)
        jika hasil == 0 maka hasil = syscall(50, fd, 128) akhir
        bebas(satu)
    }
    jika hasil < 0 maka
        _syscall(3, fd)
        jika hasil == 0 - 98 maka lempar("port " + port + " sudah dipakai program lain") akhir
        jika hasil == 0 - 13 maka lempar("port " + port + " butuh hak akses root") akhir
        lempar("tidak bisa membuka " + alamat_ + ":" + port + " (kode " + hasil + ")")
    akhir
    kembali fd
}

fungsi peladenJalan(p, port, alamat_) {
    // melayani sampai peladenBerhenti() atau Ctrl+C. Bawaannya hanya bisa dibuka dari komputer ini;
    // pakai "0.0.0.0" supaya bisa dibuka dari jaringan
    _peladenCek(p, "peladenJalan")
    jika alamat_ == kosong maka alamat_ = "127.0.0.1" akhir
    angka fd = _peladenBuka(alamat_, port)
    // O_NONBLOCK: accept tidak menunggu bila koneksinya sudah batal
    _syscall(72, fd, 4, 2048)
    p[6] = 1
    teks skema = "http"
    jika p[5][5] != kosong maka skema = "https" akhir
    teks tampil = alamat_
    jika cariTeks(alamat_, ":") >= 0 maka tampil = "[" + alamat_ + "]" akhir
    jika p[5][2] == benar maka cetak "Peladen jalan di " + skema + "://" + tampil + ":" + port akhir
    larik anak = []
    selama p[6] == 1 atau panjang(anak) > 0 {
        angka terima_ = 0
        jika p[6] == 1 dan panjang(anak) < 256 maka terima_ = 1 akhir
        larik siap = _peladenTunggu(fd, anak, terima_)
        // permintaan dari proses anak dulu, baru koneksi baru
        larik sisa = []
        angka i = 0
        selama i < panjang(anak) {
            angka tetap = 1
            jika siap[i + 1] != 0 maka
                jika tidak _peladenUrusAnak(p, anak[i][1]) maka
                    _syscall(3, anak[i][1])
                    _peladenTungguAnak(anak[i][0])
                    tetap = 0
                akhir
            akhir
            jika tetap == 1 maka sisa = tambah(sisa, anak[i]) akhir
            i += 1
        }
        anak = sisa
        jika siap[0] != 0 dan p[6] == 1 maka anak = _peladenTerima(p, fd, anak) akhir
    }
    _syscall(3, fd)
    kembali benar
}

fungsi _peladenTunggu(fd, anak, terima_) {
    // [koneksi baru siap?, tiap anak siap?]
    larik h = [0]
    untuk a dalam anak { h = tambah(h, 0) }
    mentah {
        angka64 n = panjang(anak) + 1
        penunjuk<angka32> pf = alokasi(n * 8 + 8)
        angka64 nf = fd
        pf[0] = nf
        pf[1] = 0
        jika terima_ == 1 maka pf[1] = 1 akhir
        angka64 i = 1
        selama i < n {
            angka64 s = anak[i - 1][1]
            pf[i * 2] = s
            pf[i * 2 + 1] = 1
            i += 1
        }
        angka64 r = syscall(7, pf, n, 1000)
        jika r > 0 maka
            i = 0
            selama i < n {
                angka64 ev = bitKanan(pf[i * 2 + 1], 16)
                angka hev = ev
                angka hi = i
                h[hi] = hev
                i += 1
            }
        akhir
        bebas(pf)
    }
    kembali h
}

fungsi _peladenTungguAnak(pid) {
    mentah {
        angka64 p = pid
        angka64 r = syscall(61, p, 0, 0, 0)
        selama r == 0 - 4 { r = syscall(61, p, 0, 0, 0) }
    }
}

fungsi _peladenTerima(p, fd, anak) {
    // terima semua koneksi yang sedang menunggu; tiap koneksi dilayani satu proses anak
    selama panjang(anak) < 256 {
        angka k = 0
        larik ip = [2, 0]
        mentah {
            // ruang untuk sockaddr_in6 (28 byte), panjangnya di belakang
            penunjuk<angka32> a = alokasi(40)
            a[8] = 28
            k = syscall(288, fd, a, a + 8, 524288)
            angka64 kel = bitAND(a[0], 65535)
            jika kel == 10 maka
                penunjuk<angka8> b = alamat(a)
                larik h6 = []
                angka64 i = 0
                selama i < 16 {
                    angka64 x = b[8 + i]
                    angka hx = x
                    h6 = tambah(h6, hx)
                    i += 1
                }
                ip = [10, h6]
            selain
                angka64 v = a[1]
                angka hv = v
                ip = [2, hv]
            akhir
            bebas(a)
        }
        jika k < 0 maka
            // kehabisan fd: beri jeda supaya tidak berputar terus
            jika k == 0 - 24 atau k == 0 - 23 maka tidur(50) akhir
            kembali anak
        akhir
        teks ipt = _ipTeks(ip)
        angka dari_ip = 0
        untuk a2 dalam anak { jika a2[2] == ipt maka dari_ip += 1 akhir }
        jika dari_ip >= 32 dan panjang(anak) >= 192 maka
            // saat ramai, satu alamat tidak boleh menghabiskan jatah proses (serangan klien lambat)
            _syscall(3, k)
            lewati
        akhir
        larik h = _peladenPisah()
        jika h[0] < 0 maka
            // tidak bisa membuat proses: tutup. Melayani di sini membuat satu klien lambat menghentikan semuanya
            _syscall(3, k)
        selain
            jika h[0] == 0 maka
                _syscall(3, fd)
                untuk lain dalam anak { _syscall(3, lain[1]) }
                _peladenLayani(p, k, ipt, h[1])
                _sistemKeluar(0)
            akhir
            _syscall(3, k)
            anak = tambah(anak, [h[0], h[1], ipt])
        akhir
    }
    kembali anak
}

fungsi _peladenPisah() {
    // [pid, ujung soket milik proses ini]; pid 0 di proses anak, -1 bila gagal
    mentah {
        penunjuk<angka32> sv = alokasi(8)
        angka64 r = syscall(53, 1, 524289, 0, sv)
        angka64 a = sv[0]
        angka64 b = sv[1]
        bebas(sv)
        jika r < 0 maka kembali [0 - 1, 0] akhir
        angka64 pid = syscall(57)
        jika pid < 0 maka
            syscall(3, a)
            syscall(3, b)
            kembali [0 - 1, 0]
        akhir
        jika pid == 0 maka
            syscall(3, a)
            angka hb = b
            kembali [0, hb]
        akhir
        syscall(3, b)
        angka hp = pid
        angka ha = a
        kembali [hp, ha]
    }
}

fungsi peladenBerhenti(p) {
    // panggil dari dalam rute; server selesai setelah membalas permintaan itu
    p[6] = 0
    kembali benar
}
