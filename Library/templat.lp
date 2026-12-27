// Library/templat.lp: isi HTML atau teks dari data. Pakai dengan: pakai templat
//
//   {{ nama }}  {{ pembeli.kota }}          nilai, karakter HTML berbahaya diamankan
//   {{{ html }}}                            nilai apa adanya, hanya untuk HTML buatan sendiri
//   {{#jika lunas}} ... {{selain}} ... {{/jika}}      juga: tidak lunas, status == "baru", jumlah != 0
//   {{#untuk b dalam barang}} {{nomor}}. {{b.nama}} {{selain}} kosong {{/untuk}}
//   {{! catatan yang tidak ikut tampil }}
//
// Data berupa kamus atau peta. Nama yang tidak ada di data menghasilkan galat, kecuali di dalam #jika.
// Pengamanan berlaku untuk isi elemen dan atribut berkutip, bukan untuk isi <script>.
pakai struktur

fungsi htmlAman(s) {
    // & < > " ' diganti supaya teks dari pengguna tidak terbaca sebagai HTML
    s = "" + s
    teks h = ""
    angka awal = 0
    angka i = 0
    angka n = panjang(s)
    selama i < n {
        angka k = _baca8(s, i)
        teks ganti_ = ""
        jika k == 38 maka ganti_ = "&amp;" akhir
        jika k == 60 maka ganti_ = "&lt;" akhir
        jika k == 62 maka ganti_ = "&gt;" akhir
        jika k == 34 maka ganti_ = "&quot;" akhir
        jika k == 39 maka ganti_ = "&#39;" akhir
        jika ganti_ != "" maka
            h = h + _irisTeks(s, awal, i) + ganti_
            awal = i + 1
        akhir
        i += 1
    }
    jika awal == 0 maka kembali s akhir
    kembali h + _irisTeks(s, awal, n)
}

// urai: [sumber, posisi, baris]; simpul:
//   ["teks", isi]  ["nilai", jalur, baris, mentah]  ["jika", syarat, isi, selain, baris]
//   ["untuk", nama, jalur, isi, selain, baris]

fungsi _templatGalat(baris, pesan) {
    lempar("templat baris " + baris + ": " + pesan)
}

fungsi _templatToken(s) {
    // potong sumber jadi [jenis, isi, baris]: "teks", "tag", "mentah"
    larik h = []
    angka n = panjang(s)
    angka i = 0
    angka awal = 0
    angka baris = 1
    selama i < n {
        angka k = _baca8(s, i)
        jika k == 10 maka baris += 1 akhir
        angka buka = 0
        jika k == 123 dan i + 1 < n maka
            jika _baca8(s, i + 1) == 123 maka buka = 1 akhir
        akhir
        jika buka == 1 maka
            jika i > awal maka h = tambah(h, ["teks", _irisTeks(s, awal, i), baris]) akhir
            teks jenis = "tag"
            angka lebar = 2
            jika i + 2 < n maka
                jika _baca8(s, i + 2) == 123 maka
                    jenis = "mentah"
                    lebar = 3
                akhir
            akhir
            angka mulai = i + lebar
            angka j = mulai
            angka ketemu = 0
            angka b0 = baris
            selama ketemu == 0 {
                jika j + lebar > n maka _templatGalat(b0, "{{ tidak ditutup") akhir
                angka cocok = 1
                angka q = 0
                selama q < lebar {
                    jika _baca8(s, j + q) != 125 maka cocok = 0 akhir
                    q += 1
                }
                jika cocok == 1 maka
                    ketemu = 1
                selain
                    jika _baca8(s, j) == 10 maka baris += 1 akhir
                    j += 1
                akhir
            }
            teks isi_ = trim(_irisTeks(s, mulai, j))
            jika tidak mulaiDengan(isi_, "!") atau jenis == "mentah" maka h = tambah(h, [jenis, isi_, b0]) akhir
            i = j + lebar
            awal = i
        selain
            i += 1
        akhir
    }
    jika awal < n maka h = tambah(h, ["teks", _irisTeks(s, awal, n), baris]) akhir
    kembali h
}

fungsi _templatJalur(s, baris) {
    jika tidak regexCocok(s, "^[A-Za-z_][A-Za-z0-9_]*(\\.[A-Za-z0-9_-]+)*$") maka _templatGalat(baris, "'" + s + "' bukan nama yang sah") akhir
    kembali pisah(s, ".")
}

