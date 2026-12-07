import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart';

/// A 2-letter ISO country, cached for this app session.
class CountryHit {
  const CountryHit(this.code, this.name);
  final String code;
  final String name;
}

CountryHit? _session;

/// IP lookup, then timezone or SIM, then the device region.
/// Never invents US when those sources are missing.
Future<CountryHit?> detectPlayerCountry() async {
  final cached = _session;
  if (cached != null) return cached;
  final code = await _ipCountry() ?? await _deviceCountry();
  if (code == null) return null;
  final hit = CountryHit(code, countryNameFor(code));
  _session = hit;
  return hit;
}

Future<String?> _ipCountry() async {
  final deadline = DateTime.now().add(const Duration(seconds: 3));
  for (final load in [_countryIs, _ipApi]) {
    final left = deadline.difference(DateTime.now());
    if (left <= Duration.zero) break;
    try {
      final code = await load().timeout(left);
      if (code != null) return code;
    } catch (_) {}
  }
  return null;
}

Future<String?> _countryIs() async {
  final body = await _httpGet('https://api.country.is/');
  final json = jsonDecode(body);
  if (json is Map) return _iso('${json['country']}');
  return null;
}

Future<String?> _ipApi() async {
  final body = await _httpGet('https://ipapi.co/country/');
  return _iso(body.trim());
}

Future<String> _httpGet(String url) async {
  final client = HttpClient();
  try {
    client.connectionTimeout = const Duration(seconds: 3);
    final req = await client.getUrl(Uri.parse(url));
    req.headers.set(HttpHeaders.userAgentHeader, 'Sketchmate');
    final res = await req.close();
    return await res.transform(utf8.decoder).join();
  } finally {
    client.close(force: true);
  }
}

Future<String?> _deviceCountry() async {
  final hints = await _regionHints();
  final tz = countryFromTimeZone(hints.timezone) ??
      countryFromTimeZone(DateTime.now().timeZoneName);
  if (tz != null) return tz;
  final sim = _iso(hints.sim);
  if (sim != null) return sim;
  final net = _iso(hints.network);
  if (net != null) return net;
  return _iso(PlatformDispatcher.instance.locale.countryCode ?? '');
}

const _regionChannel = MethodChannel('sketchmate/region');

Future<({String timezone, String sim, String network})> _regionHints() async {
  try {
    final raw = await _regionChannel
        .invokeMethod<Object>('hints')
        .timeout(const Duration(seconds: 2));
    final m = raw is Map ? raw : const {};
    return (
      timezone: '${m['timezone'] ?? ''}',
      sim: '${m['sim'] ?? ''}',
      network: '${m['network'] ?? ''}',
    );
  } catch (_) {
    return (timezone: '', sim: '', network: '');
  }
}

String? _iso(String raw) {
  final c = raw.trim().toUpperCase();
  if (c.length != 2) return null;
  final a = c.codeUnitAt(0);
  final b = c.codeUnitAt(1);
  if (a < 65 || a > 90 || b < 65 || b > 90) return null;
  return c;
}

/// IANA id, a display name, or an unambiguous abbreviation. Null if unknown.
String? countryFromTimeZone(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  final direct = _tz[s];
  if (direct != null) return direct;
  final low = s.toLowerCase();
  if (low.contains('karachi') || low.contains('pakistan')) return 'PK';
  return _abbr[s.toUpperCase()];
}

String countryNameFor(String code) =>
    _names[code.toUpperCase()] ?? code.toUpperCase();

const _abbr = {
  'PKT': 'PK',
  'PKST': 'PK',
};

