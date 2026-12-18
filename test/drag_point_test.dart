import 'package:flutter_test/flutter_test.dart';
import 'package:gate_captcha_flutter/gate_captcha_flutter.dart';

void main() {
  test('a drag point sends its vertical wobble; a keyboard step has none', () {
    expect(const DragPoint(12.5, 40, -1.5).toJson(), {'x': 12.5, 't': 40.0, 'y': -1.5});
    expect(const DragPoint(12.5, 40).toJson(), {'x': 12.5, 't': 40.0});
  });
}
