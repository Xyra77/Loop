// Library/visi.lp: penglihatan komputer: deteksi wajah/objek Viola-Jones, pengenalan wajah LBPH, deteksi CNN, NMS. Pakai dengan: pakai visi
//
// Deteksi wajah memakai berkas cascade milik OpenCV, mis. haarcascade_frontalface_default.xml dari
// https://github.com/opencv/opencv/tree/4.x/data/haarcascades (juga ada cascade mata, senyum, badan, plat nomor).
//   milik det = detektorMuat("haarcascade_frontalface_default.xml")
//   larik wajah = detektorCari(det, foto, [["skala", 1.1], ["tetangga", 3]])   // [[x, y, lebar, tinggi], ...]
//
// Pengenalan wajah (LBPH): daftarkan beberapa foto tiap orang, lalu kenali wajah baru.
//   milik db = wajahDBBaru(80)
//   wajahDaftarkan(db, "Budi", potonganWajahBudi)
//   larik siapa = wajahKenali(db, potonganWajahBaru)       // ["Budi", jarak] atau ["?", jarak]
pakai gambar
pakai ml
pakai struktur

// membaca cascade XML
//
// Pemindai di mentah mengubah XML menjadi deretan token [jenis, nilai]:
// 0 angka, 1 stageThreshold, 2 internalNodes, 3 leafValues, 4 rects, 5 width, 6 height, 7 tilted, 8 maxCatCount

tak_aman fungsi _vsPindaiXml(angka64 a, angka64 n, angka64 keluar_, angka64 batas) -> angka64 {
    penunjuk<angka8> p = a
    penunjuk<mengambang64> t = keluar_
    angka64 nt = 0
    angka64 i = 0
    selama i < n dan nt + 2 < batas {
        angka64 c = p[i]
        jika c == 60 maka
            // komentar <!-- ... -->
            jika i + 3 < n dan p[i + 1] == 33 dan p[i + 2] == 45 dan p[i + 3] == 45 maka
                i += 4
                selama i + 2 < n dan (p[i] != 45 atau p[i + 1] != 45 atau p[i + 2] != 62) { i += 1 }
                i += 3
            selain
                angka64 mulai = i + 1
                angka64 j = mulai
                selama j < n dan p[j] != 62 dan p[j] != 32 { j += 1 }
                angka64 pj = j - mulai
                angka64 jenis = 0
                // cocokkan nama tag dengan huruf pertama dan panjangnya
                jika pj == 14 dan p[mulai] == 115 dan p[mulai + 5] == 84 maka jenis = 1 akhir
                jika pj == 13 dan p[mulai] == 105 dan p[mulai + 8] == 78 maka jenis = 2 akhir
                jika pj == 10 dan p[mulai] == 108 dan p[mulai + 4] == 86 maka jenis = 3 akhir
                jika pj == 5 dan p[mulai] == 114 dan p[mulai + 1] == 101 maka jenis = 4 akhir
                jika pj == 5 dan p[mulai] == 119 dan p[mulai + 1] == 105 maka jenis = 5 akhir
                jika pj == 6 dan p[mulai] == 104 dan p[mulai + 1] == 101 maka jenis = 6 akhir
                jika pj == 6 dan p[mulai] == 116 dan p[mulai + 1] == 105 maka jenis = 7 akhir
                jika pj == 11 dan p[mulai] == 109 dan p[mulai + 3] == 67 maka jenis = 8 akhir
                jika jenis != 0 maka
                    t[nt] = mengambang64(jenis)
                    t[nt + 1] = 0.0
                    nt += 2
                akhir
                selama j < n dan p[j] != 62 { j += 1 }
                i = j + 1
            akhir
        selain jika (c >= 48 dan c <= 57) atau c == 45 atau c == 43 atau c == 46 maka
            // angka: [-+]digit[.digit][e[-+]digit]
            mengambang64 tanda = 1.0
            jika c == 45 maka
                tanda = 0.0 - 1.0
                i += 1
            selain jika c == 43 maka
                i += 1
            akhir akhir
            mengambang64 mant = 0.0
            angka64 desimal = 0
            angka64 adaDigit = 0
            selama i < n dan p[i] >= 48 dan p[i] <= 57 {
                mant = mant * 10.0 + mengambang64(p[i] - 48)
                adaDigit = 1
                i += 1
            }
            jika i < n dan p[i] == 46 maka
                i += 1
                selama i < n dan p[i] >= 48 dan p[i] <= 57 {
                    mant = mant * 10.0 + mengambang64(p[i] - 48)
                    desimal += 1
                    adaDigit = 1
                    i += 1
                }
            akhir
            angka64 eks = 0
            jika i < n dan (p[i] == 101 atau p[i] == 69) maka
                i += 1
                angka64 te = 1
                jika i < n dan p[i] == 45 maka
                    te = 0 - 1
                    i += 1
                selain jika i < n dan p[i] == 43 maka
                    i += 1
                akhir akhir
                selama i < n dan p[i] >= 48 dan p[i] <= 57 {
                    jika eks < 1000000 maka eks = eks * 10 + p[i] - 48 akhir
                    i += 1
                }
                eks = eks * te
            akhir
            jika adaDigit == 1 maka
                angka64 pang = eks - desimal
                jika pang > 400 maka pang = 400 akhir
                jika pang < 0 - 400 maka pang = 0 - 400 akhir
                mengambang64 v = mant
                selama pang > 0 {
                    v = v * 10.0
                    pang -= 1
                }
                selama pang < 0 {
                    v = v / 10.0
                    pang += 1
                }
                t[nt] = 0.0
                t[nt + 1] = v * tanda
                nt += 2
            akhir
        selain
            i += 1
        akhir akhir
    }
    kembali nt
}

