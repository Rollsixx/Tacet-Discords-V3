
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

class ScannerSurface extends StatelessWidget{
  const ScannerSurface({super.key,required this.origin});
  final Uri? origin;
  @override
  Widget build(BuildContext context){
    if(origin==null)return const Center(child:Text('Open the scanner from the isolated development gateway.'));
    return HtmlElementView.fromTagName(tagName:'iframe',onElementCreated:(element){
      final frame=element as web.HTMLIFrameElement;
      frame.src='/scanner-engine/index.html';
      frame.title='Tacet build scanner';
      frame.style.border='0';
      frame.style.width='100%';
      frame.style.height='100%';
      frame.setAttribute('sandbox','allow-scripts allow-same-origin');
      frame.referrerPolicy='no-referrer';
    });
  }
}
