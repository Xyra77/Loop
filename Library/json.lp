// Library/json.lp: baca dan tulis JSON. Pakai dengan: pakai json
//
//   objek JSON  <-> kamus (larik berisi [kunci, nilai]), jadi bisa langsung kamusAmbil()
//   larik JSON  <-> larik          null <-> kosong
// Peta dari pakai struktur juga bisa ditulis. Karena kamus kosong dan larik kosong sama-sama [],
// keduanya ditulis sebagai []; pakai petaBaru() bila perlu {}.
pakai matematika

// status pengurai: [teks, posisi, panjang]
fungsi jsonUrai(s) {
    jika tipe(s) != "teks" maka lempar("jsonUrai() butuh teks") akhir
    larik u = [s, 0, panjang(s)]
    milik h = _jsonNilai(u, 0)
    _jsonSpasi(u)
    jika u[1] < u[2] maka _jsonGalat(u, "ada sisa setelah nilai selesai") akhir
    kembali h
}

fungsi _jsonGalat(u, pesan) {
    angka baris = 1
    angka kolom = 1
    angka i = 0
    selama i < u[1] {
        jika karakter(u[0], i) == "\n" maka
            baris += 1
            kolom = 1
        selain
            kolom += 1
        akhir
        i += 1
    }
    lempar("JSON baris " + baris + " kolom " + kolom + ": " + pesan)
}

fungsi _jsonSpasi(u) {
    teks s = u[0]
    angka i = u[1]
    selama benar {
        teks c = karakter(s, i)
        jika c != " " dan c != "\n" dan c != "\t" dan c != "\r" maka hentikan akhir
        i += 1
    }
    u[1] = i
}

fungsi _jsonNilai(u, dalam_) {
    jika dalam_ > 500 maka _jsonGalat(u, "terlalu dalam (lebih dari 500 tingkat)") akhir
    _jsonSpasi(u)
    teks c = karakter(u[0], u[1])
    jika c == "\"" maka kembali _jsonTeks(u) akhir
    jika c == "{" maka kembali _jsonObjek(u, dalam_) akhir
    jika c == "[" maka kembali _jsonLarik(u, dalam_) akhir
    jika c == "t" maka kembali _jsonKata(u, "true", benar) akhir
    jika c == "f" maka kembali _jsonKata(u, "false", salah) akhir
    jika c == "n" maka kembali _jsonKata(u, "null", kosong) akhir
    jika c == "" maka _jsonGalat(u, "teks habis sebelum nilai selesai") akhir
    kembali _jsonAngka(u)
}

fungsi _jsonKata(u, kata, nilai) {
    jika potong(u[0], u[1], panjang(kata)) != kata maka _jsonGalat(u, "nilai tidak dikenal") akhir
    u[1] = u[1] + panjang(kata)
    kembali nilai
}

fungsi _jsonDigit(s, i) {
    // maju melewati angka 0-9; hasil: posisi sesudahnya
    selama benar {
        teks c = karakter(s, i)
        jika c == "" maka kembali i akhir
        angka k = kodeKarakter(c)
        jika k < 48 atau k > 57 maka kembali i akhir
        i += 1
    }
}

fungsi _jsonAngka(u) {
    teks s = u[0]
    angka awal = u[1]
    angka i = awal
    jika karakter(s, i) == "-" maka i += 1 akhir
    angka j = _jsonDigit(s, i)
    jika j == i maka _jsonGalat(u, "nilai tidak dikenal") akhir
    jika karakter(s, i) == "0" dan j > i + 1 maka _jsonGalat(u, "angka tidak boleh diawali 0") akhir
    jika karakter(s, j) == "." maka
        i = j + 1
        j = _jsonDigit(s, i)
        jika j == i maka _jsonGalat(u, "butuh angka setelah titik") akhir
    akhir
    teks e = karakter(s, j)
    jika e == "e" atau e == "E" maka
        i = j + 1
        teks t = karakter(s, i)
        jika t == "+" atau t == "-" maka i += 1 akhir
        j = _jsonDigit(s, i)
        jika j == i maka _jsonGalat(u, "butuh angka setelah e") akhir
    akhir
    u[1] = j
    kembali teksAngka(potong(s, awal, j - awal))
}

