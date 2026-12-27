// Library/net.lp: HTTP dan TCP yang mudah dipakai di atas fungsi jaringan bawaan. Pakai dengan: pakai net

fungsi bukaKoneksi(host, port) {
    kembali sambung(host, port)
}

fungsi bukaKoneksiAman(host, port) {
    // Versi TLS dari bukaKoneksi().
    kembali tlsSambung(host, port)
}

fungsi kirimTeks(koneksi, isi) {
    kembali kirim(koneksi, isi)
}

fungsi terimaTeks(koneksi, maks) {
    kembali terima(koneksi, maks)
}

fungsi tutup(koneksi) {
    tutupKoneksi(koneksi)
    kembali benar
}

fungsi httpGet(url) {
    kembali ambil(url)
}

fungsi crawlSitus(url) {
    kembali telusuri(url)
}
