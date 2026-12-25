import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dr_fix/data/models/engineering_project_model.dart';

/// خدمة التخزين المحلي للمشاريع الهندسية (Auto-save Offline عبر SharedPreferences مع عزل المستخدم).
class ProjectStorageService {
  ProjectStorageService._();

  static const String _legacyProjectsKey = 'dr_fix_engineering_projects_v1';
  static const String _legacyActiveProjectIdKey = 'dr_fix_active_project_id_v1';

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

  static String _projectsKey(String? uid) => '${_legacyProjectsKey}_${_resolveScope(uid)}';
  static String _activeKey(String? uid) => '${_legacyActiveProjectIdKey}_${_resolveScope(uid)}';

  static Future<void> _migrateLegacyIfNeeded(SharedPreferences prefs, String? uid) async {
    final pKey = _projectsKey(uid);
    if (!prefs.containsKey(pKey) && prefs.containsKey(_legacyProjectsKey)) {
      final legacyRaw = prefs.getString(_legacyProjectsKey);
      if (legacyRaw != null && legacyRaw.trim().isNotEmpty) {
        await prefs.setString(pKey, legacyRaw);
      }
      await prefs.remove(_legacyProjectsKey);
    }
    final aKey = _activeKey(uid);
    if (!prefs.containsKey(aKey) && prefs.containsKey(_legacyActiveProjectIdKey)) {
      final legacyActive = prefs.getString(_legacyActiveProjectIdKey);
      if (legacyActive != null && legacyActive.trim().isNotEmpty) {
        await prefs.setString(aKey, legacyActive);
      }
      await prefs.remove(_legacyActiveProjectIdKey);
    }
  }

  static Future<List<EngineeringProjectModel>> loadProjects({String? uid}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await _migrateLegacyIfNeeded(prefs, uid);
      final raw = prefs.getString(_projectsKey(uid));
      if (raw == null || raw.trim().isEmpty) {
        return [];
      }
      return EngineeringProjectModel.decodeList(raw);
    } catch (e) {
      debugPrint('Failed to load engineering projects: $e');
      return [];
    }
  }

  static Future<void> saveProjects(List<EngineeringProjectModel> projects, {String? uid}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _projectsKey(uid),
        EngineeringProjectModel.encodeList(projects),
      );
    } catch (e) {
      debugPrint('Failed to save engineering projects: $e');
    }
  }

  static Future<String?> loadActiveProjectId({String? uid}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await _migrateLegacyIfNeeded(prefs, uid);
      return prefs.getString(_activeKey(uid));
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveActiveProjectId(String projectId, {String? uid}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activeKey(uid), projectId);
    } catch (_) {}
  }

  static Future<List<EngineeringProjectModel>> upsertProject(
    EngineeringProjectModel project, {
    String? uid,
  }) async {
    final list = await loadProjects(uid: uid);
    final idx = list.indexWhere((p) => p.id == project.id);
    if (idx >= 0) {
      list[idx] = project;
    } else {
      list.insert(0, project);
    }
    await saveProjects(list, uid: uid);
    await saveActiveProjectId(project.id, uid: uid);
    return list;
  }

  static Future<List<EngineeringProjectModel>> deleteProject(
    String projectId, {
    String? uid,
  }) async {
    final list = await loadProjects(uid: uid);
    list.removeWhere((p) => p.id == projectId);
    await saveProjects(list, uid: uid);
    return list;
  }

  static Future<void> clearProjects({String? uid}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_projectsKey(uid));
      await prefs.remove(_activeKey(uid));
    } catch (_) {}
  }
}