fungsi _jsonHex4(u, i) {
    angka n = 0
    angka k = 0
    selama k < 4 {
        teks c = karakter(u[0], i + k)
        angka d = 0 - 1
        jika c != "" maka
            d = kodeKarakter(c)
            jika d >= 48 dan d <= 57 maka
                d = d - 48
            selain
                jika d >= 97 dan d <= 102 maka
                    d = d - 87
                selain
                    jika d >= 65 dan d <= 70 maka d = d - 55 selain d = 0 - 1 akhir
                akhir
            akhir
        akhir
        jika d < 0 maka _jsonGalat(u, "kode \\u butuh 4 digit heksadesimal") akhir
        n = n * 16 + d
        k += 1
    }
    kembali n
}

fungsi _jsonUtf8(k) {
    jika k < 128 maka kembali dariKode(k) akhir
    jika k < 2048 maka kembali dariKode(192 + bitKanan(k, 6)) + dariKode(128 + k % 64) akhir
    jika k < 65536 maka
        kembali dariKode(224 + bitKanan(k, 12)) + dariKode(128 + bitKanan(k, 6) % 64) + dariKode(128 + k % 64)
    akhir
    kembali dariKode(240 + bitKanan(k, 18)) + dariKode(128 + bitKanan(k, 12) % 64) + dariKode(128 + bitKanan(k, 6) % 64) + dariKode(128 + k % 64)
}

fungsi _jsonTeks(u) {
    teks s = u[0]
    angka i = u[1] + 1
    angka awal = i
    teks h = ""
    selama benar {
        teks c = karakter(s, i)
        jika c == "" maka _jsonGalat(u, "tanda kutip tidak ditutup") akhir
        jika c == "\"" maka
            u[1] = i + 1
            kembali h + potong(s, awal, i - awal)
        akhir
        jika kodeKarakter(c) < 32 maka
            u[1] = i
            _jsonGalat(u, "karakter kendali harus ditulis dengan escape")
        akhir
        jika c == "\\" maka
            h = h + potong(s, awal, i - awal)
            teks e = karakter(s, i + 1)
            i += 2
            pilih e {
                kasus "n" -> h = h + "\n"
                kasus "t" -> h = h + "\t"
                kasus "r" -> h = h + "\r"
                kasus "b" -> h = h + dariKode(8)
                kasus "f" -> h = h + dariKode(12)
                kasus "/" -> h = h + "/"
                kasus "\\" -> h = h + "\\"
                kasus "\"" -> h = h + "\""
                kasus "u" -> h = h + _jsonU(u, i)
                selain -> _jsonGalat(u, "escape tidak dikenal: \\" + e)
            }
            jika e == "u" maka i = u[1] akhir
            awal = i
        selain
            i += 1
        akhir
    }
}

fungsi _jsonU(u, i) {
    // \uXXXX, termasuk pasangan surrogate; posisi sesudahnya ditaruh di u[1]
    angka k = _jsonHex4(u, i)
    u[1] = i + 4
    jika k == 0 maka _jsonGalat(u, "\\u0000 tidak bisa disimpan di teks Loop") akhir
    jika k >= 55296 dan k < 56320 maka
        jika karakter(u[0], i + 4) + karakter(u[0], i + 5) == "\\u" maka
            angka r = _jsonHex4(u, i + 6)
            jika r >= 56320 dan r < 57344 maka
                u[1] = i + 10
                kembali _jsonUtf8(65536 + (k - 55296) * 1024 + (r - 56320))
            akhir
        akhir
    akhir
    // surrogate tanpa pasangan diganti karakter pengganti U+FFFD
    jika k >= 55296 dan k < 57344 maka k = 65533 akhir
    kembali _jsonUtf8(k)
}

fungsi _jsonLarik(u, dalam_) {
    larik h = []
    u[1] = u[1] + 1
    _jsonSpasi(u)
    jika karakter(u[0], u[1]) == "]" maka
        u[1] = u[1] + 1
        kembali h
    akhir
    selama benar {
        h = tambah(h, _jsonNilai(u, dalam_ + 1))
        _jsonSpasi(u)
        teks c = karakter(u[0], u[1])
        jika c != "," dan c != "]" maka _jsonGalat(u, "butuh , atau ]") akhir
        u[1] = u[1] + 1
        jika c == "]" maka kembali h akhir
    }
}

