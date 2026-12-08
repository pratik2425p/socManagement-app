// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

const _kPhoneKey = 'society_os_session_phone';

void saveSessionPhone(String phone) {
  html.window.localStorage[_kPhoneKey] = phone;
}

String? loadSessionPhone() {
  return html.window.localStorage[_kPhoneKey];
}

void clearSessionPhone() {
  html.window.localStorage.remove(_kPhoneKey);
}
