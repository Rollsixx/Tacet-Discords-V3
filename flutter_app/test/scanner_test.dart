
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tacet_discords_dev/core/data/api_client.dart';
import 'package:tacet_discords_dev/core/data/app_data.dart';
import 'package:tacet_discords_dev/features/scanner/scanner_page.dart';

void main(){
  for(final width in [320.0,390.0,1440.0]){
    testWidgets('scanner host fits ${width}px with disconnected local OCR',(tester)async{
      tester.view.devicePixelRatio=1;
      tester.view.physicalSize=Size(width,650);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(MaterialApp(home:Scaffold(body:ScannerPage(surfaceBuilder:(origin){
        expect(origin,isNull);
        return const Center(child:Text('Local scanner surface'));
      }))));
      expect(find.text('Import your build'),findsOneWidget);
      expect(find.text('Local scanner surface'),findsOneWidget);
      expect(tester.takeException(),isNull);
    });
  }
  testWidgets('scanner receives only configured staging origin',(tester)async{
    final origin=Uri.parse('http://127.0.0.1:3210');
    final data=AppData(ApiClient(origin:origin));
    addTearDown(data.dispose);
    await tester.pumpWidget(MaterialApp(home:AppDataScope(data:data,child:Scaffold(body:ScannerPage(surfaceBuilder:(value){
      expect(value,origin);
      return const Center(child:Text('Staging preview available'));
    })))));
    expect(find.text('Staging preview available'),findsOneWidget);
    expect(tester.takeException(),isNull);
  });
}
