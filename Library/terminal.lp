// Library/terminal.lp: warna, progres, menu, dan masukan rahasia. Pakai dengan: pakai terminal
//
// Warna dan gerak hanya dipakai bila keluarannya memang terminal, jadi hasil yang dialihkan
// ke berkas tetap bersih. Variabel lingkungan NO_COLOR mematikan warna.

// -1 belum diperiksa, 0 mati, 1 hidup
angka _terminalNyala = 0 - 1

fungsi terminalAda(fd) {
    // fd: 0 masukan, 1 keluaran (bawaan), 2 galat
    jika fd == kosong maka fd = 1 akhir
    mentah {
        penunjuk<angka8> t = alokasi(64)
        angka64 r = syscall(16, fd, 21505, t)
        bebas(t)
        kembali r == 0
    }
}

fungsi terminalPakaiWarna(nyala) {
    // paksa warna hidup (benar) atau mati (salah)
    jika nyala == benar maka _terminalNyala = 1 selain _terminalNyala = 0 akhir
}

fungsi terminalWarna(isi_, gaya) {
    // gaya: "merah", "hijau tebal", "putih latar-biru", ...
    larik daftar = [["tebal", 1], ["redup", 2], ["miring", 3], ["garisbawah", 4], ["balik", 7],
        ["hitam", 30], ["merah", 31], ["hijau", 32], ["kuning", 33], ["biru", 34], ["ungu", 35], ["sian", 36], ["putih", 37], ["abu", 90]]
    jika _terminalNyala < 0 maka
        _terminalNyala = 0
        jika _sistemEnvGet("NO_COLOR") == "" dan _sistemEnvGet("TERM") != "dumb" dan terminalAda(1) maka _terminalNyala = 1 akhir
    akhir
    larik kode = []
    untuk g dalam pisah(gaya, " ") {
        jika g != "" maka
            angka latar = 0
            teks nama = g
            jika mulaiDengan(g, "latar-") maka
                latar = 10
                nama = potong(g, 6, panjang(g))
            akhir
            jika tidak kamusAda(daftar, nama) maka lempar("terminalWarna(): gaya '" + g + "' tidak dikenal") akhir
            angka k = kamusAmbil(daftar, nama)
            jika latar > 0 dan k < 30 maka lempar("terminalWarna(): gaya '" + g + "' tidak dikenal") akhir
            kode = tambah(kode, k + latar)
        akhir
    }
    jika _terminalNyala == 0 atau panjang(kode) == 0 maka kembali "" + isi_ akhir
    kembali _esc("") + gabungTeks(kode, ";") + "m" + isi_ + _esc("0m")
}

fungsi _esc(s) {
    // urutan kendali terminal: ESC [ s
    kembali dariKode(27) + "[" + s
}

fungsi terminalUkuran() {
    // [baris, kolom]; 24 x 80 bila bukan terminal
    mentah {
        penunjuk<angka16> u = alokasi(8)
        angka64 r = syscall(16, 1, 21523, u)
        jika r != 0 maka r = syscall(16, 2, 21523, u) akhir
        larik h = [24, 80]
        jika r == 0 dan u[0] > 0 dan u[1] > 0 maka h = [u[0], u[1]] akhir
        bebas(u)
        kembali h
    }
}

fungsi _utf8Lebar(k) {
    // jumlah byte huruf UTF-8 dari byte pertamanya
    jika k >= 240 maka kembali 4 akhir
    jika k >= 224 maka kembali 3 akhir
    jika k >= 192 maka kembali 2 akhir
    kembali 1
}

fungsi _utf8Kode(s, i, n) {
    angka k = _baca8(s, i)
    jika n == 1 maka kembali k akhir
    angka h = k % bitKiri(1, 7 - n)
    angka j = 1
    selama j < n {
        h = h * 64 + _baca8(s, i + j) % 64
        j += 1
    }
    kembali h
}

