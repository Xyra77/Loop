// Fungsi bawaan yang selalu ada di program native: teks, larik, kamus, matematika, dan regex. Yang tidak terpakai dibuang saat kompilasi.
fungsi kamusBaru() {
    kembali []
}

fungsi kamusSet(d, key, val) {
    angka i = 0
    angka n = panjang(d)
    selama i < n {
        jika d[i][0] == key maka
            d[i] = [key, val]
            kembali d
        akhir
        i += 1
    }
    kembali tambah(d, [key, val])
}

fungsi kamusAmbil(d, key) {
    angka i = 0
    angka n = panjang(d)
    selama i < n {
        jika d[i][0] == key maka
            kembali d[i][1]
        akhir
        i += 1
    }
    kembali ""
}

fungsi kamusAda(d, key) {
    angka i = 0
    angka n = panjang(d)
    selama i < n {
        jika d[i][0] == key maka
            kembali benar
        akhir
        i += 1
    }
    kembali salah
}

fungsi kamusHapus(d, key) {
    larik hasil = []
    angka i = 0
    angka n = panjang(d)
    selama i < n {
        jika d[i][0] != key maka
            hasil = tambah(hasil, d[i])
        akhir
        i += 1
    }
    kembali hasil
}

fungsi kamusKunci(d) {
    larik hasil = []
    angka i = 0
    angka n = panjang(d)
    selama i < n {
        hasil = tambah(hasil, d[i][0])
        i += 1
    }
    kembali hasil
}

fungsi kamusNilai(d) {
    larik hasil = []
    angka i = 0
    angka n = panjang(d)
    selama i < n {
        hasil = tambah(hasil, d[i][1])
        i += 1
    }
    kembali hasil
}

fungsi kamusJumlah(d) {
    kembali panjang(d)
}

fungsi kamusKosong(d) {
    kembali panjang(d) == 0
}

fungsi kamusGabung(d1, d2) {
    larik hasil = d1
    angka i = 0
    angka n = panjang(d2)
    selama i < n {
        hasil = kamusSet(hasil, d2[i][0], d2[i][1])
        i += 1
    }
    kembali hasil
}

fungsi _potongRentang(s, mulai, sampai) {
    angka n = panjang(s)
    angka a = mulai
    angka b = sampai
    jika a < 0 maka
        a = 0
    akhir
    jika b > n maka
        b = n
    akhir
    jika a >= b maka
        kembali ""
    akhir
    kembali _irisTeks(s, a, b)
}

fungsi potong(s, awal, banyak) {
    angka len = panjang(s)
    angka mulai = awal
    jika mulai < 0 maka
        mulai = len + mulai
    akhir
    jika mulai < 0 maka
        mulai = 0
    akhir
    angka ambil = len - mulai
    jika banyak != kosong maka
        ambil = banyak
    akhir
    jika mulai >= len atau ambil <= 0 maka
        kembali ""
    akhir
    jika mulai + ambil > len maka
        ambil = len - mulai
    akhir
    kembali _potongRentang(s, mulai, mulai + ambil)
}

fungsi pisah(s, pemisah) {
    larik hasil = []
    teks buf = ""
    angka i = 0
    angka n = panjang(s)
    angka plen = panjang(pemisah)
    selama i < n {
        jika plen > 0 dan i + plen <= n dan _potongRentang(s, i, i + plen) == pemisah maka
            hasil = tambah(hasil, buf)
            buf = ""
            i = i + plen
        selain
            buf = tambah(buf, karakter(s, i))
            i += 1
        akhir
    }
    hasil = tambah(hasil, buf)
    kembali hasil
}

fungsi gabung(arr, penghubung) {
    // (larik, teks) = sambung jadi teks; selain itu = bungkus jadi larik (sama dengan loop.c)
    jika tipe(arr) != "larik" atau tipe(penghubung) != "teks" maka
        kembali [arr, penghubung]
    akhir
    teks hasil = ""
    angka i = 0
    angka n = panjang(arr)
    selama i < n {
        hasil = tambah(hasil, arr[i])
        jika i < n - 1 maka
            hasil = tambah(hasil, penghubung)
        akhir
        i += 1
    }
    kembali hasil
}

fungsi adalah_spasi_kosong(c) {
    angka k = kodeKarakter(c)
    kembali k == 32 atau k == 9 atau k == 10 atau k == 13
}

fungsi trim(s) {
    angka n = panjang(s)
    angka awal = 0
    angka sampai = n
    selama awal < sampai dan adalah_spasi_kosong(karakter(s, awal)) {
        awal += 1
    }
    selama sampai > awal dan adalah_spasi_kosong(karakter(s, sampai - 1)) {
        sampai -= 1
    }
    kembali _potongRentang(s, awal, sampai)
}

fungsi trimKiri(s) {
    angka n = panjang(s)
    angka awal = 0
    selama awal < n dan adalah_spasi_kosong(karakter(s, awal)) {
        awal += 1
    }
    kembali _potongRentang(s, awal, n)
}

fungsi trimKanan(s) {
    angka n = panjang(s)
    angka sampai = n
    selama sampai > 0 dan adalah_spasi_kosong(karakter(s, sampai - 1)) {
        sampai -= 1
    }
    kembali _potongRentang(s, 0, sampai)
}

fungsi ganti(s, cari, ganti_dengan) {
    teks hasil = ""
    angka i = 0
    angka n = panjang(s)
    angka clen = panjang(cari)
    selama i < n {
        jika clen > 0 dan i + clen <= n dan _potongRentang(s, i, i + clen) == cari maka
            hasil = tambah(hasil, ganti_dengan)
            i = i + clen
        selain
            hasil = tambah(hasil, karakter(s, i))
            i += 1
        akhir
    }
    kembali hasil
}

fungsi gantiSemua(s, cari, ganti_dengan) {
    // sama kayak ganti() karena udah ganti semua
    kembali ganti(s, cari, ganti_dengan)
}

fungsi hurufBesar(s) {
    teks hasil = ""
    angka i = 0
    angka n = panjang(s)
    selama i < n {
        angka k = kodeKarakter(karakter(s, i))
        jika k >= 97 dan k <= 122 maka
            hasil = tambah(hasil, karakter("ABCDEFGHIJKLMNOPQRSTUVWXYZ", k - 97))
        selain
            hasil = tambah(hasil, karakter(s, i))
        akhir
        i += 1
    }
    kembali hasil
}

fungsi hurufKecil(s) {
    teks hasil = ""
    angka i = 0
    angka n = panjang(s)
    selama i < n {
        angka k = kodeKarakter(karakter(s, i))
        jika k >= 65 dan k <= 90 maka
            hasil = tambah(hasil, karakter("abcdefghijklmnopqrstuvwxyz", k - 65))
        selain
            hasil = tambah(hasil, karakter(s, i))
        akhir
        i += 1
    }
    kembali hasil
}

fungsi hurufKapital(s) {
    teks hasil = ""
    angka i = 0
    angka n = panjang(s)
    bool kapitalBerikutnya = benar
    selama i < n {
        teks c = karakter(s, i)
        jika kapitalBerikutnya maka
            hasil = tambah(hasil, hurufBesar(c))
            kapitalBerikutnya = salah
        selain
            hasil = tambah(hasil, hurufKecil(c))
        akhir
        jika c == " " atau c == "." atau c == "!" atau c == "?" maka
            kapitalBerikutnya = benar
        akhir
        i += 1
    }
    kembali hasil
}

fungsi balik(arr) {
    larik hasil = []
    angka i = panjang(arr) - 1
    selama i >= 0 {
        hasil = tambah(hasil, arr[i])
        i -= 1
    }
    kembali hasil
}

fungsi balikTeks(s) {
    teks hasil = ""
    angka i = panjang(s) - 1
    selama i >= 0 {
        hasil = tambah(hasil, karakter(s, i))
        i -= 1
    }
    kembali hasil
}

fungsi dorong(arr, nilai) {
    kembali tambah(arr, nilai)
}

fungsi hapusAkhir(arr) {
    angka n = panjang(arr)
    jika n == 0 maka
        kembali arr
    akhir
    larik hasil = []
    angka i = 0
    selama i < n - 1 {
        hasil = tambah(hasil, arr[i])
        i += 1
    }
    kembali hasil
}

fungsi hapusIndeks(arr, indeks) {
    angka n = panjang(arr)
    jika indeks < 0 atau indeks >= n maka
        kembali arr
    akhir
    larik hasil = []
    angka i = 0
    selama i < n {
        jika i != indeks maka
            hasil = tambah(hasil, arr[i])
        akhir
        i += 1
    }
    kembali hasil
}

fungsi sisip(arr, indeks, nilai) {
    angka n = panjang(arr)
    jika indeks < 0 maka
        indeks = 0
    akhir
    jika indeks > n maka
        indeks = n
    akhir
    larik hasil = []
    angka i = 0
    selama i < indeks {
        hasil = tambah(hasil, arr[i])
        i += 1
    }
    hasil = tambah(hasil, nilai)
    selama i < n {
        hasil = tambah(hasil, arr[i])
        i += 1
    }
    kembali hasil
}

fungsi maks(arr) {
    angka n = panjang(arr)
    jika n == 0 maka
        kembali 0
    akhir
    angka m = arr[0]
    angka i = 1
    selama i < n {
        jika arr[i] > m maka
            m = arr[i]
        akhir
        i += 1
    }
    kembali m
}

fungsi min(arr) {
    angka n = panjang(arr)
    jika n == 0 maka
        kembali 0
    akhir
    angka m = arr[0]
    angka i = 1
    selama i < n {
        jika arr[i] < m maka
            m = arr[i]
        akhir
        i += 1
    }
    kembali m
}

fungsi jumlah(arr) {
    angka total = 0
    angka i = 0
    angka n = panjang(arr)
    selama i < n {
        total += arr[i]
        i += 1
    }
    kembali total
}

fungsi rerata(arr) {
    angka n = panjang(arr)
    jika n == 0 maka
        kembali 0
    akhir
    kembali jumlah(arr) / n
}

fungsi adalahPrima(n) {
    jika n < 2 maka
        kembali salah
    akhir
    angka i = 2
    selama i * i <= n {
        jika n % i == 0 maka
            kembali salah
        akhir
        i += 1
    }
    kembali benar
}

fungsi peta(arr, f) {
    larik hasil = []
    angka i = 0
    angka n = panjang(arr)
    selama i < n {
        hasil = tambah(hasil, f(arr[i]))
        i += 1
    }
    kembali hasil
}

fungsi saring(arr, f) {
    larik hasil = []
    angka i = 0
    angka n = panjang(arr)
    selama i < n {
        jika f(arr[i]) maka
            hasil = tambah(hasil, arr[i])
        akhir
        i += 1
    }
    kembali hasil
}

fungsi kurangi(arr, f, awal) {
    milik akumulator = awal
    angka i = 0
    angka n = panjang(arr)
    selama i < n {
        akumulator = f(akumulator, arr[i])
        i += 1
    }
    kembali akumulator
}

fungsi cari(arr, nilai) {
    angka i = 0
    angka n = panjang(arr)
    selama i < n {
        jika arr[i] == nilai maka
            kembali i
        akhir
        i += 1
    }
    kembali -1
}

fungsi cariTerakhir(arr, nilai) {
    angka i = panjang(arr) - 1
    selama i >= 0 {
        jika arr[i] == nilai maka
            kembali i
        akhir
        i -= 1
    }
    kembali -1
}

