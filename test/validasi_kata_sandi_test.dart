import 'package:flutter_test/flutter_test.dart';
import 'package:sign_l/services/auth_service.dart';

void main() {
  group('validasiKataSandi', () {
    test('menolak kata sandi kurang dari 8 karakter', () {
      expect(AuthService.validasiKataSandi('Ab1'), 'Kata sandi minimal 8 karakter.');
    });

    test('menolak tanpa huruf besar', () {
      expect(
        AuthService.validasiKataSandi('qwerty123'),
        'Kata sandi harus memuat huruf besar.',
      );
    });

    test('menolak tanpa huruf kecil', () {
      expect(
        AuthService.validasiKataSandi('QWERTY123'),
        'Kata sandi harus memuat huruf kecil.',
      );
    });

    test('menolak tanpa angka', () {
      expect(
        AuthService.validasiKataSandi('Qwertyuiop'),
        'Kata sandi harus memuat angka.',
      );
    });

    test('menerima huruf besar, kecil, dan angka', () {
      expect(AuthService.validasiKataSandi('Qwerty123'), isNull);
    });
  });
}
