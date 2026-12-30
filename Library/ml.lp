// Library/ml.lp: pembelajaran mesin di atas tensor: regresi, k-means, MLP, CNN. Pakai dengan: pakai ml
//
// Data x selalu larik contoh, tiap contoh larik fitur: [[1, 2], [3, 4]].
// Bobot awal dan pengocokan memakai pakai acak, jadi hasilnya bisa diulang dengan acakBenih().
pakai matematika
pakai acak
pakai tensor
pakai json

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

// model deep learning (di atas pakai tensor)
//
// Model disusun dari daftar lapisan, dilatih dengan batch dan Adam, lalu bisa disimpan dan dimuat.
//   milik model = mlModel([["linear", 784, 128], ["relu"], ["dropout", 0.2], ["linear", 128, 10]])
//   larik riwayat = mlModelLatih(model, x, y, [["putaran", 5], ["batch", 32]])
//   cetak mlModelKelas(model, contoh)
// CNN untuk gambar [kanal, tinggi, lebar]:
//   mlModel([["konv", 1, 8, 3, 1, 1], ["relu"], ["maxpool", 2], ["datar"], ["linear", 8 * 14 * 14, 10]])
//
// Lapisan: ["linear", masuk, keluar], ["konv", kanal masuk, kanal keluar, kernel, langkah, pad],
// ["maxpool", k], ["rataglobal"], ["datar"], ["layernorm", n], ["dropout", p],
// ["relu"], ["tanh"], ["sigmoid"], ["gelu"].

fungsi _mlAmbilOpsi(opsi, nama, bawaan) {
    jika opsi == kosong maka kembali bawaan akhir
    jika tidak kamusAda(opsi, nama) maka kembali bawaan akhir
    kembali kamusAmbil(opsi, nama)
}

fungsi mlModel(lapisan) {
    // model baru dengan bobot awal acak (ikut acakBenih() supaya bisa diulang)
    jika tipe(lapisan) != "larik" atau panjang(lapisan) == 0 maka lempar("mlModel(): butuh larik lapisan") akhir
    larik params = []
    untuk l dalam lapisan {
        jika tipe(l) != "larik" atau panjang(l) == 0 atau tipe(l[0]) != "teks" maka lempar("mlModel(): tiap lapisan berbentuk [\"jenis\", ...]") akhir
        teks j = l[0]
        jika j == "linear" maka
            jika panjang(l) != 3 maka lempar("mlModel(): [\"linear\", masuk, keluar]") akhir
            params = _dorong(params, [tensorParam(tensorAcak([l[1], l[2]], akarKuadrat(2 / l[1]))), tensorParam(tensorBuat([l[2]]))])
        selain jika j == "konv" maka
            jika panjang(l) < 4 maka lempar("mlModel(): [\"konv\", kanal masuk, kanal keluar, kernel, langkah, pad]") akhir
            params = _dorong(params, [tensorParam(tensorAcak([l[2], l[1], l[3], l[3]], akarKuadrat(2 / (l[1] * l[3] * l[3])))), tensorParam(tensorBuat([l[2]]))])
        selain jika j == "layernorm" maka
            params = _dorong(params, [tensorParam(tensorPenuh([l[1]], 1)), tensorParam(tensorBuat([l[1]]))])
        selain
            jika cari(["relu", "tanh", "sigmoid", "gelu", "maxpool", "rataglobal", "datar", "dropout"], j) < 0 maka lempar("mlModel(): lapisan \"" + j + "\" tidak dikenal") akhir
            params = _dorong(params, [])
        akhir akhir akhir
    }
    kembali ["model", lapisan, params]
}

fungsi _mlCekModel(model, nama) {
    jika tipe(model) != "larik" atau panjang(model) != 3 atau model[0] != "model" maka lempar(nama + ": butuh hasil mlModel()") akhir
}

fungsi mlModelParam(model) {
    // semua tensor parameter model, mis. untuk optimizer buatan sendiri
    _mlCekModel(model, "mlModelParam()")
    larik h = []
    untuk ps dalam model[2] {
        untuk p dalam ps { h = _dorong(h, p) }
    }
    kembali h
}