fungsi ada(arr, nilai) {
    kembali cari(arr, nilai) != -1
}

fungsi ambil(arr, indeks) {
    angka n = panjang(arr)
    jika indeks < 0 maka
        indeks = n + indeks
    akhir
    jika indeks < 0 atau indeks >= n maka
        kembali 0
    akhir
    kembali arr[indeks]
}

fungsi isi(arr, indeks, nilai) {
    angka n = panjang(arr)
    jika indeks < 0 maka
        indeks = n + indeks
    akhir
    jika indeks < 0 atau indeks >= n maka
        kembali arr
    akhir
    arr[indeks] = nilai
    kembali arr
}

fungsi potongArray(arr, mulai, banyak) {
    angka n = panjang(arr)
    angka m = mulai
    jika m < 0 maka
        m = n + m
    akhir
    jika m < 0 maka
        m = 0
    akhir
    angka ambil = n - m
    jika banyak != kosong maka
        ambil = banyak
    akhir
    jika m >= n atau ambil <= 0 maka
        kembali []
    akhir
    jika m + ambil > n maka
        ambil = n - m
    akhir
    larik hasil = []
    angka i = m
    selama i < m + ambil {
        hasil = tambah(hasil, arr[i])
        i += 1
    }
    kembali hasil
}

fungsi salin(arr) {
    larik hasil = []
    angka i = 0
    angka n = panjang(arr)
    selama i < n {
        hasil = tambah(hasil, arr[i])
        i += 1
    }
    kembali hasil
}

fungsi rataRata(arr) {
    kembali rerata(arr)
}

fungsi median(arr) {
    angka n = panjang(arr)
    jika n == 0 maka
        kembali 0
    akhir
    larik sorted = salin(arr)
    // bubble sort sederhana
    angka i = 0
    selama i < n - 1 {
        angka j = 0
        selama j < n - i - 1 {
            jika sorted[j] > sorted[j + 1] maka
                angka temp = sorted[j]
                sorted[j] = sorted[j + 1]
                sorted[j + 1] = temp
            akhir
            j += 1
        }
        i += 1
    }
    jika n % 2 == 1 maka
        kembali sorted[(n - 1) / 2]
    selain
        angka tengah1 = sorted[n / 2 - 1]
        angka tengah2 = sorted[n / 2]
        kembali (tengah1 + tengah2) / 2
    akhir
}

fungsi modus(arr) {
    angka n = panjang(arr)
    jika n == 0 maka
        kembali 0
    akhir
    larik frekuensi = []
    larik unik = []
    angka i = 0
    selama i < n {
        angka idx = cari(unik, arr[i])
        jika idx == -1 maka
            unik = tambah(unik, arr[i])
            frekuensi = tambah(frekuensi, 1)
        selain
            frekuensi[idx] = frekuensi[idx] + 1
        akhir
        i += 1
    }
    angka maksFreq = maks(frekuensi)
    angka idxMax = cari(frekuensi, maksFreq)
    kembali unik[idxMax]
}

fungsi urut(arr) {
    // merge sort dari bawah ke atas: stabil, n log n
    larik a = salin(arr)
    angka n = panjang(a)
    larik b = salin(a)
    angka lebar = 1
    selama lebar < n {
        angka kiri = 0
        selama kiri < n {
            angka tengah = min([kiri + lebar, n])
            angka ujung = min([kiri + 2 * lebar, n])
            angka i = kiri
            angka j = tengah
            angka k = kiri
            selama k < ujung {
                angka ambil_kanan = 0
                jika i >= tengah maka
                    ambil_kanan = 1
                selain
                    jika j < ujung maka
                        jika a[i] > a[j] maka ambil_kanan = 1 akhir
                    akhir
                akhir
                jika ambil_kanan == 1 maka
                    b[k] = a[j]
                    j += 1
                selain
                    b[k] = a[i]
                    i += 1
                akhir
                k += 1
            }
            kiri = ujung
        }
        larik t = a
        a = b
        b = t
        lebar = lebar * 2
    }
    kembali a
}

fungsi urutTurun(arr) {
    larik hasil = urut(arr)
    kembali balik(hasil)
}

fungsi unik(arr) {
    larik hasil = []
    angka i = 0
    angka n = panjang(arr)
    selama i < n {
        jika cari(hasil, arr[i]) == -1 maka
            hasil = tambah(hasil, arr[i])
        akhir
        i += 1
    }
    kembali hasil
}

fungsi acakAngka(rendah, tinggi) {
    // Asumsi ada builtin acak() yang ngasih 0-1
    angka range = tinggi - rendah + 1
    angka hasil = rendah + (acak() * range)
    kembali bulatkan(hasil)
}

fungsi faktorial(n) {
    jika n < 0 maka
        kembali 1
    akhir
    angka hasil = 1
    angka i = 2
    selama i <= n {
        hasil = hasil * i
        i += 1
    }
    kembali hasil
}

fungsi fibonacci(n) {
    jika n <= 0 maka
        kembali 0
    akhir
    jika n == 1 maka
        kembali 1
    akhir
    angka a = 0
    angka b = 1
    angka i = 2
    selama i <= n {
        angka c = a + b
        a = b
        b = c
        i += 1
    }
    kembali b
}

fungsi isAngka(n) {
    kembali tipe(n) == "angka"
}

fungsi isTeks(s) {
    kembali tipe(s) == "teks"
}

fungsi isLarik(arr) {
    kembali tipe(arr) == "larik"
}

fungsi isKamus(d) {
    // Kamus diimplementasikan sebagai larik berisi pasangan [key, val]
    jika tipe(d) != "larik" maka
        kembali salah
    akhir
    angka i = 0
    angka n = panjang(d)
    selama i < n {
        jika tipe(d[i]) != "larik" atau panjang(d[i]) != 2 maka
            kembali salah
        akhir
        i += 1
    }
    kembali benar
}

fungsi isBoolean(b) {
    kembali tipe(b) == "boolean"
}

fungsi isNull(n) {
    kembali tipe(n) == "null"
}

fungsi tipeData(x) {
    kembali tipe(x)
}

fungsi keTeks(n) {
    kembali _keTeks(n)
}

fungsi keBoolean(n) {
    jika n == 0 atau n == "" atau n == [] maka
        kembali salah
    akhir
    kembali benar
}

fungsi formatWaktu(t, pola) {
    // t = detik Unix (UTC). Pola: YYYY MM DD HH mm SS; MM sesudah HH juga dibaca sebagai menit.
    angka hari = lantai(t / 86400)
    angka sisa = lantai(t - hari * 86400)
    larik tg = _tanggalDari(hari)
    angka jam = lantai(sisa / 3600)
    teks menit = _padNol(lantai((sisa - jam * 3600) / 60), 2)
    teks hasil = ""
    angka i = 0
    angka n = panjang(pola)
    angka lewat_jam = 0
    selama i < n {
        teks dua = potong(pola, i, 2)
        jika potong(pola, i, 4) == "YYYY" maka
            hasil = hasil + _padNol(tg[0], 4)
            i += 4
        selain
            teks isi_ = ""
            jika dua == "MM" maka
                isi_ = _padNol(tg[1], 2)
                jika lewat_jam == 1 maka isi_ = menit akhir
            akhir
            jika dua == "DD" maka isi_ = _padNol(tg[2], 2) akhir
            jika dua == "HH" maka
                isi_ = _padNol(jam, 2)
                lewat_jam = 1
            akhir
            jika dua == "mm" maka isi_ = menit akhir
            jika dua == "SS" atau dua == "ss" maka isi_ = _padNol(sisa % 60, 2) akhir
            jika isi_ == "" maka
                hasil = hasil + karakter(pola, i)
                i += 1
            selain
                hasil = hasil + isi_
                i += 2
            akhir
        akhir
    }
    kembali hasil
}

fungsi tidur(detik) {
    // Asumsi ada builtin sleep()
    // Ini placeholder
    kembali ""
}

fungsi lempar(pesan) {
    // Lempar error
    // Asumsi ada builtin throw
    // Ini placeholder
    kembali ""
}

fungsi tungguSemua(arr) {
    // hasil semua tugas di arr, urut sesuai arr. Selain tugas dikembalikan apa adanya
    larik h = []
    untuk x dalam arr {
        jika tipe(x) == "tugas" maka h = tambah(h, tunggu(x)) selain h = tambah(h, x) akhir
    }
    kembali h
}

// Tambahan untuk portabilitas library (runtime native)
// Angka di runtime native adalah bilangan bulat; fungsi pecahan (log, sinus, ...) melempar galat.

fungsi tulis(x) {
    cetakTanpaBaris(x)
    kembali 0
}

fungsi barisBaru() {
    cetakTanpaBaris("\n")
    kembali 0
}

fungsi tulisStderr(x) {
    teks s = "" + x + "\n"
    _syscall(1, 2, s, panjang(s))
    kembali 0
}

fungsi tulisError(x) {
    tulisStderr("[error] " + x)
    kembali 0
}

fungsi tambahFileTeks(path, isi) {
    angka fd = _syscall(2, path, 1089, 420)
    jika fd < 0 maka
        kembali salah
    akhir
    _syscall(1, fd, isi, panjang(isi))
    _syscall(3, fd)
    kembali benar
}

// waktu
fungsi waktuSekarang() {
    teks buf = _alokasi(16)
    _syscall(228, 0, buf)
    kembali _baca64(buf, 0)
}

fungsi _padNol(n, lebar) {
    teks s = "" + n
    selama panjang(s) < lebar {
        s = "0" + s
    }
    kembali s
}

// sistem & lingkungan
fungsi _sistemPID() {
    kembali _syscall(39)
}

fungsi _sistemNamaOS() {
    kembali "linux"
}

fungsi _sistemArsitektur() {
    kembali "x86_64"
}

fungsi _sistemJalankan(perintah) {
    kembali eksekusi(perintah)
}

fungsi _sistemArgumen() {
    kembali _argvMentah()
}

fungsi _sistemDirKerja() {
    teks buf = _alokasi(4096)
    angka r = _syscall(79, buf, 4096)
    jika r < 0 maka
        kembali ""
    akhir
    kembali buf
}

fungsi _sistemPindahDir(path) {
    kembali _syscall(80, path) == 0
}

fungsi _sistemJumlahCPU() {
    teks buf = _alokasi(128)
    angka n = _syscall(204, 0, 128, buf)
    jika n <= 0 maka
        kembali 1
    akhir
    angka total = 0
    angka i = 0
    selama i < n / 8 {
        angka w = _baca64(buf, i * 8)
        angka b = 0
        selama b < 62 {
            total += bitAND(w, 1)
            w = bitKanan(w, 1)
            b += 1
        }
        i += 1
    }
    jika total < 1 maka
        kembali 1
    akhir
    kembali total
}

fungsi _envMentah() {
    larik hasil = []
    angka ep = _envp()
    angka i = 0
    selama _baca64(ep, i * 8) != 0 {
        hasil = tambah(hasil, _salinTeks(_baca64(ep, i * 8)))
        i += 1
    }
    kembali hasil
}

fungsi _envBangun(daftar) {
    angka n = panjang(daftar)
    teks blok = _alokasi((n + 1) * 8)
    angka i = 0
    selama i < n {
        _tulis64(blok, i * 8, daftar[i])
        i += 1
    }
    _tulis64(blok, n * 8, 0)
    _setEnvp(blok)
    kembali benar
}