const _tz = {
  'Asia/Karachi': 'PK',
  'Asia/Kolkata': 'IN',
  'Asia/Calcutta': 'IN',
  'Asia/Dhaka': 'BD',
  'Asia/Kathmandu': 'NP',
  'Asia/Colombo': 'LK',
  'Asia/Kabul': 'AF',
  'Asia/Dubai': 'AE',
  'Asia/Muscat': 'OM',
  'Asia/Qatar': 'QA',
  'Asia/Bahrain': 'BH',
  'Asia/Kuwait': 'KW',
  'Asia/Riyadh': 'SA',
  'Asia/Aden': 'YE',
  'Asia/Baghdad': 'IQ',
  'Asia/Tehran': 'IR',
  'Asia/Amman': 'JO',
  'Asia/Beirut': 'LB',
  'Asia/Damascus': 'SY',
  'Asia/Jerusalem': 'IL',
  'Asia/Gaza': 'PS',
  'Asia/Hebron': 'PS',
  'Asia/Nicosia': 'CY',
  'Asia/Istanbul': 'TR',
  'Europe/Istanbul': 'TR',
  'Asia/Tashkent': 'UZ',
  'Asia/Samarkand': 'UZ',
  'Asia/Almaty': 'KZ',
  'Asia/Aqtobe': 'KZ',
  'Asia/Bishkek': 'KG',
  'Asia/Dushanbe': 'TJ',
  'Asia/Ashgabat': 'TM',
  'Asia/Tbilisi': 'GE',
  'Asia/Yerevan': 'AM',
  'Asia/Baku': 'AZ',
  'Asia/Yangon': 'MM',
  'Asia/Bangkok': 'TH',
  'Asia/Ho_Chi_Minh': 'VN',
  'Asia/Saigon': 'VN',
  'Asia/Phnom_Penh': 'KH',
  'Asia/Vientiane': 'LA',
  'Asia/Jakarta': 'ID',
  'Asia/Makassar': 'ID',
  'Asia/Jayapura': 'ID',
  'Asia/Singapore': 'SG',
  'Asia/Kuala_Lumpur': 'MY',
  'Asia/Brunei': 'BN',
  'Asia/Manila': 'PH',
  'Asia/Shanghai': 'CN',
  'Asia/Urumqi': 'CN',
  'Asia/Hong_Kong': 'HK',
  'Asia/Macau': 'MO',
  'Asia/Taipei': 'TW',
  'Asia/Tokyo': 'JP',
  'Asia/Seoul': 'KR',
  'Asia/Pyongyang': 'KP',
  'Asia/Ulaanbaatar': 'MN',
  'Europe/London': 'GB',
  'Europe/Dublin': 'IE',
  'Europe/Lisbon': 'PT',
  'Europe/Madrid': 'ES',
  'Europe/Paris': 'FR',
  'Europe/Brussels': 'BE',
  'Europe/Amsterdam': 'NL',
  'Europe/Berlin': 'DE',
  'Europe/Rome': 'IT',
  'Europe/Zurich': 'CH',
  'Europe/Vienna': 'AT',
  'Europe/Prague': 'CZ',
  'Europe/Warsaw': 'PL',
  'Europe/Stockholm': 'SE',
  'Europe/Oslo': 'NO',
  'Europe/Copenhagen': 'DK',
  'Europe/Helsinki': 'FI',
  'Europe/Athens': 'GR',
  'Europe/Bucharest': 'RO',
  'Europe/Sofia': 'BG',
  'Europe/Budapest': 'HU',
  'Europe/Kyiv': 'UA',
  'Europe/Moscow': 'RU',
  'Asia/Yekaterinburg': 'RU',
  'Asia/Novosibirsk': 'RU',
  'Asia/Vladivostok': 'RU',
  'Europe/Belgrade': 'RS',
  'Europe/Zagreb': 'HR',
  'Africa/Cairo': 'EG',
  'Africa/Johannesburg': 'ZA',
  'Africa/Lagos': 'NG',
  'Africa/Nairobi': 'KE',
  'Africa/Casablanca': 'MA',
  'Africa/Algiers': 'DZ',
  'Africa/Tunis': 'TN',
  'Africa/Accra': 'GH',
  'Africa/Addis_Ababa': 'ET',
  'Africa/Khartoum': 'SD',
  'America/New_York': 'US',
  'America/Chicago': 'US',
  'America/Denver': 'US',
  'America/Los_Angeles': 'US',
  'America/Phoenix': 'US',
  'America/Anchorage': 'US',
  'Pacific/Honolulu': 'US',
  'America/Toronto': 'CA',
  'America/Vancouver': 'CA',
  'America/Mexico_City': 'MX',
  'America/Sao_Paulo': 'BR',
  'America/Argentina/Buenos_Aires': 'AR',
  'America/Bogota': 'CO',
  'America/Lima': 'PE',
  'America/Santiago': 'CL',
  'America/Caracas': 'VE',
  'Australia/Sydney': 'AU',
  'Australia/Melbourne': 'AU',
  'Australia/Perth': 'AU',
  'Pacific/Auckland': 'NZ',
};