fungsi detektorMuat(jalur) {
    // muat cascade Haar berformat XML baru milik OpenCV (stageType BOOST, featureType HAAR)
    teks isiTeks = bacaFileTeks(jalur)
    jika cariTeks(isiTeks, "<featureType>HAAR") < 0 maka lempar("detektorMuat(): " + jalur + " bukan cascade Haar OpenCV (featureType HAAR)") akhir
    jika cariTeks(isiTeks, "<stageType>BOOST") < 0 maka lempar("detektorMuat(): hanya cascade BOOST yang didukung") akhir
    larik f = _gbBacaSemua(jalur, "detektorMuat()")
    angka batas = f[1] + 16
    milik tok = tensorBuat([batas])
    angka at = _tsInfo(tok, "detektorMuat()")[0]
    angka nt = 0
    mentah {
        angka64 aa = f[0]
        angka64 nn = f[1]
        angka64 tt = at
        angka64 bb = batas
        angka64 r = _vsPindaiXml(aa, nn, tt, bb)
        nt = r
    }
    _tsBebasAlamat(f[0])
    larik d = tensorDatar(tensorIrisBaris(tensorUbahBentuk(tok, [batas, 1]), 0, nt))
    tensorBersihkan()
    tensorBebas(tok)
    kembali _vsSusun(d, jalur)
}

