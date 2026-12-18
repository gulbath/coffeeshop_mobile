import '../entities/worker_account.dart';

abstract interface class WorkerRepository {
  Future<List<WorkerAccount>> getWorkers({
    String? search,
    bool? isActive,
  });

  Future<WorkerAccount> createWorker({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    String? phone,
  });

  Future<WorkerAccount> updateWorker({
    required int id,
    required String name,
    required String email,
    String? phone,
    String? password,
    String? passwordConfirmation,
  });

  Future<WorkerAccount> toggleWorkerStatus({
    required int id,
    required bool isActive,
  });
}
