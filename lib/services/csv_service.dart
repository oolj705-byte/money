import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../db/app_db.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

class ImportSummary {
  final int imported;
  final int skipped;
  final String message;
  const ImportSummary(this.imported, this.skipped, this.message);
}

class CsvService {
  static List<List<String>> parseCsv(String raw) {
    final content = raw.startsWith('\uFEFF') ? raw.substring(1) : raw;
    final rows = <List<String>>[];
    var row = <String>[];
    final cell = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < content.length; i++) {
      final ch = content[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < content.length && content[i + 1] == '"') {
            cell.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          cell.write(ch);
        }
      } else {
        if (ch == '"') {
          inQuotes = true;
        } else if (ch == ',') {
          row.add(cell.toString().trim());
          cell.clear();
        } else if (ch == '\r') {
          continue;
        } else if (ch == '\n') {
          row.add(cell.toString().trim());
          cell.clear();
          if (row.any((e) => e.isNotEmpty)) rows.add(row);
          row = <String>[];
        } else {
          cell.write(ch);
        }
      }
    }
    if (cell.isNotEmpty || row.isNotEmpty) {
      row.add(cell.toString().trim());
      if (row.any((e) => e.isNotEmpty)) rows.add(row);
    }
    return rows;
  }

  static String _normalizeDate(String raw) {
    final s = raw.trim().replaceAll('/', '-');
    if (s.isEmpty) return fmtDateTime(DateTime.now());
    final parts = s.split(' ');
    final dParts = parts[0].split('-');
    if (dParts.length == 3) {
      final y = dParts[0].padLeft(4, '0');
      final m = dParts[1].padLeft(2, '0');
      final d = dParts[2].padLeft(2, '0');
      final t = parts.length > 1 ? parts[1] : '12:00:00';
      final tFull = t.split(':').length == 2 ? '$t:00' : t;
      return '$y-$m-$d $tFull';
    }
    return s;
  }

  static double _parseNum(String s) =>
      double.tryParse(s.replaceAll('¥', '').replaceAll(',', '').trim()) ?? 0;

  static Future<ImportSummary> importXiaoQingZhangCsv(File file) async {
    final bytes = await file.readAsBytes();
    final text = utf8.decode(bytes, allowMalformed: true);
    final rows = parseCsv(text);
    if (rows.length < 2) {
      return const ImportSummary(0, 0, 'CSV 文件为空或格式不正确');
    }

    final header = rows.first;
    int col(String name) => header.indexWhere((h) => h.contains(name));

    final iType = col('收支类型');
    final iBillType = col('账单类型');
    final iAmount = col('金额');
    final iFee = col('手续费');
    final iNoStats = col('不计收支');
    final iNoBudget = col('不计预算');
    final iCat = col('分类');
    final iSubCat = col('子分类');
    final iDate = col('记账日期');
    final iNote = col('备注');
    final iTags = col('标签');
    final iReimburse = col('报销状态');
    final iRefundStatus = col('退款状态');
    final iRefundAmt = col('退款金额');
    final iBook = col('账本');
    final iAcc = col('账户名称');
    final iToAcc = col('转入账户');

    if (iType < 0 || iAmount < 0) {
      return const ImportSummary(0, 0, '未识别到“收支类型”或“金额”列，请确认是小青账导出的 CSV');
    }

    final db = AppDb.instance;
    int imported = 0;
    int skipped = 0;

    String val(List<String> r, int idx) => (idx >= 0 && idx < r.length) ? r[idx].trim() : '';

    for (int rIdx = 1; rIdx < rows.length; rIdx++) {
      final r = rows[rIdx];
      final rawType = val(r, iType);
      final billType = val(r, iBillType);
      final amount = _parseNum(val(r, iAmount));
      if (amount <= 0) {
        skipped++;
        continue;
      }

      String txType;
      if (rawType == '支出') {
        txType = 'expense';
      } else if (rawType == '收入') {
        txType = 'income';
      } else if (billType.contains('转账') || val(r, iToAcc).isNotEmpty) {
        txType = 'transfer';
      } else {
        txType = 'adjust';
      }

      final accName = val(r, iAcc);
      final acc = accName.isNotEmpty ? await db.ensureAccount(accName) : null;
      final toAccName = val(r, iToAcc);
      final toAcc = toAccName.isNotEmpty ? await db.ensureAccount(toAccName) : null;

      int? catId;
      if (txType == 'expense' || txType == 'income') {
        catId = await db.ensureCategory(val(r, iCat), val(r, iSubCat), txType);
      }

      final dateStr = _normalizeDate(val(r, iDate));
      final reimburse = val(r, iReimburse);
      final refund = val(r, iRefundStatus);
      final refundAmt = _parseNum(val(r, iRefundAmt));

      final txId = await db.insertTransaction(
        TxRecord(
          txType: txType,
          amount: amount,
          fee: _parseNum(val(r, iFee)),
          categoryId: catId,
          accountId: acc?.id,
          toAccountId: toAcc?.id,
          date: dateStr,
          note: val(r, iNote),
          tags: val(r, iTags),
          excludeFromStats: val(r, iNoStats) == '是',
          excludeFromBudget: val(r, iNoBudget) == '是',
          reimburseStatus: reimburse == '是' || reimburse.contains('报销') ? 'pending' : 'none',
          refundStatus: refundAmt > 0 || refund == '是' ? 'partial' : 'none',
          bookName: val(r, iBook).isEmpty ? '默认账本' : val(r, iBook),
        ),
        updateBalance: false,
      );

      if (txId > 0) {
        imported++;
        if (txType == 'expense' && refundAmt > 0) {
          await db.insertTransaction(
            TxRecord(
              txType: 'offset',
              amount: refundAmt,
              accountId: acc?.id,
              date: dateStr,
              note: '小青账导入自动关联退款',
              linkedTxId: txId,
            ),
            updateBalance: false,
          );
        }
      } else {
        skipped++;
      }
    }

    return ImportSummary(imported, skipped, '成功导入 $imported 条历史账单（跳过 $skipped 条）');
  }

  static String _esc(String s) => '"${s.replaceAll('"', '""')}"';

  static Future<File> exportAllToCsv() async {
    final db = AppDb.instance;
    final txs = await db.getTransactions();
    final accs = {for (final a in await db.getAccounts()) a.id: a.name};
    final cats = {for (final c in await db.getCategories()) c.id: c};

    final buf = StringBuffer('\uFEFF收支类型,金额,手续费,分类,子分类,记账日期,账户,标签,备注\n');
    for (final t in txs) {
      final c = t.categoryId != null ? cats[t.categoryId] : null;
      final parent = (c?.parentId != null) ? cats[c!.parentId] : c;
      final sub = (c?.parentId != null) ? c : null;
      buf.writeln([
        _esc(t.txType),
        t.amount.toStringAsFixed(2),
        t.fee.toStringAsFixed(2),
        _esc(parent?.name ?? ''),
        _esc(sub?.name ?? ''),
        _esc(t.date),
        _esc(t.accountId != null ? (accs[t.accountId] ?? '') : ''),
        _esc(t.tags),
        _esc(t.note),
      ].join(','));
    }

    final dir = await getTemporaryDirectory();
    final f = File(p.join(dir.path, 'money_export_${fmtDate(DateTime.now())}.csv'));
    return f.writeAsString(buf.toString());
  }

  static Future<File> exportAllToJson() async {
    final db = AppDb.instance;
    final rawDb = await db.db;
    final splits = await rawDb.query('tx_splits');
    final payload = {
      'exported_at': DateTime.now().toIso8601String(),
      'accounts': (await db.getAccounts()).map((e) => e.toMap()).toList(),
      'categories': (await db.getCategories()).map((e) => e.toMap()).toList(),
      'transactions': (await db.getTransactions()).map((e) => e.toMap()).toList(),
      'tx_splits': splits,
      'big_items': (await db.getBigItems()).map((e) => e.toMap()).toList(),
      'installments': (await db.getInstallments()).map((e) => e.toMap()).toList(),
    };
    final dir = await getTemporaryDirectory();
    final f = File(p.join(dir.path, 'money_backup_${fmtDate(DateTime.now())}.json'));
    return f.writeAsString(const JsonEncoder.withIndent('  ').convert(payload));
  }

  static Future<ImportSummary> importAllFromJson(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final decoded = jsonDecode(utf8.decode(bytes, allowMalformed: true));
      if (decoded is! Map<String, dynamic>) {
        return const ImportSummary(0, 0, '文件格式不正确，请选择本 App 导出的 JSON 备份文件');
      }
      final accounts = (decoded['accounts'] as List?)?.cast<Map>() ?? [];
      final categories = (decoded['categories'] as List?)?.cast<Map>() ?? [];
      final transactions = (decoded['transactions'] as List?)?.cast<Map>() ?? [];
      final txSplits = (decoded['tx_splits'] as List?)?.cast<Map>() ?? [];
      final bigItems = (decoded['big_items'] as List?)?.cast<Map>() ?? [];
      final installments = (decoded['installments'] as List?)?.cast<Map>() ?? [];

      if (accounts.isEmpty && transactions.isEmpty && categories.isEmpty) {
        return const ImportSummary(0, 0, '备份文件中没有可恢复的数据');
      }

      final rawDb = await AppDb.instance.db;
      await rawDb.transaction((txn) async {
        await txn.delete('tx_splits');
        await txn.delete('transactions');
        await txn.delete('installments');
        await txn.delete('big_items');
        await txn.delete('categories');
        await txn.delete('accounts');

        for (final row in accounts) {
          await txn.insert('accounts', Map<String, Object?>.from(row), conflictAlgorithm: ConflictAlgorithm.replace);
        }
        for (final row in categories) {
          await txn.insert('categories', Map<String, Object?>.from(row), conflictAlgorithm: ConflictAlgorithm.replace);
        }
        for (final row in transactions) {
          await txn.insert('transactions', Map<String, Object?>.from(row), conflictAlgorithm: ConflictAlgorithm.replace);
        }
        for (final row in txSplits) {
          await txn.insert('tx_splits', Map<String, Object?>.from(row), conflictAlgorithm: ConflictAlgorithm.replace);
        }
        for (final row in bigItems) {
          await txn.insert('big_items', Map<String, Object?>.from(row), conflictAlgorithm: ConflictAlgorithm.replace);
        }
        for (final row in installments) {
          await txn.insert('installments', Map<String, Object?>.from(row), conflictAlgorithm: ConflictAlgorithm.replace);
        }
      });

      return ImportSummary(
        transactions.length,
        0,
        '恢复成功：${accounts.length} 个账户、${categories.length} 个分类、${transactions.length} 条账单、${bigItems.length} 件大件',
      );
    } catch (e) {
      return ImportSummary(0, 0, '恢复失败：$e');
    }
  }
}
