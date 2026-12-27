// Library/cli.lp: opsi dan argumen untuk program terminal. Pakai dengan: pakai cli
//
//   milik c = cliBaru("salin", "Menyalin berkas", "1.0")
//   cliArgumen(c, "asal", "berkas yang disalin")
//   cliOpsi(c, "ulang", "u", "berapa kali dicoba", 3)
//   cliBendera(c, "diam", "d", "tanpa keterangan")
//   milik h = cliJalankan(c)
//   cetak petaAmbil(h, "asal") + petaAmbil(h, "ulang")
//
// --help dan --versi dibuatkan otomatis. Yang diterima: --ulang 5, --ulang=5, -u 5, -u5, -du 5,
// dan -- untuk menandai sisanya bukan opsi. Salah ketik menghasilkan pesan dan kode keluar 2.
pakai struktur
pakai terminal

// [tanda, nama, teks, nama program, keterangan, versi, opsi, argumen, perintah, fungsi, induk]
// opsi: [nama, huruf pendek, keterangan, bawaan, wajib, bendera]
// argumen: [nama, keterangan, bawaan, wajib, banyak]
fungsi cliBaru(nama, keterangan, versi) {
    jika keterangan == kosong maka keterangan = "" akhir
    kembali [_tandaObjek(), "cli", "[Cli " + nama + "]", nama, keterangan, versi, [], [], [], kosong, kosong]
}

fungsi _cliCek(c, nama) {
    jika tipe(c) != "cli" maka lempar(nama + "() butuh hasil cliBaru()") akhir
}

fungsi _cliTambahOpsi(c, o) {
    jika tidak regexCocok(o[0], "^[A-Za-z][A-Za-z0-9-]+$") atau o[0] == "help" atau o[0] == "perintah" maka lempar("cli: nama opsi '" + o[0] + "' tidak sah") akhir
    jika o[1] == kosong maka o[1] = "" akhir
    jika o[1] != "" maka
        jika tidak regexCocok(o[1], "^[A-Za-z]$") maka lempar("cli: huruf pendek '" + o[1] + "' tidak sah") akhir
    akhir
    untuk x dalam c[6] {
        jika x[0] == o[0] atau (o[1] != "" dan x[1] == o[1]) maka lempar("cli: opsi '" + o[0] + "' bentrok dengan '" + x[0] + "'") akhir
    }
    c[6] = tambah(c[6], o)
    kembali c
}

fungsi cliOpsi(c, nama, pendek, keterangan, bawaan, wajib) {
    // opsi bernilai. Kalau bawaannya angka, nilainya juga harus angka
    _cliCek(c, "cliOpsi")
    kembali _cliTambahOpsi(c, [nama, pendek, keterangan, bawaan, wajib == benar, salah])
}

fungsi cliBendera(c, nama, pendek, keterangan) {
    // opsi tanpa nilai: benar bila ditulis
    _cliCek(c, "cliBendera")
    kembali _cliTambahOpsi(c, [nama, pendek, keterangan, salah, salah, benar])
}

fungsi cliArgumen(c, nama, keterangan, bawaan) {
    // tanpa bawaan berarti wajib. Nama berakhiran "..." menampung semua sisanya sebagai larik
    _cliCek(c, "cliArgumen")
    milik banyak = akhiriDengan(nama, "...")
    jika banyak maka nama = potong(nama, 0, panjang(nama) - 3) akhir
    untuk a dalam c[7] {
        jika a[4] maka lempar("cli: tidak boleh ada argumen setelah '" + a[0] + "...'") akhir
        jika tidak a[3] dan bawaan == kosong maka lempar("cli: argumen wajib '" + nama + "' harus sebelum yang boleh kosong") akhir
    }
    c[7] = tambah(c[7], [nama, keterangan, bawaan, bawaan == kosong, banyak])
    kembali c
}

fungsi cliPerintah(c, nama, keterangan, fungsi_) {
    // subperintah, seperti "git commit". Hasilnya diberi opsi dan argumen sendiri.
    // fungsi_ (boleh kosong) dipanggil cliJalankan() dengan hasil penguraian
    _cliCek(c, "cliPerintah")
    milik s = cliBaru(nama, keterangan)
    s[9] = fungsi_
    s[10] = c
    c[8] = tambah(c[8], s)
    kembali s
}

