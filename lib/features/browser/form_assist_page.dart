import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

const _accent = Color(0xFFB8F36B);
const _panel = Color(0xFF111821);
const _line = Color(0xFF263442);

class _FormField {
  const _FormField(this.index, this.label, this.type, this.placeholder);
  final int index;
  final String label;
  final String type;
  final String placeholder;
  factory _FormField.fromJson(Map<String, dynamic> json) => _FormField(
    json['index'] as int,
    (json['label'] ?? 'Campo sem identificação').toString(),
    (json['type'] ?? 'text').toString(),
    (json['placeholder'] ?? '').toString(),
  );
}

class FormAssistPage extends StatefulWidget {
  const FormAssistPage({super.key});
  @override
  State<FormAssistPage> createState() => _FormAssistPageState();
}

class _FormAssistPageState extends State<FormAssistPage> {
  final _url = TextEditingController();
  final Map<int, TextEditingController> _values = {};
  late final WebViewController _web;
  List<_FormField> _fields = [];
  bool _loading = false;
  bool _ready = false;
  String? _status;

  static const _inspect = r"""
(() => {
 const nodes=Array.from(document.querySelectorAll('input,textarea,select'));
 const allowed=nodes.filter(el=>{
  const t=(el.getAttribute('type')||(el.tagName==='SELECT'?'select':'text')).toLowerCase();
  return !el.disabled&&!el.readOnly&&!['hidden','password','file','submit','reset','button','image'].includes(t);
 });
 return JSON.stringify(allowed.map((el,index)=>{
  const id=el.id, label=id?document.querySelector('label[for="'+CSS.escape(id)+'"]'):null, parent=el.closest('label');
  return {index,label:(el.getAttribute('aria-label')||(label&&label.innerText)||(parent&&parent.innerText)||el.placeholder||el.name||id||'Campo sem identificação').trim(),type:el.type||el.tagName.toLowerCase(),placeholder:el.placeholder||''};
 }));
})()
""";

