import 'package:sqflite/sqflite.dart';

import '../../models/badge.dart';
import '../database/database_helper.dart';

class BadgeRepository {
  BadgeRepository({DatabaseHelper? databaseHelper})
    : _databaseHelper = databaseHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _databaseHelper;

  Future<List<Badge>> getAllBadges() async {
    final Database db = await _databaseHelper.database;
    final List<Map<String, Object?>> rows = await db.query(
      'badges',
      orderBy: 'days ASC',
    );
    return rows.map(Badge.fromMap).toList();
  }
}