fungsi mlModelMaju(model, x, latih) {
    // jalankan model pada tensor x [N, ...]; latih benar menyalakan dropout. Hasilnya logit (tanpa softmax)
    _mlCekModel(model, "mlModelMaju()")
    milik h = x
    angka k = 0
    selama k < panjang(model[1]) {
        larik l = model[1][k]
        larik ps = model[2][k]
        teks j = l[0]
        jika j == "linear" maka
            jika panjang(tensorBentuk(h)) != 2 maka h = tensorUbahBentuk(h, [tensorBentuk(h)[0], tensorUkuran(h) / tensorBentuk(h)[0]]) akhir
            h = tensorTambah(tensorMatmul(h, ps[0]), ps[1])
        selain jika j == "konv" maka
            angka langkah = 1
            angka pad = 0
            jika panjang(l) > 4 maka langkah = l[4] akhir
            jika panjang(l) > 5 maka pad = l[5] akhir
            h = tensorKonv2d(h, ps[0], ps[1], langkah, pad)
        selain jika j == "layernorm" maka
            h = tensorLayerNorm(h, ps[0], ps[1])
        selain jika j == "relu" maka
            h = tensorRelu(h)
        selain jika j == "tanh" maka
            h = tensorTanh(h)
        selain jika j == "sigmoid" maka
            h = tensorSigmoid(h)
        selain jika j == "gelu" maka
            h = tensorGelu(h)
        selain jika j == "maxpool" maka
            h = tensorMaxPool(h, l[1])
        selain jika j == "rataglobal" maka
            h = tensorRataGlobal(h)
        selain jika j == "datar" maka
            h = tensorUbahBentuk(h, [tensorBentuk(h)[0], tensorUkuran(h) / tensorBentuk(h)[0]])
        selain jika j == "dropout" maka
            jika latih == benar maka h = tensorDropout(h, l[1]) akhir
        akhir akhir akhir akhir akhir akhir akhir akhir akhir akhir akhir
        k += 1
    }
    kembali h
}

fungsi _mlKeTensor(x, nama) {
    jika tipe(x) == "tensor" maka kembali x akhir
    jika tipe(x) != "larik" atau panjang(x) == 0 maka lempar(nama + ": data harus larik contoh atau tensor") akhir
    kembali tensorDariLarik(x)
}

fungsi mlModelLatih(model, x, y, opsi) {
    // x: larik contoh atau tensor [N, ...]; y: larik indeks kelas (rugi "entropi", bawaan) atau larik target (rugi "kuadrat")
    // opsi: [["putaran", 10], ["batch", 32], ["laju", 0.001], ["rugi", "entropi"], ["optim", "adam"], ["cetak", benar]]
    // Hasil: rata-rata rugi tiap putaran
    _mlCekModel(model, "mlModelLatih()")
    angka putaran = _mlAmbilOpsi(opsi, "putaran", 10)
    angka batch = _mlAmbilOpsi(opsi, "batch", 32)
    angka laju = _mlAmbilOpsi(opsi, "laju", 0.001)
    teks jenisRugi = _mlAmbilOpsi(opsi, "rugi", "entropi")
    teks jenisOptim = _mlAmbilOpsi(opsi, "optim", "adam")
    milik tampil = _mlAmbilOpsi(opsi, "cetak", salah)
    jika jenisRugi != "entropi" dan jenisRugi != "kuadrat" maka lempar("mlModelLatih(): rugi harus \"entropi\" atau \"kuadrat\"") akhir
    angka n = 0
    jika tipe(x) == "tensor" maka n = tensorBentuk(x)[0] selain jika tipe(x) == "larik" maka n = panjang(x) akhir akhir
    jika tipe(y) != "larik" atau panjang(y) != n maka lempar("mlModelLatih(): y harus berisi " + n + " sasaran, satu per contoh") akhir
    milik tx = _mlKeTensor(x, "mlModelLatih()")
    milik ty = kosong
    jika jenisRugi == "kuadrat" maka ty = _mlKeTensor(y, "mlModelLatih()") akhir
    milik opt = kosong
    jika jenisOptim == "sgd" maka opt = optimSGD(mlModelParam(model), laju, 0.9) selain opt = optimAdam(mlModelParam(model), laju) akhir
    larik urutan = []
    angka i = 0
    selama i < n {
        urutan = _dorong(urutan, i)
        i += 1
    }
    larik riwayat = []
    angka p = 1
    selama p <= putaran {
        larik acakUrut = acakKocok(urutan)
        angka total = 0
        angka mulai = 0
        selama mulai < n {
            angka b = batch
            jika mulai + b > n maka b = n - mulai akhir
            // kumpulkan batch dari urutan acak
            larik bagian = []
            larik sasaran = []
            angka q = 0
            selama q < b {
                angka idx = acakUrut[mulai + q]
                bagian = _dorong(bagian, tensorIrisBaris(tx, idx, 1))
                jika jenisRugi == "entropi" maka sasaran = _dorong(sasaran, y[idx]) selain sasaran = _dorong(sasaran, tensorIrisBaris(ty, idx, 1)) akhir
                q += 1
            }
            milik xb = _mlGabungPertama(bagian)
            milik keluar_ = mlModelMaju(model, xb, benar)
            milik rugi = kosong
            jika jenisRugi == "entropi" maka
                rugi = tensorEntropiSilang(keluar_, sasaran)
            selain
                rugi = tensorGalatKuadrat(keluar_, tensorUbahBentuk(_mlGabungPertama(sasaran), tensorBentuk(keluar_)))
            akhir
            total += tensorNilai(rugi) * b
            tensorMundur(rugi)
            optimLangkah(opt)
            tensorBersihkan()
            mulai += b
        }
        riwayat = _dorong(riwayat, total / n)
        jika tampil == benar maka cetak "putaran " + p + "/" + putaran + "  rugi " + formatAngka(total / n, 5) akhir
        p += 1
    }
    optimBebas(opt)
    jika tipe(x) != "tensor" maka tensorBebas(tx) akhir
    jika ty != kosong maka tensorBebas(ty) akhir
    kembali riwayat
}