fungsi _vsSusun(d, jalur) {
    teks galat = "detektorMuat(): " + jalur + " rusak"
    angka lebar = 0
    angka tinggi = 0
    larik tahap = []
    larik lemah = []
    larik simpul = []
    larik daun = []
    larik fitur = []
    larik tunda = []
    angka k = 0
    angka n = panjang(d)
    // ambil angka berurutan sesudah posisi k
    selama k < n {
        angka jenis = d[k]
        k += 2
        jika jenis == 5 dan lebar == 0 maka lebar = d[k + 1] akhir
        jika jenis == 6 dan tinggi == 0 maka tinggi = d[k + 1] akhir
        jika jenis == 8 dan d[k + 1] != 0 maka lempar("detektorMuat(): cascade dengan fitur kategori (LBP) belum didukung") akhir
        jika jenis == 1 maka
            tahap = _dorong(tahap, [d[k + 1], panjang(lemah), 0])
        akhir
        jika jenis == 2 maka
            jika panjang(tahap) == 0 maka lempar(galat) akhir
            larik angkaSimpul = []
            selama k < n dan d[k] == 0 {
                angkaSimpul = _dorong(angkaSimpul, d[k + 1])
                k += 2
            }
            jika panjang(angkaSimpul) % 4 != 0 maka lempar(galat) akhir
            angka mulaiSimpul = lantai(panjang(simpul) / 4)
            untuk v dalam angkaSimpul { simpul = _dorong(simpul, v) }
            tunda = [mulaiSimpul, panjang(angkaSimpul) / 4]
        akhir
        jika jenis == 3 maka
            jika panjang(tunda) != 2 maka lempar(galat) akhir
            angka mulaiDaun = panjang(daun)
            selama k < n dan d[k] == 0 {
                daun = _dorong(daun, d[k + 1])
                k += 2
            }
            lemah = _dorong(lemah, [tunda[0], tunda[1], mulaiDaun, 0])
            tahap[panjang(tahap) - 1][2] = tahap[panjang(tahap) - 1][2] + 1
            tunda = []
        akhir
        jika jenis == 4 maka
            larik r = []
            selama k < n dan d[k] == 0 {
                r = _dorong(r, d[k + 1])
                k += 2
            }
            jika panjang(r) != 10 dan panjang(r) != 15 maka lempar(galat) akhir
            selama panjang(r) < 15 { r = _dorong(r, 0) }
            untuk v2 dalam r { fitur = _dorong(fitur, v2) }
        akhir
        jika jenis == 7 dan d[k + 1] != 0 maka lempar("detektorMuat(): fitur miring (tilted) belum didukung") akhir
    }
    jika lebar < 4 atau tinggi < 4 atau panjang(tahap) == 0 atau panjang(fitur) == 0 maka lempar(galat) akhir
    // periksa nomor fitur dan simpul supaya evaluasi tidak pernah keluar batas
    angka nf = panjang(fitur) / 15
    angka i = 0
    selama i < panjang(simpul) {
        angka fi = simpul[i + 2]
        jika fi != lantai(fi) atau fi < 0 atau fi >= nf maka lempar(galat) akhir
        i += 4
    }
    untuk w dalam lemah {
        angka s = 0
        selama s < w[1] {
            angka kiri = simpul[(w[0] + s) * 4]
            angka kanan = simpul[(w[0] + s) * 4 + 1]
            untuk anak dalam [kiri, kanan] {
                jika anak > 0 dan anak >= w[1] maka lempar(galat) akhir
                jika anak <= 0 dan w[2] - anak >= panjang(daun) maka lempar(galat) akhir
            }
            s += 1
        }
    }
    angka q = 0
    selama q < nf {
        angka r2 = 0
        selama r2 < 3 {
            angka b = q * 15 + r2 * 5
            jika fitur[b + 4] != 0 maka
                jika fitur[b] < 0 atau fitur[b + 1] < 0 atau fitur[b + 2] < 0 atau fitur[b + 3] < 0 atau fitur[b] + fitur[b + 2] > lebar atau fitur[b + 1] + fitur[b + 3] > tinggi maka lempar(galat) akhir
            akhir
            r2 += 1
        }
        q += 1
    }
    larik datarTahap = []
    untuk t dalam tahap { untuk v3 dalam t { datarTahap = _dorong(datarTahap, v3) } }
    larik datarLemah = []
    untuk w2 dalam lemah { untuk v4 dalam w2 { datarLemah = _dorong(datarLemah, v4) } }
    milik tt = tensorIsi(tensorBuat([panjang(datarTahap)]), datarTahap)
    milik tl = tensorIsi(tensorBuat([panjang(datarLemah)]), datarLemah)
    milik ts = tensorIsi(tensorBuat([panjang(simpul)]), simpul)
    milik td = tensorIsi(tensorBuat([panjang(daun)]), daun)
    milik tf = tensorIsi(tensorBuat([panjang(fitur)]), fitur)
    kembali [_tandaObjek(), "detektor", "[Detektor Haar " + lebar + "x" + tinggi + ", " + panjang(tahap) + " tahap, " + panjang(lemah) + " pengklasifikasi]", lebar, tinggi, panjang(tahap), tt, tl, ts, td, tf]
}

// deteksi Viola-Jones

tak_aman fungsi _vsJumlahKotak(penunjuk<angka64> s, angka64 lebarI, angka64 x, angka64 y, angka64 w, angka64 h) -> angka64 {
    kembali s[(y + h) * lebarI + x + w] - s[y * lebarI + x + w] - s[(y + h) * lebarI + x] + s[y * lebarI + x]
}

