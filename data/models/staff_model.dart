/// Staff member document model under `businesses/{bizId}/staff/{id}`.
class StaffModel {
  const StaffModel({
    required this.id,
    required this.name,
    required this.role,
    required this.skills,
    required this.status,
    this.phone = '',
    this.photoUrl,
    this.userId,
    this.inviteCode,
    this.invitedEmail,
    this.shifts = const {},
    this.leaveDates = const [],
  });

  final String id;
  final String name;
  final String role;
  final List<String> skills;
  final String status;
  final String phone;
  final String? photoUrl;
  final String? userId;
  final String? inviteCode;
  final String? invitedEmail;
  final Map<String, String> shifts;
  final List<String> leaveDates;

  bool get isActive => status == 'active';

  bool isOnLeaveOn(DateTime date) {
    final key =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return leaveDates.contains(key);
  }

  factory StaffModel.fromMap(String id, Map<String, dynamic> map) {
    final rawSkills = map['skills'];
    final skills = rawSkills is List
        ? rawSkills.map((e) => e.toString()).toList()
        : const <String>[];

    final rawShifts = map['shifts'];
    final shifts = <String, String>{};
    if (rawShifts is Map) {
      for (final entry in rawShifts.entries) {
        shifts[entry.key.toString()] = entry.value.toString();
      }
    }

    final rawLeaves = map['leaveDates'];
    final leaveDates = rawLeaves is List
        ? rawLeaves.map((e) => e.toString()).toList()
        : const <String>[];

    return StaffModel(
      id: id,
      name: (map['name'] as String?) ?? '',
      role: (map['role'] as String?) ?? 'Stylist',
      skills: skills,
      status: (map['status'] as String?) ?? 'active',
      phone: (map['phone'] as String?) ?? '',
      photoUrl: map['photoUrl'] as String?,
      userId: map['userId'] as String?,
      inviteCode: map['inviteCode'] as String?,
      invitedEmail: map['invitedEmail'] as String?,
      shifts: shifts,
      leaveDates: leaveDates,
    );
  }
}