fungsi _mlGabungPertama(daftar) {
    // gabung tensor [1, ...] menjadi [n, ...] tanpa dicatat autograd (data, bukan parameter)
    larik b = tensorBentuk(daftar[0])
    larik bentuk = [panjang(daftar)]
    angka k = 1
    selama k < panjang(b) {
        bentuk = _dorong(bentuk, b[k])
        k += 1
    }
    larik datar = []
    untuk t dalam daftar { datar = _dorong(datar, tensorUbahBentuk(t, [1, tensorUkuran(t)])) }
    kembali tensorUbahBentuk(tensorGabungBaris(datar), bentuk)
}

fungsi mlModelTebak(model, contoh) {
    // keluaran untuk satu contoh: peluang tiap kelas (softmax) untuk model klasifikasi
    _mlCekModel(model, "mlModelTebak()")
    tensorRekam(salah)
    milik t = _mlKeTensor([contoh], "mlModelTebak()")
    milik keluar_ = mlModelMaju(model, t, salah)
    larik h = tensorDatar(tensorSoftmax(tensorUbahBentuk(keluar_, [1, tensorUkuran(keluar_)]), salah))
    tensorBebas(t)
    tensorBersihkan()
    tensorRekam(benar)
    kembali h
}

fungsi mlModelKeluaran(model, contoh) {
    // keluaran mentah (tanpa softmax) untuk satu contoh, untuk model regresi
    _mlCekModel(model, "mlModelKeluaran()")
    tensorRekam(salah)
    milik t = _mlKeTensor([contoh], "mlModelKeluaran()")
    larik h = tensorDatar(mlModelMaju(model, t, salah))
    tensorBebas(t)
    tensorBersihkan()
    tensorRekam(benar)
    kembali h
}

fungsi mlModelKelas(model, contoh) {
    // indeks kelas dengan peluang terbesar
    larik p = mlModelTebak(model, contoh)
    angka terbaik = 0
    angka i = 1
    selama i < panjang(p) {
        jika p[i] > p[terbaik] maka terbaik = i akhir
        i += 1
    }
    kembali terbaik
}

fungsi mlModelSimpan(model, jalur) {
    // susunan lapisan dan semua bobot dalam satu berkas
    _mlCekModel(model, "mlModelSimpan()")
    larik daftar = [["susunan", tensorDariTeks(jsonTeks(model[1]))]]
    angka k = 0
    selama k < panjang(model[2]) {
        angka q = 0
        selama q < panjang(model[2][k]) {
            daftar = _dorong(daftar, ["l" + k + "p" + q, model[2][k][q]])
            q += 1
        }
        k += 1
    }
    tensorSimpan(daftar, jalur)
    tensorBebas(daftar[0][1])
}

fungsi mlModelMuat(jalur) {
    // kebalikan mlModelSimpan()
    larik isi = tensorMuat(jalur)
    jika panjang(isi) == 0 atau isi[0][0] != "susunan" maka lempar("mlModelMuat(): " + jalur + " bukan berkas model") akhir
    milik model = mlModel(jsonUrai(tensorKeTeks(isi[0][1])))
    tensorBebas(isi[0][1])
    larik params = mlModelParam(model)
    jika panjang(params) != panjang(isi) - 1 maka lempar("mlModelMuat(): banyak bobot tidak cocok dengan susunan") akhir
    angka i = 0
    selama i < panjang(params) {
        jika tensorBentuk(params[i]) != tensorBentuk(isi[i + 1][1]) maka lempar("mlModelMuat(): bentuk bobot " + isi[i + 1][0] + " tidak cocok") akhir
        tensorIsi(params[i], tensorDatar(isi[i + 1][1]))
        tensorBebas(isi[i + 1][1])
        i += 1
    }
    kembali model
}

fungsi mlModelBebas(model) {
    // kembalikan memori semua bobot model
    untuk p dalam mlModelParam(model) { tensorBebas(p) }
}
