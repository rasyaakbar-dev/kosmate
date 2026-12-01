/// Converts technical errors into concise Indonesian messages suitable for UI.
/// Unknown backend details are intentionally not exposed to end users.
String userFacingError(Object error) {
  final message = error.toString().toLowerCase();

  if (message.contains('invalid login credentials') ||
      message.contains('invalid_credentials')) {
    return 'Email atau kata sandi tidak valid.';
  }
  if (message.contains('email not confirmed')) {
    return 'Silakan konfirmasi alamat email Anda terlebih dahulu.';
  }
  if (message.contains('user already registered') ||
      message.contains('already registered')) {
    return 'Alamat email tersebut sudah terdaftar.';
  }
  if (message.contains('network') || message.contains('socketexception')) {
    return 'Koneksi internet bermasalah. Periksa koneksi Anda dan coba lagi.';
  }
  if (message.contains('timeout')) {
    return 'Permintaan membutuhkan waktu terlalu lama. Silakan coba lagi.';
  }
  if (message.contains('permission denied') ||
      message.contains('row-level security')) {
    return 'Anda tidak memiliki izin untuk melakukan tindakan ini.';
  }
  if (message.contains('duplicate_room_number')) {
    return 'Nomor kamar tersebut sudah digunakan di rumah kos ini.';
  }

  return 'Terjadi kesalahan. Silakan coba lagi.';
}
