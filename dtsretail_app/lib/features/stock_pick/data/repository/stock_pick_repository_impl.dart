import '../datasource/remote/stock_pick_remote_datasource.dart';
import '../mappers/stock_pick_mapper.dart';
import '../../domain/entities/stock_pick.dart';
import '../../domain/entities/stock_pick_line.dart';
import '../../domain/repository/stock_pick_repository.dart';

class StockPickRepositoryImpl implements StockPickRepository {
  StockPickRepositoryImpl(this._remote);

  final StockPickRemoteDatasource _remote;

  @override
  Future<StockPickSearchResult> search({
    required String companyId,
    required String branchId,
    String? status,
    String? warehouse,
    int page = 0,
    int size = 20,
  }) async {
    final dto = await _remote.search(
      companyId: companyId,
      branchId: branchId,
      status: status,
      warehouse: warehouse,
      page: page,
      size: size,
    );
    return dto.toDomain();
  }

  @override
  Future<StockPick> getDetail({
    required String companyId,
    required String branchId,
    required String stockPickId,
  }) async {
    final dto = await _remote.getDetail(companyId: companyId, branchId: branchId, stockPickId: stockPickId);
    return dto.toDomain();
  }

  @override
  Future<StockPick> create({
    required String companyId,
    required String branchId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) async {
    final requestDto = stockPickToCreateDto(companyId: companyId, branchId: branchId, whseCode: whseCode, lines: lines);
    final resultDto = await _remote.create(requestDto);
    return resultDto.toDomain();
  }

  @override
  Future<StockPick> update({
    required String companyId,
    required String branchId,
    required String stockPickId,
    required String whseCode,
    required List<StockPickLine> lines,
  }) async {
    final stored = await _remote.getDetail(companyId: companyId, branchId: branchId, stockPickId: stockPickId);
    final match = matchStoredLines(lines, stored.details ?? const []);
    // The update only adds and changes lines, so removed ones go first. At
    // least one line always stays: deleting the last one deletes the pick.
    for (final line in match.removed) {
      await _remote.deleteLine(
        companyId: companyId,
        branchId: branchId,
        stockPickId: stockPickId,
        prodTypeCode: line.prodType,
        productCode: line.productCode,
      );
    }
    final requestDto = stockPickToCreateDto(
      companyId: companyId,
      branchId: branchId,
      whseCode: whseCode,
      lines: lines,
      lineNos: match.lineNos,
    );
    final resultDto = await _remote.update(
      requestDto,
      companyId: companyId,
      branchId: branchId,
      stockPickId: stockPickId,
    );
    return resultDto.toDomain();
  }

  @override
  Future<void> delete({required String companyId, required String branchId, required String stockPickId}) {
    return _remote.delete(companyId: companyId, branchId: branchId, stockPickId: stockPickId);
  }
}
