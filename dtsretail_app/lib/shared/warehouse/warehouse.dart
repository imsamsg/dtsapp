class Warehouse {
  const Warehouse({required this.code, required this.description, required this.branchCode, this.isActive = true});

  final String code;
  final String description;
  final String branchCode;

  /// False when the warehouse is switched off (`activeYN`).
  final bool isActive;
}