fungsi _templatOperan(s, baris) {
    // ["tetap", nilai] atau ["jalur", [...]]
    s = trim(s)
    angka n = panjang(s)
    jika n >= 2 dan mulaiDengan(s, "\"") dan akhiriDengan(s, "\"") maka kembali ["tetap", potong(s, 1, n - 2)] akhir
    jika regexCocok(s, "^-?[0-9]+(\\.[0-9]+)?$") maka kembali ["tetap", keAngka(s)] akhir
    jika s == "benar" maka kembali ["tetap", benar] akhir
    jika s == "salah" maka kembali ["tetap", salah] akhir
    kembali ["jalur", _templatJalur(s, baris)]
}

fungsi _templatSyarat(s, baris) {
    // [balik, operan] atau [balik, operan, operan]
    untuk op dalam ["==", "!="] {
        angka p = cariTeks(s, op)
        jika p > 0 maka
            kembali [op == "!=", _templatOperan(potong(s, 0, p), baris), _templatOperan(potong(s, p + 2, panjang(s)), baris)]
        akhir
    }
    jika mulaiDengan(s, "tidak ") maka kembali [benar, _templatOperan(potong(s, 6, panjang(s)), baris)] akhir
    kembali [salah, _templatOperan(s, baris)]
}

fungsi _templatBlok(u, penutup, baris) {
    // u = [token, posisi]; hasilnya [simpul, kata yang menghentikan]
    larik h = []
    selama u[1] < panjang(u[0]) {
        larik t = u[0][u[1]]
        u[1] = u[1] + 1
        teks s = t[1]
        jika t[0] == "teks" maka
            h = tambah(h, ["teks", s])
        selain
            jika t[0] == "mentah" maka
                h = tambah(h, ["nilai", _templatJalur(s, t[2]), t[2], benar])
            selain
                angka c = 0
                jika s != "" maka c = _baca8(s, 0) akhir
                jika s == "selain" atau c == 47 maka
                    jika penutup == "" atau (c == 47 dan s != "/" + penutup) maka _templatGalat(t[2], "{{" + s + "}} tidak punya pasangan") akhir
                    kembali [h, s]
                akhir
                jika c == 35 maka
                    h = tambah(h, _templatBuka(u, s, t[2]))
                selain
                    h = tambah(h, ["nilai", _templatJalur(s, t[2]), t[2], salah])
                akhir
            akhir
        akhir
    }
    jika penutup != "" maka _templatGalat(baris, "{{#" + penutup + "}} tidak ditutup") akhir
    kembali [h, ""]
}

fungsi _templatBuka(u, s, baris) {
    jika mulaiDengan(s, "#jika ") maka
        larik syarat = _templatSyarat(trim(potong(s, 6, panjang(s))), baris)
        larik b = _templatDua(u, "jika", baris)
        kembali ["jika", syarat, b[0], b[1], baris]
    akhir
    jika mulaiDengan(s, "#untuk ") maka
        larik f = []
        untuk x dalam pisah(potong(s, 7, panjang(s)), " ") { jika x != "" maka f = tambah(f, x) akhir }
        angka sah = 0
        jika panjang(f) == 3 maka
            jika f[1] == "dalam" dan cariTeks(f[0], ".") < 0 maka sah = 1 akhir
        akhir
        jika sah == 0 maka _templatGalat(baris, "tulis {{#untuk nama dalam daftar}}") akhir
        _templatJalur(f[0], baris)
        larik jalur = _templatJalur(f[2], baris)
        larik b2 = _templatDua(u, "untuk", baris)
        kembali ["untuk", f[0], jalur, b2[0], b2[1], baris]
    akhir
    _templatGalat(baris, "{{" + s + "}} tidak dikenal")
}

fungsi _templatDua(u, nama, baris) {
    // isi blok dan bagian {{selain}}-nya
    larik a = _templatBlok(u, nama, baris)
    jika a[1] != "selain" maka kembali [a[0], []] akhir
    larik b = _templatBlok(u, nama, baris)
    jika b[1] == "selain" maka _templatGalat(baris, "{{selain}} ganda") akhir
    kembali [a[0], b[0]]
}

fungsi templatSiapkan(sumber) {
    // urai sekali, pakai berkali-kali
    jika tipe(sumber) != "teks" maka lempar("templatSiapkan() butuh teks") akhir
    kembali [_tandaObjek(), "templat", "[Templat]", _templatBlok([_templatToken(sumber), 0], "", 1)[0]]
}

// mengisi; lingkup = larik [nama, nilai] dari #untuk, yang paling dalam di belakang

