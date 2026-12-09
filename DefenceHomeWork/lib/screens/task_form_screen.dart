import 'package:flutter/material.dart';
import '../models/task_models.dart';
import '../services/task_storage_service.dart';
import '../widgets/risk_badge.dart';

/// 과제 등록 및 수정 화면 (F-01 역산 미리보기 + F-02 유형별 단계 체크리스트 자동 생성)
class TaskFormScreen extends StatefulWidget {
  final Task? existingTask;
  final DateTime? initialReferenceTime;
  final Set<int> excludedWeekdays;

  const TaskFormScreen({
    super.key,
    this.existingTask,
    this.initialReferenceTime,
    this.excludedWeekdays = const {},
  });

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _hoursController;
  late final TextEditingController _minutesController;

  late TaskCategory _selectedCategory;
  late DateTime _selectedDueDate;
  late List<String> _previewSteps;
  bool _customizeSteps = false;
  final TextEditingController _newStepController = TextEditingController();

  bool get _isEditing => widget.existingTask != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTask;
    final now = widget.initialReferenceTime ?? DateTime.now();

    _titleController = TextEditingController(text: existing?.title ?? '');
    final initialTotalMinutes = existing?.estimatedMinutes ?? 180; // 기본 3시간
    _hoursController = TextEditingController(
      text: (initialTotalMinutes ~/ 60).toString(),
    );
    _minutesController = TextEditingController(
      text: (initialTotalMinutes % 60).toString(),
    );

    _selectedCategory = existing?.category ?? TaskCategory.coding;
    _selectedDueDate = existing?.dueDate ??
        DateTime(now.year, now.month, now.day, 23, 59)
            .add(const Duration(days: 3));

    if (existing != null) {
      _previewSteps = existing.subTasks.map((s) => s.title).toList();
      _customizeSteps = true;
    } else {
      _previewSteps = TaskStorageService.buildSmartStepTitles(
        category: _selectedCategory,
        title: _titleController.text,
        estimatedMinutes: initialTotalMinutes,
      );
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _hoursController.dispose();
    _minutesController.dispose();
    _newStepController.dispose();
    super.dispose();
  }

  int get _enteredEstimatedMinutes {
    final hours = int.tryParse(_hoursController.text.trim()) ?? 0;
    final mins = int.tryParse(_minutesController.text.trim()) ?? 0;
    return (hours * 60) + mins;
  }

  void _onCategoryChanged(TaskCategory category) {
    setState(() {
      _selectedCategory = category;
      if (!_isEditing && !_customizeSteps) {
        _previewSteps = TaskStorageService.buildSmartStepTitles(
          category: category,
          title: _titleController.text,
          estimatedMinutes: _enteredEstimatedMinutes,
        );
      }
    });
  }

