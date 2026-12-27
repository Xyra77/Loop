// Library/http.lp: klien HTTP dan HTTPS. Pakai dengan: pakai http
//
//   httpAmbil(url)                 isi halaman sebagai teks; galat bila statusnya bukan 2xx
//   httpUnduh(url, path)           simpan ke berkas, aman untuk gambar dan arsip
//   httpKirimJson(url, nilai)      POST berisi JSON
//   httpMinta(metode, url, pilihan)  kendali penuh
//
// httpMinta() dan httpKirim...() mengembalikan kamus: status, url, header, isi.
// pilihan berupa kamus, semuanya boleh dikosongkan:
//   header  kamus kepala tambahan       isi    teks yang dikirim
//   waktu   batas total, detik (30)     alih   pengalihan paling banyak (10)
//   maks    ukuran isi terbesar, byte (100 MB)
//   byte    benar: isi jawaban berupa larik byte, untuk data biner
//   ke      path: isi jawaban ditulis ke berkas
pakai _http
pakai json

fungsi _urlPecah(url) {
    // [skema, host, port, jalur beserta kueri]
    jika tipe(url) != "teks" maka lempar("url harus teks") akhir
    angka p = cariTeks(url, "://")
    teks skema = ""
    jika p > 0 maka skema = _ubahHuruf(potong(url, 0, p), 65, 90, 32) akhir
    jika skema != "http" dan skema != "https" maka lempar("url harus diawali http:// atau https:// ('" + url + "')") akhir
    teks sisa = potong(url, p + 3, panjang(url))
    angka pagar = cariTeks(sisa, "#")
    jika pagar >= 0 maka sisa = potong(sisa, 0, pagar) akhir
    angka i = 0
    selama i < panjang(sisa) dan karakter(sisa, i) != "/" dan karakter(sisa, i) != "?" { i += 1 }
    teks host = potong(sisa, 0, i)
    teks jalur = potong(sisa, i, panjang(sisa))
    jika tidak mulaiDengan(jalur, "/") maka jalur = "/" + jalur akhir
    angka port = 80
    jika skema == "https" maka port = 443 akhir
    // IPv6 ditulis dalam kurung siku: http://[::1]:8080/
    angka t = cariTeks(host, ":")
    angka v6 = 0
    jika mulaiDengan(host, "[") maka
        angka tutup = cariTeks(host, "]")
        jika tutup < 0 maka lempar("alamat IPv6 tidak sah di '" + url + "'") akhir
        jika panjang(_ipv6Literal(potong(host, 0, tutup + 1))) != 16 maka lempar("alamat IPv6 tidak sah di '" + url + "'") akhir
        t = tutup + 1
        jika t >= panjang(host) maka t = -1 selain jika karakter(host, t) != ":" maka lempar("alamat IPv6 tidak sah di '" + url + "'") akhir akhir
        v6 = 1
    akhir
    jika t >= 0 maka
        teks sp = potong(host, t + 1, panjang(host))
        host = potong(host, 0, t)
        jika tidak regexCocok(sp, "^[0-9]{1,5}$") maka lempar("port tidak sah di '" + url + "'") akhir
        port = teksAngka(sp)
        jika port < 1 atau port > 65535 maka lempar("port tidak sah di '" + url + "'") akhir
    akhir
    jika v6 == 0 dan tidak regexCocok(host, "^[A-Za-z0-9._-]+$") maka lempar("nama host tidak sah di '" + url + "'") akhir
    // karakter di luar ASCII yang bisa dicetak dikodekan, jadi tidak ada baris baru yang lolos ke permintaan
    teks aman = ""
    i = 0
    selama i < panjang(jalur) {
        angka k = _baca8(jalur, i)
        jika k <= 32 atau k >= 127 maka aman = aman + "%" + _urlHex(k) selain aman = aman + dariKode(k) akhir
        i += 1
    }
    kembali [skema, _ubahHuruf(host, 65, 90, 32), port, aman]
}

fungsi _urlAsal(u) {
    // skema://host, port hanya ditulis bila bukan bawaannya
    teks h = u[0] + "://" + u[1]
    jika (u[0] == "http" dan u[2] != 80) atau (u[0] == "https" dan u[2] != 443) maka h = h + ":" + u[2] akhir
    kembali h
}

