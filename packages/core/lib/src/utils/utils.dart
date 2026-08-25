/// Utility helpers for the Student Management System.
library;

import 'package:intl/intl.dart';

// ── Date / Time ───────────────────────────────────────────────────────────────

class DateUtils {
  DateUtils._();

  static final DateFormat _dateFormatter = DateFormat('yyyy-MM-dd');
  static final DateFormat _timeFormatter = DateFormat('HH:mm');
  static final DateFormat _displayDateFormatter = DateFormat('d MMM yyyy');
  static final DateFormat _displayDateFormatterAr = DateFormat('d MMM yyyy', 'ar');
  static final DateFormat _displayDateTimeFormatter = DateFormat('d MMM yyyy, HH:mm');

  static String toIso8601(DateTime dt) => dt.toIso8601String();
  static String toDateString(DateTime dt) => _dateFormatter.format(dt);
  static String toTimeString(DateTime dt) => _timeFormatter.format(dt);
  static String toDisplayDate(DateTime dt) => _displayDateFormatter.format(dt);
  static String toDisplayDateAr(DateTime dt) => _displayDateFormatterAr.format(dt);
  static String toDisplayDateTime(DateTime dt) => _displayDateTimeFormatter.format(dt);

  static DateTime startOfMonth(DateTime dt) => DateTime(dt.year, dt.month, 1);
  static DateTime endOfMonth(DateTime dt) => DateTime(dt.year, dt.month + 1, 0, 23, 59, 59);
  static DateTime startOfDay(DateTime dt) => DateTime(dt.year, dt.month, dt.day);
  static DateTime endOfDay(DateTime dt) => DateTime(dt.year, dt.month, dt.day, 23, 59, 59);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool isToday(DateTime dt) => isSameDay(dt, DateTime.now());
}

// ── String ────────────────────────────────────────────────────────────────────

class StringUtils {
  StringUtils._();

  static bool isNullOrEmpty(String? s) => s == null || s.trim().isEmpty;
  static String initials(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  /// Masks a phone number: +201234567890 → +20*****7890
  static String maskPhone(String phone) {
    if (phone.length < 6) return phone;
    final visible = phone.substring(phone.length - 4);
    final masked = '*' * (phone.length - 4 - (phone.startsWith('+') ? 3 : 0));
    return phone.startsWith('+')
        ? '${phone.substring(0, 3)}$masked$visible'
        : '$masked$visible';
  }
}

// ── Number ────────────────────────────────────────────────────────────────────

class NumberUtils {
  NumberUtils._();

  static String formatCurrency(double amount, {String symbol = 'EGP'}) {
    final formatted = NumberFormat('#,##0.00').format(amount);
    return '$formatted $symbol';
  }

  static String formatPercent(double value, {int decimals = 1}) =>
      '${value.toStringAsFixed(decimals)}%';
}

// ── Result type (simple Either-like) ─────────────────────────────────────────

sealed class Result<T> {
  const Result();
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

final class Err<T> extends Result<T> {
  const Err(this.error);
  final Exception error;
}

extension ResultExtensions<T> on Result<T> {
  bool get isOk => this is Ok<T>;
  bool get isErr => this is Err<T>;

  T get value => (this as Ok<T>).value;
  Exception get error => (this as Err<T>).error;

  T? get valueOrNull => isOk ? value : null;

  R fold<R>(R Function(T value) onOk, R Function(Exception error) onErr) =>
      switch (this) {
        Ok<T>(:final value) => onOk(value),
        Err<T>(:final error) => onErr(error),
      };
}
