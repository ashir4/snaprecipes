/// Configuration and URL helpers for Bunny Stream CDN.
const String bunnyCdnHostname = "vz-30c5cc09-a0a.b-cdn.net";

/// Returns the full HLS playlist (.m3u8) URL for a given Bunny video [id].
String bunnyHlsUrl(String id) => "https://$bunnyCdnHostname/$id/playlist.m3u8";

/// Returns the thumbnail image URL for a given Bunny video [id].
String bunnyThumbnailUrl(String id) => "https://$bunnyCdnHostname/$id/thumbnail.jpg";
