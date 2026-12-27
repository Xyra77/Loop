// Library/ml.lp: pembelajaran mesin kecil-kecilan. Pakai dengan: pakai ml
//
// Data x selalu larik contoh, tiap contoh larik fitur: [[1, 2], [3, 4]].
// Bobot awal dan pengocokan memakai pakai acak, jadi hasilnya bisa diulang dengan acakBenih().
pakai matematika
pakai acak

// persiapan data
fungsi mlSkalaPas(x) {
    // rata-rata dan simpangan baku tiap kolom; dipakai mlSkala()
    larik rata = []
    larik simpang = []
    untuk kolom dalam matriksTranspos(x) {
        angka s = simpanganBaku(kolom)
        jika s == 0 maka s = 1 akhir
        rata = tambah(rata, rerata(kolom))
        simpang = tambah(simpang, s)
    }
    kembali [rata, simpang]
}

fungsi mlSkala(skala, x) {
    // tiap kolom jadi berpusat di 0 dengan simpangan 1
    larik h = []
    untuk contoh dalam x {
        larik b = []
        angka j = 0
        selama j < panjang(contoh) {
            b = tambah(b, (contoh[j] - skala[0][j]) / skala[1][j])
            j += 1
        }
        h = tambah(h, b)
    }
    kembali h
}

fungsi mlBagiData(x, y, porsi) {
    // acak lalu bagi: [x_latih, y_latih, x_uji, y_uji]; porsi = bagian latih, mis. 0.8
    _samaPanjang(x, y, "mlBagiData()")
    larik urutan = []
    angka i = 0
    selama i < panjang(x) {
        urutan = tambah(urutan, i)
        i += 1
    }
    urutan = acakKocok(urutan)
    angka batas = bulatkan(panjang(x) * porsi)
    larik xl = []
    larik yl = []
    larik xu = []
    larik yu = []
    i = 0
    selama i < panjang(x) {
        angka k = urutan[i]
        jika i < batas maka
            xl = tambah(xl, x[k])
            yl = tambah(yl, y[k])
        selain
            xu = tambah(xu, x[k])
            yu = tambah(yu, y[k])
        akhir
        i += 1
    }
    kembali [xl, yl, xu, yu]
}

// ukuran hasil
fungsi mlGalatKuadrat(asli, tebakan) {
    // rata-rata kuadrat selisih (MSE)
    _samaPanjang(asli, tebakan, "mlGalatKuadrat()")
    angka s = 0.0
    angka i = 0
    selama i < panjang(asli) {
        angka d = asli[i] - tebakan[i]
        s += d * d
        i += 1
    }
    kembali s / panjang(asli)
}

fungsi mlAkurasi(asli, tebakan) {
    // bagian yang tepat, 0 sampai 1
    _samaPanjang(asli, tebakan, "mlAkurasi()")
    angka tepat = 0
    angka i = 0
    selama i < panjang(asli) {
        jika asli[i] == tebakan[i] maka tepat += 1 akhir
        i += 1
    }
    kembali tepat / panjang(asli)
}

// regresi linear
fungsi mlRegresi(x, y) {
    // kuadrat terkecil lewat persamaan normal. Hasil: [bias, bobot1, bobot2, ...]
    _samaPanjang(x, y, "mlRegresi()")
    larik a = []
    untuk contoh dalam x {
        larik b = [1]
        untuk v dalam contoh { b = tambah(b, v) }
        a = tambah(a, b)
    }
    larik at = matriksTranspos(a)
    kembali matriksSelesaikan(matriksKali(at, a), matriksKaliVektor(at, y))
}

fungsi mlRegresiTebak(model, contoh) {
    angka s = model[0]
    angka j = 0
    selama j < panjang(contoh) {
        s += model[j + 1] * contoh[j]
        j += 1
    }
    kembali s
}

// k tetangga terdekat
fungsi _mlJarak2(a, b) {
    angka s = 0.0
    angka j = 0
    selama j < panjang(a) {
        angka d = a[j] - b[j]
        s += d * d
        j += 1
    }
    kembali s
}

fungsi mlTetangga(x, y, contoh, k) {
    // label terbanyak dari k contoh terdekat; seri dimenangkan yang paling dekat
    larik dekat = []
    angka i = 0
    selama i < panjang(x) {
        // simpan k terbaik dalam keadaan terurut
        angka d = _mlJarak2(x[i], contoh)
        angka p = panjang(dekat)
        jika p < k maka
            dekat = tambah(dekat, [d, y[i]])
        selain
            p = k - 1
            jika d >= dekat[p][0] maka p = 0 - 1 akhir
        akhir
        jika p >= 0 maka
            selama p > 0 dan dekat[jepit(p - 1, 0, k)][0] > d {
                dekat[p] = dekat[p - 1]
                p -= 1
            }
            dekat[p] = [d, y[i]]
        akhir
        i += 1
    }
    milik juara = kosong
    angka terbanyak = 0
    untuk a dalam dekat {
        angka n = 0
        untuk b dalam dekat { jika b[1] == a[1] maka n += 1 akhir }
        jika n > terbanyak maka
            terbanyak = n
            juara = a[1]
        akhir
    }
    kembali juara
}

// k-means
fungsi mlTerdekat(pusat, contoh) {
    angka juara = 0
    angka jarak = _mlJarak2(pusat[0], contoh)
    angka i = 1
    selama i < panjang(pusat) {
        angka d = _mlJarak2(pusat[i], contoh)
        jika d < jarak maka
            jarak = d
            juara = i
        akhir
        i += 1
    }
    kembali juara
}

