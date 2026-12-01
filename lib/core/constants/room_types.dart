class RoomTypes {
  static String displayName(String roomType) {
    switch (roomType.toLowerCase()) {
      case 'standard':
        return 'Standar';
      case 'deluxe':
        return 'Deluks';
      case 'studio':
        return 'Studio';
      case 'single':
        return 'Tunggal';
      default:
        return roomType;
    }
  }
}