// params: [alamat gambar, lebar, tinggi, alamat integral, alamat integral kuadrat, alamat tahap, banyak tahap,
//          alamat lemah, alamat simpul, alamat daun, alamat fitur, lebar jendela, tinggi jendela, langkah,
//          alamat keluaran, batas keluaran]
tak_aman fungsi _vsPindaiSkala(penunjuk<angka64> u) -> angka64 {
    penunjuk<angka8> img = u[0]
    angka64 w = u[1]
    angka64 h = u[2]
    penunjuk<angka64> s = u[3]
    penunjuk<angka64> sq = u[4]
    penunjuk<mengambang64> tahap = u[5]
    angka64 nTahap = u[6]
    penunjuk<mengambang64> lemah = u[7]
    penunjuk<mengambang64> simpul = u[8]
    penunjuk<mengambang64> daun = u[9]
    penunjuk<mengambang64> fitur = u[10]
    angka64 ww = u[11]
    angka64 wh = u[12]
    angka64 langkah = u[13]
    penunjuk<angka64> keluar_ = u[14]
    angka64 batas = u[15]
    angka64 lw = w + 1
    // citra integral dan integral kuadrat
    angka64 y = 0
    selama y <= h {
        s[y * lw] = 0
        sq[y * lw] = 0
        y += 1
    }
    angka64 x = 0
    selama x <= w {
        s[x] = 0
        sq[x] = 0
        x += 1
    }
    y = 1
    selama y <= h {
        angka64 baris = 0
        angka64 barisK = 0
        x = 1
        selama x <= w {
            angka64 v = img[(y - 1) * w + x - 1]
            baris = baris + v
            barisK = barisK + v * v
            s[y * lw + x] = s[(y - 1) * lw + x] + baris
            sq[y * lw + x] = sq[(y - 1) * lw + x] + barisK
            x += 1
        }
        y += 1
    }
    angka64 nh = 0
    angka64 luasNorm = (ww - 2) * (wh - 2)
    y = 0
    selama y < h - wh {
        x = 0
        selama x < w - ww {
            angka64 js = _vsJumlahKotak(s, lw, x + 1, y + 1, ww - 2, wh - 2)
            angka64 jq = _vsJumlahKotak(sq, lw, x + 1, y + 1, ww - 2, wh - 2)
            mengambang64 nf = mengambang64(luasNorm) * mengambang64(jq) - mengambang64(js) * mengambang64(js)
            jika nf > 0.0 maka nf = _tsAkar(nf) selain nf = 1.0 akhir
            angka64 hasilT = 1
            angka64 t = 0
            selama t < nTahap {
                mengambang64 jml = 0.0
                angka64 l0 = angka64(tahap[t * 3 + 1])
                angka64 nl = angka64(tahap[t * 3 + 2])
                angka64 l = 0
                selama l < nl {
                    angka64 mulaiS = angka64(lemah[(l0 + l) * 4])
                    angka64 mulaiD = angka64(lemah[(l0 + l) * 4 + 2])
                    angka64 idx = 0
                    angka64 ulangi = 1
                    selama ulangi == 1 {
                        angka64 sb = (mulaiS + idx) * 4
                        angka64 fb = angka64(simpul[sb + 2]) * 15
                        mengambang64 nilai = 0.0
                        angka64 r = 0
                        selama r < 3 {
                            mengambang64 bobot = fitur[fb + r * 5 + 4]
                            jika bobot != 0.0 maka
                                angka64 rx = angka64(fitur[fb + r * 5])
                                angka64 ry = angka64(fitur[fb + r * 5 + 1])
                                angka64 rw = angka64(fitur[fb + r * 5 + 2])
                                angka64 rh = angka64(fitur[fb + r * 5 + 3])
                                nilai = nilai + bobot * mengambang64(_vsJumlahKotak(s, lw, x + rx, y + ry, rw, rh))
                            akhir
                            r += 1
                        }
                        angka64 berikut = 0
                        jika nilai < simpul[sb + 3] * nf maka
                            berikut = angka64(simpul[sb])
                        selain
                            berikut = angka64(simpul[sb + 1])
                        akhir
                        jika berikut <= 0 maka
                            jml = jml + daun[mulaiD - berikut]
                            ulangi = 0
                        selain
                            idx = berikut
                        akhir
                    }
                    l += 1
                }
                jika jml < tahap[t * 3] maka
                    hasilT = 0 - t
                    t = nTahap
                akhir
                t += 1
            }
            jika hasilT > 0 dan nh < batas maka
                keluar_[nh * 2] = x
                keluar_[nh * 2 + 1] = y
                nh += 1
            akhir
            // ditolak di tahap pertama: lewati satu posisi seperti OpenCV
            jika hasilT == 0 maka x += langkah akhir
            x += langkah
        }
        y += langkah
    }
    kembali nh
}

fungsi _vsOpsi(opsi, nama, bawaan) {
    jika opsi == kosong maka kembali bawaan akhir
    jika tidak kamusAda(opsi, nama) maka kembali bawaan akhir
    kembali kamusAmbil(opsi, nama)
}

