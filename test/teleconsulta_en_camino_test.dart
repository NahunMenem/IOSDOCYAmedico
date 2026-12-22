import 'dart:convert';
import 'package:docya_pro/services/active_consultation_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object> active(int id, String channel, String state,
        {bool enabled = false, bool resume = false}) =>
    {
      'consulta_id': id,
      'activa': true,
      'canal_atencion': channel,
      'estado': state,
      'admite_teleconsulta_en_camino': enabled,
      'retomar_domicilio': resume,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('flag off and existing in-person visit block simultaneous acceptance',
      () async {
    SharedPreferences.setMockInitialValues({});
    var response = active(10, 'domicilio', 'en_camino');
    final service = ActiveConsultationService.forTesting(
      (_) async => http.Response(jsonEncode(response), 200),
    );
    addTearDown(service.dispose);
    expect(await service.reservarAceptacion('5', esTeleconsulta: true), false);
    response = active(10, 'domicilio', 'en_domicilio', enabled: true);
    expect(await service.reservarAceptacion('5', esTeleconsulta: true), false);
    response = active(10, 'domicilio', 'en_camino', enabled: true);
    expect(await service.reservarAceptacion('5'), false);
  });

  test('home trip survives video, second offer is rejected, cancellation clears card',
      () async {
    SharedPreferences.setMockInitialValues({});
    Map<String, Object> response =
        active(10, 'domicilio', 'en_camino', enabled: true);
    final service = ActiveConsultationService.forTesting((uri) async {
      expect(uri.queryParameters['concurrencia_pro'], 'true');
      return http.Response(jsonEncode(response), 200);
    });
    addTearDown(service.dispose);
    expect(await service.reservarAceptacion('5', esTeleconsulta: true), true);
    expect(await service.reservarAceptacion('5', esTeleconsulta: true), false);
    await service.guardarDomicilioParaRetomar('5', 10);
    service.liberarReservaAceptacion();
    response = active(20, 'teleconsulta', 'en_videollamada');
    await service.refrescar('5');
    expect(service.current?.consultaId, 20);
    expect(service.retomarDomicilio, false);
    expect(await service.reservarAceptacion('5', esTeleconsulta: true), false);
    service.limpiar(consultaId: 20);
    response = active(10, 'domicilio', 'en_camino', resume: true);
    await service.refrescar('5');
    expect(service.current?.consultaId, 10);
    expect(service.retomarDomicilio, true);
    response = {'activa': false};
    await service.refrescar('5');
    expect(service.current, isNull);
    expect(service.retomarDomicilio, false);
  });
}