  void _applyQuickPresetMinutes(int totalMinutes) {
    setState(() {
      _hoursController.text = (totalMinutes ~/ 60).toString();
      _minutesController.text = (totalMinutes % 60).toString();
      if (!_isEditing && !_customizeSteps) {
        _previewSteps = TaskStorageService.buildSmartStepTitles(
          category: _selectedCategory,
          title: _titleController.text,
          estimatedMinutes: totalMinutes,
        );
      }
    });
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDueDate,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 365)),
      helpText: '과제 마감일 선택',
      confirmText: '선택 완료',
      cancelText: '취소',
    );
    if (picked != null) {
      setState(() {
        _selectedDueDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          23,
          59,
        );
      });
    }
  }

  void _addCustomStep() {
    final text = _newStepController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _customizeSteps = true;
      _previewSteps.add(text);
      _newStepController.clear();
    });
  }

  void _saveTask() {
    if (!_formKey.currentState!.validate()) return;
    final totalMinutes = _enteredEstimatedMinutes;
    if (totalMinutes <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('예상 소요 시간을 1분 이상 입력해 주세요.')),
      );
      return;
    }

    final existing = widget.existingTask;
    final taskId =
        existing?.id ?? 'task_${DateTime.now().millisecondsSinceEpoch}';

    List<SubTask> subTasks;
    if (existing != null) {
      // 기존 체크 상태 유지 + 새 항목 반영
      subTasks = List.generate(_previewSteps.length, (index) {
        final stepTitle = _previewSteps[index];
        final matched = existing.subTasks
            .where((s) => s.title == stepTitle)
            .toList();
        return SubTask(
          id: matched.isNotEmpty ? matched.first.id : '${taskId}_step_$index',
          taskId: taskId,
          title: stepTitle,
          isChecked: matched.isNotEmpty ? matched.first.isChecked : false,
        );
      });
    } else {
      subTasks = _previewSteps.isNotEmpty
          ? List.generate(_previewSteps.length, (index) {
              return SubTask(
                id: '${taskId}_step_$index',
                taskId: taskId,
                title: _previewSteps[index],
                isChecked: false,
              );
            })
          : TaskStorageService.generateSmartSubTasks(
              taskId,
              _selectedCategory,
              title: _titleController.text.trim(),
              estimatedMinutes: totalMinutes,
            );
    }

    final resultTask = Task(
      id: taskId,
      title: _titleController.text.trim(),
      category: _selectedCategory,
      dueDate: _selectedDueDate,
      estimatedMinutes: totalMinutes,
      completedMinutes: existing?.completedMinutes ?? 0,
      isDone: existing?.isDone ?? false,
      subTasks: subTasks,
      createdAt: existing?.createdAt ?? DateTime.now(),
    );

    Navigator.of(context).pop(resultTask);
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.initialReferenceTime ?? DateTime.now();
    final previewMinutes =
        _enteredEstimatedMinutes > 0 ? _enteredEstimatedMinutes : 60;

    // 실시간 백워드 역산 미리보기용 임시 Task 객체
    final previewTask = Task(
      id: 'preview',
      title: _titleController.text.isEmpty ? '새 과제' : _titleController.text,
      category: _selectedCategory,
      dueDate: _selectedDueDate,
      estimatedMinutes: previewMinutes,
      completedMinutes: widget.existingTask?.completedMinutes ?? 0,
      subTasks: const [],
      createdAt: now,
    );

    final previewRisk = previewTask.riskLevel(now, widget.excludedWeekdays);
    final previewDaily = previewTask.dailyRecommendedMinutes(
      now,
      widget.excludedWeekdays,
    );
    final previewDays = previewTask.remainingDays(now, widget.excludedWeekdays);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final isLateNightMode = Task.isLateNight(now);

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          _isEditing ? '과제 방어 전략 수정' : '새 과제 방어 등록',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white : const Color(0xFF0F172A),
          ),
        ),
        backgroundColor: cardBg,
        surfaceTintColor: cardBg,
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            // 실시간 백워드 역산 프리뷰 배너
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: previewRisk.color.withValues(alpha: 0.45),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: previewRisk.color.withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '실시간 백워드(Backward) 역산 미리보기',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF475569),
                        ),
                      ),
                      RiskBadge(
                        riskLevel: previewRisk,
                        isOverdue: previewTask.isOverdue(now),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '하루 ${formatMinutesKorean(previewDaily)} ($previewDaily분) 투자 필요',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: previewRisk.color,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '가용 일수 $previewDays일 · 잔여 ${formatMinutesKorean(previewTask.remainingMinutes)} 기준 (${previewRisk.description})',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  if (isLateNightMode) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        '🌙 심야(22시 이후) 등록 정책 적용: 익일 기준으로 가용 일수를 계산합니다.',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),

            // 1. 과제명 입력
            const Text(
              '1. 과제명',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _titleController,
              onChanged: (value) => setState(() {
                if (!_isEditing && !_customizeSteps) {
                  _previewSteps = TaskStorageService.buildSmartStepTitles(
                    category: _selectedCategory,
                    title: value,
                    estimatedMinutes: _enteredEstimatedMinutes,
                  );
                }
              }),
              decoration: InputDecoration(
                hintText: '예: 자료구조 이진 탐색 트리 코딩 과제',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return '과제명을 입력해 주세요.';
                }
                return null;
              },
            ),
            const SizedBox(height: 22),

            // 2. 과제 유형 선택 (4종)
            const Text(
              '2. 과제 유형 선택 (단계별 체크리스트 자동 생성)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.6,
              children: TaskCategory.values.map((category) {
                final selected = _selectedCategory == category;
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _onCategoryChanged(category),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFFEEF2FF)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFF4F46E5)
                            : const Color(0xFFCBD5E1),
                        width: selected ? 1.8 : 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          category.icon,
                          size: 20,
                          color: selected
                              ? const Color(0xFF4F46E5)
                              : const Color(0xFF64748B),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            category.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: selected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: selected
                                  ? const Color(0xFF4F46E5)
                                  : const Color(0xFF334155),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 22),

            // 3. 마감일 선택
            const Text(
              '3. 마감일',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _pickDueDate,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFCBD5E1)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.event_rounded,
                      color: Color(0xFF4F46E5),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '${_selectedDueDate.year}년 ${formatDueDateKorean(_selectedDueDate)} 23:59 마감',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    Text(
                      previewTask.dDayLabel(now),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF4F46E5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            // 빠른 마감일 선택 칩 (당일 마감 / 3일 후 / 5일 후 / 14일 후)
            Wrap(
              spacing: 8,
              children: [
                _buildQuickDateChip('오늘 마감', 0, now),
                _buildQuickDateChip('3일 후', 3, now),
                _buildQuickDateChip('4일 후 (금)', 4, now),
                _buildQuickDateChip('14일 후', 14, now),
              ],
            ),
            const SizedBox(height: 22),

            // 4. 총 예상 소요 시간 입력
            const Text(
              '4. 총 예상 소요 시간',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _hoursController,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: '시간 (Hours)',
                      suffixText: '시간',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _minutesController,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: '분 (Minutes)',
                      suffixText: '분',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                _buildQuickTimeChip('1시간', 60),
                _buildQuickTimeChip('2시간', 120),
                _buildQuickTimeChip('3시간', 180),
                _buildQuickTimeChip('6시간', 360),
                _buildQuickTimeChip('10시간', 600),
              ],
            ),
            const SizedBox(height: 22),

            // 5. 자동 생성될 단계별 체크리스트 미리보기 및 커스텀 편집
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '5. 단계별 체크리스트 템플릿',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _customizeSteps = false;
                      _previewSteps = TaskStorageService.buildSmartStepTitles(
                        category: _selectedCategory,
                        title: _titleController.text,
                        estimatedMinutes: _enteredEstimatedMinutes,
                      );
                    });
                  },
                  icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                  label: const Text('맞춤 단계 자동 생성'),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                children: [
                  ...List.generate(_previewSteps.length, (idx) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 11,
                            backgroundColor: const Color(0xFFEEF2FF),
                            child: Text(
                              '${idx + 1}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF4F46E5),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _previewSteps[idx],
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (_previewSteps.length > 1)
                            IconButton(
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: Color(0xFF94A3B8),
                              ),
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                setState(() {
                                  _customizeSteps = true;
                                  _previewSteps.removeAt(idx);
                                });
                              },
                            ),
                        ],
                      ),
                    );
                  }),
                  const Divider(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _newStepController,
                          decoration: const InputDecoration(
                            hintText: '세부 단계 직접 추가...',
                            isDense: true,
                            border: InputBorder.none,
                          ),
                          onSubmitted: (_) => _addCustomStep(),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _addCustomStep,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('추가'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // 저장 버튼
            FilledButton.icon(
              onPressed: _saveTask,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.shield_rounded),
              label: Text(
                _isEditing ? '수정 완료 및 역산 갱신' : '과제 방어전 시작하기',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickDateChip(String label, int addDays, DateTime now) {
    final target = DateTime(now.year, now.month, now.day, 23, 59)
        .add(Duration(days: addDays));
    final isSelected = _selectedDueDate.year == target.year &&
        _selectedDueDate.month == target.month &&
        _selectedDueDate.day == target.day;

    return ActionChip(
      label: Text(label),
      backgroundColor:
          isSelected ? const Color(0xFFEEF2FF) : const Color(0xFFF1F5F9),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: isSelected ? const Color(0xFF4F46E5) : const Color(0xFF475569),
      ),
      onPressed: () {
        setState(() {
          _selectedDueDate = target;
        });
      },
    );
  }

  Widget _buildQuickTimeChip(String label, int minutes) {
    final isSelected = _enteredEstimatedMinutes == minutes;
    return ActionChip(
      label: Text(label),
      backgroundColor:
          isSelected ? const Color(0xFFEEF2FF) : const Color(0xFFF1F5F9),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: isSelected ? const Color(0xFF4F46E5) : const Color(0xFF475569),
      ),
      onPressed: () => _applyQuickPresetMinutes(minutes),
    );
  }
}