fungsi _templatCari(wadah, nama) {
    // [ketemu, nilai]
    jika tipe(wadah) == "peta" maka
        jika petaAda(wadah, nama) maka kembali [benar, petaAmbil(wadah, nama)] akhir
        kembali [salah, kosong]
    akhir
    jika tipe(wadah) == "larik" maka
        jika regexCocok(nama, "^[0-9]{1,9}$") maka
            angka i = teksAngka(nama)
            jika i < panjang(wadah) maka kembali [benar, wadah[i]] akhir
            kembali [salah, kosong]
        akhir
        untuk e dalam wadah {
            jika tipe(e) == "larik" maka
                jika panjang(e) == 2 maka
                    jika e[0] == nama maka kembali [benar, e[1]] akhir
                akhir
            akhir
        }
    akhir
    kembali [salah, kosong]
}

fungsi _templatAmbil(jalur, data, lingkup) {
    larik r = [salah, kosong]
    angka i = panjang(lingkup) - 1
    selama i >= 0 dan r[0] == salah {
        jika lingkup[i][0] == jalur[0] maka r = [benar, lingkup[i][1]] akhir
        i -= 1
    }
    jika r[0] == salah maka r = _templatCari(data, jalur[0]) akhir
    i = 1
    selama i < panjang(jalur) dan r[0] == benar {
        r = _templatCari(r[1], jalur[i])
        i += 1
    }
    kembali r
}

fungsi _templatWajib(jalur, data, lingkup, baris) {
    larik r = _templatAmbil(jalur, data, lingkup)
    jika r[0] == salah maka _templatGalat(baris, "'" + gabungTeks(jalur, ".") + "' tidak ada di data") akhir
    kembali r[1]
}

fungsi _templatOperanNilai(o, data, lingkup) {
    jika o[0] == "tetap" maka kembali o[1] akhir
    kembali _templatAmbil(o[1], data, lingkup)[1]
}

fungsi _templatBenar(x) {
    // salah, kosong, 0, teks kosong, dan larik kosong dianggap salah
    jika x == kosong maka kembali salah akhir
    teks t = tipe(x)
    jika t == "bool" maka kembali x akhir
    jika t == "angka" maka kembali x != 0 akhir
    jika t == "teks" maka kembali x != "" akhir
    jika t == "larik" maka kembali panjang(x) > 0 akhir
    jika t == "peta" maka kembali petaUkuran(x) > 0 akhir
    kembali benar
}

fungsi _templatIsi(simpul, data, lingkup, aman) {
    teks h = ""
    untuk s dalam simpul {
        teks j = s[0]
        jika j == "teks" maka h = h + s[1] akhir
        jika j == "nilai" maka
            milik v = _templatWajib(s[1], data, lingkup, s[2])
            jika v == kosong maka v = "" akhir
            jika aman == 1 dan s[3] == salah maka v = htmlAman(v) akhir
            h = h + ("" + v)
        akhir
        jika j == "jika" maka
            larik sy = s[1]
            milik a = _templatOperanNilai(sy[1], data, lingkup)
            milik hasil = salah
            jika panjang(sy) == 3 maka hasil = a == _templatOperanNilai(sy[2], data, lingkup) selain hasil = _templatBenar(a) akhir
            jika hasil != sy[0] maka h = h + _templatIsi(s[2], data, lingkup, aman) selain h = h + _templatIsi(s[3], data, lingkup, aman) akhir
        akhir
        jika j == "untuk" maka
            milik daftar = _templatWajib(s[2], data, lingkup, s[5])
            jika tipe(daftar) == "peta" maka daftar = petaPasangan(daftar) akhir
            jika tipe(daftar) != "larik" maka _templatGalat(s[5], "'" + gabungTeks(s[2], ".") + "' bukan daftar") akhir
            jika panjang(daftar) == 0 maka
                h = h + _templatIsi(s[4], data, lingkup, aman)
            selain
                angka no = 1
                untuk x dalam daftar {
                    h = h + _templatIsi(s[3], data, tambah(tambah(lingkup, ["nomor", no]), [s[1], x]), aman)
                    no += 1
                }
            akhir
        akhir
    }
    kembali h
}

fungsi _templatJalan(t, data, aman) {
    jika tipe(t) == "teks" maka t = templatSiapkan(t) akhir
    jika tipe(t) != "templat" maka lempar("templat harus teks atau hasil templatSiapkan()") akhir
    jika data == kosong maka data = [] akhir
    kembali _templatIsi(t[3], data, [], aman)
}

fungsi templatIsi(t, data) {
    // untuk HTML
    kembali _templatJalan(t, data, 1)
}

fungsi templatTeks(t, data) {
    // untuk teks biasa (surat, berkas konfigurasi): tidak ada yang diamankan
    kembali _templatJalan(t, data, 0)
}

fungsi templatBerkas(path, data) {
    // seperti templatIsi(), templatnya dibaca dari berkas
    teks s = bacaFileTeks(path)
    jika s == "" maka lempar("templatBerkas(): '" + path + "' kosong atau tidak ada") akhir
    kembali templatIsi(s, data)
}
