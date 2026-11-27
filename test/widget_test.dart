import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cogni_train/main.dart';

void main() {
  testWidgets('App renders CogniTrain authentication screen',
      (WidgetTester tester) async {
    await tester.pumpWidget(const CogniTrainApp());
    await tester.pumpAndSettle();

    expect(find.text('CogniTrain'), findsWidgets);
    expect(find.text('Sign In'), findsWidgets);
    expect(find.text('Sign Up'), findsWidgets);
    expect(find.byType(TextFormField), findsWidgets);
  });
}