fungsi urlGabung(dasar, tautan) {
    // tautan relatif di halaman dasar -> url lengkap
    larik u = _urlPecah(dasar)
    jika regexCocok(tautan, "^[A-Za-z][A-Za-z0-9+.-]*:") maka kembali tautan akhir
    jika mulaiDengan(tautan, "//") maka kembali u[0] + ":" + tautan akhir
    teks jalur = u[3]
    angka q = cariTeks(jalur, "?")
    jika q >= 0 maka jalur = potong(jalur, 0, q) akhir
    jika tautan == "" maka kembali _urlAsal(u) + u[3] akhir
    jika mulaiDengan(tautan, "#") maka kembali _urlAsal(u) + u[3] + tautan akhir
    jika mulaiDengan(tautan, "?") maka kembali _urlAsal(u) + jalur + tautan akhir
    teks ekor = ""
    angka i = 0
    selama i < panjang(tautan) dan karakter(tautan, i) != "?" dan karakter(tautan, i) != "#" { i += 1 }
    ekor = potong(tautan, i, panjang(tautan))
    teks t = potong(tautan, 0, i)
    jika tidak mulaiDengan(t, "/") maka
        i = panjang(jalur) - 1
        selama karakter(jalur, i) != "/" { i -= 1 }
        t = potong(jalur, 0, i + 1) + t
    akhir
    // selesaikan . dan ..
    larik keluar_ = []
    larik bag = pisah(potong(t, 1, panjang(t)), "/")
    i = 0
    selama i < panjang(bag) {
        teks b = bag[i]
        angka terakhir = 0
        jika i == panjang(bag) - 1 maka terakhir = 1 akhir
        jika b == "." atau b == ".." maka
            jika b == ".." dan panjang(keluar_) > 0 maka keluar_ = potongArray(keluar_, 0, panjang(keluar_) - 1) akhir
            jika terakhir == 1 maka keluar_ = tambah(keluar_, "") akhir
        selain
            keluar_ = tambah(keluar_, b)
        akhir
        i += 1
    }
    kembali _urlAsal(u) + "/" + gabungTeks(keluar_, "/") + ekor
}

fungsi _httpPilihan(pilihan) {
    // [header, isi, waktu, alih, maks, byte, path tujuan, pembuka berkas]. Path tujuan hanya diisi
    // httpUnduh(): httpMinta() sendiri tidak pernah menulis berkas, jadi paket yang memakainya cukup
    // punya izin "jaringan"
    larik h = [[], kosong, 30, 10, 104857600, salah, kosong, kosong]
    untuk e dalam _pasangan(pilihan) {
        angka i = cari(["header", "isi", "waktu", "alih", "maks", "byte"], e[0])
        jika i < 0 maka lempar("httpMinta(): pilihan '" + e[0] + "' tidak dikenal") akhir
        h[i] = e[1]
    }
    larik kepala = []
    untuk k dalam _pasangan(h[0]) {
        teks nama = "" + k[0]
        teks kecil_ = _ubahHuruf(nama, 65, 90, 32)
        jika tidak _httpToken(nama) atau tidak _httpNilaiSah("" + k[1]) maka lempar("httpMinta(): kepala '" + nama + "' tidak sah") akhir
        jika ada(["host", "content-length", "transfer-encoding", "connection"], kecil_) maka
            lempar("httpMinta(): kepala '" + nama + "' diatur otomatis")
        akhir
        kepala = tambah(kepala, [nama, "" + k[1], kecil_])
    }
    h[0] = kepala
    jika h[1] != kosong maka h[1] = "" + h[1] akhir
    kembali h
}

fungsi _httpAdaKepala(kepala, kecil_) {
    untuk k dalam kepala { jika k[2] == kecil_ maka kembali benar akhir }
    kembali salah
}

