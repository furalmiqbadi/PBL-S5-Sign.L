# Folder `assets/ml/`

Model TFLite + daftar label untuk deteksi gestur BISINDO. Pipeline training:
`PembelajaranMesin_01_AbdulGhofurAlmiqbadi/notebooks/03_BISINDO_Statis_v3_ModelBaru.ipynb`.

## Berkas yang dipakai

| Berkas | Kelas | Dipakai untuk |
|---|---|---|
| `bisindo_alfabet.tflite` + `labels_bisindo_alfabet.txt` | A-Z (26) | target huruf |
| `bisindo_angka.tflite` + `labels_bisindo_angka.txt` | 0-10 (11) | target angka |
| `model.tflite` + `labels.txt` | lama | cadangan bila model baru belum ada |

Semua model menerima tensor `[1, 126]` (2 tangan x 21 titik x 3 koordinat) dan
mengeluarkan `[1, jumlah kelas]` berupa peluang. Normalisasi fitur harus sama
dengan `MlService._fiturLandmark`: kurangi wrist, bagi jarak maksimum tangan.

## Aturan pemasangan

1. Jalankan notebook v3 di Colab sampai sel ekspor selesai.
2. Pastikan `parity_max_diff` < `1e-3`.
3. Salin 4 berkas model baru ke folder ini (nama harus sama).
4. `flutter clean && flutter run`.

Jangan menaruh model hasil ekspor dengan `SELECT_TF_OPS`; `tflite_flutter`
hanya menjalankan builtin ops.