fungsi _cliCari(c, nama) {
    // opsi milik perintah ini atau induknya
    milik x = c
    selama x != kosong {
        untuk o dalam x[6] { jika (panjang(nama) == 1 dan o[1] == nama) atau o[0] == nama maka kembali o akhir }
        x = x[10]
    }
    kembali kosong
}

fungsi _cliJarak(a, b) {
    // jumlah suntingan dari a ke b
    larik baris = []
    angka j = 0
    selama j <= panjang(b) {
        baris = tambah(baris, j)
        j += 1
    }
    angka i = 1
    selama i <= panjang(a) {
        larik baru = [i]
        j = 1
        selama j <= panjang(b) {
            angka biaya = 1
            jika karakter(a, i - 1) == karakter(b, j - 1) maka biaya = 0 akhir
            baru = tambah(baru, min([baru[j - 1] + 1, baris[j] + 1, baris[j - 1] + biaya]))
            j += 1
        }
        baris = baru
        i += 1
    }
    kembali baris[panjang(b)]
}

fungsi _cliMirip(nama, daftar) {
    teks h = ""
    angka terdekat = 3
    untuk d dalam daftar {
        angka j = _cliJarak(nama, d)
        jika j < terdekat dan j < panjang(d) maka
            terdekat = j
            h = d
        akhir
    }
    kembali h
}

fungsi _cliTidakKenal(c, nama) {
    larik semua = ["help"]
    milik x = c
    selama x != kosong {
        untuk o dalam x[6] { semua = tambah(semua, o[0]) }
        x = x[10]
    }
    teks m = _cliMirip(nama, semua)
    teks awalan = "--"
    jika panjang(nama) == 1 maka
        awalan = "-"
        m = ""
    akhir
    jika m != "" maka m = ", maksudnya --" + m + "?" akhir
    lempar("opsi " + awalan + nama + " tidak dikenal" + m)
}

fungsi _cliNilai(o, s) {
    jika tipe(o[3]) != "angka" maka kembali s akhir
    jika tidak regexCocok(s, "^[+-]?[0-9]+([.][0-9]+)?$") maka lempar("--" + o[0] + " harus angka, bukan '" + s + "'") akhir
    kembali keAngka(s)
}

fungsi _cliSepertiOpsi(c, s) {
    // "-5" dianggap angka biasa kecuali ada opsi bernama 5
    jika tidak mulaiDengan(s, "-") atau s == "-" maka kembali salah akhir
    kembali tidak regexCocok(s, "^-[0-9]+([.][0-9]+)?$")
}

fungsi cliUrai(c, daftar) {
    // larik teks -> peta berisi semua opsi dan argumen. Kunci "perintah" berisi nama subperintah,
    // yang bertingkat dipisah spasi. --help dan --versi hanya menghasilkan kunci bernama itu
    _cliCek(c, "cliUrai")
    kembali _cliUrai(c, daftar)[0]
}

