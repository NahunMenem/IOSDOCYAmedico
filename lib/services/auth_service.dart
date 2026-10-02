import 'dart:convert';
import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

class AuthService {
  static const String baseUrl =
      'https://docya-railway-production.up.railway.app';
  static const Duration _requestTimeout = Duration(seconds: 12);

  static const String googleServerClientId = String.fromEnvironment(
    'DOCYA_PRO_GOOGLE_SERVER_CLIENT_ID',
  );
  static const String googleIosClientId = String.fromEnvironment(
    'DOCYA_PRO_GOOGLE_IOS_CLIENT_ID',
  );

  Future<void> saveToken(String key, String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, token);
  }

  Future<Map<String, dynamic>?> loginMedico(
    String email,
    String password,
  ) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/auth/login_medico'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(_requestTimeout);

      if (res.statusCode == 403) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return {
          'ok': false,
          'status': 403,
          'detail': data['detail'] ?? '',
        };
      }

      if (res.statusCode != 200) {
        return null;
      }

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final medico = (data['medico'] as Map?)?.cast<String, dynamic>() ?? {};
      final token = (data['access_token'] ?? '').toString();
      final medicoId =
          (data['medico_id'] ?? medico['id'] ?? '').toString().trim();

      if (token.isEmpty || medicoId.isEmpty) {
        return null;
      }

      await saveToken('auth_token_medico', token);

      return {
        'access_token': token,
        'medico_id': medicoId,
        'full_name': data['full_name'] ?? medico['full_name'] ?? 'Profesional',
        'tipo': data['tipo'] ?? medico['tipo'] ?? 'medico',
        'validado': medico['validado'] ?? true,
        'matricula_validada':
            data['matricula_validada'] ?? medico['matricula_validada'] ?? false,
        'perfil_completo':
            data['perfil_completo'] ?? medico['perfil_completo'] ?? false,
        'foto_perfil': medico['foto_perfil'] ?? data['foto_perfil'],
      };
    } on Exception {
      return null;
    }
  }

  Future<Map<String, dynamic>?> loginMedicoWithGoogle() async {
    try {
      if (googleServerClientId.isEmpty) {
        return {
          'ok': false,
          'detail':
              'Falta configurar DOCYA_PRO_GOOGLE_SERVER_CLIENT_ID para Google Sign-In en DocYa Pro.',
        };
      }

      final googleSignIn = GoogleSignIn(
        scopes: const ['email', 'profile'],
        serverClientId: googleServerClientId,
        clientId: Platform.isIOS && googleIosClientId.isNotEmpty
            ? googleIosClientId
            : null,
      );

      final account = await googleSignIn.signIn();
      if (account == null) return null;

      final auth = await account.authentication;
      final idToken = auth.idToken;
      if (idToken == null || idToken.isEmpty) {
        return {
          'ok': false,
          'detail':
              'Google no devolvio un token valido. Revisa GoogleService-Info.plist, google-services.json y los client IDs OAuth de DocYa Pro.',
        };
      }

      final res = await http
          .post(
            Uri.parse('$baseUrl/auth/google_medico'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'id_token': idToken}),
          )
          .timeout(_requestTimeout);

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        return {
          'ok': false,
          'detail': data['detail'] ?? 'No se pudo continuar con Google.',
        };
      }

      final medico = (data['medico'] as Map?)?.cast<String, dynamic>() ?? {};
      final token = (data['access_token'] ?? '').toString();
      if (token.isNotEmpty) {
        await saveToken('auth_token_medico', token);
      }

      return {
        'ok': true,
        'access_token': token,
        'medico_id': (data['medico_id'] ?? medico['id']).toString(),
        'full_name':
            data['full_name'] ?? medico['full_name'] ?? account.displayName,
        'email': medico['email'] ?? account.email,
        'tipo': data['tipo'] ?? medico['tipo'] ?? 'medico',
        'validado': data['validado'] ?? medico['validado'] ?? true,
        'matricula_validada':
            data['matricula_validada'] ?? medico['matricula_validada'] ?? false,
        'perfil_completo':
            data['perfil_completo'] ?? medico['perfil_completo'] ?? false,
        'foto_perfil': medico['foto_perfil'],
      };
    } catch (e) {
      return {
        'ok': false,
        'detail': 'Error de conexion con Google: $e',
      };
    }
  }

  Future<Map<String, dynamic>?> loginMedicoWithApple() async {
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );

      final identityToken = credential.identityToken;
      if (identityToken == null || identityToken.isEmpty) {
        return {
          'ok': false,
          'detail': 'Apple no devolvió un token válido.',
        };
      }

      final nameParts = [credential.givenName, credential.familyName]
          .where((s) => s != null && s!.isNotEmpty)
          .map((s) => s!)
          .toList();
      final fullName = nameParts.join(' ');

      final res = await http
          .post(
            Uri.parse('$baseUrl/auth/apple_medico'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'identity_token': identityToken,
              if (fullName.isNotEmpty) 'full_name': fullName,
              if (credential.email != null) 'email': credential.email,
            }),
          )
          .timeout(_requestTimeout);

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode != 200) {
        return {
          'ok': false,
          'detail': data['detail'] ?? 'No se pudo continuar con Apple.',
        };
      }

      final medico = (data['medico'] as Map?)?.cast<String, dynamic>() ?? {};
      final token = (data['access_token'] ?? '').toString();
      if (token.isNotEmpty) {
        await saveToken('auth_token_medico', token);
      }

      return {
        'ok': true,
        'access_token': token,
        'medico_id': (data['medico_id'] ?? medico['id']).toString(),
        'full_name': data['full_name'] ??
            medico['full_name'] ??
            (fullName.isNotEmpty ? fullName : 'Profesional'),
        'email': medico['email'] ?? credential.email,
        'tipo': data['tipo'] ?? medico['tipo'] ?? 'medico',
        'validado': data['validado'] ?? medico['validado'] ?? true,
        'matricula_validada':
            data['matricula_validada'] ?? medico['matricula_validada'] ?? false,
        'perfil_completo':
            data['perfil_completo'] ?? medico['perfil_completo'] ?? false,
        'foto_perfil': medico['foto_perfil'],
      };
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      return {'ok': false, 'detail': 'Error de Apple: ${e.message}'};
    } catch (e) {
      return {'ok': false, 'detail': 'Error de conexión con Apple: $e'};
    }
  }

  Future<Map<String, dynamic>> registerMedico({
    required String name,
    required String email,
    required String password,
    required String matricula,
    String? especialidad,
    String tipo = 'medico',
    String? telefono,
    String? provincia,
    String? localidad,
    String? dni,
    String? tipoDocumento,
    String? numeroDocumento,
    String? direccion,
    required bool aceptaTerminos,
    String? fotoPerfil,
    String? fotoDniFrente,
    String? fotoDniDorso,
    String? selfieDni,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/auth/register_medico'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'full_name': name,
              'email': email,
              'password': password,
              'matricula': matricula,
              'especialidad': especialidad,
              'tipo': tipo,
              'telefono': telefono,
              'provincia': provincia,
              'localidad': localidad,
              'dni': dni,
              'tipo_documento': tipoDocumento,
              'numero_documento': numeroDocumento,
              'direccion': direccion,
              'acepta_terminos': aceptaTerminos,
              'foto_perfil': fotoPerfil,
              'foto_dni_frente': fotoDniFrente,
              'foto_dni_dorso': fotoDniDorso,
              'selfie_dni': selfieDni,
            }),
          )
          .timeout(_requestTimeout);

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 || res.statusCode == 201) {
        return {
          'ok': true,
          'mensaje': data['mensaje'] ?? 'Cuenta creada correctamente.',
          'medico_id': data['medico_id']?.toString(),
          'full_name': data['full_name'],
          'tipo': data['tipo'] ?? tipo,
          'perfil_completo': data['perfil_completo'] == true,
        };
      }

      return {
        'ok': false,
        'detail': data['detail'] ?? 'No se pudo registrar.',
      };
    } catch (e) {
      return {
        'ok': false,
        'detail': 'Error de conexion: $e',
      };
    }
  }

  Future<Map<String, dynamic>> completeMedicoProfile({
    required int medicoId,
    required String tipo,
    required String tipoDocumento,
    required String numeroDocumento,
    required String matricula,
    String? especialidad,
    required String telefono,
    required String direccion,
    String? provincia,
    String? localidad,
    required String fotoDniFrente,
    required String fotoDniDorso,
    required String selfieDni,
    required bool aceptaTerminos,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl/auth/completar_perfil_medico'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'medico_id': medicoId,
              'tipo': tipo,
              'tipo_documento': tipoDocumento,
              'numero_documento': numeroDocumento,
              'matricula': matricula,
              'especialidad': especialidad,
              'telefono': telefono,
              'direccion': direccion,
              'provincia': provincia,
              'localidad': localidad,
              'foto_dni_frente': fotoDniFrente,
              'foto_dni_dorso': fotoDniDorso,
              'selfie_dni': selfieDni,
              'acepta_terminos': aceptaTerminos,
            }),
          )
          .timeout(_requestTimeout);

      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200) {
        return {
          'ok': true,
          'perfil_completo': data['perfil_completo'] == true,
          'medico': data['medico'],
        };
      }

      return {
        'ok': false,
        'detail': data['detail'] ?? 'No se pudo completar el perfil.',
      };
    } catch (e) {
      return {
        'ok': false,
        'detail': 'Error de conexion: $e',
      };
    }
  }
}
