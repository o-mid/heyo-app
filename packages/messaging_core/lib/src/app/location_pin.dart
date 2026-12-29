class LocationPin {
  LocationPin({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

/// A received pin uses the coordinates on the message.
/// Only the sender's own live share may follow the local GPS.
LocationPin locationPin({
  required double messageLat,
  required double messageLng,
  required bool isFromMe,
  required bool isLive,
  double? readerLat,
  double? readerLng,
}) {
  if (isLive && isFromMe && readerLat != null && readerLng != null) {
    return LocationPin(latitude: readerLat, longitude: readerLng);
  }
  return LocationPin(latitude: messageLat, longitude: messageLng);
}

/// The live map sets enableTracking, so a received pin follows the reader.
bool mapShouldTrackReader({required bool isFromMe, required bool isLive}) {
  return isFromMe && isLive;
}
