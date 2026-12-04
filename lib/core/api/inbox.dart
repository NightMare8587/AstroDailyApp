/// One message in the bell: what was sent to this account, and where a tap on it goes.
class InboxItem {
  const InboxItem({required this.id, required this.title, required this.body, this.action, required this.at, required this.read});
  final int id;
  final String title, body;
  final String? action; // the click_action
  final DateTime at;
  final bool read;

  factory InboxItem.fromJson(Map<String, dynamic> j) => InboxItem(
        id: j['id'] as int,
        title: j['title'] as String,
        body: j['body'] as String,
        action: j['click_action'] as String?,
        at: DateTime.parse(j['created_at'] as String).toLocal(),
        read: j['read'] as bool? ?? false,
      );
}

class Inbox {
  const Inbox({required this.unread, required this.items});
  final int unread;
  final List<InboxItem> items;
  static const empty = Inbox(unread: 0, items: []);

  factory Inbox.fromJson(Map<String, dynamic> j) => Inbox(
        unread: j['unread'] as int? ?? 0,
        items: [for (final e in (j['items'] as List? ?? const [])) InboxItem.fromJson(e as Map<String, dynamic>)],
      );
}
