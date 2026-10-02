import 'package:flutter_test/flutter_test.dart';
import 'package:docya_pro/main.dart';

void main() {
  test('la aplicación médica se puede construir', () {
    expect(const DocYaApp(), isA<DocYaApp>());
  });
}