fungsi _cliUrai(c, daftar) {
    // [peta, perintah terdalam, "" atau "help" atau "versi"]
    milik h = petaBaru()
    milik x = c
    larik posisi = []
    angka i = 0
    angka n = panjang(daftar)
    angka habis = 0
    selama i < n {
        teks s = daftar[i]
        i += 1
        jika habis == 1 atau tidak _cliSepertiOpsi(x, s) maka
            jika panjang(x[8]) > 0 dan panjang(posisi) == 0 dan habis == 0 maka
                milik ketemu = kosong
                larik nama_ = []
                untuk p dalam x[8] {
                    nama_ = tambah(nama_, p[3])
                    jika p[3] == s maka ketemu = p akhir
                }
                jika ketemu == kosong maka
                    teks m = _cliMirip(s, nama_)
                    jika m != "" maka m = ", maksudnya " + m + "?" akhir
                    lempar("perintah '" + s + "' tidak dikenal" + m)
                akhir
                x = ketemu
                petaIsi(h, "perintah", trim(petaAmbil(h, "perintah", "") + " " + s))
            selain
                posisi = tambah(posisi, s)
            akhir
        selain
            jika s == "--" maka
                habis = 1
            selain
                jika s == "--help" atau (s == "-h" dan _cliCari(x, "h") == kosong) maka
                    petaIsi(h, "help", benar)
                    kembali [h, x, "help"]
                akhir
                jika s == "--versi" dan _cliCari(x, "versi") == kosong dan c[5] != kosong maka
                    petaIsi(h, "versi", benar)
                    kembali [h, x, "versi"]
                akhir
                jika mulaiDengan(s, "--") maka
                    // --nama atau --nama=nilai
                    teks nama = potong(s, 2, panjang(s))
                    milik nilai = kosong
                    angka sm = cariTeks(nama, "=")
                    jika sm >= 0 maka
                        nilai = potong(nama, sm + 1, panjang(nama))
                        nama = potong(nama, 0, sm)
                    akhir
                    milik o = kosong
                    jika panjang(nama) > 1 maka o = _cliCari(x, nama) akhir
                    jika o == kosong maka _cliTidakKenal(x, nama) akhir
                    jika o[5] maka
                        jika nilai != kosong maka lempar("--" + nama + " tidak menerima nilai") akhir
                        petaIsi(h, o[0], benar)
                    selain
                        jika nilai == kosong maka
                            jika i >= n maka lempar("--" + nama + " butuh nilai") akhir
                            jika _cliSepertiOpsi(x, daftar[i]) maka lempar("--" + nama + " butuh nilai. Kalau nilainya diawali -, tulis --" + nama + "=" + daftar[i]) akhir
                            nilai = daftar[i]
                            i += 1
                        akhir
                        petaIsi(h, o[0], _cliNilai(o, nilai))
                    akhir
                selain
                    // -a, -abc, -n5, -n 5
                    angka k = 1
                    selama k < panjang(s) {
                        teks huruf = karakter(s, k)
                        milik o2 = _cliCari(x, huruf)
                        jika o2 == kosong maka _cliTidakKenal(x, huruf) akhir
                        k += 1
                        jika o2[5] maka
                            petaIsi(h, o2[0], benar)
                        selain
                            teks nilai2 = potong(s, k, panjang(s))
                            jika nilai2 == "" maka
                                jika i >= n maka lempar("-" + huruf + " butuh nilai") akhir
                                jika _cliSepertiOpsi(x, daftar[i]) maka lempar("-" + huruf + " butuh nilai") akhir
                                nilai2 = daftar[i]
                                i += 1
                            akhir
                            petaIsi(h, o2[0], _cliNilai(o2, nilai2))
                            k = panjang(s)
                        akhir
                    }
                akhir
            akhir
        akhir
    }
    jika panjang(x[8]) > 0 maka lempar("butuh nama perintah") akhir
    // argumen berposisi
    i = 0
    untuk a dalam x[7] {
        jika a[4] maka
            larik sisa = potongArray(posisi, i, panjang(posisi) - i)
            i = panjang(posisi)
            jika panjang(sisa) == 0 dan a[3] maka lempar("argumen <" + a[0] + "> wajib diisi") akhir
            jika panjang(sisa) == 0 maka petaIsi(h, a[0], a[2]) selain petaIsi(h, a[0], sisa) akhir
        selain
            jika i < panjang(posisi) maka
                petaIsi(h, a[0], posisi[i])
                i += 1
            selain
                jika a[3] maka lempar("argumen <" + a[0] + "> wajib diisi") akhir
                petaIsi(h, a[0], a[2])
            akhir
        akhir
    }
    jika i < panjang(posisi) maka lempar("argumen '" + posisi[i] + "' berlebih") akhir
    // nilai bawaan
    milik y = x
    selama y != kosong {
        untuk o3 dalam y[6] {
            jika tidak petaAda(h, o3[0]) maka
                jika o3[4] maka lempar("--" + o3[0] + " wajib diisi") akhir
                petaIsi(h, o3[0], o3[3])
            akhir
        }
        y = y[10]
    }
    kembali [h, x, ""]
}