fungsi mlKelompok(x, k, maks) {
    // k-means dengan pusat awal k-means++. Hasil: [pusat, nomor kelompok tiap contoh]
    jika maks == kosong maka maks = 100 akhir
    jika k > panjang(x) maka lempar("mlKelompok(): k lebih besar dari jumlah contoh") akhir
    larik pusat = [salin(acakPilih(x))]
    selama panjang(pusat) < k {
        larik bobot = []
        angka total = 0.0
        untuk contoh dalam x {
            angka d = _mlJarak2(pusat[mlTerdekat(pusat, contoh)], contoh)
            bobot = tambah(bobot, d)
            total += d
        }
        angka r = acakPecahan() * total
        angka i = 0
        selama i < panjang(x) - 1 dan r >= bobot[i] {
            r = r - bobot[i]
            i += 1
        }
        pusat = tambah(pusat, salin(x[i]))
    }
    larik label = []
    angka putaran = 0
    selama putaran < maks {
        larik baru = []
        larik total2 = matriksBuat(k, panjang(x[0]), 0)
        larik banyak = matriksBuat(1, k, 0)[0]
        untuk contoh2 dalam x {
            angka c = mlTerdekat(pusat, contoh2)
            baru = tambah(baru, c)
            total2[c] = vektorTambah(total2[c], contoh2)
            banyak[c] = banyak[c] + 1
        }
        angka m = 0
        selama m < k {
            jika banyak[m] > 0 maka pusat[m] = vektorSkala(total2[m], 1 / banyak[m]) akhir
            m += 1
        }
        jika baru == label maka hentikan akhir
        label = baru
        putaran += 1
    }
    kembali [pusat, label]
}

// jaringan saraf
// Lapisan penuh dengan aktivasi tanh di dalam dan sigmoid di ujung.
// Jaringan = larik lapisan; tiap lapisan = [bobot (keluar x masuk), bias]
fungsi mlJaringan(ukuran) {
    // mlJaringan([2, 8, 1]): 2 masukan, 8 neuron dalam, 1 keluaran
    larik lapisan = []
    angka l = 1
    selama l < panjang(ukuran) {
        // bobot awal Xavier
        angka batas = akarKuadrat(6 / (ukuran[l - 1] + ukuran[l]))
        larik w = []
        larik b = []
        ulang ukuran[l] {
            larik baris = []
            ulang ukuran[l - 1] { baris = tambah(baris, acakRentang(0 - batas, batas)) }
            w = tambah(w, baris)
            b = tambah(b, 0)
        }
        lapisan = tambah(lapisan, [w, b])
        l += 1
    }
    kembali lapisan
}

fungsi _mlMaju(jaringan, contoh) {
    // keluaran semua lapisan, dimulai dari contohnya sendiri
    larik hasil = [contoh]
    larik masuk = contoh
    angka l = 0
    angka akhir_ = panjang(jaringan) - 1
    selama l <= akhir_ {
        larik w = jaringan[l][0]
        larik b = jaringan[l][1]
        larik keluar_ = []
        angka i = 0
        selama i < panjang(w) {
            angka e = eksponen(jepit(0 - (vektorTitik(w[i], masuk) + b[i]), 0 - 300, 300))
            jika l == akhir_ maka
                keluar_ = tambah(keluar_, 1 / (1 + e))
            selain
                keluar_ = tambah(keluar_, (1 - e * e) / (1 + e * e))
            akhir
            i += 1
        }
        hasil = tambah(hasil, keluar_)
        masuk = keluar_
        l += 1
    }
    kembali hasil
}

fungsi mlJaringanTebak(jaringan, contoh) {
    // larik keluaran, masing-masing 0 sampai 1
    kembali _mlMaju(jaringan, contoh)[panjang(jaringan)]
}

fungsi _mlLangkah(jaringan, contoh, target, laju) {
    larik keluaran = _mlMaju(jaringan, contoh)
    angka l = panjang(jaringan) - 1
    // sigmoid dengan galat entropi silang: turunannya tinggal selisih
    larik delta = vektorKurang(keluaran[l + 1], target)
    angka galat = vektorTitik(delta, delta)
    selama l >= 0 {
        larik w = jaringan[l][0]
        larik b = jaringan[l][1]
        larik masuk = keluaran[l]
        angka nm = panjang(masuk)
        larik balik_ = []
        angka j = 0
        selama j < nm {
            angka s = 0.0
            angka i = 0
            selama i < panjang(w) {
                s += w[i][j] * delta[i]
                i += 1
            }
            balik_ = tambah(balik_, s * (1 - masuk[j] * masuk[j]))
            j += 1
        }
        angka i2 = 0
        selama i2 < panjang(w) {
            larik baris = w[i2]
            angka g = laju * delta[i2]
            j = 0
            selama j < nm {
                baris[j] = baris[j] - g * masuk[j]
                j += 1
            }
            b[i2] = b[i2] - g
            i2 += 1
        }
        delta = balik_
        l -= 1
    }
    kembali galat
}

fungsi mlJaringanLatih(jaringan, x, y, putaran, laju) {
    // y: larik target per contoh, mis. [[0], [1]]. Bobot diubah di tempat.
    // laju 0.1 titik awal yang aman; kalau galat macet, kecilkan laju atau buat jaringan baru
    // Hasil: rata-rata galat kuadrat di putaran terakhir
    _samaPanjang(x, y, "mlJaringanLatih()")
    larik urutan = []
    angka i = 0
    selama i < panjang(x) {
        urutan = tambah(urutan, i)
        i += 1
    }
    angka galat = 0
    ulang putaran {
        galat = 0.0
        untuk k dalam acakKocok(urutan) { galat += _mlLangkah(jaringan, x[k], y[k], laju) }
        galat = galat / panjang(x)
    }
    kembali galat
}
