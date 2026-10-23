import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/storage/voucher_secret_store.dart';
import '../domain/entities/hotspot_profile_entity.dart';
import '../domain/entities/voucher_entity.dart';
import '../domain/repositories/voucher_repository.dart';
import '../../cloud/domain/services/cloud_backup_service.dart';
import '../../cloud/domain/services/cloud_workspace_sync_service.dart';

class VoucherLocalRepository implements VoucherRepository {
  VoucherLocalRepository(
    this._database,
    this._secretStore, {
    CloudBackupService? cloudBackupService,
    CloudWorkspaceSyncService? cloudWorkspaceSyncService,
  }) : _cloudBackupService = cloudBackupService,
       _cloudWorkspaceSyncService = cloudWorkspaceSyncService;

  final AppDatabase _database;
  final VoucherSecretStore _secretStore;
  final CloudBackupService? _cloudBackupService;
  final CloudWorkspaceSyncService? _cloudWorkspaceSyncService;

  @override
  Future<void> saveVoucher(VoucherEntity voucher) async {
    await _database
        .into(_database.voucherHistory)
        .insertOnConflictUpdate(
          VoucherHistoryCompanion.insert(
            id: voucher.id,
            routerId: voucher.routerId,
            username: voucher.username,
            priceMinor: Value(voucher.priceMinor),
            currency: Value(voucher.currency),
            profileId: Value(voucher.profileId),
            hasPassword: Value(voucher.password != null),
            validityMinutes: Value(voucher.validityMinutes),
            generatedAt: Value(voucher.generatedAt),
            printedAt: Value(voucher.printedAt),
            soldAt: Value(voucher.soldAt),
            note: Value(voucher.note),
          ),
        );

    if (voucher.password != null) {
      await _secretStore.writePassword(voucher.id, voucher.password!);
    } else {
      await _secretStore.deletePassword(voucher.id);
    }

    try {
      // Voucher passwords stay in the device vault; never copy them into the
      // organization workspace or a shared Firestore document.
      final cloudData = Map<String, Object?>.from(voucher.toJson())
        ..remove('password');
      await _cloudWorkspaceSyncService?.saveVoucher(
        voucherId: voucher.id,
        voucherData: cloudData,
      );
    } catch (_) {
      // The local database remains authoritative while cloud sync is offline.
    }
    await _publishWorkspace();
  }

  @override
  Future<List<VoucherEntity>> getVoucherHistory({
    String? routerId,
    DateTime? from,
    DateTime? to,
  }) async {
    final query = _database.select(_database.voucherHistory)
      ..orderBy([(table) => OrderingTerm.desc(table.generatedAt)]);

    if (routerId != null) {
      query.where((table) => table.routerId.equals(routerId));
    }

    final records = await query.get();
    final filtered = records
        .where((record) => from == null || !record.generatedAt.isBefore(from))
        .where((record) => to == null || !record.generatedAt.isAfter(to))
        .toList();

    return Future.wait(filtered.map(_mapVoucher));
  }

  @override
  Future<void> deleteVouchers(List<String> voucherIds) async {
    final ids = voucherIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (ids.isEmpty) {
      return;
    }

    await (_database.delete(
      _database.voucherHistory,
    )..where((table) => table.id.isIn(ids))).go();
    for (final id in ids) {
      await _secretStore.deletePassword(id);
    }
    try {
      for (final id in ids) {
        await _cloudWorkspaceSyncService?.deleteVoucher(id);
      }
    } catch (_) {
      // The local database remains authoritative while cloud sync is offline.
    }
    await _publishWorkspace();
  }

  @override
  Future<void> saveProfile(HotspotProfileEntity profile) async {
    final now = DateTime.now();
    await _database
        .into(_database.hotspotProfiles)
        .insertOnConflictUpdate(
          HotspotProfilesCompanion.insert(
            id: profile.id,
            routerId: profile.routerId,
            name: profile.name,
            rateLimit: Value(profile.rateLimit),
            validityMinutes: Value(profile.validityMinutes),
            priceMinor: Value(profile.priceMinor),
            currency: Value(profile.currency),
            updatedAt: Value(now),
          ),
        );
    await _publishWorkspace();
  }

  @override
  Future<List<HotspotProfileEntity>> getProfiles(String routerId) async {
    final records =
        await (_database.select(_database.hotspotProfiles)
              ..where((table) => table.routerId.equals(routerId))
              ..orderBy([(table) => OrderingTerm.asc(table.name)]))
            .get();
    return records.map(_mapProfile).toList();
  }

  Future<VoucherEntity> _mapVoucher(VoucherRecord record) async {
    return VoucherEntity(
      id: record.id,
      routerId: record.routerId,
      profileId: record.profileId,
      username: record.username,
      password: record.hasPassword
          ? await _secretStore.readPassword(record.id)
          : null,
      priceMinor: record.priceMinor,
      currency: record.currency,
      validityMinutes: record.validityMinutes,
      generatedAt: record.generatedAt,
      printedAt: record.printedAt,
      soldAt: record.soldAt,
      note: record.note,
    );
  }

  Future<void> _publishWorkspace() async {
    try {
      await _cloudBackupService?.uploadCloudBackup();
    } catch (_) {
      // Voucher persistence must remain available while cloud sync is offline.
    }
  }
}

HotspotProfileEntity _mapProfile(HotspotProfileRecord record) {
  return HotspotProfileEntity(
    id: record.id,
    routerId: record.routerId,
    name: record.name,
    rateLimit: record.rateLimit,
    validityMinutes: record.validityMinutes,
    priceMinor: record.priceMinor,
    currency: record.currency,
  );
}
