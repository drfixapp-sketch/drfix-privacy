import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dr_fix/data/models/motor_rewinding_card_model.dart';

/// خدمة التخزين المحلي لبطاقات لف المحركات الكهربائية (معزولة حسب معرف المستخدم).
class MotorRewindingStorageService {
  MotorRewindingStorageService._();

  static const String _baseKey = 'dr_fix_motor_rewinding_cards_v1';

  static String _resolveScope(String? uid) {
    if (uid != null && uid.trim().isNotEmpty) {
      if (uid.startsWith('GUEST_') || uid == 'GUEST_USER') return 'guest';
      return uid.trim();
    }
    if (Firebase.apps.isNotEmpty) {
      final current = FirebaseAuth.instance.currentUser?.uid;
      if (current != null && current.trim().isNotEmpty) {
        return current.trim();
      }
    }
    return 'guest';
  }

  static String _scopedKey(String? uid) => '${_baseKey}_${_resolveScope(uid)}';

  static Future<List<MotorRewindingCardModel>> loadCards({String? uid}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = _scopedKey(uid);
      final raw = prefs.getString(key);
      if (raw == null || raw.trim().isEmpty) {
        return [];
      }
      final list = MotorRewindingCardModel.decodeList(raw);
      list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return list;
    } catch (e) {
      debugPrint('Failed to load motor rewinding cards: $e');
      return [];
    }
  }

  static Future<void> saveCards(
    List<MotorRewindingCardModel> cards, {
    String? uid,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _scopedKey(uid),
        MotorRewindingCardModel.encodeList(cards),
      );
    } catch (e) {
      debugPrint('Failed to save motor rewinding cards: $e');
    }
  }

  static Future<List<MotorRewindingCardModel>> upsertCard(
    MotorRewindingCardModel card, {
    String? uid,
  }) async {
    final list = await loadCards(uid: uid);
    final idx = list.indexWhere((c) => c.id == card.id);
    if (idx >= 0) {
      list[idx] = card;
    } else {
      list.insert(0, card);
    }
    await saveCards(list, uid: uid);
    return list;
  }

  static Future<List<MotorRewindingCardModel>> deleteCard(
    String cardId, {
    String? uid,
  }) async {
    final list = await loadCards(uid: uid);
    list.removeWhere((c) => c.id == cardId);
    await saveCards(list, uid: uid);
    return list;
  }

  static Future<void> clearCards({String? uid}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_scopedKey(uid));
    } catch (e) {
      debugPrint('Failed to clear motor rewinding cards: $e');
    }
  }
}
