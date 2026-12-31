import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const dhruvPushChannel = MethodChannel('astrodaily/dhruv_push');

final dhruvPushChannelProvider = Provider<MethodChannel?>(
  (ref) => !kIsWeb && Platform.isAndroid ? dhruvPushChannel : null,
);

typedef DhruvPush = ({String conversationId, String type, String body});

DhruvPush? parseDhruvPush(Map<String, dynamic> data) {
  if (data['dhruv'] != '1' || data['click_action'] != 'dhruv') return null;
  final id = data['conversation_id'];
  final body = data['body'];
  if (id is! String || id.isEmpty || body is! String || body.isEmpty) {
    return null;
  }
  // Only reminder categories are analytics dimensions. Custom types are never logged.
  const reminderTypes = {
    'daily',
    'planet',
    'transit',
    'transit_soon',
    'worship',
    'birthday',
    'period',
    'moon_day',
    'moon_sign',
    'ask_guide',
    'week',
    'sleep',
    'tomorrow',
    'fast',
    'followup', // its body is not the chat text, and it never says what the event is
  };
  final type = data['type'];
  return (
    conversationId: id,
    body: body,
    type: reminderTypes.contains(type) ? type as String : 'other',
  );
}
