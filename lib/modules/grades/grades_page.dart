import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../app/theme.dart';
import '../../data/school/school_models.dart';
import 'grades_controller.dart';

class GradesPage extends StatelessWidget {
  const GradesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<GradesController>();
    return Scaffold(
      backgroundColor: const Color(0xFFF6F5F1),
      body: SafeArea(
        child: Obx(() {
          final gradeData = controller.data.value;
          final loading = controller.loading.value;
          final errorText = controller.error.value;
          final expired = controller.sessionExpired.value;
          final filter = controller.filter.value;
          final items = controller.filteredItems;

          return Column(
            children: [
              // ── 顶栏 ──
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    bottom: BorderSide(color: AppTheme.line, width: 0.5),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Text(
                          '成绩',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.ink,
                          ),
                        ),
                        const Spacer(),
                        _RefreshButton(
                          loading: loading,
                          onTap: controller.refreshGrades,
                        ),
                      ],
                    ),
                    if (errorText.isNotEmpty && !expired) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          errorText,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.danger,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // ── 主体 ──
              Expanded(
                child: gradeData == null && loading
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        color: AppTheme.ink,
                        onRefresh: controller.refreshGrades,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                          children: [
                            _SummaryCard(
                              summary:
                                  gradeData?.summary ?? const GradeSummary(),
                            ),
                            const SizedBox(height: 12),
                            _FilterBar(
                              selected: filter,
                              onChanged: (v) => controller.filter.value = v,
                            ),
                            const SizedBox(height: 12),
                            if (expired && gradeData == null)
                              _ExpiredCard(onLogin: controller.goLogin)
                            else if (items.isEmpty)
                              _EmptyGrades(
                                filtered: filter != 0 &&
                                    (gradeData?.items.isNotEmpty ?? false),
                              )
                            else
                              for (final item in items) _GradeCard(item: item),
                          ],
                        ),
                      ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _RefreshButton extends StatelessWidget {
  const _RefreshButton({required this.loading, required this.onTap});

  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: loading ? null : onTap,
        borderRadius: BorderRadius.circular(999),
        child: Tooltip(
          message: '刷新成绩',
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppTheme.lineStrong),
            ),
            child: loading
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.ink,
                    ),
                  )
                : const Icon(Icons.refresh, size: 18, color: AppTheme.ink),
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final GradeSummary summary;

  @override
  Widget build(BuildContext context) {
    final earned = summary.earnedCredits;
    final required = summary.requiredCredits;
    final hasRequired = summary.requiredValue > 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '学位课加权平均成绩',
                    style: TextStyle(fontSize: 12, color: AppTheme.muted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    summary.weightedAvg,
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.ink,
                      height: 1.05,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    '已修 / 应修学分',
                    style: TextStyle(fontSize: 11, color: AppTheme.muted),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    hasRequired ? '$earned / $required' : earned,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.ink,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (hasRequired) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: summary.progress,
                minHeight: 6,
                backgroundColor: AppTheme.soft,
                color: AppTheme.ink,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _StatChip(label: '学位 ${summary.degreeCredits}'),
              _StatChip(label: '选修 ${summary.electiveCredits}'),
              if (summary.proposalStatus.isNotEmpty)
                _StatChip(label: '开题：${summary.proposalStatus}'),
            ],
          ),
          if (summary.creditStatus.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              summary.creditStatus,
              style: const TextStyle(fontSize: 11.5, color: AppTheme.faint),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: AppTheme.soft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.line),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppTheme.muted,
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.selected, required this.onChanged});

  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = ['全部', '学位课', '选修课'];
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          _FilterPill(
            label: labels[i],
            active: selected == i,
            onTap: () => onChanged(i),
          ),
        ],
      ],
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? AppTheme.ink : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? AppTheme.ink : AppTheme.line,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: active ? Colors.white : AppTheme.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _GradeCard extends StatelessWidget {
  const _GradeCard({required this.item});

  final GradeItem item;

  @override
  Widget build(BuildContext context) {
    final scoreColor = item.isFailed
        ? const Color(0xFFD92D20)
        : AppTheme.ink;
    final meta = [
      if (item.term.isNotEmpty) item.term,
      if (item.credits.isNotEmpty) '${item.credits} 学分',
      if (item.scoreType.isNotEmpty) item.scoreType,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: item.needsEvaluation
                ? const Color(0xFFE07A16)
                : AppTheme.line,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.course,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                      if (item.isDegree) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.soft,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppTheme.line),
                          ),
                          child: const Text(
                            '学位',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.muted,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      meta,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            if (item.needsEvaluation)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFE07A16)),
                ),
                child: const Text(
                  '需评教',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFB45309),
                  ),
                ),
              )
            else
              Text(
                item.score.isEmpty ? '—' : item.score,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: scoreColor,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ExpiredCard extends StatelessWidget {
  const _ExpiredCard({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.lock_clock_outlined,
            size: 38,
            color: AppTheme.muted,
          ),
          const SizedBox(height: 12),
          const Text(
            '学校登录状态已失效',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '重新登录后即可拉取成绩，不影响离线查看课表',
            style: TextStyle(fontSize: 12, color: AppTheme.muted),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onLogin,
            child: const Text('去登录'),
          ),
        ],
      ),
    );
  }
}

class _EmptyGrades extends StatelessWidget {
  const _EmptyGrades({required this.filtered});

  final bool filtered;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.line),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.school_outlined,
            size: 40,
            color: AppTheme.lineStrong,
          ),
          const SizedBox(height: 12),
          Text(
            filtered ? '该分类暂无成绩' : '暂无已公布成绩',
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            filtered ? '可以切换其他分类查看' : '出分后点击右上角刷新即可获取',
            style: const TextStyle(fontSize: 12, color: AppTheme.muted),
          ),
        ],
      ),
    );
  }
}
