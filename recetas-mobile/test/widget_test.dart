import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recetas_mobile/main.dart';
import 'package:recetas_mobile/models/food_profile.dart';
import 'package:recetas_mobile/services/grocery_budget_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const completedProfile =
      '{"goals":["Comer equilibrado"],"diets":[],'
      '"health_conditions":[],"allergies":[],"medical_notes":"",'
      '"budget":"Moderado","monthly_budget_ars":200000,'
      '"allow_ai_analysis":false,"completed":true}';

  setUp(
    () => SharedPreferences.setMockInitialValues({
      'food_profile_v1': completedProfile,
    }),
  );

  testWidgets('collects the food profile on the first launch', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const RecetasApp());
    await tester.pumpAndSettle();

    expect(find.text('¿Qué querés\npriorizar?'), findsOneWidget);
    await tester.tap(find.text('Comer equilibrado'));
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Hay algo que\ndebamos cuidar?'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();
    expect(find.text('Personalización automática'), findsOneWidget);
    expect(find.textContaining('Gemini'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextField, 'Presupuesto mensual para supermercado'),
      '200000',
    );
    final budgetField = tester.widget<TextField>(
      find.widgetWithText(TextField, 'Presupuesto mensual para supermercado'),
    );
    expect(budgetField.controller!.text, '200.000');
    await tester.tap(find.text('Guardar y cargar mi despensa'));
    await tester.pumpAndSettle();

    expect(find.text('Sabemos con qué\ncontás.'), findsOneWidget);
  });

  testWidgets('shows the home experience', (tester) async {
    await tester.pumpWidget(const RecetasApp());
    await tester.pumpAndSettle();

    expect(find.text('PLAN ALIMENTARIO'), findsOneWidget);
    expect(find.text('Próxima receta del día'), findsOneWidget);
    expect(find.text('¿Qué comemos\nhoy?'), findsNothing);
    await tester.drag(
      find.byType(CustomScrollView).hitTestable(),
      const Offset(0, -650),
    );
    await tester.pumpAndSettle();
    expect(find.text('Calendario'), findsOneWidget);
    await tester.drag(
      find.byType(CustomScrollView).hitTestable(),
      const Offset(0, -650),
    );
    await tester.pumpAndSettle();
    expect(find.text('En 20\nminutos'), findsOneWidget);
    expect(find.text('Con lo\nque tenés'), findsOneWidget);
    expect(find.text('Algo\nliviano'), findsOneWidget);
    expect(find.byTooltip('Abrir chat de cocina'), findsOneWidget);
  });

  testWidgets('opens the assistant from the floating button', (tester) async {
    await tester.pumpWidget(const RecetasApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Abrir chat de cocina'));
    await tester.pumpAndSettle();

    expect(find.text('Chef de cocina'), findsOneWidget);
    expect(find.text('Preguntá, organizá y resolvé'), findsOneWidget);
    expect(find.textContaining('Gemini'), findsNothing);
  });

  testWidgets('finds recipe ideas from selected ingredients', (tester) async {
    SharedPreferences.setMockInitialValues({
      'food_profile_v1': completedProfile,
      'household_members_v1': ['Eze', 'Ana', 'Luz'],
    });
    await tester.pumpWidget(const RecetasApp());
    await tester.pumpAndSettle();

    await tester.drag(
      find.byType(CustomScrollView).hitTestable(),
      const Offset(0, -1400),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Con lo\nque tenés'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pollo'));
    await tester.tap(find.text('Buscar ideas'));
    await tester.pumpAndSettle();

    expect(find.text('Tres ideas con\nlo que tenés.'), findsOneWidget);
    expect(find.text('Pollo dorado con arroz cremoso'), findsOneWidget);

    await tester.drag(find.byType(ListView).last, const Offset(0, -320));
    await tester.pumpAndSettle();
    final recipeCard = find.ancestor(
      of: find.text('Pollo dorado con arroz cremoso'),
      matching: find.byType(InkWell),
    );
    await tester.tap(recipeCard);
    await tester.pumpAndSettle();

    expect(find.text('Empezar a cocinar'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -420));
    await tester.pumpAndSettle();
    expect(find.text('Ingredientes'), findsOneWidget);
    expect(find.text('Para 3 personas'), findsOneWidget);

    await tester.tap(find.text('Empezar a cocinar'));
    await tester.pumpAndSettle();
    expect(find.text('Paso 1 de 5'), findsOneWidget);
    expect(find.text('Siguiente paso'), findsOneWidget);
  });

  testWidgets('opens every main app section', (tester) async {
    await tester.pumpWidget(const RecetasApp());
    await tester.pumpAndSettle();

    await tester.tap(
      find.byWidgetPredicate(
        (widget) =>
            widget is NavigationDestination && widget.label == 'Recetas',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Encontrá algo\nque te tiente.'), findsOneWidget);

    await tester.tap(find.text('Compras'));
    await tester.pumpAndSettle();
    expect(find.text('Lista del súper'), findsOneWidget);
    expect(find.text('Descubrir'), findsNothing);
    expect(find.text('Plan'), findsNothing);

    await tester.tap(find.text('Despensa'));
    await tester.pumpAndSettle();
    expect(find.text('Sabemos con qué\ncontás.'), findsOneWidget);

    await tester.tap(find.text('Menú'));
    await tester.pumpAndSettle();
    expect(find.text('Todo lo tuyo,\nen un lugar.'), findsOneWidget);
  });

  testWidgets('plans period, meals, budget and pantry from Home', (
    tester,
  ) async {
    await tester.pumpWidget(const RecetasApp());
    await tester.pumpAndSettle();

    expect(find.text('PLAN ALIMENTARIO'), findsOneWidget);
    expect(find.text('Planificar mes, semana o día'), findsOneWidget);
    await tester.tap(find.text('Planificar mes, semana o día'));
    await tester.pumpAndSettle();

    expect(find.text('¿Cuánto querés planificar?'), findsOneWidget);
    await tester.tap(find.text('Día'));
    await tester.tap(find.text('Continuar'));
    await tester.pump();

    expect(find.text('¿Qué momentos incluimos?'), findsOneWidget);
    expect(find.text('Desayuno'), findsOneWidget);
    expect(find.text('Colación de mañana'), findsOneWidget);
    expect(find.text('Almuerzo'), findsOneWidget);
    expect(find.text('Media tarde'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.tap(find.text('Desayuno'));
    await tester.drag(
      find.byType(ListView).hitTestable(),
      const Offset(0, -280),
    );
    await tester.pumpAndSettle();
    expect(find.text('Colación de tarde'), findsOneWidget);
    expect(find.text('Cena'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pump();

    expect(find.text('¿Qué presupuesto usamos?'), findsOneWidget);
    expect(find.textContaining('Presupuesto mensual:'), findsOneWidget);
    await tester.tap(find.text('Continuar'));
    await tester.pump();

    expect(find.text('Revisemos tu despensa.'), findsOneWidget);
    expect(find.textContaining('productos encontrados'), findsOneWidget);
    await tester.tap(find.text('Crear plan y revisar faltantes'));
    await tester.pumpAndSettle();

    expect(find.text('Plan listo'), findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    final savedPlan = preferences.getString('meal_plan_slots_v1');
    expect(savedPlan, contains('Desayuno'));
    expect(savedPlan, contains('Almuerzo'));
    expect(savedPlan, contains('Cena'));
    expect(savedPlan, isNot(contains('Media tarde')));
    expect(preferences.getString('meal_plan_setup_v1'), contains('day'));

    await tester.tap(find.text('Volver a Inicio'));
    await tester.pumpAndSettle();
    expect(find.text('Modificar plan'), findsOneWidget);
  });

  testWidgets('suggests storage and merges duplicate pantry ingredients', (
    tester,
  ) async {
    await tester.pumpWidget(const RecetasApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Despensa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar ingrediente'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Ingrediente'),
      'pechuga de pollo',
    );
    await tester.pumpAndSettle();
    expect(find.text('Heladera'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Cantidad'), '1 kg');
    await tester.tap(find.text('Guardar ingrediente'));
    await tester.pumpAndSettle();

    expect(find.text('Este ingrediente ya está cargado'), findsOneWidget);
    await tester.tap(find.text('Sumar cantidades'));
    await tester.pumpAndSettle();

    expect(find.text('1,5 kg · Heladera'), findsOneWidget);
    expect(
      find.text('6 ingredientes registrados para recomendarte mejor.'),
      findsNothing,
    );

    await tester.longPress(find.text('Pechuga de pollo'));
    await tester.pumpAndSettle();
    expect(find.text('Editar ingrediente'), findsOneWidget);
    expect(find.text('Eliminar'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const RecetasApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Despensa'));
    await tester.pumpAndSettle();
    expect(find.text('1,5 kg · Heladera'), findsOneWidget);
  });

  testWidgets('menu exposes account, shopping and household tools', (
    tester,
  ) async {
    await tester.pumpWidget(const RecetasApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Menú'));
    await tester.pumpAndSettle();

    expect(find.text('Lista del súper'), findsOneWidget);
    expect(find.text('Integrantes del hogar'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(find.text('Pagos, suscripción y wallet'), findsOneWidget);
  });

  testWidgets('clarifies ambiguous supermarket searches', (tester) async {
    await tester.pumpWidget(const RecetasApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Compras'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Agregar producto'),
      'salsa',
    );
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Precisemos el producto'), findsOneWidget);
    await tester.tap(find.text('Salsa de tomate 340 g'));
    await tester.pumpAndSettle();

    expect(find.text('Salsa de tomate 340 g'), findsOneWidget);
    expect(find.text('Precisar para buscar mejor'), findsNothing);
  });

  test(
    'tracks monthly grocery spending and starts a new month at zero',
    () async {
      SharedPreferences.setMockInitialValues({});
      final service = GroceryBudgetService();
      const profile = FoodProfile(
        goals: ['Ahorrar'],
        diets: [],
        healthConditions: [],
        allergies: [],
        medicalNotes: '',
        budget: 'Bajo',
        monthlyBudgetArs: 200000,
        allowAiAnalysis: false,
        completed: true,
      );

      await service.recordPurchase(
        store: 'Carrefour',
        tier: 'Económica',
        amount: 80000,
        createdAt: DateTime(2026, 8, 5),
      );
      await service.recordPurchase(
        store: 'Jumbo',
        tier: 'Moderada',
        amount: 130000,
        createdAt: DateTime(2026, 8, 18),
      );

      final august = await service.status(profile, now: DateTime(2026, 8, 27));
      expect(august.spent, 210000);
      expect(august.remaining, -10000);
      expect(august.isExceeded, isTrue);

      final september = await service.status(
        profile,
        now: DateTime(2026, 9, 1),
      );
      expect(september.spent, 0);
      expect(september.remaining, 200000);
    },
  );
}