fungsi _httpSekali(metode, u, pil, tenggat) {
    // satu permintaan tanpa mengikuti pengalihan: [status, kepala, isi]
    angka batas = (tenggat - waktumilisdetik()) / 1000
    teks nama = u[1] + ":" + u[2]
    jika batas <= 0 maka lempar("waktu habis (" + nama + ")") akhir
    milik kon = kosong
    milik tls = kosong
    jika u[0] == "https" maka
        kon = tlsSambung(u[1], u[2], batas)
        tls = _tlsCari(kon[3])
    selain
        kon = sambung(u[1], u[2], batas)
    akhir
    larik c = _sokBaru(kon[3], tls, nama, batas)
    larik w = _wadahBaru(pil[4], 0 - 1)
    larik hasil = []
    milik galat = kosong
    coba {
        teks asal = _urlAsal(u)
        teks req = metode + " " + u[3] + " HTTP/1.1\r\nHost: " + potong(asal, cariTeks(asal, "://") + 3, panjang(asal)) + "\r\nConnection: close\r\n"
        jika tidak _httpAdaKepala(pil[0], "user-agent") maka req = req + "User-Agent: Loop/0.6\r\n" akhir
        jika tidak _httpAdaKepala(pil[0], "accept") maka req = req + "Accept: */*\r\n" akhir
        untuk k dalam pil[0] { req = req + k[0] + ": " + k[1] + "\r\n" }
        jika pil[1] != kosong maka
            req = req + "Content-Length: " + panjang(pil[1]) + "\r\n\r\n" + pil[1]
        selain
            jika metode == "POST" atau metode == "PUT" atau metode == "PATCH" maka req = req + "Content-Length: 0\r\n" akhir
            req = req + "\r\n"
        akhir
        _sokKirim(c, req)
        angka status = 100
        larik kepala = []
        selama status >= 100 dan status < 200 {
            teks b = _httpAda(_sokBaris(c, 8192))
            jika tidak regexCocok(b, "^HTTP/1\\.[01] [0-9]{3}( |$)") maka lempar("jawaban " + nama + " bukan HTTP/1.1") akhir
            status = teksAngka(potong(b, 9, 3))
            kepala = _httpKepala(c)
            jika status == 101 maka lempar("server beralih protokol tanpa diminta") akhir
        }
        // isi hanya ditulis ke berkas bila permintaannya berhasil
        jika pil[6] != kosong dan status >= 200 dan status < 300 maka
            milik buka_ = pil[7]
            angka fd = buka_(pil[6])
            jika fd < 0 maka lempar("tidak bisa menulis '" + pil[6] + "'") akhir
            w[3] = fd
        akhir
        jika metode != "HEAD" dan status != 204 dan status != 304 maka
            milik te = _httpCari(kepala, "transfer-encoding")
            jika te != kosong maka
                jika _ubahHuruf(te, 65, 90, 32) != "chunked" maka lempar("Transfer-Encoding '" + te + "' tidak didukung") akhir
                _sokChunk(c, w)
            selain
                _sokBadan(c, _httpPanjang(kepala), w)
            akhir
        akhir
        milik isi_ = ""
        jika w[3] < 0 maka
            jika pil[5] == benar maka
                isi_ = _wadahByte(w)
            selain
                jika _wadahAdaNol(w) maka lempar("isi dari " + nama + " berupa data biner: pakai httpUnduh() atau pilihan byte") akhir
                isi_ = _wadahTeks(w)
            akhir
        akhir
        hasil = [status, kepala, isi_, w[1]]
    } tangkap {
        galat = e
    }
    jika w[3] >= 0 maka _syscall(3, w[3]) akhir
    _wadahBebas(w)
    _sokBebas(c)
    tutupKoneksi(kon)
    jika galat != kosong maka lempar(galat) akhir
    kembali hasil
}

fungsi httpMinta(metode, url, pilihan) {
    kembali _httpMintaPil(metode, url, _httpPilihan(pilihan))
}

fungsi _httpBukaTulis(path) {
    // berkas tujuan httpUnduh()
    kembali _syscall(2, path, 577, 420)
}