fungsi _lebarHuruf(k) {
    // kolom yang dipakai satu huruf: 0 untuk tanda gabung, 2 untuk huruf Asia Timur dan emoji
    jika k < 768 maka kembali 1 akhir
    jika k <= 879 atau (k >= 8203 dan k <= 8205) atau (k >= 65024 dan k <= 65039) maka kembali 0 akhir
    jika (k >= 4352 dan k <= 4447) atau (k >= 11904 dan k <= 42191) atau (k >= 44032 dan k <= 55203) maka kembali 2 akhir
    jika (k >= 63744 dan k <= 64255) atau (k >= 65281 dan k <= 65376) atau (k >= 127744 dan k <= 129791) atau (k >= 131072 dan k <= 262141) maka kembali 2 akhir
    kembali 1
}

fungsi terminalLebar(s) {
    // jumlah kolom yang dipakai teks di layar; kode warna tidak dihitung
    s = "" + s
    angka i = 0
    angka n = panjang(s)
    angka h = 0
    selama i < n {
        angka k = _baca8(s, i)
        jika k == 27 maka
            i += 2
            selama i < n dan _baca8(s, i) < 64 { i += 1 }
            i += 1
        selain
            angka b = _utf8Lebar(k)
            jika i + b > n maka b = 1 akhir
            h += _lebarHuruf(_utf8Kode(s, i, b))
            i += b
        akhir
    }
    kembali h
}

fungsi terminalPotong(s, kolom) {
    // potong teks tanpa kode warna supaya muat; yang terpotong diakhiri ".."
    s = "" + s
    jika terminalLebar(s) <= kolom maka kembali s akhir
    angka i = 0
    angka h = 0
    selama benar {
        angka b = _utf8Lebar(_baca8(s, i))
        angka l = _lebarHuruf(_utf8Kode(s, i, b))
        jika h + l > kolom - 2 maka kembali _irisTeks(s, 0, i) + ".." akhir
        h += l
        i += b
    }
}

fungsi _terminalTulis(s) {
    // langsung ke keluaran galat, supaya tidak tercampur dengan hasil program
    _syscall(1, 2, s, panjang(s))
}

// progres

fungsi progresBaru(total, label) {
    // [tanda, nama, teks, total, sekarang, label, mulai, terakhir digambar, terminal]
    jika tipe(total) != "angka" maka lempar("progresBaru(): total harus angka") akhir
    jika label == kosong maka label = "" akhir
    milik p = [_tandaObjek(), "progres", "[Progres]", total, 0, label, waktumilisdetik(), 0, terminalAda(2)]
    _progresGambar(p, benar)
    kembali p
}

fungsi _durasi(ms) {
    angka d = lantai(ms / 1000)
    jika d < 60 maka kembali "" + d + " dtk" akhir
    jika d < 3600 maka kembali "" + lantai(d / 60) + " mnt " + d % 60 + " dtk" akhir
    kembali "" + lantai(d / 3600) + " jam " + lantai(d % 3600 / 60) + " mnt"
}

fungsi _progresGambar(p, paksa) {
    jika p[8] == salah maka kembali 0 akhir
    angka kini = waktumilisdetik()
    jika paksa == salah dan kini - p[7] < 50 maka kembali 0 akhir
    p[7] = kini
    angka bagian = 1
    jika p[3] > 0 maka bagian = p[4] / p[3] akhir
    jika bagian > 1 maka bagian = 1 akhir
    jika bagian < 0 maka bagian = 0 akhir
    angka penuh = lantai(bagian * 30)
    teks b = "\r" + _esc("K") + p[5] + " ["
    ulang penuh { b = b + "=" }
    ulang 30 - penuh { b = b + " " }
    b = b + "] " + lantai(bagian * 100) + "% " + p[4] + "/" + p[3]
    angka lewat = kini - p[6]
    jika bagian > 0 dan bagian < 1 dan lewat > 1000 maka b = b + " sisa " + _durasi(lewat / bagian - lewat) akhir
    _terminalTulis(b)
}

