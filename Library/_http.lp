// Library/_http.lp: bagian HTTP/1.1 yang dipakai bersama oleh http (klien) dan peladen (server).
// Isinya diperlakukan sebagai byte mentah, jadi gambar dan arsip aman.
pakai net
pakai struktur

// URL

fungsi _urlAman(k) {
    // huruf, angka, dan - . _ ~ tidak perlu dikodekan
    jika (k >= 97 dan k <= 122) atau (k >= 65 dan k <= 90) atau (k >= 48 dan k <= 57) maka kembali benar akhir
    kembali k == 45 atau k == 46 atau k == 95 atau k == 126
}

fungsi urlKode(s) {
    // "a b&c" -> "a%20b%26c"
    s = "" + s
    teks h = ""
    angka i = 0
    angka n = panjang(s)
    selama i < n {
        angka k = _baca8(s, i)
        jika _urlAman(k) maka h = h + dariKode(k) selain h = h + "%" + _urlHex(k) akhir
        i += 1
    }
    kembali h
}

fungsi _urlHex(k) {
    teks d = "0123456789ABCDEF"
    kembali karakter(d, bitKanan(k, 4)) + karakter(d, bitAND(k, 15))
}

fungsi _urlDigit(k) {
    jika k >= 48 dan k <= 57 maka kembali k - 48 akhir
    jika k >= 65 dan k <= 70 maka kembali k - 55 akhir
    jika k >= 97 dan k <= 102 maka kembali k - 87 akhir
    kembali 0 - 1
}

fungsi urlUrai(s, plus) {
    // kebalikan urlKode(). plus = benar: tanda + dibaca sebagai spasi (isi formulir)
    teks h = ""
    angka i = 0
    angka n = panjang(s)
    selama i < n {
        angka k = _baca8(s, i)
        jika k == 37 maka
            jika i + 2 >= n maka lempar("urlUrai(): % tidak lengkap") akhir
            angka a = _urlDigit(_baca8(s, i + 1))
            angka b = _urlDigit(_baca8(s, i + 2))
            jika a < 0 atau b < 0 maka lempar("urlUrai(): % tidak sah") akhir
            k = a * 16 + b
            jika k == 0 maka lempar("urlUrai(): byte nol tidak diizinkan") akhir
            i += 2
        selain
            jika k == 43 dan plus == benar maka k = 32 akhir
        akhir
        h = h + dariKode(k)
        i += 1
    }
    kembali h
}

fungsi _pasangan(x) {
    // kamus atau peta -> larik [kunci, nilai]
    jika x == kosong maka kembali [] akhir
    jika tipe(x) == "peta" maka kembali petaPasangan(x) akhir
    jika tipe(x) != "larik" maka lempar("butuh kamus atau peta") akhir
    untuk e dalam x {
        jika tipe(e) != "larik" maka lempar("butuh kamus: larik berisi [nama, nilai]") akhir
        jika panjang(e) != 2 maka lempar("butuh kamus: larik berisi [nama, nilai]") akhir
    }
    kembali x
}

fungsi urlKueri(data) {
    // [["q", "a b"], ["hal", 2]] -> "q=a%20b&hal=2"
    larik h = []
    untuk e dalam _pasangan(data) { h = tambah(h, urlKode(e[0]) + "=" + urlKode(e[1])) }
    kembali gabungTeks(h, "&")
}

fungsi _kueriUrai(s) {
    larik h = []
    jika s == "" maka kembali h akhir
    larik bagian = pisah(s, "&")
    jika panjang(bagian) > 1000 maka lempar("terlalu banyak isian") akhir
    untuk b dalam bagian {
        jika b != "" maka
            angka p = cariTeks(b, "=")
            jika p < 0 maka p = panjang(b) akhir
            h = tambah(h, [urlUrai(potong(b, 0, p), benar), urlUrai(potong(b, p + 1, panjang(b)), benar)])
        akhir
    }
    kembali h
}

// wadah: penampung byte yang tumbuh sendiri, atau diteruskan ke berkas
// [alamat, jumlah, kapasitas, fd berkas atau -1, batas]

fungsi _wadahBaru(batas, fd) {
    angka a = 0
    mentah {
        penunjuk<angka8> p = alokasi(4096)
        a = alamat(p)
    }
    kembali [a, 0, 4080, fd, batas]
}

fungsi _wadahIsi(w, asal, n) {
    // asal = alamat sumber
    jika w[1] + n > w[4] maka lempar("isinya melebihi batas " + w[4] + " byte") akhir
    mentah {
        penunjuk<angka8> q = angka64(asal)
        angka64 jml = n
        jika w[3] >= 0 maka
            angka64 i = 0
            selama i < jml {
                angka64 t = syscall(1, w[3], q + i, jml - i)
                jika t <= 0 dan t != 0 - 4 maka lempar("gagal menulis berkas (disk penuh?)") akhir
                jika t > 0 maka i += t akhir
            }
        selain
            penunjuk<angka8> p = angka64(w[0])
            jika w[1] + n > w[2] maka
                angka baru = w[2] * 2
                jika baru < w[1] + n maka baru = w[1] + n akhir
                penunjuk<angka8> besar = alokasi(baru + 16)
                _memSalin(besar, p, w[1])
                bebas(p)
                p = besar
                w[0] = alamat(p)
                w[2] = baru
            akhir
            _memSalin(p + angka64(w[1]), q, jml)
        akhir
    }
    w[1] = w[1] + n
}

