import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../lib/widgets/prioridad_teleconsultas_card.dart';

Map<String, dynamic> estado({bool desbloqueado = false}) => {
      'nivel': desbloqueado ? 'alta' : 'media',
      'beneficio': desbloqueado,
      'oportunidad': true,
      'teleconsultas': 7,
      'umbral_medio': 5,
      'umbral_bajo': 10,
      'domicilios': desbloqueado ? 1 : 0,
      'objetivo': 1,
      'demora_automatica': desbloqueado ? 0 : 5,
      'demora_media': 5,
      'demora_baja': 10,
      'vence': '2027-01-01',
    };

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
        'La tarjeta y Mi prioridad funcionan en tema ${brightness.name}',
        (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Future<void> showCard({required bool unlocked}) => tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: PrioridadTeleconsultasCard(
                    estado: estado(desbloqueado: unlocked),
                  ),
                ),
              ),
            ),
          );

      await showCard(unlocked: false);
      expect(tester.widget<Card>(find.byType(Card)).color,
          Colors.white.withOpacity(0.95));
      expect(find.text('Prioridad media'), findsOneWidget);
      expect(find.text('7 teleconsultas este mes'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.textContaining('demora automática para recibir avisos'),
          findsNothing);
      await tester.tap(find.text('¿Cómo funciona mi prioridad?'));
      await tester.pumpAndSettle();
      expect(find.text('Mi prioridad'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('5 segundos'), findsOneWidget);
      await tester.scrollUntilVisible(
          find.text('Sin límite de teleconsultas').hitTestable(), 180);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Mi prioridad'), findsNothing);
      await showCard(unlocked: true);
      expect(find.text('Prioridad alta'), findsOneWidget);
      expect(find.text('7 teleconsultas este mes'), findsOneWidget);
      await tester.tap(find.text('Prioridad alta'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
          find.textContaining('Ya ganaste este beneficio'), 180);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Una cuenta sin oportunidades no muestra objetivo',
      (tester) async {
    final datos = {
      ...estado(),
      'nivel': 'alta',
      'demora_automatica': 0,
      'oportunidad': false
    };
    await tester
        .pumpWidget(MaterialApp(home: MiPrioridadScreen(estado: datos)));
    expect(find.text('Conservás la prioridad alta'), findsOneWidget);
    expect(find.text('Atender a domicilio tiene su ventaja'), findsNothing);
  });

  testWidgets('Los textos y el ejemplo usan la configuración vigente',
      (tester) async {
    final datos = {
      ...estado(),
      'umbral_medio': 3,
      'umbral_bajo': 8,
      'demora_media': 4,
      'demora_baja': 12,
      'objetivo': 2,
    };
    await tester
        .pumpWidget(MaterialApp(home: MiPrioridadScreen(estado: datos)));
    await tester.scrollUntilVisible(
        find.textContaining('Al completar 2 consultas a domicilio'), 180);
    await tester.scrollUntilVisible(find.text('12 segundos'), 180);
    expect(find.text('11'), findsNWidgets(2));
    expect(find.text('0 domicilios'), findsOneWidget);
    expect(find.text('2 domicilios'), findsOneWidget);
  });
}
