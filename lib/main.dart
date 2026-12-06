import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'screens/app_shell.dart';
import 'screens/splash_screen.dart';
import 'widgets/responsive_app_frame.dart';
import 'theme/app_colors.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final name in ['Montserrat', 'PlayfairDisplay']) {
      final text = await rootBundle.loadString('google_fonts/OFL-$name.txt');
      yield LicenseEntryWithLineBreaks(['google_fonts'], text);
    }
  });
  runApp(const HatFinderApp());
}

class HatFinderApp extends StatelessWidget {
  const HatFinderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Moon Ridge Hat Finder',
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        if (child == null) return const SizedBox.shrink();
        return ResponsiveAppFrame(child: child);
      },
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light, // Shift to Premium Light Mode
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.turquoise, // Turquoise Accent
          primary: AppColors.espresso, // Dark Espresso
          secondary: AppColors.turquoise, // Turquoise
          surface: Colors.white,
          onPrimary: Colors.white,
          onSecondary: Colors.white,
        ),
        scaffoldBackgroundColor: Colors.white,
        textTheme:
            GoogleFonts.montserratTextTheme(Theme.of(context).textTheme).apply(
          bodyColor: AppColors.espresso,
          displayColor: AppColors.espresso,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.espresso,
          elevation: 0,
        ),
      ),
      home: kIsWeb ? AppShell() : const SplashScreen(),
    );
  }
}
