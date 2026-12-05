import 'package:flutter/material.dart';

import '../models/atleta.dart';
import '../models/recaudacion.dart';
import '../utils/monto.dart';

/// Bloque compacto con lo recaudado en cada moneda y lo que falta si hay meta.
class RecaudacionResumen extends StatelessWidget {
  const RecaudacionResumen({
    super.key,
    required this.recaudacion,
    this.mostrarDivisa = true,
    this.mostrarBs = true,
  });

  final Recaudacion recaudacion;
  final bool mostrarDivisa;
  final bool mostrarBs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bloques = <Widget>[];
    if (mostrarDivisa) {
      bloques.add(
        Expanded(
          child: _ValorMoneda(
            etiqueta: 'Divisa',
            moneda: Atleta.monedaDivisa,
            valor: recaudacion.recaudadoDivisa,
          ),
        ),
      );
    }
    if (mostrarDivisa && mostrarBs) bloques.add(const SizedBox(width: 12));
    if (mostrarBs) {
      bloques.add(
        Expanded(
          child: _ValorMoneda(
            etiqueta: 'Bolívares',
            moneda: Atleta.monedaBs,
            valor: recaudacion.recaudadoBs,
          ),
        ),
      );
    }
    if (bloques.isEmpty) return const SizedBox.shrink();

    final falta = _textoFaltantes(recaudacion);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF12352A),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2E5E48)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.payments_outlined,
                color: Color(0xFFD4AF37),
                size: 20,
              ),
              const SizedBox(width: 8),
              Text('Recaudación', style: theme.textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 8),
          Row(children: bloques),
          if (falta.isNotEmpty) ...[
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                'Falta: $falta',
                maxLines: 1,
                style: const TextStyle(
                  color: Color(0xFFFFB300),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _textoFaltantes(Recaudacion recaudacion) {
    final partes = <String>[];
    if (mostrarDivisa && recaudacion.metaDivisa != null) {
      partes.add(
        '${Atleta.monedaDivisa} ${formatearMonto(recaudacion.faltaDivisa ?? 0)}',
      );
    }
    if (mostrarBs && recaudacion.metaBs != null) {
      partes.add(
        '${Atleta.monedaBs} ${formatearMonto(recaudacion.faltaBs ?? 0)}',
      );
    }
    return partes.join('  •  ');
  }
}

class _ValorMoneda extends StatelessWidget {
  const _ValorMoneda({
    required this.etiqueta,
    required this.moneda,
    required this.valor,
  });

  final String etiqueta;
  final String moneda;
  final double valor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            etiqueta,
            maxLines: 1,
            style: const TextStyle(color: Color(0xFFD9D9D9), fontSize: 12),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            '$moneda ${formatearMonto(valor)}',
            maxLines: 1,
            style: const TextStyle(
              color: Color(0xFF2ECC71),
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
