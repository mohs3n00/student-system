import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';

class ParentAppException implements Exception {
  final String message;
  ParentAppException(this.message);
  
  @override
  String toString() => message;
}

class ParentRepository {
  final SupabaseClient supabase;

  ParentRepository({required this.supabase});

  String _mapError(dynamic error) {
    if (error is SocketException || error.toString().contains('SocketException')) {
      return 'تعذر الاتصال بالخادم.';
    }
    if (error is PostgrestException) {
      if (error.code == 'PGRST301') return 'انتهت جلسة الدخول. يرجى تسجيل الدخول مرة أخرى.';
      return 'حدث خطأ غير متوقع.';
    }
    return 'حدث خطأ غير متوقع.';
  }

  Future<List<Map<String, dynamic>>> getAuthorizedChildren() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) throw ParentAppException('انتهت جلسة الدخول. يرجى تسجيل الدخول مرة أخرى.');

      // Find the parent record linked to this auth profile
      final parentRes = await supabase
          .from('parents')
          .select('id')
          .eq('profile_id', user.id)
          .maybeSingle();

      if (parentRes == null) {
        throw ParentAppException('لا يوجد حساب ولي أمر مرتبط بهذا المستخدم.');
      }

      final parentId = parentRes['id'];

      // Fetch students via student_parents
      final studentsRes = await supabase
          .from('student_parents')
          .select('students(id, full_name, grade, school, status)')
          .eq('parent_id', parentId);

      return (studentsRes as List).map((e) => e['students'] as Map<String, dynamic>).toList();
    } catch (e) {
      if (e is ParentAppException) rethrow;
      throw ParentAppException(_mapError(e));
    }
  }

  Future<Map<String, dynamic>> getChildOverview(String childId) async {
    try {
      final studentRes = await supabase
          .from('students')
          .select('id, full_name, grade, school, status, notes, qr_token')
          .eq('id', childId)
          .single();
      return studentRes;
    } catch (e) {
      throw ParentAppException(_mapError(e));
    }
  }

  Future<List<Map<String, dynamic>>> getChildAcademicData(String childId) async {
    try {
      final enrollments = await supabase
          .from('enrollments')
          .select('status, enrolled_at, courses(name, subject), groups(name, schedule_days, schedule_time)')
          .eq('student_id', childId);
      
      return (enrollments as List).cast<Map<String, dynamic>>();
    } catch (e) {
      throw ParentAppException(_mapError(e));
    }
  }

  Future<List<Map<String, dynamic>>> getChildAttendance(String childId) async {
    try {
      final attendance = await supabase
          .from('attendance')
          .select('status, recorded_at, sessions(session_date, start_time, end_time, groups(name), courses(name))')
          .eq('student_id', childId)
          .order('recorded_at', ascending: false);
      
      return (attendance as List).cast<Map<String, dynamic>>();
    } catch (e) {
      throw ParentAppException(_mapError(e));
    }
  }

  Future<List<Map<String, dynamic>>> getChildPayments(String childId) async {
    try {
      final payments = await supabase
          .from('payments')
          .select('amount_paid, payment_date, payment_method, notes, subscriptions(amount, start_date, end_date)')
          .eq('student_id', childId)
          .order('payment_date', ascending: false);
      
      return (payments as List).cast<Map<String, dynamic>>();
    } catch (e) {
      throw ParentAppException(_mapError(e));
    }
  }

  Future<List<Map<String, dynamic>>> getChildSubscriptions(String childId) async {
    try {
      final subscriptions = await supabase
          .from('subscriptions')
          .select('start_date, end_date, amount, status, notes, courses(name), groups(name)')
          .eq('student_id', childId)
          .order('start_date', ascending: false);
      
      return (subscriptions as List).cast<Map<String, dynamic>>();
    } catch (e) {
      throw ParentAppException(_mapError(e));
    }
  }
}