  @override
  void initState() {
    super.initState();
    _web=WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted:(_){
          if(!mounted)return;
          setState(() { _ready=false; _fields=[]; _clearValues(); _loading=true; });
        },
        onPageFinished:(_){
          if(mounted)setState(() { _ready=true; _loading=false; _status='Página carregada. Analisa os campos para continuar.'; });
        },
        onWebResourceError:(error){
          if(error.isForMainFrame==true&&mounted)setState(() { _loading=false; _status='Erro ao carregar: '+error.description; });
        },
        onNavigationRequest:(request){
          final uri=Uri.tryParse(request.url);
          if(uri==null||!['http','https'].contains(uri.scheme))return NavigationDecision.prevent;
          return NavigationDecision.navigate;
        },
      ));
  }

  void _clearValues(){
    for(final c in _values.values){c.dispose();}
    _values.clear();
  }

  Future<void> _open() async {
    final raw=_url.text.trim();
    final uri=Uri.tryParse(raw.contains('://')?raw:'https://'+raw);
    if(uri==null||!uri.hasAuthority||uri.host.isEmpty||!['http','https'].contains(uri.scheme)){
      setState(()=>_status='Introduz um endereço web válido.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() { _loading=true; _ready=false; _fields=[]; _clearValues(); _status='A abrir a página…'; });
    try{await _web.loadRequest(uri);}
    catch(e){if(mounted)setState(() { _loading=false; _status='Falha ao abrir a página: '+e.toString(); });}
  }

  Future<void> _inspectFields() async {
    if(!_ready||_loading)return;
    setState(() { _loading=true; _status='A analisar os campos…'; });
    try{
      final raw=await _web.runJavaScriptReturningResult(_inspect);
      final decoded=jsonDecode(raw.toString());
      final list=decoded is List?decoded:<dynamic>[];
      final found=list.whereType<Map>().map((m)=>_FormField.fromJson(Map<String,dynamic>.from(m))).toList();
      _clearValues();
      for(final f in found){_values[f.index]=TextEditingController();}
      if(mounted)setState(() {
        _fields=found;
        _loading=false;
        _status=found.isEmpty?'Nenhum campo compatível foi encontrado.':found.length.toString()+' campo(s) encontrados. Preenche apenas os que pretendes usar.';
      });
    }catch(e){if(mounted)setState(() { _loading=false; _status='Não foi possível analisar esta página: '+e.toString(); });}
  }

  Future<void> _fill() async {
    final values=_values.entries.where((e)=>e.value.text.trim().isNotEmpty)
      .map((e)=>{'index':e.key,'value':e.value.text}).toList();
    if(values.isEmpty){setState(()=>_status='Preenche pelo menos um campo.');return;}
    final approved=await showDialog<bool>(
      context:context,
      builder:(context)=>AlertDialog(
        title:const Text('Confirmar preenchimento'),
        content:Text('Serão preenchidos '+values.length.toString()+' campo(s). Nenhum formulário será enviado. Confirmas?'),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Cancelar')),
          FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Preencher')),
        ],
      ),
    );
    if(approved!=true)return;
    final script=r"""
(() => {
 const nodes=Array.from(document.querySelectorAll('input,textarea,select'));
 const allowed=nodes.filter(el=>{const t=(el.getAttribute('type')||(el.tagName==='SELECT'?'select':'text')).toLowerCase();return !el.disabled&&!el.readOnly&&!['hidden','password','file','submit','reset','button','image'].includes(t);});
 const values=__VALUES_JSON__;
 let count=0;
 for(const item of values){
  const el=allowed[item.index];if(!el)continue;
  const proto=el.tagName==='TEXTAREA'?HTMLTextAreaElement.prototype:el.tagName==='SELECT'?HTMLSelectElement.prototype:HTMLInputElement.prototype;
  const setter=Object.getOwnPropertyDescriptor(proto,'value')?.set;
  if(setter)setter.call(el,item.value);else el.value=item.value;
  el.dispatchEvent(new Event('input',{bubbles:true}));
  el.dispatchEvent(new Event('change',{bubbles:true}));
  count++;
 }
 return count;
})()
""".replaceAll('__VALUES_JSON__',jsonEncode(values));
    try{
      final result=await _web.runJavaScriptReturningResult(script);
      if(mounted)setState(() { _status=result.toString()+' campo(s) preenchido(s). O formulário continua por enviar.'; });
    }catch(e){if(mounted)setState(() { _status='Preenchimento falhou: '+e.toString(); });}
  }

  @override
  void dispose(){_url.dispose();_clearValues();super.dispose();}

  @override
  Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Assistente de formulários')),
    body:SafeArea(child:Column(children:[
      Padding(
        padding:const EdgeInsets.fromLTRB(16,12,16,8),
        child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('ANÁLISE DE PÁGINAS WEB',style:TextStyle(color:_accent,fontSize:10,fontWeight:FontWeight.w800,letterSpacing:1.2)),
          const SizedBox(height:6),
          const Text('Abre uma página, identifica campos e prepara o preenchimento.'),
          const SizedBox(height:10),
          Row(children:[
            Expanded(child:TextField(controller:_url,keyboardType:TextInputType.url,autocorrect:false,decoration:const InputDecoration(hintText:'https://exemplo.com/formulario',prefixIcon:Icon(Icons.link),border:OutlineInputBorder(),isDense:true),onSubmitted:(_)=>_open())),
            const SizedBox(width:8),
            IconButton.filled(onPressed:_loading?null:_open,icon:const Icon(Icons.open_in_browser),tooltip:'Abrir página'),
          ]),
          const SizedBox(height:6),
          Row(children:[
            Expanded(child:Text(_status??'Usa apenas páginas públicas ou que tens autorização para analisar.',style:const TextStyle(color:Color(0xFF9EADC0),fontSize:12))),
            if(_loading)const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)),
          ]),
        ]),
      ),
      if(_ready)Padding(padding:const EdgeInsets.symmetric(horizontal:16),child:Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:_loading?null:_inspectFields,icon:const Icon(Icons.manage_search,size:18),label:const Text('Analisar campos')))),
      Expanded(child:_ready?WebViewWidget(controller:_web):const Center(child:Text('A página web aparecerá aqui.',style:TextStyle(color:Color(0xFF91A0AE))))),
      if(_fields.isNotEmpty)Container(
        constraints:const BoxConstraints(maxHeight:280),
        decoration:const BoxDecoration(color:_panel,border:Border(top:BorderSide(color:_line))),
        child:Column(mainAxisSize:MainAxisSize.min,children:[
          Padding(padding:const EdgeInsets.fromLTRB(16,10,16,4),child:Row(children:[const Expanded(child:Text('CAMPOS DETETADOS',style:TextStyle(color:_accent,fontSize:10,fontWeight:FontWeight.w800,letterSpacing:1)),),Text(_fields.length.toString(),style:const TextStyle(color:Colors.white70))])),
          Flexible(child:ListView.builder(shrinkWrap:true,padding:const EdgeInsets.fromLTRB(16,4,16,8),itemCount:_fields.length,itemBuilder:(context,i){
            final f=_fields[i];
            return Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:_values[f.index],decoration:InputDecoration(labelText:f.label,hintText:f.placeholder.isEmpty?f.type:f.placeholder,border:const OutlineInputBorder(),isDense:true)));
          })),
          Padding(padding:const EdgeInsets.fromLTRB(16,0,16,12),child:SizedBox(width:double.infinity,child:FilledButton.icon(onPressed:_fill,icon:const Icon(Icons.edit_note),label:const Text('Preencher campos')))),
        ]),
      ),
      const Padding(padding:EdgeInsets.fromLTRB(16,7,16,10),child:Text('Não recolhe palavras-passe, não contorna CAPTCHA e nunca envia o formulário. Confirma os dados no próprio site.',textAlign:TextAlign.center,style:TextStyle(color:Color(0xFF91A0AE),fontSize:10,height:1.35))),
    ])),
  );
}