fungsi _sistemEnvSemua() {
    kembali _envMentah()
}

fungsi _sistemEnvGet(nama) {
    larik semua = _envMentah()
    teks awalan = nama + "="
    angka pjg = panjang(awalan)
    angka i = 0
    selama i < panjang(semua) {
        teks entri = semua[i]
        jika potong(entri, 0, pjg) == awalan maka
            kembali potong(entri, pjg, panjang(entri))
        akhir
        i += 1
    }
    kembali ""
}

fungsi _envTanpa(nama) {
    larik semua = _envMentah()
    larik baru = []
    teks awalan = nama + "="
    angka pjg = panjang(awalan)
    angka i = 0
    selama i < panjang(semua) {
        teks entri = semua[i]
        jika potong(entri, 0, pjg) != awalan maka
            baru = tambah(baru, entri)
        akhir
        i += 1
    }
    kembali baru
}

fungsi _sistemEnvSet(nama, nilai) {
    larik baru = _envTanpa(nama)
    baru = tambah(baru, nama + "=" + nilai)
    kembali _envBangun(baru)
}

fungsi _sistemEnvHapus(nama) {
    kembali _envBangun(_envTanpa(nama))
}

// kunci prima (port dari builtin prima() di interpreter; satu argumen)
fungsi _jumlahFaktorPrima(n) {
    jika n < 2 maka
        kembali 0
    akhir
    angka total = 0
    angka p = 2
    selama p * p <= n {
        selama n % p == 0 {
            total += 1
            n = n / p
        }
        p += 1
    }
    jika n > 1 maka
        total += 1
    akhir
    kembali total
}

fungsi _primaBerikutnya(n) {
    n = n + 1
    selama adalahPrima(n) == salah {
        n = n + 1
    }
    kembali n
}

fungsi _lapisanPertama(n) {
    angka jf = _jumlahFaktorPrima(n)
    angka mentah = jf * n
    angka modulus = _primaBerikutnya(n)
    angka hasil = mentah % modulus
    jika hasil == 0 maka
        hasil = jf * modulus
    akhir
    kembali hasil
}

fungsi prima(nilai) {
    angka ni = nilai
    jika ni < 0 maka
        ni = 0 - ni
    akhir
    jika ni < 2 maka
        ni = 2
    akhir
    angka lapisan = _lapisanPertama(ni)
    angka modulus = _primaBerikutnya(ni)
    angka kunci = lapisan % modulus
    jika kunci == 0 maka
        kunci = lapisan + 1
    akhir
    kembali [_tandaObjek(), "kunci_prima", "[KunciPrima | kunci=" + kunci + "]", kunci]
}

// angka pecahan
fungsi lantai(n) {
    kembali _fFloor(n)
}

fungsi langit(n) {
    kembali _fCeil(n)
}

fungsi floor(n) {
    kembali _fFloor(n)
}

fungsi ceil(n) {
    kembali _fCeil(n)
}

fungsi absolut(n) {
    kembali _fAbs(n)
}

fungsi bulatkan(n) {
    jika n >= 0 maka
        kembali _fFloor(n + 0.5)
    akhir
    kembali _fCeil(n - 0.5)
}

fungsi akarKuadrat(n) {
    jika n < 0 maka
        lempar("akarKuadrat() butuh angka tidak negatif")
        kembali 0
    akhir
    kembali _fSqrt(n)
}

fungsi pangkat(a, b) {
    jika b == 0 maka
        kembali 1
    akhir
    jika a == 0 maka
        jika b > 0 maka
            kembali 0
        akhir
        kembali _fInf()
    akhir
    jika a < 0 maka
        jika b != _fFloor(b) maka
            kembali _fNaN()
        akhir
        angka h = _fPow(0 - a, b)
        jika _fFloor(b / 2) * 2 != b maka
            kembali 0 - h
        akhir
        kembali h
    akhir
    kembali _fPow(a, b)
}

fungsi log(x, basis) {
    jika basis == kosong maka
        kembali _fLn(x)
    akhir
    kembali _fLn(x) / _fLn(basis)
}

fungsi sinus(x) {
    kembali _fSin(x)
}

fungsi kosinus(x) {
    kembali _fCos(x)
}

fungsi PI() {
    kembali _fPi()
}

fungsi keAngka(x) {
    kembali _keAngka(x)
}

fungsi keDesimal(x) {
    kembali _keAngka(x)
}

fungsi _buangNolKanan(s) {
    angka n = panjang(s)
    selama n > 0 dan karakter(s, n - 1) == "0" {
        n -= 1
    }
    kembali potong(s, 0, n)
}

fungsi _fmtDouble(x) {
    angka kelas = _dblKelas(x)
    jika kelas == 1 maka
        kembali "nan"
    akhir
    jika kelas == 4 maka
        kembali "-nan"
    akhir
    jika kelas == 2 maka
        kembali "inf"
    akhir
    jika kelas == 3 maka
        kembali "-inf"
    akhir
    teks tanda = ""
    jika x < 0 maka
        tanda = "-"
    akhir
    jika kelas == 5 maka
        angka hi = _dblInt64(x, 0)
        angka lo = _dblInt64(x, 1)
        jika hi == 0 maka
            kembali tanda + keTeks(lo)
        akhir
        teks los = keTeks(lo)
        selama panjang(los) < 9 {
            los = "0" + los
        }
        kembali tanda + keTeks(hi) + los
    akhir
    angka dk = _dblDecompose(x)
    angka sisa = dk % 2048
    angka e10 = sisa - 1024
    angka dig = (dk - sisa) / 2048
    teks ds = keTeks(dig)
    jika e10 < 0 - 4 atau e10 >= 6 maka
        teks mant = potong(ds, 0, 1)
        teks ekor = _buangNolKanan(potong(ds, 1, 5))
        jika panjang(ekor) > 0 maka
            mant = mant + "." + ekor
        akhir
        teks tandaE = "+"
        angka ae = e10
        jika e10 < 0 maka
            tandaE = "-"
            ae = 0 - e10
        akhir
        teks es = keTeks(ae)
        jika panjang(es) < 2 maka
            es = "0" + es
        akhir
        kembali tanda + mant + "e" + tandaE + es
    akhir
    jika e10 >= 0 maka
        teks bulat = potong(ds, 0, e10 + 1)
        teks pecah = _buangNolKanan(potong(ds, e10 + 1, 6))
        jika panjang(pecah) > 0 maka
            kembali tanda + bulat + "." + pecah
        akhir
        kembali tanda + bulat
    akhir
    teks nol = ""
    angka z = 0
    selama z < 0 - e10 - 1 {
        nol = nol + "0"
        z += 1
    }
    kembali tanda + "0." + nol + _buangNolKanan(ds)
}

fungsi waktumilisdetik() {
    teks buf = _alokasi(16)
    _syscall(228, 0, buf)
    kembali _baca64(buf, 0) * 1000 + lantai(_baca64(buf, 8) / 1000000)
}

fungsi _tanggalDari(hari) {
    // hari sejak 1970-01-01 -> [tahun, bulan, tanggal]
    angka z = hari + 719468
    angka era = lantai(z / 146097)
    angka doe = z - era * 146097
    angka yoe = lantai((doe - lantai(doe / 1460) + lantai(doe / 36524) - lantai(doe / 146096)) / 365)
    angka doy = doe - (365 * yoe + lantai(yoe / 4) - lantai(yoe / 100))
    angka mp = lantai((5 * doy + 2) / 153)
    angka tgl = doy - lantai((153 * mp + 2) / 5) + 1
    angka bln = mp + 3
    jika mp >= 10 maka
        bln = mp - 9
    akhir
    angka thn = yoe + era * 400
    jika bln <= 2 maka
        thn = thn + 1
    akhir
    kembali [thn, bln, tgl]
}

fungsi waktuISO() {
    kembali formatWaktu(waktuSekarang(), "YYYY-MM-DDTHH:mm:SSZ")
}

// builtin interpreter lainnya
// Semantiknya mengikuti bawaan_* di loop.c.

fungsi _potongDesimal(x) {
    jika x < 0 maka
        kembali langit(x)
    akhir
    kembali lantai(x)
}

fungsi _samaNilai(a, b) {
    teks ta = tipe(a)
    jika ta != tipe(b) maka
        kembali salah
    akhir
    jika ta == "angka" atau ta == "teks" atau ta == "bool" maka
        kembali a == b
    akhir
    kembali salah
}

fungsi _sistemPathSep() {
    kembali "/"
}

fungsi adaDalam(arr, nilai) {
    jika tipe(arr) != "larik" maka
        lempar("adaDalam() butuh (larik, nilai)")
        kembali salah
    akhir
    angka i = 0
    selama i < panjang(arr) {
        jika _samaNilai(arr[i], nilai) maka
            kembali benar
        akhir
        i += 1
    }
    kembali salah
}

fungsi mulaiDengan(s, awalan) {
    jika tipe(s) != "teks" atau tipe(awalan) != "teks" maka
        lempar("mulaiDengan() butuh (teks, awalan)")
        kembali salah
    akhir
    angka m = panjang(awalan)
    jika m == 0 maka
        kembali benar
    akhir
    jika m > panjang(s) maka
        kembali salah
    akhir
    kembali _irisTeks(s, 0, m) == awalan
}

fungsi akhiriDengan(s, akhiran) {
    jika tipe(s) != "teks" atau tipe(akhiran) != "teks" maka
        lempar("akhiriDengan() butuh (teks, akhiran)")
        kembali salah
    akhir
    angka n = panjang(s)
    angka m = panjang(akhiran)
    jika m == 0 maka
        kembali benar
    akhir
    jika m > n maka
        kembali salah
    akhir
    kembali _irisTeks(s, n - m, n) == akhiran
}

fungsi ambilIndeks(arr, indeks) {
    jika tipe(arr) != "larik" atau tipe(indeks) != "angka" maka
        lempar("ambilIndeks() butuh (larik, indeks)")
        kembali kosong
    akhir
    angka i = _potongDesimal(indeks)
    jika i < 0 maka
        i = panjang(arr) + i
    akhir
    jika i < 0 atau i >= panjang(arr) maka
        kembali kosong
    akhir
    kembali arr[i]
}

fungsi isiIndeks(arr, indeks, nilai) {
    jika tipe(arr) != "larik" atau tipe(indeks) != "angka" maka
        lempar("isiIndeks() butuh (larik, indeks, nilai)")
        kembali kosong
    akhir
    angka i = _potongDesimal(indeks)
    jika i < 0 maka
        i = panjang(arr) + i
    akhir
    jika i >= 0 dan i < panjang(arr) maka
        arr[i] = nilai
    akhir
    kembali arr
}

fungsi appendFile(path, isi) {
    jika tipe(path) != "teks" maka
        lempar("appendFile() butuh (path, isi)")
        kembali salah
    akhir
    teks s = "" + isi
    angka fd = _syscall(2, path, 1089, 438)
    jika fd < 0 maka
        kembali salah
    akhir
    _syscall(1, fd, s, panjang(s))
    _syscall(3, fd)
    kembali benar
}

