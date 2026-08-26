import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:test_flutter_ai_agent_kit/config/app_config.dart';
import 'package:test_flutter_ai_agent_kit/core/network/api_client.dart';
import 'package:test_flutter_ai_agent_kit/core/theme/app_theme.dart';
import 'package:test_flutter_ai_agent_kit/router/router.dart';

void main() {
  runApp(
    ProviderScope(
      // ApiClient 的 baseUrl 來自環境設定，於此注入，
      // 因此 api_client.dart 內的 apiClientProvider 不再拋 UnimplementedError。
      overrides: [
        apiClientProvider.overrideWithValue(
          ApiClient(baseUrl: AppConfig.baseUrl, timeout: AppConfig.timeout),
        ),
      ],
      child: const App(),
    ),
  );
}

/// App 根節點。
class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Test Flutter AI Agent Kit',
      theme: AppTheme.lightTheme,
      builder: AppTheme.lockTextScale,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
