/// Logout in the live app waits for the account stream to become true.
/// After logout the stream emits false, and a late listener can miss that
/// event, so the wait never ends. Check the account after logout instead.
abstract class AccountSession {
  Future<void> logout();
  Future<bool> hasAccount();
}

Future<bool> logoutShouldOpenIntro(AccountSession session) async {
  await session.logout();
  return !(await session.hasAccount());
}
