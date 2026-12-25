import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:dr_fix/data/models/feedback_model.dart';
import 'package:dr_fix/presentation/providers/auth_provider.dart';
import 'package:dr_fix/presentation/widgets/notification_helper.dart';

/// 📡 خدمة إرسال الملاحظات والدعم الفني (Feedback & Support Service)
/// تدعم عزل التذاكر حسب المستخدم، التخزين المحلي عند انقطاع الاتصال، والبث الحي لتذاكر المستخدم فقط.
class FeedbackService extends StateNotifier<List<FeedbackModel>> {
  final String? uid;
  final bool isGuest;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _ticketSub;

  FeedbackService({this.uid, this.isGuest = true}) : super([]) {
    _loadFeedbacks();
  }

  String get _storageKey => storageKeyForUser(uid);

  static String storageKeyForUser(String? uid) {
    final safeUid = (uid == null || uid.trim().isEmpty) ? 'guest' : uid.trim();
    return 'cached_user_feedbacks_$safeUid';
  }

  static Future<void> clearLocalCacheForUser(String? uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(storageKeyForUser(uid));
      await prefs.remove('cached_user_feedbacks'); // تنظيف المفتاح القديم غير المعزول
    } catch (e) {
      debugPrint('Feedback Cache Clear Error: $e');
    }
  }

  @override
  void dispose() {
    _ticketSub?.cancel();
    super.dispose();
  }

  /// تحميل الملاحظات المخزنة محلياً للمستخدم الحالي + بث حي لتذاكره فقط من Firestore
  Future<void> _loadFeedbacks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? jsonStr = prefs.getString(_storageKey);
      if (jsonStr != null) {
        final List<dynamic> list = json.decode(jsonStr);
        final feedbacks = list.map((item) => FeedbackModel.fromMap(item)).toList();
        if (mounted) state = feedbacks;
      }
    } catch (e) {
      debugPrint('Feedback Cache Load Error: $e');
    }

    if (!isGuest && uid != null && uid!.isNotEmpty && Firebase.apps.isNotEmpty) {
      final authUid = FirebaseAuth.instance.currentUser?.uid;
      if (authUid == null || authUid != uid) return;

      try {
        _ticketSub?.cancel();
        _ticketSub = FirebaseFirestore.instance
            .collection('support_tickets')
            .where('userId', isEqualTo: uid)
            .snapshots()
            .listen(
          (snap) {
            final loaded = snap.docs
                .map((doc) => FeedbackModel.fromFirestore(doc))
                .toList()
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

            // الحفاظ على أي تذاكر محلية غير مزامنة بعد
            final unsyncedLocal = state.where((t) => !t.isSynced).toList();
            final merged = <FeedbackModel>[
              ...unsyncedLocal,
              ...loaded.where((c) => !unsyncedLocal.any((u) => u.id == c.id)),
            ];
            if (mounted) {
              state = merged;
              _saveFeedbacks();
            }
          },
          onError: (e) {
            debugPrint('Firestore listen support_tickets error: $e');
          },
        );
      } catch (e) {
        debugPrint('Firestore load support_tickets error: $e');
      }
    }
  }

  /// حفظ الملاحظات محلياً للمستخدم الحالي
  Future<void> _saveFeedbacks() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String jsonStr = json.encode(state.map((item) => item.toMap()).toList());
      await prefs.setString(_storageKey, jsonStr);
    } catch (e) {
      debugPrint('Feedback Cache Save Error: $e');
    }
  }

  /// 📤 تقديم تذكرة دعم جديدة
  Future<bool> submitFeedback({
    required String type,
    required String title,
    required String message,
    String? email,
  }) async {
    final activeUid = (!isGuest && Firebase.apps.isNotEmpty)
        ? (FirebaseAuth.instance.currentUser?.uid ?? uid)
        : uid;
    final refCode = 'TKT-${1000 + Random().nextInt(9000)}';
    final bool canSyncCloud =
        !isGuest && activeUid != null && activeUid.isNotEmpty && Firebase.apps.isNotEmpty;

    final newFeedback = FeedbackModel(
      id: 'FB-${DateTime.now().millisecondsSinceEpoch}',
      userId: activeUid,
      refCode: refCode,
      feedbackType: type,
      title: title,
      message: message,
      contactEmail: email,
      createdAt: DateTime.now(),
      isSynced: !canSyncCloud ? false : true,
      status: 'open',
    );

    if (canSyncCloud) {
      try {
        await FirebaseFirestore.instance
            .collection('support_tickets')
            .doc(newFeedback.id)
            .set(newFeedback.toMap());
      } catch (e) {
        debugPrint('Firestore submit support_tickets error: $e');
        final queued = newFeedback.copyWith(isSynced: false);
        state = [queued, ...state];
        await _saveFeedbacks();
        return false;
      }
    }

    state = [newFeedback, ...state];
    await _saveFeedbacks();
    return canSyncCloud;
  }

  /// ✉️ إرسال رد من الأدمن على التذكرة
  Future<bool> replyToFeedback({
    required String feedbackId,
    required String replyMessage,
    String? status,
  }) async {
    state = state.map((fb) {
      if (fb.id == feedbackId) {
        return fb.copyWith(
          adminReply: replyMessage,
          repliedAt: DateTime.now(),
          status: status ?? 'in_progress',
        );
      }
      return fb;
    }).toList();

    await _saveFeedbacks();

    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance.collection('support_tickets').doc(feedbackId).update({
          'adminReply': replyMessage,
          'repliedAt': DateTime.now().toIso8601String(),
          'status': status ?? 'in_progress',
        });
      } catch (e) {
        debugPrint('Firestore update reply support_tickets error: $e');
      }
    }

    final idx = state.indexWhere((fb) => fb.id == feedbackId);
    if (idx >= 0) {
      final feedback = state[idx];
      NotificationHelper.showNotification(
        title: 'تم الرد على ملاحظتك من إدارة التطبيق 🔔',
        body: 'الرد: $replyMessage',
        payload: {
          'click_action': 'FLUTTER_NOTIFICATION_CLICK',
          'type': 'feedback_reply',
          'id': feedbackId,
          'title': feedback.title,
          'adminReply': replyMessage,
        },
      );
    }

    return true;
  }

  Future<void> updateTicketStatus({
    required String feedbackId,
    required String status,
  }) async {
    state = state.map((fb) {
      if (fb.id == feedbackId) {
        return fb.copyWith(status: status);
      }
      return fb;
    }).toList();
    await _saveFeedbacks();

    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseFirestore.instance.collection('support_tickets').doc(feedbackId).update({
          'status': status,
        });
      } catch (e) {
        debugPrint('Firestore update ticket status error: $e');
      }
    }
  }

  /// 🔄 مزامنة التذاكر المعلقة للمستخدم المسجل عند توفر الاتصال
  Future<int> syncOfflineFeedbacks() async {
    if (isGuest || uid == null || uid!.isEmpty || Firebase.apps.isEmpty) {
      return 0;
    }

    int syncCount = 0;
    final List<FeedbackModel> updatedList = [];

    for (final feedback in state) {
      if (!feedback.isSynced) {
        try {
          final toUpload = feedback.copyWith(userId: uid, isSynced: true);
          await FirebaseFirestore.instance
              .collection('support_tickets')
              .doc(toUpload.id)
              .set(toUpload.toMap());
          updatedList.add(toUpload);
          syncCount++;
        } catch (e) {
          debugPrint('Sync support ticket error: $e');
          updatedList.add(feedback);
        }
      } else {
        updatedList.add(feedback);
      }
    }

    if (syncCount > 0) {
      state = updatedList;
      await _saveFeedbacks();
    }
    return syncCount;
  }
}

/// موفر الحالة العام لإدارة الملاحظات (معزول تلقائياً حسب المستخدم الحالي)
final feedbackServiceProvider = StateNotifierProvider<FeedbackService, List<FeedbackModel>>((ref) {
  final uid = ref.watch(authProvider.select((s) => s.user?.uid));
  final isGuest = ref.watch(authProvider.select((s) => s.user?.isGuest ?? true));
  return FeedbackService(uid: uid, isGuest: isGuest);
});

/// 📡 بث حي لتذاكر الدعم المفتوحة من Firestore (للأدمن فقط)
final liveSupportTicketsStreamProvider = StreamProvider<List<FeedbackModel>>((ref) {
  if (Firebase.apps.isEmpty) {
    final localTickets = ref.watch(feedbackServiceProvider);
    return Stream.value(
      localTickets.where((FeedbackModel t) => t.status != 'closed').toList(),
    );
  }

  return FirebaseFirestore.instance
      .collection('support_tickets')
      .where('status', whereIn: ['open', 'in_progress'])
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map<List<FeedbackModel>>((snap) {
        return snap.docs.map<FeedbackModel>((doc) => FeedbackModel.fromFirestore(doc)).toList();
      });
});
