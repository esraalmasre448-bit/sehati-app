import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/api/api_client.dart';

class MedicalFilesPage extends StatefulWidget {const MedicalFilesPage({super.key});@override State<MedicalFilesPage> createState()=>_MedicalFilesPageState();}
class _MedicalFilesPageState extends State<MedicalFilesPage>{
 final api=ApiClient();late Future<List<Map<String,dynamic>>> future;bool uploading=false;String message='';
 @override void initState(){super.initState();future=_load();}
 @override void dispose(){api.close();super.dispose();}
 Future<List<Map<String,dynamic>>> _load()async{final r=await api.get('/api/v1/medical-files');final v=r['items'];return v is List?v.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList():<Map<String,dynamic>>[];}
 void reload()=>setState(()=>future=_load());
 String _mime(String ext)=>switch(ext){'pdf'=>'application/pdf','jpg'||'jpeg'=>'image/jpeg','png'=>'image/png','webp'=>'image/webp','dcm'=>'application/dicom',_=>'application/octet-stream'};
 Future<void> upload()async{
  if(uploading)return;
  try{
   final picked=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:const['pdf','jpg','jpeg','png','webp','dcm'],withData:true);
   if(picked==null||picked.files.isEmpty)return;
   final file=picked.files.single,bytes=file.bytes,ext=(file.extension??'').toLowerCase();
   if(bytes==null||bytes.isEmpty){setState(()=>message='تعذر قراءة الملف من الجهاز.');return;}
   if(bytes.length>20*1024*1024){setState(()=>message='الحد الأقصى لحجم الملف 20 ميغابايت.');return;}
   setState((){uploading=true;message='جارٍ تجهيز الرفع الآمن...';});
   final mime=_mime(ext);
   final signed=await api.post('/api/v1/medical-files/presign',body:{'fileName':file.name,'mimeType':mime,'sizeBytes':bytes.length,'category':'medical'});
   await api.putBytes(signed['uploadUrl'].toString(),bytes,mime);
   await api.post('/api/v1/medical-files/${signed['uploadId']}/complete');
   if(mounted){setState(()=>message='تم رفع الملف وحفظه بأمان.');reload();}
  }on ApiException catch(e){if(mounted)setState(()=>message=e.message);}
  catch(_){if(mounted)setState(()=>message='تعذر رفع الملف.');}
  finally{if(mounted)setState(()=>uploading=false);}
 }
 Future<void> openFile(String id)async{try{final r=await api.get('/api/v1/medical-files/$id/download');final uri=Uri.parse(r['url'].toString());if(!await launchUrl(uri,mode:LaunchMode.externalApplication)&&mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر فتح الملف.')));}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تعذر فتح الملف.')));}}
 Future<void> deleteFile(String id)async{final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('حذف الملف؟'),content:const Text('سيتم حذف الملف الطبي من التخزين.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حذف'))]));if(yes!=true)return;try{await api.delete('/api/v1/medical-files/$id');reload();}on ApiException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message)));}}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('ملفاتي الطبية'),actions:[IconButton(onPressed:reload,icon:const Icon(Icons.refresh))]),floatingActionButton:FloatingActionButton.extended(onPressed:uploading?null:upload,icon:uploading?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.upload_file),label:Text(uploading?'جارٍ الرفع':'رفع ملف')),body:Column(children:[
  const Padding(padding:EdgeInsets.all(14),child:Text('ارفع التقارير والوصفات والتحاليل بصيغة PDF أو صورة. الملفات خاصة ولا يمكن للطبيب الوصول إليها إلا عند وجود موعد مؤهل.',style:TextStyle(height:1.5))),
  if(message.isNotEmpty)Padding(padding:const EdgeInsets.all(8),child:Text(message)),
  Expanded(child:FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,s){if(s.hasError)return const Center(child:Text('تعذر تحميل الملفات.'));if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Center(child:Text('لا توجد ملفات طبية محفوظة.'));return ListView(children:s.data!.map((f){final id=(f['id']??'').toString(),size=((f['sizeBytes'] as num?)?.toInt()??0)/1024/1024;return ListTile(leading:const CircleAvatar(child:Icon(Icons.description_outlined)),title:Text((f['fileName']??'ملف طبي').toString()),subtitle:Text('${size.toStringAsFixed(1)} MB • ${f['category']??''}'),onTap:()=>openFile(id),trailing:IconButton(icon:const Icon(Icons.delete_outline),onPressed:()=>deleteFile(id)));}).toList());}))
 ]));
}
