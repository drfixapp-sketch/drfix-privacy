class CurrencyGeoService {
  /// تحديد العملة الافتراضية دون طلب أي صلاحيات موقع جغرافي (GPS) حفاظاً على الخصوصية.
  static Future<String> getCurrencyBasedOnLocation(bool isRtl) async {
    return isRtl ? 'ريال سعودي' : 'SAR';
  }
}
