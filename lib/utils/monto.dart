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

/// Formatea montos mientras se escriben.
///
/// Los enteros se agrupan con punto (`2785` → `2.785`) y el separador decimal
/// es la coma, con un máximo de dos decimales. Escribir un punto o una coma
/// siempre inicia la parte decimal (`2.785` + `.` → `2.785,`), de modo que
/// nunca hay conflicto entre ambos separadores ni saltos del cursor.
class MontoFormatter extends TextInputFormatter {
  const MontoFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final anterior = oldValue.text;
    final nuevo = newValue.text;

    final fin = newValue.selection.baseOffset < 0
        ? nuevo.length
        : newValue.selection.baseOffset.clamp(0, nuevo.length);

    final edicion = _edicionSimple(anterior, nuevo);
    final separadorEscrito =
        edicion?.insertado == '.' || edicion?.insertado == ',';

    var corte = _corteDecimal(
      nuevo,
      indiceSeparador: separadorEscrito ? edicion!.indice : null,
    );
    if (corte < 0 && edicion == null) {
      // Texto pegado o reemplazado de una vez: si trae un punto que no es
      // agrupamiento de miles, se interpreta como decimal (`2785.64`).
      corte = _corteDecimalPegado(nuevo);
    }

    var digitos = corte >= 0
        ? _soloDigitos(nuevo.substring(0, corte))
        : _soloDigitos(nuevo);
    var decimales = corte >= 0 ? _soloDigitos(nuevo.substring(corte + 1)) : '';

    // Borrar el separador decimal descarta la parte decimal en lugar de
    // fusionarla con los enteros: `5,50` → `5`.
    final corteAnterior = _corteDecimal(anterior);
    if (corte < 0 &&
        corteAnterior >= 0 &&
        edicion?.borrado != null &&
        edicion!.indice == corteAnterior) {
      digitos = _soloDigitos(anterior.substring(0, corteAnterior));
      decimales = '';
    }

    if (decimales.length > 2) {
      decimales = decimales.substring(0, 2);
    }

    final texto = digitos.isEmpty && decimales.isEmpty
        ? ''
        : _unir(digitos, decimales, conSeparador: corte >= 0);

    if (texto.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    // Al escribir al final el cursor queda al final (también detrás del
    // separador decimal); en ediciones intermedias se ubica tras el último
    // dígito que quedó antes del cursor.
    final offset = fin >= nuevo.length
        ? texto.length
        : _offsetDespuesDeDigitos(
            texto,
            _soloDigitos(nuevo.substring(0, fin)).length,
          );

    return newValue.copyWith(
      text: texto,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

/// Una edición de un solo carácter (escritura o borrado) y su posición.
class _Edicion {
  const _Edicion({required this.indice, this.insertado, this.borrado});

  final int indice;
  final String? insertado;
  final String? borrado;
}

_Edicion? _edicionSimple(String anterior, String nuevo) {
  final escribiendo = nuevo.length > anterior.length;
  final largo = escribiendo ? nuevo : anterior;
  final corto = escribiendo ? anterior : nuevo;
  if (largo.length != corto.length + 1) return null;

  var i = 0;
  while (i < corto.length && largo[i] == corto[i]) {
    i++;
  }
  if (largo.substring(i + 1) != corto.substring(i)) return null;

  final caracter = largo[i];
  return escribiendo
      ? _Edicion(indice: i, insertado: caracter)
      : _Edicion(indice: i, borrado: caracter);
}

/// Posición del separador decimal en el texto, o `-1` si solo hay enteros.
///
/// La coma siempre es decimal. Un punto solo lo es cuando el usuario acaba de
/// escribirlo (`indiceSeparador`) o cuando viene en un texto pegado que no
/// forma un agrupamiento de miles; si no, todos los puntos son de miles.
int _corteDecimal(String texto, {int? indiceSeparador}) {
  final coma = texto.indexOf(',');
  if (coma >= 0) return coma;

  if (indiceSeparador != null &&
      indiceSeparador < texto.length &&
      texto[indiceSeparador] == '.') {
    return indiceSeparador;
  }
  return -1;
}

int _corteDecimalPegado(String texto) {
  final punto = texto.indexOf('.');
  if (punto < 0) return -1;
  if (punto >= texto.length - 1) return -1;
  if (texto.indexOf('.', punto + 1) >= 0) return -1;
  return _esAgrupamientoMiles(texto) ? -1 : punto;
}

String _soloDigitos(String texto) => texto.replaceAll(RegExp(r'\D'), '');

bool _esAgrupamientoMiles(String texto) =>
    RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(texto);

String _unir(
  String digitos,
  String decimales, {
  bool conSeparador = false,
}) {
  final entero = digitos.replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+$)'),
    (match) => '${match.group(1)}.',
  );
  return decimales.isEmpty && !conSeparador
      ? entero
      : '$entero,$decimales';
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
