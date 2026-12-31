import 'package:astrodaily/core/api/api_client.dart';
import 'package:astrodaily/core/state/dhruv_seen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late int calls;
  late int? status;
  late DhruvSeen seen;
  late bool someone;

  setUp(() {
    now = DateTime(2027, 1, 1, 9);
    calls = 0;
    status = null;
    someone = true;
    seen = DhruvSeen(() async {
      if (!someone) return false;
      calls++;
      if (status case final s?) throw ApiException('status', status: s == 0 ? null : s);
      return true;
    }, () => now);
  });

  Future<void> wait(WidgetTester tester, int seconds) {
    now = now.add(Duration(seconds: seconds));
    return tester.pump(Duration(seconds: seconds));
  }

  testWidgets('one call a minute; an opening inside the minute is reported when it ends', (tester) async {
    seen.opened();
    seen.opened(); // the same opening, noticed twice
    await wait(tester, 20);
    expect(calls, 1);
    seen.opened();
    seen.opened();
    await wait(tester, 39);
    expect(calls, 1);
    await wait(tester, 1);
    expect(calls, 2);
    await wait(tester, 300);
    expect(calls, 2);
    seen.opened();
    expect(calls, 3);
  });

  testWidgets('an opening with nobody to report does not use up the minute', (tester) async {
    someone = false;
    seen.opened();
    await wait(tester, 1);
    someone = true;
    seen.opened();
    expect(calls, 1);
    await wait(tester, 10);
    seen.opened();
    expect(calls, 1); // a call that was sent does
    seen.dispose();
  });

  testWidgets('a failure is silent, not repeated by itself, and the next opening tries again', (tester) async {
    status = 0;
    seen.opened();
    await wait(tester, 10);
    expect(calls, 1);
    status = null;
    seen.opened();
    await wait(tester, 120);
    expect(calls, 2);
  });

  testWidgets('a server without it is not asked more than once a minute, and nothing runs after dispose', (tester) async {
    status = 404;
    seen.opened();
    await wait(tester, 10);
    seen.opened();
    expect(calls, 1);
    seen.dispose();
    await wait(tester, 120);
    expect(calls, 1);
  });
}
