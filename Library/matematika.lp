// Library/matematika.lp: angka, statistik, vektor, dan matriks. Pakai dengan: pakai matematika

// angka
fungsi eksponen(x) {
    // e pangkat x
    kembali _fPow(2.718281828459045, x)
}

fungsi tangen(x) {
    kembali sinus(x) / kosinus(x)
}

fungsi jepit(x, bawah, atas) {
    jika x < bawah maka kembali bawah akhir
    jika x > atas maka kembali atas akhir
    kembali x
}

fungsi fpb(a, b) {
    // faktor persekutuan terbesar
    a = absolut(a)
    b = absolut(b)
    selama b != 0 {
        angka t = a % b
        a = b
        b = t
    }
    kembali a
}

fungsi kpk(a, b) {
    // kelipatan persekutuan terkecil
    jika a == 0 atau b == 0 maka kembali 0 akhir
    kembali absolut(a) / fpb(a, b) * absolut(b)
}

fungsi pangkatMod(alas, eks, modulus) {
    // (alas ^ eks) % modulus, eksak untuk modulus sampai 2^31
    angka h = 1 % modulus
    alas = alas % modulus
    selama eks > 0 {
        jika eks % 2 == 1 maka h = h * alas % modulus akhir
        alas = alas * alas % modulus
        eks = (eks - eks % 2) / 2
    }
    kembali h
}

fungsi formatAngka(x, desimal) {
    // formatAngka(3.14159, 2) = "3.14", pembulatannya sama dengan printf("%.2f"), hanya saja tidak pernah "-0.00"
    jika tipe(x) != "angka" atau tipe(desimal) != "angka" maka lempar("formatAngka() butuh (angka, banyak desimal)") akhir
    jika x != x maka kembali "nan" akhir
    desimal = lantai(desimal)
    jika desimal < 0 atau desimal > 18 maka lempar("formatAngka(): banyak desimal harus 0 sampai 18") akhir
    angka skala = 1
    ulang desimal { skala = skala * 10 }
    angka mutlak = absolut(x)
    jika mutlak * skala >= 4000000000000000000 maka kembali "" + x akhir
    angka bulat = _dblSkala(mutlak, desimal)
    teks h = "" + (bulat - bulat % skala) / skala
    jika desimal > 0 maka
        teks p = "" + bulat % skala
        selama panjang(p) < desimal { p = "0" + p }
        h = h + "." + p
    akhir
    jika x < 0 dan bulat != 0 maka h = "-" + h akhir
    kembali h
}

fungsi angkaTepat(x) {
    // teks terpendek (15 sampai 17 digit) yang kalau dibaca lagi menghasilkan angka yang sama.
    // cetak biasa hanya menulis 6 digit untuk pecahan.
    jika x == lantai(x) dan absolut(x) < 4000000000000000000 maka kembali "" + lantai(x) akhir
    jika x != x maka kembali "nan" akhir
    jika x == _fInf() maka kembali "inf" akhir
    jika x == 0 - _fInf() maka kembali "-inf" akhir
    teks tanda = ""
    jika x < 0 maka
        tanda = "-"
        x = 0 - x
    akhir
    angka e = lantai(_fLn(x) / 2.302585092994046)
    teks calon = ""
    angka digit = 15
    selama digit <= 17 {
        calon = _angkaDigit(x, e, digit)
        jika teksAngka(calon) == x maka kembali tanda + calon akhir
        digit += 1
    }
    kembali tanda + calon
}

fungsi _angkaDigit(x, e, digit) {
    angka m = _dblSkala(x, digit - 1 - e)
    teks d = "" + m
    // taksiran e bisa meleset satu di sekitar pangkat 10
    e = e + panjang(d) - digit
    angka akhir_ = panjang(d)
    selama akhir_ > 1 dan karakter(d, akhir_ - 1) == "0" { akhir_ -= 1 }
    d = potong(d, 0, akhir_)
    angka n = panjang(d)
    jika e < 0 - 5 atau e > 16 maka
        teks h = karakter(d, 0)
        jika n > 1 maka h = h + "." + potong(d, 1, n - 1) akhir
        kembali h + "e" + e
    akhir
    jika e < 0 maka
        teks nol = ""
        ulang 0 - e - 1 { nol = nol + "0" }
        kembali "0." + nol + d
    akhir
    jika n <= e + 1 maka
        selama n <= e {
            d = d + "0"
            n += 1
        }
        kembali d
    akhir
    kembali potong(d, 0, e + 1) + "." + potong(d, e + 1, n - e - 1)
}

// statistik
fungsi varians(arr) {
    // varians populasi (dibagi n)
    angka n = panjang(arr)
    jika n == 0 maka kembali 0 akhir
    angka r = jumlah(arr) / n
    angka s = 0.0
    untuk x dalam arr { s += (x - r) * (x - r) }
    kembali s / n
}