fungsi detektorCari(det, g, opsi) {
    // cari objek di gambar: larik [x, y, lebar, tinggi], terbesar dulu.
    // opsi: [["skala", 1.1], ["tetangga", 3], ["minimum", 30], ["maksimum", 0]] (0 = tanpa batas)
    jika tipe(det) != "detektor" maka lempar("detektorCari(): butuh hasil detektorMuat()") akhir
    angka skala = _vsOpsi(opsi, "skala", 1.1)
    angka tetangga = _vsOpsi(opsi, "tetangga", 3)
    angka minimum = _vsOpsi(opsi, "minimum", 0)
    angka maksimum = _vsOpsi(opsi, "maksimum", 0)
    jika skala <= 1 atau skala > 3 maka lempar("detektorCari(): skala harus di atas 1 sampai 3") akhir
    milik abu = gambarAbu(g)
    larik ig = _gbInfo(abu, "detektorCari()")
    angka W = ig[2]
    angka H = ig[1]
    angka ww = det[3]
    angka wh = det[4]
    larik kotak = []
    milik integral = tensorBuat([(W + 1) * (H + 1)])
    milik integralK = tensorBuat([(W + 1) * (H + 1)])
    milik keluar_ = tensorBuat([40000])
    milik param = tensorBuat([16])
    angka faktor = 1
    selama benar {
        angka jw = lantai(ww * faktor + 0.5)
        angka jh = lantai(wh * faktor + 0.5)
        angka sw = lantai(W / faktor + 0.5)
        angka sh = lantai(H / faktor + 0.5)
        jika sw - ww <= 0 atau sh - wh <= 0 maka hentikan akhir
        jika maksimum > 0 dan (jw > maksimum atau jh > maksimum) maka hentikan akhir
        jika jw >= minimum dan jh >= minimum maka
            milik kecil = gambarUbahUkuran(abu, sw, sh)
            angka langkah = 2
            jika faktor > 2 maka langkah = 1 akhir
            larik isiParam = [_gbInfo(kecil, "detektorCari()")[0], sw, sh, _tsInfo(integral, "")[0], _tsInfo(integralK, "")[0],
                _tsInfo(det[6], "")[0], det[5], _tsInfo(det[7], "")[0], _tsInfo(det[8], "")[0], _tsInfo(det[9], "")[0], _tsInfo(det[10], "")[0],
                ww, wh, langkah, _tsInfo(keluar_, "")[0], 20000]
            angka ap = _tsInfo(param, "")[0]
            angka nh = 0
            mentah {
                angka64 pp = ap
                penunjuk<angka64> u = pp
                angka64 k = 0
                untuk v dalam isiParam {
                    angka64 vv = v
                    u[k] = vv
                    k += 1
                }
                angka64 r = _vsPindaiSkala(u)
                nh = r
            }
            angka ak = _tsInfo(keluar_, "")[0]
            angka i = 0
            selama i < nh {
                angka x = _tsBaca64(ak + i * 16)
                angka y = _tsBaca64(ak + i * 16 + 8)
                kotak = _dorong(kotak, [lantai(x * faktor + 0.5), lantai(y * faktor + 0.5), jw, jh])
                i += 1
            }
            tensorBebas(kecil)
        akhir
        faktor = faktor * skala
    }
    tensorBebas(integral)
    tensorBebas(integralK)
    tensorBebas(keluar_)
    tensorBebas(param)
    tensorBebas(abu)
    kembali kelompokkanKotak(kotak, tetangga, 0.2)
}

fungsi _vsMirip(a, b, eps) {
    angka delta = eps * (_vsMin(a[2], b[2]) + _vsMin(a[3], b[3])) * 0.5
    kembali absolut(a[0] - b[0]) <= delta dan absolut(a[1] - b[1]) <= delta dan absolut(a[0] + a[2] - b[0] - b[2]) <= delta dan absolut(a[1] + a[3] - b[1] - b[3]) <= delta
}

fungsi _vsAkar(induk, i) {
    selama induk[i] != i { i = induk[i] }
    kembali i
}

fungsi kelompokkanKotak(kotak, tetangga, eps) {
    // gabungkan kotak yang hampir sama (cara groupRectangles OpenCV); kelompok dengan anggota <= tetangga dibuang
    jika eps == kosong maka eps = 0.2 akhir
    angka n = panjang(kotak)
    jika n == 0 maka kembali [] akhir
    larik induk = []
    angka i = 0
    selama i < n {
        induk = _dorong(induk, i)
        i += 1
    }
    i = 0
    selama i < n {
        angka j = i + 1
        selama j < n {
            jika _vsMirip(kotak[i], kotak[j], eps) maka
                angka ri = _vsAkar(induk, i)
                angka rj = _vsAkar(induk, j)
                jika ri != rj maka induk[rj] = ri akhir
            akhir
            j += 1
        }
        i += 1
    }
    // jumlahkan tiap kelompok
    larik jumlah = []
    larik banyak = []
    i = 0
    selama i < n {
        jumlah = _dorong(jumlah, [0, 0, 0, 0])
        banyak = _dorong(banyak, 0)
        i += 1
    }
    i = 0
    selama i < n {
        angka r = _vsAkar(induk, i)
        angka c = 0
        selama c < 4 {
            jumlah[r][c] = jumlah[r][c] + kotak[i][c]
            c += 1
        }
        banyak[r] = banyak[r] + 1
        i += 1
    }
    larik rata = []
    larik bobot = []
    i = 0
    selama i < n {
        jika banyak[i] > 0 maka
            larik r2 = []
            angka c2 = 0
            selama c2 < 4 {
                r2 = _dorong(r2, lantai(jumlah[i][c2] / banyak[i] + 0.5))
                c2 += 1
            }
            rata = _dorong(rata, r2)
            bobot = _dorong(bobot, banyak[i])
        akhir
        i += 1
    }
    // buang kotak kecil yang berada di dalam kotak besar yang lebih kuat
    larik h = []
    i = 0
    selama i < panjang(rata) {
        jika bobot[i] > tetangga maka
            larik r1 = rata[i]
            angka n1 = bobot[i]
            angka dibuang = 0
            angka j2 = 0
            selama j2 < panjang(rata) {
                jika j2 != i dan bobot[j2] > tetangga maka
                    larik r3 = rata[j2]
                    angka dx = lantai(r3[2] * eps)
                    angka dy = lantai(r3[3] * eps)
                    jika r1[0] >= r3[0] - dx dan r1[1] >= r3[1] - dy dan r1[0] + r1[2] <= r3[0] + r3[2] + dx dan r1[1] + r1[3] <= r3[1] + r3[3] + dy dan (bobot[j2] > _vsMaks(3, n1) atau n1 < 3) maka dibuang = 1 akhir
                akhir
                j2 += 1
            }
            jika dibuang == 0 maka h = _dorong(h, r1) akhir
        akhir
        i += 1
    }
    kembali urutPakai(h, _vsLuasTurun)
}

