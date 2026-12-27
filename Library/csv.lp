// Library/csv.lp: tabel CSV sesuai RFC 4180. Pakai dengan: pakai csv
// Semua sel dibaca sebagai teks; ubah sendiri dengan keAngka() bila perlu.

fungsi csvUrai(s, pemisah) {
    // larik baris, tiap baris larik sel. pemisah bawaan ","
    jika pemisah == kosong maka pemisah = "," akhir
    larik tabel = []
    larik baris = []
    teks sel = ""
    angka n = panjang(s)
    angka i = 0
    angka awal = 0
    angka baris_no = 1
    // ada: baris ini sudah punya isi, jadi tetap dicatat walau berkas berakhir tanpa \n
    angka ada_ = 0
    selama i < n {
        teks c = karakter(s, i)
        jika c == "\"" dan i == awal maka
            // sel berkutip: "" di dalamnya berarti satu tanda kutip
            angka mulai = baris_no
            i += 1
            awal = i
            selama benar {
                teks k = karakter(s, i)
                jika k == "" maka lempar("csvUrai(): tanda kutip di baris " + mulai + " tidak ditutup") akhir
                jika k == "\n" maka baris_no += 1 akhir
                jika k == "\"" maka
                    sel = sel + potong(s, awal, i - awal)
                    jika karakter(s, i + 1) != "\"" maka hentikan akhir
                    sel = sel + "\""
                    i += 1
                    awal = i + 1
                akhir
                i += 1
            }
            i += 1
            awal = i
            ada_ = 1
            teks b = karakter(s, i)
            jika b != "" dan b != pemisah dan b != "\n" dan b != "\r" maka
                lempar("csvUrai(): ada teks setelah tanda kutip penutup di baris " + baris_no)
            akhir
        selain
            jika c == pemisah maka
                baris = tambah(baris, sel + potong(s, awal, i - awal))
                sel = ""
                awal = i + 1
                ada_ = 1
            selain
                jika c == "\n" maka
                    angka u = i
                    jika u > awal maka
                        jika karakter(s, u - 1) == "\r" maka u -= 1 akhir
                    akhir
                    baris = tambah(baris, sel + potong(s, awal, u - awal))
                    tabel = tambah(tabel, baris)
                    baris = []
                    sel = ""
                    awal = i + 1
                    baris_no += 1
                    ada_ = 0
                akhir
            akhir
            i += 1
        akhir
    }
    jika ada_ == 1 atau awal < n maka
        baris = tambah(baris, sel + potong(s, awal, n - awal))
        tabel = tambah(tabel, baris)
    akhir
    kembali tabel
}

fungsi csvSel(x, pemisah) {
    teks t = "" + x
    jika cariTeks(t, pemisah) < 0 dan cariTeks(t, "\"") < 0 dan cariTeks(t, "\n") < 0 dan cariTeks(t, "\r") < 0 maka
        kembali t
    akhir
    kembali "\"" + gantiTeks(t, "\"", "\"\"") + "\""
}

fungsi csvTeks(tabel, pemisah) {
    jika pemisah == kosong maka pemisah = "," akhir
    teks h = ""
    untuk baris dalam tabel {
        angka i = 0
        selama i < panjang(baris) {
            jika i > 0 maka h = h + pemisah akhir
            h = h + csvSel(baris[i], pemisah)
            i += 1
        }
        // satu sel kosong ditulis "" supaya tidak dikira baris kosong
        jika panjang(baris) == 1 maka
            jika "" + baris[0] == "" maka h = h + "\"\"" akhir
        akhir
        h = h + "\n"
    }
    kembali h
}

fungsi csvKamus(tabel) {
    // baris pertama jadi nama kolom; tiap baris lain jadi kamus
    larik h = []
    angka i = 1
    selama i < panjang(tabel) {
        larik d = []
        angka j = 0
        selama j < panjang(tabel[0]) dan j < panjang(tabel[i]) {
            d = tambah(d, [tabel[0][j], tabel[i][j]])
            j += 1
        }
        h = tambah(h, d)
        i += 1
    }
    kembali h
}

fungsi csvKolom(tabel, nama) {
    // semua isi satu kolom, dicari dari nama di baris pertama
    angka j = 0
    selama j < panjang(tabel[0]) {
        jika tabel[0][j] == nama maka
            larik h = []
            angka i = 1
            selama i < panjang(tabel) {
                h = tambah(h, tabel[i][j])
                i += 1
            }
            kembali h
        akhir
        j += 1
    }
    lempar("csvKolom(): kolom '" + nama + "' tidak ada")
}

fungsi csvBaca(path, pemisah) {
    kembali csvUrai(bacaFileTeks(path), pemisah)
}

fungsi csvSimpan(path, tabel, pemisah) {
    kembali tulisFileTeks(path, csvTeks(tabel, pemisah))
}