fungsi simpanganBaku(arr) {
    kembali akarKuadrat(varians(arr))
}

fungsi persentil(arr, p) {
    // p dari 0 sampai 100, dengan interpolasi linear
    larik a = urut(arr)
    angka n = panjang(a)
    jika n == 0 maka lempar("persentil(): larik kosong") akhir
    angka pos = p / 100 * (n - 1)
    angka i = lantai(pos)
    jika i >= n - 1 maka kembali a[n - 1] akhir
    kembali a[i] + (a[i + 1] - a[i]) * (pos - i)
}

fungsi korelasi(x, y) {
    // koefisien Pearson, dari -1 sampai 1
    _samaPanjang(x, y, "korelasi()")
    angka rx = rerata(x)
    angka ry = rerata(y)
    angka a = 0.0
    angka b = 0.0
    angka c = 0.0
    angka i = 0
    selama i < panjang(x) {
        angka dx = x[i] - rx
        angka dy = y[i] - ry
        a += dx * dy
        b += dx * dx
        c += dy * dy
        i += 1
    }
    jika b == 0 atau c == 0 maka kembali 0 akhir
    kembali a / akarKuadrat(b * c)
}

fungsi _samaPanjang(a, b, nama) {
    jika panjang(a) != panjang(b) maka
        lempar(nama + ": panjang tidak sama (" + panjang(a) + " dan " + panjang(b) + ")")
    akhir
}

// vektor (larik angka)
fungsi vektorTambah(a, b) {
    _samaPanjang(a, b, "vektorTambah()")
    larik h = []
    angka i = 0
    selama i < panjang(a) {
        h = tambah(h, a[i] + b[i])
        i += 1
    }
    kembali h
}

fungsi vektorKurang(a, b) {
    _samaPanjang(a, b, "vektorKurang()")
    larik h = []
    angka i = 0
    selama i < panjang(a) {
        h = tambah(h, a[i] - b[i])
        i += 1
    }
    kembali h
}

fungsi vektorSkala(a, s) {
    larik h = []
    untuk x dalam a { h = tambah(h, x * s) }
    kembali h
}

fungsi vektorTitik(a, b) {
    _samaPanjang(a, b, "vektorTitik()")
    angka s = 0.0
    angka i = 0
    selama i < panjang(a) {
        s += a[i] * b[i]
        i += 1
    }
    kembali s
}

fungsi vektorPanjang(a) {
    kembali akarKuadrat(vektorTitik(a, a))
}

// matriks (larik berisi baris)
fungsi matriksBuat(baris, kolom, isi) {
    larik m = []
    ulang baris {
        larik b = []
        ulang kolom { b = tambah(b, isi) }
        m = tambah(m, b)
    }
    kembali m
}

fungsi matriksIdentitas(n) {
    larik m = matriksBuat(n, n, 0)
    angka i = 0
    selama i < n {
        m[i][i] = 1
        i += 1
    }
    kembali m
}

fungsi matriksTambah(a, b) {
    _samaPanjang(a, b, "matriksTambah()")
    larik h = []
    angka i = 0
    selama i < panjang(a) {
        h = tambah(h, vektorTambah(a[i], b[i]))
        i += 1
    }
    kembali h
}

fungsi matriksSkala(a, s) {
    larik h = []
    untuk b dalam a { h = tambah(h, vektorSkala(b, s)) }
    kembali h
}

fungsi matriksTranspos(a) {
    larik h = []
    jika panjang(a) == 0 maka kembali h akhir
    angka j = 0
    selama j < panjang(a[0]) {
        larik b = []
        untuk baris dalam a { b = tambah(b, baris[j]) }
        h = tambah(h, b)
        j += 1
    }
    kembali h
}

fungsi matriksKali(a, b) {
    jika panjang(a) == 0 atau panjang(b) == 0 maka kembali [] akhir
    _samaPanjang(a[0], b, "matriksKali(): kolom kiri dan baris kanan")
    // hitungan langsung di memori mentah, kecuali hasilnya bisa melewati 2^53: di atas itu bilangan
    // bulat Loop masih eksak, sedangkan pecahan 64 bit tidak
    angka besar = _matriksTerbesar(a, panjang(a[0])) * _matriksTerbesar(b, panjang(b[0])) * panjang(b)
    jika besar < 9007199254740992 maka kembali _matriksKaliCepat(a, b) akhir
    // baris a dikalikan kolom b yang sudah ditranspos supaya memori dibaca berurutan
    larik bt = matriksTranspos(b)
    larik h = []
    untuk baris dalam a {
        larik keluar_ = []
        untuk kolom dalam bt { keluar_ = tambah(keluar_, vektorTitik(baris, kolom)) }
        h = tambah(h, keluar_)
    }
    kembali h
}

