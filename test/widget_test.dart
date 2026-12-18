import 'package:flutter_test/flutter_test.dart';
import 'package:task_platform_app/main.dart';

void main() {
  testWidgets('TaskPlatformApp renders without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const TaskPlatformApp());
    expect(find.byType(TaskPlatformApp), findsOneWidget);
  });
}
