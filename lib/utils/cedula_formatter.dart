import 'package:flutter/services.dart';

import 'cedula.dart';

/// Formatea la cédula mientras se escribe: `34125789` → `34.125.789`.
///
/// Elimina cualquier carácter que no sea dígito y mantiene el cursor en la
/// misma posición lógica (después de la misma cantidad de dígitos).
class CedulaFormatter extends TextInputFormatter {
  const CedulaFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final texto = formatearCedula(newValue.text);
    final digitosAntesDelCursor = newValue.text
        .substring(0, newValue.selection.baseOffset)
        .replaceAll(RegExp(r'\D'), '')
        .length;

    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(
        offset: _offsetDespuesDeDigitos(texto, digitosAntesDelCursor),
      ),
    );
  }
}

int _offsetDespuesDeDigitos(String texto, int cantidadDigitos) {
  if (cantidadDigitos <= 0) return 0;

  var contados = 0;
  for (var i = 0; i < texto.length; i++) {
    final codigo = texto.codeUnitAt(i);
    if (codigo >= 48 && codigo <= 57) {
      contados++;
      if (contados == cantidadDigitos) return i + 1;
    }
  }

  return texto.length;
}