tak_aman fungsi _memSalin(penunjuk<angka8> ke, penunjuk<angka8> dari_, angka64 n) {
    asm {
        "mov rdi, #{ke}"
        "mov rsi, #{dari_}"
        "mov rcx, #{n}"
        "rep movsb"
    }
    kembali 0
}

fungsi _wadahBebas(w) {
    jika w[0] != 0 maka
        mentah {
            penunjuk<angka8> p = angka64(w[0])
            bebas(p)
        }
        w[0] = 0
    akhir
}

fungsi _wadahAdaNol(w) {
    mentah {
        penunjuk<angka8> p = angka64(w[0])
        angka64 n = w[1]
        angka64 i = 0
        selama i < n {
            jika p[i] == 0 maka kembali benar akhir
            i += 1
        }
    }
    kembali salah
}

fungsi _wadahTeks(w) {
    mentah {
        penunjuk<angka8> p = angka64(w[0])
        kembali bungkusTeks(p, w[1])
    }
}

fungsi _wadahByte(w) {
    mentah {
        penunjuk<angka8> p = angka64(w[0])
        kembali bungkusLarik(p, w[1])
    }
}

// sok: koneksi dengan penyangga baca
// [fd, tls atau kosong, alamat penyangga, awal, akhir, tenggat ms, nama lawan, terputus]

fungsi _sokBaru(fd, tls, nama, batas) {
    angka a = 0
    mentah {
        penunjuk<angka8> p = alokasi(65536)
        a = alamat(p)
    }
    kembali [fd, tls, a, 0, 0, waktumilisdetik() + lantai(batas * 1000), nama, 0]
}

fungsi _sokBebas(c) {
    jika c[2] != 0 maka
        mentah {
            penunjuk<angka8> p = angka64(c[2])
            bebas(p)
        }
        c[2] = 0
    akhir
}

fungsi _sokSisaWaktu(c) {
    angka sisa = c[5] - waktumilisdetik()
    jika sisa <= 0 maka lempar("waktu habis (" + c[6] + ")") akhir
    kembali sisa
}

fungsi _sokIsi(c) {
    // isi ulang penyangga yang sudah habis dibaca; 0 = koneksi selesai
    angka dapat = 0
    angka sisa = _sokSisaWaktu(c)
    angka perlu = 1
    jika c[1] != kosong maka
        jika panjang(c[1][7]) > 0 atau c[1][8] == benar maka perlu = 0 akhir
    akhir
    mentah {
        angka64 r = 1
        jika perlu == 1 maka
            penunjuk<angka32> pf = alokasi(8)
            pf[0] = c[0]
            pf[1] = 1
            r = 0 - 4
            selama r == 0 - 4 { r = syscall(7, pf, 1, sisa) }
            bebas(pf)
        akhir
        jika r == 0 maka lempar("waktu habis (" + c[6] + ")") akhir
        penunjuk<angka8> p = angka64(c[2])
        jika c[1] == kosong maka
            r = 0 - 4
            selama r == 0 - 4 { r = syscall(0, c[0], p, 65536) }
            jika r < 0 maka lempar("koneksi terputus (" + c[6] + ")") akhir
            dapat = r
        selain
            larik k = c[1]
            _tlsIsiBuf(k)
            angka64 i = 0
            untuk x dalam k[7] {
                p[i] = x
                i += 1
            }
            k[7] = []
            dapat = i
            jika dapat == 0 maka c[7] = k[9] akhir
        akhir
    }
    c[3] = 0
    c[4] = dapat
    kembali dapat
}

fungsi _sokBaris(c, maks) {
    // satu baris tanpa CR LF; kosong bila koneksi sudah selesai sebelum ada isinya
    teks h = ""
    selama benar {
        jika c[3] == c[4] maka
            jika _sokIsi(c) == 0 maka
                jika h == "" maka kembali kosong akhir
                lempar("koneksi terputus di tengah kepala (" + c[6] + ")")
            akhir
        akhir
        angka ketemu = 0
        mentah {
            penunjuk<angka8> p = angka64(c[2])
            angka64 i = c[3]
            angka64 n = c[4]
            angka64 awal = i
            selama i < n dan p[i] != 10 {
                jika p[i] == 0 maka lempar("kepala HTTP tidak sah: ada byte nol") akhir
                i += 1
            }
            h = h + bungkusTeks(p + awal, i - awal)
            jika i < n maka
                ketemu = 1
                i += 1
            akhir
            c[3] = i
        }
        jika panjang(h) > maks maka lempar("kepala HTTP terlalu panjang") akhir
        jika ketemu == 1 maka
            jika akhiriDengan(h, "\r") maka kembali potong(h, 0, panjang(h) - 1) akhir
            kembali h
        akhir
    }
}