fungsi _cliNamaPenuh(c) {
    jika c[10] == kosong maka kembali c[3] akhir
    kembali _cliNamaPenuh(c[10]) + " " + c[3]
}

fungsi _cliKolom(judul, baris) {
    // dua kolom rata kiri
    jika panjang(baris) == 0 maka kembali "" akhir
    angka lebar = 0
    untuk b dalam baris { lebar = maks([lebar, terminalLebar(b[0])]) }
    teks h = "\n" + judul + "\n"
    untuk b2 dalam baris {
        teks kiri = b2[0]
        jika b2[1] != "" maka ulang lebar - terminalLebar(b2[0]) { kiri = kiri + " " } akhir
        jika b2[1] != "" maka kiri = kiri + "  " + b2[1] akhir
        h = h + "  " + kiri + "\n"
    }
    kembali h
}

fungsi cliBantuan(c) {
    // teks yang ditampilkan --help
    _cliCek(c, "cliBantuan")
    teks h = ""
    jika c[4] != "" maka h = c[4] + "\n\n" akhir
    h = h + "Pakai: " + _cliNamaPenuh(c)
    jika panjang(c[8]) > 0 maka h = h + " <perintah>" akhir
    h = h + " [opsi]"
    larik arg = []
    untuk a dalam c[7] {
        teks nama = a[0]
        jika a[4] maka nama = nama + "..." akhir
        jika a[3] maka h = h + " <" + nama + ">" selain h = h + " [" + nama + "]" akhir
        teks ket = "" + a[1]
        jika tidak a[3] dan tipe(a[2]) != "larik" dan a[2] != "" maka ket = ket + " (bawaan: " + a[2] + ")" akhir
        arg = tambah(arg, [nama, ket])
    }
    h = h + "\n"
    larik per = []
    untuk p dalam c[8] { per = tambah(per, [p[3], p[4]]) }
    larik ops = []
    milik x = c
    selama x != kosong {
        untuk o dalam x[6] {
            teks n = "    --" + o[0]
            jika o[1] != "" maka n = "-" + o[1] + ", --" + o[0] akhir
            jika tidak o[5] maka n = n + " <nilai>" akhir
            teks k2 = "" + o[2]
            jika o[4] maka k2 = k2 + " (wajib)" akhir
            jika tidak o[5] dan o[3] != kosong dan o[3] != "" maka k2 = k2 + " (bawaan: " + o[3] + ")" akhir
            ops = tambah(ops, [n, k2])
        }
        x = x[10]
    }
    teks bantu = "-h, --help"
    jika _cliCari(c, "h") != kosong maka bantu = "    --help" akhir
    ops = tambah(ops, [bantu, "tampilkan bantuan ini"])
    jika c[5] != kosong maka ops = tambah(ops, ["    --versi", "tampilkan versi"]) akhir
    kembali h + _cliKolom("Perintah:", per) + _cliKolom("Argumen:", arg) + _cliKolom("Opsi:", ops)
}

fungsi cliJalankan(c, daftar) {
    // urai argumen program (atau daftar), tangani --help, --versi, dan salah ketik
    _cliCek(c, "cliJalankan")
    jika daftar == kosong maka
        daftar = _sistemArgumen()
        daftar = potongArray(daftar, 1, panjang(daftar) - 1)
    akhir
    larik r = []
    coba {
        r = _cliUrai(c, daftar)
    } tangkap {
        _terminalTulis(c[3] + ": " + e + "\nCoba '" + c[3] + " --help' untuk bantuan\n")
        _sistemKeluar(2)
    }
    milik x = r[1]
    jika r[2] == "help" maka
        cetakTanpaBaris(cliBantuan(x))
        _sistemKeluar(0)
    akhir
    jika r[2] == "versi" maka
        cetak c[3] + " " + c[5]
        _sistemKeluar(0)
    akhir
    jika x[9] != kosong maka
        milik f = x[9]
        f(r[0])
    akhir
    kembali r[0]
}
