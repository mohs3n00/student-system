import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

final adminRepositoryProvider = Provider((ref) => AdminRepository(Supabase.instance.client));

class AdminRepository {
  final SupabaseClient client;
  final _uuid = const Uuid();

  AdminRepository(this.client);

  Future<String?> _getAdminOrgId() async {
    final user = client.auth.currentUser;
    if (user == null) return null;
    final profileRes = await client
        .from('profiles')
        .select('organization_id')
        .eq('id', user.id)
        .maybeSingle();
    return profileRes?['organization_id'] as String?;
  }

  /// Returns purely operational organization metrics.
  /// Hard boundary: Zero access to teacher payment or revenue records.
  Future<Map<String, dynamic>> getDashboardStats() async {
    final orgId = await _getAdminOrgId();

    // 1. Teachers query
    var teachersQuery = client.from('teachers').select('id, is_active');
    if (orgId != null) {
      teachersQuery = teachersQuery.eq('organization_id', orgId);
    }
    final teachers = await teachersQuery;
    final totalTeachers = teachers.length;
    final activeTeachers = teachers.where((t) => t['is_active'] == true).length;
    final suspendedTeachers = totalTeachers - activeTeachers;

    // 2. Students query
    var studentsQuery = client.from('students').select('id, status').neq('status', 'pending_registration');
    if (orgId != null) {
      studentsQuery = studentsQuery.eq('organization_id', orgId);
    }
    final students = await studentsQuery;
    final totalStudents = students.length;
    final activeStudents = students.where((s) => s['status'] == 'active').length;

    // 3. Parents query
    var parentsQuery = client.from('parents').select('id');
    if (orgId != null) {
      parentsQuery = parentsQuery.eq('organization_id', orgId);
    }
    final parents = await parentsQuery;
    final totalParents = parents.length;

    // 4. Courses & Groups
    var coursesQuery = client.from('courses').select('id, is_active');
    if (orgId != null) {
      coursesQuery = coursesQuery.eq('organization_id', orgId);
    }
    final courses = await coursesQuery;
    final totalCourses = courses.length;

    var groupsQuery = client.from('groups').select('id, is_active');
    if (orgId != null) {
      groupsQuery = groupsQuery.eq('organization_id', orgId);
    }
    final groups = await groupsQuery;
    final totalGroups = groups.length;

    // 5. Total Attendance Count
    var attendanceQuery = client.from('attendance').select('id, status');
    if (orgId != null) {
      attendanceQuery = attendanceQuery.eq('organization_id', orgId);
    }
    final attendance = await attendanceQuery;
    final totalAttendance = attendance.length;
    final presentAttendance = attendance.where((a) => a['status'] == 'present').length;

    return {
      'total_teachers': totalTeachers,
      'active_teachers': activeTeachers,
      'suspended_teachers': suspendedTeachers,
      'total_students': totalStudents,
      'active_students': activeStudents,
      'total_parents': totalParents,
      'total_courses': totalCourses,
      'total_groups': totalGroups,
      'total_attendance': totalAttendance,
      'present_attendance': presentAttendance,
      'students_per_teacher': totalTeachers > 0 ? (totalStudents / totalTeachers).toStringAsFixed(1) : '0',
    };
  }

  Future<List<Map<String, dynamic>>> getTeachersWithStats() async {
    final orgId = await _getAdminOrgId();

    var query = client
        .from('teachers')
        .select('id, profile_id, organization_id, display_name, specialty, is_active, created_at, profiles(id, full_name, phone)');
    
    if (orgId != null) {
      query = query.eq('organization_id', orgId);
    }
    
    final teachersRes = await query.order('created_at', ascending: false);

    // Fetch active enrollments, courses, groups for stats
    var enrollQuery = client.from('enrollments').select('teacher_id, student_id').eq('status', 'active');
    var courseQuery = client.from('courses').select('id, teacher_id').eq('is_active', true);
    var groupQuery = client.from('groups').select('id, teacher_id').eq('is_active', true);

    if (orgId != null) {
      enrollQuery = enrollQuery.eq('organization_id', orgId);
      courseQuery = courseQuery.eq('organization_id', orgId);
      groupQuery = groupQuery.eq('organization_id', orgId);
    }

    final enrollmentsRes = await enrollQuery;
    final coursesRes = await courseQuery;
    final groupsRes = await groupQuery;

    // Grouping by teacher_id
    final Map<String, Set<String>> teacherStudents = {};
    for (final e in enrollmentsRes) {
      final tId = e['teacher_id'] as String?;
      final sId = e['student_id'] as String?;
      if (tId != null && sId != null) {
        teacherStudents.putIfAbsent(tId, () => {}).add(sId);
      }
    }

    final Map<String, int> teacherCourses = {};
    for (final c in coursesRes) {
      final tId = c['teacher_id'] as String?;
      if (tId != null) {
        teacherCourses[tId] = (teacherCourses[tId] ?? 0) + 1;
      }
    }

    final Map<String, int> teacherGroups = {};
    for (final g in groupsRes) {
      final tId = g['teacher_id'] as String?;
      if (tId != null) {
        teacherGroups[tId] = (teacherGroups[tId] ?? 0) + 1;
      }
    }

    final List<Map<String, dynamic>> result = [];
    for (final t in teachersRes) {
      final tId = t['id'] as String;
      final profile = t['profiles'] as Map<String, dynamic>?;
      result.add({
        ...t,
        'full_name': profile?['full_name'] ?? t['display_name'] ?? 'بدون اسم',
        'phone': profile?['phone'] ?? '-',
        'student_count': teacherStudents[tId]?.length ?? 0,
        'course_count': teacherCourses[tId] ?? 0,
        'group_count': teacherGroups[tId] ?? 0,
      });
    }

    return result;
  }

