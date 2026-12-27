// Library/uji.lp: tes untuk program Loop. Pakai dengan: pakai uji
//
//   ujiKelompok("hitung")
//   ujiSama(2 + 2, 4, "tambah")
//   ujiGalat(fungsiSalah, "bagi nol", "pembagian")
//   ujiSelesai()          ringkasan; keluar dengan kode 1 bila ada yang gagal
pakai terminal
pakai struktur

angka _ujiLulus = 0
angka _ujiGagal = 0
larik _ujiDaftarGagal = []
teks _ujiNama = ""

fungsi ujiKelompok(nama) {
    _ujiNama = nama
    cetak terminalWarna(nama, "tebal")
}

fungsi _ujiTampil(x) {
    jika x == kosong maka kembali "kosong" akhir
    teks s = "" + x
    jika tipe(x) == "larik" maka
        larik bagian = []
        untuk e2 dalam x { bagian = tambah(bagian, _ujiTampil(e2)) }
        s = "[" + gabungTeks(bagian, ", ") + "]"
    akhir
    jika tipe(x) == "teks" maka s = "\"" + gantiTeks(s, "\n", "\\n") + "\"" akhir
    jika panjang(s) > 300 maka s = potong(s, 0, 300) + "... (" + panjang(s) + " byte)" akhir
    kembali s
}

fungsi _ujiCatat(lulus, nama, rincian) {
    jika nama == kosong maka nama = "tes ke-" + (_ujiLulus + _ujiGagal + 1) akhir
    jika lulus maka
        _ujiLulus += 1
        cetak "  " + terminalWarna("lulus", "hijau") + "  " + nama
        kembali benar
    akhir
    _ujiGagal += 1
    cetak "  " + terminalWarna("GAGAL", "merah tebal") + "  " + nama
    untuk b dalam rincian { cetak "         " + b }
    teks lengkap = nama
    jika _ujiNama != "" maka lengkap = _ujiNama + ": " + nama akhir
    _ujiDaftarGagal = tambah(_ujiDaftarGagal, lengkap)
    kembali salah
}

fungsi _ujiSetara(a, b) {
    jika tipe(a) != tipe(b) maka kembali salah akhir
    jika tipe(a) == "peta" maka
        // urutan penyisipan tidak dihitung
        jika petaUkuran(a) != petaUkuran(b) maka kembali salah akhir
        untuk e dalam petaPasangan(a) {
            jika tidak petaAda(b, e[0]) maka kembali salah akhir
            jika tidak _ujiSetara(e[1], petaAmbil(b, e[0])) maka kembali salah akhir
        }
        kembali benar
    akhir
    jika tipe(a) == "larik" maka
        jika panjang(a) != panjang(b) maka kembali salah akhir
        angka i = 0
        selama i < panjang(a) {
            jika tidak _ujiSetara(a[i], b[i]) maka kembali salah akhir
            i += 1
        }
        kembali benar
    akhir
    kembali a == b
}

fungsi ujiSama(dapat, harap, nama) {
    // larik dan peta dibandingkan sampai ke isinya; angka 1 dan teks "1" dianggap beda
    kembali _ujiCatat(_ujiSetara(dapat, harap), nama, ["harap  " + _ujiTampil(harap) + " (" + tipe(harap) + ")", "dapat  " + _ujiTampil(dapat) + " (" + tipe(dapat) + ")"])
}

fungsi ujiBeda(dapat, terlarang, nama) {
    kembali _ujiCatat(tidak _ujiSetara(dapat, terlarang), nama, ["seharusnya bukan " + _ujiTampil(terlarang)])
}

fungsi ujiBenar(syarat, nama) {
    milik lulus = salah
    jika tipe(syarat) == "bool" maka lulus = syarat akhir
    kembali _ujiCatat(lulus, nama, ["harap benar, dapat " + _ujiTampil(syarat)])
}

fungsi ujiDekat(dapat, harap, selisih, nama) {
    // untuk pecahan; selisih boleh dikosongkan (0.000001)
    jika selisih == kosong maka selisih = 0.000001 akhir
    milik lulus = salah
    jika tipe(dapat) == "angka" maka
        angka beda = dapat - harap
        lulus = beda <= selisih dan beda >= 0 - selisih
    akhir
    kembali _ujiCatat(lulus, nama, ["harap  " + _ujiTampil(harap) + " (selisih paling besar " + selisih + ")", "dapat  " + _ujiTampil(dapat)])
}

fungsi ujiGalat(fungsi_, potongan, nama) {
    // fungsi_() harus melempar galat yang pesannya memuat potongan
    milik pesan = kosong
    coba { fungsi_() } tangkap { pesan = "" + e }
    jika pesan == kosong maka kembali _ujiCatat(salah, nama, ["harap galat, ternyata tidak ada"]) akhir
    jika potongan == kosong maka potongan = "" akhir
    kembali _ujiCatat(cariTeks(pesan, potongan) >= 0, nama, ["harap galat memuat " + _ujiTampil(potongan), "dapat  " + _ujiTampil(pesan)])
}

fungsi ujiJalankan(nama, fungsi_) {
    // kelompok tes dalam satu fungsi: galat yang tidak tertangkap dihitung gagal, tes lain tetap jalan
    ujiKelompok(nama)
    coba { fungsi_() } tangkap { _ujiCatat(salah, "berhenti di tengah", ["galat: " + e]) }
    _ujiNama = ""
}

fungsi ujiRingkasan() {
    // [lulus, gagal] tanpa menghentikan program
    kembali [_ujiLulus, _ujiGagal]
}

fungsi ujiSelesai() {
    cetak ""
    jika _ujiGagal > 0 maka
        untuk g dalam _ujiDaftarGagal { cetak terminalWarna("gagal", "merah") + "  " + g }
        cetak terminalWarna("" + _ujiGagal + " gagal", "merah tebal") + ", " + _ujiLulus + " lulus"
        _sistemKeluar(1)
    akhir
    cetak terminalWarna("" + _ujiLulus + " tes lulus", "hijau tebal")
    _sistemKeluar(0)
}
