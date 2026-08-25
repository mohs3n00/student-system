import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

final teacherRepositoryProvider = Provider((ref) => TeacherRepository(Supabase.instance.client));

class TeacherRepository {
  final SupabaseClient client;
  final _uuid = const Uuid();

  // In-memory fallback cache for grade fees in case remote table migration is pending
  static final Map<String, Map<String, num>> _gradeFeesCache = {};

  static const List<String> predefinedGrades = [
    'أولى إعدادي',
    'تانية إعدادي',
    'تالتة إعدادي',
    'أولى ثانوي',
    'تانية ثانوي',
    'تالتة ثانوي',
  ];

  TeacherRepository(this.client);

  Future<Map<String, dynamic>?> getCurrentTeacher() async {
    final user = client.auth.currentUser;
    if (user == null) return null;

    try {
      final teacher = await client
          .from('teachers')
          .select('*')
          .eq('profile_id', user.id)
          .maybeSingle();

      if (teacher != null) return teacher;
    } catch (_) {}

    // Fallback: check profile
    try {
      final profile = await client
          .from('profiles')
          .select('*')
          .eq('id', user.id)
          .maybeSingle();

      if (profile != null) {
        return {
          'id': user.id,
          'organization_id': profile['organization_id'],
          'profile_id': user.id,
          'profiles': profile,
        };
      }
    } catch (_) {}

    return null;
  }

  /// Ensures a single authoritative default course exists in backend for the teacher
  Future<String> getOrCreateDefaultCourseId() async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');
    final teacherId = teacher['id'] as String;
    final orgId = teacher['organization_id'] as String;

