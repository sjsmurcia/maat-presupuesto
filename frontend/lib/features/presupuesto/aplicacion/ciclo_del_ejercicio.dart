import 'package:flutter_riverpod/flutter_riverpod.dart';

/// El año de hoy, con el reloj del navegador: el ejercicio actual es el del
/// año calendario (D61). Los tests lo fijan.
final anioDeHoyProvider = Provider<int>((ref) => DateTime.now().year);
