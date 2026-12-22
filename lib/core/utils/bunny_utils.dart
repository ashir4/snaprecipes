final RegExp _bunnyGuidRegex = RegExp(
  r'[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}',
);

/// Extracts a Bunny Stream video GUID [String] from any supported link format or raw ID.
/// Returns `null` if no valid GUID is found.
String? parseBunnyVideoId(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;

  final match = _bunnyGuidRegex.firstMatch(trimmed);
  if (match != null) {
    return match.group(0);
  }
  return null;
}
