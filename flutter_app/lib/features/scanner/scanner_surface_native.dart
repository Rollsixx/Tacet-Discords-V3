
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ScannerSurface extends StatelessWidget{
  const ScannerSurface({super.key,required this.origin});
  final Uri? origin;
  @override
  Widget build(BuildContext context){
    if(defaultTargetPlatform!=TargetPlatform.android)return const Center(child:Text('The build scanner supports Android and Web.'));
    return AndroidView(viewType:'tacet/scanner',creationParams:<String,Object?>{'origin':origin?.toString()??''},creationParamsCodec:const StandardMessageCodec(),layoutDirection:TextDirection.ltr);
  }
}