const _names = {
  'AE': 'United Arab Emirates',
  'AF': 'Afghanistan',
  'AR': 'Argentina',
  'AT': 'Austria',
  'AU': 'Australia',
  'AZ': 'Azerbaijan',
  'BD': 'Bangladesh',
  'BE': 'Belgium',
  'BG': 'Bulgaria',
  'BH': 'Bahrain',
  'BN': 'Brunei',
  'BR': 'Brazil',
  'CA': 'Canada',
  'CH': 'Switzerland',
  'CL': 'Chile',
  'CN': 'China',
  'CO': 'Colombia',
  'CY': 'Cyprus',
  'CZ': 'Czechia',
  'DE': 'Germany',
  'DK': 'Denmark',
  'DZ': 'Algeria',
  'EG': 'Egypt',
  'ES': 'Spain',
  'ET': 'Ethiopia',
  'FI': 'Finland',
  'FR': 'France',
  'GB': 'United Kingdom',
  'GH': 'Ghana',
  'GR': 'Greece',
  'HK': 'Hong Kong',
  'HR': 'Croatia',
  'HU': 'Hungary',
  'ID': 'Indonesia',
  'IE': 'Ireland',
  'IL': 'Israel',
  'IN': 'India',
  'IQ': 'Iraq',
  'IR': 'Iran',
  'IT': 'Italy',
  'JO': 'Jordan',
  'JP': 'Japan',
  'KE': 'Kenya',
  'KG': 'Kyrgyzstan',
  'KH': 'Cambodia',
  'KP': 'North Korea',
  'KR': 'South Korea',
  'KW': 'Kuwait',
  'KZ': 'Kazakhstan',
  'LA': 'Laos',
  'LB': 'Lebanon',
  'LK': 'Sri Lanka',
  'MA': 'Morocco',
  'MM': 'Myanmar',
  'MN': 'Mongolia',
  'MO': 'Macau',
  'MX': 'Mexico',
  'MY': 'Malaysia',
  'NG': 'Nigeria',
  'NL': 'Netherlands',
  'NO': 'Norway',
  'NP': 'Nepal',
  'NZ': 'New Zealand',
  'OM': 'Oman',
  'PE': 'Peru',
  'PH': 'Philippines',
  'PK': 'Pakistan',
  'PL': 'Poland',
  'PS': 'Palestine',
  'PT': 'Portugal',
  'QA': 'Qatar',
  'RO': 'Romania',
  'RS': 'Serbia',
  'RU': 'Russia',
  'SA': 'Saudi Arabia',
  'SD': 'Sudan',
  'SE': 'Sweden',
  'SG': 'Singapore',
  'SY': 'Syria',
  'TH': 'Thailand',
  'TJ': 'Tajikistan',
  'TM': 'Turkmenistan',
  'TN': 'Tunisia',
  'TR': 'Turkey',
  'TW': 'Taiwan',
  'UA': 'Ukraine',
  'US': 'United States',
  'UZ': 'Uzbekistan',
  'VE': 'Venezuela',
  'VN': 'Vietnam',
  'YE': 'Yemen',
  'ZA': 'South Africa',
};
