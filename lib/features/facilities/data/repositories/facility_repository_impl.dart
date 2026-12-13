import '../../../../core/data/data_record.dart';
import '../../../../core/data/supabase_repository.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/utils/result.dart';
import '../../../audit/data/models/audit_actor.dart';
import '../models/asset.dart';
import '../models/building.dart';
import '../models/facility.dart';
import '../models/facility_draft.dart';
import 'facility_repository.dart';

/// Supabase-backed [FacilityRepository] (Objective 1).
///
/// The app checks a draft's shape before asking (FacilityDraft.problem);
/// the facility functions check what only the database can see — the code
/// is free across rooms, equipment, materials and tools, and the room
/// exists — and audit the change under the caller's own name.
class FacilityRepositoryImpl extends SupabaseRepository
    implements FacilityRepository {
  const FacilityRepositoryImpl({
    required super.client,
    required super.guard,
    super.live,
  });

  static const String _facilities = 'facilities';
  static const String _assets = 'assets';
  static const String _buildings = 'buildings';

  @override
  Stream<Result<List<Building>>> watchBuildings() =>
      watchMany(stream: liveRows(_buildings), convert: Building.fromRecord).map(
        (result) => result.map(
          (buildings) =>
              [
                for (final building in buildings)
                  if (!building.isDeleted) building,
              ]..sort(
                (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
              ),
        ),
      );

  @override
  Future<Result<String>> createBuilding({
    required BuildingDraft draft,
    required AuditActor actor,
  }) async {
    if (draft.problem case final problem?) {
      return Result.failure(ValidationFailure(problem));
    }
    final clean = draft.normalized();
    return rpcOnce<String>('create_building', {
      'name': clean.name,
      'description': clean.description,
      'latitude': clean.latitude,
      'longitude': clean.longitude,
      'code': clean.code,
    });
  }

  @override
  Future<Result<void>> updateBuilding({
    required String buildingId,
    required BuildingDraft draft,
    required AuditActor actor,
  }) async {
    if (draft.problem case final problem?) {
      return Result.failure(ValidationFailure(problem));
    }
    final clean = draft.normalized();
    return rpc('update_building', {
      'id': buildingId,
      'name': clean.name,
      'description': clean.description,
      'latitude': clean.latitude,
      'longitude': clean.longitude,
      'code': clean.code,
    });
  }

  @override
  Future<Result<void>> deleteBuilding({
    required String buildingId,
    required AuditActor actor,
  }) => rpc('delete_building', {'id': buildingId});

  @override
  Future<Result<Facility>> getFacilityById(String id) =>
      getOne(table: _facilities, id: id, convert: Facility.fromRecord);

  @override
  Future<Result<Facility>> getFacilityByQrCode(String qrCode) => _byQrCode(
    table: _facilities,
    qrCode: qrCode,
    convert: Facility.fromRecord,
    label: 'facility',
  );

  @override
  Future<Result<List<Facility>>> getFacilities({bool activeOnly = true}) {
    final query = client
        .from(_facilities)
        .select()
        .isFilter('deleted_at', null);
    return getMany(
      query: activeOnly ? query.eq('is_active', true) : query,
      convert: Facility.fromRecord,
    );
  }

  /// Rooms still registered. A deleted one is still found by its id, for
  /// the reports that name it.
  @override
  Stream<Result<List<Facility>>> watchFacilities() =>
      watchMany(
        stream: liveRows(_facilities),
        convert: Facility.fromRecord,
      ).map(
        (result) => result.map(
          (facilities) =>
              [
                for (final facility in facilities)
                  if (!facility.isDeleted) facility,
              ]..sort((a, b) {
                final byBuilding = a.buildingName.toLowerCase().compareTo(
                  b.buildingName.toLowerCase(),
                );
                if (byBuilding != 0) return byBuilding;
                return (a.roomIdentifier ?? '').toLowerCase().compareTo(
                  (b.roomIdentifier ?? '').toLowerCase(),
                );
              }),
        ),
      );

  @override
  Future<Result<String>> createFacility({
    required FacilityDraft draft,
    required AuditActor actor,
  }) async {
    if (draft.problem case final problem?) {
      return Result.failure(ValidationFailure(problem));
    }
    final clean = draft.normalized();
    final id = SupabaseRepository.newId();
    return rpcOnce<String>('create_facility', {
      'id': id,
      'building_name': clean.buildingName,
      'room_identifier': clean.roomIdentifier,
      'location_description': clean.locationDescription,
      'latitude': clean.latitude,
      'longitude': clean.longitude,
      'qr_code': clean.qrCode ?? FacilityDraft.defaultQrCode(id),
      'building_id': clean.buildingId,
      'floor': clean.floor,
    });
  }

  @override
  Future<Result<void>> updateFacility({
    required String facilityId,
    required FacilityDraft draft,
    required AuditActor actor,
  }) async {
    if (draft.problem case final problem?) {
      return Result.failure(ValidationFailure(problem));
    }
    final clean = draft.normalized();
    return rpc('update_facility', {
      'id': facilityId,
      'building_name': clean.buildingName,
      'room_identifier': clean.roomIdentifier,
      'location_description': clean.locationDescription,
      'latitude': clean.latitude,
      'longitude': clean.longitude,
      // Null keeps the room's code.
      'qr_code': clean.qrCode,
      'building_id': clean.buildingId,
      'floor': clean.floor,
    });
  }

  @override
  Future<Result<void>> setFacilityActive({
    required String facilityId,
    required bool active,
    required AuditActor actor,
  }) => rpc('set_facility_active', {'id': facilityId, 'active': active});

  @override
  Future<Result<void>> deleteFacility({
    required String facilityId,
    required AuditActor actor,
  }) => rpc('delete_facility', {'id': facilityId});

  @override
  Future<Result<Asset>> getAssetById(String id) =>
      getOne(table: _assets, id: id, convert: Asset.fromRecord);

  @override
  Future<Result<Asset>> getAssetByQrCode(String qrCode) => _byQrCode(
    table: _assets,
    qrCode: qrCode,
    convert: Asset.fromRecord,
    label: 'asset',
  );

  @override
  Future<Result<List<Asset>>> getAssetsForFacility(
    String facilityId, {
    bool activeOnly = true,
  }) {
    final query = client
        .from(_assets)
        .select()
        .eq('facility_id', facilityId)
        .isFilter('deleted_at', null);
    return getMany(
      query: activeOnly ? query.eq('is_active', true) : query,
      convert: Asset.fromRecord,
    );
  }

  @override
  Stream<Result<List<Asset>>> watchAssets() =>
      watchMany(stream: liveRows(_assets), convert: Asset.fromRecord).map(
        (result) => result.map(
          (assets) =>
              [
                for (final asset in assets)
                  if (!asset.isDeleted) asset,
              ]..sort(
                (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
              ),
        ),
      );

  @override
  Future<Result<String>> createAsset({
    required AssetDraft draft,
    required AuditActor actor,
  }) async {
    if (draft.problem case final problem?) {
      return Result.failure(ValidationFailure(problem));
    }
    final clean = draft.normalized();
    final id = SupabaseRepository.newId();
    return rpcOnce<String>('create_asset', {
      'id': id,
      'name': clean.name,
      'facility_id': clean.facilityId,
      'condition': clean.condition.id,
      'category': clean.category,
      'serial_number': clean.serialNumber,
      'qr_code': clean.qrCode ?? AssetDraft.defaultQrCode(id),
    });
  }

  @override
  Future<Result<void>> updateAsset({
    required String assetId,
    required AssetDraft draft,
    required AuditActor actor,
  }) async {
    if (draft.problem case final problem?) {
      return Result.failure(ValidationFailure(problem));
    }
    final clean = draft.normalized();
    return rpc('update_asset', {
      'id': assetId,
      'name': clean.name,
      'facility_id': clean.facilityId,
      'condition': clean.condition.id,
      'category': clean.category,
      'serial_number': clean.serialNumber,
      'qr_code': clean.qrCode,
    });
  }

  @override
  Future<Result<void>> setAssetActive({
    required String assetId,
    required bool active,
    required AuditActor actor,
  }) => rpc('set_asset_active', {'id': assetId, 'active': active});

  @override
  Future<Result<void>> deleteAsset({
    required String assetId,
    required AuditActor actor,
  }) => rpc('delete_asset', {'id': assetId});

  /// QR lookup, shared by rooms and equipment. An unregistered code is
  /// [NotFoundFailure], not an error: §1.5 limits QR identification to
  /// registered items, so scanning an unknown sticker is expected.
  Future<Result<T>> _byQrCode<T>({
    required String table,
    required String qrCode,
    required T Function(DataRecord) convert,
    required String label,
  }) async {
    // A deleted room's or equipment's code may be on one added since.
    final matches = await getMany(
      query: client
          .from(table)
          .select()
          .eq('qr_code', qrCode)
          .isFilter('deleted_at', null)
          .limit(1),
      convert: convert,
    );
    return matches.fold(
      (list) => list.isEmpty
          ? Result.failure(
              NotFoundFailure(
                'No registered $label matches that QR code. It may not be '
                'registered in GSUhub yet.',
              ),
            )
          : Result.success(list.first),
      Result.failure,
    );
  }
}
