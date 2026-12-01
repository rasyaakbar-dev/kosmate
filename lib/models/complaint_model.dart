import 'package:flutter/foundation.dart';

import '../core/utils/formatters.dart';
import '../core/utils/json_helpers.dart';
import 'room_model.dart';
import 'user_model.dart';

enum ComplaintCategory {
  maintenance,
  cleanliness,
  noise,
  security,
  other;

  static ComplaintCategory fromString(String value) {
    return ComplaintCategory.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => ComplaintCategory.other,
    );
  }

  String get displayName {
    switch (this) {
      case ComplaintCategory.maintenance:
        return 'Perbaikan';
      case ComplaintCategory.cleanliness:
        return 'Kebersihan';
      case ComplaintCategory.noise:
        return 'Kebisingan';
      case ComplaintCategory.security:
        return 'Keamanan';
      case ComplaintCategory.other:
        return 'Lainnya';
    }
  }
}

enum ComplaintPriority {
  low,
  medium,
  high,
  urgent;

  static ComplaintPriority fromString(String value) {
    return ComplaintPriority.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => ComplaintPriority.medium,
    );
  }

  String get displayName {
    switch (this) {
      case ComplaintPriority.low:
        return 'Rendah';
      case ComplaintPriority.medium:
        return 'Sedang';
      case ComplaintPriority.high:
        return 'Tinggi';
      case ComplaintPriority.urgent:
        return 'Darurat';
    }
  }
}

enum ComplaintStatus {
  pending,
  inProgress,
  resolved,
  rejected;

  static ComplaintStatus fromString(String value) {
    if (value.toLowerCase() == 'in_progress') return ComplaintStatus.inProgress;
    return ComplaintStatus.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => ComplaintStatus.pending,
    );
  }

  String get dbValue {
    switch (this) {
      case ComplaintStatus.inProgress:
        return 'in_progress';
      default:
        return name;
    }
  }

  String get displayName {
    switch (this) {
      case ComplaintStatus.pending:
        return 'Menunggu';
      case ComplaintStatus.inProgress:
        return 'Sedang Diproses';
      case ComplaintStatus.resolved:
        return 'Selesai';
      case ComplaintStatus.rejected:
        return 'Ditolak';
    }
  }
}

@immutable
class ComplaintModel {
  final int complaintId;
  final int userId;
  final int roomId;
  final ComplaintCategory category;
  final String title;
  final String description;
  final ComplaintPriority priority;
  final DateTime date;
  final String? response;
  final String? attachmentPath;
  final ComplaintStatus status;
  final DateTime? createdAt;
  final UserModel? user;
  final RoomModel? room;

  const ComplaintModel({
    required this.complaintId,
    required this.userId,
    required this.roomId,
    required this.category,
    required this.title,
    required this.description,
    required this.priority,
    required this.date,
    this.response,
    this.attachmentPath,
    required this.status,
    this.createdAt,
    this.user,
    this.room,
  });

  bool get canBeDeletedByTenant =>
      status == ComplaintStatus.pending || status == ComplaintStatus.rejected;

  factory ComplaintModel.fromJson(Map<String, dynamic> json) {
    return ComplaintModel(
      complaintId: parseIntField(json['complaint_id']),
      userId: parseIntField(json['user_id']),
      roomId: parseIntField(json['room_id']),
      category: ComplaintCategory.fromString(
        json['category'] as String? ?? 'other',
      ),
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      priority: ComplaintPriority.fromString(
        json['priority'] as String? ?? 'medium',
      ),
      date: json['date'] != null
          ? DateTime.tryParse(json['date'].toString()) ?? DateTime.now()
          : DateTime.now(),
      response: json['response'] as String?,
      attachmentPath: json['attachment_url'] as String?,
      status: ComplaintStatus.fromString(
        json['status'] as String? ?? 'pending',
      ),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      user: json['users'] != null && json['users'] is Map<String, dynamic>
          ? UserModel.fromJson(json['users'] as Map<String, dynamic>)
          : null,
      room: json['room'] != null && json['room'] is Map<String, dynamic>
          ? RoomModel.fromJson(json['room'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson({bool includeId = true}) {
    final map = <String, dynamic>{
      'user_id': userId,
      'room_id': roomId,
      'category': category.name,
      'title': title,
      'description': description,
      'priority': priority.name,
      'date': Formatters.toDateString(date),
      'response': response,
      'attachment_url': attachmentPath,
      'status': status.dbValue,
    };
    if (includeId) {
      map['complaint_id'] = complaintId;
    }
    return map;
  }

  ComplaintModel copyWith({
    int? complaintId,
    int? userId,
    int? roomId,
    ComplaintCategory? category,
    String? title,
    String? description,
    ComplaintPriority? priority,
    DateTime? date,
    String? response,
    String? attachmentPath,
    ComplaintStatus? status,
    DateTime? createdAt,
    UserModel? user,
    RoomModel? room,
  }) {
    return ComplaintModel(
      complaintId: complaintId ?? this.complaintId,
      userId: userId ?? this.userId,
      roomId: roomId ?? this.roomId,
      category: category ?? this.category,
      title: title ?? this.title,
      description: description ?? this.description,
      priority: priority ?? this.priority,
      date: date ?? this.date,
      response: response ?? this.response,
      attachmentPath: attachmentPath ?? this.attachmentPath,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      user: user ?? this.user,
      room: room ?? this.room,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ComplaintModel &&
        other.complaintId == complaintId &&
        other.userId == userId &&
        other.roomId == roomId &&
        other.category == category &&
        other.title == title &&
        other.description == description &&
        other.priority == priority &&
        other.date == date &&
        other.response == response &&
        other.attachmentPath == attachmentPath &&
        other.status == status &&
        other.createdAt == createdAt &&
        other.user == user &&
        other.room == room;
  }

  @override
  int get hashCode => Object.hash(
    complaintId,
    userId,
    roomId,
    category,
    title,
    description,
    priority,
    date,
    response,
    attachmentPath,
    status,
    createdAt,
    user,
    room,
  );
}