fungsi gantiTeks(s, lama, baru) {
    jika tipe(s) != "teks" atau tipe(lama) != "teks" atau tipe(baru) != "teks" maka
        lempar("gantiTeks() butuh (teks, cari, ganti)")
        kembali ""
    akhir
    angka m = panjang(lama)
    jika m == 0 maka
        kembali s
    akhir
    angka n = panjang(s)
    teks hasil = ""
    angka i = 0
    angka mulai = 0
    selama i + m <= n {
        jika _irisTeks(s, i, i + m) == lama maka
            jika i > mulai maka
                hasil = hasil + _irisTeks(s, mulai, i)
            akhir
            hasil = hasil + baru
            i += m
            mulai = i
        selain
            i += 1
        akhir
    }
    jika n > mulai maka
        hasil = hasil + _irisTeks(s, mulai, n)
    akhir
    kembali hasil
}

fungsi _tanpaIndeks(arr, buang) {
    larik hasil = []
    angka i = 0
    angka n = panjang(arr)
    selama i < n {
        jika i != buang maka
            hasil = tambah(hasil, arr[i])
        akhir
        i += 1
    }
    kembali hasil
}

fungsi hapusKunci(arr, indeks) {
    jika tipe(arr) != "larik" atau tipe(indeks) != "angka" maka
        lempar("hapusKunci() butuh (larik, indeks)")
        kembali kosong
    akhir
    kembali _tanpaIndeks(arr, _potongDesimal(indeks))
}

fungsi hapusLarik(arr, nilai) {
    jika tipe(arr) != "larik" maka
        lempar("hapusLarik() butuh (larik, nilai)")
        kembali kosong
    akhir
    angka i = 0
    selama i < panjang(arr) {
        jika _samaNilai(arr[i], nilai) maka
            kembali _tanpaIndeks(arr, i)
        akhir
        i += 1
    }
    kembali _tanpaIndeks(arr, 0 - 1)
}

fungsi hapusTerakhir(arr) {
    jika tipe(arr) != "larik" maka
        lempar("hapusTerakhir() butuh larik")
        kembali kosong
    akhir
    kembali _tanpaIndeks(arr, panjang(arr) - 1)
}

fungsi iris(x, dari, sampai) {
    jika tipe(dari) != "angka" atau tipe(sampai) != "angka" maka
        lempar("iris() butuh (larik|teks, awal, akhir)")
        kembali kosong
    akhir
    teks jenis = tipe(x)
    jika jenis != "larik" dan jenis != "teks" maka
        lempar("iris() butuh larik atau teks")
        kembali kosong
    akhir
    angka a = _potongDesimal(dari)
    angka b = _potongDesimal(sampai)
    jika a < 0 maka
        a = 0
    akhir
    jika b >= panjang(x) maka
        b = panjang(x) - 1
    akhir
    jika jenis == "teks" maka
        jika b < a maka
            kembali ""
        akhir
        kembali _irisTeks(x, a, b + 1)
    akhir
    larik hasil = []
    angka i = a
    selama i <= b {
        hasil = tambah(hasil, x[i])
        i += 1
    }
    kembali hasil
}

fungsi jenisNilai(x) {
    kembali tipe(x)
}

fungsi kamusUkuran(d) {
    jika tipe(d) != "larik" maka
        lempar("kamusUkuran(): argumen harus kamus")
        kembali 0
    akhir
    kembali panjang(d)
}

fungsi kunciObjek(arr) {
    jika tipe(arr) != "larik" maka
        lempar("kunciObjek() butuh larik")
        kembali kosong
    akhir
    larik hasil = []
    angka i = 0
    selama i < panjang(arr) {
        hasil = tambah(hasil, i)
        i += 1
    }
    kembali hasil
}

fungsi _ubahHuruf(s, bawah, atas, geser) {
    teks hasil = ""
    angka i = 0
    angka n = panjang(s)
    selama i < n {
        angka k = _baca8(s, i)
        jika k >= bawah dan k <= atas maka
            hasil = hasil + dariKode(k + geser)
        selain
            hasil = hasil + _irisTeks(s, i, i + 1)
        akhir
        i += 1
    }
    kembali hasil
}

fungsi naik(s) {
    jika tipe(s) != "teks" maka
        lempar("hurufBesar() butuh teks")
        kembali ""
    akhir
    kembali _ubahHuruf(s, 97, 122, 0 - 32)
}

fungsi turunkan(s) {
    jika tipe(s) != "teks" maka
        lempar("hurufKecil() butuh teks")
        kembali ""
    akhir
    kembali _ubahHuruf(s, 65, 90, 32)
}

fungsi terakhirIndexDari(s, dicari) {
    jika tipe(s) != "teks" atau tipe(dicari) != "teks" maka
        lempar("terakhirIndexDari() butuh (teks, cari)")
        kembali 0 - 1
    akhir
    angka n = panjang(s)
    angka m = panjang(dicari)
    jika m == 0 maka
        kembali n
    akhir
    angka ketemu = 0 - 1
    angka i = 0
    selama i + m <= n {
        jika _irisTeks(s, i, i + m) == dicari maka
            ketemu = i
            i += m
        selain
            i += 1
        akhir
    }
    kembali ketemu
}

fungsi _spasiC(k) {
    kembali k == 32 atau (k >= 9 dan k <= 13)
}

fungsi trimTeks(s) {
    jika tipe(s) != "teks" maka
        lempar("trimTeks() butuh teks")
        kembali ""
    akhir
    angka a = 0
    angka b = panjang(s)
    selama a < b dan _spasiC(_baca8(s, a)) {
        a += 1
    }
    selama b > a dan _spasiC(_baca8(s, b - 1)) {
        b -= 1
    }
    jika a >= b maka
        kembali ""
    akhir
    kembali _irisTeks(s, a, b)
}

fungsi tulisInline(x) {
    cetakTanpaBaris(x)
    kembali kosong
}

// nilai khusus: kunci_prima, terenkripsi, ganda
// Bentuk: [tanda, jenis, tampilan, data]. tipe() dan cetak() mengenali tandanya.

fungsi _hex2(b) {
    teks digit = "0123456789abcdef"
    kembali karakter(digit, bitKanan(b, 4)) + karakter(digit, bitAND(b, 15))
}

fungsi _limbDari(n) {
    kembali [bitAND(n, 65535), bitAND(bitKanan(n, 16), 65535), bitAND(bitKanan(n, 32), 65535), bitAND(bitKanan(n, 48), 65535)]
}

fungsi _limbGeser8(s, b) {
    kembali [bitAND(bitKiri(s[0], 8), 65535) + b,
             bitAND(bitKiri(s[1], 8), 65535) + bitKanan(s[0], 8),
             bitAND(bitKiri(s[2], 8), 65535) + bitKanan(s[1], 8),
             bitAND(bitKiri(s[3], 8), 65535) + bitKanan(s[2], 8)]
}

// s * 6364136223846793005 + 1442695040888963407 (mod 2^64), limb 16-bit
fungsi _lcg64(s) {
    larik m = [32557, 19605, 62509, 22609]
    larik c = [33103, 63335, 31614, 5125]
    larik r = [0, 0, 0, 0]
    angka bawa = 0
    angka k = 0
    selama k < 4 {
        angka jk = bawa + c[k]
        angka i = 0
        selama i <= k {
            jk += s[i] * m[k - i]
            i += 1
        }
        r[k] = bitAND(jk, 65535)
        bawa = bitKanan(jk, 16)
        k += 1
    }
    kembali r
}

fungsi _u64Teks(s) {
    larik a = [s[0], s[1], s[2], s[3]]
    teks hasil = ""
    selama benar {
        angka sisa = 0
        angka k = 3
        selama k >= 0 {
            angka cur = sisa * 65536 + a[k]
            sisa = cur % 10
            a[k] = (cur - sisa) / 10
            k -= 1
        }
        hasil = karakter("0123456789", sisa) + hasil
        jika a[0] == 0 dan a[1] == 0 dan a[2] == 0 dan a[3] == 0 maka
            hentikan
        akhir
    }
    kembali hasil
}

fungsi acak(data, kunci, pengali) {
    teks isi = "" + data
    angka n = panjang(isi)
    larik byte = []
    angka i = 0
    selama i < n {
        byte = tambah(byte, _baca8(isi, i))
        i += 1
    }
    larik benih = [0, 0, 0, 0]
    larik kb = []
    jika tipe(kunci) == "kosong" maka
        benih = _limbDari(_syscall(201, 0))
    selain
        jika tipe(kunci) == "kunci_prima" maka
            benih = _limbDari(kunci[3])
        selain
            teks ks = "" + kunci
            angka kl = panjang(ks)
            jika kl > 8 maka
                kl = 8
            akhir
            jika kl == 0 maka
                lempar("acak(): kunci tidak boleh teks kosong")
                kembali kosong
            akhir
            i = 0
            selama i < kl {
                angka bk = _baca8(ks, i)
                kb = tambah(kb, bk)
                benih = _limbGeser8(benih, bk)
                i += 1
            }
        akhir
    akhir
    jika panjang(kb) == 0 maka
        i = 3
        selama i >= 0 {
            kb = tambah(kb, bitKanan(benih[i], 8))
            kb = tambah(kb, bitAND(benih[i], 255))
            i -= 1
        }
    akhir
    larik s = benih
    i = n - 1
    selama i > 0 {
        s = _lcg64(s)
        angka j = (bitKanan(s[2], 1) + s[3] * 32768) % (i + 1)
        angka t = byte[i]
        byte[i] = byte[j]
        byte[j] = t
        i -= 1
    }
    i = 0
    selama i < n {
        byte[i] = bitXOR(byte[i], kb[i % panjang(kb)])
        i += 1
    }
    jika tipe(pengali) == "angka" maka
        jika tidak adalahPrima(pengali) maka
            lempar("acak() arg ke-3 harus prima, dapat " + pengali)
            kembali kosong
        akhir
        larik pb = []
        angka sisa = pengali
        selama sisa > 0 {
            pb = tambah(pb, bitAND(sisa, 255))
            sisa = bitKanan(sisa, 8)
        }
        i = 0
        selama i < n {
            byte[i] = bitXOR(byte[i], pb[i % panjang(pb)])
            i += 1
        }
    akhir
    teks hex = ""
    i = 0
    selama i < n {
        hex = hex + _hex2(byte[i])
        i += 1
    }
    kembali [_tandaObjek(), "terenkripsi", "[Terenkripsi | hex=" + hex + " | seed=" + _u64Teks(benih) + "]", hex]
}

// meniru printf("%g") untuk argumen ganda()
fungsi _fmtG(x) {
    angka mutlak = x
    teks tanda = ""
    jika x < 0 maka
        mutlak = 0 - x
        tanda = "-"
    akhir
    jika mutlak != lantai(mutlak) atau mutlak < 1000000 maka
        kembali "" + x
    akhir
    teks d = "" + mutlak
    angka e = panjang(d) - 1
    angka kepala = teksAngka(_irisTeks(d, 0, 6))
    angka berikut = _baca8(d, 6) - 48
    angka lebih = 0
    angka i = 7
    selama i < panjang(d) {
        jika _baca8(d, i) != 48 maka
            lebih = 1
        akhir
        i += 1
    }
    jika berikut > 5 atau (berikut == 5 dan (lebih == 1 atau kepala % 2 == 1)) maka
        kepala += 1
    akhir
    jika kepala == 1000000 maka
        kepala = 100000
        e += 1
    akhir
    teks m = "" + kepala
    angka p = 6
    selama p > 1 dan _baca8(m, p - 1) == 48 {
        p -= 1
    }
    teks mant = _irisTeks(m, 0, 1)
    jika p > 1 maka
        mant = mant + "." + _irisTeks(m, 1, p)
    akhir
    teks es = "" + e
    jika e < 10 maka
        es = "0" + es
    akhir
    kembali tanda + mant + "e+" + es
}

