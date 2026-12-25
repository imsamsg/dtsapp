/// Values of the product search's `searchKey`, as dtsapi's ProductService reads
/// them. Its API description lists other numbers for barcode and title.
abstract final class ProductSearchKey {
  static const any = 0;
  static const code = 1;
  static const barcode = 2;
  static const title = 3;

  static const labels = {any: 'Any', code: 'Code', barcode: 'Barcode', title: 'Title'};
}