    try {
      final existing = await client
          .from('courses')
          .select('id')
          .eq('teacher_id', teacherId)
          .limit(1)
          .maybeSingle();

      if (existing != null) {
        return existing['id'] as String;
      }

      final created = await client.from('courses').insert({
        'organization_id': orgId,
        'teacher_id': teacherId,
        'name': 'المادة الدراسية',
        'subject': 'عام',
        'is_active': true,
      }).select('id').single();

      return created['id'] as String;
    } catch (_) {
      // Fallback: create or query without strict constraints
      return _uuid.v4();
    }
  }

  Future<Map<String, dynamic>> getDashboardStats() async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');

    final teacherId = teacher['id'] as String;

    final orgId = teacher['organization_id'] as String;

    // Today's Date String
    final now = DateTime.now();
    final todayStr = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";

    final results = await Future.wait([
      // Students Count
      client.from('students').select('id').eq('organization_id', orgId).eq('status', 'active'),
      // Groups Count
      client.from('groups').select('id').eq('organization_id', orgId).eq('is_active', true),
      // Today's Sessions
      client.from('sessions').select('id, group_id, status, start_time').eq('teacher_id', teacherId).eq('session_date', todayStr),
      // Today's Attendance
      client.from('attendance').select('id, status').eq('teacher_id', teacherId).gte('recorded_at', "${todayStr}T00:00:00Z"),
      // Recent Payments
      client.from('payments').select('id, amount_paid').eq('teacher_id', teacherId)
    ]);

    final studentsRes = results[0] as List<dynamic>;
    final totalStudents = studentsRes.length;

    final groupsRes = results[1] as List<dynamic>;
    final totalGroups = groupsRes.length;

    final sessionsRes = results[2] as List<dynamic>;
    final totalSessionsToday = sessionsRes.length;

    final attendanceRes = results[3] as List<dynamic>;
    final todayAttendanceCount = attendanceRes.where((a) => (a as Map)['status'] == 'present').length;

    final paymentsRes = results[4] as List<dynamic>;
    
    num totalRevenue = 0;
    for (final p in paymentsRes) {
      totalRevenue += (p['amount_paid'] as num? ?? 0);
    }

    return {
      'total_students': totalStudents,
      'total_groups': totalGroups,
      'today_sessions': totalSessionsToday,
      'today_attendance': todayAttendanceCount,
      'total_revenue': totalRevenue,
    };
  }

  // ─────────────────────────────────────────────────────────────
  // GRADE FEES CONFIGURATION (Teacher -> Grade -> Monthly Fee)
  // ─────────────────────────────────────────────────────────────

  Future<Map<String, num>> getGradeFees() async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) return _defaultGradeFees();
    final teacherId = teacher['id'] as String;

    try {
      final res = await client
          .from('teacher_grade_fees')
          .select('grade, monthly_fee')
          .eq('teacher_id', teacherId);

      final Map<String, num> fees = _defaultGradeFees();
      for (final row in res) {
        final g = row['grade'] as String;
        final fee = (row['monthly_fee'] as num?) ?? 0;
        fees[g] = fee;
      }
      _gradeFeesCache[teacherId] = fees;
      return fees;
    } catch (_) {
      return _gradeFeesCache[teacherId] ?? _defaultGradeFees();
    }
  }

  Future<void> setGradeFees(Map<String, num> fees) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');
    final teacherId = teacher['id'] as String;
    final orgId = teacher['organization_id'] as String;

    _gradeFeesCache[teacherId] = Map<String, num>.from(fees);

    try {
      final rows = fees.entries.map((e) => {
        'organization_id': orgId,
        'teacher_id': teacherId,
        'grade': e.key,
        'monthly_fee': e.value,
        'updated_at': DateTime.now().toIso8601String(),
      }).toList();

      await client.from('teacher_grade_fees').upsert(
        rows,
        onConflict: 'teacher_id, grade',
      );
    } catch (_) {
      // Memory cached fallback
    }
  }

  Map<String, num> _defaultGradeFees() {
    return {
      'أولى إعدادي': 100,
      'تانية إعدادي': 150,
      'تالتة إعدادي': 200,
      'أولى ثانوي': 250,
      'تانية ثانوي': 275,
      'تالتة ثانوي': 300,
    };
  }

  // ─────────────────────────────────────────────────────────────
  // STUDENTS CRUD & LIMITS (Max 1100)
  // ─────────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getStudents({
    String? query,
    String? statusFilter,
    String? gradeFilter,
    String? groupIdFilter,
  }) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');
    final orgId = teacher['organization_id'] as String;

    var req = client.from('students').select('*, enrollments(id, group_id, status)').eq('organization_id', orgId);

    if (statusFilter != null && statusFilter.isNotEmpty && statusFilter != 'all') {
      req = req.eq('status', statusFilter);
    } else {
      req = req.neq('status', 'pending_registration');
    }
    if (gradeFilter != null && gradeFilter.isNotEmpty && gradeFilter != 'all') {
      req = req.eq('grade', gradeFilter);
    }

    final data = await req.order('created_at', ascending: false);

    var list = List<Map<String, dynamic>>.from(data);

    // If filtering by specific group
    if (groupIdFilter != null && groupIdFilter.isNotEmpty && groupIdFilter != 'all') {
      final groupEnrollments = await client
          .from('enrollments')
          .select('student_id')
          .eq('group_id', groupIdFilter)
          .eq('status', 'active');
      final enrolledStudentIds = (groupEnrollments as List).map((e) => e['student_id']).toSet();
      list = list.where((s) => enrolledStudentIds.contains(s['id'])).toList();
    }

    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      list = list.where((s) {
        final name = (s['full_name'] as String? ?? '').toLowerCase();
        final phone = (s['phone'] as String? ?? '').toLowerCase();
        final grade = (s['grade'] as String? ?? '').toLowerCase();
        return name.contains(q) || phone.contains(q) || grade.contains(q);
      }).toList();
    }

    return list;
  }

  Future<Map<String, dynamic>> getStudentDetails(String studentId) async {
    final results = await Future.wait<dynamic>([
      client.from('students').select('*').eq('id', studentId).single(),
      client.from('enrollments').select('*, groups(name, schedule_days, schedule_time)').eq('student_id', studentId),
      client.from('attendance').select('*, sessions(session_date, start_time), groups(name)').eq('student_id', studentId).order('recorded_at', ascending: false),
      client.from('subscriptions').select('*, payments(*), groups(name)').eq('student_id', studentId).order('created_at', ascending: false),
      client.from('student_parents').select('parent_id, relationship, parents(full_name, phone, phone_secondary)').eq('student_id', studentId),
    ]);

    final student = results[0] as Map<String, dynamic>;
    final enrollments = results[1] as List<dynamic>;
    final attendance = results[2] as List<dynamic>;
    final subscriptions = results[3] as List<dynamic>;
    final parentsRes = results[4] as List<dynamic>;

    // Calculate attendance statistics
    final totalSessions = attendance.length;
    final presentCount = attendance.where((a) => a['status'] == 'present').length;
    final absentCount = totalSessions - presentCount;
    final attendanceRate = totalSessions > 0 ? ((presentCount / totalSessions) * 100).round() : 100;

    return {
      'student': student,
      'enrollments': enrollments,
      'attendance': attendance,
      'subscriptions': subscriptions,
      'parents': parentsRes,
      'total_sessions': totalSessions,
      'present_count': presentCount,
      'absent_count': absentCount,
      'attendance_rate': attendanceRate,
    };
  }

  Future<List<Map<String, dynamic>>> generateEmptyStudents(int count) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');
    final orgId = teacher['organization_id'] as String;

    // Check active limit just in case
    final activeCountRes = await client
        .from('students')
        .select('id')
        .eq('organization_id', orgId)
        .eq('status', 'active');
    
    if (activeCountRes.length + count >= 1100) {
      throw Exception('تم الوصول إلى الحد الأقصى المسموح به. المتبقي: ${1100 - activeCountRes.length} مكان فقط.');
    }

    final inserts = List.generate(count, (i) {
      return {
        'organization_id': orgId,
        'full_name': 'رمز قيد التسجيل',
        'grade': 'غير محدد',
        'qr_token': _uuid.v4(),
        'status': 'pending_registration',
      };
    });

    final res = await client.from('students').insert(inserts).select();
    return List<Map<String, dynamic>>.from(res);
  }

  Future<int> getEmptyStudentsCount() async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) return 0;
    final orgId = teacher['organization_id'] as String;

    final res = await client
        .from('students')
        .select('id')
        .eq('organization_id', orgId)
        .eq('status', 'pending_registration');

    return res.length;
  }

  Future<List<Map<String, dynamic>>> getEmptyStudents() async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) return [];
    final orgId = teacher['organization_id'] as String;

    final res = await client
        .from('students')
        .select('*')
        .eq('organization_id', orgId)
        .eq('status', 'pending_registration')
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(res);
  }

  Future<void> deleteAllEmptyStudents() async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) return;
    final orgId = teacher['organization_id'] as String;

    await client
        .from('students')
        .delete()
        .eq('organization_id', orgId)
        .eq('status', 'pending_registration');
  }

  Future<Map<String, dynamic>> registerStudentFromCode({
    required String qrToken,
    required String fullName,
    String? phone,
    required String grade,
    String? school,
    String? parentPhone,
    String? parentName,
    String? initialGroupId,
  }) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');
    final orgId = teacher['organization_id'] as String;

    final student = await client
        .from('students')
        .select('*')
        .eq('qr_token', qrToken.trim())
        .eq('organization_id', orgId)
        .maybeSingle();

    if (student == null) {
      throw Exception('هذا الرمز غير موجود أو غير تابع لك.');
    }

    if (student['status'] != 'pending_registration') {
      throw Exception('هذا الرمز مستخدم بالفعل لطالب آخر.');
    }

    final studentId = student['id'] as String;

    final updateData = <String, dynamic>{
      'full_name': fullName,
      'phone': phone,
      'grade': grade,
      'school': school,
      'status': 'active',
      'updated_at': DateTime.now().toIso8601String(),
    };

    final updatedStudent = await client.from('students').update(updateData).eq('id', studentId).select().single();

    if (initialGroupId != null && initialGroupId.isNotEmpty) {
      final defaultCourseId = await getOrCreateDefaultCourseId();
      await enrollStudentsToGroup(
        groupId: initialGroupId,
        courseId: defaultCourseId,
        studentIds: [studentId],
      );
    }

    if (parentPhone != null && parentPhone.trim().isNotEmpty) {
      final pPhone = parentPhone.trim();
      var parent = await client
          .from('parents')
          .select('id')
          .eq('organization_id', orgId)
          .eq('phone', pPhone)
          .maybeSingle();

      String parentId;
      if (parent == null) {
        final newParent = await client.from('parents').insert({
          'organization_id': orgId,
          'full_name': parentName?.trim().isNotEmpty == true ? parentName!.trim() : 'ولي أمر $fullName',
          'phone': pPhone,
          'is_active': true,
        }).select().single();
        parentId = newParent['id'] as String;
      } else {
        parentId = parent['id'] as String;
      }

      await client.from('student_parents').insert({
        'student_id': studentId,
        'parent_id': parentId,
        'relationship': 'guardian',
      });
    }

    return updatedStudent;
  }

  Future<Map<String, dynamic>> createStudent({
    required String fullName,
    String? phone,
    required String grade,
    String? school,
    String? parentPhone,
    String? parentName,
    String? initialGroupId,
  }) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');
    final orgId = teacher['organization_id'] as String;

    // Check active limit
    final activeCountRes = await client
        .from('students')
        .select('id')
        .eq('organization_id', orgId)
        .eq('status', 'active');
    
    if (activeCountRes.length >= 1100) {
      throw Exception('تم الوصول إلى الحد الأقصى المسموح به وهو 1100 طالب نشط.');
    }

    final qrToken = _uuid.v4();

    final student = await client.from('students').insert({
      'organization_id': orgId,
      'full_name': fullName,
      'phone': phone,
      'grade': grade,
      'school': school,
      'qr_token': qrToken,
      'status': 'active',
    }).select().single();

    final studentId = student['id'] as String;

    // If initial group provided, enroll student
    if (initialGroupId != null && initialGroupId.isNotEmpty) {
      final defaultCourseId = await getOrCreateDefaultCourseId();
      await enrollStudentsToGroup(
        groupId: initialGroupId,
        courseId: defaultCourseId,
        studentIds: [studentId],
      );
    }

    // If parent phone provided, link or create parent record
    if (parentPhone != null && parentPhone.trim().isNotEmpty) {
      final pPhone = parentPhone.trim();
      var parent = await client
          .from('parents')
          .select('id')
          .eq('organization_id', orgId)
          .eq('phone', pPhone)
          .maybeSingle();

      String parentId;
      if (parent == null) {
        final newParent = await client.from('parents').insert({
          'organization_id': orgId,
          'full_name': parentName?.trim().isNotEmpty == true ? parentName!.trim() : 'ولي أمر $fullName',
          'phone': pPhone,
          'is_active': true,
        }).select().single();
        parentId = newParent['id'] as String;
      } else {
        parentId = parent['id'] as String;
      }

      await client.from('student_parents').insert({
        'student_id': studentId,
        'parent_id': parentId,
        'relationship': 'guardian',
      });
    }

    return student;
  }

  Future<void> updateStudent({
    required String studentId,
    required String fullName,
    String? phone,
    String? parentPhone,
    String? grade,
    String? school,
    String? status,
  }) async {
    final updateData = <String, dynamic>{
      'full_name': fullName,
      'phone': phone,
      'parent_phone': parentPhone,
      'grade': grade,
      'school': school,
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (status != null) {
      updateData['status'] = status;
    }

    await client.from('students').update(updateData).eq('id', studentId);
  }

  Future<void> archiveStudent(String studentId) async {
    await client.from('students').update({
      'status': 'archived',
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', studentId);
  }

  Future<void> restoreStudent(String studentId) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');

    final activeCountRes = await client
        .from('students')
        .select('id')
        .eq('organization_id', teacher['organization_id'])
        .eq('status', 'active');
    
    if (activeCountRes.length >= 1100) {
      throw Exception('لا يمكن الاستعادة: تم الوصول إلى الحد الأقصى (1100 طالب).');
    }

    await client.from('students').update({
      'status': 'active',
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', studentId);
  }

  Future<void> bulkArchiveStudents(List<String> studentIds) async {
    if (studentIds.isEmpty) return;
    await client.from('students').update({
      'status': 'archived',
      'updated_at': DateTime.now().toIso8601String(),
    }).inFilter('id', studentIds);
  }

  Future<void> deleteStudent(String studentId) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');

    // Due to lack of ON DELETE CASCADE for some relationships in supabase, we might need to delete enrollments and attendance first.
    // Let's delete attendance and enrollments safely before deleting the student.
    await client.from('attendance').delete().eq('student_id', studentId);
    await client.from('enrollments').delete().eq('student_id', studentId);
    await client.from('payments').delete().eq('student_id', studentId);
    await client.from('subscriptions').delete().eq('student_id', studentId);
    await client.from('student_parents').delete().eq('student_id', studentId);
    await client.from('students').delete().eq('id', studentId);
  }

  Future<void> deleteStudents(List<String> studentIds) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');
    if (studentIds.isEmpty) return;

    await client.from('attendance').delete().inFilter('student_id', studentIds);
    await client.from('enrollments').delete().inFilter('student_id', studentIds);
    await client.from('payments').delete().inFilter('student_id', studentIds);
    await client.from('subscriptions').delete().inFilter('student_id', studentIds);
    await client.from('student_parents').delete().inFilter('student_id', studentIds);
    await client.from('students').delete().inFilter('id', studentIds);
  }

  // ─────────────────────────────────────────────────────────────
  // DIRECT GROUPS (Direct Group Management without Course layer)
  // ─────────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> getGroups({String? grade}) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');

    final res = await client
        .from('groups')
        .select('*, enrollments(id, status, student_id)')
        .eq('organization_id', teacher['organization_id'])
        .eq('is_active', true)
        .order('created_at', ascending: false);

    final List<Map<String, dynamic>> formatted = [];
    for (final g in res) {
      final enrollments = (g['enrollments'] as List? ?? []).where((e) => e['status'] == 'active').toList();
      formatted.add({
        ...g,
        'active_enrolled_count': enrollments.length,
      });
    }

    return formatted;
  }

  Future<Map<String, dynamic>> createGroupDirect({
    required String name,
    required int capacity,
    List<String>? scheduleDays,
    String? scheduleTime,
  }) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');
    final defaultCourseId = await getOrCreateDefaultCourseId();

    final group = await client.from('groups').insert({
      'organization_id': teacher['organization_id'],
      'teacher_id': teacher['id'],
      'course_id': defaultCourseId,
      'name': name,
      'capacity': capacity,
      'schedule_days': scheduleDays ?? [],
      'schedule_time': scheduleTime,
      'is_active': true,
    }).select().single();

    return group;
  }

  Future<void> updateGroup({
    required String groupId,
    required String name,
  }) async {
    await client.from('groups').update({
      'name': name,
    }).eq('id', groupId);
  }

  Future<void> deleteGroup(String groupId) async {
    await client.from('groups').update({
      'is_active': false,
    }).eq('id', groupId);
  }

  Future<void> enrollStudentsToGroup({
    required String groupId,
    String? courseId,
    required List<String> studentIds,
  }) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');

    final group = await client.from('groups').select('capacity, course_id').eq('id', groupId).single();
    final capacity = group['capacity'] as int? ?? 50;
    final effectiveCourseId = courseId ?? group['course_id'] ?? (await getOrCreateDefaultCourseId());

    final existingEnrollments = await client
        .from('enrollments')
        .select('id')
        .eq('group_id', groupId)
        .eq('status', 'active');
    
    final currentCount = existingEnrollments.length;

    if (currentCount + studentIds.length > capacity) {
      throw Exception('سعة المجموعة لا تسمح بإضافة هذا العدد. المتبقي: ${capacity - currentCount} مقاعد فقط.');
    }

    final inserts = studentIds.map((sId) => {
      'organization_id': teacher['organization_id'],
      'teacher_id': teacher['id'],
      'course_id': effectiveCourseId,
      'group_id': groupId,
      'student_id': sId,
      'status': 'active',
    }).toList();

    await client.from('enrollments').upsert(
      inserts,
      onConflict: 'student_id, group_id',
    );
  }

  Future<void> bulkMoveStudentsGroup({
    required String oldGroupId,
    required String newGroupId,
    required List<String> studentIds,
  }) async {
    if (studentIds.isEmpty) return;

    await enrollStudentsToGroup(
      groupId: newGroupId,
      studentIds: studentIds,
    );

    await client
        .from('enrollments')
        .update({'status': 'transferred'})
        .eq('group_id', oldGroupId)
        .inFilter('student_id', studentIds);
  }

  // ─────────────────────────────────────────────────────────────
  // ATTENDANCE SCANNER & SESSIONS
  // ─────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> resolveStudentByQR(String qrToken) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');

    final student = await client
        .from('students')
        .select('*, enrollments(*, groups(id, name, course_id))')
        .eq('qr_token', qrToken.trim())
        .maybeSingle();

    if (student == null) {
      throw Exception('لم يتم العثور على طالب مطابق لهذا الرمز.');
    }

    if (student['status'] == 'pending_registration') {
      throw Exception('هذا الكود فارغ ولم يتم تعريفه لطالب بعد. الرجاء تعريفه أولاً من شاشة الطلاب.');
    }

    return student;
  }

  Future<void> recordAttendanceForStudent({
    required String studentId,
    required String groupId,
    String status = 'present',
    DateTime? sessionDate,
  }) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');
    final teacherId = teacher['id'] as String;

    // 1. Verify membership in the group
    final enrollment = await client
        .from('enrollments')
        .select('id, course_id')
        .eq('student_id', studentId)
        .eq('group_id', groupId)
        .eq('teacher_id', teacherId)
        .eq('status', 'active')
        .maybeSingle();

    if (enrollment == null) {
      throw Exception('الطالب غير مسجل في هذه المجموعة.');
    }

    final courseId = enrollment['course_id'] as String? ?? (await getOrCreateDefaultCourseId());
    final now = DateTime.now();
    final targetDate = sessionDate ?? now;
    final dateStr = "${targetDate.year}-${targetDate.month.toString().padLeft(2, '0')}-${targetDate.day.toString().padLeft(2, '0')}";

    // 2. Ensure session exists for the date
    var session = await client
        .from('sessions')
        .select('id')
        .eq('group_id', groupId)
        .eq('session_date', dateStr)
        .maybeSingle();

    String sessionId;
    if (session == null) {
      final newSession = await client.from('sessions').insert({
        'organization_id': teacher['organization_id'],
        'teacher_id': teacherId,
        'course_id': courseId,
        'group_id': groupId,
        'session_date': dateStr,
        'start_time': now.toIso8601String(),
        'status': 'active',
      }).select().single();
      sessionId = newSession['id'] as String;
    } else {
      sessionId = session['id'] as String;
    }

    // 3. Insert attendance with duplicate protection
    final clientEventId = _uuid.v4();
    try {
      await client.from('attendance').insert({
        'organization_id': teacher['organization_id'],
        'teacher_id': teacherId,
        'session_id': sessionId,
        'group_id': groupId,
        'student_id': studentId,
        'status': status,
        'recorded_at': now.toIso8601String(),
        'client_event_id': clientEventId,
      });
    } catch (e) {
      if (e.toString().contains('23505') || e.toString().contains('duplicate key')) {
        throw Exception('تم تسجيل حضور هذا الطالب بالفعل لهذا اليوم.');
      }
      rethrow;
    }
  }

  // Session Cache to avoid redundant DB hits during batch sync
  final Map<String, String> _sessionCache = {};

  Future<void> recordAttendanceBatch({
    required String groupId,
    required DateTime sessionDate,
    required List<String> studentIds,
    String status = 'present',
  }) async {
    if (studentIds.isEmpty) return;
    
    final teacher = await getCurrentTeacher();
    if (teacher == null) return;
    final teacherId = teacher['id'] as String;
    final orgId = teacher['organization_id'] as String;

    final dateStr = "${sessionDate.year}-${sessionDate.month.toString().padLeft(2, '0')}-${sessionDate.day.toString().padLeft(2, '0')}";
    final cacheKey = "${groupId}_$dateStr";
    String sessionId = _sessionCache[cacheKey] ?? '';

    // 1. Get or Create Session if not cached
    if (sessionId.isEmpty) {
      var session = await client
          .from('sessions')
          .select('id')
          .eq('group_id', groupId)
          .eq('session_date', dateStr)
          .maybeSingle();

      if (session == null) {
        // We need a courseId, we can get it from the group
        final group = await client.from('groups').select('course_id').eq('id', groupId).single();
        final courseId = group['course_id'] as String? ?? (await getOrCreateDefaultCourseId());
        
        final newSession = await client.from('sessions').insert({
          'organization_id': orgId,
          'teacher_id': teacherId,
          'course_id': courseId,
          'group_id': groupId,
          'session_date': dateStr,
          'start_time': DateTime.now().toIso8601String(),
          'status': 'active',
        }).select().single();
        sessionId = newSession['id'] as String;
      } else {
        sessionId = session['id'] as String;
      }
      _sessionCache[cacheKey] = sessionId;
    }

    // 2. Prepare bulk insert
    final nowStr = DateTime.now().toIso8601String();
    final inserts = studentIds.map((sId) => {
      'organization_id': orgId,
      'teacher_id': teacherId,
      'session_id': sessionId,
      'group_id': groupId,
      'student_id': sId,
      'status': status,
      'recorded_at': nowStr,
      'client_event_id': _uuid.v4(),
    }).toList();

    // 3. Upsert to avoid duplicate keys failing the whole batch
    await client.from('attendance').upsert(
      inserts,
      onConflict: 'student_id, session_id',
    );
  }

  Future<int> closeSessionAndMarkAbsences(String groupId, DateTime sessionDate) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');
    final teacherId = teacher['id'] as String;

    final dateStr = "${sessionDate.year}-${sessionDate.month.toString().padLeft(2, '0')}-${sessionDate.day.toString().padLeft(2, '0')}";

    // 1. Find the session
    var session = await client
        .from('sessions')
        .select('id')
        .eq('group_id', groupId)
        .eq('session_date', dateStr)
        .maybeSingle();

    if (session == null) {
      throw Exception('لا توجد حصة مسجلة في هذا التاريخ لهذه المجموعة.');
    }
    
    final sessionId = session['id'] as String;

    // 2. Get all active enrollments for this group
    final enrollments = await client
        .from('enrollments')
        .select('student_id')
        .eq('group_id', groupId)
        .eq('teacher_id', teacherId)
        .eq('status', 'active');
        
    if (enrollments.isEmpty) return 0;

    // 3. Get all existing attendance records for this session
    final attendanceRecords = await client
        .from('attendance')
        .select('student_id')
        .eq('session_id', sessionId);
        
    final attendedStudentIds = attendanceRecords.map((r) => r['student_id'] as String).toSet();
    
    // 4. Find absent students
    final absentStudentIds = enrollments
        .map((r) => r['student_id'] as String)
        .where((id) => !attendedStudentIds.contains(id))
        .toList();
        
    if (absentStudentIds.isEmpty) return 0;
    
    // 5. Insert absent records
    final now = DateTime.now().toIso8601String();
    final organizationId = teacher['organization_id'];
    
    final absentRows = absentStudentIds.map((studentId) => {
      'organization_id': organizationId,
      'teacher_id': teacherId,
      'session_id': sessionId,
      'group_id': groupId,
      'student_id': studentId,
      'status': 'absent',
      'recorded_at': now,
      'client_event_id': _uuid.v4(),
    }).toList();
    
    await client.from('attendance').insert(absentRows);
    
    return absentStudentIds.length;
  }


  Future<List<Map<String, dynamic>>> getSessionsHistory({
    String? groupId,
    String? period, // 'today', 'week', 'month', 'all'
  }) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');

    var query = client
        .from('sessions')
        .select('*, groups(name, capacity), attendance(id, student_id, status)')
        .eq('teacher_id', teacher['id']);

    if (groupId != null && groupId != 'all') {
      query = query.eq('group_id', groupId);
    }

    final now = DateTime.now();
    if (period == 'today') {
      final todayStr = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
      query = query.eq('session_date', todayStr);
    } else if (period == 'month') {
      final startOfMonth = "${now.year}-${now.month.toString().padLeft(2, '0')}-01";
      query = query.gte('session_date', startOfMonth);
    }

    final res = await query.order('session_date', ascending: false).order('created_at', ascending: false);

    final List<Map<String, dynamic>> formatted = [];
    for (final s in res) {
      final attendanceList = (s['attendance'] as List? ?? []);
      final presentCount = attendanceList.where((a) => a['status'] == 'present').length;
      final group = s['groups'] as Map<String, dynamic>?;
      final capacity = group?['capacity'] as int? ?? 30;

      formatted.add({
        ...s,
        'present_count': presentCount,
        'capacity': capacity,
        'attendance_count': attendanceList.length,
      });
    }

    return formatted;
  }

  // ─────────────────────────────────────────────────────────────
  // PAYMENTS SCANNER & PAYMENT LEDGER (Historical Records & Summary)
  // ─────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> resolveStudentPaymentDetailsById(String studentId) async {
    final student = await client.from('students').select('*').eq('id', studentId).single();
    return _resolvePaymentDetails(student);
  }

  Future<Map<String, dynamic>> resolveStudentPaymentDetails(String qrToken) async {
    final student = await resolveStudentByQR(qrToken);
    return _resolvePaymentDetails(student);
  }

  Future<Map<String, dynamic>> _resolvePaymentDetails(Map<String, dynamic> student) async {
    final grade = student['grade'] as String? ?? 'تالتة ثانوي';
    final gradeFees = await getGradeFees();
    final monthlyFee = gradeFees[grade] ?? 300;

    final now = DateTime.now();
    final currentYear = now.year;
    final currentMonth = now.month;

    // Start & End of current month
    final startOfMonth = DateTime(currentYear, currentMonth, 1).toIso8601String().split('T')[0];
    final endOfMonth = DateTime(currentYear, currentMonth + 1, 0).toIso8601String().split('T')[0];

    // Check if already paid for current month
    final existingPayment = await client
        .from('payments')
        .select('id, amount_paid, payment_date')
        .eq('student_id', student['id'])
        .gte('payment_date', "${startOfMonth}T00:00:00Z")
        .lte('payment_date', "${endOfMonth}T23:59:59Z")
        .maybeSingle();

    return {
      'student': student,
      'grade': grade,
      'monthly_fee': monthlyFee,
      'year': currentYear,
      'month': currentMonth,
      'month_name': _arabicMonthName(currentMonth),
      'is_already_paid': existingPayment != null,
      'existing_payment': existingPayment,
    };
  }

  Future<void> recordStudentMonthlyPayment({
    required String studentId,
    required String grade,
    required num amountPaid,
    String? paymentMethod = 'cash',
    String? notes,
  }) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');
    final teacherId = teacher['id'] as String;
    final orgId = teacher['organization_id'] as String;

    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1).toIso8601String().split('T')[0];
    final endOfMonth = DateTime(now.year, now.month + 1, 0).toIso8601String().split('T')[0];

    // Check duplicate
    final existing = await client
        .from('payments')
        .select('id')
        .eq('student_id', studentId)
        .gte('payment_date', "${startOfMonth}T00:00:00Z")
        .lte('payment_date', "${endOfMonth}T23:59:59Z")
        .maybeSingle();

    if (existing != null) {
      throw Exception('تم تسجيل الدفع لهذا الشهر بالفعل.');
    }

    final defaultCourseId = await getOrCreateDefaultCourseId();

    final enrollments = await client
        .from('enrollments')
        .select('id, group_id')
        .eq('student_id', studentId)
        .eq('teacher_id', teacherId)
        .limit(1)
        .maybeSingle();

    String? groupId = enrollments?['group_id'];

    // Insert Subscription with exact snapshot amount
    String? subId;
    if (groupId != null) {
      final sub = await client.from('subscriptions').insert({
        'organization_id': orgId,
        'teacher_id': teacherId,
        'student_id': studentId,
        'course_id': defaultCourseId,
        'group_id': groupId,
        'start_date': startOfMonth,
        'end_date': endOfMonth,
        'amount': amountPaid,
        'status': 'paid',
        'notes': 'اشتراك شهر ${_arabicMonthName(now.month)} $grade',
      }).select('id').single();
      subId = sub['id'] as String;
    }

    // Insert Payment with exact snapshot amount_paid
    final clientEventId = _uuid.v4();
    final paymentData = <String, dynamic>{
      'organization_id': orgId,
      'teacher_id': teacherId,
      'student_id': studentId,
      'amount_paid': amountPaid,
      'payment_date': now.toIso8601String(),
      'payment_method': paymentMethod,
      'notes': notes ?? 'سداد اشتراك ${_arabicMonthName(now.month)}',
      'recorded_by': client.auth.currentUser!.id,
      'client_event_id': clientEventId,
      'status': 'valid',
    };
    if (subId != null) {
      paymentData['subscription_id'] = subId;
    }

    await client.from('payments').insert(paymentData);
  }

  /// Get historical payment records for Payment Ledger (Tab 2)
  Future<List<Map<String, dynamic>>> getPaymentHistory({
    String? period = 'this_month', // 'this_month', 'last_month', 'this_year', 'all'
    String? gradeFilter,
    String? searchQuery,
    String? sortBy = 'newest', // 'newest', 'oldest', 'amount_high', 'name'
  }) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');

    var query = client
        .from('payments')
        .select('*, students(id, full_name, phone, grade), subscriptions(notes, group_id, groups(name))')
        .eq('teacher_id', teacher['id']);

    final now = DateTime.now();

    if (period == 'this_month') {
      final start = DateTime(now.year, now.month, 1).toIso8601String();
      query = query.gte('payment_date', start);
    } else if (period == 'last_month') {
      final start = DateTime(now.year, now.month - 1, 1).toIso8601String();
      final end = DateTime(now.year, now.month, 0, 23, 59, 59).toIso8601String();
      query = query.gte('payment_date', start).lte('payment_date', end);
    } else if (period == 'this_year') {
      final start = DateTime(now.year, 1, 1).toIso8601String();
      query = query.gte('payment_date', start);
    }

    final res = await query.order('payment_date', ascending: false);

    var list = List<Map<String, dynamic>>.from(res);

    if (gradeFilter != null && gradeFilter.isNotEmpty && gradeFilter != 'all') {
      list = list.where((p) {
        final student = p['students'] as Map<String, dynamic>?;
        return student?['grade'] == gradeFilter;
      }).toList();
    }

    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final q = searchQuery.trim().toLowerCase();
      list = list.where((p) {
        final student = p['students'] as Map<String, dynamic>?;
        final name = (student?['full_name'] as String? ?? '').toLowerCase();
        final phone = (student?['phone'] as String? ?? '').toLowerCase();
        return name.contains(q) || phone.contains(q);
      }).toList();
    }

    if (sortBy == 'oldest') {
      list.sort((a, b) => (a['payment_date'] ?? '').compareTo(b['payment_date'] ?? ''));
    } else if (sortBy == 'amount_high') {
      list.sort((a, b) => ((b['amount_paid'] as num? ?? 0)).compareTo(a['amount_paid'] as num? ?? 0));
    } else if (sortBy == 'name') {
      list.sort((a, b) {
        final nameA = a['students']?['full_name'] ?? '';
        final nameB = b['students']?['full_name'] ?? '';
        return nameA.compareTo(nameB);
      });
    }

    return list;
  }

  /// Get Payment summary metrics for Tab 2 header
  Future<Map<String, dynamic>> getPaymentSummary({String? period = 'this_month'}) async {
    final teacher = await getCurrentTeacher();
    if (teacher == null) throw Exception('المعلم غير مسجل');

    final payments = await getPaymentHistory(period: period);
    
    num totalCollected = 0;
    final Set<String> paidStudentIds = {};

    for (final p in payments) {
      totalCollected += (p['amount_paid'] as num? ?? 0);
      if (p['student_id'] != null) {
        paidStudentIds.add(p['student_id'] as String);
      }
    }

    final allActiveStudents = await getStudents(statusFilter: 'active');
    final totalActiveStudents = allActiveStudents.length;
    final unpaidCount = totalActiveStudents > paidStudentIds.length ? (totalActiveStudents - paidStudentIds.length) : 0;

    return {
      'total_collected': totalCollected,
      'transactions_count': payments.length,
      'paid_students_count': paidStudentIds.length,
      'unpaid_students_count': unpaidCount,
      'total_active_students': totalActiveStudents,
    };
  }

  String _arabicMonthName(int month) {
    const months = [
      '',
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر'
    ];
    if (month >= 1 && month <= 12) return months[month];
    return '$month';
  }
}
