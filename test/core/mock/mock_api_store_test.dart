import 'package:coffeeshop_mobile/core/errors/api_exception.dart';
import 'package:coffeeshop_mobile/core/mock/mock_api_store.dart';
import 'package:coffeeshop_mobile/features/auth/domain/entities/user_role.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('MockApiStore supports full Auth, Worker CRUD, and Profile lifecycle',
      () async {
    final store = MockApiStore(simulatedDelay: Duration.zero);

    // 1. Login Owner
    final ownerSession = await store.login(
      email: 'owner@kedai.id',
      password: 'secret123',
    );
    expect(ownerSession.user.role, UserRole.owner);

    // 2. Owner creates a new Worker
    final created = await store.createWorker(
      name: 'Candra Barista',
      email: 'candra@kedai.id',
      password: 'password123',
      passwordConfirmation: 'password123',
      phone: '081200009999',
    );
    expect(created.role, UserRole.worker);
    expect(created.isActive, isTrue);

    // 3. New Worker can log in, but cannot edit own profile or password (403 — managed by Owner)
    await store.logout();
    final workerSession = await store.login(
      email: 'candra@kedai.id',
      password: 'password123',
    );
    expect(workerSession.user.name, 'Candra Barista');

    expect(
      () => store.updateProfile(
        name: 'Candra Wijaya',
        savedToken: workerSession.token,
      ),
      throwsA(
        isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403),
      ),
    );

    expect(
      () => store.updatePassword(
        currentPassword: 'password123',
        newPassword: 'newpassword999',
        newPasswordConfirmation: 'newpassword999',
        savedToken: workerSession.token,
      ),
      throwsA(
        isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403),
      ),
    );

    // 4. Owner updates Worker password & deactivates worker (blocks login with 403)
    await store.updateWorker(
      id: created.id,
      name: 'Candra Wijaya',
      email: 'candra@kedai.id',
      password: 'newpassword999',
      passwordConfirmation: 'newpassword999',
    );
    await store.toggleWorkerStatus(id: created.id, isActive: false);
    await store.logout();

    expect(
      () => store.login(
        email: 'candra@kedai.id',
        password: 'newpassword999',
      ),
      throwsA(
        isA<ApiException>().having((e) => e.statusCode, 'statusCode', 403),
      ),
    );
  });
}
