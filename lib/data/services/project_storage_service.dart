import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dr_fix/data/models/engineering_project_model.dart';

/// خدمة التخزين المحلي للمشاريع الهندسية (Auto-save Offline عبر SharedPreferences).
class ProjectStorageService {
  ProjectStorageService._();

  static const String _projectsKey = 'dr_fix_engineering_projects_v1';
  static const String _activeProjectIdKey = 'dr_fix_active_project_id_v1';

  static Future<List<EngineeringProjectModel>> loadProjects() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_projectsKey);
      if (raw == null || raw.trim().isEmpty) {
        return [];
      }
      return EngineeringProjectModel.decodeList(raw);
    } catch (e) {
      debugPrint('Failed to load engineering projects: $e');
      return [];
    }
  }

  static Future<void> saveProjects(List<EngineeringProjectModel> projects) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _projectsKey,
        EngineeringProjectModel.encodeList(projects),
      );
    } catch (e) {
      debugPrint('Failed to save engineering projects: $e');
    }
  }

  static Future<String?> loadActiveProjectId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_activeProjectIdKey);
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveActiveProjectId(String projectId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activeProjectIdKey, projectId);
    } catch (_) {}
  }

  static Future<List<EngineeringProjectModel>> upsertProject(
    EngineeringProjectModel project,
  ) async {
    final list = await loadProjects();
    final idx = list.indexWhere((p) => p.id == project.id);
    if (idx >= 0) {
      list[idx] = project;
    } else {
      list.insert(0, project);
    }
    await saveProjects(list);
    await saveActiveProjectId(project.id);
    return list;
  }

  static Future<List<EngineeringProjectModel>> deleteProject(
    String projectId,
  ) async {
    final list = await loadProjects();
    list.removeWhere((p) => p.id == projectId);
    await saveProjects(list);
    return list;
  }
}
