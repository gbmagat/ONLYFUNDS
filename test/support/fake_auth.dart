import 'package:firebase_auth/firebase_auth.dart';

/// A signed-in user that only has a uid, which is all the services read.
class FakeUser implements User {
  FakeUser(this.uid);

  @override
  final String uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A [FirebaseAuth] whose only working member is [currentUser].
class FakeAuth implements FirebaseAuth {
  /// Nobody is signed in.
  FakeAuth() : currentUser = null;

  /// Signed in as [uid].
  FakeAuth.signedIn(String uid) : currentUser = FakeUser(uid);

  @override
  final User? currentUser;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
