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

/// Permite escribir montos con agrupamiento automático de miles.
///
/// El separador decimal es la coma (`7,5` → `7,5`) y los miles se agrupan con
/// punto (`1234` → `1.234`). También acepta punto decimal si no forma un
/// agrupamiento de miles (`7.5` → `7,5`).
class MontoFormatter extends TextInputFormatter {
  const MontoFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final fin = newValue.selection.baseOffset.clamp(
      0,
      newValue.text.length,
    );
    final digitosAntesDelCursor = newValue.text
        .substring(0, fin)
        .replaceAll(RegExp(r'\D'), '')
        .length;
    final partes = _partesEntrada(newValue.text);
    if (partes.digitos.isEmpty) {
      return newValue.copyWith(
        text: '',
        selection: const TextSelection.collapsed(offset: 0),
      );
    }

    // Solo se permiten dos decimales en los montos.
    final decimales = partes.decimales.length > 2
        ? partes.decimales.substring(0, 2)
        : partes.decimales;
    final texto = _unir(partes.digitos, decimales);
    return newValue.copyWith(
      text: texto,
      selection: TextSelection.collapsed(
        offset: _offsetDespuesDeDigitos(texto, digitosAntesDelCursor),
      ),
    );
  }
}

class _PartesMonto {
  const _PartesMonto({required this.digitos, required this.decimales});

  final String digitos;
  final String decimales;
}

_PartesMonto _partesEntrada(String texto) {
  final coma = texto.indexOf(',');
  if (coma >= 0) {
    return _PartesMonto(
      digitos: texto.substring(0, coma).replaceAll(RegExp(r'\D'), ''),
      decimales: texto.substring(coma + 1).replaceAll(RegExp(r'\D'), ''),
    );
  }

  final puntos = texto.split('.').length - 1;
  if (puntos == 1 && !_esAgrupamientoMiles(texto)) {
    final posicion = texto.indexOf('.');
    return _PartesMonto(
      digitos: texto.substring(0, posicion).replaceAll(RegExp(r'\D'), ''),
      decimales: texto.substring(posicion + 1).replaceAll(RegExp(r'\D'), ''),
    );
  }
  if (puntos > 1) {
    final posicion = texto.lastIndexOf('.');
    return _PartesMonto(
      digitos: texto.substring(0, posicion).replaceAll(RegExp(r'\D'), ''),
      decimales: texto.substring(posicion + 1).replaceAll(RegExp(r'\D'), ''),
    );
  }

  return _PartesMonto(
    digitos: texto.replaceAll(RegExp(r'\D'), ''),
    decimales: '',
  );
}

bool _esAgrupamientoMiles(String texto) =>
    RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(texto);

String _unir(String digitos, String decimales) {
  final entero = digitos.replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+$)'),
    (match) => '${match.group(1)}.',
  );
  return decimales.isEmpty ? entero : '$entero,$decimales';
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
