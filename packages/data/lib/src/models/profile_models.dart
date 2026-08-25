import 'package:data/src/local/database/app_database.dart';

class StudentProfileOverview {
  const StudentProfileOverview({
    required this.student,
    this.parent,
    this.relationship,
  });

  final LocalStudentsTableData student;
  final LocalParentsTableData? parent;
  final String? relationship;
}

class StudentEnrollmentDetail {
  const StudentEnrollmentDetail({
    required this.enrollment,
    required this.course,
    required this.group,
  });

  final LocalEnrollmentsTableData enrollment;
  final LocalCoursesTableData course;
  final LocalGroupsTableData group;
}

class AttendanceStats {
  const AttendanceStats({
    required this.totalSessions,
    required this.present,
    required this.absent,
    required this.late,
  });

  final int totalSessions;
  final int present;
  final int absent;
  final int late;

  double get presentPercentage =>
      totalSessions == 0 ? 0.0 : (present / totalSessions) * 100;
}

class RecentAttendanceDetail {
  const RecentAttendanceDetail({
    required this.attendance,
    required this.session,
    required this.groupName,
    required this.courseName,
  });

  final LocalAttendanceTableData attendance;
  final LocalSessionsTableData session;
  final String groupName;
  final String courseName;
}

class SubscriptionPaymentDetail {
  const SubscriptionPaymentDetail({
    required this.subscription,
    required this.courseName,
    required this.groupName,
    required this.totalPaid,
  });

  final LocalSubscriptionsTableData subscription;
  final String courseName;
  final String groupName;
  final double totalPaid;
}
