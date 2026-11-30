import 'dart:convert';
import 'dart:io';

/// Datos de la última versión publicada en GitHub Releases.
class InfoActualizacion {
  const InfoActualizacion({
    required this.version,
    required this.urlDescarga,
    required this.titulo,
    required this.notas,
  });

  /// Versión sin la "v" inicial, por ejemplo `1.0.1`.
  final String version;
  final String urlDescarga;
  final String titulo;
  final String notas;
}

/// Consulta GitHub Releases para saber si hay un APK más nuevo.
class UpdateService {
  /// Repositorio configurado según el remoto de git.
  static const String repositorio = 'KelvinSilva0207/Festival-Voley';

  static const String _urlUltimaVersion =
      'https://api.github.com/repos/$repositorio/releases/latest';

  /// Compara versiones tipo `1.0.1` o `v1.0.1` y devuelve true si [remota]
  /// es más nueva que [actual].
  static bool esMasNueva(String remota, String actual) {
    final partesRemota = _partesVersion(remota);
    final partesActual = _partesVersion(actual);
    final largo = partesRemota.length > partesActual.length
        ? partesRemota.length
        : partesActual.length;

    for (var i = 0; i < largo; i++) {
      final valorRemoto = i < partesRemota.length ? partesRemota[i] : 0;
      final valorActual = i < partesActual.length ? partesActual[i] : 0;
      if (valorRemoto != valorActual) return valorRemoto > valorActual;
    }
    return false;
  }

  static List<int> _partesVersion(String version) {
    final limpia = version.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final sinBuild = limpia.split('+').first;
    return sinBuild
        .split('.')
        .map((parte) => int.tryParse(RegExp(r'\d+').stringMatch(parte) ?? '') ?? 0)
        .toList();
  }

  /// Devuelve la última release o `null` si el repositorio aún no tiene
  /// releases publicadas.
  ///
  /// Prefiere el enlace directo del APK adjunto y, si no existe, la página
  /// de la release.
  Future<InfoActualizacion?> buscarUltimaVersion() async {
    final uri = Uri.parse(_urlUltimaVersion);
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);

    try {
      final request = await client.getUrl(uri);
      request.headers.set(HttpHeaders.userAgentHeader, 'Festival-Voley-App');
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/vnd.github+json',
      );

      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      final cuerpo = await response.transform(utf8.decoder).join();

      if (response.statusCode == 404) return null;
      if (response.statusCode != 200) {
        throw HttpException(
          'GitHub respondió ${response.statusCode}',
          uri: uri,
        );
      }

      final datos = jsonDecode(cuerpo) as Map<String, dynamic>;
      final etiqueta = datos['tag_name'] as String? ?? '';
      if (etiqueta.isEmpty) return null;

      String? urlApk;
      final assets = datos['assets'];
      if (assets is List) {
        for (final asset in assets) {
          if (asset is! Map) continue;
          final nombre = '${asset['name']}'.toLowerCase();
          if (!nombre.endsWith('.apk')) continue;
          urlApk = asset['browser_download_url'] as String?;
          if (urlApk != null && urlApk.isNotEmpty) break;
        }
      }

      final url = urlApk ?? datos['html_url'] as String?;
      if (url == null || url.isEmpty) return null;

      return InfoActualizacion(
        version: etiqueta.replaceFirst(RegExp(r'^[vV]'), ''),
        urlDescarga: url,
        titulo: datos['name'] as String? ?? etiqueta,
        notas: datos['body'] as String? ?? '',
      );
    } finally {
      client.close(force: true);
    }
  }
}
