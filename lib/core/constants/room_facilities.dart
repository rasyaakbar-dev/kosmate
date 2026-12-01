import 'package:flutter/material.dart';

class RoomFacilities {
  static const options = [
    'Tempat Tidur Single',
    'Wardrobe',
    'Meja Belajar',
    'Chair',
    'Air Conditioning',
    'Fan',
    'Kamar Mandi Dalam',
    'Kamar Mandi Bersama',
    'Pemanas Air',
    'Wi-Fi',
    'Television',
    'Refrigerator',
    'Akses Dapur',
    'Akses Area Cuci',
    'Parking',
  ];
  static const _legacyLabels = {
    'single bed': 'Single Bed',
    'private bathroom': 'Private Bathroom',
  };

  /// Indonesian display text while retaining the English values stored in the
  /// database for backwards compatibility.
  static String displayName(String facility) {
    switch (facility.toLowerCase()) {
      case 'tempat tidur single':
      case 'single bed':
        return 'Tempat Tidur Tunggal';
      case 'wardrobe':
        return 'Lemari Pakaian';
      case 'meja belajar':
        return 'Meja Belajar';
      case 'chair':
        return 'Kursi';
      case 'air conditioning':
      case 'AC':
        return 'AC';
      case 'fan':
        return 'Kipas Angin';
      case 'kamar mandi dalam':
      case 'private bathroom':
        return 'Kamar Mandi Dalam';
      case 'kamar mandi bersama':
        return 'Kamar Mandi Bersama';
      case 'pemanas air':
        return 'Pemanas Air';
      case 'wi-fi':
        return 'Wi-Fi';
      case 'television':
        return 'Televisi';
      case 'refrigerator':
        return 'Kulkas';
      case 'akses dapur':
        return 'Akses Dapur';
      case 'akses area cuci':
        return 'Akses Area Cuci';
      case 'parking':
        return 'Area Parkir';
      default:
        return facility;
    }
  }

  static const _icons = {
    'Tempat Tidur Single': Icons.bed_outlined,
    'wardrobe': Icons.door_sliding_outlined,
    'Meja Belajar': Icons.desk_outlined,
    'chair': Icons.chair_outlined,
    'AC': Icons.ac_unit,
    'fan': Icons.toys,
    'Kamar Mandi Dalam': Icons.shower_outlined,
    'Kamar Mandi Bersama': Icons.shower_outlined,
    'Pemanas Air': Icons.hot_tub_outlined,
    'wi-fi': Icons.wifi,
    'television': Icons.tv_outlined,
    'refrigerator': Icons.kitchen_outlined,
    'Akses Dapur': Icons.kitchen_outlined,
    'Akses Area Cuci': Icons.local_laundry_service_outlined,
    'parking': Icons.local_parking_outlined,
  };

  static List<String> parse(String? value) {
    if (value == null || value.trim().isEmpty) return const [];

    final facilities = <String>[];
    final seen = <String>{};
    for (final item in value.split(RegExp(r'[,;\n]'))) {
      final trimmed = item.trim();
      if (trimmed.isEmpty || !seen.add(trimmed.toLowerCase())) continue;

      final known = options.where(
        (option) => option.toLowerCase() == trimmed.toLowerCase(),
      );
      facilities.add(
        known.isNotEmpty
            ? known.first
            : _legacyLabels[trimmed.toLowerCase()] ?? trimmed,
      );
    }
    return facilities;
  }

  static IconData iconFor(String facility) =>
      _icons[facility.toLowerCase()] ?? Icons.check_circle_outline;
}
