import 'package:flutter/widgets.dart';

/// Clé du navigateur racine : les liens `dudo://join/CODE` poussent le flux
/// « Rejoindre » depuis `main.dart`, hors de tout BuildContext.
final GlobalKey<NavigatorState> dudoNavigatorKey = GlobalKey<NavigatorState>();
