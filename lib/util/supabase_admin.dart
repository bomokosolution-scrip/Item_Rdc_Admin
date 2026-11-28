import 'dart:io';

import 'package:item_rdc_admin/util/supabase_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Suppression de fichiers dans Supabase Storage (libérer de l'espace).
///
/// La clé « secret » (service_role / sb_secret_…) n'est JAMAIS écrite dans le
/// code ni dans le dépôt : l'administrateur la saisit dans l'application
/// (Chat > icône « Storage »). Elle reste sur cet appareil.
class SupabaseAdmin {
  SupabaseAdmin._();

  static const String _prefKey = 'supabase_service_key';

  static Future<String> key() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_prefKey) ?? '';
  }

  static Future<void> saveKey(String value) async {
    final p = await SharedPreferences.getInstance();
    final v = value.trim();
    if (v.isEmpty) {
      await p.remove(_prefKey);
    } else {
      await p.setString(_prefKey, v);
    }
  }

  /// Extrait bucket et chemin d'une URL publique Supabase.
  static ({String bucket, String path})? parse(String url) {
    const marker = '/storage/v1/object/public/';
    final i = url.indexOf(marker);
    if (i < 0) return null;
    final rest = url.substring(i + marker.length);
    final slash = rest.indexOf('/');
    if (slash <= 0 || slash == rest.length - 1) return null;
    return (
      bucket: rest.substring(0, slash),
      path: Uri.decodeComponent(rest.substring(slash + 1)),
    );
  }

  /// Supprime le fichier correspondant à [publicUrl]. Renvoie true si supprimé.
  static Future<bool> deleteByUrl(String publicUrl) async {
    final target = parse(publicUrl.trim());
    final k = await key();
    if (target == null || k.isEmpty) return false;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.deleteUrl(
        Uri.parse('${SupabaseConfig.url}/storage/v1/object/${target.bucket}/${target.path}'),
      );
      req.headers.set('apikey', k);
      if (k.startsWith('eyJ')) req.headers.set('Authorization', 'Bearer $k');
      final res = await req.close().timeout(const Duration(seconds: 30));
      await res.drain<void>();
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  /// Supprime plusieurs fichiers ; renvoie le nombre réellement supprimés.
  static Future<int> deleteAll(Iterable<String> urls) async {
    var n = 0;
    for (final u in urls) {
      if (u.trim().isEmpty) continue;
      if (await deleteByUrl(u)) n++;
    }
    return n;
  }
}
