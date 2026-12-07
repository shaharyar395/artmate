import 'package:flutter_test/flutter_test.dart';

import 'package:draw_together/dt/dt_session.dart';

void main() {
  test('chat filter keeps normal text and limits length', () {
    expect(cleanChat('  Hi   there! '), 'Hi there!');
    expect(cleanChat('a' * 200).length, lessThanOrEqualTo(80));
  });

  test('chat filter hides links', () {
    expect(cleanChat('see www.example.com now').contains('www'), isFalse);
  });
}
