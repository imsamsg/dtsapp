/// A company the signed-in user is assigned to.
class CompanyOption {
  const CompanyOption({
    required this.companyId,
    required this.branchId,
    required this.name,
    required this.roleName,
    required this.isCurrent,
  });

  factory CompanyOption.fromJson(Map<String, dynamic> json) => CompanyOption(
    companyId: json['companyId'] as String,
    branchId: (json['branchId'] as String?) ?? '',
    name: (json['companyName'] as String?) ?? json['companyId'] as String,
    roleName: (json['roleName'] as String?) ?? '',
    isCurrent: json['isCurrent'] == true,
  );

  final String companyId;
  final String branchId;
  final String name;
  final String roleName;
  final bool isCurrent;
}
