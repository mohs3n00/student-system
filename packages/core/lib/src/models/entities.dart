/// Core domain models for the Student Management System.
///
/// These are pure Dart classes with no Flutter or database dependencies.
/// They represent the business entities shared between Windows and Android apps.
library;

import 'package:core/src/models/enums.dart';

// ── Organization ──────────────────────────────────────────────────────────────

class Organization {
  const Organization({
    required this.id,
    required this.name,
    required this.type,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final OrganizationType type;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}

// ── Profile ───────────────────────────────────────────────────────────────────

class Profile {
  const Profile({
    required this.id,
    required this.fullName,
    required this.role,
    required this.createdAt,
    required this.updatedAt,
    this.phone,
    this.organizationId,
  });

  final String id;
  final String fullName;
  final String? phone;
  final UserRole role;
  final String? organizationId;
  final DateTime createdAt;
  final DateTime updatedAt;
}

// ── License ───────────────────────────────────────────────────────────────────

class License {
  const License({
    required this.id,
    required this.licenseKey,
    required this.status,
    required this.plan,
    required this.maxStudents,
    required this.issuedAt,
    required this.expiresAt,
    required this.createdAt,
    this.teacherId,
    this.organizationId,
    this.graceUntil,
    this.activatedAt,
  });

  final String id;
  final String licenseKey;
  final String? teacherId;
  final String? organizationId;
  final LicenseStatus status;
  final String plan;
  final int maxStudents;
  final DateTime issuedAt;
  final DateTime expiresAt;
  final DateTime? graceUntil;
  final DateTime? activatedAt;
  final DateTime createdAt;

  bool get isActive => status == LicenseStatus.active;
  bool get isExpired => status == LicenseStatus.expired || DateTime.now().isAfter(expiresAt);
  bool get isInGrace => graceUntil != null && DateTime.now().isBefore(graceUntil!);
  bool get allowsEditing => isActive || isInGrace;
}

// ── Teacher ───────────────────────────────────────────────────────────────────

class Teacher {
  const Teacher({
    required this.id,
    required this.profileId,
    required this.organizationId,
    required this.displayName,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.specialty,
    this.deletedAt,
  });

  final String id;
  final String profileId;
  final String organizationId;
  final String displayName;
  final String? specialty;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}

// ── Parent ────────────────────────────────────────────────────────────────────

class Parent {
  const Parent({
    required this.id,
    required this.organizationId,
    required this.fullName,
    required this.phone,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.profileId,
    this.phoneSecondary,
    this.deletedAt,
  });

  final String id;
  final String? profileId; // null until parent logs in for first time
  final String organizationId;
  final String fullName;
  final String phone;
  final String? phoneSecondary;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get hasAccount => profileId != null;
}

// ── Student ───────────────────────────────────────────────────────────────────

class Student {
  const Student({
    required this.id,
    required this.organizationId,
    required this.fullName,
    required this.status,
    required this.qrToken,
    required this.createdAt,
    required this.updatedAt,
    this.phone,
    this.grade,
    this.stage,
    this.track,
    this.academicYear,
    this.school,
    this.notes,
    this.deletedAt,
  });

  final String id;
  final String organizationId;
  final String fullName;
  final String? phone;
  final String? grade;
  final String? stage;
  final String? track;
  final String? academicYear;
  final String? school;
  final String? notes;
  final StudentStatus status;
  final String qrToken; // Used for "teacher scans student" workflow
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isActive => status == StudentStatus.active;
}

// ── Course ────────────────────────────────────────────────────────────────────

class Course {
  const Course({
    required this.id,
    required this.organizationId,
    required this.teacherId,
    required this.name,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.subject,
    this.deletedAt,
  });

  final String id;
  final String organizationId;
  final String teacherId;
  final String name;
  final String? description;
  final String? subject;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}

// ── Group ─────────────────────────────────────────────────────────────────────

class Group {
  const Group({
    required this.id,
    required this.organizationId,
    required this.courseId,
    required this.teacherId,
    required this.name,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.scheduleDays = const [],
    this.scheduleTime,
    this.capacity,
    this.billingCycle = BillingCycle.monthly,
    this.billingMode = BillingMode.advance,
    this.dueDay = 1,
    this.gracePeriodDays = 3,
    this.price = 0.0,
    this.deletedAt,
  });

  final String id;
  final String organizationId;
  final String courseId;
  final String teacherId;
  final String name;
  final List<String> scheduleDays; // ['saturday', 'monday']
  final String? scheduleTime;     // HH:MM format
  final int? capacity;
  final BillingCycle billingCycle;
  final BillingMode billingMode;
  final int dueDay;
  final int gracePeriodDays;
  final double price;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
}

// ── Enrollment ────────────────────────────────────────────────────────────────

class Enrollment {
  const Enrollment({
    required this.id,
    required this.organizationId,
    required this.studentId,
    required this.courseId,
    required this.groupId,
    required this.teacherId,
    required this.status,
    required this.enrolledAt,
    required this.createdAt,
    required this.updatedAt,
    this.customPrice,
    this.customGracePeriodDays,
    this.deletedAt,
  });

  final String id;
  final String organizationId;
  final String studentId;
  final String courseId;
  final String groupId;
  final String teacherId;
  final EnrollmentStatus status;
  final DateTime enrolledAt;
  final double? customPrice;
  final int? customGracePeriodDays;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isActive => status == EnrollmentStatus.active;
}

// ── Subscription ──────────────────────────────────────────────────────────────

class Subscription {
  const Subscription({
    required this.id,
    required this.organizationId,
    required this.studentId,
    required this.courseId,
    required this.teacherId,
    required this.groupId,
    required this.startDate,
    required this.endDate,
    required this.amount,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.dueDate,
    this.graceUntilDate,
    this.notes,
    this.deletedAt,
  });

  final String id;
  final String organizationId;
  final String studentId;
  final String courseId;
  final String teacherId;
  final String groupId;
  final DateTime startDate;
  final DateTime endDate;
  final double amount;
  final DateTime? dueDate;
  final DateTime? graceUntilDate;
  final SubscriptionStatus status;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isPaid => status == SubscriptionStatus.paid;
  bool get isOverdue => status == SubscriptionStatus.overdue;
}

// ── Payment ───────────────────────────────────────────────────────────────────

class Payment {
  const Payment({
    required this.id,
    required this.organizationId,
    required this.subscriptionId,
    required this.studentId,
    required this.teacherId,
    required this.amountPaid,
    required this.paymentDate,
    required this.createdAt,
    required this.updatedAt,
    this.paymentMethod,
    this.notes,
    this.recordedBy,
    this.status = PaymentStatus.valid,
    this.clientEventId,
  });

  final String id;
  final String organizationId;
  final String subscriptionId;
  final String studentId;
  final String teacherId;
  final double amountPaid;
  final DateTime paymentDate;
  final String? paymentMethod;
  final String? notes;
  final String? recordedBy;
  final PaymentStatus status;
  final String? clientEventId;
  final DateTime createdAt;
  final DateTime updatedAt;
}

// ── Session ───────────────────────────────────────────────────────────────────

class Session {
  const Session({
    required this.id,
    required this.organizationId,
    required this.groupId,
    required this.courseId,
    required this.teacherId,
    required this.sessionDate,
    required this.startTime,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    this.endTime,
    this.notes,
    this.deletedAt,
  });

  final String id;
  final String organizationId;
  final String groupId;
  final String courseId;
  final String teacherId;
  final DateTime sessionDate;
  final DateTime startTime;
  final DateTime? endTime;
  final SessionStatus status;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isActive => status == SessionStatus.active;
}

// ── Attendance ────────────────────────────────────────────────────────────────

class Attendance {
  const Attendance({
    required this.id,
    required this.organizationId,
    required this.sessionId,
    required this.studentId,
    required this.groupId,
    required this.teacherId,
    required this.status,
    required this.recordedAt,
    required this.clientEventId,
    required this.createdAt,
    required this.updatedAt,
    this.recordedByDevice,
    this.syncedAt,
  });

  final String id;
  final String organizationId;
  final String sessionId;
  final String studentId;
  final String groupId;
  final String teacherId;
  final AttendanceStatus status;
  final DateTime recordedAt;
  final String clientEventId; // UUID — idempotency key for offline sync
  final String? recordedByDevice;
  final DateTime? syncedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isSynced => syncedAt != null;
}
