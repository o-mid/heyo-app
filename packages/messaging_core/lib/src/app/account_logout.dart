/// Logout in the live app waits for the account stream to become true.
/// After logout the stream emits false, and a late listener can miss that
/// event, so the wait never ends. Check the account after logout instead.
class FakeAccountSession {
  FakeAccountSession({required this.loggedIn});

  bool loggedIn;

  Future<void> logout() async {
    loggedIn = false;
  }

  Future<bool> hasAccount() async => loggedIn;
}

Future<bool> logoutShouldOpenIntro(FakeAccountSession session) async {
  await session.logout();
  return !(await session.hasAccount());
}
