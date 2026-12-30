// WHAT THIS FILE IS FOR
// Saves small pieces of text on the device so that recipes and lists are still
// there after the app is closed. The rest of the app only knows `LocalStore`,
// so tests can use the simple in-memory version instead of a real database.

import 'package:flutter/foundation.dart'; // gives us debugPrint
import 'package:hive_ce_flutter/hive_ce_flutter.dart'; // the Hive database

/// The two things any storage must be able to do.
abstract class LocalStore {
  String? read(String key); // returns null when nothing was saved yet
  Future<void> write(String key, String value); // adds or replaces a value
}

/// Real storage: a Hive "box", which works like a dictionary kept on disk.
class HiveStore implements LocalStore {
  HiveStore._(this._box); // private constructor; use HiveStore.open() instead

  final Box<String> _box; // keys and values are both text

  /// Opens the database. It is async because reading the disk takes time.
  static Future<HiveStore> open() async {
    await Hive.initFlutter(); // picks the right folder on each platform
    return HiveStore._(await Hive.openBox<String>('snapchef'));
  }

  @override
  String? read(String key) => _box.get(key); // instant: the box is in memory

  @override
  Future<void> write(String key, String value) async {
    try {
      await _box.put(key, value);
    } catch (e) {
      // For example, the disk is full. Keep the app usable and log the reason.
      debugPrint('Could not save "$key": $e');
    }
  }
}

/// Temporary storage, forgotten when the app closes. Used in tests, and as a
/// backup when the real database cannot be opened.
class MemoryStore implements LocalStore {
  final Map<String, String> _values = {};

  @override
  String? read(String key) => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;
}
