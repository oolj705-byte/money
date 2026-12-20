import '../db/app_db.dart';
import '../models/models.dart';

class LifecycleProfile {
  final String key;
  final String name;
  final String shortName;
  final String desc;
  final double minLiquidity;
  final double targetLiquidity;
  final double maxDebtRatio;
  final double? targetSavingsRate; // null = 过渡期免检储蓄率

  const LifecycleProfile({
    required this.key,
    required this.name,
    required this.shortName,
    required this.desc,
    required this.minLiquidity,
    required this.targetLiquidity,
    required this.maxDebtRatio,
    required this.targetSavingsRate,
  });
}

class RatioMetric {
  final String name;
  final String valueText;
  final String refText;
  final String level; // ok, warn, bad
  final String badge;
  const RatioMetric(this.name, this.valueText, this.refText, this.level, this.badge);
}

class DiagnosisItem {
  final String level; // ok, warn, bad
  final int priority;
  final String title;
  final String detail;
  const DiagnosisItem(this.level, this.priority, this.title, this.detail);
}

class HealthReport {
  final LifecycleProfile profile;
  final String periodLabel;
  final String incomeLabel;
  final String summaryText;
  final int okCount;
  final int warnCount;
  final int badCount;
  final List<RatioMetric> metrics;
  final List<DiagnosisItem> diagnoses;

  const HealthReport({
    required this.profile,
    required this.periodLabel,
    required this.incomeLabel,
    required this.summaryText,
    required this.okCount,
    required this.warnCount,
    required this.badCount,
    required this.metrics,
    required this.diagnoses,
  });
}

class FinanceHealthService {
  static const List<LifecycleProfile> profiles = [
    LifecycleProfile(
      key: 'student',
      name: '在校学生（生活费型）',
      shortName: '在校学生',
      desc: '控消费节奏防月底透支，建立基础应急储备',
      minLiquidity: 2,
      targetLiquidity: 4,
      maxDebtRatio: 0.15,
      targetSavingsRate: 0.10,
    ),
    LifecycleProfile(
      key: 'early',
      name: '初入职场 / 独居打工人',
      shortName: '初入职场',
      desc: '严控消费负债，优先积累 3~6 个月应急储备',
      minLiquidity: 3,
      targetLiquidity: 6,
      maxDebtRatio: 0.18,
      targetSavingsRate: 0.20,
    ),
    LifecycleProfile(
      key: 'mature',
      name: '成熟职场 / 稳定攒钱期',
      shortName: '成熟职场',
      desc: '追求稳健高储蓄率与净资产长期增长',
      minLiquidity: 4,
      targetLiquidity: 6,
      maxDebtRatio: 0.20,
      targetSavingsRate: 0.30,
    ),
    LifecycleProfile(
      key: 'gap',
      name: '备考 / 待业 / 间隔期',
      shortName: '备考/间隔期',
      desc: '免检储蓄率，核心关注应急储备续航与刚需收敛',
      minLiquidity: 6,
      targetLiquidity: 12,
      maxDebtRatio: 0.15,
      targetSavingsRate: null,
    ),
    LifecycleProfile(
      key: 'free',
      name: '自由职业 / 弹性收入',
      shortName: '自由职业',
      desc: '按近数月均收锚定开支，建议储备 6~12 月安全垫',
      minLiquidity: 6,
      targetLiquidity: 12,
      maxDebtRatio: 0.18,
      targetSavingsRate: 0.25,
    ),
    LifecycleProfile(
      key: 'mortgage',
      name: '有房贷 / 车贷 / 家庭责任',
      shortName: '家庭/月供期',
      desc: '严控总负债偿还比 ≤ 36%，守住家庭抗风险底线',
      minLiquidity: 6,
      targetLiquidity: 9,
      maxDebtRatio: 0.36,
      targetSavingsRate: 0.20,
    ),
  ];

  static LifecycleProfile getProfile(String? key) {
    for (final p in profiles) {
      if (p.key == key) return p;
    }
    return profiles[1]; // default: early
  }

  static Set<int> resolveEssentialRootIds(List<CategoryModel> categories, String? savedRaw) {
    if (savedRaw != null && savedRaw.trim().isNotEmpty) {
      return savedRaw
          .split(',')
          .map((e) => int.tryParse(e.trim()))
          .whereType<int>()
          .toSet();
    }
    const defaultKeywords = ['餐饮', '外卖', '日常', '居家', '水', '电', '交通', '医疗', '房租'];
    final ids = <int>{};
    for (final c in categories) {
      if (c.type == 'expense' && c.parentId == null && c.id != null) {
        if (defaultKeywords.any((k) => c.name.contains(k))) ids.add(c.id!);
      }
    }
    return ids;
  }

