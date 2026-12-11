/// Aturan validasi input untuk modul autentikasi dan profil pengguna.
/// Memisahkan logika validasi murni dari komponen UI untuk menghindari duplikasi kode.
class ValidationRules {
  const ValidationRules._();

  /// Validasi nama pengguna (wajib diisi, non-empty setelah di-trim).
  static String? validateName(
    String? value, {
    String emptyMessage = 'Nama wajib diisi',
  }) {
    if (value == null || value.trim().isEmpty) {
      return emptyMessage;
    }
    return null;
  }

  static final RegExp _emailPattern = RegExp(
    r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$',
  );
  static final RegExp _phoneAllowedPattern = RegExp(r'^[0-9+\-\s()]+$');
  static final RegExp _nonDigitPattern = RegExp(r'\D');

  /// Validasi email (wajib diisi, sesuai format standar user@domain.tld).
  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email wajib diisi';
    }
    final trimmed = value.trim();
    if (!_emailPattern.hasMatch(trimmed) || trimmed.contains('..')) {
      return 'Format email tidak valid';
    }
    return null;
  }

  /// Validasi nomor telepon / WhatsApp (wajib diisi, hanya digit/simbol telepon valid, batas panjang digit).
  static String? validatePhone(
    String? value, {
    int minLength = 0,
    String emptyMessage = 'Nomor HP wajib diisi',
    String shortMessage = 'Nomor HP terlalu pendek',
  }) {
    if (value == null || value.trim().isEmpty) {
      return emptyMessage;
    }
    final trimmed = value.trim();
    if (!_phoneAllowedPattern.hasMatch(trimmed)) {
      return 'Nomor HP hanya boleh berisi angka';
    }
    final digitsOnly = trimmed.replaceAll(_nonDigitPattern, '');
    if (digitsOnly.isEmpty) {
      return 'Nomor HP hanya boleh berisi angka';
    }
    if (minLength > 0 && digitsOnly.length < minLength) {
      return shortMessage;
    }
    return null;
  }

  /// Validasi kata sandi (wajib diisi, tanpa spasi awal/akhir, minimal 6 karakter).
  static String? validatePassword(
    String? value, {
    int minLength = 6,
    String emptyMessage = 'Kata sandi wajib diisi',
  }) {
    if (value == null || value.trim().isEmpty) {
      return emptyMessage;
    }
    if (value != value.trim()) {
      return 'Kata sandi tidak boleh diawali atau diakhiri spasi';
    }
    if (value.length < minLength) {
      return 'Kata sandi minimal $minLength karakter';
    }
    return null;
  }

  /// Validasi konfirmasi kata sandi (harus cocok dengan kata sandi utama).
  static String? validateConfirmPassword(
    String? confirmValue,
    String originalPassword,
  ) {
    if (confirmValue != originalPassword) {
      return 'Konfirmasi kata sandi tidak cocok';
    }
    return null;
  }

  /// Validasi umum field wajib diisi.
  static String? validateRequired(
    String? value, {
    String message = 'Wajib diisi',
  }) {
    if (value == null || value.trim().isEmpty) {
      return message;
    }
    return null;
  }
}
