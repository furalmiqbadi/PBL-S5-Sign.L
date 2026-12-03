import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Satu item yang dijual di toko.
class TokoItem {
  const TokoItem({
    required this.kode,
    required this.nama,
    required this.deskripsi,
    required this.harga,
    required this.ikon,
    this.kategori = 'Lainnya',
    this.jumlah = 1,
  });

  final String kode;
  final String nama;
  final String deskripsi;
  final int harga;
  final String ikon;
  final String kategori;

  /// Banyaknya efek yang didapat dari satu pembelian (mis. paket ×3).
  final int jumlah;

  factory TokoItem.fromRow(Map<String, dynamic> row) => TokoItem(
        kode: row['kode'].toString(),
        nama: (row['nama'] as String?) ?? 'Item',
        deskripsi: (row['deskripsi'] as String?) ?? '',
        harga: (row['harga'] as num?)?.toInt() ?? 0,
        ikon: (row['ikon'] as String?) ?? 'storefront',
        kategori: (row['kategori'] as String?) ?? 'Lainnya',
        jumlah: (row['jumlah'] as num?)?.toInt() ?? 1,
      );
}

/// Toko: katalog item dan pembelian memakai poin pengguna.
class TokoService {
  SupabaseClient get _client => Supabase.instance.client;

  Future<List<TokoItem>> fetchItems() async {
    try {
      final rows = await _client
          .from('toko_item')
          .select()
          .eq('aktif', true)
          .order('urutan', ascending: true);
      return rows.map(TokoItem.fromRow).toList();
    } on PostgrestException catch (e) {
      debugPrint('[Toko] Gagal memuat item: ${e.message}');
      throw Exception(
        'Toko belum siap. Jalankan supabase/migrations/20261203020000_toko.sql.',
      );
    }
  }

  /// Membeli satu item. Mengembalikan sisa poin.
  Future<int> beli(String kode) async {
    try {
      final hasil = await _client.rpc('beli_toko', params: {'p_kode': kode});
      return (hasil as num).toInt();
    } on PostgrestException catch (e) {
      final pesan = e.message.replaceFirst('Exception: ', '');
      debugPrint('[Toko] Gagal membeli $kode: $pesan');
      throw Exception(pesan);
    }
  }
}
