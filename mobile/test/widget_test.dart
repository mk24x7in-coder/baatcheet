import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:baatcheet/providers/app_state.dart';
import 'package:baatcheet/services/voice_room_controller.dart';
import 'package:baatcheet/screens/auth_screen.dart';
import 'package:baatcheet/theme.dart';

void main() {
  testWidgets('AuthScreen renders BaatCheet branding and login/signup controls', (WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AppState()),
          ChangeNotifierProvider(create: (_) => VoiceRoomController()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const AuthScreen(),
        ),
      ),
    );

    expect(find.text('BaatCheet • बातचीत'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Sign Up'), findsOneWidget);
    expect(find.text('Shuru Karein'), findsOneWidget);
    expect(find.text('Aarav (Host)'), findsOneWidget);
  });
}