  /// Get students belonging to a specific teacher (grouped by teacher)
  Future<List<Map<String, dynamic>>> getTeacherStudents(String teacherId) async {
    final enrollments = await client
        .from('enrollments')
        .select('student_id, students(*), groups(name), courses(name)')
        .eq('teacher_id', teacherId)
        .eq('status', 'active');
    
    final Map<String, Map<String, dynamic>> distinctStudents = {};
    for (final e in enrollments) {
      final student = e['students'] as Map<String, dynamic>?;
      if (student != null) {
        final sId = student['id'] as String;
        if (!distinctStudents.containsKey(sId)) {
          distinctStudents[sId] = {
            ...student,
            'group_name': e['groups']?['name'] ?? '-',
            'course_name': e['courses']?['name'] ?? '-',
          };
        }
      }
    }

    return distinctStudents.values.toList();
  }

  Future<List<Map<String, dynamic>>> getStudentsList() async {
    final orgId = await _getAdminOrgId();
    var query = client.from('students').select('*');
    if (orgId != null) {
      query = query.eq('organization_id', orgId);
    }
    final res = await query.order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(res);
  }

  Future<List<Map<String, dynamic>>> getParentsList() async {
    final orgId = await _getAdminOrgId();
    var query = client.from('parents').select('*');
    if (orgId != null) {
      query = query.eq('organization_id', orgId);
    }
    final res = await query.order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(res);
  }

  Future<List<Map<String, dynamic>>> getGroupsList() async {
    final orgId = await _getAdminOrgId();
    var query = client.from('groups').select('*, teachers(display_name), courses(name)').eq('is_active', true);
    if (orgId != null) {
      query = query.eq('organization_id', orgId);
    }
    final res = await query.order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(res);
  }

  Future<void> manageTeacher({
    required String action, // 'disable' (suspend), 'enable' (activate), 'delete' (soft delete)
    required String profileId,
    String? newPassword,
  }) async {
    try {
      final body = <String, dynamic>{
        'action': action,
        'teacher_id': profileId,
      };
      if (newPassword != null) {
        body['payload'] = {'password': newPassword};
      }
      final response = await client.functions.invoke(
        'admin-manage-teacher',
        body: body,
      );
      final data = response.data as Map<String, dynamic>?;
      if (data != null && data['error'] != null) {
        throw Exception(data['error']);
      }
      return;
    } catch (_) {
      // Direct database fallback if edge function is unavailable
      final isActive = action == 'enable';
      if (action == 'delete') {
        await client.from('teachers').update({
          'is_active': false,
          'deleted_at': DateTime.now().toIso8601String(),
        }).eq('profile_id', profileId);
      } else {
        await client.from('teachers').update({
          'is_active': isActive,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('profile_id', profileId);
        
        await client.from('licenses').update({
          'status': isActive ? 'active' : 'suspended',
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('teacher_id', profileId);
      }
    }
  }

  Future<Map<String, dynamic>> provisionTeacher({
    required String name,
    required String phone,
    String? specialty,
    required String password,
  }) async {
    final orgId = await _getAdminOrgId();

    try {
      final response = await client.functions.invoke(
        'admin-provision-teacher',
        body: {
          'name': name,
          'phone': phone,
          'specialty': specialty,
          'password': password,
        },
      );
      final data = response.data as Map<String, dynamic>?;
      if (data != null && data['error'] == null) {
        return data;
      }
      throw Exception(data?['error'] ?? 'تعذر إنشاء حساب المعلم');
    } catch (e) {
      throw Exception('فشل الاتصال بالخادم لإنشاء المعلم: $e');
    }
  }

  Future<void> deleteGroup(String groupId) async {
    try {
      await client.from('groups').update({
        'is_active': false,
        'deleted_at': DateTime.now().toIso8601String(),
      }).eq('id', groupId);
    } catch (e) {
      throw Exception('فشل حذف المجموعة: $e');
    }
  }

  Future<void> deleteParent(String parentId) async {
    try {
      // For parents, we just delete the record entirely which will cascade
      // (or at least break their login linkage).
      await client.from('parents').delete().eq('id', parentId);
    } catch (e) {
      throw Exception('فشل حذف حساب ولي الأمر: $e');
    }
  }
}
