// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'store_policy_dao.dart';

// ignore_for_file: type=lint
mixin _$StorePolicyDaoMixin on DatabaseAccessor<AppDatabase> {
  $StorePoliciesTable get storePolicies => attachedDatabase.storePolicies;
  StorePolicyDaoManager get managers => StorePolicyDaoManager(this);
}

class StorePolicyDaoManager {
  final _$StorePolicyDaoMixin _db;
  StorePolicyDaoManager(this._db);
  $$StorePoliciesTableTableManager get storePolicies =>
      $$StorePoliciesTableTableManager(_db.attachedDatabase, _db.storePolicies);
}