fungsi _vsLuasTurun(a, b) {
    kembali b[2] * b[3] - a[2] * a[3]
}

fungsi detektorBebas(det) {
    // kembalikan memori detektor
    jika tipe(det) != "detektor" maka lempar("detektorBebas(): butuh hasil detektorMuat()") akhir
    angka i = 6
    selama i <= 10 {
        tensorBebas(det[i])
        i += 1
    }
}

// pengenalan wajah LBPH

angka _VS_LBP_SISI = 100
angka _VS_LBP_GRID = 8

fungsi wajahFitur(wajah) {
    // ciri wajah LBPH: wajah diubah ke abu-abu 100x100 dan diratakan histogramnya, lalu pola biner lokal (8 tetangga)
    // dihitung dan dijadikan histogram 256 nilai di tiap sel 8x8. Hasilnya tensor [16384]
    milik abu = gambarAbu(wajah)
    milik kecil = gambarUbahUkuran(abu, _VS_LBP_SISI, _VS_LBP_SISI)
    milik rata = gambarEkualisasi(kecil)
    tensorBebas(abu)
    tensorBebas(kecil)
    angka sisi = _VS_LBP_SISI
    angka grid = _VS_LBP_GRID
    milik f = tensorBuat([grid * grid * 256])
    angka a = _gbInfo(rata, "wajahFitur()")[0]
    angka b = _tsInfo(f, "wajahFitur()")[0]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 n = sisi
        angka64 gr = grid
        penunjuk<angka8> p = aa
        penunjuk<mengambang64> h = bb
        // kode LBP untuk piksel dalam (n-2)x(n-2); urutan bit seperti LBPH OpenCV
        angka64 m = n - 2
        angka64 sel = m / gr
        angka64 i = 0
        selama i < m {
            angka64 j = 0
            selama j < m {
                angka64 y = i + 1
                angka64 x = j + 1
                angka64 c = p[y * n + x]
                angka64 kode = 0
                jika p[(y - 1) * n + x - 1] >= c maka kode = bitOR(kode, 128) akhir
                jika p[(y - 1) * n + x] >= c maka kode = bitOR(kode, 64) akhir
                jika p[(y - 1) * n + x + 1] >= c maka kode = bitOR(kode, 32) akhir
                jika p[y * n + x + 1] >= c maka kode = bitOR(kode, 16) akhir
                jika p[(y + 1) * n + x + 1] >= c maka kode = bitOR(kode, 8) akhir
                jika p[(y + 1) * n + x] >= c maka kode = bitOR(kode, 4) akhir
                jika p[(y + 1) * n + x - 1] >= c maka kode = bitOR(kode, 2) akhir
                jika p[y * n + x - 1] >= c maka kode = bitOR(kode, 1) akhir
                angka64 gy = i / sel
                angka64 gx = j / sel
                jika gy < gr dan gx < gr maka
                    angka64 o = (gy * gr + gx) * 256 + kode
                    h[o] = h[o] + 1.0
                akhir
                j += 1
            }
            i += 1
        }
        // normalkan tiap sel dengan banyak pikselnya
        mengambang64 luas = mengambang64(sel * sel)
        angka64 k = 0
        selama k < gr * gr * 256 {
            h[k] = h[k] / luas
            k += 1
        }
    }
    tensorBebas(rata)
    kembali f
}

fungsi wajahJarak(a, b) {
    // jarak chi-kuadrat dua ciri wajah (makin kecil makin mirip)
    larik ia = _tsF64(a, "wajahJarak()")
    larik ib = _tsF64(b, "wajahJarak()")
    jika ia[1] != ib[1] maka lempar("wajahJarak(): ukuran ciri berbeda") akhir
    angka pa = ia[0]
    angka pb = ib[0]
    angka n = ia[1]
    mentah {
        angka64 x = pa
        angka64 y = pb
        angka64 nn = n
        penunjuk<mengambang64> p = x
        penunjuk<mengambang64> q = y
        mengambang64 d = 0.0
        angka64 k = 0
        selama k < nn {
            mengambang64 s = p[k] + q[k]
            jika s > 0.0 maka
                mengambang64 e = p[k] - q[k]
                d = d + 2.0 * e * e / s
            akhir
            k += 1
        }
        angka h = d
        kembali h
    }
}