fungsi progresMaju(p, n) {
    // maju n langkah (bawaan 1)
    jika n == kosong maka n = 1 akhir
    kembali progresAtur(p, p[4] + n)
}

fungsi progresAtur(p, nilai) {
    p[4] = nilai
    _progresGambar(p, nilai >= p[3])
    kembali p
}

fungsi progresSelesai(p, pesan) {
    jika p[8] == benar maka _terminalTulis("\r" + _esc("K")) akhir
    jika pesan == kosong maka pesan = p[5] + " selesai" akhir
    _terminalTulis(trim(pesan) + " (" + _durasi(waktumilisdetik() - p[6]) + ")\n")
}

// membaca tombol satu per satu

larik _terminalAsal = []

fungsi _terminalMentah(nyala) {
    // matikan gema dan penundaan per baris; keadaan lama disimpan untuk dikembalikan
    mentah {
        penunjuk<angka8> t = alokasi(64)
        jika nyala == 1 maka
            jika syscall(16, 0, 21505, t) != 0 maka lempar("masukan bukan terminal") akhir
            _terminalAsal = bungkusLarik(t, 36)
            penunjuk<angka32> f = alamat(t)
            // ISIG, ICANON, ECHO
            f[3] = angka32(bitAND(f[3], 4294967284))
            t[22] = 0
            t[23] = 1
            syscall(16, 0, 21506, t)
        selain
            angka64 i = 0
            untuk x dalam _terminalAsal {
                t[i] = x
                i += 1
            }
            jika i == 36 maka syscall(16, 0, 21506, t) akhir
        akhir
        bebas(t)
    }
}

fungsi _terminalTombol() {
    // "atas", "bawah", "enter", "batal", "hapus", "habis", atau hurufnya
    teks s = ""
    mentah {
        penunjuk<angka8> t = alokasi(16)
        angka64 n = 0 - 4
        selama n == 0 - 4 { n = syscall(0, 0, t, 1) }
        jika n == 1 dan t[0] == 27 maka
            // sisa urutan panah datang bersamaan; tombol Esc sendirian tidak punya lanjutan
            penunjuk<angka32> pf = alokasi(8)
            pf[1] = 1
            jika syscall(7, pf, 1, 30) == 1 maka n = 1 + syscall(0, 0, t + 1, 8) akhir
            bebas(pf)
        akhir
        angka64 lebih = 0
        jika n == 1 dan t[0] >= 192 maka
            lebih = 1
            jika t[0] >= 224 maka lebih = 2 akhir
            jika t[0] >= 240 maka lebih = 3 akhir
            selama n < lebih + 1 dan n > 0 {
                angka64 r = syscall(0, 0, t + n, 1)
                jika r <= 0 maka n = 0 selain n += 1 akhir
            }
        akhir
        jika n <= 0 maka s = "habis" selain
            angka k = t[0]
            s = bungkusTeks(t, n)
            jika k == 10 atau k == 13 maka s = "enter" akhir
            jika k == 127 atau k == 8 maka s = "hapus" akhir
            jika k == 3 maka s = "henti" akhir
            jika k == 4 maka s = "habis" akhir
            jika k == 27 maka
                angka k3 = t[2]
                s = "lain"
                jika n == 1 maka s = "batal" akhir
                jika n == 3 dan k3 == 65 maka s = "atas" akhir
                jika n == 3 dan k3 == 66 maka s = "bawah" akhir
            akhir
            jika k == 0 maka s = "lain" akhir
        akhir
        bebas(t)
    }
    kembali s
}

fungsi _terminalHenti() {
    // Ctrl+C: kembalikan terminal dulu baru keluar
    _terminalMentah(0)
    _terminalTulis(_esc("?25h") + "\n")
    _sistemKeluar(130)
}