fungsi ganda(x) {
    jika tipe(x) != "angka" maka
        lempar("ganda() butuh 1 argumen angka")
        kembali kosong
    akhir
    angka m = x
    jika m < 0 maka
        m = 0 - m
    akhir
    jika m < 2 maka
        m = 2
    akhir
    larik kunci = prima(lantai(m))
    angka k = kunci[3]
    teks asal = _fmtG(x)
    teks hex = ""
    angka i = 0
    selama i < panjang(asal) {
        angka geser = (7 - i % 8) * 8
        hex = hex + _hex2(bitXOR(_baca8(asal, i), bitAND(bitKanan(k, geser), 255)))
        i += 1
    }
    kembali [_tandaObjek(), "ganda", "[Ganda | asli=" + asal + " | enc=" + hex + "]", x]
}

// regex POSIX ERE (simulasi NFA, hasil paling kiri lalu terpanjang)
// keadaan: [jenis, kelas, a, b]  jenis: 0 karakter, 1 cabang, 3 ^, 4 $, 5 cocok,
// 6 \b, 7 \B, 8 \<, 9 \>.   pohon: 0 kelas, 1 seri, 2 pilihan, 3 *, 4 +, 5 ?, 6 {m,n}, 7 asersi

fungsi _reAlt(p, b) {
    larik kiri = _reSeri(p, b)
    selama b[1] == 0 dan b[0] < panjang(p) dan _baca8(p, b[0]) == 124 {
        b[0] = b[0] + 1
        larik kanan = _reSeri(p, b)
        kiri = [2, kiri, kanan]
    }
    kembali kiri
}

fungsi _reAngka(p, b) {
    angka v = 0 - 1
    selama b[0] < panjang(p) dan _baca8(p, b[0]) >= 48 dan _baca8(p, b[0]) <= 57 {
        jika v < 0 maka
            v = 0
        akhir
        jika v <= 100000 maka
            v = v * 10 + _baca8(p, b[0]) - 48
        akhir
        b[0] = b[0] + 1
    }
    kembali v
}

fungsi _reSeri(p, b) {
    larik daftar = []
    selama b[1] == 0 dan b[0] < panjang(p) {
        angka c = _baca8(p, b[0])
        jika c == 124 atau (c == 41 dan b[2] > 0) maka
            hentikan
        akhir
        larik atom = _reAtom(p, b)
        selama b[1] == 0 dan b[0] < panjang(p) {
            angka q = _baca8(p, b[0])
            jika q == 42 atau q == 43 atau q == 63 maka
                b[0] = b[0] + 1
                angka jq = 3
                jika q == 43 maka
                    jq = 4
                akhir
                jika q == 63 maka
                    jq = 5
                akhir
                atom = [jq, atom]
                lewati
            akhir
            jika q == 123 maka
                b[0] = b[0] + 1
                angka lo = _reAngka(p, b)
                angka hi = lo
                jika _baca8(p, b[0]) == 44 maka
                    b[0] = b[0] + 1
                    hi = _reAngka(p, b)
                    jika lo < 0 maka
                        lo = 0
                    akhir
                akhir
                jika lo < 0 atau _baca8(p, b[0]) != 125 atau (hi >= 0 dan hi < lo) atau lo > 1000 atau hi > 1000 maka
                    b[1] = 1
                    hentikan
                akhir
                b[0] = b[0] + 1
                atom = [6, atom, lo, hi]
                lewati
            akhir
            hentikan
        }
        daftar = tambah(daftar, atom)
    }
    kembali [1, daftar]
}

fungsi _reAtom(p, b) {
    angka c = _baca8(p, b[0])
    b[0] = b[0] + 1
    jika c == 40 maka
        b[2] = b[2] + 1
        larik dalamnya = _reAlt(p, b)
        jika b[0] >= panjang(p) atau _baca8(p, b[0]) != 41 maka
            b[1] = 1
        akhir
        b[0] = b[0] + 1
        b[2] = b[2] - 1
        kembali dalamnya
    akhir
    jika c == 91 maka
        kembali _reKurung(p, b)
    akhir
    jika c == 46 maka
        kembali [0, [1]]
    akhir
    jika c == 94 maka
        kembali [7, 3]
    akhir
    jika c == 36 maka
        kembali [7, 4]
    akhir
    jika c == 42 atau c == 43 atau c == 63 atau c == 123 maka
        b[1] = 1
        kembali [1, []]
    akhir
    jika c == 92 maka
        jika b[0] >= panjang(p) maka
            b[1] = 1
            kembali [1, []]
        akhir
        c = _baca8(p, b[0])
        b[0] = b[0] + 1
        jika c == 119 atau c == 87 maka
            angka neg = 0
            jika c == 87 maka
                neg = 1
            akhir
            kembali [0, [neg, 48, 57, 65, 90, 95, 95, 97, 122]]
        akhir
        jika c == 115 atau c == 83 maka
            angka neg2 = 0
            jika c == 83 maka
                neg2 = 1
            akhir
            kembali [0, [neg2, 9, 13, 32, 32]]
        akhir
        jika c == 98 maka
            kembali [7, 6]
        akhir
        jika c == 66 maka
            kembali [7, 7]
        akhir
        jika c == 60 maka
            kembali [7, 8]
        akhir
        jika c == 62 maka
            kembali [7, 9]
        akhir
    akhir
    kembali [0, [0, c, c]]
}

fungsi _reNamaKelas(nama) {
    jika nama == "digit" maka kembali [48, 57] akhir
    jika nama == "alpha" maka kembali [65, 90, 97, 122] akhir
    jika nama == "alnum" maka kembali [48, 57, 65, 90, 97, 122] akhir
    jika nama == "upper" maka kembali [65, 90] akhir
    jika nama == "lower" maka kembali [97, 122] akhir
    jika nama == "space" maka kembali [9, 13, 32, 32] akhir
    jika nama == "blank" maka kembali [9, 9, 32, 32] akhir
    jika nama == "punct" maka kembali [33, 47, 58, 64, 91, 96, 123, 126] akhir
    jika nama == "xdigit" maka kembali [48, 57, 65, 70, 97, 102] akhir
    jika nama == "cntrl" maka kembali [0, 31, 127, 127] akhir
    jika nama == "print" maka kembali [32, 126] akhir
    jika nama == "graph" maka kembali [33, 126] akhir
    kembali []
}

fungsi _reKurung(p, b) {
    larik d = [0]
    angka n = panjang(p)
    jika b[0] < n dan _baca8(p, b[0]) == 94 maka
        d[0] = 1
        b[0] = b[0] + 1
    akhir
    angka pertama = 1
    selama benar {
        jika b[0] >= n maka
            b[1] = 1
            hentikan
        akhir
        angka c = _baca8(p, b[0])
        jika c == 93 dan pertama == 0 maka
            b[0] = b[0] + 1
            hentikan
        akhir
        pertama = 0
        jika c == 91 dan _baca8(p, b[0] + 1) == 58 maka
            angka j = b[0] + 2
            teks nama = ""
            selama j < n dan _baca8(p, j) != 58 {
                nama = nama + _irisTeks(p, j, j + 1)
                j += 1
            }
            larik r = _reNamaKelas(nama)
            jika panjang(r) == 0 atau _baca8(p, j + 1) != 93 maka
                b[1] = 1
                hentikan
            akhir
            angka k = 0
            selama k < panjang(r) {
                d = tambah(d, r[k])
                k += 1
            }
            b[0] = j + 2
            lewati
        akhir
        b[0] = b[0] + 1
        angka atas = c
        jika b[0] + 1 < n dan _baca8(p, b[0]) == 45 dan _baca8(p, b[0] + 1) != 93 maka
            atas = _baca8(p, b[0] + 1)
            b[0] = b[0] + 2
            jika atas < c maka
                b[1] = 1
                hentikan
            akhir
        akhir
        d = tambah(d, c)
        d = tambah(d, atas)
    }
    kembali [0, d]
}

fungsi _reBaru(box, jenis, kelas, a, b) {
    jika panjang(box[0]) > 4000 maka
        box[1] = 1
        kembali 0
    akhir
    box[0] = tambah(box[0], [jenis, kelas, a, b])
    kembali panjang(box[0]) - 1
}

fungsi _reSusun(box, t, lanjut) {
    jika box[1] == 1 maka
        kembali 0
    akhir
    angka k = t[0]
    jika k == 0 maka
        kembali _reBaru(box, 0, t[1], lanjut, 0)
    akhir
    jika k == 1 maka
        larik d = t[1]
        angka i = panjang(d) - 1
        angka tuju = lanjut
        selama i >= 0 {
            tuju = _reSusun(box, d[i], tuju)
            i -= 1
        }
        kembali tuju
    akhir
    jika k == 2 maka
        angka ka = _reSusun(box, t[1], lanjut)
        angka kb = _reSusun(box, t[2], lanjut)
        kembali _reBaru(box, 1, 0, ka, kb)
    akhir
    jika k == 3 atau k == 4 maka
        angka s = _reBaru(box, 1, 0, 0, lanjut)
        angka isi = _reSusun(box, t[1], s)
        box[0][s][2] = isi
        jika k == 4 maka
            kembali isi
        akhir
        kembali s
    akhir
    jika k == 5 maka
        angka o = _reSusun(box, t[1], lanjut)
        kembali _reBaru(box, 1, 0, o, lanjut)
    akhir
    jika k == 6 maka
        angka ujung = lanjut
        angka r = t[2]
        jika t[3] < 0 maka
            ujung = _reSusun(box, [3, t[1]], lanjut)
        selain
            selama r < t[3] {
                angka x = _reSusun(box, t[1], ujung)
                ujung = _reBaru(box, 1, 0, x, lanjut)
                r += 1
            }
        akhir
        r = 0
        selama r < t[2] {
            ujung = _reSusun(box, t[1], ujung)
            r += 1
        }
        kembali ujung
    akhir
    kembali _reBaru(box, t[1], 0, lanjut, 0)
}

// hasil: [keadaan, mulai] atau [] bila pola tidak valid
fungsi _reKompil(pola) {
    larik b = [0, 0, 0]
    larik pohon = _reAlt(pola, b)
    jika b[1] == 1 atau b[0] < panjang(pola) maka
        kembali []
    akhir
    larik box = [[], 0]
    angka selesai = _reBaru(box, 5, 0, 0, 0)
    angka masuk = _reSusun(box, pohon, selesai)
    jika box[1] == 1 maka
        kembali []
    akhir
    kembali [box[0], masuk]
}

fungsi _reKelas(d, c) {
    angka i = 1
    selama i < panjang(d) {
        jika c >= d[i] dan c <= d[i + 1] maka
            kembali d[0] == 0
        akhir
        i += 2
    }
    kembali d[0] == 1
}

fungsi _reHurufKata(s, i) {
    angka k = _baca8(s, i)
    kembali (k >= 48 dan k <= 57) atau (k >= 65 dan k <= 90) atau k == 95 atau (k >= 97 dan k <= 122)
}

