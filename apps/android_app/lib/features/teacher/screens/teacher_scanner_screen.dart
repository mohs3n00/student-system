import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:data/data.dart';
import 'package:intl/intl.dart';
import 'teacher_courses_groups_screen.dart';
import 'teacher_students_screen.dart';

class _RecentScanItem {
  final String studentName;
  final String timestamp;
  final String message;
  final bool isSuccess;
  final bool isWarning;

  _RecentScanItem({
    required this.studentName,
    required this.timestamp,
    required this.message,
    required this.isSuccess,
    this.isWarning = false,
  });
}

class TeacherScannerScreen extends ConsumerStatefulWidget {
  const TeacherScannerScreen({super.key});

  @override
  ConsumerState<TeacherScannerScreen> createState() => _TeacherScannerScreenState();
}

class _TeacherScannerScreenState extends ConsumerState<TeacherScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
    torchEnabled: false,
  );

  bool _isProcessing = false;
  bool _isTorchOn = false;
  String? _lastScannedToken;
  DateTime? _lastScanTime;

  String? _feedbackMessage;
  bool _feedbackIsSuccess = true;
  bool _feedbackIsWarning = false;
  Timer? _feedbackTimer;

  String? _selectedGroupId;
  DateTime _selectedSessionDate = DateTime.now();
  final List<_RecentScanItem> _recentScans = [];

  // Manual search fallback state
  final _manualSearchCtrl = TextEditingController();
  String _manualQuery = '';

  Timer? _manualSearchDebounce;
  Timer? _syncTimer;
  final List<String> _pendingSyncIds = [];
  final Set<String> _locallyScannedIds = {};

  @override
  void initState() {
    super.initState();
    _syncTimer = Timer.periodic(const Duration(seconds: 3), (_) => _syncPending());
  }

  Future<void> _syncPending() async {
    if (_pendingSyncIds.isEmpty || _selectedGroupId == null) return;
    
    final idsToSync = List<String>.from(_pendingSyncIds);
    _pendingSyncIds.clear();
    
    try {
      final repo = ref.read(teacherRepositoryProvider);
      await repo.recordAttendanceBatch(
        groupId: _selectedGroupId!,
        sessionDate: _selectedSessionDate,
        studentIds: idsToSync,
      );
    } catch (e) {
      // Re-add on failure
      for (final id in idsToSync) {
        if (!_pendingSyncIds.contains(id)) _pendingSyncIds.add(id);
      }
      debugPrint('Sync failed: $e');
    }
  }

  @override
  void dispose() {
    _manualSearchDebounce?.cancel();
    _feedbackTimer?.cancel();
    _syncTimer?.cancel();
    
    // Fire and forget any pending syncs
    if (_pendingSyncIds.isNotEmpty && _selectedGroupId != null) {
      ref.read(teacherRepositoryProvider).recordAttendanceBatch(
        groupId: _selectedGroupId!,
        sessionDate: _selectedSessionDate,
        studentIds: List.from(_pendingSyncIds),
      );
    }

    _manualSearchCtrl.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _showOverlayFeedback(String message, {required bool isSuccess, bool isWarning = false}) {
    _feedbackTimer?.cancel();
    setState(() {
      _feedbackMessage = message;
      _feedbackIsSuccess = isSuccess;
      _feedbackIsWarning = isWarning;
    });

    _feedbackTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() => _feedbackMessage = null);
      }
    });
  }

  void _addRecentScan(String studentName, String message, {required bool isSuccess, bool isWarning = false}) {
    final timeStr = DateFormat('hh:mm:ss a').format(DateTime.now());
    setState(() {
      _recentScans.insert(
        0,
        _RecentScanItem(
          studentName: studentName,
          timestamp: timeStr,
          message: message,
          isSuccess: isSuccess,
          isWarning: isWarning,
        ),
      );
      if (_recentScans.length > 10) {
        _recentScans.removeLast();
      }
    });
  }

  Future<void> _handleBarcode(BarcodeCapture capture) async {
    if (_isProcessing) return;

    final barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final code = barcodes.first.rawValue;
    if (code == null || code.trim().isEmpty) return;

    if (_lastScannedToken == code && _lastScanTime != null) {
      if (DateTime.now().difference(_lastScanTime!).inSeconds < 2) {
        return;
      }
    }


    setState(() {
      _isProcessing = true;
      _lastScannedToken = code;
      _lastScanTime = DateTime.now();
    });

    final repo = ref.read(teacherRepositoryProvider);

    try {
      // Resolve student locally from cached provider
      final studentsAsync = ref.read(teacherStudentsListProvider(const TeacherStudentsFilter(status: 'active')));
      final students = studentsAsync.valueOrNull ?? [];
      
      final student = students.firstWhere(
        (s) => s['qr_token'] == code, 
        orElse: () => <String, dynamic>{},
      );

      if (student.isEmpty) {
        throw Exception('رمز QR غير صالح أو غير معروف');
      }

      final studentId = student['id'] as String;
      final studentName = student['full_name'] as String? ?? 'الطالب';
      final grade = student['grade'] as String? ?? '';

      String? targetGroupId = _selectedGroupId;
      final enrollments = student['enrollments'] as List<dynamic>? ?? [];
      
      if (targetGroupId == null) {
        final activeGroups = enrollments.where((e) => e['status'] == 'active').toList();
        
        if (activeGroups.isEmpty) {
          throw Exception('الطالب غير مسجل في أي مجموعة حالياً.');
        } else {
          // Auto-select the first active group for this session
          targetGroupId = activeGroups.first['group_id'] as String;
          if (mounted) {
            setState(() {
              _selectedGroupId = targetGroupId;
            });
            _showOverlayFeedback('تم تحديد المجموعة تلقائياً بناءً على أول طالب.', isSuccess: true);
          }
        }
      } else {
         // Verify enrollment in the selected group
         final inGroup = enrollments.any((e) => e['status'] == 'active' && e['group_id'] == targetGroupId);
         if (!inGroup) {
            throw Exception('الطالب غير مسجل في هذه المجموعة');
         }
      }

      // Duplicate check locally
      if (_locallyScannedIds.contains(studentId)) {
        throw Exception('تم تسجيل حضور الطالب مسبقًا لهذا اليوم');
      }

      // Add to local scan tracking and queue
      _locallyScannedIds.add(studentId);
      if (!_pendingSyncIds.contains(studentId)) {
        _pendingSyncIds.add(studentId);
      }

      final nowStr = DateFormat('hh:mm a').format(DateTime.now());
      _showOverlayFeedback('✓ تم تسجيل الحضور\n$studentName • $grade • $nowStr', isSuccess: true);
      _addRecentScan(studentName, 'حاضر ($nowStr)', isSuccess: true);
    } catch (e) {
      final err = e.toString().replaceAll('Exception: ', '');
      if (err.contains('غير مسجل في هذه المجموعة')) {
        _showOverlayFeedback('🟠 الطالب غير مسجل في هذه المجموعة', isSuccess: false, isWarning: true);
        _addRecentScan('طالب غير مسجل', 'غير مقيد بالمجموعة', isSuccess: false, isWarning: true);
      } else if (err.contains('بالفعل لهذا اليوم') || err.contains('مسبقًا')) {
        _showOverlayFeedback('🔴 تم تسجيل حضور الطالب مسبقًا لهذا اليوم', isSuccess: false);
        _addRecentScan('طالب مسجل', 'حضور مسجل مسبقاً', isSuccess: false);
      } else {
        _showOverlayFeedback('🔴 رمز QR غير صالح أو غير معروف', isSuccess: false);
        _addRecentScan('رمز غير معروف', err, isSuccess: false);
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _recordManualAttendance(Map<String, dynamic> student) async {
    if (_selectedGroupId == null) {
      _showOverlayFeedback('الرجاء اختيار المجموعة أولاً.', isSuccess: false, isWarning: true);
      return;
    }

    final studentId = student['id'] as String;
    final studentName = student['full_name'] as String? ?? 'الطالب';
    final grade = student['grade'] as String? ?? '';

    setState(() => _isProcessing = true);
    final repo = ref.read(teacherRepositoryProvider);

    try {
      await repo.recordAttendanceForStudent(
        studentId: studentId,
        groupId: _selectedGroupId!,
        status: 'present',
        sessionDate: _selectedSessionDate,
      );

      final nowStr = DateFormat('hh:mm a').format(DateTime.now());
      _showOverlayFeedback('✓ تم تسجيل الحضور يدوياً\n$studentName • $grade • $nowStr', isSuccess: true);
      _addRecentScan(studentName, 'حضور يدوي ($nowStr)', isSuccess: true);
      _manualSearchCtrl.clear();
      setState(() => _manualQuery = '');
    } catch (e) {
      final err = e.toString().replaceAll('Exception: ', '');
      _showOverlayFeedback('✕ تعذر التسجيل: $err', isSuccess: false);
      _addRecentScan(studentName, err, isSuccess: false);
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _openManualCheckinDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        padding: EdgeInsets.only(
          top: 20,
          left: 16,
          right: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Consumer(
          builder: (context, ref, _) {
            final studentsAsync = ref.watch(teacherStudentsListProvider(TeacherStudentsFilter(
              status: 'active',
              query: _manualQuery,
            )));

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('تسجيل حضور يدوي بالاسم أو الهاتف', style: AppTypography.pageTitle.copyWith(fontSize: 16)),
                    IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _manualSearchCtrl,
                  autofocus: true,
                  onChanged: (val) {
                    if (_manualSearchDebounce?.isActive ?? false) _manualSearchDebounce!.cancel();
                    _manualSearchDebounce = Timer(const Duration(milliseconds: 500), () {
                      if (mounted) setState(() => _manualQuery = val.trim());
                    });
                  },
                  decoration: const InputDecoration(
                    hintText: 'ابحث باسم الطالب أو رقم الهاتف...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 12),

                Expanded(
                  child: studentsAsync.when(
                    data: (students) {
                      if (students.isEmpty) {
                        return const Center(child: Text('لا توجد نتائج مطابقة.'));
                      }

                      return ListView.separated(
                        itemCount: students.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final s = students[index];
                          final name = s['full_name'] as String? ?? 'طالب';
                          final grade = s['grade'] as String? ?? '-';
                          final phone = s['phone'] as String? ?? '-';

                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(name, style: AppTypography.cardTitle.copyWith(fontSize: 14)),
                            subtitle: Text('$grade • هاتف: $phone', style: AppTypography.caption),
                            trailing: ElevatedButton(
                              onPressed: () {
                                Navigator.pop(context);
                                _recordManualAttendance(s);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              ),
                              child: const Text('تسجيل حضور'),
                            ),
                          );
                        },
                      );
                    },
                    loading: () => const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Center(child: Text('Error: $e')),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groupsAsync = ref.watch(teacherGroupsProvider);


    return Column(
      children: [
        // Top Context Selector Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: AppColors.surface,
          child: groupsAsync.when(
            data: (groups) {
              if (groups.isEmpty) {
                return Text('لا توجد مجموعات دراسية نشطة. أضف مجموعة أولاً.', style: AppTypography.caption.copyWith(color: AppColors.error));
              }

              if (_selectedGroupId == null && groups.isNotEmpty) {
                _selectedGroupId = groups.first['id'] as String;
              }

              return Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.class_rounded, color: AppColors.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedGroupId,
                            isExpanded: true,
                            hint: const Text('اختر المجموعة لأخذ الحضور'),
                            items: groups.map((g) {
                              final name = g['name'] as String;
                              final enrolled = g['active_enrolled_count'] as int? ?? 0;
                              final capacity = g['capacity'] as int? ?? 150;

                              return DropdownMenuItem(
                                value: g['id'] as String,
                                child: Text(
                                  '$name • $enrolled/$capacity طالب',
                                  style: AppTypography.cardTitle.copyWith(fontSize: 14),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setState(() {
                                _selectedGroupId = val;
                                _locallyScannedIds.clear();
                                _lastScannedToken = null;
                              });
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        onTap: () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate: _selectedSessionDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2030),
                          );
                          if (date != null && mounted) {
                            setState(() => _selectedSessionDate = date);
                          }
                        },
                        child: Row(
                          children: [
                            Text('تاريخ الحصة: ${DateFormat('yyyy-MM-dd').format(_selectedSessionDate)}', style: AppTypography.caption.copyWith(color: AppColors.textSecondary, fontSize: 11)),
                            const SizedBox(width: 4),
                            const Icon(Icons.edit_calendar_rounded, size: 14, color: AppColors.primary),
                          ],
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _openManualCheckinDialog,
                        icon: const Icon(Icons.search_rounded, size: 14),
                        label: const Text('تسجيل يدوي بالاسم'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          minimumSize: Size.zero,
                          textStyle: AppTypography.button.copyWith(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
            loading: () => const SizedBox(height: 30, child: Center(child: CircularProgressIndicator())),
            error: (e, _) => Text('Error: $e', style: const TextStyle(color: AppColors.error)),
          ),
        ),

        // Continuous Camera Scanner Section
        Expanded(
          flex: 5,
          child: Container(
            color: Colors.black,
            child: Stack(
              children: [
                MobileScanner(
                  controller: _controller,
                  onDetect: _handleBarcode,
                ),

                // Scanner Target Box
                Center(
                  child: Container(
                    width: 230,
                    height: 230,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: _feedbackMessage != null
                            ? (_feedbackIsSuccess
                                ? AppColors.success
                                : (_feedbackIsWarning ? Colors.orange : AppColors.error))
                            : Colors.white.withValues(alpha: 0.85),
                        width: 2.5,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: _isProcessing
                        ? const Center(child: CircularProgressIndicator(color: Colors.white))
                        : null,
                  ),
                ),

                // Torch and Switch Camera Controls
                Positioned(
                  top: 16,
                  left: 16,
                  child: CircleAvatar(
                    backgroundColor: Colors.black.withValues(alpha: 0.6),
                    child: IconButton(
                      icon: Icon(
                        _isTorchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                        color: _isTorchOn ? Colors.amber : Colors.white,
                      ),
                      onPressed: () {
                        _controller.toggleTorch();
                        setState(() => _isTorchOn = !_isTorchOn);
                      },
                    ),
                  ),
                ),

                Positioned(
                  top: 16,
                  right: 16,
                  child: CircleAvatar(
                    backgroundColor: Colors.black.withValues(alpha: 0.6),
                    child: IconButton(
                      icon: const Icon(Icons.flip_camera_ios_rounded, color: Colors.white),
                      onPressed: () => _controller.switchCamera(),
                    ),
                  ),
                ),

                // Instant Flash Feedback Banner
                if (_feedbackMessage != null)
                  Positioned(
                    top: 70,
                    left: 16,
                    right: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: _feedbackIsSuccess
                            ? AppColors.success
                            : (_feedbackIsWarning ? Colors.orange : AppColors.error),
                        borderRadius: AppRadius.mdRadius,
                        boxShadow: AppShadows.elevated,
                      ),
                      child: Text(
                        _feedbackMessage!,
                        style: AppTypography.cardTitle.copyWith(color: Colors.white, fontSize: 13.5),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),

                Positioned(
                  bottom: 12,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: AppRadius.fullRadius,
                      ),
                      child: Text(
                        'الكاميرا تعمل باستمرار • وجّه الكود للمسح الفوري',
                        style: AppTypography.caption.copyWith(color: Colors.white, fontSize: 11),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Recent Scans Mini List
        Expanded(
          flex: 4,
          child: Container(
            color: AppColors.surface,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.history_rounded, size: 18, color: AppColors.textSecondary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'آخر عمليات التحضير (${_recentScans.length})', 
                        style: AppTypography.cardTitle.copyWith(fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (_recentScans.isNotEmpty) ...[
                      InkWell(
                        onTap: () => setState(() => _recentScans.clear()),
                        child: Text('مسح السجل', style: AppTypography.caption.copyWith(color: AppColors.textMuted)),
                      ),
                      const SizedBox(width: 8),
                    ],
                    ElevatedButton.icon(
                      onPressed: () async {
                        if (_selectedGroupId == null) {
                          _showOverlayFeedback('الرجاء اختيار المجموعة أولاً.', isSuccess: false, isWarning: true);
                          return;
                        }
                        setState(() => _isProcessing = true);
                        try {
                          await _syncPending();
                          final repo = ref.read(teacherRepositoryProvider);
                          final absentCount = await repo.closeSessionAndMarkAbsences(_selectedGroupId!, _selectedSessionDate);
                          _showOverlayFeedback('تم اعتماد الغياب لـ $absentCount طالب لم يحضروا.', isSuccess: true);
                        } catch (e) {
                          _showOverlayFeedback('تعذر التسجيل: $e', isSuccess: false);
                        } finally {
                          if (mounted) setState(() => _isProcessing = false);
                        }
                      },
                      icon: const Icon(Icons.check_circle_outline, size: 16),
                      label: const Text('اعتماد غياب الباقين'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        minimumSize: Size.zero,
                        textStyle: AppTypography.button.copyWith(fontSize: 11),
                        backgroundColor: AppColors.error,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Divider(height: 1),

                Expanded(
                  child: _recentScans.isEmpty
                      ? Center(
                          child: Text(
                            'ستظهر عمليات الحضور المسجلة هنا مباشرة.',
                            style: AppTypography.caption.copyWith(color: AppColors.textMuted),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _recentScans.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = _recentScans[index];
                            final iconColor = item.isSuccess
                                ? AppColors.success
                                : (item.isWarning ? Colors.orange : AppColors.error);

                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6.0),
                              child: Row(
                                children: [
                                  Icon(
                                    item.isSuccess
                                        ? Icons.check_circle_rounded
                                        : (item.isWarning ? Icons.warning_rounded : Icons.cancel_rounded),
                                    color: iconColor,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.studentName,
                                          style: AppTypography.cardTitle.copyWith(fontSize: 13),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          item.message,
                                          style: AppTypography.caption.copyWith(
                                            color: iconColor,
                                            fontSize: 11,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    item.timestamp,
                                    style: AppTypography.caption.copyWith(color: AppColors.textMuted, fontSize: 10),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
