import 'package:flutter/foundation.dart';

import '../core/utils/json_helpers.dart';
import 'house_model.dart';

enum RoomStatus {
  available,
  occupied,
  maintenance,
  unavailable;

  static RoomStatus fromString(String value) {
    return RoomStatus.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => RoomStatus.available,
    );
  }

  String get displayName {
    switch (this) {
      case RoomStatus.available:
        return 'Tersedia';
      case RoomStatus.occupied:
        return 'Terisi';
      case RoomStatus.maintenance:
        return 'Dalam Perbaikan';
      case RoomStatus.unavailable:
        return 'Tidak Tersedia';
    }
  }

  String get label => displayName;
}

@immutable
class RoomModel {
  final int roomId;
  final int houseId;
  final String roomNumber;
  final String roomType;
  final double price;
  final String? facilities;
  final List<String> imageUrls;
  final RoomStatus status;
  final DateTime? createdAt;
  final HouseModel? house;

  const RoomModel({
    required this.roomId,
    required this.houseId,
    required this.roomNumber,
    required this.roomType,
    required this.price,
    this.facilities,
    this.imageUrls = const [],
    required this.status,
    this.createdAt,
    this.house,
  });

  factory RoomModel.fromJson(Map<String, dynamic> json) {
    List<String> parsedImages = [];
    if (json['image_urls'] != null) {
      if (json['image_urls'] is List) {
        parsedImages = (json['image_urls'] as List)
            .map((e) => e.toString())
            .toList();
      }
    }

    return RoomModel(
      roomId: parseIntField(json['room_id']),
      houseId: parseIntField(json['house_id']),
      roomNumber: json['room_number'] as String? ?? '',
      roomType: json['room_type'] as String? ?? '',
      price: json['price'] != null
          ? double.tryParse(json['price'].toString()) ?? 0.0
          : 0.0,
      facilities: json['facilities'] as String?,
      imageUrls: parsedImages,
      status: RoomStatus.fromString(json['status'] as String? ?? 'available'),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      house: json['house'] != null && json['house'] is Map<String, dynamic>
          ? HouseModel.fromJson(json['house'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson({bool includeId = true}) {
    final map = <String, dynamic>{
      'house_id': houseId,
      'room_number': roomNumber,
      'room_type': roomType,
      'price': price,
      'facilities': facilities,
      'image_urls': imageUrls,
      'status': status.name,
    };
    if (includeId) {
      map['room_id'] = roomId;
    }
    return map;
  }

  RoomModel copyWith({
    int? roomId,
    int? houseId,
    String? roomNumber,
    String? roomType,
    double? price,
    String? facilities,
    List<String>? imageUrls,
    RoomStatus? status,
    DateTime? createdAt,
    HouseModel? house,
  }) {
    return RoomModel(
      roomId: roomId ?? this.roomId,
      houseId: houseId ?? this.houseId,
      roomNumber: roomNumber ?? this.roomNumber,
      roomType: roomType ?? this.roomType,
      price: price ?? this.price,
      facilities: facilities ?? this.facilities,
      imageUrls: imageUrls ?? this.imageUrls,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      house: house ?? this.house,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RoomModel &&
        other.roomId == roomId &&
        other.houseId == houseId &&
        other.roomNumber == roomNumber &&
        other.roomType == roomType &&
        other.price == price &&
        other.facilities == facilities &&
        listEquals(other.imageUrls, imageUrls) &&
        other.status == status &&
        other.createdAt == createdAt &&
        other.house == house;
  }

  @override
  int get hashCode => Object.hash(
    roomId,
    houseId,
    roomNumber,
    roomType,
    price,
    facilities,
    Object.hashAll(imageUrls),
    status,
    createdAt,
    house,
  );
}
