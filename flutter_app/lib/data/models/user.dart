import 'json.dart';

/// Mirrors the backend's public user shape (backend/api/src/services/user.service.ts).
enum UserRole { CITIZEN, ADMIN, ENGINEER }

enum AccountStatus { PENDING_VERIFICATION, ACTIVE, DEACTIVATED }

class User {
  const User({
    required this.id,
    required this.fullName,
    required this.mobileNumber,
    required this.role,
    required this.status,
    required this.mobileVerifiedAt,
    required this.mustChangePassword,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String fullName;
  final String mobileNumber;
  final UserRole role;
  final AccountStatus status;
  final DateTime? mobileVerifiedAt;
  final bool mustChangePassword;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory User.fromJson(dynamic value) {
    final json = asJson(value);
    return User(
      id: reqString(json, 'id'),
      fullName: reqString(json, 'fullName'),
      mobileNumber: reqString(json, 'mobileNumber'),
      role: UserRole.values.byName(reqString(json, 'role')),
      status: AccountStatus.values.byName(reqString(json, 'status')),
      mobileVerifiedAt: optDate(json, 'mobileVerifiedAt'),
      mustChangePassword: reqBool(json, 'mustChangePassword'),
      createdAt: reqDate(json, 'createdAt'),
      updatedAt: reqDate(json, 'updatedAt'),
    );
  }
}

class Paginated<T> {
  const Paginated({required this.items, required this.page, required this.pageSize, required this.total});

  final List<T> items;
  final int page;
  final int pageSize;
  final int total;

  int get totalPages => total == 0 ? 1 : (total / pageSize).ceil();

  factory Paginated.fromJson(dynamic value, T Function(dynamic) item) {
    final json = asJson(value);
    return Paginated(
      items: reqList(json, 'items', item),
      page: reqInt(json, 'page'),
      pageSize: reqInt(json, 'pageSize'),
      total: reqInt(json, 'total'),
    );
  }
}

class EngineerWorkload {
  const EngineerWorkload({required this.openJobs, required this.awaitingConfirmation, required this.completedJobs});

  final int openJobs;
  final int awaitingConfirmation;
  final int completedJobs;

  factory EngineerWorkload.fromJson(dynamic value) {
    final json = asJson(value);
    return EngineerWorkload(
      openJobs: reqInt(json, 'openJobs'),
      awaitingConfirmation: reqInt(json, 'awaitingConfirmation'),
      completedJobs: reqInt(json, 'completedJobs'),
    );
  }
}

/// Admin view of an engineer account: the public user plus workload counts.
class EngineerAccount {
  const EngineerAccount({required this.user, required this.workload});

  final User user;
  final EngineerWorkload workload;

  factory EngineerAccount.fromJson(dynamic value) {
    final json = asJson(value);
    return EngineerAccount(user: User.fromJson(json), workload: EngineerWorkload.fromJson(json['workload']));
  }

  EngineerAccount withUser(User updated) => EngineerAccount(user: updated, workload: workload);
}
