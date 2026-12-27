// Library/waktu.lp: tanggal dan jam. Pakai dengan: pakai waktu
//
// Waktu disimpan sebagai detik Unix (sejak 1970-01-01 UTC). Zona ditulis dalam jam:
// WIB = 7, WITA = 8, WIT = 9. Kalau dikosongkan, dianggap UTC.

fungsi waktuKini() {
    kembali waktuSekarang()
}

fungsi waktuFormat(t, pola, zona) {
    // YYYY MM DD HH mm SS, ditambah HARI dan BULAN untuk nama dalam bahasa Indonesia
    jika zona == kosong maka zona = 0 akhir
    angka lokal = t + zona * 3600
    teks h = formatWaktu(lokal, pola)
    larik u = waktuUrai(t, zona)
    h = gantiTeks(h, "HARI", namaHari(u[6]))
    kembali gantiTeks(h, "BULAN", namaBulan(u[1]))
}

fungsi waktuUrai(t, zona) {
    // [tahun, bulan, tanggal, jam, menit, detik, hari]; hari: 1 = Senin .. 7 = Minggu
    jika zona == kosong maka zona = 0 akhir
    t = lantai(t + zona * 3600)
    angka hari = lantai(t / 86400)
    angka sisa = t - hari * 86400
    larik tg = _tanggalDari(hari)
    angka jam = lantai(sisa / 3600)
    angka menit = lantai(sisa % 3600 / 60)
    kembali [tg[0], tg[1], tg[2], jam, menit, sisa % 60, _hariKe(hari)]
}

fungsi _hariKe(hari) {
    // 1970-01-01 jatuh pada hari Kamis
    angka r = (hari + 3) % 7
    jika r < 0 maka r += 7 akhir
    kembali r + 1
}

fungsi waktuBuat(tahun, bulan, tanggal, jam, menit, detik) {
    // menurut UTC; jam, menit, detik boleh dikosongkan. Untuk zona lain lihat waktuGeserZona()
    jika bulan < 1 atau bulan > 12 maka lempar("waktuBuat(): bulan " + bulan + " tidak ada") akhir
    jika tanggal < 1 atau tanggal > hariDalamBulan(tahun, bulan) maka
        lempar("waktuBuat(): tanggal " + tanggal + " tidak ada di bulan " + bulan + " tahun " + tahun)
    akhir
    jika jam == kosong maka jam = 0 akhir
    jika menit == kosong maka menit = 0 akhir
    jika detik == kosong maka detik = 0 akhir
    kembali _hariSipil(tahun, bulan, tanggal) * 86400 + jam * 3600 + menit * 60 + detik
}

fungsi waktuGeserZona(t, zona) {
    // jam yang ditulis menurut zona -> detik Unix. waktuGeserZona(waktuBuat(2026, 1, 1, 8, 0, 0), 8)
    kembali t - zona * 3600
}

fungsi _hariSipil(y, m, d) {
    jika m <= 2 maka y -= 1 akhir
    angka era = lantai(y / 400)
    angka yoe = y - era * 400
    angka mp = (m + 9) % 12
    angka doy = lantai((153 * mp + 2) / 5) + d - 1
    angka doe = yoe * 365 + lantai(yoe / 4) - lantai(yoe / 100) + doy
    kembali era * 146097 + doe - 719468
}

fungsi _dua(s, i, n, asal) {
    teks p = potong(s, i, n)
    jika tidak regexCocok(p, "^[0-9]+$") atau panjang(p) != n maka
        lempar("waktuDariISO(): format tidak dikenal: " + asal)
    akhir
    kembali teksAngka(p)
}

fungsi waktuDariISO(s) {
    // "2026-12-26", "2026-12-26T08:30:00", boleh diakhiri Z, +08:00, atau -0330
    angka n = panjang(s)
    angka y = _dua(s, 0, 4, s)
    jika karakter(s, 4) != "-" atau karakter(s, 7) != "-" maka _dua("", 0, 1, s) akhir
    angka t = waktuBuat(y, _dua(s, 5, 2, s), _dua(s, 8, 2, s), 0, 0, 0)
    jika n == 10 maka kembali t akhir
    teks pemisah = karakter(s, 10)
    jika (pemisah != "T" dan pemisah != " ") atau karakter(s, 13) != ":" maka _dua("", 0, 1, s) akhir
    t += _dua(s, 11, 2, s) * 3600 + _dua(s, 14, 2, s) * 60
    angka i = 16
    jika karakter(s, i) == ":" maka
        t += _dua(s, 17, 2, s)
        i = 19
    akhir
    // pecahan detik diabaikan
    jika karakter(s, i) == "." maka
        i += 1
        selama regexCocok(karakter(s, i), "^[0-9]$") { i += 1 }
    akhir
    teks z = karakter(s, i)
    jika z == "Z" maka i += 1 akhir
    jika z == "+" atau z == "-" maka
        angka geser = _dua(s, i + 1, 2, s) * 3600
        i += 3
        jika karakter(s, i) == ":" maka i += 1 akhir
        jika i < n maka
            geser += _dua(s, i, 2, s) * 60
            i += 2
        akhir
        jika z == "+" maka t -= geser selain t += geser akhir
    akhir
    jika i != n maka _dua("", 0, 1, s) akhir
    kembali t
}

fungsi waktuTambahHari(t, n) {
    kembali t + n * 86400
}

fungsi waktuTambahBulan(t, n) {
    // tanggal 31 dijepit ke hari terakhir bulan tujuan
    larik u = waktuUrai(t)
    angka b = u[0] * 12 + u[1] - 1 + n
    angka tahun = lantai(b / 12)
    angka bulan = b - tahun * 12 + 1
    angka tanggal = u[2]
    angka batas = hariDalamBulan(tahun, bulan)
    jika tanggal > batas maka tanggal = batas akhir
    kembali waktuBuat(tahun, bulan, tanggal, u[3], u[4], u[5])
}

fungsi selisihHari(a, b) {
    // jumlah pergantian hari dari a ke b (UTC)
    kembali lantai(b / 86400) - lantai(a / 86400)
}

fungsi adalahKabisat(tahun) {
    kembali (tahun % 4 == 0 dan tahun % 100 != 0) atau tahun % 400 == 0
}

fungsi hariDalamBulan(tahun, bulan) {
    jika bulan == 2 maka
        jika adalahKabisat(tahun) maka kembali 29 akhir
        kembali 28
    akhir
    jika bulan == 4 atau bulan == 6 atau bulan == 9 atau bulan == 11 maka kembali 30 akhir
    kembali 31
}

fungsi namaHari(n) {
    kembali ["Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu", "Minggu"][n - 1]
}

fungsi namaBulan(n) {
    kembali ["Januari", "Februari", "Maret", "April", "Mei", "Juni", "Juli", "Agustus", "September", "Oktober", "November", "Desember"][n - 1]
}

fungsi durasiTeks(detik) {
    // 93784 -> "1 hari 2 jam 3 menit 4 detik"
    detik = lantai(detik)
    jika detik < 0 maka kembali "-" + durasiTeks(0 - detik) akhir
    larik satuan = [[86400, "hari"], [3600, "jam"], [60, "menit"], [1, "detik"]]
    teks h = ""
    untuk s dalam satuan {
        angka n = lantai(detik / s[0])
        detik = detik - n * s[0]
        jika n > 0 maka
            jika h != "" maka h = h + " " akhir
            h = h + n + " " + s[1]
        akhir
    }
    jika h == "" maka kembali "0 detik" akhir
    kembali h
}
