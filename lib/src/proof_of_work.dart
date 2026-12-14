import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Finds a nonce so that SHA-256 of `"$salt:$nonce"` starts with [bits] zero
/// bits. About 2^bits hashes on average: a few milliseconds on a phone at the
/// usual 12 bits, more for a device that keeps failing.
String solveProofOfWork(String salt, int bits) {
  for (var n = 0;; n++) {
    final nonce = n.toString();
    final hash = sha256.convert(utf8.encode('$salt:$nonce')).bytes;
    if (leadingZeroBits(hash) >= bits) return nonce;
  }
}

/// Runs [solveProofOfWork] off the UI thread where the platform allows it.
Future<String> solveProofOfWorkAsync(String salt, int bits) {
  if (kIsWeb) return Future(() => solveProofOfWork(salt, bits));
  return compute(_solve, (salt, bits));
}

String _solve((String, int) args) => solveProofOfWork(args.$1, args.$2);

@visibleForTesting
int leadingZeroBits(List<int> hash) {
  var count = 0;
  for (final byte in hash) {
    if (byte == 0) {
      count += 8;
      continue;
    }
    var b = byte;
    while (b & 0x80 == 0) {
      count++;
      b <<= 1;
    }
    break;
  }
  return count;
}