  static Future<Map<String, String>> loadSettings() => AppDb.instance.getAllSettings();
}

extension FinanceHealthEngine on FinanceHealthService {
  static HealthReport analyze({
    required List<TxRecord> allTransactions,
    required List<AccountModel> accounts,
    required List<CategoryModel> categories,
    required List<InstallmentModel> installments,
    required Map<String, String> settings,
    required bool isYearly,
    required DateTime anchor,
  }) {
    final profile = FinanceHealthService.getProfile(settings['finance_identity']);
    final refIncome = double.tryParse(settings['ref_monthly_income'] ?? '') ?? 0;
    final essentialRoots = FinanceHealthService.resolveEssentialRootIds(categories, settings['essential_cat_ids']);
    final catMap = {for (final c in categories) if (c.id != null) c.id!: c};

    final offMap = <int, double>{};
    for (final t in allTransactions) {
      if (t.txType == 'offset' && t.linkedTxId != null) {
        offMap[t.linkedTxId!] = (offMap[t.linkedTxId!] ?? 0) + t.amount;
      }
    }

    bool isEssential(TxRecord t) {
      if (t.categoryId == null) return false;
      final c = catMap[t.categoryId!];
      if (c == null) return false;
      final rootId = c.parentId ?? c.id;
      return rootId != null && essentialRoots.contains(rootId);
    }

    // 按月份汇总收支与刚需
    final monthExp = <String, double>{};
    final monthEss = <String, double>{};
    final monthInc = <String, double>{};
    for (final t in allTransactions) {
      if (t.excludeFromStats || t.date.length < 7) continue;
      final ym = t.date.substring(0, 7);
      if (t.txType == 'expense') {
        final net = t.amount - (offMap[t.id] ?? 0);
        if (net > 0) {
          monthExp[ym] = (monthExp[ym] ?? 0) + net;
          if (isEssential(t)) monthEss[ym] = (monthEss[ym] ?? 0) + net;
        }
      } else if (t.txType == 'income' || t.txType == 'interest') {
        monthInc[ym] = (monthInc[ym] ?? 0) + t.amount;
      }
    }

    double avgOfLastMonths(Map<String, double> src, int months, {bool onlyNonZero = false}) {
      double sum = 0;
      int cnt = 0;
      for (int i = 0; i < months; i++) {
        final m = DateTime(anchor.year, anchor.month - i, 1);
        final key = '${m.year}-${m.month.toString().padLeft(2, '0')}';
        final v = src[key] ?? 0;
        if (!onlyNonZero || v > 0) {
          sum += v;
          cnt++;
        }
      }
      return cnt > 0 ? sum / cnt : 0;
    }

    // 资产负债表快照
    double liquidAssets = 0, totalAssets = 0, totalDebt = 0;
    for (final a in accounts) {
      if (!a.includeInNetWorth) continue;
      if (a.balance >= 0) {
        totalAssets += a.balance;
        if (a.type == 'savings' || a.type == 'cash') liquidAssets += a.balance;
      } else {
        totalDebt += a.balance.abs();
      }
    }
    final netWorth = totalAssets - totalDebt;
    final solvency = totalAssets > 0 ? (netWorth / totalAssets) : 1.0;

    final monthlyInstallment = installments
        .where((i) => i.paidPeriods < i.totalPeriods)
        .fold<double>(0, (s, i) => s + i.perPeriod);
    final monthlyDebtService = monthlyInstallment + (totalDebt * 0.15);

    // 区分月分析 / 年分析
    final ymKey = '${anchor.year}-${anchor.month.toString().padLeft(2, '0')}';
    final yearKey = '${anchor.year}-';

    double periodInc = 0, periodExp = 0, periodEss = 0;
    if (isYearly) {
      for (final k in {...monthInc.keys, ...monthExp.keys}) {
        if (k.startsWith(yearKey)) {
          periodInc += monthInc[k] ?? 0;
          periodExp += monthExp[k] ?? 0;
          periodEss += monthEss[k] ?? 0;
        }
      }
    } else {
      periodInc = monthInc[ymKey] ?? 0;
      periodExp = monthExp[ymKey] ?? 0;
      periodEss = monthEss[ymKey] ?? 0;
    }

    // 持久月收入 Yp（优先用近 3~6 个月有收入月份均值，兜底用用户手动参考值）
    final rollingInc = avgOfLastMonths(monthInc, 6, onlyNonZero: true);
    final yp = refIncome > 0 ? refIncome : (rollingInc > 0 ? rollingInc : periodInc);
    final avgMonthlyEss = isYearly
        ? (periodEss / 12.0)
        : (avgOfLastMonths(monthEss, 3, onlyNonZero: true) > 0
            ? avgOfLastMonths(monthEss, 3, onlyNonZero: true)
            : avgOfLastMonths(monthExp, 3, onlyNonZero: true));
    final avg3Exp = avgOfLastMonths(monthExp, 3, onlyNonZero: true);
    final avg12Exp = avgOfLastMonths(monthExp, 12, onlyNonZero: true);

    final liquidityMonths = avgMonthlyEss > 0 ? (liquidAssets / avgMonthlyEss) : (liquidAssets > 0 ? 99.0 : 0.0);
    final baseIncForRatio = isYearly ? (periodInc > 0 ? periodInc : yp * 12) : yp;
    final debtRatio = baseIncForRatio > 0
        ? ((isYearly ? monthlyDebtService * 12 : monthlyDebtService) / baseIncForRatio)
        : 0.0;
    final savingsRate = baseIncForRatio > 0 ? ((baseIncForRatio - periodExp) / baseIncForRatio) : 0.0;
    final flexShare = periodExp > 0 ? ((periodExp - periodEss) / periodExp) : 0.0;

    // 1. 应急储备月数
    final liqLevel = liquidityMonths < profile.minLiquidity
        ? 'bad'
        : (liquidityMonths < profile.targetLiquidity ? 'warn' : 'ok');
    final liqBadge = liqLevel == 'bad' ? '偏低' : (liqLevel == 'warn' ? '达标' : '充裕');
    final liqValText = liquidityMonths >= 99 ? '充裕' : '${liquidityMonths.toStringAsFixed(1)} 月';

    // 2. 负债偿还比
    final debtLevel = debtRatio > profile.maxDebtRatio
        ? 'bad'
        : (debtRatio > profile.maxDebtRatio * 0.75 ? 'warn' : 'ok');
    final debtBadge = debtLevel == 'bad' ? '偏高' : (debtLevel == 'warn' ? '留意' : '健康');

    // 3. 储蓄率（过渡期自动切换为弹性支出占比）
    late RatioMetric m3;
    if (profile.targetSavingsRate == null) {
      final fLv = flexShare > 0.25 ? 'bad' : (flexShare > 0.15 ? 'warn' : 'ok');
      m3 = RatioMetric(
        '弹性支出占比',
        '${(flexShare * 100).toStringAsFixed(1)}%',
        '过渡期建议 ≤ 15%',
        fLv,
        fLv == 'ok' ? '克制' : (fLv == 'warn' ? '适中' : '偏高'),
      );
    } else {
      final target = profile.targetSavingsRate!;
      final sLv = baseIncForRatio <= 0
          ? 'warn'
          : (savingsRate < target * 0.5 ? 'bad' : (savingsRate < target ? 'warn' : 'ok'));
      m3 = RatioMetric(
        isYearly ? '年储蓄率' : '月储蓄率',
        baseIncForRatio <= 0 ? '待补充收入' : '${(savingsRate * 100).toStringAsFixed(1)}%',
        '目标 ≥ ${(target * 100).toStringAsFixed(0)}%',
        sLv,
        baseIncForRatio <= 0 ? '无基准' : (sLv == 'ok' ? '良好' : (sLv == 'warn' ? '偏低' : '预警')),
      );
    }

    // 4. 净资产占比
    final solLv = solvency < 0.5 ? 'bad' : (solvency < 0.75 ? 'warn' : 'ok');
    final metrics = [
      RatioMetric('应急储备月数', liqValText, '建议 ${profile.minLiquidity.toInt()}~${profile.targetLiquidity.toInt()} 个月刚需', liqLevel, liqBadge),
      RatioMetric('负债偿还比', '${(debtRatio * 100).toStringAsFixed(1)}%', '建议 ≤ ${(profile.maxDebtRatio * 100).toStringAsFixed(0)}%', debtLevel, debtBadge),
      m3,
      RatioMetric('净资产占比', '${(solvency * 100).toStringAsFixed(1)}%', '净资产占总资产比例', solLv, solLv == 'ok' ? '稳健' : (solLv == 'warn' ? '中等' : '偏低')),
    ];

    // 风险优先级诊断瀑布（红 -> 黄 -> 绿）
    final diags = <DiagnosisItem>[];
    if (liqLevel == 'bad') {
      final gapAmt = (profile.minLiquidity * avgMonthlyEss - liquidAssets).clamp(0, double.infinity);
      diags.add(DiagnosisItem('bad', 1, '应急储备不足 ${profile.minLiquidity.toInt()} 个月',
          '当前可用活期 ¥${liquidAssets.toStringAsFixed(0)}，按月均刚需 ¥${avgMonthlyEss.toStringAsFixed(0)} 约覆盖 ${liquidityMonths.toStringAsFixed(1)} 个月，建议优先补足 ¥${gapAmt.toStringAsFixed(0)}。'));
    } else if (liqLevel == 'warn') {
      diags.add(DiagnosisItem('warn', 1, '应急储备已达底线，可继续增厚',
          '当前活期可覆盖 ${liquidityMonths.toStringAsFixed(1)} 个月刚需，建议逐步向 ${profile.targetLiquidity.toInt()} 个月舒适区间靠拢。'));
    } else {
      final idleNote = liquidityMonths > 12 && liquidityMonths < 99 ? '；超出 12 个月的闲置活期可考虑提升配置收益。' : '，抗风险底盘扎实。';
      diags.add(DiagnosisItem('ok', 1, '应急储备充足（$liqValText）', '高流动性资金覆盖 ${profile.targetLiquidity.toInt()} 个月以上基础刚需$idleNote'));
    }

    if (debtLevel != 'ok') {
      diags.add(DiagnosisItem(debtLevel, 2, '信用负债压力偏高（${(debtRatio * 100).toStringAsFixed(1)}%）',
          '若同时持有低息活期与高息分期/信用卡欠款，建议优先清偿高息债务，避免利息侵蚀储蓄。'));
    } else {
      diags.add(const DiagnosisItem('ok', 2, '债务负担健康', '当前信用卡欠款与分期还款处于安全区间，现金流受债务牵制较小。'));
    }

    if (avg12Exp > 0 && avg3Exp > 0) {
      final drift = (avg3Exp - avg12Exp) / avg12Exp;
      if (drift > 0.15) {
        diags.add(DiagnosisItem('warn', 3, '消费趋势变化：近 3 月支出抬头 +${(drift * 100).toStringAsFixed(1)}%',
            '近 3 月均支出 ¥${avg3Exp.toStringAsFixed(0)} 高于近 12 月均值 ¥${avg12Exp.toStringAsFixed(0)}，建议复盘是否有非必要开支增长。'));
      } else {
        diags.add(DiagnosisItem('ok', 3, '消费趋势稳定',
            '近 3 月均支出 ¥${avg3Exp.toStringAsFixed(0)} 与近 12 月均值基本持平，未出现明显消费膨胀。'));
      }
    }

    if (profile.targetSavingsRate != null && baseIncForRatio > 0) {
      final targetPct = (profile.targetSavingsRate! * 100).toStringAsFixed(0);
      if (savingsRate < profile.targetSavingsRate!) {
        diags.add(DiagnosisItem('warn', 4, '${isYearly ? '年' : '月'}储蓄率低于 $targetPct% 目标',
            '本期净结余 ¥${(baseIncForRatio - periodExp).toStringAsFixed(0)}，建议发薪后先划拨固定比例储蓄，再安排弹性消费。'));
      } else {
        diags.add(DiagnosisItem('ok', 4, '${isYearly ? '年' : '月'}储蓄率达标（${(savingsRate * 100).toStringAsFixed(1)}%）',
            '储蓄表现稳健，结余资金可继续纳入生息账户积累复利。'));
      }
    }

    // 排序：红 -> 黄 -> 绿
    int rank(String lv) => lv == 'bad' ? 0 : (lv == 'warn' ? 1 : 2);
    diags.sort((a, b) => rank(a.level) != rank(b.level) ? rank(a.level).compareTo(rank(b.level)) : a.priority.compareTo(b.priority));

    final okC = metrics.where((e) => e.level == 'ok').length;
    final warnC = metrics.where((e) => e.level == 'warn').length;
    final badC = metrics.where((e) => e.level == 'bad').length;

    final summary = badC > 0
        ? '检测到 $badC 项需优先关注的风险项，建议按下方顺序先处理红色预警项。'
        : (warnC > 0 ? '财务底盘整体安全，有 $warnC 项指标可进一步优化。' : '核心财务指标全部绿灯，收支结构与安全边际均处于健康状态。');

    return HealthReport(
      profile: profile,
      periodLabel: isYearly ? '${anchor.year}全年 · 年度财务体检' : '${anchor.year}年${anchor.month}月 · 月度财务体检',
      incomeLabel: isYearly
          ? '全年净收入 ¥${periodInc.toStringAsFixed(0)}'
          : (yp > 0 ? '月均参考收入 ¥${yp.toStringAsFixed(0)}' : '暂无收入记录'),
      summaryText: summary,
      okCount: okC,
      warnCount: warnC,
      badCount: badC,
      metrics: metrics,
      diagnoses: diags,
    );
  }
}
