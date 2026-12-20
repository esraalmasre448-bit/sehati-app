import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api/api_client.dart';

class DoctorRenewalPage extends StatefulWidget {
 const DoctorRenewalPage({super.key});
 @override State<DoctorRenewalPage> createState()=>_DoctorRenewalPageState();
}
class _DoctorRenewalPageState extends State<DoctorRenewalPage>{
 final api=ApiClient();final amount=TextEditingController();int months=1;bool loading=true,sending=false;String name='',phone='',code='',prices='',notes='',message='',qrPreviewUrl='';late Future<List<Map<String,dynamic>>> requests;
 @override void initState(){super.initState();load();requests=_loadRequests();}
 Future<List<Map<String,dynamic>>> _loadRequests()async{final r=await api.get('/api/v1/doctor/renewal-requests');final v=r['items'];return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}
 Future<void> load()async{try{final r=await api.get('/api/v1/settings/contact');final s=Map<String,dynamic>.from((r['settings'] as Map?)??{});name=(s['contact_name']??'').toString();phone=(s['contact_phone']??'').toString();code=(s['sham_cash_code']??'').toString();final planPrices=[if((s['price1']??'').toString().isNotEmpty)'شهر واحد: ${s['price1']}',if((s['price2']??'').toString().isNotEmpty)'شهرين: ${s['price2']}',if((s['price3']??'').toString().isNotEmpty)'3 أشهر: ${s['price3']}',if((s['price6']??'').toString().isNotEmpty)'6 أشهر: ${s['price6']}',if((s['price12']??'').toString().isNotEmpty)'12 شهراً: ${s['price12']}'].join('\n');prices=planPrices.isNotEmpty?planPrices:(s['subscription_prices']??'').toString();notes=(s['contact_notes']??'').toString();qrPreviewUrl=(s['payment_qr_preview_url']??'').toString();}catch(_){message='تعذر تحميل معلومات التواصل.';}if(mounted)setState(()=>loading=false);}
 Future<void> send()async{final value=double.tryParse(amount.text.trim());if(value==null||value<0){setState(()=>message='أدخل المبلغ المعلن بشكل صحيح.');return;}setState(()=>sending=true);try{await api.post('/api/v1/doctor/renewal-requests',body:{'months':months,'amountDeclared':value,'currency':'SYP'});if(mounted){setState(()=>message='تم إرسال طلب التجديد للإدارة.');amount.clear();requests=_loadRequests();}}on ApiException catch(e){if(mounted)setState(()=>message=e.message);}catch(_){if(mounted)setState(()=>message='تعذر إرسال الطلب.');}finally{if(mounted)setState(()=>sending=false);}}
 Future<void> dial()async{final uri=Uri(scheme:'tel',path:phone);if(await canLaunchUrl(uri))await launchUrl(uri);}
 Future<void> whatsapp()async{var digits=phone.replaceAll(RegExp(r'[^0-9]'),'');if(digits.startsWith('00'))digits=digits.substring(2);if(digits.startsWith('0'))digits='963'+digits.substring(1);final uri=Uri.parse('https://wa.me/$digits');if(await canLaunchUrl(uri))await launchUrl(uri,mode:LaunchMode.externalApplication);}
 @override void dispose(){api.close();amount.dispose();super.dispose();}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('تجديد الاشتراك')),body:loading?const Center(child:CircularProgressIndicator()):ListView(padding:const EdgeInsets.all(16),children:[
 if(name.isNotEmpty)ListTile(leading:const Icon(Icons.support_agent),title:Text(name),subtitle:const Text('الإدارة')),
 if(phone.isNotEmpty)Wrap(spacing:8,children:[OutlinedButton.icon(onPressed:dial,icon:const Icon(Icons.call),label:const Text('اتصال')),OutlinedButton.icon(onPressed:whatsapp,icon:const Icon(Icons.chat),label:const Text('واتساب'))]),
 if(notes.isNotEmpty)Card(child:Padding(padding:const EdgeInsets.all(12),child:Text(notes,style:const TextStyle(height:1.5)))),
 if(qrPreviewUrl.isNotEmpty)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('رمز QR للدفع',style:TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:8),Image.network(qrPreviewUrl,height:200,fit:BoxFit.contain,errorBuilder:(_,__,___)=>const Text('تعذر تحميل صورة QR.'))]))),
 if(code.isNotEmpty)Card(child:ListTile(title:const Text('كود شام كاش'),subtitle:SelectableText(code),trailing:IconButton(onPressed:()async{await Clipboard.setData(ClipboardData(text:code));if(mounted)setState(()=>message='تم نسخ كود شام كاش.');},icon:const Icon(Icons.copy)))),
 if(prices.isNotEmpty)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('أسعار الاشتراك المعلنة',style:TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:6),Text(prices)]))),
 const SizedBox(height:12),DropdownButtonFormField<int>(value:months,decoration:const InputDecoration(labelText:'مدة الاشتراك'),items:const[DropdownMenuItem(value:1,child:Text('شهر واحد')),DropdownMenuItem(value:2,child:Text('شهرين')),DropdownMenuItem(value:3,child:Text('3 أشهر')),DropdownMenuItem(value:6,child:Text('6 أشهر')),DropdownMenuItem(value:12,child:Text('12 شهراً'))],onChanged:(v)=>setState(()=>months=v??1)),
 TextField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'المبلغ المعلن (SYP)')),
 const SizedBox(height:12),FilledButton(onPressed:sending?null:send,child:Text(sending?'جارٍ الإرسال...':'إرسال طلب التجديد')),
 if(message.isNotEmpty)Padding(padding:const EdgeInsets.all(8),child:Text(message)),
 const Divider(height:28),const Text('طلباتي السابقة',style:TextStyle(fontWeight:FontWeight.bold)),
 FutureBuilder<List<Map<String,dynamic>>>(future:requests,builder:(c,s){if(s.hasError)return const Text('تعذر تحميل الطلبات.');if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Text('لا توجد طلبات سابقة.');return Column(children:s.data!.map((x)=>ListTile(title:Text('${x['months']} شهر • ${x['amount']} ${x['currency']}'),subtitle:Text((x['createdAt']??'').toString()),trailing:Text((x['status']??'').toString()))).toList());})
 ]));
}
