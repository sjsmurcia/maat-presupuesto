import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maat_presupuesto/core/navegador/navegador.dart';

/// Si el navegador tiene red ahora, y cada vez que cambia (D134).
final hayRedProvider = StreamProvider<bool>((ref) => cambiosDeLaRed());