// cocok paling kiri-terpanjang pada s[dari..]; 'dari' dianggap awal teks. hasil [so, eo] / []
fungsi _reCari(st, masuk, s, dari) {
    angka n = panjang(s)
    angka ns = panjang(st)
    larik tanda = []
    larik tumpuk = []
    larik antri = []
    larik aktif = []
    angka i = 0
    selama i < ns {
        tanda = tambah(tanda, 0)
        i += 1
    }
    i = 0
    selama i < ns * 2 + 4 {
        tumpuk = tambah(tumpuk, 0)
        antri = tambah(antri, 0)
        aktif = tambah(aktif, 0)
        i += 1
    }
    angka nAntri = 0
    angka so = 0 - 1
    angka eo = 0 - 1
    angka p = dari
    selama benar {
        jika so < 0 maka
            antri[nAntri] = masuk
            antri[nAntri + 1] = p
            nAntri += 2
        akhir
        angka nAktif = 0
        angka gen = p - dari + 1
        angka kiriKata = 0
        jika p > dari maka
            jika _reHurufKata(s, p - 1) maka
                kiriKata = 1
            akhir
        akhir
        angka kananKata = 0
        jika p < n maka
            jika _reHurufKata(s, p) maka
                kananKata = 1
            akhir
        akhir
        angka q = 0
        selama q < nAntri {
            angka asal = antri[q + 1]
            tumpuk[0] = antri[q]
            angka sp = 1
            selama sp > 0 {
                sp -= 1
                angka id = tumpuk[sp]
                jika tanda[id] == gen maka
                    lewati
                akhir
                tanda[id] = gen
                larik x = st[id]
                angka jn = x[0]
                jika jn == 0 maka
                    aktif[nAktif] = id
                    aktif[nAktif + 1] = asal
                    nAktif += 2
                    lewati
                akhir
                jika jn == 1 maka
                    tumpuk[sp] = x[3]
                    tumpuk[sp + 1] = x[2]
                    sp += 2
                    lewati
                akhir
                jika jn == 5 maka
                    jika so < 0 atau asal < so atau (asal == so dan p > eo) maka
                        so = asal
                        eo = p
                    akhir
                    lewati
                akhir
                angka lolos = 0
                jika jn == 3 dan p == dari maka lolos = 1 akhir
                jika jn == 4 dan p == n maka lolos = 1 akhir
                jika jn == 6 dan kiriKata != kananKata maka lolos = 1 akhir
                jika jn == 7 dan kiriKata == kananKata maka lolos = 1 akhir
                jika jn == 8 dan kiriKata == 0 dan kananKata == 1 maka lolos = 1 akhir
                jika jn == 9 dan kiriKata == 1 dan kananKata == 0 maka lolos = 1 akhir
                jika lolos == 1 maka
                    tumpuk[sp] = x[2]
                    sp += 1
                akhir
            }
            q += 2
        }
        jika p >= n maka
            hentikan
        akhir
        angka c = _baca8(s, p)
        nAntri = 0
        q = 0
        selama q < nAktif {
            angka id2 = aktif[q]
            angka asal2 = aktif[q + 1]
            jika so < 0 atau asal2 <= so maka
                jika _reKelas(st[id2][1], c) maka
                    antri[nAntri] = st[id2][2]
                    antri[nAntri + 1] = asal2
                    nAntri += 2
                akhir
            akhir
            q += 2
        }
        p += 1
        jika nAntri == 0 dan so >= 0 maka
            hentikan
        akhir
    }
    jika so < 0 maka
        kembali []
    akhir
    kembali [so, eo]
}

fungsi regexCocok(s, pola) {
    jika tipe(s) != "teks" atau tipe(pola) != "teks" maka
        lempar("regexCocok() butuh (teks, pola)")
        kembali salah
    akhir
    larik re = _reKompil(pola)
    jika panjang(re) == 0 maka
        lempar("regexCocok() pola tidak valid")
        kembali salah
    akhir
    kembali panjang(_reCari(re[0], re[1], s, 0)) > 0
}

fungsi regexGanti(s, pola, baru) {
    jika tipe(s) != "teks" atau tipe(pola) != "teks" atau tipe(baru) != "teks" maka
        lempar("regexGanti() butuh (teks, pola, ganti)")
        kembali ""
    akhir
    larik re = _reKompil(pola)
    jika panjang(re) == 0 maka
        lempar("regexGanti() pola tidak valid")
        kembali ""
    akhir
    angka n = panjang(s)
    teks hasil = ""
    angka cur = 0
    selama cur < n {
        larik m = _reCari(re[0], re[1], s, cur)
        jika panjang(m) == 0 maka
            hentikan
        akhir
        jika m[0] > cur maka
            hasil = hasil + _irisTeks(s, cur, m[0])
        akhir
        hasil = hasil + baru
        jika m[1] == m[0] maka
            jika m[1] >= n maka
                cur = n
                hentikan
            akhir
            hasil = hasil + _irisTeks(s, m[1], m[1] + 1)
            cur = m[1] + 1
        selain
            cur = m[1]
        akhir
    }
    jika n > cur maka
        hasil = hasil + _irisTeks(s, cur, n)
    akhir
    kembali hasil
}

// kata kunci statement interpreter: tulisFile & bacaFile
fungsi tulisFile(path, isi) {
    tulisFileTeks(path, "" + isi)
    kembali kosong
}

// bacaFile(path) MENJALANKAN berkas .lp lain. Di native dijalankan sebagai program
// terpisah (lewat $LOOPC atau ./loopc), jadi variabel dan fungsi TIDAK dibagi.
fungsi bacaFile(path) {
    angka fd = _syscall(2, path, 0, 0)
    jika fd < 0 maka
        lempar("File tidak ditemukan: " + path)
        kembali kosong
    akhir
    _syscall(3, fd)
    teks loopc = _sistemEnvGet("LOOPC")
    jika panjang(loopc) == 0 maka
        loopc = "loopc"
    akhir
    // dikutip utuh: tanda ' di nama berkas tidak boleh bisa menjalankan perintah lain
    teks k = "d=$(mktemp -d) || exit 1; '" + ganti(loopc, "'", "'\\''") + "' '" + ganti(path, "'", "'\\''") + "' -o $d/a.nasm >$d/log 2>&1; "
    k = k + "nasm -O1 -f elf64 $d/a.nasm -o $d/a.o 2>/dev/null && ld $d/a.o -o $d/a && $d/a || cat $d/log; rm -rf $d"
    eksekusi(k)
    kembali kosong
}

// prima(a, b, ...) seperti bawaan_prima di loop.c (hasil antara harus muat eksak)
fungsi _primaBanyak(daftar) {
    angka sebelumnya = 0
    angka prod = 1
    angka modp = 1
    angka i = 0
    selama i < panjang(daftar) {
        angka ni = daftar[i]
        jika ni < 0 maka
            ni = 0 - ni
        akhir
        ni = lantai(ni)
        jika ni < 2 maka
            ni = 2
        akhir
        angka jf = _jumlahFaktorPrima(ni)
        angka mentah = jf * ni
        angka md = 2
        angka lap = 0
        jika i == 0 maka
            md = _primaBerikutnya(ni)
            lap = mentah % md
            jika lap == 0 maka
                lap = jf * md
            akhir
        selain
            jika sebelumnya > 1 maka
                md = sebelumnya
            akhir
            lap = mentah % md
            jika lap == 0 maka
                lap = jf * _primaBerikutnya(md)
            akhir
        akhir
        sebelumnya = lap
        angka pb = _primaBerikutnya(ni)
        jika prod > 4000000000000000000 / lap atau modp > 4000000000000000000 / pb maka
            lempar("prima(): hasil antara terlalu besar untuk native")
            kembali kosong
        akhir
        prod = prod * lap
        modp = modp * pb
        i += 1
    }
    angka kunci = prod % modp
    jika kunci == 0 maka
        kunci = prod + panjang(daftar)
    akhir
    kembali [_tandaObjek(), "kunci_prima", "[KunciPrima | kunci=" + kunci + "]", kunci]
}

// ---------------------------------------------------------------- tugas dan saluran
// `tugas f(x)` menjalankan f di proses anak, yaitu salinan program yang jalan bersamaan. Jadi tugas tidak
// berbagi variabel: hasil, galat, dan isi saluran berpindah sebagai salinan. Saluran ada di memori bersama
// dengan dua eventfd sebagai penghitung: banyaknya pesan yang siap, dan sisa tempat.
//
// kemasan: [alamat, terisi, kapasitas]. Tiap nilai diawali satu byte jenis:
//   K kosong, B benar, S salah, H hasil tugas, G galat tugas: satu byte saja
//   I bilangan bulat, P pecahan: lalu 8 byte nilainya
//   T teks: lalu 8 byte panjang dan isinya.  L larik, O objek tanpa tanda: lalu 8 byte banyak dan isinya

tak_aman fungsi _salinByte(angka64 tujuan, angka64 asal, angka64 n) {
    asm {
        "mov rdi, #{tujuan}"
        "mov rsi, #{asal}"
        "mov rcx, #{n}"
        "rep movsb"
    }
}

tak_aman fungsi _baca64v(angka64 a) -> angka64 {
    // dibaca ulang dari memori setiap kali, karena proses lain bisa mengubahnya
    angka64 v = 0
    asm {
        "mov rax, #{a}"
        "mov rax, [rax]"
        "mov #{v}, rax"
    }
    kembali v
}

tak_aman fungsi _tulis64v(angka64 a, angka64 v) {
    asm {
        "mov rax, #{a}"
        "mov rcx, #{v}"
        "mov [rax], rcx"
    }
}

fungsi _kemasBaru() {
    mentah {
        penunjuk<angka8> p = alokasi(4096)
        angka a = alamat(p)
        kembali [a, 0, 4096]
    }
}

fungsi _kemasBuang(b) {
    mentah {
        angka64 a = b[0]
        penunjuk<angka8> p = a
        bebas(p)
    }
    b[0] = 0
}

fungsi _kemasMuat(b, n) {
    // pastikan masih ada tempat untuk n byte lagi
    jika b[1] + n <= b[2] maka kembali 0 akhir
    angka cap = b[2] * 2
    selama cap < b[1] + n { cap = cap * 2 }
    mentah {
        angka64 lama = b[0]
        angka64 isi_ = b[1]
        angka64 c = cap
        penunjuk<angka8> baru = alokasi(c)
        _salinByte(alamat(baru), lama, isi_)
        penunjuk<angka8> pl = lama
        bebas(pl)
        angka a = alamat(baru)
        b[0] = a
    }
    b[2] = cap
    kembali 0
}

fungsi _kemasByte(b, jenis) {
    _kemasMuat(b, 1)
    mentah {
        angka64 a = b[0]
        angka64 i = b[1]
        angka64 j = jenis
        penunjuk<angka8> p = a + i
        p[0] = j
    }
    b[1] = b[1] + 1
    kembali 0
}

fungsi _kemasKepala(b, jenis, n) {
    _kemasMuat(b, 9)
    mentah {
        angka64 a = b[0]
        angka64 i = b[1]
        angka64 j = jenis
        angka64 v = n
        penunjuk<angka8> p = a + i
        p[0] = j
        penunjuk<angka64> q = a + i + 1
        q[0] = v
    }
    b[1] = b[1] + 9
    kembali 0
}

fungsi _kemasPecahan(b, x) {
    _kemasMuat(b, 9)
    mentah {
        angka64 a = b[0]
        angka64 i = b[1]
        mengambang64 f = x
        penunjuk<angka8> p = a + i
        p[0] = 80
        penunjuk<mengambang64> q = a + i + 1
        q[0] = f
    }
    b[1] = b[1] + 9
    kembali 0
}