fungsi wajahDBBaru(ambang) {
    // basis data wajah kosong; wajah dengan jarak di atas ambang dianggap tidak dikenal (cobalah 60 sampai 120)
    jika ambang == kosong maka ambang = 80 akhir
    kembali ["wajahdb", [], [], ambang]
}

fungsi _vsCekDB(db, nama) {
    jika tipe(db) != "larik" atau panjang(db) != 4 atau db[0] != "wajahdb" maka lempar(nama + ": butuh hasil wajahDBBaru()") akhir
}

fungsi wajahDaftarkan(db, nama, wajah) {
    // tambah satu contoh wajah untuk orang itu; beberapa contoh per orang membuat pengenalan lebih andal
    _vsCekDB(db, "wajahDaftarkan()")
    jika tipe(nama) != "teks" atau nama == "" atau nama == "?" maka lempar("wajahDaftarkan(): nama harus teks yang tidak kosong") akhir
    db[1] = _dorong(db[1], nama)
    db[2] = _dorong(db[2], wajahFitur(wajah))
}

fungsi wajahKenali(db, wajah) {
    // [nama, jarak] contoh terdekat, atau ["?", jarak] bila jaraknya di atas ambang
    _vsCekDB(db, "wajahKenali()")
    jika panjang(db[1]) == 0 maka lempar("wajahKenali(): basis data masih kosong") akhir
    milik f = wajahFitur(wajah)
    angka terbaik = -1
    angka jarakTerbaik = 0
    angka i = 0
    selama i < panjang(db[2]) {
        angka d = wajahJarak(f, db[2][i])
        jika terbaik < 0 atau d < jarakTerbaik maka
            terbaik = i
            jarakTerbaik = d
        akhir
        i += 1
    }
    tensorBebas(f)
    jika jarakTerbaik > db[3] maka kembali ["?", jarakTerbaik] akhir
    kembali [db[1][terbaik], jarakTerbaik]
}

fungsi wajahDBSimpan(db, jalur) {
    // simpan basis data wajah ke berkas
    _vsCekDB(db, "wajahDBSimpan()")
    larik daftar = [["ambang", tensorIsi(tensorBuat([1]), [db[3]])]]
    angka i = 0
    selama i < panjang(db[1]) {
        daftar = _dorong(daftar, [db[1][i], db[2][i]])
        i += 1
    }
    tensorSimpan(daftar, jalur)
    tensorBebas(daftar[0][1])
}

fungsi wajahDBMuat(jalur) {
    larik isi = tensorMuat(jalur)
    jika panjang(isi) == 0 atau isi[0][0] != "ambang" maka lempar("wajahDBMuat(): " + jalur + " bukan basis data wajah") akhir
    milik db = wajahDBBaru(tensorAmbil(isi[0][1], 0))
    tensorBebas(isi[0][1])
    angka i = 1
    selama i < panjang(isi) {
        db[1] = _dorong(db[1], isi[i][0])
        db[2] = _dorong(db[2], isi[i][1])
        i += 1
    }
    kembali db
}

// deteksi objek dengan model

fungsi kotakIoU(a, b) {
    // luas irisan dibagi luas gabungan dua kotak [x, y, lebar, tinggi]
    angka x0 = _vsMaks(a[0], b[0])
    angka y0 = _vsMaks(a[1], b[1])
    angka x1 = _vsMin(a[0] + a[2], b[0] + b[2])
    angka y1 = _vsMin(a[1] + a[3], b[1] + b[3])
    jika x1 <= x0 atau y1 <= y0 maka kembali 0 akhir
    angka irisan = (x1 - x0) * (y1 - y0)
    kembali irisan / (a[2] * a[3] + b[2] * b[3] - irisan)
}

fungsi _vsSkorTurun(a, b) {
    jika b[4] > a[4] maka kembali 1 akhir
    jika b[4] < a[4] maka kembali -1 akhir
    kembali 0
}

