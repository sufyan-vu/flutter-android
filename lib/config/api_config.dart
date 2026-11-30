class ApiConfig {
  // Physical Android device connected to the hospital Wi-Fi.
  // static const String baseUrl = 'http://192.168.137.253/api'; // Raheel WiFi
  static const String baseUrl = 'http://192.168.18.245/api'; // Home WiFi
  // static const String baseUrl = 'http://192.168.137.83/api'; // Sufyan - VU WiFi
  // static const String baseUrl = 'http://192.168.10.8/api'; // Sufyan - VU WiFi
  // static const String baseUrl = 'http://192.168.0.104/api';

  static const Duration timeout = Duration(seconds: 30);
}
