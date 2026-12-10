
import 'package:flutter/material.dart';
import '../../core/data/app_data.dart';
import '../../design/tacet_theme.dart';
import 'scanner_surface_native.dart' if (dart.library.js_interop) 'scanner_surface_web.dart';

class ScannerPage extends StatelessWidget {
  const ScannerPage({super.key,this.surfaceBuilder});
  final Widget Function(Uri?)? surfaceBuilder;
  @override
  Widget build(BuildContext context){
    final origin=AppDataScope.of(context)?.public.api.origin;
    return ColoredBox(color:TacetTokens.background,child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const Padding(padding:EdgeInsets.fromLTRB(16,10,16,8),child:Text('Import your build',style:TextStyle(fontSize:22,fontWeight:FontWeight.w700))),
      Expanded(child:surfaceBuilder?.call(origin)??ScannerSurface(origin:origin,key:ValueKey(origin))),
    ]));
  }
}
