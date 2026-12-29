import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

void main() {
  test('a failed session is removed and cannot send', () {
    final table = LiveConnectionTable();
    table.open(
      connectionId: '1001',
      remoteCoreId: 'peer',
      createdAtMs: 1,
    );
    expect(table.canSend('1001'), isTrue);

    table.markFailed('1001');
    expect(table.canSend('1001'), isFalse);
    expect(table.isLive(table.latestFor('peer'), 2), isFalse);

    table.remove('1001');
    expect(table.connections.containsKey('1001'), isFalse);
    expect(table.latestFor('peer'), isNull);
    expect(table.canSend('1001'), isFalse);
  });

  test('a closed session is gone before a later send looks it up', () {
    final table = LiveConnectionTable();
    table.open(
      connectionId: '2002',
      remoteCoreId: 'peer',
      createdAtMs: 1,
    );
    table.remove('2002');
    table.open(
      connectionId: '3003',
      remoteCoreId: 'peer',
      createdAtMs: 2,
    );

    expect(table.canSend('2002'), isFalse);
    expect(table.canSend('3003'), isTrue);
    expect(table.latestFor('peer')!.connectionId, '3003');
  });
}
