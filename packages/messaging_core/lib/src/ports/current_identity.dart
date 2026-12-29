/// Current account id. The app adapter owns the account repository.
abstract class CurrentIdentity {
  Future<String> currentCoreId();
}