fungsi terminalRahasia(tanya) {
    // baca satu baris tanpa menampilkannya, untuk password. kosong bila masukannya sudah habis
    jika tanya == kosong maka tanya = "" akhir
    jika tidak terminalAda(0) maka kembali masukan() akhir
    _terminalTulis(tanya)
    _terminalMentah(1)
    larik huruf = []
    selama benar {
        teks t = _terminalTombol()
        jika t == "henti" maka _terminalHenti() akhir
        jika t == "enter" atau (t == "habis" dan panjang(huruf) == 0) maka
            _terminalMentah(0)
            _terminalTulis("\n")
            jika t == "habis" maka kembali kosong akhir
            kembali gabungTeks(huruf, "")
        akhir
        jika t == "hapus" maka
            jika panjang(huruf) > 0 maka huruf = potongArray(huruf, 0, panjang(huruf) - 1) akhir
        selain
            jika panjang(t) <= 4 dan _baca8(t, 0) >= 32 dan tidak ada(["atas", "lain"], t) maka huruf = tambah(huruf, t) akhir
        akhir
    }
}

fungsi terminalPilih(judul, daftar, awal) {
    // pilih dengan panah dan Enter; hasilnya indeks, atau kosong bila dibatalkan dengan Esc.
    // Kalau bukan terminal, pilihannya diketik berupa nomor
    angka n = panjang(daftar)
    jika n == 0 maka lempar("terminalPilih(): daftarnya kosong") akhir
    jika awal == kosong maka awal = 0 akhir
    jika tidak terminalAda(0) atau tidak terminalAda(2) maka kembali _pilihNomor(judul, daftar) akhir
    larik uk = terminalUkuran()
    angka tampil = min([n, maks([uk[0] - 3, 1])])
    angka kursor = awal
    angka gulir = 0
    _terminalMentah(1)
    _terminalTulis(_esc("?25l") + judul + "\n")
    milik hasil = kosong
    angka lagi = 1
    angka pertama = 1
    selama lagi == 1 {
        jika kursor < gulir maka gulir = kursor akhir
        jika kursor >= gulir + tampil maka gulir = kursor - tampil + 1 akhir
        teks g = ""
        jika pertama == 0 maka g = _esc("") + tampil + "A" akhir
        pertama = 0
        angka i = gulir
        selama i < gulir + tampil {
            teks b = terminalPotong("" + daftar[i], uk[1] - 3)
            jika i == kursor maka g = g + "\r" + _esc("K") + _esc("7m") + "> " + b + _esc("0m") + "\n" selain g = g + "\r" + _esc("K") + "  " + b + "\n" akhir
            i += 1
        }
        _terminalTulis(g)
        teks t = _terminalTombol()
        jika t == "atas" atau t == "k" maka kursor = (kursor + n - 1) % n akhir
        jika t == "bawah" atau t == "j" maka kursor = (kursor + 1) % n akhir
        jika t == "henti" maka _terminalHenti() akhir
        jika t == "enter" maka
            hasil = kursor
            lagi = 0
        akhir
        jika t == "batal" atau t == "habis" atau t == "q" maka lagi = 0 akhir
    }
    _terminalMentah(0)
    teks tutup_ = _esc("") + (tampil + 1) + "A\r" + _esc("J") + judul
    jika hasil != kosong maka tutup_ = tutup_ + " " + daftar[hasil] akhir
    _terminalTulis(tutup_ + "\n" + _esc("?25h"))
    kembali hasil
}

fungsi _pilihNomor(judul, daftar) {
    teks g = judul + "\n"
    angka i = 0
    selama i < panjang(daftar) {
        g = g + "  " + (i + 1) + ". " + daftar[i] + "\n"
        i += 1
    }
    _terminalTulis(g)
    selama benar {
        _terminalTulis("Nomor (1-" + panjang(daftar) + "): ")
        milik s = masukan()
        jika s == kosong atau s == "" maka kembali kosong akhir
        jika regexCocok(trim(s), "^[0-9]{1,9}$") maka
            i = teksAngka(trim(s))
            jika i >= 1 dan i <= panjang(daftar) maka kembali i - 1 akhir
        akhir
    }
}

fungsi terminalBersih() {
    jika terminalAda(1) maka cetakTanpaBaris(_esc("2J") + _esc("H")) akhir
}
