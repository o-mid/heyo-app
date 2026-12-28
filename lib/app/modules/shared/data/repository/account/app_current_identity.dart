import 'package:heyo/app/modules/shared/data/repository/account/account_repository.dart';
import 'package:messaging_core/messaging_core.dart';

class AppCurrentIdentity implements CurrentIdentity {
  AppCurrentIdentity(this._account);

  final AccountRepository _account;

  @override
  Future<String> currentCoreId() async {
    return (await _account.getUserAddress()) ?? '';
  }
}
