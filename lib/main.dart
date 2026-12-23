import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:neon_dash/services/feedback_service.dart';
import 'services/ad_service.dart';
import 'services/storage_service.dart';
import 'ui/game_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock to portrait mode for one-handed hyper-casual play.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  await StorageService.instance.init();
  await AdService.instance.initialize();
  await FeedbackService.instance.init();
  await AdService.instance.initialize();

  runApp(const NeonDashApp());
}

class NeonDashApp extends StatelessWidget {
  const NeonDashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Neon Dash',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A0E21),
      ),
      home: const GameScreen(),
    );
  }
}
