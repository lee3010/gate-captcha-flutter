import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gate_captcha_flutter/src/proof_of_work.dart';

void main() {
  test('counts leading zero bits across bytes', () {
    expect(leadingZeroBits([0x00, 0x00, 0xFF]), 16);
    expect(leadingZeroBits([0x00, 0x10]), 11);
    expect(leadingZeroBits([0x80]), 0);
    expect(leadingZeroBits([0x01]), 7);
  });

  test('finds a nonce the server will accept', () {
    const salt = 'abc123';
    final nonce = solveProofOfWork(salt, 12);
    final hash = sha256.convert(utf8.encode('$salt:$nonce')).bytes;
    expect(leadingZeroBits(hash), greaterThanOrEqualTo(12));
    expect(nonce.length, lessThanOrEqualTo(32));
  });

  test('solves off the UI thread', () async {
    final nonce = await solveProofOfWorkAsync('xyz', 10);
    final hash = sha256.convert(utf8.encode('xyz:$nonce')).bytes;
    expect(leadingZeroBits(hash), greaterThanOrEqualTo(10));
  });
}