fungsi _matriksTerbesar(m, kolom) {
    // nilai mutlak terbesar; sekalian memastikan semua baris sama panjang dan isinya angka
    angka h = 0
    untuk baris dalam m {
        jika panjang(baris) != kolom maka lempar("matriksKali(): panjang barisnya tidak sama") akhir
        untuk x dalam baris {
            jika tipe(x) != "angka" maka lempar("matriksKali(): isi matriks harus angka") akhir
            jika x > h maka h = x akhir
            jika 0 - x > h maka h = 0 - x akhir
        }
    }
    kembali h
}

fungsi _matriksKaliCepat(a, b) {
    larik h = []
    mentah {
        angka64 n = panjang(a)
        angka64 m = panjang(b)
        angka64 l = panjang(b[0])
        penunjuk<mengambang64> p = alokasi(m * 8 + 8)
        penunjuk<mengambang64> q = alokasi(m * l * 8 + 8)
        penunjuk<mengambang64> r = alokasi(l * 8 + 8)
        angka64 i = 0
        untuk baris dalam b {
            untuk x dalam baris {
                q[i] = x
                i += 1
            }
        }
        untuk baris2 dalam a {
            i = 0
            untuk y dalam baris2 {
                p[i] = y
                i += 1
            }
            angka64 j = 0
            selama j < l {
                r[j] = 0.0
                j += 1
            }
            i = 0
            penunjuk<mengambang64> g = q
            selama i < m {
                mengambang64 v = p[i]
                j = 0
                selama j < l {
                    r[j] = r[j] + v * g[j]
                    j += 1
                }
                g = g + l
                i += 1
            }
            h = tambah(h, bungkusLarik(r, l))
        }
        bebas(p)
        bebas(q)
        bebas(r)
    }
    kembali h
}

fungsi matriksKaliVektor(a, v) {
    larik h = []
    untuk baris dalam a { h = tambah(h, vektorTitik(baris, v)) }
    kembali h
}

fungsi _matriksSalin(a) {
    larik h = []
    untuk b dalam a { h = tambah(h, salin(b)) }
    kembali h
}

fungsi _matriksEliminasi(a, b) {
    // Gauss-Jordan dengan pivot terbesar; a dan b diubah di tempat. Hasil: determinan a
    angka n = panjang(a)
    angka det = 1.0
    angka k = 0
    selama k < n {
        angka pivot = k
        angka i = k + 1
        selama i < n {
            jika absolut(a[i][k]) > absolut(a[pivot][k]) maka pivot = i akhir
            i += 1
        }
        jika absolut(a[pivot][k]) < 0.000000000001 maka kembali 0 akhir
        jika pivot != k maka
            larik t = a[k]
            a[k] = a[pivot]
            a[pivot] = t
            larik u = b[k]
            b[k] = b[pivot]
            b[pivot] = u
            det = 0 - det
        akhir
        angka p = a[k][k]
        det = det * p
        a[k] = vektorSkala(a[k], 1 / p)
        b[k] = vektorSkala(b[k], 1 / p)
        i = 0
        selama i < n {
            jika i != k dan a[i][k] != 0 maka
                angka f = a[i][k]
                a[i] = vektorKurang(a[i], vektorSkala(a[k], f))
                b[i] = vektorKurang(b[i], vektorSkala(b[k], f))
            akhir
            i += 1
        }
        k += 1
    }
    kembali det
}

fungsi _matriksPersegi(a, nama) {
    untuk b dalam a {
        jika panjang(b) != panjang(a) maka lempar(nama + " butuh matriks persegi") akhir
    }
}

fungsi matriksDeterminan(a) {
    _matriksPersegi(a, "matriksDeterminan()")
    kembali _matriksEliminasi(_matriksSalin(a), matriksIdentitas(panjang(a)))
}

fungsi matriksInvers(a) {
    _matriksPersegi(a, "matriksInvers()")
    larik b = matriksIdentitas(panjang(a))
    jika _matriksEliminasi(_matriksSalin(a), b) == 0 maka
        lempar("matriksInvers(): matriks singular, tidak punya invers")
    akhir
    kembali b
}

fungsi matriksSelesaikan(a, v) {
    // cari x sehingga a * x = v
    _matriksPersegi(a, "matriksSelesaikan()")
    _samaPanjang(a, v, "matriksSelesaikan()")
    larik b = []
    untuk x dalam v { b = tambah(b, [x]) }
    jika _matriksEliminasi(_matriksSalin(a), b) == 0 maka
        lempar("matriksSelesaikan(): matriks singular, jawabannya tidak tunggal")
    akhir
    larik h = []
    untuk baris dalam b { h = tambah(h, baris[0]) }
    kembali h
}
