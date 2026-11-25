import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:unitry/core/auth/token_store.dart';
import 'package:unitry/core/router/app_router.dart';
import 'package:unitry/data/auth_repository.dart';
import 'package:unitry/features/auth/auth_controller.dart';

AuthController fakeAuth() =>
    AuthController(FakeAuthRepository(), MemoryTokenStore());

Future<GoRouter> pumpApp(
  WidgetTester tester, {
  AuthController? auth,
  String initial = '/home',
}) async {
  final a = auth ?? fakeAuth();
  final router = buildRouter(a, initialLocation: initial);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: a,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

String location(GoRouter router) =>
    router.routerDelegate.currentConfiguration.uri.toString();