fungsi _jsonObjek(u, dalam_) {
    larik h = []
    u[1] = u[1] + 1
    _jsonSpasi(u)
    jika karakter(u[0], u[1]) == "}" maka
        u[1] = u[1] + 1
        kembali h
    akhir
    selama benar {
        _jsonSpasi(u)
        jika karakter(u[0], u[1]) != "\"" maka _jsonGalat(u, "kunci objek harus teks berkutip") akhir
        teks k = _jsonTeks(u)
        _jsonSpasi(u)
        jika karakter(u[0], u[1]) != ":" maka _jsonGalat(u, "butuh : setelah kunci") akhir
        u[1] = u[1] + 1
        h = tambah(h, [k, _jsonNilai(u, dalam_ + 1)])
        _jsonSpasi(u)
        teks c = karakter(u[0], u[1])
        jika c != "," dan c != "}" maka _jsonGalat(u, "butuh , atau }") akhir
        u[1] = u[1] + 1
        jika c == "}" maka kembali h akhir
    }
}

// menulis
fungsi jsonKutip(s) {
    teks h = "\""
    angka i = 0
    angka awal = 0
    angka n = panjang(s)
    selama i < n {
        angka k = kodeKarakter(karakter(s, i))
        jika k < 32 atau k == 34 atau k == 92 maka
            h = h + potong(s, awal, i - awal) + _jsonEscape(k)
            awal = i + 1
        akhir
        i += 1
    }
    kembali h + potong(s, awal, n - awal) + "\""
}

fungsi _jsonEscape(k) {
    jika k == 34 maka kembali "\\\"" akhir
    jika k == 92 maka kembali "\\\\" akhir
    jika k == 10 maka kembali "\\n" akhir
    jika k == 13 maka kembali "\\r" akhir
    jika k == 9 maka kembali "\\t" akhir
    teks hex = "0123456789abcdef"
    kembali "\\u00" + karakter(hex, bitKanan(k, 4)) + karakter(hex, k % 16)
}

fungsi _jsonAdaKunci(x) {
    // kamus: larik tak kosong yang semua isinya [teks, nilai]
    jika panjang(x) == 0 maka kembali salah akhir
    untuk e dalam x {
        jika tipe(e) != "larik" maka kembali salah akhir
        jika panjang(e) != 2 maka kembali salah akhir
        jika tipe(e[0]) != "teks" maka kembali salah akhir
    }
    kembali benar
}

fungsi jsonTeks(x) {
    // satu baris rapat
    kembali _jsonTulis(x, "", "")
}

fungsi jsonRapi(x) {
    // berbaris-baris dengan inden 2 spasi
    kembali _jsonTulis(x, "\n", "  ")
}

fungsi _jsonTulis(x, baris, inden) {
    teks t = tipe(x)
    jika t == "teks" maka kembali jsonKutip(x) akhir
    jika t == "kosong" maka kembali "null" akhir
    jika t == "bool" maka
        jika x maka kembali "true" akhir
        kembali "false"
    akhir
    jika t == "angka" maka
        teks a = angkaTepat(x)
        jika a == "nan" atau a == "inf" atau a == "-inf" maka lempar("jsonTeks(): JSON tidak mengenal " + a) akhir
        kembali a
    akhir
    angka objek = 0
    jika t == "peta" maka
        // pasangan peta: kunci di x[4], nilai di x[5], penanda hidup di x[6]
        larik ps = []
        angka j = 0
        selama j < panjang(x[4]) {
            jika x[6][j] == 1 maka ps = tambah(ps, ["" + x[4][j], x[5][j]]) akhir
            j += 1
        }
        jika panjang(ps) == 0 maka kembali "{}" akhir
        x = ps
        objek = 1
    selain
        jika t != "larik" maka lempar("jsonTeks(): tipe " + t + " tidak bisa ditulis sebagai JSON") akhir
        jika panjang(x) == 0 maka kembali "[]" akhir
        jika _jsonAdaKunci(x) maka objek = 1 akhir
    akhir
    teks dalam_ = baris + inden
    teks pisah_ = "," + dalam_
    teks titik2 = ":"
    teks h = "["
    jika objek == 1 maka h = "{" akhir
    jika baris != "" maka titik2 = ": " akhir
    h = h + dalam_
    angka i = 0
    angka n = panjang(x)
    selama i < n {
        jika i > 0 maka h = h + pisah_ akhir
        jika objek == 1 maka
            h = h + jsonKutip(x[i][0]) + titik2 + _jsonTulis(x[i][1], dalam_, inden)
        selain
            h = h + _jsonTulis(x[i], dalam_, inden)
        akhir
        i += 1
    }
    jika objek == 1 maka kembali h + baris + "}" akhir
    kembali h + baris + "]"
}

fungsi jsonBaca(path) {
    kembali jsonUrai(bacaFileTeks(path))
}

fungsi jsonSimpan(path, x) {
    kembali tulisFileTeks(path, jsonRapi(x) + "\n")
}
