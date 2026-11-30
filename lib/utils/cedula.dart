/// Formatea una cédula agrupando los dígitos de derecha a izquierda.
///
/// Acepta valores con o sin puntos, espacios u otros caracteres, por lo que
/// también sirve para normalizar registros antiguos:
///
/// ```dart
/// formatearCedula('34125789');  // '34.125.789'
/// formatearCedula('34.125.789'); // '34.125.789'
/// ```
String formatearCedula(String valor) {
  final digitos = valor.replaceAll(RegExp(r'\D'), '');
  final buffer = StringBuffer();

  for (var i = 0; i < digitos.length; i++) {
    if (i > 0 && (digitos.length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digitos[i]);
  }

  return buffer.toString();
}
