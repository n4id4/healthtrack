 import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health_track_ui/models/medication_model.dart';
import 'package:health_track_ui/screens/admin/admin_medications_screen.dart';
import 'package:health_track_ui/services/medication_service.dart';
import 'package:health_track_ui/widgets/medication_name_field.dart';

class FakeMedicationService extends MedicationService {
  final items = <MedicationModel>[
    const MedicationModel(
      id: 1,
      name: 'Example',
      sideEffects: 'Nausea',
      isUsed: true,
    ),
    const MedicationModel(id: 2, name: 'Unused', isUsed: false),
  ];

  @override
  Future<List<MedicationModel>> getMedications({String? search}) async => items
      .where(
        (item) =>
            item.name.toLowerCase().contains((search ?? '').toLowerCase()),
      )
      .toList();

  @override
  Future<void> deleteMedication(int id) async =>
      items.removeWhere((item) => item.id == id);
}

void main() {
  testWidgets('doctor can select medication or type a new name', (
    tester,
  ) async {
    final service = FakeMedicationService();
    final name = TextEditingController();
    final effects = TextEditingController();
    addTearDown(name.dispose);
    addTearDown(effects.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MedicationNameField(
            controller: name,
            sideEffectsController: effects,
            service: service,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select from catalog'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Example'));
    await tester.pumpAndSettle();
    expect(name.text, 'Example');
    expect(effects.text, 'Nausea');
    await tester.enterText(find.byType(TextField), 'New medicine');
    expect(name.text, 'New medicine');
  });

  testWidgets('admin cannot edit or delete used medications', (tester) async {
    final service = FakeMedicationService();
    await tester.pumpWidget(
      MaterialApp(home: AdminMedicationsScreen(service: service)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Used in therapy'), findsOneWidget);
    final buttons = tester
        .widgetList<IconButton>(find.byType(IconButton))
        .toList();
    expect(buttons.where((button) => button.onPressed == null).length, 2);
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(find.text('Unused'), findsNothing);
    expect(find.text('Example'), findsOneWidget);
  });
}
