import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/chat.dart';

/// A request for the shell to uncover Dhruv and attach a screen's context.
final dhruvTopicRequestProvider =
    NotifierProvider.autoDispose<DhruvTopicRequest, AskTopic?>(
      DhruvTopicRequest.new,
    );

class DhruvTopicRequest extends Notifier<AskTopic?> {
  @override
  AskTopic? build() => null;

  void set(AskTopic? topic) => state = topic;
}

void openDhruvTopic(BuildContext context, AskTopic topic) {
  ProviderScope.containerOf(
    context,
    listen: false,
  ).read(dhruvTopicRequestProvider.notifier).set(topic);
}
