/// All domain enumerations for the Student Management System.
library;

enum OrganizationType {
  individual,
  center;

  String get displayName => switch (this) {
        individual => 'Individual Teacher',
        center => 'Educational Center',
      };
}

enum UserRole {
  teacher,
  parent,
  admin;

  String get displayName => switch (this) {
        teacher => 'Teacher',
        parent => 'Parent',
        admin => 'Administrator',
      };
}

enum LicenseStatus {
  active,
  grace,
  expired,
  suspended,
  revoked;

  bool get allowsWrite => this == active || this == grace;
}

enum StudentStatus {
  active,
  inactive,
  suspended;

  String get displayName => switch (this) {
        active => 'Active',
        inactive => 'Inactive',
        suspended => 'Suspended',
      };
}

enum EnrollmentStatus {
  active,
  inactive,
  suspended,
  completed;

  String get displayName => switch (this) {
        active => 'Active',
        inactive => 'Inactive',
        suspended => 'Suspended',
        completed => 'Completed',
      };
}

enum SubscriptionStatus {
  paid,
  due,
  gracePeriod,
  overdue,
  waived,
  cancelled;

  String get displayName => switch (this) {
        paid => 'Paid',
        due => 'Due',
        gracePeriod => 'Grace Period',
        overdue => 'Overdue',
        waived => 'Waived',
        cancelled => 'Cancelled',
      };

  bool get requiresAction => this == due || this == overdue || this == gracePeriod;
}

enum PaymentStatus {
  valid,
  voided;
}

enum BillingCycle {
  monthly,
  weekly,
  course;
}

enum BillingMode {
  advance,
  arrears;
}

enum SessionStatus {
  scheduled,
  active,
  completed,
  cancelled;

  String get displayName => switch (this) {
        scheduled => 'Scheduled',
        active => 'Active',
        completed => 'Completed',
        cancelled => 'Cancelled',
      };
}

enum AttendanceStatus {
  present,
  absent,
  late,
  excused;

  String get displayName => switch (this) {
        present => 'Present',
        absent => 'Absent',
        late => 'Late',
        excused => 'Excused',
      };

  String get displayNameAr => switch (this) {
        present => 'حاضر',
        absent => 'غائب',
        late => 'متأخر',
        excused => 'معذور',
      };
}

enum SyncStatus {
  pending,
  processing,
  synced,
  failed;
}

enum SyncOperation {
  insert,
  update,
  delete;
}