fungsi deteksiNMS(kotak, ambangIoU, ambangDalam) {
    // non-maximum suppression: dari kotak [x, y, lebar, tinggi, skor] yang bertumpuk, simpan yang skornya tertinggi.
    // ambangDalam (pilihan, mis. 0.6) juga membuang kotak yang bagian sebesar itu berada di dalam kotak yang lebih kuat
    jika ambangIoU == kosong maka ambangIoU = 0.3 akhir
    larik urut = urutPakai(kotak, _vsSkorTurun)
    larik h = []
    untuk k dalam urut {
        angka tumpuk = 0
        untuk s dalam h {
            jika kotakIoU(k, s) > ambangIoU maka tumpuk = 1 akhir
            jika ambangDalam != kosong maka
                jika _vsBagianDalam(k, s) > ambangDalam maka tumpuk = 1 akhir
            akhir
        }
        jika tumpuk == 0 maka h = _dorong(h, k) akhir
    }
    kembali h
}

fungsi _vsBagianDalam(a, b) {
    // bagian luas kotak a yang berada di dalam kotak b
    angka x0 = _vsMaks(a[0], b[0])
    angka y0 = _vsMaks(a[1], b[1])
    angka x1 = _vsMin(a[0] + a[2], b[0] + b[2])
    angka y1 = _vsMin(a[1] + a[3], b[1] + b[3])
    jika x1 <= x0 atau y1 <= y0 maka kembali 0 akhir
    kembali (x1 - x0) * (y1 - y0) / (a[2] * a[3])
}

fungsi deteksiJendela(model, g, opsi) {
    // geser jendela di beberapa skala dan nilai tiap potongan dengan model klasifikasi (mlModel).
    // opsi: [["masuk", [kanal, lebar, tinggi] masukan model], ["skala", [1, 1.5, 2]], ["langkah", 0.25] (bagian jendela),
    //        ["kelas", 1] (indeks kelas objek), ["ambang", 0.5], ["nms", 0.3]]
    // Hasil: [x, y, lebar, tinggi, skor] sesudah NMS; kotak yang 60% bagiannya di dalam kotak lebih kuat ikut dibuang
    larik masuk = _vsOpsi(opsi, "masuk", kosong)
    jika masuk == kosong atau panjang(masuk) != 3 maka lempar("deteksiJendela(): opsi \"masuk\" harus [kanal, lebar, tinggi] masukan model") akhir
    larik daftarSkala = _vsOpsi(opsi, "skala", [1])
    angka bagianLangkah = _vsOpsi(opsi, "langkah", 0.25)
    angka kelas = _vsOpsi(opsi, "kelas", 1)
    angka ambang = _vsOpsi(opsi, "ambang", 0.5)
    angka nms = _vsOpsi(opsi, "nms", 0.3)
    milik sumber = g
    jika masuk[0] == 1 maka sumber = gambarAbu(g) selain sumber = gambarRGB(g) akhir
    larik ig = _gbInfo(sumber, "deteksiJendela()")
    larik calon = []
    larik posisi = []
    larik hasil = []
    untuk s dalam daftarSkala {
        angka jw = lantai(masuk[1] * s)
        angka jh = lantai(masuk[2] * s)
        angka langkah = _vsMaks(1, lantai(jw * bagianLangkah))
        angka y = 0
        selama y + jh <= ig[1] {
            angka x = 0
            selama x + jw <= ig[2] {
                milik potong_ = gambarPotong(sumber, x, y, jw, jh)
                milik ukur = potong_
                jika jw != masuk[1] atau jh != masuk[2] maka
                    ukur = gambarUbahUkuran(potong_, masuk[1], masuk[2])
                    tensorBebas(potong_)
                akhir
                calon = _dorong(calon, gambarKeTensor(ukur))
                tensorBebas(ukur)
                posisi = _dorong(posisi, [x, y, jw, jh])
                jika panjang(calon) == 64 maka
                    hasil = _vsNilai(model, calon, posisi, kelas, ambang, hasil)
                    calon = []
                    posisi = []
                akhir
                x += langkah
            }
            y += langkah
        }
    }
    jika panjang(calon) > 0 maka hasil = _vsNilai(model, calon, posisi, kelas, ambang, hasil) akhir
    tensorBebas(sumber)
    kembali deteksiNMS(hasil, nms, 0.6)
}

fungsi _vsNilai(model, calon, posisi, kelas, ambang, hasil) {
    tensorRekam(salah)
    milik x = _mlGabungPertama(calon)
    milik keluar_ = mlModelMaju(model, x, salah)
    larik p = tensorLarik(tensorSoftmax(keluar_, salah))
    tensorBersihkan()
    tensorRekam(benar)
    untuk t dalam calon { tensorBebas(t) }
    angka i = 0
    selama i < panjang(p) {
        jika p[i][kelas] >= ambang maka
            larik k = posisi[i]
            hasil = _dorong(hasil, [k[0], k[1], k[2], k[3], p[i][kelas]])
        akhir
        i += 1
    }
    kembali hasil
}

fungsi _vsMin(a, b) {
    jika a < b maka kembali a akhir
    kembali b
}

fungsi _vsMaks(a, b) {
    jika a > b maka kembali a akhir
    kembali b
}
