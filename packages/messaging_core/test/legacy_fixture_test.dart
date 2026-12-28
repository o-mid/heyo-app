import 'dart:convert';
import 'dart:io';

import 'package:messaging_core/messaging_core.dart';
import 'package:test/test.dart';

void main() {
  test('legacy text message JSON round-trips with the same keys', () async {
    final raw = await File('test/fixtures/legacy_text_message.json').readAsString();
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final message = messageFromJson(json);
    final roundTrip = messageFromJson(message.toJson());
    expect(roundTrip.messageId, 'legacy-msg-1');
    expect(roundTrip.chatId, 'legacy-chat-1');
    expect((roundTrip as TextMessageModel).text, 'hello from 2024 db');
    expect(message.toJson()['messageId'], json['messageId']);
    expect(message.toJson()['text'], json['text']);
  });
}