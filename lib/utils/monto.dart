import 'package:flutter/services.dart';

/// Convierte la entrada del usuario a un monto, aceptando coma o punto decimal.
double? parsearMonto(String valor) =>
    double.tryParse(valor.trim().replaceAll(',', '.'));

/// Presentación uniforme de montos en tarjetas y en el resumen exportado.
String formatearMonto(double valor) => valor.toStringAsFixed(2);

/// Permite escribir montos libres como `10`, `7.5` o `7,5`.
///
/// Normaliza la coma a punto y descarta caracteres que no sean dígitos o el
/// primer separador decimal.
class MontoFormatter extends TextInputFormatter {
  const MontoFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final buffer = StringBuffer();
    var tieneDecimal = false;

    for (var i = 0; i < newValue.text.length; i++) {
      final codigo = newValue.text.codeUnitAt(i);
      final esDigito = codigo >= 48 && codigo <= 57;
      final esSeparador = codigo == 46 || codigo == 44;

      if (esDigito) {
        buffer.writeCharCode(codigo);
      } else if (esSeparador && !tieneDecimal) {
        buffer.write('.');
        tieneDecimal = true;
      }
    }

    final texto = buffer.toString();
    return newValue.copyWith(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
    );
  }
}
