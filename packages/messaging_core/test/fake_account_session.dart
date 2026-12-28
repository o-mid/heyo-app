import 'package:messaging_core/messaging_core.dart';

class FakeAccountSession implements AccountSession {
  FakeAccountSession({required this.loggedIn});

  bool loggedIn;

  @override
  Future<void> logout() async {
    loggedIn = false;
  }

  @override
  Future<bool> hasAccount() async => loggedIn;
}