fungsi _sokBadan(c, n, w) {
    // pindahkan n byte ke wadah; n < 0 berarti sampai koneksi selesai
    angka sisa = n
    selama sisa != 0 {
        jika c[3] == c[4] maka
            jika _sokIsi(c) == 0 maka
                jika n < 0 dan c[7] == 0 maka kembali benar akhir
                lempar("isi terpotong (" + c[6] + ")")
            akhir
        akhir
        angka ambil_ = c[4] - c[3]
        jika n >= 0 dan ambil_ > sisa maka ambil_ = sisa akhir
        _wadahIsi(w, c[2] + c[3], ambil_)
        c[3] = c[3] + ambil_
        jika n >= 0 maka sisa -= ambil_ akhir
    }
    kembali benar
}

fungsi _sokChunk(c, w) {
    // Transfer-Encoding: chunked
    selama benar {
        teks b = _httpAda(_sokBaris(c, 1000))
        angka titik = cariTeks(b, ";")
        jika titik >= 0 maka b = trim(potong(b, 0, titik)) akhir
        jika tidak regexCocok(b, "^[0-9A-Fa-f]{1,12}$") maka lempar("ukuran potongan tidak sah") akhir
        angka ukuran = 0
        angka i = 0
        selama i < panjang(b) {
            ukuran = ukuran * 16 + _urlDigit(_baca8(b, i))
            i += 1
        }
        jika ukuran == 0 maka
            // sisa kepala di ekor dibuang
            i = 0
            selama _httpAda(_sokBaris(c, 8192)) != "" {
                i += 1
                jika i > 100 maka lempar("ekor potongan terlalu panjang") akhir
            }
            kembali benar
        akhir
        _sokBadan(c, ukuran, w)
        jika _httpAda(_sokBaris(c, 2)) != "" maka lempar("potongan tidak sah") akhir
    }
}

fungsi _httpAda(b) {
    jika b == kosong maka lempar("koneksi terputus sebelum selesai") akhir
    kembali b
}

fungsi _sokKirim(c, s) {
    _sokSisaWaktu(c)
    jika c[1] != kosong maka
        _tlsKirimData(c[1], s)
        kembali benar
    akhir
    angka galat = 0
    mentah { galat = _soketTulis(c[0], alamat(s), panjang(s)) }
    jika galat != 0 maka lempar("gagal mengirim (" + c[6] + ")") akhir
    kembali benar
}

// kepala

fungsi _httpToken(s) {
    jika s == "" maka kembali salah akhir
    angka i = 0
    selama i < panjang(s) {
        angka k = _baca8(s, i)
        jika tidak _urlAman(k) maka
            // ! # $ % & ' * + ^ ` |
            jika k != 33 dan (k < 35 atau k > 39) dan k != 42 dan k != 43 dan k != 94 dan k != 96 dan k != 124 maka kembali salah akhir
        akhir
        i += 1
    }
    kembali benar
}

fungsi _httpNilaiSah(s) {
    // tanpa karakter kendali: CR dan LF akan memungkinkan orang menyelipkan kepala tambahan
    angka i = 0
    selama i < panjang(s) {
        angka k = _baca8(s, i)
        jika (k < 32 dan k != 9) atau k == 127 maka kembali salah akhir
        i += 1
    }
    kembali benar
}

fungsi _httpKepala(c) {
    // larik [nama huruf kecil, nilai] sampai baris kosong
    larik h = []
    angka total = 0
    selama benar {
        teks b = _httpAda(_sokBaris(c, 16384))
        jika b == "" maka kembali h akhir
        total += panjang(b)
        angka p = cariTeks(b, ":")
        jika p < 1 maka lempar("kepala HTTP tidak sah") akhir
        teks nama = potong(b, 0, p)
        teks nilai = trim(potong(b, p + 1, panjang(b)))
        jika tidak _httpToken(nama) atau tidak _httpNilaiSah(nilai) maka lempar("kepala HTTP tidak sah") akhir
        h = tambah(h, [_ubahHuruf(nama, 65, 90, 32), nilai])
        jika total > 65536 atau panjang(h) > 200 maka lempar("kepala HTTP terlalu panjang") akhir
    }
}

fungsi _httpCari(kepala, nama) {
    // nilai kepala pertama bernama itu, atau kosong
    teks cari_ = _ubahHuruf(nama, 65, 90, 32)
    untuk e dalam kepala { jika e[0] == cari_ maka kembali e[1] akhir }
    kembali kosong
}

fungsi _httpPanjang(kepala) {
    // Content-Length, -1 bila tidak ada. Nilai yang saling bertentangan ditolak
    milik v = kosong
    untuk e dalam kepala {
        jika e[0] == "content-length" maka
            jika v != kosong dan v != e[1] maka lempar("Content-Length ganda") akhir
            v = e[1]
        akhir
    }
    jika v == kosong maka kembali 0 - 1 akhir
    jika tidak regexCocok(v, "^[0-9]{1,15}$") maka lempar("Content-Length tidak sah") akhir
    kembali teksAngka(v)
}