fungsi _kemasTeks(b, s) {
    angka n = panjang(s)
    _kemasKepala(b, 84, n)
    _kemasMuat(b, n)
    mentah {
        angka64 a = b[0]
        angka64 i = b[1]
        angka64 m = n
        _salinByte(a + i, alamat(s), m)
    }
    b[1] = b[1] + n
    kembali 0
}

fungsi _kemasNilai(b, x) {
    teks j = tipe(x)
    jika j == "angka" maka
        jika x == lantai(x) dan x <= 4611686018427387903 dan x >= 0 - 4611686018427387903 maka
            _kemasKepala(b, 73, x)
        selain
            _kemasPecahan(b, x)
        akhir
        kembali 0
    akhir
    jika j == "teks" maka kembali _kemasTeks(b, x) akhir
    jika j == "kosong" maka kembali _kemasByte(b, 75) akhir
    jika j == "bool" maka
        jika x maka kembali _kemasByte(b, 66) akhir
        kembali _kemasByte(b, 83)
    akhir
    jika j == "fungsi" maka lempar("fungsi tidak bisa dikirim ke tugas lain") akhir
    angka n = panjang(x)
    jika j == "larik" maka
        _kemasKepala(b, 76, n)
        angka i = 0
        selama i < n {
            _kemasNilai(b, x[i])
            i += 1
        }
        kembali 0
    akhir
    // objek: [tanda, nama, ...]. Tandanya dibuat lagi saat dibongkar
    _kemasKepala(b, 79, n - 1)
    angka k = 1
    selama k < n {
        _kemasNilai(b, x[k])
        k += 1
    }
    kembali 0
}

fungsi _bongkarKepala(d) {
    // [jenis, n] dari posisi d[1]; posisinya dimajukan
    jika d[1] >= d[2] maka lempar("data dari tugas lain rusak") akhir
    mentah {
        angka64 a = d[0]
        angka64 i = d[1]
        angka64 ujung = d[2]
        penunjuk<angka8> p = a + i
        angka64 j = p[0]
        angka hj = j
        jika j == 75 atau j == 66 atau j == 83 atau j == 72 atau j == 71 maka
            d[1] = d[1] + 1
            kembali [hj, 0]
        akhir
        jika i + 9 > ujung maka lempar("data dari tugas lain rusak") akhir
        d[1] = d[1] + 9
        jika j == 80 maka
            penunjuk<mengambang64> f = a + i + 1
            mengambang64 x = f[0]
            angka hx = x
            kembali [80, hx]
        akhir
        penunjuk<angka64> q = a + i + 1
        angka64 v = q[0]
        jika j != 73 dan (v < 0 atau v > ujung - i) maka lempar("data dari tugas lain rusak") akhir
        angka hv = v
        kembali [hj, hv]
    }
}

fungsi _bongkarTeks(d, n) {
    jika d[1] + n > d[2] maka lempar("data dari tugas lain rusak") akhir
    mentah {
        angka64 a = d[0]
        angka64 i = d[1]
        angka64 m = n
        penunjuk<angka8> p = a + i
        teks h = bungkusTeks(p, m)
        d[1] = d[1] + n
        kembali h
    }
}

fungsi _bongkarNilai(d) {
    larik k = _bongkarKepala(d)
    angka j = k[0]
    angka n = k[1]
    jika j == 75 maka kembali kosong akhir
    jika j == 66 maka kembali benar akhir
    jika j == 83 maka kembali salah akhir
    jika j == 73 atau j == 80 maka kembali n akhir
    jika j == 84 maka kembali _bongkarTeks(d, n) akhir
    jika j == 76 maka
        larik h = []
        ulang n { h = tambah(h, _bongkarNilai(d)) }
        kembali h
    akhir
    jika j == 79 maka
        larik o = [_tandaObjek()]
        ulang n { o = tambah(o, _bongkarNilai(d)) }
        kembali o
    akhir
    lempar("data dari tugas lain rusak")
}

fungsi _tulisSemua(fd, b) {
    // isi kemasan ke fd; salah bila gagal
    mentah {
        angka64 f = fd
        angka64 p = b[0]
        angka64 sisa = b[1]
        selama sisa > 0 {
            angka64 r = syscall(1, f, p, sisa)
            jika r < 0 dan r != 0 - 4 maka kembali salah akhir
            jika r > 0 maka
                p = p + r
                sisa = sisa - r
            akhir
        }
    }
    kembali benar
}

fungsi _bacaSemua(fd) {
    // semua isi fd sampai tertutup, sebagai kemasan
    milik b = _kemasBaru()
    selama benar {
        _kemasMuat(b, 65536)
        angka r = 0
        mentah {
            angka64 f = fd
            angka64 a = b[0]
            angka64 i = b[1]
            angka64 n = syscall(0, f, a + i, 65536)
            angka hn = n
            r = hn
        }
        jika r == 0 maka kembali b akhir
        jika r > 0 maka b[1] = b[1] + r akhir
        jika r < 0 dan r != -4 maka kembali b akhir
    }
}

// ------------------------------------------------ tugas

fungsi _tugasPisah() {
    // [pid, fd baca, fd tulis]. Di proses anak pid-nya 0
    mentah {
        penunjuk<angka32> fds = alokasi(8)
        angka64 r = syscall(293, fds, 524288)
        angka64 a = fds[0]
        angka64 b = fds[1]
        bebas(fds)
        jika r < 0 maka lempar("tugas: tidak bisa membuat pipa") akhir
        angka64 pid = syscall(57)
        jika pid < 0 maka
            syscall(3, a)
            syscall(3, b)
            lempar("tugas: tidak bisa membuat proses baru")
        akhir
        jika pid == 0 maka
            syscall(3, a)
            // ikut berhenti bila program utamanya berhenti
            syscall(157, 1, 9)
            angka hb = b
            kembali [0, 0, hb]
        akhir
        syscall(3, b)
        angka hp = pid
        angka ha = a
        kembali [hp, ha, 0]
    }
}

fungsi _panggilDengan(f, a) {
    angka n = panjang(a)
    jika n == 0 maka kembali f() akhir
    jika n == 1 maka kembali f(a[0]) akhir
    jika n == 2 maka kembali f(a[0], a[1]) akhir
    jika n == 3 maka kembali f(a[0], a[1], a[2]) akhir
    jika n == 4 maka kembali f(a[0], a[1], a[2], a[3]) akhir
    jika n == 5 maka kembali f(a[0], a[1], a[2], a[3], a[4]) akhir
    kembali f(a[0], a[1], a[2], a[3], a[4], a[5])
}

fungsi _tugasAnak(f, args, fd) {
    milik b = _kemasBaru()
    coba {
        milik h = _panggilDengan(f, args)
        _kemasByte(b, 72)
        _kemasNilai(b, h)
    } tangkap {
        b = _kemasBaru()
        _kemasByte(b, 71)
        _kemasNilai(b, "" + e)
    }
    _tulisSemua(fd, b)
    _sistemKeluar(0)
}

fungsi _tugasMulai(f, args) {
    // dipakai compiler untuk `tugas f(a, b)`
    jika tipe(f) != "fungsi" maka lempar("tugas: yang dijalankan harus fungsi") akhir
    jika panjang(args) > 6 maka lempar("tugas: paling banyak 6 argumen") akhir
    larik h = _tugasPisah()
    jika h[0] == 0 maka _tugasAnak(f, args, h[2]) akhir
    // [tanda, nama, tampilan, pid, fd hasil, keadaan (0 jalan, 1 selesai, 2 galat), hasil]
    kembali [_tandaObjek(), "tugas", "[Tugas " + h[0] + "]", h[0], h[1], 0, kosong]
}

fungsi _tugasTutup(pid, fd) {
    // tutup fd hasil dan tunggu prosesnya selesai -> status dari wait4
    mentah {
        angka64 f = fd
        angka64 p = pid
        syscall(3, f)
        penunjuk<angka32> st = alokasi(8)
        angka64 r = syscall(61, p, st, 0, 0)
        selama r == 0 - 4 { r = syscall(61, p, st, 0, 0) }
        angka64 s = st[0]
        bebas(st)
        angka hs = s
        kembali hs
    }
}

fungsi tunggu(t) {
    // hasil tugas; galat di dalam tugas dilempar lagi di sini
    jika tipe(t) != "tugas" maka lempar("tunggu() butuh hasil tugas") akhir
    jika t[5] == 0 maka
        milik b = _bacaSemua(t[4])
        angka st = _tugasTutup(t[3], t[4])
        t[5] = 2
        jika b[1] == 0 maka
            teks sebab = "kode keluar " + bitAND(bitKanan(st, 8), 255)
            jika bitAND(st, 127) != 0 maka sebab = "dihentikan sinyal " + bitAND(st, 127) akhir
            t[6] = "tugas berhenti sebelum selesai (" + sebab + ")"
        selain
            milik d = [b[0], 0, b[1]]
            larik k = _bongkarKepala(d)
            t[6] = _bongkarNilai(d)
            jika k[0] == 72 maka t[5] = 1 akhir
        akhir
        _kemasBuang(b)
    akhir
    jika t[5] == 2 maka lempar(t[6]) akhir
    kembali t[6]
}

// ------------------------------------------------ saluran

tak_aman fungsi _kunciAmbil(angka64 a) {
    selama 1 == 1 {
        angka64 lama = 0
        asm {
            "mov rax, #{a}"
            "mov ecx, 1"
            "xchg dword [rax], ecx"
            "mov #{lama}, rcx"
        }
        jika lama == 0 maka kembali 0 akhir
        syscall(202, a, 0, 1, 0, 0, 0)
    }
}

tak_aman fungsi _kunciLepas(angka64 a) {
    asm {
        "mov rax, #{a}"
        "mov dword [rax], 0"
    }
    syscall(202, a, 1, 1, 0, 0, 0)
}

tak_aman fungsi _efdAmbil(angka64 fd) -> angka64 {
    // 1 bila penghitungnya berhasil dikurangi satu
    penunjuk<angka64> b = alokasi(8)
    angka64 r = syscall(0, fd, b, 8)
    bebas(b)
    jika r == 8 maka kembali 1 akhir
    kembali 0
}

tak_aman fungsi _efdTambah(angka64 fd, angka64 n) {
    penunjuk<angka64> b = alokasi(8)
    b[0] = n
    angka64 r = syscall(1, fd, b, 8)
    selama r == 0 - 4 { r = syscall(1, fd, b, 8) }
    bebas(b)
}

tak_aman fungsi _efdTunggu(penunjuk<angka32> fds, angka64 n, angka64 ms) {
    // tunggu salah satu dari n eventfd bisa dibaca, paling lama ms (-1: selamanya)
    penunjuk<angka32> pf = alokasi(n * 8 + 8)
    angka64 i = 0
    selama i < n {
        pf[i * 2] = fds[i]
        pf[i * 2 + 1] = 1
        i += 1
    }
    syscall(7, pf, n, ms)
    bebas(pf)
}