fungsi _httpMintaPil(metode, url, pil) {
    jika tipe(metode) != "teks" maka lempar("httpMinta(): metode harus teks") akhir
    metode = _ubahHuruf(metode, 97, 122, 0 - 32)
    jika tidak regexCocok(metode, "^[A-Z]+$") maka lempar("httpMinta(): metode tidak sah") akhir
    larik u = _urlPecah(url)
    angka tenggat = waktumilisdetik() + lantai(pil[2] * 1000)
    angka sisa = pil[3]
    selama benar {
        larik r = _httpSekali(metode, u, pil, tenggat)
        milik lokasi = _httpCari(r[1], "location")
        angka st = r[0]
        jika (st == 301 atau st == 302 atau st == 303 atau st == 307 atau st == 308) dan lokasi != kosong dan pil[3] > 0 maka
            jika sisa == 0 maka lempar("terlalu banyak pengalihan (" + url + ")") akhir
            sisa -= 1
            larik baru = _urlPecah(urlGabung(_urlAsal(u) + u[3], lokasi))
            jika u[0] == "https" dan baru[0] == "http" maka lempar("server mengalihkan https ke http, dihentikan") akhir
            jika st == 303 atau ((st == 301 atau st == 302) dan metode == "POST") maka
                jika metode != "HEAD" maka metode = "GET" akhir
                pil[1] = kosong
                pil[0] = _httpBuang(pil[0], ["content-type"])
            akhir
            // rahasia tidak ikut dikirim ke server lain
            jika _urlAsal(baru) != _urlAsal(u) maka pil[0] = _httpBuang(pil[0], ["authorization", "cookie"]) akhir
            u = baru
        selain
            kembali [["status", st], ["url", _urlAsal(u) + u[3]], ["header", r[1]], ["isi", r[2]], ["byte", r[3]]]
        akhir
    }
}

fungsi _httpBuang(kepala, nama) {
    larik h = []
    untuk k dalam kepala { jika tidak ada(nama, k[2]) maka h = tambah(h, k) akhir }
    kembali h
}

fungsi httpBerhasil(jawaban) {
    angka s = kamusAmbil(jawaban, "status")
    kembali s >= 200 dan s < 300
}

fungsi httpHeader(jawaban, nama) {
    // nama tidak peduli huruf besar kecil; kosong bila tidak ada
    kembali _httpCari(kamusAmbil(jawaban, "header"), nama)
}

fungsi httpJson(jawaban) {
    kembali jsonUrai(kamusAmbil(jawaban, "isi"))
}

fungsi _httpWajib(j, url) {
    jika tidak httpBerhasil(j) maka lempar("status " + kamusAmbil(j, "status") + " dari " + url) akhir
    kembali j
}

fungsi httpAmbil(url) {
    kembali kamusAmbil(_httpWajib(httpMinta("GET", url), url), "isi")
}

fungsi httpKirim(url, isi_, jenis) {
    jika jenis == kosong maka jenis = "text/plain; charset=utf-8" akhir
    kembali httpMinta("POST", url, [["isi", isi_], ["header", [["Content-Type", jenis]]]])
}

fungsi httpKirimJson(url, nilai) {
    kembali httpKirim(url, jsonTeks(nilai), "application/json")
}

fungsi httpKirimForm(url, data) {
    kembali httpKirim(url, urlKueri(data), "application/x-www-form-urlencoded")
}

fungsi httpUnduh(url, path) {
    // ditulis ke berkas sementara dulu, jadi unduhan yang gagal tidak merusak berkas lama.
    // Hasilnya jumlah byte. Batas waktunya 1 jam, batas ukurannya 100 GB
    teks sementara = path + ".unduh-" + _sistemPID()
    angka n = 0
    milik galat = kosong
    coba {
        larik pil = _httpPilihan([["waktu", 3600], ["maks", 107374182400]])
        pil[6] = sementara
        pil[7] = _httpBukaTulis
        larik j = _httpMintaPil("GET", url, pil)
        _httpWajib(j, url)
        n = kamusAmbil(j, "byte")
        jika _syscall(82, sementara, path) < 0 maka lempar("tidak bisa menulis '" + path + "'") akhir
    } tangkap {
        galat = e
        _syscall(87, sementara)
    }
    jika galat != kosong maka lempar(galat) akhir
    kembali n
}
