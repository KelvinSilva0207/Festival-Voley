import 'package:flutter/services.dart';

/// Convierte la entrada del usuario a un monto.
///
/// Acepta el formato mostrado por la app (`1.234,56`) y también valores
/// simples con punto o coma decimal (`1234.56`, `1234,56`).
double? parsearMonto(String valor) {
  final texto = valor.trim();
  if (texto.isEmpty) return null;

  final tieneComa = texto.contains(',');
  final tienePunto = texto.contains('.');

  String normalizado;
  if (tieneComa && tienePunto) {
    final coma = texto.lastIndexOf(',');
    final punto = texto.lastIndexOf('.');
    final separadorDecimal = coma > punto ? ',' : '.';
    final separadorMiles = separadorDecimal == ',' ? '.' : ',';
    normalizado = texto
        .replaceAll(separadorMiles, '')
        .replaceFirst(separadorDecimal, '.');
  } else if (tieneComa) {
    normalizado = texto.replaceAll(',', '.');
  } else if (tienePunto && !_esAgrupamientoMiles(texto)) {
    normalizado = texto;
  } else {
    normalizado = texto.replaceAll('.', '');
  }

  return double.tryParse(normalizado);
}

/// Presentación uniforme con separador de miles y dos decimales: `1.234,56`.
String formatearMonto(double valor) {
  if (!valor.isFinite) return valor.toStringAsFixed(2);

  final signo = valor < 0 ? '-' : '';
  final partes = valor.abs().toStringAsFixed(2).split('.');
  final entero = partes[0].replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+$)'),
    (match) => '${match.group(1)}.',
  );

  return '$signo$entero,${partes[1]}';
}

bool _esAgrupamientoMiles(String texto) =>
    RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(texto);

/// Formatea montos mientras se escriben (miles con punto, decimal con coma).
class MontoFormatter extends TextInputFormatter {
  const MontoFormatter({this.centavos = false});

  /// Si es true: solo dígitos, los últimos 2 son decimales (modo BCV/Bs).
  final bool centavos;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (centavos) return _formatCentavos(newValue);

    if (newValue.composing.isValid && !newValue.composing.isCollapsed) {
      return newValue;
    }

    final raw = newValue.text;
    if (raw.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final cursor = newValue.selection.baseOffset < 0
        ? raw.length
        : newValue.selection.baseOffset.clamp(0, raw.length);
    final before = raw.substring(0, cursor);
    final digitsBefore = _soloDigitos(before).length;
    final cursorTrasSeparador = before.endsWith(',') || before.endsWith('.');

    final oldText = oldValue.text;
    final insercionSimple = raw.length == oldText.length + 1;
    final borradoSimple = raw.length + 1 == oldText.length;
    final insertado = insercionSimple ? raw[cursor - 1] : null;
    final oldCursor = oldValue.selection.baseOffset < 0
        ? oldText.length
        : oldValue.selection.baseOffset.clamp(0, oldText.length);

    // Si se borra justo el separador decimal, se conserva solo la parte entera.
    final sepAnterior = _indiceSeparadorDecimal(oldText);
    if (sepAnterior >= 0 && borradoSimple && cursor == sepAnterior && oldCursor == sepAnterior + 1) {
      final soloEntero = _soloDigitos(oldText.substring(0, sepAnterior));
      final texto = _formatearEntero(soloEntero);
      final offset = _offsetDespuesDeDigitos(texto, _soloDigitos(oldText.substring(0, sepAnterior)).length);
      return TextEditingValue(
        text: texto,
        selection: TextSelection.collapsed(offset: offset),
        composing: TextRange.empty,
      );
    }

    final decimalIndex = _indiceSeparadorDecimal(
      raw,
      cursor: cursor,
      insertado: insertado,
    );

    var intDigits = decimalIndex >= 0
        ? _soloDigitos(raw.substring(0, decimalIndex))
        : _soloDigitos(raw);
    var decDigits = decimalIndex >= 0
        ? _soloDigitos(raw.substring(decimalIndex + 1))
        : '';

    if (decDigits.length > 2) decDigits = decDigits.substring(0, 2);
    if (intDigits.length > 1) {
      intDigits = intDigits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    }
    if (intDigits.isEmpty && (decimalIndex >= 0 || decDigits.isNotEmpty)) {
      intDigits = '0';
    }

    final entero = _formatearEntero(intDigits);
    final texto = decimalIndex >= 0 ? '$entero,$decDigits' : entero;

    if (texto.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    var offset = _offsetDespuesDeDigitos(texto, digitsBefore);
    if (decimalIndex >= 0 && cursorTrasSeparador) {
      final sep = texto.indexOf(',');
      if (sep >= 0) offset = sep + 1;
    }
    offset = offset.clamp(0, texto.length);

    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: offset),
      composing: TextRange.empty,
    );
  }

  static int _indiceSeparadorDecimal(
    String texto, {
    int? cursor,
    String? insertado,
  }) {
    // Si el usuario acaba de escribir un separador, úsalo como decimal.
    if ((insertado == ',' || insertado == '.') && cursor != null) {
      final idx = cursor - 1;
      if (idx >= 0 && idx < texto.length && texto[idx] == insertado) {
        return idx;
      }
    }

    final coma = texto.lastIndexOf(',');
    if (coma >= 0) return coma;

    final puntos = RegExp(r'\.').allMatches(texto).toList();
    if (puntos.isEmpty) return -1;
    if (puntos.length > 1) return -1; // varios puntos: miles

    final punto = puntos.single.start;
    final despues = texto.length - punto - 1;
    final pareceDecimal = despues <= 2;
    final pareceMiles = RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(texto);
    if (pareceDecimal && !pareceMiles) return punto;
    return -1;
  }

  static String _soloDigitos(String texto) => texto.replaceAll(RegExp(r'\D'), '');

  static String _formatearEntero(String digitos) {
    if (digitos.isEmpty) return '';
    return digitos.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+$)'),
      (match) => '${match.group(1)}.',
    );
  }

  static int _offsetDespuesDeDigitos(String texto, int cantidadDigitos) {
    if (cantidadDigitos <= 0) return 0;
    var contados = 0;
    for (var i = 0; i < texto.length; i++) {
      final c = texto.codeUnitAt(i);
      if (c >= 48 && c <= 57) {
        contados++;
        if (contados == cantidadDigitos) return i + 1;
      }
    }
    return texto.length;
  }

  static TextEditingValue _formatCentavos(TextEditingValue newValue) {
    final raw = newValue.text;
    final digits = _soloDigitos(raw);
    if (digits.isEmpty) {
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }
    // últimos 2 son decimales
    final padded = digits.padLeft(3, '0');
    final intPart = padded.substring(0, padded.length - 2).replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final decPart = padded.substring(padded.length - 2);
    final entero = _formatearEntero(intPart.isEmpty ? '0' : intPart);
    final texto = '$entero,$decPart';
    return TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: texto.length),
      composing: TextRange.empty,
    );
  }
}
