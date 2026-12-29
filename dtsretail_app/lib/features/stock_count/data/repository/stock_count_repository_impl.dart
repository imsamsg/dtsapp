import '../datasource/remote/stock_count_remote_datasource.dart';
import '../mappers/stock_count_mapper.dart';
import '../../domain/entities/stock_count.dart';
import '../../domain/entities/stock_count_line.dart';
import '../../domain/repository/stock_count_repository.dart';

class StockCountRepositoryImpl implements StockCountRepository {
  StockCountRepositoryImpl(this._remote);

  final StockCountRemoteDatasource _remote;

  @override
  Future<StockCountSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    String? search,
    int page = 0,
    int size = 20,
  }) async {
    final dto = await _remote.search(
      companyId: companyId,
      branchId: branchId,
      status: status,
      warehouse: warehouse,
      search: search,
      page: page,
      size: size,
    );
    return dto.toDomain();
  }

  @override
  Future<StockCount> getDetail({required String companyId, required String branchId, required String stockcntId}) async {
    final dto = await _remote.getDetail(companyId: companyId, branchId: branchId, stockcntId: stockcntId);
    return dto.toDomain();
  }

  @override
  Future<StockCount> create({
    required String companyId,
    required String branchId,
    required String cntType,
    required String whseCode,
    required List<StockCountLine> lines,
    required String userId,
  }) async {
    final requestDto = stockCountToCreateDto(
      companyId: companyId,
      branchId: branchId,
      cntType: cntType,
      whseCode: whseCode,
      lines: lines,
      stockcntDate: DateTime.now(),
      createdBy: userId,
    );
    final resultDto = await _remote.create(requestDto, userId: userId);
    return resultDto.toDomain();
  }

  @override
  Future<StockCount> update({
    required String companyId,
    required String branchId,
    required String stockcntId,
    required String cntType,
    required String whseCode,
    required List<StockCountLine> lines,
    required String userId,
  }) async {
    final requestDto = stockCountToCreateDto(
      companyId: companyId,
      branchId: branchId,
      cntType: cntType,
      whseCode: whseCode,
      lines: lines,
      updatedBy: userId,
    );
    final resultDto = await _remote.update(
      requestDto,
      companyId: companyId,
      branchId: branchId,
      stockcntId: stockcntId,
      userId: userId,
    );
    return resultDto.toDomain();
  }

  @override
  Future<void> approve({
    required String companyId,
    required String branchId,
    required String stockcntId,
    required String userId,
  }) =>
      _remote.approve(companyId: companyId, branchId: branchId, stockcntId: stockcntId, userId: userId);

  @override
  Future<void> postStock({
    required String companyId,
    required String branchId,
    required String stockcntId,
    required String userId,
  }) =>
      _remote.postStock(companyId: companyId, branchId: branchId, stockcntId: stockcntId, userId: userId);
}
