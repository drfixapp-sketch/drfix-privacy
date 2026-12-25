import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// نموذج صلاحيات المشرفين الفرعية
class AdminPermissions {
  final bool isSuperAdmin;
  final bool canApproveFaults;
  final bool canManagePromos;
  final bool canManageTickets;

  const AdminPermissions({
    required this.isSuperAdmin,
    required this.canApproveFaults,
    required this.canManagePromos,
    required this.canManageTickets,
  });

  bool get hasAnyPermission =>
      isSuperAdmin || canApproveFaults || canManagePromos || canManageTickets;

  factory AdminPermissions.superAdmin() => const AdminPermissions(
    isSuperAdmin: true,
    canApproveFaults: true,
    canManagePromos: true,
    canManageTickets: true,
  );

  factory AdminPermissions.restricted() => const AdminPermissions(
    isSuperAdmin: false,
    canApproveFaults: false,
    canManagePromos: false,
    canManageTickets: false,
  );

  factory AdminPermissions.fromFirestore(Map<String, dynamic> data) => AdminPermissions(
    isSuperAdmin: false,
    canApproveFaults: data['can_approve_faults'] as bool? ?? false,
    canManagePromos: data['can_manage_promos'] as bool? ?? false,
    canManageTickets: data['can_manage_tickets'] as bool? ?? true,
  );
}

/// نتيجة فحص ومصادقة المشرف
class AdminAuthResult {
  final bool isAuthorized;
  final String? errorMessage;
  final User? user;
  final AdminPermissions? permissions;

  const AdminAuthResult({
    required this.isAuthorized,
    this.errorMessage,
    this.user,
    this.permissions,
  });

  factory AdminAuthResult.authorized({required User user, required AdminPermissions permissions}) =>
      AdminAuthResult(isAuthorized: true, user: user, permissions: permissions);

  factory AdminAuthResult.unauthorized(String message) =>
      AdminAuthResult(isAuthorized: false, errorMessage: message);
}

/// خدمة إدارة وتأمين صلاحيات المشرفين عبر Firebase Auth و Firestore فقط
class AdminAuthService {
  static const String superAdminEmail = "drfixapp@gmail.com";
  static AdminPermissions? activePermissions;

  /// مصادقة المشرف عبر Firebase Auth والتحقق من الصلاحيات
  static Future<AdminAuthResult> authenticateAdmin({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || password.isEmpty) {
      return AdminAuthResult.unauthorized('يرجى إدخال البريد الإلكتروني وكلمة المرور.');
    }

    if (Firebase.apps.isEmpty) {
      activePermissions = null;
      return AdminAuthResult.unauthorized('خدمة المصادقة السحابية غير متوفرة حالياً.');
    }

    try {
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );

      final user = credential.user;
      if (user == null) {
        return AdminAuthResult.unauthorized('فشلت المصادقة.');
      }

      // 1. فحص المالك الرئيسي (Super Admin)
      if (cleanEmail == superAdminEmail) {
        activePermissions = AdminPermissions.superAdmin();
        return AdminAuthResult.authorized(user: user, permissions: activePermissions!);
      }

      // 2. فحص مجموعة admins في Firestore للمشرفين الآخرين
      final adminDoc = await FirebaseFirestore.instance.collection('admins').doc(user.uid).get();
      if (adminDoc.exists) {
        final data = adminDoc.data() ?? {};
        final bool isActive = data['is_active'] as bool? ?? true;
        if (isActive) {
          activePermissions = AdminPermissions.fromFirestore(data);
          return AdminAuthResult.authorized(user: user, permissions: activePermissions!);
        } else {
          await FirebaseAuth.instance.signOut();
          activePermissions = null;
          return AdminAuthResult.unauthorized('تم تعطيل حساب المشرف هذا من قبل الإدارة العليا.');
        }
      }

      // في حال لم يكن مسجلاً في مجموعة المشرفين
      await FirebaseAuth.instance.signOut();
      activePermissions = null;
      return AdminAuthResult.unauthorized('هذا الحساب لا يمتلك صلاحيات إدارية كافية.');
    } on FirebaseAuthException catch (e) {
      String msg = 'خطأ في تسجيل الدخول: ${e.message}';
      if (e.code == 'user-not-found' || e.code == 'wrong-password' || e.code == 'invalid-credential') {
        msg = 'بيانات الاعتماد غير صحيحة. يرجى التحقق من البريد وكلمة المرور.';
      }
      return AdminAuthResult.unauthorized(msg);
    } catch (e) {
      return AdminAuthResult.unauthorized('حدث خطأ أثناء فحص الصلاحيات: $e');
    }
  }
}