tak_aman fungsi _cincinTulis(angka64 h, angka64 asal, angka64 n) {
    // cincin hanya punya satu penulis pada satu waktu (pemegang kunci tulis)
    angka64 R = _baca64v(h + 32)
    selama n > 0 {
        angka64 kepala = _baca64v(h + 8)
        angka64 ekor = _baca64v(h + 16)
        angka64 sela = R - (kepala - ekor)
        jika sela == 0 maka
            syscall(202, h + 16, 0, bitAND(ekor, 0xFFFFFFFF), 0, 0, 0)
        selain
            angka64 pos = bitAND(kepala, R - 1)
            angka64 m = n
            jika m > sela maka m = sela akhir
            jika m > R - pos maka m = R - pos akhir
            _salinByte(h + 64 + pos, asal, m)
            _tulis64v(h + 8, kepala + m)
            syscall(202, h + 8, 1, 2147483647, 0, 0, 0)
            asal = asal + m
            n = n - m
        akhir
    }
}

tak_aman fungsi _cincinBaca(angka64 h, angka64 tujuan, angka64 n) {
    // cincin hanya punya satu pembaca pada satu waktu (pemegang kunci baca)
    angka64 R = _baca64v(h + 32)
    selama n > 0 {
        angka64 kepala = _baca64v(h + 8)
        angka64 ekor = _baca64v(h + 16)
        angka64 ada = kepala - ekor
        jika ada == 0 maka
            syscall(202, h + 8, 0, bitAND(kepala, 0xFFFFFFFF), 0, 0, 0)
        selain
            angka64 pos = bitAND(ekor, R - 1)
            angka64 m = n
            jika m > ada maka m = ada akhir
            jika m > R - pos maka m = R - pos akhir
            _salinByte(tujuan, h + 64 + pos, m)
            _tulis64v(h + 16, ekor + m)
            syscall(202, h + 16, 1, 2147483647, 0, 0, 0)
            tujuan = tujuan + m
            n = n - m
        akhir
    }
}

fungsi saluran(kapasitas) {
    // antrean antartugas. Mengirim ke saluran yang penuh dan menerima dari yang kosong sama-sama menunggu
    jika tipe(kapasitas) != "angka" atau kapasitas < 1 atau kapasitas != lantai(kapasitas) atau kapasitas > 1000000000 maka
        lempar("saluran(): kapasitas harus bilangan bulat 1 sampai 1000000000")
    akhir
    // dipakai compiler untuk `untuk x dalam s` dan `pilih saluran`
    jika salah maka
        _saluranUntuk(kosong)
        _adalahSaluran(kosong)
        _pilihSaluran([], 0)
    akhir
    mentah {
        // 64 byte kepala: kunci tulis, kunci baca, kepala, ekor, tertutup, ukuran cincin
        angka64 R = 1048576
        angka64 h = syscall(9, 0, R + 64, 3, 0x21, 0 - 1, 0)
        jika h < 0 dan h > 0 - 4096 maka lempar("saluran(): memori tidak cukup") akhir
        _tulis64v(h + 32, R)
        angka64 k = kapasitas
        angka64 isi_ = syscall(290, 0, 526337)
        angka64 tempat = syscall(290, k, 526337)
        jika isi_ < 0 atau tempat < 0 maka lempar("saluran(): tidak bisa membuat penghitung") akhir
        // alamat dan penghitungnya dicatat di daftar tetap; objeknya hanya memegang nomor urut, jadi
        // objek yang diubah atau dipalsukan paling jauh menunjuk saluran lain yang sah
        angka64 b = _salDaftar()
        angka64 nomor = _baca64v(b)
        jika nomor >= 1048575 maka lempar("saluran(): terlalu banyak saluran") akhir
        _tulis64v(b + 64 + nomor * 32, h)
        _tulis64v(b + 72 + nomor * 32, isi_)
        _tulis64v(b + 80 + nomor * 32, tempat)
        _tulis64v(b, nomor + 1)
        angka hn = nomor
        kembali [_tandaObjek(), "saluran", "[Saluran]", hn, kapasitas]
    }
}

// daftar saluran di alamat tetap 16 TiB: [jumlah, lalu tiap saluran 32 byte: cincin, fd isi, fd tempat].
// MAP_FIXED_NOREPLACE: dipetakan sekali, panggilan berikutnya mendapat EEXIST. Proses anak tugas
// mewarisi salinannya
tak_aman fungsi _salDaftar() -> angka64 {
    angka64 basis = 17592186044416
    angka64 r = syscall(9, basis, 33554496, 3, 1064994, 0 - 1, 0)
    jika r == basis atau r == 0 - 17 maka kembali basis akhir
    jika r > 0 maka syscall(11, r, 33554496) akhir
    lempar("saluran: tidak bisa menyiapkan daftar saluran (butuh Linux 4.17 atau lebih baru)")
    kembali 0
}

fungsi _salAmbil(s, nama) {
    // [cincin, fd isi, fd tempat] untuk saluran s, diambil dari daftar tetap
    jika tipe(s) != "saluran" maka lempar(nama + "() butuh hasil saluran()") akhir
    milik nomor = s[3]
    jika tipe(nomor) != "angka" maka lempar(nama + "(): saluran rusak") akhir
    jika nomor != lantai(nomor) atau nomor < 0 maka lempar(nama + "(): saluran rusak") akhir
    mentah {
        angka64 b = _salDaftar()
        angka64 i = nomor
        jika i >= _baca64v(b) maka lempar(nama + "(): saluran rusak") akhir
        angka64 e = b + 64 + i * 32
        angka64 h = _baca64v(e)
        angka64 fi = _baca64v(e + 8)
        angka64 ft = _baca64v(e + 16)
        angka hh = h
        angka hi = fi
        angka ht = ft
        kembali [hh, hi, ht]
    }
}

fungsi _adalahSaluran(s) {
    kembali tipe(s) == "saluran"
}

fungsi _saluranCek(s, nama) {
    jika tipe(s) != "saluran" maka lempar(nama + "() butuh hasil saluran()") akhir
}

fungsi kirimKe(s, nilai) {
    larik sd = _salAmbil(s, "kirimKe")
    milik b = _kemasBaru()
    _kemasNilai(b, nilai)
    angka jadi = 0
    mentah {
        angka64 h = sd[0]
        angka64 fi = sd[1]
        angka64 ft = sd[2]
        angka64 d = b[0]
        angka64 n = b[1]
        penunjuk<angka32> tunggu_ = alokasi(8)
        tunggu_[0] = ft
        selama _efdAmbil(ft) == 0 { _efdTunggu(tunggu_, 1, 0 - 1) }
        bebas(tunggu_)
        _kunciAmbil(h)
        jika _baca64v(h + 24) != 0 maka
            _kunciLepas(h)
            _efdTambah(ft, 1)
        selain
            penunjuk<angka64> pj = alokasi(8)
            pj[0] = n
            _cincinTulis(h, alamat(pj), 8)
            bebas(pj)
            // penerima boleh mulai membaca sebelum isinya selesai ditulis
            _efdTambah(fi, 1)
            _cincinTulis(h, d, n)
            _kunciLepas(h)
            jadi = 1
        akhir
    }
    _kemasBuang(b)
    jika jadi == 0 maka lempar("kirimKe(): saluran sudah ditutup") akhir
    kembali 0
}

fungsi _saluranSesudahTanda(s) {
    // sesudah satu tanda pesan didapat: [1, nilai], atau [0, kosong] bila tanda itu tanda tutup
    milik b = kosong
    larik sd = _salAmbil(s, "terimaDari")
    mentah {
        angka64 h = sd[0]
        angka64 ft = sd[2]
        _kunciAmbil(h + 4)
        jika _baca64v(h + 8) == _baca64v(h + 16) maka
            _kunciLepas(h + 4)
            kembali [0, kosong]
        akhir
        penunjuk<angka64> pj = alokasi(8)
        _cincinBaca(h, alamat(pj), 8)
        angka64 n = pj[0]
        bebas(pj)
        penunjuk<angka8> isi_ = alokasi(n + 1)
        _cincinBaca(h, alamat(isi_), n)
        _kunciLepas(h + 4)
        _efdTambah(ft, 1)
        angka ha = alamat(isi_)
        angka hn = n
        b = [ha, 0, hn]
    }
    milik nilai = _bongkarNilai(b)
    _kemasBuang(b)
    kembali [1, nilai]
}

fungsi _saluranUntuk(s) {
    // [1, nilai], atau [0, kosong] bila saluran sudah ditutup dan kosong
    larik r = _pilihSaluranDari([s], -1, salah)
    jika r[0] < 0 maka kembali [0, kosong] akhir
    kembali [1, r[1]]
}

fungsi terimaDari(s) {
    // pesan berikutnya; menunggu bila kosong. Galat bila saluran sudah ditutup dan kosong
    _saluranCek(s, "terimaDari")
    larik r = _saluranUntuk(s)
    jika r[0] == 0 maka lempar("terimaDari(): saluran sudah ditutup dan kosong") akhir
    kembali r[1]
}

fungsi tutupSaluran(s) {
    // pesan yang sudah dikirim tetap bisa diterima; sesudah itu penerima berhenti
    larik sd = _salAmbil(s, "tutupSaluran")
    mentah {
        angka64 h = sd[0]
        angka64 fi = sd[1]
        _kunciAmbil(h)
        angka64 sudah = _baca64v(h + 24)
        _tulis64v(h + 24, 1)
        _kunciLepas(h)
        // banyak sekali tanda, supaya semua penerima yang menunggu bangun dan melihat saluran tertutup
        jika sudah == 0 maka _efdTambah(fi, 1099511627776) akhir
    }
    kembali 0
}

fungsi _pilihSaluran(daftar, batas) {
    // dipakai compiler untuk `pilih saluran`: [nomor saluran, nilai], atau [panjang daftar, kosong] bila waktu habis
    kembali _pilihSaluranDari(daftar, batas, benar)
}

fungsi _pilihSaluranDari(daftar, batas, gaya_pilih) {
    angka n = panjang(daftar)
    larik buka = []
    larik fd_isi = []
    untuk s dalam daftar {
        fd_isi = tambah(fd_isi, _salAmbil(s, "pilih saluran")[1])
        buka = tambah(buka, 1)
    }
    angka mulai = waktumilisdetik()
    selama benar {
        angka i = 0
        angka masih = 0
        selama i < n {
            jika buka[i] == 1 maka
                angka dapat = 0
                mentah {
                    angka64 fd = fd_isi[i]
                    angka64 diambil = _efdAmbil(fd)
                    angka hr = diambil
                    dapat = hr
                }
                jika dapat == 1 maka
                    larik pesan = _saluranSesudahTanda(daftar[i])
                    jika pesan[0] == 1 maka kembali [i, pesan[1]] akhir
                    buka[i] = 0
                akhir
            akhir
            masih += buka[i]
            i += 1
        }
        jika masih == 0 dan batas < 0 maka
            jika gaya_pilih maka lempar("pilih saluran: semua saluran sudah ditutup") akhir
            kembali [-1, kosong]
        akhir
        angka sisa = -1
        jika batas >= 0 maka
            sisa = batas - (waktumilisdetik() - mulai)
            jika sisa <= 0 maka kembali [n, kosong] akhir
        akhir
        mentah {
            angka64 m = masih
            angka64 nn = n
            penunjuk<angka32> fds = alokasi(m * 4 + 4)
            angka64 j = 0
            angka64 k = 0
            selama j < nn {
                angka64 terbuka = buka[j]
                jika terbuka == 1 maka
                    angka64 fd = fd_isi[j]
                    fds[k] = fd
                    k += 1
                akhir
                j += 1
            }
            angka64 ms = sisa
            _efdTunggu(fds, m, ms)
            bebas(fds)
        }
    }
}
